local addonName, ns = ...
local XShowcase = ns.addon

local function SafeCall(fn, ...)
	if type(fn) ~= "function" then
		return false
	end
	return pcall(fn, ...)
end

local function BoolResult(value)
	return value == true or value == 1
end

local function Hex32(value)
	value = tonumber(value) or 0
	if value < 0 then
		value = value + 4294967296
	end
	local hi = math.floor(value / 65536)
	local lo = value - hi * 65536
	return string.format("%04X%04X", hi, lo)
end

local function GuidString(low, high)
	return Hex32(high) .. Hex32(low)
end

function XShowcase:RefreshCGObjectSnapshot()
	local snapshot = {
		available = false,
		count = 0,
		truncated = false,
		currentTargetLow = nil,
		currentTargetHigh = nil,
		entries = {},
		error = nil,
	}

	local ok, low, high = SafeCall(_G.Uau335x_CGGameUI__GetCurrentTargetGuid)
	if ok then
		snapshot.currentTargetLow = low
		snapshot.currentTargetHigh = high
	end

	ok, snapshot.count = SafeCall(_G.Uau335x_ObjectClient__RefreshCGObjectSnapshot)
	if not ok then
		snapshot.error = "Uau335x_ObjectClient__RefreshCGObjectSnapshot is unavailable."
		self.cgObjectSnapshot = snapshot
		return snapshot
	end

	snapshot.available = true
	snapshot.count = tonumber(snapshot.count) or 0

	ok, snapshot.truncated = SafeCall(_G.Uau335x_ObjectClient__WasCGObjectSnapshotTruncated)
	if ok then
		snapshot.truncated = BoolResult(snapshot.truncated)
	else
		snapshot.truncated = false
	end

	self.cgObjectSnapshot = snapshot
	return snapshot
end

function XShowcase:GetCGObjectSnapshotEntry(index)
	local ok, name, low, high, typeFlags, vtable, isCurrentTarget = SafeCall(_G.Uau335x_ObjectClient__GetCGObjectSnapshotEntry, index)
	if not ok or name == nil then
		return nil
	end
	return {
		index = index,
		name = tostring(name or ""),
		guidLow = tonumber(low) or 0,
		guidHigh = tonumber(high) or 0,
		guid = GuidString(low, high),
		typeFlags = tonumber(typeFlags) or 0,
		vtable = tonumber(vtable) or 0,
		isCurrentTarget = BoolResult(isCurrentTarget),
	}
end

function XShowcase:BuildCGObjectText(maxRows)
	maxRows = maxRows or 40
	local snapshot = self:RefreshCGObjectSnapshot()
	local lines = { "CGObject Showcase", "" }

	if not snapshot.available then
		lines[#lines + 1] = "CGObject Lua API unavailable."
		lines[#lines + 1] = tostring(snapshot.error or "No detail.")
		return table.concat(lines, "\n")
	end

	lines[#lines + 1] = "Native owner: ObjectClient / CGObject / CGGameUI"
	lines[#lines + 1] = "Read-only: yes"
	lines[#lines + 1] = "Snapshot count: " .. tostring(snapshot.count)
	lines[#lines + 1] = "Snapshot cap hit: " .. tostring(snapshot.truncated == true)
	if snapshot.currentTargetLow and snapshot.currentTargetHigh then
		lines[#lines + 1] = "Current target GUID: " .. GuidString(snapshot.currentTargetLow, snapshot.currentTargetHigh)
	else
		lines[#lines + 1] = "Current target GUID: none"
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "Lua API:"
	lines[#lines + 1] = "  Uau335x_ObjectClient__RefreshCGObjectSnapshot()"
	lines[#lines + 1] = "  Uau335x_ObjectClient__GetCGObjectSnapshotCount()"
	lines[#lines + 1] = "  Uau335x_ObjectClient__GetCGObjectSnapshotEntry(index)"
	lines[#lines + 1] = "  Uau335x_ObjectClient__WasCGObjectSnapshotTruncated()"
	lines[#lines + 1] = "  Uau335x_CGGameUI__GetCurrentTargetGuid()"
	lines[#lines + 1] = ""
	lines[#lines + 1] = string.format("%-4s %-10s %-10s %-8s %-10s %s", "#", "TYPE", "VTABLE", "TARGET", "GUID", "NAME")
	lines[#lines + 1] = string.rep("-", 88)

	local shown = math.min(snapshot.count, maxRows)
	for i = 1, shown do
		local entry = self:GetCGObjectSnapshotEntry(i)
		if entry then
			lines[#lines + 1] = string.format(
				"%-4d 0x%s 0x%s %-8s %s %s",
				i,
				Hex32(entry.typeFlags),
				Hex32(entry.vtable),
				entry.isCurrentTarget and "yes" or "no",
				entry.guid,
				entry.name ~= "" and entry.name or "<unnamed>"
			)
		end
	end

	if snapshot.count > shown then
		lines[#lines + 1] = ""
		lines[#lines + 1] = string.format("... %d more CGObjects not shown in this view.", snapshot.count - shown)
	end

	return table.concat(lines, "\n")
end

function XShowcase:ShowCGObjectShowcase()
	if self.SetOutputText then
		self:SetOutputText(self:BuildCGObjectText(40))
	end
	if self.RefreshMainWindow then
		self:RefreshMainWindow()
	end
end
