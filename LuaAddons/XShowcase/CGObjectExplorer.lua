local addonName, ns = ...
local XShowcase = ns.addon

local MAX_RENDERED_ROWS = 160
local ROW_HEIGHT = 18
local FILTER_ROW_HEIGHT = 28
local EXPLORER_WIDTH = 1180
local EXPLORER_HEIGHT = 700
local TABLE_COLUMN_GAP = 4
local DEFAULT_SOURCE_MODE = "manual"

local SOURCE_MODES = {
	{ key = "manual", label = "Manual Snapshot", interval = nil },
	{ key = "live025", label = "Live: 0.25s", interval = 0.25 },
	{ key = "live050", label = "Live: 0.5s", interval = 0.50 },
	{ key = "live100", label = "Live: 1s", interval = 1.00 },
}

local SOURCE_MODE_BY_KEY = {}
for i = 1, #SOURCE_MODES do
	SOURCE_MODE_BY_KEY[SOURCE_MODES[i].key] = SOURCE_MODES[i]
end

local TABLE_COLUMNS = {
	{ key = "index", label = "#", width = 34, copyWidth = 4, justify = "LEFT" },
	{ key = "type", label = "TYPE", width = 82, copyWidth = 10, justify = "LEFT" },
	{ key = "kind", label = "KIND", width = 150, copyWidth = 18, justify = "LEFT" },
	{ key = "creature", label = "CREATURE", width = 112, copyWidth = 16, justify = "LEFT" },
	{ key = "distance", label = "DIST", width = 60, copyWidth = 8, justify = "RIGHT" },
	{ key = "distanceSquared", label = "DIST2", width = 86, copyWidth = 10, justify = "RIGHT", hiddenByDefault = true },
	{ key = "x", label = "X", width = 72, copyWidth = 9, justify = "RIGHT" },
	{ key = "y", label = "Y", width = 72, copyWidth = 9, justify = "RIGHT" },
	{ key = "z", label = "Z", width = 72, copyWidth = 9, justify = "RIGHT" },
	{ key = "vtable", label = "VTABLE", width = 86, copyWidth = 10, justify = "LEFT" },
	{ key = "selected", label = "SEL", width = 34, copyWidth = 3, justify = "CENTER" },
	{ key = "targetable", label = "TGT", width = 34, copyWidth = 3, justify = "CENTER" },
	{ key = "reaction", label = "REACT", width = 48, copyWidth = 5, justify = "CENTER" },
	{ key = "relation", label = "REL", width = 70, copyWidth = 7, justify = "LEFT" },
	{ key = "enemy", label = "ENEMY", width = 52, copyWidth = 5, justify = "CENTER" },
	{ key = "friend", label = "FRIEND", width = 58, copyWidth = 6, justify = "CENTER" },
	{ key = "attack", label = "ATTACK", width = 58, copyWidth = 6, justify = "CENTER" },
	{ key = "assist", label = "ASSIST", width = 58, copyWidth = 6, justify = "CENTER" },
	{ key = "guid", label = "GUID", width = 150, copyWidth = 16, justify = "LEFT" },
	{ key = "name", label = "NAME", width = 300, copyWidth = 0, justify = "LEFT" },
}

local function TableColumnKey(column, index)
	return column.key or column.label or tostring(index)
end

local function GetAllTableWidth()
	local width = 0
	for i = 1, #TABLE_COLUMNS do
		width = width + TABLE_COLUMNS[i].width
		if i > 1 then
			width = width + TABLE_COLUMN_GAP
		end
	end
	return width
end

local TABLE_ROW_WIDTH = GetAllTableWidth()

local function EnsureExplorerSettings(addon)
	addon = addon or XShowcase
	local db = addon and addon.db or XShowcaseDB
	if db then
		db.cgObjectExplorer = db.cgObjectExplorer or {}
		return db.cgObjectExplorer
	end
	addon.cgObjectExplorerSettings = addon.cgObjectExplorerSettings or {}
	return addon.cgObjectExplorerSettings
end

local function GetSourceMode(addon)
	local settings = EnsureExplorerSettings(addon)
	local key = settings.sourceMode or DEFAULT_SOURCE_MODE
	if not SOURCE_MODE_BY_KEY[key] then
		key = DEFAULT_SOURCE_MODE
		settings.sourceMode = key
	end
	return key, SOURCE_MODE_BY_KEY[key]
end

local function SetSourceMode(addon, key)
	local settings = EnsureExplorerSettings(addon)
	if not SOURCE_MODE_BY_KEY[key] then
		key = DEFAULT_SOURCE_MODE
	end
	settings.sourceMode = key
	return key, SOURCE_MODE_BY_KEY[key]
end

local function EnsureColumnConfig(addon)
	local root = EnsureExplorerSettings(addon)
	root.columns = root.columns or {}
	local columns = root.columns
	local anyVisible = false
	for i = 1, #TABLE_COLUMNS do
		local column = TABLE_COLUMNS[i]
		local key = TableColumnKey(column, i)
		if columns[key] == nil then
			columns[key] = column.hiddenByDefault ~= true
		end
		if columns[key] then
			anyVisible = true
		end
	end
	if not anyVisible then
		columns.name = true
	end
	return columns
end

local function ResetColumnConfig(addon)
	local columns = EnsureColumnConfig(addon)
	for i = 1, #TABLE_COLUMNS do
		local column = TABLE_COLUMNS[i]
		columns[TableColumnKey(column, i)] = column.hiddenByDefault ~= true
	end
end

local function IsColumnVisible(addon, column, index)
	local columns = EnsureColumnConfig(addon)
	return columns[TableColumnKey(column, index)] ~= false
end

local function GetVisibleTableWidth(addon)
	local width = 0
	local visible = 0
	for i = 1, #TABLE_COLUMNS do
		local column = TABLE_COLUMNS[i]
		if IsColumnVisible(addon, column, i) then
			if visible > 0 then
				width = width + TABLE_COLUMN_GAP
			end
			width = width + column.width
			visible = visible + 1
		end
	end
	return math.max(width, 1)
end

local KIND_BITS = {
	{ key = "object", bit = 0x00000001, label = "OBJECT", short = "OBJ" },
	{ key = "item", bit = 0x00000002, label = "ITEM", short = "ITEM" },
	{ key = "container", bit = 0x00000004, label = "CONTAINER", short = "CONT" },
	{ key = "unit", bit = 0x00000008, label = "UNIT", short = "UNIT" },
	{ key = "player", bit = 0x00000010, label = "PLAYER", short = "PLAYER" },
	{ key = "gameobject", bit = 0x00000020, label = "GAMEOBJECT", short = "GO" },
	{ key = "dynamicobject", bit = 0x00000040, label = "DYNAMICOBJECT", short = "DYN" },
	{ key = "corpse", bit = 0x00000080, label = "CORPSE", short = "CORPSE" },
}

local FIELD_DEFS = {
	{ key = "name", label = "Name", valueKind = "text", ops = {
		{ key = "contains", label = "contains" },
		{ key = "notContains", label = "not contains" },
		{ key = "equals", label = "equals" },
	} },
	{ key = "guid", label = "GUID", valueKind = "text", ops = {
		{ key = "equals", label = "equals" },
		{ key = "startsWith", label = "starts with" },
		{ key = "contains", label = "contains" },
	} },
	{ key = "type", label = "TypeFlags", valueKind = "number", ops = {
		{ key = "equals", label = "equals" },
		{ key = "hasAll", label = "has all bits" },
		{ key = "hasAny", label = "has any bits" },
		{ key = "hasNone", label = "has none bits" },
	} },
	{ key = "kind", label = "Kind", valueKind = "kind", ops = {
		{ key = "hasAny", label = "has any" },
		{ key = "hasAll", label = "has all" },
		{ key = "hasNone", label = "has none" },
		{ key = "isExactly", label = "is exactly" },
	} },
	{ key = "creatureType", label = "CreatureType", valueKind = "text", ops = {
		{ key = "contains", label = "contains" },
		{ key = "notContains", label = "not contains" },
		{ key = "equals", label = "equals" },
	} },
	{ key = "creatureTypeId", label = "CreatureTypeId", valueKind = "number", ops = {
		{ key = "equals", label = "equals" },
		{ key = "notEquals", label = "not equals" },
		{ key = "lessThan", label = "less than" },
		{ key = "atMost", label = "at most" },
		{ key = "greaterThan", label = "greater than" },
		{ key = "atLeast", label = "at least" },
	} },
	{ key = "hasPosition", label = "HasPosition", valueKind = "none", ops = {
		{ key = "isTrue", label = "is true" },
		{ key = "isFalse", label = "is false" },
	} },
	{ key = "distance", label = "Distance", valueKind = "number", ops = {
		{ key = "lessThan", label = "less than" },
		{ key = "atMost", label = "at most" },
		{ key = "greaterThan", label = "greater than" },
		{ key = "atLeast", label = "at least" },
		{ key = "equals", label = "equals" },
	} },
	{ key = "distanceSquared", label = "Distance2", valueKind = "number", ops = {
		{ key = "lessThan", label = "less than" },
		{ key = "atMost", label = "at most" },
		{ key = "greaterThan", label = "greater than" },
		{ key = "atLeast", label = "at least" },
		{ key = "equals", label = "equals" },
	} },
	{ key = "x", label = "X", valueKind = "number", ops = {
		{ key = "lessThan", label = "less than" },
		{ key = "atMost", label = "at most" },
		{ key = "greaterThan", label = "greater than" },
		{ key = "atLeast", label = "at least" },
		{ key = "equals", label = "equals" },
	} },
	{ key = "y", label = "Y", valueKind = "number", ops = {
		{ key = "lessThan", label = "less than" },
		{ key = "atMost", label = "at most" },
		{ key = "greaterThan", label = "greater than" },
		{ key = "atLeast", label = "at least" },
		{ key = "equals", label = "equals" },
	} },
	{ key = "z", label = "Z", valueKind = "number", ops = {
		{ key = "lessThan", label = "less than" },
		{ key = "atMost", label = "at most" },
		{ key = "greaterThan", label = "greater than" },
		{ key = "atLeast", label = "at least" },
		{ key = "equals", label = "equals" },
	} },
	{ key = "vtable", label = "VTable", valueKind = "number", ops = {
		{ key = "equals", label = "equals" },
		{ key = "notEquals", label = "not equals" },
	} },
	{ key = "target", label = "CurrentTarget", valueKind = "none", ops = {
		{ key = "isTrue", label = "is true" },
		{ key = "isFalse", label = "is false" },
	} },
	{ key = "canTarget", label = "Targetable", valueKind = "none", ops = {
		{ key = "isTrue", label = "is true" },
		{ key = "isFalse", label = "is false" },
	} },
	{ key = "reaction", label = "Reaction", valueKind = "number", ops = {
		{ key = "equals", label = "equals" },
		{ key = "notEquals", label = "not equals" },
		{ key = "lessThan", label = "less than" },
		{ key = "atMost", label = "at most" },
		{ key = "greaterThan", label = "greater than" },
		{ key = "atLeast", label = "at least" },
	} },
	{ key = "enemy", label = "Enemy", valueKind = "none", ops = {
		{ key = "isTrue", label = "is true" },
		{ key = "isFalse", label = "is false" },
	} },
	{ key = "friend", label = "Friend", valueKind = "none", ops = {
		{ key = "isTrue", label = "is true" },
		{ key = "isFalse", label = "is false" },
	} },
	{ key = "attack", label = "CanAttack", valueKind = "none", ops = {
		{ key = "isTrue", label = "is true" },
		{ key = "isFalse", label = "is false" },
	} },
	{ key = "assist", label = "CanAssist", valueKind = "none", ops = {
		{ key = "isTrue", label = "is true" },
		{ key = "isFalse", label = "is false" },
	} },
}

local FIELD_INDEX_BY_KEY = {}
for i = 1, #FIELD_DEFS do
	FIELD_INDEX_BY_KEY[FIELD_DEFS[i].key] = i
end

local function CreateButton(parent, text, width, onClick, onRightClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetWidth(width or 100)
	button:SetHeight(22)
	button:SetText(text)
	if onRightClick then
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:SetScript("OnClick", function(self, mouseButton)
			if mouseButton == "RightButton" then
				onRightClick(self)
			elseif onClick then
				onClick(self)
			end
		end)
	else
		button:SetScript("OnClick", onClick)
	end
	return button
end

local function CreateFilterEditBox(parent, width)
	local edit = CreateFrame("EditBox", nil, parent)
	edit:SetWidth(width or 160)
	edit:SetHeight(20)
	edit:SetAutoFocus(false)
	edit:SetFontObject(GameFontHighlightSmall)
	edit:SetTextInsets(6, 6, 0, 0)
	edit:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 8,
		edgeSize = 8,
		insets = { left = 2, right = 2, top = 2, bottom = 2 },
	})
	edit:SetBackdropColor(0, 0, 0, 0.55)
	edit:SetBackdropBorderColor(0.28, 0.28, 0.28, 0.85)
	return edit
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

local function Track(frame, control)
	frame.FilterControls = frame.FilterControls or {}
	frame.FilterControls[#frame.FilterControls + 1] = control
	return control
end

local function HideFilterControls(frame)
	for i = 1, #(frame.FilterControls or {}) do
		frame.FilterControls[i]:Hide()
	end
	frame.FilterControls = {}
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

local function MaskHas(mask, bit)
	mask = tonumber(mask) or 0
	bit = tonumber(bit) or 0
	if mask <= 0 or bit <= 0 then
		return false
	end
	return (mask % (bit * 2)) >= bit
end

local function AnyBits(mask, bits)
	for i = 1, #KIND_BITS do
		local bit = KIND_BITS[i].bit
		if MaskHas(bits, bit) and MaskHas(mask, bit) then
			return true
		end
	end
	return false
end

local function AllBits(mask, bits)
	local selected = false
	for i = 1, #KIND_BITS do
		local bit = KIND_BITS[i].bit
		if MaskHas(bits, bit) then
			selected = true
			if not MaskHas(mask, bit) then
				return false
			end
		end
	end
	return selected
end

local function NoneBits(mask, bits)
	return not AnyBits(mask, bits)
end

local function BitsFromRule(rule)
	local bits = 0
	for i = 1, #KIND_BITS do
		local item = KIND_BITS[i]
		if rule.bits and rule.bits[item.key] then
			bits = bits + item.bit
		end
	end
	return bits
end

local function HasAnyKindSelection(rule)
	for i = 1, #KIND_BITS do
		if rule.bits and rule.bits[KIND_BITS[i].key] then
			return true
		end
	end
	return false
end

local function GetFieldDef(key)
	return FIELD_DEFS[FIELD_INDEX_BY_KEY[key] or 1]
end

local function GetOpDef(fieldDef, opKey)
	for i = 1, #(fieldDef.ops or {}) do
		if fieldDef.ops[i].key == opKey then
			return fieldDef.ops[i], i
		end
	end
	return fieldDef.ops[1], 1
end

local function NormalizeRule(rule)
	rule.field = rule.field or "name"
	local fieldDef = GetFieldDef(rule.field)
	if not FIELD_INDEX_BY_KEY[rule.field] then
		rule.field = fieldDef.key
	end
	local opDef = GetOpDef(fieldDef, rule.op)
	rule.op = opDef.key
	rule.value = rule.value or ""
	rule.bits = rule.bits or {}
	return fieldDef, opDef
end

local function NewRule()
	return { field = "name", op = "contains", value = "", bits = {} }
end

local function EnsureFilterGroups(addon)
	addon.cgObjectFilterGroups = addon.cgObjectFilterGroups or { { rules = {} } }
	if #addon.cgObjectFilterGroups == 0 then
		addon.cgObjectFilterGroups[1] = { rules = {} }
	end
	return addon.cgObjectFilterGroups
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

local function RuleHasValue(rule, fieldDef)
	if fieldDef.valueKind == "none" then
		return true
	end
	if fieldDef.valueKind == "kind" then
		return HasAnyKindSelection(rule)
	end
	return tostring(rule.value or "") ~= ""
end

local function BooleanFieldMatches(value, opKey)
	if opKey == "isTrue" then
		return value == true
	elseif opKey == "isFalse" then
		return value ~= true
	end
	return true
end

local function NumberFieldMatches(value, ruleValue, opKey)
	if value == nil or ruleValue == nil then
		return false
	end
	if opKey == "equals" then
		return value == ruleValue
	elseif opKey == "notEquals" then
		return value ~= ruleValue
	elseif opKey == "lessThan" then
		return value < ruleValue
	elseif opKey == "atMost" then
		return value <= ruleValue
	elseif opKey == "greaterThan" then
		return value > ruleValue
	elseif opKey == "atLeast" then
		return value >= ruleValue
	end
	return true
end

local function RuleMatches(entry, rule)
	local fieldDef, opDef = NormalizeRule(rule)
	if not RuleHasValue(rule, fieldDef) then
		return true
	end

	if fieldDef.key == "name" then
		local haystack = Lower(entry.name)
		local needle = Lower(rule.value)
		if opDef.key == "contains" then
			return string.find(haystack, needle, 1, true) ~= nil
		elseif opDef.key == "notContains" then
			return string.find(haystack, needle, 1, true) == nil
		elseif opDef.key == "equals" then
			return haystack == needle
		end
	elseif fieldDef.key == "guid" then
		local haystack = Lower(entry.guid)
		local needle = Lower(rule.value):gsub("^0[xX]", "")
		if opDef.key == "equals" then
			return haystack == needle
		elseif opDef.key == "startsWith" then
			return string.sub(haystack, 1, string.len(needle)) == needle
		elseif opDef.key == "contains" then
			return string.find(haystack, needle, 1, true) ~= nil
		end
	elseif fieldDef.key == "type" then
		local value = ParseNumber(rule.value)
		if not value then
			return true
		end
		if opDef.key == "equals" then
			return entry.typeFlags == value
		elseif opDef.key == "hasAll" then
			return AllBits(entry.typeFlags, value)
		elseif opDef.key == "hasAny" then
			return AnyBits(entry.typeFlags, value)
		elseif opDef.key == "hasNone" then
			return NoneBits(entry.typeFlags, value)
		end
	elseif fieldDef.key == "kind" then
		local bits = BitsFromRule(rule)
		if bits == 0 then
			return true
		end
		if opDef.key == "hasAny" then
			return AnyBits(entry.typeFlags, bits)
		elseif opDef.key == "hasAll" then
			return AllBits(entry.typeFlags, bits)
		elseif opDef.key == "hasNone" then
			return NoneBits(entry.typeFlags, bits)
		elseif opDef.key == "isExactly" then
			return entry.typeFlags == bits
		end
	elseif fieldDef.key == "creatureType" then
		local haystack = Lower(entry.creatureTypeName)
		local needle = Lower(rule.value)
		if opDef.key == "contains" then
			return string.find(haystack, needle, 1, true) ~= nil
		elseif opDef.key == "notContains" then
			return string.find(haystack, needle, 1, true) == nil
		elseif opDef.key == "equals" then
			return haystack == needle
		end
	elseif fieldDef.key == "creatureTypeId" then
		local value = ParseNumber(rule.value)
		return NumberFieldMatches(entry.hasCreatureTypeId and entry.creatureTypeId or nil, value, opDef.key)
	elseif fieldDef.key == "hasPosition" then
		return BooleanFieldMatches(entry.hasPosition, opDef.key)
	elseif fieldDef.key == "distance" then
		local value = ParseNumber(rule.value)
		return NumberFieldMatches(entry.hasDistanceToPlayer and entry.distanceToPlayer or nil, value, opDef.key)
	elseif fieldDef.key == "distanceSquared" then
		local value = ParseNumber(rule.value)
		return NumberFieldMatches(entry.hasDistanceToPlayer and entry.distanceSquaredToPlayer or nil, value, opDef.key)
	elseif fieldDef.key == "x" then
		local value = ParseNumber(rule.value)
		return NumberFieldMatches(entry.hasPosition and entry.x or nil, value, opDef.key)
	elseif fieldDef.key == "y" then
		local value = ParseNumber(rule.value)
		return NumberFieldMatches(entry.hasPosition and entry.y or nil, value, opDef.key)
	elseif fieldDef.key == "z" then
		local value = ParseNumber(rule.value)
		return NumberFieldMatches(entry.hasPosition and entry.z or nil, value, opDef.key)
	elseif fieldDef.key == "vtable" then
		local value = ParseNumber(rule.value)
		if not value then
			return true
		end
		if opDef.key == "equals" then
			return entry.vtable == value
		elseif opDef.key == "notEquals" then
			return entry.vtable ~= value
		end
	elseif fieldDef.key == "target" then
		return BooleanFieldMatches(entry.isCurrentTarget, opDef.key)
	elseif fieldDef.key == "canTarget" then
		return BooleanFieldMatches(entry.canTarget, opDef.key)
	elseif fieldDef.key == "reaction" then
		local value = ParseNumber(rule.value)
		return NumberFieldMatches(entry.hasReactionToPlayer and entry.reactionToPlayer or nil, value, opDef.key)
	elseif fieldDef.key == "enemy" then
		return BooleanFieldMatches(entry.isEnemyToPlayer, opDef.key)
	elseif fieldDef.key == "friend" then
		return BooleanFieldMatches(entry.isFriendToPlayer, opDef.key)
	elseif fieldDef.key == "attack" then
		return BooleanFieldMatches(entry.playerCanAttack, opDef.key)
	elseif fieldDef.key == "assist" then
		return BooleanFieldMatches(entry.playerCanAssist, opDef.key)
	end

	return true
end

local function GroupMatches(entry, group)
	local rules = group.rules or {}
	if #rules == 0 then
		return true
	end
	for i = 1, #rules do
		if not RuleMatches(entry, rules[i]) then
			return false
		end
	end
	return true
end

local function EntryMatchesGroups(entry, groups)
	if not groups or #groups == 0 then
		return true
	end
	for i = 1, #groups do
		if GroupMatches(entry, groups[i]) then
			return true
		end
	end
	return false
end

function XShowcase:AddCGObjectFilterGroup()
	local groups = EnsureFilterGroups(self)
	groups[#groups + 1] = { rules = {} }
	self:RenderCGObjectFilterBuilder()
	self:RenderCGObjectExplorer()
end

function XShowcase:RemoveCGObjectFilterGroup(groupIndex)
	local groups = EnsureFilterGroups(self)
	table.remove(groups, groupIndex)
	if #groups == 0 then
		groups[1] = { rules = {} }
	end
	self:RenderCGObjectFilterBuilder()
	self:RenderCGObjectExplorer()
end

function XShowcase:AddCGObjectFilterRule(groupIndex)
	local groups = EnsureFilterGroups(self)
	groups[groupIndex] = groups[groupIndex] or { rules = {} }
	groups[groupIndex].rules = groups[groupIndex].rules or {}
	groups[groupIndex].rules[#groups[groupIndex].rules + 1] = NewRule()
	self:RenderCGObjectFilterBuilder()
end

function XShowcase:RemoveCGObjectFilterRule(groupIndex, ruleIndex)
	local groups = EnsureFilterGroups(self)
	if groups[groupIndex] and groups[groupIndex].rules then
		table.remove(groups[groupIndex].rules, ruleIndex)
	end
	self:RenderCGObjectFilterBuilder()
	self:RenderCGObjectExplorer()
end

function XShowcase:ResetCGObjectFilters()
	self.cgObjectFilterGroups = { { rules = {} } }
	self:RenderCGObjectFilterBuilder()
	self:RenderCGObjectExplorer()
end

function XShowcase:CycleCGObjectFilterField(groupIndex, ruleIndex, direction)
	local rule = self.cgObjectFilterGroups[groupIndex].rules[ruleIndex]
	local index = FIELD_INDEX_BY_KEY[rule.field] or 1
	direction = direction or 1
	index = index + direction
	if index > #FIELD_DEFS then
		index = 1
	elseif index < 1 then
		index = #FIELD_DEFS
	end
	rule.field = FIELD_DEFS[index].key
	rule.op = FIELD_DEFS[index].ops[1].key
	rule.value = ""
	rule.bits = {}
	self:RenderCGObjectFilterBuilder()
end

function XShowcase:CycleCGObjectFilterOperator(groupIndex, ruleIndex, direction)
	local rule = self.cgObjectFilterGroups[groupIndex].rules[ruleIndex]
	local fieldDef = GetFieldDef(rule.field)
	local _, opIndex = GetOpDef(fieldDef, rule.op)
	direction = direction or 1
	opIndex = opIndex + direction
	if opIndex > #fieldDef.ops then
		opIndex = 1
	elseif opIndex < 1 then
		opIndex = #fieldDef.ops
	end
	rule.op = fieldDef.ops[opIndex].key
	self:RenderCGObjectFilterBuilder()
	self:RenderCGObjectExplorer()
end

function XShowcase:FilterCGObjectEntries()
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

	local groups = EnsureFilterGroups(self)
	for i = 1, #(snapshot.entries or {}) do
		local entry = snapshot.entries[i]
		if EntryMatchesGroups(entry, groups) then
			result.entries[#result.entries + 1] = entry
		end
	end

	result.uniqueTypes = CountKeys(snapshot.typeCounts)
	result.uniqueVTables = CountKeys(snapshot.vtableCounts)
	result.topTypes = TopCounts(snapshot.typeCounts, 5)
	result.topVTables = TopCounts(snapshot.vtableCounts, 5)
	return result
end

function XShowcase:RenderCGObjectFilterBuilder()
	local frame = self.CGObjectExplorer
	if not frame or not frame.FilterScrollChild then
		return
	end

	HideFilterControls(frame)
	local groups = EnsureFilterGroups(self)
	local y = -2

	for groupIndex = 1, #groups do
		local group = groups[groupIndex]
		group.rules = group.rules or {}

		local title = Track(frame, frame.FilterScrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"))
		title:SetPoint("TOPLEFT", frame.FilterScrollChild, "TOPLEFT", 0, y)
		title:SetText("Group " .. groupIndex .. "  (rules are ANDed)")
		title:SetJustifyH("LEFT")

		local addRule = Track(frame, CreateButton(frame.FilterScrollChild, "+ Rule", 68, function() XShowcase:AddCGObjectFilterRule(groupIndex) end))
		addRule:SetPoint("LEFT", title, "RIGHT", 12, 0)

		local removeGroup = Track(frame, CreateButton(frame.FilterScrollChild, "Remove Group", 110, function() XShowcase:RemoveCGObjectFilterGroup(groupIndex) end))
		removeGroup:SetPoint("LEFT", addRule, "RIGHT", 6, 0)
		if #groups == 1 then
			removeGroup:Disable()
		end

		y = y - 28
		if #group.rules == 0 then
			local empty = Track(frame, frame.FilterScrollChild:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"))
			empty:SetPoint("TOPLEFT", frame.FilterScrollChild, "TOPLEFT", 18, y)
			empty:SetText("No rules in this group: matches everything. Add a rule to constrain it.")
			empty:SetJustifyH("LEFT")
			y = y - 22
		end

		for ruleIndex = 1, #group.rules do
			local rule = group.rules[ruleIndex]
			local fieldDef, opDef = NormalizeRule(rule)

			local andText = Track(frame, frame.FilterScrollChild:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"))
			andText:SetPoint("TOPLEFT", frame.FilterScrollChild, "TOPLEFT", 18, y - 5)
			andText:SetText(ruleIndex == 1 and "WHERE" or "AND")

			local fieldButton = Track(frame, CreateButton(
				frame.FilterScrollChild,
				fieldDef.label,
				112,
				function() XShowcase:CycleCGObjectFilterField(groupIndex, ruleIndex, 1) end,
				function() XShowcase:CycleCGObjectFilterField(groupIndex, ruleIndex, -1) end
			))
			fieldButton:SetPoint("TOPLEFT", frame.FilterScrollChild, "TOPLEFT", 72, y)

			local opButton = Track(frame, CreateButton(
				frame.FilterScrollChild,
				opDef.label,
				118,
				function() XShowcase:CycleCGObjectFilterOperator(groupIndex, ruleIndex, 1) end,
				function() XShowcase:CycleCGObjectFilterOperator(groupIndex, ruleIndex, -1) end
			))
			opButton:SetPoint("LEFT", fieldButton, "RIGHT", 6, 0)

			if fieldDef.valueKind == "kind" then
				local previous = opButton
				for i = 1, #KIND_BITS do
					local item = KIND_BITS[i]
					local check = Track(frame, CreateFrame("CheckButton", nil, frame.FilterScrollChild, "UICheckButtonTemplate"))
					check:SetWidth(22)
					check:SetHeight(22)
					check:SetPoint("LEFT", previous, "RIGHT", i == 1 and 8 or 28, 0)
					check:SetChecked(rule.bits and rule.bits[item.key] and 1 or nil)
					check:SetScript("OnClick", function(self)
						rule.bits = rule.bits or {}
						rule.bits[item.key] = self:GetChecked() and true or nil
						XShowcase:RenderCGObjectExplorer()
					end)

					local label = Track(frame, frame.FilterScrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
					label:SetPoint("LEFT", check, "RIGHT", -2, 0)
					label:SetText(item.short)
					previous = label
				end
			elseif fieldDef.valueKind == "none" then
				local noValue = Track(frame, frame.FilterScrollChild:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"))
				noValue:SetPoint("LEFT", opButton, "RIGHT", 10, 0)
				noValue:SetText("no value")
			else
				local edit = Track(frame, CreateFilterEditBox(frame.FilterScrollChild, fieldDef.valueKind == "text" and 260 or 120))
				edit:SetPoint("LEFT", opButton, "RIGHT", 8, 0)
				edit:SetText(rule.value or "")
				edit:SetScript("OnTextChanged", function(self)
					rule.value = self:GetText() or ""
				end)
				edit:SetScript("OnEnterPressed", function(self)
					self:ClearFocus()
					XShowcase:RenderCGObjectExplorer()
				end)
				edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
			end

			local removeRule = Track(frame, CreateButton(frame.FilterScrollChild, "x", 26, function() XShowcase:RemoveCGObjectFilterRule(groupIndex, ruleIndex) end))
			removeRule:SetPoint("TOPRIGHT", frame.FilterScrollChild, "TOPRIGHT", -8, y)

			y = y - FILTER_ROW_HEIGHT
		end

		if groupIndex < #groups then
			local orText = Track(frame, frame.FilterScrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"))
			orText:SetPoint("TOPLEFT", frame.FilterScrollChild, "TOPLEFT", 0, y - 2)
			orText:SetText("OR")
			y = y - 24
		end
		y = y - 6
	end

	frame.FilterScrollChild:SetHeight(math.max(-y + 8, 128))
end

local function SetColumnText(row, index, text)
	if row.Columns[index] then
		row.Columns[index]:SetText(text or "")
	end
end

local function LayoutTableColumns(addon, parent)
	if not parent or not parent.Columns then
		return
	end
	local previous = nil
	for j = 1, #TABLE_COLUMNS do
		local column = TABLE_COLUMNS[j]
		local fs = parent.Columns[j]
		if fs then
			fs:ClearAllPoints()
			fs:SetWidth(column.width)
			fs:SetJustifyH(column.justify or "LEFT")
			if IsColumnVisible(addon, column, j) then
				fs:Show()
				if previous then
					fs:SetPoint("LEFT", previous, "RIGHT", TABLE_COLUMN_GAP, 0)
				else
					fs:SetPoint("LEFT", parent, "LEFT", 0, 0)
				end
				previous = fs
			else
				fs:Hide()
			end
		end
	end
end

local function TableViewportWidth(frame)
	if frame and frame.Scroll and frame.Scroll.GetWidth then
		local width = frame.Scroll:GetWidth()
		if width and width > 1 then
			return width
		end
	end
	if frame and frame.GetWidth then
		return math.max((frame:GetWidth() or EXPLORER_WIDTH) - 80, 1)
	end
	return EXPLORER_WIDTH - 80
end

local function SetTableHorizontalScroll(frame, value)
	value = math.max(0, tonumber(value) or 0)
	if frame.HeaderScroll and frame.HeaderScroll.SetHorizontalScroll then
		frame.HeaderScroll:SetHorizontalScroll(value)
	end
	if frame.Scroll and frame.Scroll.SetHorizontalScroll then
		frame.Scroll:SetHorizontalScroll(value)
	end
end

local function UpdateHorizontalScroll(addon)
	local frame = addon and addon.CGObjectExplorer
	if not frame or not frame.HorizontalScroll then
		return
	end
	local viewportWidth = TableViewportWidth(frame)
	local contentWidth = GetVisibleTableWidth(addon)
	local maxScroll = math.max(contentWidth - viewportWidth, 0)
	frame.HorizontalScroll:SetMinMaxValues(0, maxScroll)
	frame.HorizontalScroll:SetValueStep(20)
	if maxScroll <= 0 then
		frame.HorizontalScroll:SetValue(0)
		frame.HorizontalScroll:Hide()
		SetTableHorizontalScroll(frame, 0)
		return
	end
	frame.HorizontalScroll:Show()
	local value = frame.HorizontalScroll:GetValue() or 0
	if value > maxScroll then
		value = maxScroll
		frame.HorizontalScroll:SetValue(value)
	else
		SetTableHorizontalScroll(frame, value)
	end
end

local function UpdateTableLayout(addon)
	local frame = addon and addon.CGObjectExplorer
	if not frame then
		return
	end
	local viewportWidth = TableViewportWidth(frame)
	local contentWidth = math.max(GetVisibleTableWidth(addon), viewportWidth)
	if frame.Header then
		frame.Header:SetWidth(contentWidth)
		LayoutTableColumns(addon, frame.Header)
	end
	if frame.ScrollChild then
		frame.ScrollChild:SetWidth(contentWidth)
	end
	for i = 1, #(frame.Rows or {}) do
		frame.Rows[i]:SetWidth(contentWidth)
		LayoutTableColumns(addon, frame.Rows[i])
	end
	UpdateHorizontalScroll(addon)
end

local function YesNo(value)
	return value and "yes" or "no"
end

local function ReactionText(entry)
	if not entry.hasReactionToPlayer then
		return ""
	end
	return tostring(entry.reactionToPlayer or "")
end

local function FormatFloat(value, decimals)
	value = tonumber(value)
	if not value then
		return ""
	end
	return string.format("%." .. tostring(decimals or 1) .. "f", value)
end

local function EntryColumnValues(entry)
	return {
		tostring(entry.index),
		"0x" .. Hex32(entry.typeFlags),
		tostring(entry.kind or ""),
		tostring(entry.creatureTypeName or ""),
		entry.hasDistanceToPlayer and FormatFloat(entry.distanceToPlayer, 1) or "",
		entry.hasDistanceToPlayer and FormatFloat(entry.distanceSquaredToPlayer, 1) or "",
		entry.hasPosition and FormatFloat(entry.x, 2) or "",
		entry.hasPosition and FormatFloat(entry.y, 2) or "",
		entry.hasPosition and FormatFloat(entry.z, 2) or "",
		"0x" .. Hex32(entry.vtable),
		YesNo(entry.isCurrentTarget),
		YesNo(entry.canTarget),
		ReactionText(entry),
		tostring(entry.relationToPlayer or ""),
		YesNo(entry.isEnemyToPlayer),
		YesNo(entry.isFriendToPlayer),
		YesNo(entry.playerCanAttack),
		YesNo(entry.playerCanAssist),
		entry.guid,
		entry.name ~= "" and entry.name or "<unnamed>",
	}
end

local function PadCopyCell(text, width, justify)
	text = tostring(text or "")
	if not width or width <= 0 then
		return text
	end
	if string.len(text) > width then
		text = string.sub(text, 1, width)
	end
	local pad = width - string.len(text)
	if pad <= 0 then
		return text
	end
	if justify == "CENTER" then
		local left = math.floor(pad / 2)
		local right = pad - left
		return string.rep(" ", left) .. text .. string.rep(" ", right)
	end
	return text .. string.rep(" ", pad)
end

local function FormatCopyRow(values, addon)
	local parts = {}
	for i = 1, #TABLE_COLUMNS do
		local column = TABLE_COLUMNS[i]
		if IsColumnVisible(addon, column, i) then
			parts[#parts + 1] = PadCopyCell(values[i] or "", column.copyWidth or 0, column.justify)
		end
	end
	return table.concat(parts, " ")
end

local function FormatCopyHeader(addon)
	local values = {}
	for i = 1, #TABLE_COLUMNS do
		values[i] = TABLE_COLUMNS[i].label or ""
	end
	return FormatCopyRow(values, addon)
end

local function CreateTableColumns(parent, fontObject, rowHeight)
	parent.Columns = {}
	for j = 1, #TABLE_COLUMNS do
		local column = TABLE_COLUMNS[j]
		local fs = parent:CreateFontString(nil, "OVERLAY", fontObject)
		fs:SetWidth(column.width)
		fs:SetHeight(rowHeight or ROW_HEIGHT)
		fs:SetJustifyH(column.justify or "LEFT")
		fs:SetText(column.label or "")
		parent.Columns[j] = fs
	end
end

function XShowcase:RenderCGObjectExplorer()
	local frame = self.CGObjectExplorer
	if not frame then
		return
	end

	local result = self:FilterCGObjectEntries()
	frame.LastResult = result
	if not result.available then
		frame.Status:SetText("CGObject API unavailable: " .. tostring(result.error or "no detail"))
		frame.ClusterText:SetText("")
		for i = 1, #frame.Rows do
			frame.Rows[i]:Hide()
		end
		return
	end

	UpdateTableLayout(self)
	local rendered = math.min(#result.entries, MAX_RENDERED_ROWS)
	local _, sourceDef = GetSourceMode(self)
	frame.Status:SetText(string.format(
		"Source: %s | Snapshot: %d objects | matched: %d | shown: %d | cap hit: %s | unique types: %d | unique vtables: %d",
		sourceDef and sourceDef.label or "Manual Snapshot",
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
			local values = EntryColumnValues(entry)
			for j = 1, #TABLE_COLUMNS do
				SetColumnText(row, j, values[j])
			end
			row:Show()
		else
			row:Hide()
		end
	end

	frame.ScrollChild:SetHeight(math.max(rendered * ROW_HEIGHT + 24, 220))
	UpdateHorizontalScroll(self)
end

function XShowcase:BuildCGObjectExplorerText()
	local frame = self.CGObjectExplorer
	local result = frame and frame.LastResult or self:FilterCGObjectEntries()
	local lines = { "CGObject Explorer", "" }

	if not result or not result.available then
		lines[#lines + 1] = "CGObject API unavailable: " .. tostring(result and result.error or "no detail")
		return table.concat(lines, "\n")
	end

	local rendered = math.min(#result.entries, MAX_RENDERED_ROWS)
	lines[#lines + 1] = string.format(
		"Snapshot: %d objects | matched: %d | shown: %d | cap hit: %s | unique types: %d | unique vtables: %d",
		result.count or 0,
		#result.entries,
		rendered,
		tostring(result.truncated == true),
		result.uniqueTypes or 0,
		result.uniqueVTables or 0
	)
	lines[#lines + 1] = "Top types: " .. tostring(result.topTypes or "none")
	lines[#lines + 1] = "Top vtables: " .. tostring(result.topVTables or "none")
	lines[#lines + 1] = ""
	local header = FormatCopyHeader(self)
	lines[#lines + 1] = header
	lines[#lines + 1] = string.rep("-", string.len(header))

	for i = 1, rendered do
		lines[#lines + 1] = FormatCopyRow(EntryColumnValues(result.entries[i]), self)
	end

	if #result.entries > rendered then
		lines[#lines + 1] = ""
		lines[#lines + 1] = string.format("... %d matched rows not shown in the visible table.", #result.entries - rendered)
	end

	return table.concat(lines, "\n")
end

function XShowcase:UpdateCGObjectExplorerSourceControls()
	local frame = self.CGObjectExplorer
	if not frame then
		return
	end
	local key, sourceDef = GetSourceMode(self)
	if frame.SourceDropdown and UIDropDownMenu_SetText then
		UIDropDownMenu_SetText(frame.SourceDropdown, sourceDef and sourceDef.label or "Manual Snapshot")
	elseif frame.SourceButton then
		frame.SourceButton:SetText(sourceDef and sourceDef.label or "Manual Snapshot")
	end
	if frame.RefreshButton then
		if key == DEFAULT_SOURCE_MODE then
			frame.RefreshButton:Enable()
		else
			frame.RefreshButton:Disable()
		end
	end
end

function XShowcase:SetCGObjectExplorerSourceMode(key)
	local _, sourceDef = SetSourceMode(self, key)
	local frame = self.CGObjectExplorer
	if frame then
		frame.LiveElapsed = 0
	end
	self:UpdateCGObjectExplorerSourceControls()
	if sourceDef and sourceDef.interval then
		self:RefreshCGObjectExplorerLive()
	else
		self:RenderCGObjectExplorer()
	end
end

function XShowcase:CycleCGObjectExplorerSourceMode(direction)
	direction = direction or 1
	local key = GetSourceMode(self)
	local index = 1
	for i = 1, #SOURCE_MODES do
		if SOURCE_MODES[i].key == key then
			index = i
			break
		end
	end
	index = index + direction
	if index > #SOURCE_MODES then
		index = 1
	elseif index < 1 then
		index = #SOURCE_MODES
	end
	self:SetCGObjectExplorerSourceMode(SOURCE_MODES[index].key)
end

function XShowcase:RefreshCGObjectExplorerLive()
	self:RefreshCGObjectSnapshot()
	if self.cgObjectSnapshot then
		self.cgObjectSnapshot.entriesLoaded = false
	end
	self:RenderCGObjectExplorer()
end

function XShowcase:RefreshCGObjectExplorer()
	self:RefreshCGObjectSnapshot()
	if self.cgObjectSnapshot then
		self.cgObjectSnapshot.entriesLoaded = false
	end
	self:RenderCGObjectFilterBuilder()
	self:RenderCGObjectExplorer()
	self:UpdateCGObjectExplorerSourceControls()
end

function XShowcase:RefreshCGObjectColumnPanel()
	local frame = self.CGObjectExplorer
	local panel = frame and frame.ColumnPanel
	if not panel or not panel.Checks then
		return
	end
	local columns = EnsureColumnConfig(self)
	for key, check in pairs(panel.Checks) do
		check:SetChecked(columns[key] and 1 or nil)
	end
end

function XShowcase:ApplyCGObjectColumnConfig()
	UpdateTableLayout(self)
	self:RenderCGObjectExplorer()
	self:RefreshCGObjectColumnPanel()
end

function XShowcase:ResetCGObjectColumnConfig()
	ResetColumnConfig(self)
	self:ApplyCGObjectColumnConfig()
end

function XShowcase:ToggleCGObjectColumnPanel()
	local frame = self.CGObjectExplorer
	if not frame or not frame.ColumnPanel then
		return
	end
	if frame.ColumnPanel:IsShown() then
		frame.ColumnPanel:Hide()
	else
		self:RefreshCGObjectColumnPanel()
		frame.ColumnPanel:Show()
		frame.ColumnPanel:Raise()
	end
end

local function InitializeSourceDropdown(dropdown)
	UIDropDownMenu_Initialize(dropdown, function(self, level)
		for i = 1, #SOURCE_MODES do
			local mode = SOURCE_MODES[i]
			local info = UIDropDownMenu_CreateInfo()
			info.text = mode.label
			info.value = mode.key
			info.checked = GetSourceMode(XShowcase) == mode.key
			info.func = function(button)
				XShowcase:SetCGObjectExplorerSourceMode(button.value)
			end
			UIDropDownMenu_AddButton(info, level)
		end
	end)
end

local function CreateSourceControl(frame)
	local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetText("Source")
	label:SetPoint("LEFT", frame.ColumnsButton, "RIGHT", 14, 0)
	frame.SourceLabel = label

	if UIDropDownMenu_Initialize and UIDropDownMenu_SetWidth then
		local dropdown = CreateFrame("Frame", "XShowcase_CGObjectExplorerSourceDropdown", frame, "UIDropDownMenuTemplate")
		dropdown:SetPoint("LEFT", label, "RIGHT", -12, -2)
		UIDropDownMenu_SetWidth(dropdown, 138)
		if UIDropDownMenu_SetButtonWidth then
			UIDropDownMenu_SetButtonWidth(dropdown, 158)
		end
		InitializeSourceDropdown(dropdown)
		frame.SourceDropdown = dropdown
		return dropdown
	end

	local button = CreateButton(
		frame,
		"Manual Snapshot",
		150,
		function() XShowcase:CycleCGObjectExplorerSourceMode(1) end,
		function() XShowcase:CycleCGObjectExplorerSourceMode(-1) end
	)
	button:SetPoint("LEFT", label, "RIGHT", 8, 0)
	frame.SourceButton = button
	return button
end

local function CreateColumnPanel(frame)
	local panel = CreateFrame("Frame", nil, frame)
	panel:SetWidth(360)
	panel:SetHeight(340)
	panel:SetPoint("TOPRIGHT", frame.ColumnsButton, "BOTTOMRIGHT", 0, -4)
	panel:SetFrameLevel(frame:GetFrameLevel() + 8)
	panel:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	panel:SetBackdropColor(0.025, 0.025, 0.035, 0.98)
	panel:SetBackdropBorderColor(0.45, 0.6, 0.75, 1)
	panel:EnableMouse(true)
	panel.Checks = {}

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	title:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -10)
	title:SetText("Visible columns")

	local close = CreateButton(panel, "Close", 64, function() panel:Hide() end)
	close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -10, -8)

	local defaults = CreateButton(panel, "Defaults", 80, function() XShowcase:ResetCGObjectColumnConfig() end)
	defaults:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 12, 10)

	for i = 1, #TABLE_COLUMNS do
		local column = TABLE_COLUMNS[i]
		local key = TableColumnKey(column, i)
		local columnIndex = (i - 1) % 2
		local rowIndex = math.floor((i - 1) / 2)
		local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
		check:SetWidth(22)
		check:SetHeight(22)
		check:SetPoint("TOPLEFT", panel, "TOPLEFT", 12 + columnIndex * 170, -36 - rowIndex * 24)
		check.ColumnKey = key
		check:SetScript("OnClick", function(self)
			local columns = EnsureColumnConfig(XShowcase)
			columns[self.ColumnKey] = self:GetChecked() and true or false
			XShowcase:ApplyCGObjectColumnConfig()
		end)
		local label = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		label:SetPoint("LEFT", check, "RIGHT", -2, 0)
		label:SetText(column.label or key)
		panel.Checks[key] = check
	end

	panel:Hide()
	return panel
end

function XShowcase:CreateCGObjectExplorer()
	if self.CGObjectExplorer then
		return self.CGObjectExplorer
	end

	local frame = CreateFrame("Frame", "XShowcase_CGObjectExplorer", UIParent)
	self.CGObjectExplorer = frame
	frame:SetWidth(EXPLORER_WIDTH)
	frame:SetHeight(EXPLORER_HEIGHT)
	frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	frame:SetFrameStrata("DIALOG")
	frame:SetFrameLevel(30)
	frame:SetToplevel(true)
	frame:SetMovable(true)
	if frame.SetResizable then
		frame:SetResizable(false)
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

	frame.AddGroupButton = CreateButton(frame, "+ OR Group", 102, function() XShowcase:AddCGObjectFilterGroup() end)
	frame.AddGroupButton:SetPoint("LEFT", frame.ApplyButton, "RIGHT", 8, 0)

	frame.ResetButton = CreateButton(frame, "Reset Filters", 104, function() XShowcase:ResetCGObjectFilters() end)
	frame.ResetButton:SetPoint("LEFT", frame.AddGroupButton, "RIGHT", 8, 0)

	frame.CopyButton = CreateButton(frame, "Copy Text View", 118, function()
		if XShowcase.OpenCopyDialog then
			XShowcase:OpenCopyDialog("CGObject Explorer table", XShowcase:BuildCGObjectExplorerText())
		end
	end)
	frame.CopyButton:SetPoint("LEFT", frame.ResetButton, "RIGHT", 8, 0)

	frame.ColumnsButton = CreateButton(frame, "Columns", 82, function() XShowcase:ToggleCGObjectColumnPanel() end)
	frame.ColumnsButton:SetPoint("LEFT", frame.CopyButton, "RIGHT", 8, 0)
	CreateSourceControl(frame)
	frame.ColumnPanel = CreateColumnPanel(frame)

	local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("TOPLEFT", frame.RefreshButton, "BOTTOMLEFT", 0, -6)
	hint:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
	hint:SetJustifyH("LEFT")
	hint:SetText("Filters: rules inside a group are ANDed; groups are ORed. Source controls manual refresh vs live auto-refresh. Left/right-click Field/Operator buttons to cycle.")

	frame.FilterScroll = CreateFrame("ScrollFrame", "XShowcase_CGObjectFilterScroll", frame, "UIPanelScrollFrameTemplate")
	frame.FilterScroll:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -6)
	frame.FilterScroll:SetPoint("RIGHT", frame, "RIGHT", -34, 0)
	frame.FilterScroll:SetHeight(146)

	frame.FilterScrollChild = CreateFrame("Frame", nil, frame.FilterScroll)
	frame.FilterScrollChild:SetWidth(960)
	frame.FilterScrollChild:SetHeight(128)
	frame.FilterScroll:SetScrollChild(frame.FilterScrollChild)

	frame.Status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.Status:SetPoint("TOPLEFT", frame.FilterScroll, "BOTTOMLEFT", 0, -8)
	frame.Status:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
	frame.Status:SetJustifyH("LEFT")
	frame.Status:SetText("Refresh to load CGObject snapshot.")

	frame.ClusterText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	frame.ClusterText:SetPoint("TOPLEFT", frame.Status, "BOTTOMLEFT", 0, -4)
	frame.ClusterText:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
	frame.ClusterText:SetJustifyH("LEFT")
	frame.ClusterText:SetText("")

	frame.HeaderScroll = CreateFrame("ScrollFrame", "XShowcase_CGObjectExplorerHeaderScroll", frame)
	frame.HeaderScroll:SetPoint("TOPLEFT", frame.ClusterText, "BOTTOMLEFT", 0, -12)
	frame.HeaderScroll:SetPoint("RIGHT", frame, "RIGHT", -34, 0)
	frame.HeaderScroll:SetHeight(ROW_HEIGHT)

	frame.Header = CreateFrame("Frame", nil, frame.HeaderScroll)
	frame.Header:SetWidth(TABLE_ROW_WIDTH)
	frame.Header:SetHeight(ROW_HEIGHT)
	frame.HeaderScroll:SetScrollChild(frame.Header)
	CreateTableColumns(frame.Header, "GameFontNormalSmall", ROW_HEIGHT)

	frame.Scroll = CreateFrame("ScrollFrame", "XShowcase_CGObjectExplorerScroll", frame, "UIPanelScrollFrameTemplate")
	frame.Scroll:SetPoint("TOPLEFT", frame.HeaderScroll, "BOTTOMLEFT", 0, -6)
	frame.Scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -34, 40)

	frame.HorizontalScroll = CreateFrame("Slider", nil, frame)
	frame.HorizontalScroll:SetOrientation("HORIZONTAL")
	frame.HorizontalScroll:SetHeight(14)
	frame.HorizontalScroll:SetPoint("TOPLEFT", frame.Scroll, "BOTTOMLEFT", 0, -5)
	frame.HorizontalScroll:SetPoint("RIGHT", frame.Scroll, "RIGHT", 0, 0)
	frame.HorizontalScroll:SetMinMaxValues(0, 0)
	frame.HorizontalScroll:SetValue(0)
	frame.HorizontalScroll:SetValueStep(20)
	frame.HorizontalScroll:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	frame.HorizontalScroll:SetBackdrop({
		bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
		edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
		tile = true,
		tileSize = 8,
		edgeSize = 8,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	frame.HorizontalScroll:SetScript("OnValueChanged", function(self, value)
		SetTableHorizontalScroll(frame, value)
	end)

	frame.ScrollChild = CreateFrame("Frame", nil, frame.Scroll)
	frame.ScrollChild:SetWidth(TABLE_ROW_WIDTH)
	frame.ScrollChild:SetHeight(400)
	frame.Scroll:SetScrollChild(frame.ScrollChild)

	frame.Rows = {}
	for i = 1, MAX_RENDERED_ROWS do
		local row = CreateFrame("Frame", nil, frame.ScrollChild)
		row:SetHeight(ROW_HEIGHT)
		row:SetWidth(TABLE_ROW_WIDTH)
		if i == 1 then
			row:SetPoint("TOPLEFT", frame.ScrollChild, "TOPLEFT", 0, 0)
		else
			row:SetPoint("TOPLEFT", frame.Rows[i - 1], "BOTTOMLEFT", 0, 0)
		end
		CreateTableColumns(row, "GameFontHighlightSmall", ROW_HEIGHT)
		for j = 1, #TABLE_COLUMNS do
			row.Columns[j]:SetText("")
		end
		row:Hide()
		frame.Rows[i] = row
	end

	frame:SetScript("OnSizeChanged", function(self, width)
		if self.FilterScrollChild then
			self.FilterScrollChild:SetWidth(math.max(960, width - 80))
		end
		UpdateTableLayout(XShowcase)
	end)
	frame:SetScript("OnUpdate", function(self, elapsed)
		local _, sourceDef = GetSourceMode(XShowcase)
		if not sourceDef or not sourceDef.interval then
			self.LiveElapsed = 0
			return
		end
		self.LiveElapsed = (self.LiveElapsed or 0) + (elapsed or 0)
		if self.LiveElapsed >= sourceDef.interval then
			self.LiveElapsed = 0
			XShowcase:RefreshCGObjectExplorerLive()
		end
	end)

	self:UpdateCGObjectExplorerSourceControls()
	UpdateTableLayout(self)
	frame:Hide()
	return frame
end

function XShowcase:OpenCGObjectExplorer()
	local frame = self:CreateCGObjectExplorer()
	frame:Show()
	frame:Raise()
	self:UpdateCGObjectExplorerSourceControls()
	self:RenderCGObjectFilterBuilder()
	self:RefreshCGObjectExplorer()
	return frame
end
