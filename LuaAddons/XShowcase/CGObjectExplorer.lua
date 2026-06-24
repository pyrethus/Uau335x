local addonName, ns = ...
local XShowcase = ns.addon

local MAX_RENDERED_ROWS = 160
local ROW_HEIGHT = 18

local function CreateButton(parent, text, width, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetWidth(width or 100)
	button:SetHeight(22)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	return button
end

local function CreateLabel(parent, text, anchor, x, y)
	local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetText(text or "")
	if anchor then
		label:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", x or 0, y or 2)
	end
	label:SetJustifyH("LEFT")
	return label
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

local function ParseNumber(text)
	text = tostring(text or "")
	text = text:gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" then
		return nil
	end
	local hex = text:match("^0[xX]([0-9a-fA-F]+)$") or text:match("^([0-9a-fA-F]+)[hH]$")
	if hex then
		return tonumber(hex, 16)
	end
	return tonumber(text)
end

local function Lower(text)
	return string.lower(tostring(text or ""))
end

local function EnsureEntries(addon)
	local snapshot = addon.cgObjectSnapshot
	if not snapshot or not snapshot.available then
		snapshot = addon:RefreshCGObjectSnapshot()
	end
	if not snapshot.available then
		return snapshot
	end
	if snapshot.entriesLoaded then
		return snapshot
	end

	snapshot.entries = {}
	snapshot.typeCounts = {}
	snapshot.vtableCounts = {}
	for i = 1, snapshot.count do
		local entry = addon:GetCGObjectSnapshotEntry(i)
		if entry then
			snapshot.entries[#snapshot.entries + 1] = entry
			snapshot.typeCounts[entry.typeFlags] = (snapshot.typeCounts[entry.typeFlags] or 0) + 1
			snapshot.vtableCounts[entry.vtable] = (snapshot.vtableCounts[entry.vtable] or 0) + 1
		end
	end
	snapshot.entriesLoaded = true
	return snapshot
end

local function CountKeys(tbl)
	local count = 0
	for _ in pairs(tbl or {}) do
		count = count + 1
	end
	return count
end

local function TopCounts(tbl, limit)
	local rows = {}
	for key, count in pairs(tbl or {}) do
		rows[#rows + 1] = { key = key, count = count }
	end
	table.sort(rows, function(a, b)
		if a.count == b.count then
			return a.key < b.key
		end
		return a.count > b.count
	end)
	local parts = {}
	limit = math.min(limit or 4, #rows)
	for i = 1, limit do
		parts[#parts + 1] = "0x" .. Hex32(rows[i].key) .. "=" .. tostring(rows[i].count)
	end
	return table.concat(parts, ", ")
end

local function EntryMatches(entry, filters)
	if filters.name ~= "" and not string.find(Lower(entry.name), filters.name, 1, true) then
		return false
	end
	if filters.typeValue and entry.typeFlags ~= filters.typeValue then
		return false
	end
	if filters.vtableValue and entry.vtable ~= filters.vtableValue then
		return false
	end
	if filters.currentOnly and not entry.isCurrentTarget then
		return false
	end
	return true
end

function XShowcase:FilterCGObjectEntries()
	local frame = self.CGObjectExplorer
	local snapshot = EnsureEntries(self)
	local result = {
		available = snapshot and snapshot.available,
		entries = {},
		count = snapshot and snapshot.count or 0,
		truncated = snapshot and snapshot.truncated,
		error = snapshot and snapshot.error,
	}
	if not result.available then
		return result
	end

	local filters = {
		name = Lower(frame and frame.NameFilter and frame.NameFilter:GetText() or ""),
		typeValue = ParseNumber(frame and frame.TypeFilter and frame.TypeFilter:GetText() or ""),
		vtableValue = ParseNumber(frame and frame.VTableFilter and frame.VTableFilter:GetText() or ""),
		currentOnly = frame and frame.CurrentOnly and frame.CurrentOnly:GetChecked() and true or false,
	}

	for i = 1, #(snapshot.entries or {}) do
		local entry = snapshot.entries[i]
		if EntryMatches(entry, filters) then
			result.entries[#result.entries + 1] = entry
		end
	end

	result.uniqueTypes = CountKeys(snapshot.typeCounts)
	result.uniqueVTables = CountKeys(snapshot.vtableCounts)
	result.topTypes = TopCounts(snapshot.typeCounts, 5)
	result.topVTables = TopCounts(snapshot.vtableCounts, 5)
	return result
end

local function SetColumnText(row, index, text)
	row.Columns[index]:SetText(text or "")
end

function XShowcase:RenderCGObjectExplorer()
	local frame = self.CGObjectExplorer
	if not frame then
		return
	end

	local result = self:FilterCGObjectEntries()
	if not result.available then
		frame.Status:SetText("CGObject API unavailable: " .. tostring(result.error or "no detail"))
		frame.ClusterText:SetText("")
		for i = 1, #frame.Rows do
			frame.Rows[i]:Hide()
		end
		return
	end

	local rendered = math.min(#result.entries, MAX_RENDERED_ROWS)
	frame.Status:SetText(string.format(
		"Snapshot: %d objects | matched: %d | shown: %d | cap hit: %s | unique types: %d | unique vtables: %d",
		result.count or 0,
		#result.entries,
		rendered,
		tostring(result.truncated == true),
		result.uniqueTypes or 0,
		result.uniqueVTables or 0
	))
	frame.ClusterText:SetText("Top types: " .. tostring(result.topTypes or "none") .. "\nTop vtables: " .. tostring(result.topVTables or "none"))

	for i = 1, MAX_RENDERED_ROWS do
		local row = frame.Rows[i]
		local entry = result.entries[i]
		if entry then
			SetColumnText(row, 1, tostring(entry.index))
			SetColumnText(row, 2, "0x" .. Hex32(entry.typeFlags))
			SetColumnText(row, 3, tostring(entry.kind or ""))
			SetColumnText(row, 4, "0x" .. Hex32(entry.vtable))
			SetColumnText(row, 5, entry.isCurrentTarget and "yes" or "no")
			SetColumnText(row, 6, entry.guid)
			SetColumnText(row, 7, entry.name ~= "" and entry.name or "<unnamed>")
			row:Show()
		else
			row:Hide()
		end
	end

	frame.ScrollChild:SetHeight(math.max(rendered * ROW_HEIGHT + 24, 220))
end

function XShowcase:RefreshCGObjectExplorer()
	self:RefreshCGObjectSnapshot()
	if self.cgObjectSnapshot then
		self.cgObjectSnapshot.entriesLoaded = false
	end
	self:RenderCGObjectExplorer()
end

function XShowcase:CreateCGObjectExplorer()
	if self.CGObjectExplorer then
		return self.CGObjectExplorer
	end

	local frame = CreateFrame("Frame", "XShowcase_CGObjectExplorer", UIParent)
	self.CGObjectExplorer = frame
	frame:SetWidth(960)
	frame:SetHeight(620)
	frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	frame:SetFrameStrata("DIALOG")
	frame:SetFrameLevel(30)
	frame:SetToplevel(true)
	frame:SetMovable(true)
	if frame.SetResizable then
		frame:SetResizable(true)
	end
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnMouseDown", function(self) self:Raise() end)
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	frame:SetBackdropColor(0.03, 0.035, 0.045, 0.98)
	frame:SetBackdropBorderColor(0.45, 0.6, 0.75, 1)

	frame.Title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	frame.Title:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -12)
	frame.Title:SetText("CGObject Explorer")

	frame.Close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	frame.Close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)

	frame.RefreshButton = CreateButton(frame, "Refresh", 86, function() XShowcase:RefreshCGObjectExplorer() end)
	frame.RefreshButton:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -48)

	frame.ApplyButton = CreateButton(frame, "Apply Filters", 104, function() XShowcase:RenderCGObjectExplorer() end)
	frame.ApplyButton:SetPoint("LEFT", frame.RefreshButton, "RIGHT", 8, 0)

	frame.CopyButton = CreateButton(frame, "Copy Text View", 118, function()
		if XShowcase.OpenCopyDialog then
			XShowcase:OpenCopyDialog("CGObject text view", XShowcase:BuildCGObjectText(80))
		end
	end)
	frame.CopyButton:SetPoint("LEFT", frame.ApplyButton, "RIGHT", 8, 0)

	frame.NameFilter = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
	frame.NameFilter:SetWidth(210)
	frame.NameFilter:SetHeight(22)
	frame.NameFilter:SetAutoFocus(false)
	frame.NameFilter:SetPoint("TOPLEFT", frame.RefreshButton, "BOTTOMLEFT", 0, -22)
	frame.NameFilter:SetScript("OnEnterPressed", function(self) self:ClearFocus(); XShowcase:RenderCGObjectExplorer() end)
	frame.NameFilter:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	CreateLabel(frame, "Name contains", frame.NameFilter, 0, 2)

	frame.TypeFilter = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
	frame.TypeFilter:SetWidth(110)
	frame.TypeFilter:SetHeight(22)
	frame.TypeFilter:SetAutoFocus(false)
	frame.TypeFilter:SetPoint("LEFT", frame.NameFilter, "RIGHT", 18, 0)
	frame.TypeFilter:SetScript("OnEnterPressed", function(self) self:ClearFocus(); XShowcase:RenderCGObjectExplorer() end)
	frame.TypeFilter:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	CreateLabel(frame, "Type exact", frame.TypeFilter, 0, 2)

	frame.VTableFilter = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
	frame.VTableFilter:SetWidth(110)
	frame.VTableFilter:SetHeight(22)
	frame.VTableFilter:SetAutoFocus(false)
	frame.VTableFilter:SetPoint("LEFT", frame.TypeFilter, "RIGHT", 18, 0)
	frame.VTableFilter:SetScript("OnEnterPressed", function(self) self:ClearFocus(); XShowcase:RenderCGObjectExplorer() end)
	frame.VTableFilter:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	CreateLabel(frame, "VTable exact", frame.VTableFilter, 0, 2)

	frame.CurrentOnly = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
	frame.CurrentOnly:SetWidth(24)
	frame.CurrentOnly:SetHeight(24)
	frame.CurrentOnly:SetPoint("LEFT", frame.VTableFilter, "RIGHT", 24, 0)
	frame.CurrentOnly:SetScript("OnClick", function() XShowcase:RenderCGObjectExplorer() end)
	frame.CurrentOnlyLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.CurrentOnlyLabel:SetPoint("LEFT", frame.CurrentOnly, "RIGHT", 2, 0)
	frame.CurrentOnlyLabel:SetText("current target only")

	frame.Status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.Status:SetPoint("TOPLEFT", frame.NameFilter, "BOTTOMLEFT", 0, -10)
	frame.Status:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
	frame.Status:SetJustifyH("LEFT")
	frame.Status:SetText("Refresh to load CGObject snapshot.")

	frame.ClusterText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	frame.ClusterText:SetPoint("TOPLEFT", frame.Status, "BOTTOMLEFT", 0, -4)
	frame.ClusterText:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
	frame.ClusterText:SetJustifyH("LEFT")
	frame.ClusterText:SetText("")

	frame.Header = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.Header:SetPoint("TOPLEFT", frame.ClusterText, "BOTTOMLEFT", 0, -12)
	frame.Header:SetText("#      TYPE        KIND                    VTABLE      TARGET    GUID              NAME")
	frame.Header:SetJustifyH("LEFT")

	frame.Scroll = CreateFrame("ScrollFrame", "XShowcase_CGObjectExplorerScroll", frame, "UIPanelScrollFrameTemplate")
	frame.Scroll:SetPoint("TOPLEFT", frame.Header, "BOTTOMLEFT", 0, -6)
	frame.Scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -34, 18)

	frame.ScrollChild = CreateFrame("Frame", nil, frame.Scroll)
	frame.ScrollChild:SetWidth(880)
	frame.ScrollChild:SetHeight(400)
	frame.Scroll:SetScrollChild(frame.ScrollChild)

	frame.Rows = {}
	local widths = { 44, 90, 210, 90, 62, 150, 320 }
	for i = 1, MAX_RENDERED_ROWS do
		local row = CreateFrame("Frame", nil, frame.ScrollChild)
		row:SetHeight(ROW_HEIGHT)
		row:SetWidth(880)
		if i == 1 then
			row:SetPoint("TOPLEFT", frame.ScrollChild, "TOPLEFT", 0, 0)
		else
			row:SetPoint("TOPLEFT", frame.Rows[i - 1], "BOTTOMLEFT", 0, 0)
		end
		row.Columns = {}
		local previous = nil
		for j = 1, #widths do
			local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			fs:SetWidth(widths[j])
			fs:SetHeight(ROW_HEIGHT)
			fs:SetJustifyH("LEFT")
			if previous then
				fs:SetPoint("LEFT", previous, "RIGHT", 4, 0)
			else
				fs:SetPoint("LEFT", row, "LEFT", 0, 0)
			end
			row.Columns[j] = fs
			previous = fs
		end
		row:Hide()
		frame.Rows[i] = row
	end

	frame:SetScript("OnSizeChanged", function(self, width)
		if self.ScrollChild then
			self.ScrollChild:SetWidth(width - 80)
		end
	end)

	frame:Hide()
	return frame
end

function XShowcase:OpenCGObjectExplorer()
	local frame = self:CreateCGObjectExplorer()
	frame:Show()
	frame:Raise()
	self:RefreshCGObjectExplorer()
	return frame
end
