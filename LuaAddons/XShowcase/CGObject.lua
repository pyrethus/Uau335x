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

local OBJECT_TYPE_BITS = {
	{ bit = 0x00000001, name = "OBJECT" },
	{ bit = 0x00000002, name = "ITEM" },
	{ bit = 0x00000004, name = "CONTAINER" },
	{ bit = 0x00000008, name = "UNIT" },
	{ bit = 0x00000010, name = "PLAYER" },
	{ bit = 0x00000020, name = "GAMEOBJECT" },
	{ bit = 0x00000040, name = "DYNAMICOBJECT" },
	{ bit = 0x00000080, name = "CORPSE" },
}

local CREATURE_TYPE_NAMES = {
	[0] = "NONE",
	[1] = "BEAST",
	[2] = "DRAGONKIN",
	[3] = "DEMON",
	[4] = "ELEMENTAL",
	[5] = "GIANT",
	[6] = "UNDEAD",
	[7] = "HUMANOID",
	[8] = "CRITTER",
	[9] = "MECHANICAL",
	[10] = "NOT_SPECIFIED",
	[11] = "TOTEM",
	[12] = "NON_COMBAT_PET",
	[13] = "GAS_CLOUD",
}

local function MaskHas(mask, bit)
	mask = tonumber(mask) or 0
	bit = tonumber(bit) or 0
	if mask <= 0 or bit <= 0 then
		return false
	end
	return (mask % (bit * 2)) >= bit
end

local function TypeFlagsToKind(mask)
	mask = tonumber(mask) or 0
	local remaining = mask
	local names = {}
	for i = 1, #OBJECT_TYPE_BITS do
		local item = OBJECT_TYPE_BITS[i]
		if MaskHas(mask, item.bit) then
			names[#names + 1] = item.name
			remaining = remaining - item.bit
		end
	end
	if remaining > 0 then
		names[#names + 1] = "UNKNOWN:0x" .. Hex32(remaining)
	end
	if #names == 0 then
		return "none"
	end
	return table.concat(names, "|")
end

local function CreatureTypeIdToName(id)
	id = tonumber(id)
	if not id then
		return ""
	end
	return CREATURE_TYPE_NAMES[id] or ("UNKNOWN:" .. tostring(id))
end

local function RelationToText(hasReaction, reaction)
	if not BoolResult(hasReaction) then
		return ""
	end
	reaction = tonumber(reaction)
	if not reaction then
		return "unknown"
	end
	if reaction <= 1 then
		return "enemy"
	end
	if reaction >= 4 then
		return "friend"
	end
	return "neutral"
end

function XShowcase:CGObjectTypeFlagsToKind(mask)
	return TypeFlagsToKind(mask)
end

function XShowcase:CGUnitCreatureTypeIdToName(id)
	return CreatureTypeIdToName(id)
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
	local ok, name, low, high, typeFlags, vtable, isCurrentTarget,
		canTarget, hasReactionToPlayer, reactionToPlayer,
		isEnemyToPlayer, isFriendToPlayer, playerCanAttack, playerCanAssist,
		hasCreatureTypeId, creatureTypeId,
		hasPosition, x, y, z,
		hasDistanceToPlayer, distanceSquaredToPlayer, distanceToPlayer =
		SafeCall(_G.Uau335x_ObjectClient__GetCGObjectSnapshotEntry, index)
	if not ok or name == nil then
		return nil
	end
	local hasReaction = BoolResult(hasReactionToPlayer)
	local reaction = tonumber(reactionToPlayer)
	local hasCreatureType = BoolResult(hasCreatureTypeId)
	local creatureType = tonumber(creatureTypeId)
	local positionAvailable = BoolResult(hasPosition)
	local distanceAvailable = BoolResult(hasDistanceToPlayer)
	local posX = tonumber(x)
	local posY = tonumber(y)
	local posZ = tonumber(z)
	local distSquared = tonumber(distanceSquaredToPlayer)
	local dist = tonumber(distanceToPlayer)
	return {
		index = index,
		name = tostring(name or ""),
		guidLow = tonumber(low) or 0,
		guidHigh = tonumber(high) or 0,
		guid = GuidString(low, high),
		typeFlags = tonumber(typeFlags) or 0,
		kind = TypeFlagsToKind(typeFlags),
		vtable = tonumber(vtable) or 0,
		isCurrentTarget = BoolResult(isCurrentTarget),
		canTarget = BoolResult(canTarget),
		hasReactionToPlayer = hasReaction,
		reactionToPlayer = reaction,
		relationToPlayer = RelationToText(hasReaction, reaction),
		isEnemyToPlayer = BoolResult(isEnemyToPlayer),
		isFriendToPlayer = BoolResult(isFriendToPlayer),
		playerCanAttack = BoolResult(playerCanAttack),
		playerCanAssist = BoolResult(playerCanAssist),
		hasCreatureTypeId = hasCreatureType,
		creatureTypeId = creatureType,
		creatureTypeName = hasCreatureType and CreatureTypeIdToName(creatureType) or "",
		hasPosition = positionAvailable,
		x = positionAvailable and posX or nil,
		y = positionAvailable and posY or nil,
		z = positionAvailable and posZ or nil,
		hasDistanceToPlayer = distanceAvailable,
		distanceSquaredToPlayer = distanceAvailable and distSquared or nil,
		distanceToPlayer = distanceAvailable and dist or nil,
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
	lines[#lines + 1] = "  Uau335x_ObjectClient__GetActivePlayerGuid()"
	lines[#lines + 1] = ""
	lines[#lines + 1] = string.format("%-4s %-10s %-22s %-10s %-4s %-4s %-6s %-5s %-6s %-6s %-6s %-16s %s", "#", "TYPE", "KIND", "VTABLE", "SEL", "TGT", "REACT", "ENEMY", "FRIEND", "ATTACK", "ASSIST", "GUID", "NAME")
	lines[#lines + 1] = string.rep("-", 154)

	local shown = math.min(snapshot.count, maxRows)
	for i = 1, shown do
		local entry = self:GetCGObjectSnapshotEntry(i)
		if entry then
			local react = entry.hasReactionToPlayer and tostring(entry.reactionToPlayer) or ""
			lines[#lines + 1] = string.format(
				"%-4d 0x%s %-22s 0x%s %-4s %-4s %-6s %-5s %-6s %-6s %-6s %s %s",
				i,
				Hex32(entry.typeFlags),
				tostring(entry.kind or ""),
				Hex32(entry.vtable),
				entry.isCurrentTarget and "yes" or "no",
				entry.canTarget and "yes" or "no",
				react,
				entry.isEnemyToPlayer and "yes" or "no",
				entry.isFriendToPlayer and "yes" or "no",
				entry.playerCanAttack and "yes" or "no",
				entry.playerCanAssist and "yes" or "no",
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
