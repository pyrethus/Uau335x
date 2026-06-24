local addonName, ns = ...

local ROW_HEIGHT = 22
local ROW_SPACING = 2
local ROW_STEP = ROW_HEIGHT + ROW_SPACING
local HEADER_HEIGHT = 38
local FOOTER_HEIGHT = 28
local DEFAULT_ROWS = 12
local MIN_ROWS = 3
local MAX_ROWS = 25
local MIN_WIDTH = 150
local MAX_WIDTH = 650
local TEXT_RIGHT_PAD = 8
local lower = string.lower
local RowOnClick
local ShowTargetMenu

local function Clamp(value, minValue, maxValue)
	if value < minValue then
		return minValue
	elseif value > maxValue then
		return maxValue
	end
	return value
end

local function RowsToHeight(rows)
	return HEADER_HEIGHT + FOOTER_HEIGHT + (rows * ROW_STEP)
end

local function GetSavedHeight(addon)
	local window = addon.db.profile.window
	if window.height then
		return window.height
	end

	return RowsToHeight(addon.db.profile.maxRows or DEFAULT_ROWS)
end

local function GetVisibleRows(addon)
	local frame = addon.MainWindow
	local height = frame and frame:GetHeight() or GetSavedHeight(addon)
	local rows = math.floor((height - HEADER_HEIGHT - FOOTER_HEIGHT) / ROW_STEP)
	return Clamp(rows, MIN_ROWS, MAX_ROWS)
end

function ns.GetVisibleRows(addon)
	return GetVisibleRows(addon)
end

local function SaveWindowState(addon)
	local frame = addon.MainWindow
	if not frame then
		return
	end

	local point, _, relativePoint, x, y = frame:GetPoint(1)
	local window = addon.db.profile.window
	window.point = point or "CENTER"
	window.relativePoint = relativePoint or "CENTER"
	window.x = x or 0
	window.y = y or 0
	window.width = Clamp(frame:GetWidth() or 320, MIN_WIDTH, MAX_WIDTH)
	window.height = Clamp(frame:GetHeight() or GetSavedHeight(addon), RowsToHeight(MIN_ROWS), RowsToHeight(MAX_ROWS))
end

local function ApplyWindowState(addon)
	local frame = addon.MainWindow
	local window = addon.db.profile.window
	local width = Clamp(window.width or 320, MIN_WIDTH, MAX_WIDTH)
	local height = Clamp(GetSavedHeight(addon), RowsToHeight(MIN_ROWS), RowsToHeight(MAX_ROWS))

	frame:ClearAllPoints()
	frame:SetPoint(window.point or "CENTER", UIParent, window.relativePoint or "CENTER", window.x or 0, window.y or 0)
	frame:SetWidth(width)
	frame:SetHeight(height)
	if frame.SetMinResize then
		frame:SetMinResize(MIN_WIDTH, RowsToHeight(MIN_ROWS))
	end
	if frame.SetMaxResize then
		frame:SetMaxResize(MAX_WIDTH, RowsToHeight(MAX_ROWS))
	end
end

function ns.ApplyScale(addon)
	if addon.MainWindow then
		addon.MainWindow:SetScale(addon.db.profile.window.scale or 1)
	end
end

function ns.UpdateLockState(addon)
	local frame = addon.MainWindow
	if not frame or not frame.ResizeGrip then
		return
	end

	if addon.db.profile.lockWindow then
		frame.ResizeGrip:Hide()
	else
		frame.ResizeGrip:Show()
	end
end

local function FormatDisplay(index, target)
	local displayName = target and (target.displayName or target.name)
	if not displayName then
		return nil
	end
	if index then
		return index .. ". " .. displayName
	end
	return displayName
end

local function CreateRow(parent, index)
	local row = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
	row:SetHeight(ROW_HEIGHT)
	row:RegisterForClicks("AnyUp")
	row:SetAttribute("type1", "macro")
	row:SetAttribute("macrotext1", "")

	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints(row)
	row.bg:SetTexture(0.12, 0.12, 0.12, 0.82)

	row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
	row.highlight:SetAllPoints(row)
	row.highlight:SetTexture(1, 1, 1, 0.10)

	row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.nameText:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.nameText:SetPoint("RIGHT", row, "RIGHT", -TEXT_RIGHT_PAD, 0)
	row.nameText:SetJustifyH("LEFT")

	row.underline = row:CreateTexture(nil, "OVERLAY")
	row.underline:SetHeight(2)
	row.underline:SetPoint("LEFT", row, "LEFT", 6, -7)
	row.underline:SetPoint("RIGHT", row, "RIGHT", -TEXT_RIGHT_PAD, -7)
	row.underline:SetTexture(1, 0.82, 0, 1)
	row.underline:Hide()

	row.index = index
	row:HookScript("OnClick", function(self, button)
		if button == "RightButton" and RowOnClick then
			RowOnClick(self, button)
		end
	end)
	return row
end

local function LiveRowClick(row, button)
	if button == "RightButton" then
		if row and row.targetName and ShowTargetMenu then
			ShowTargetMenu(row:GetParent(), XTargets, row.targetName, row)
		end
		return
	end

	if row and row.mode == "missing" then
		XTargets:Print("This cached/listed target row is visual-only here.")
	elseif row and row.mode == "new" then
		XTargets:Print("This target is visible, but it was not prebound before combat.")
	elseif row and row.mode == "extra" then
		XTargets:Print("This visible target is not part of the selected list.")
	else
		XTargets:Print("This row is visual-only.")
	end
end

local function CreateLiveRow(parent, index)
	local row = CreateFrame("Button", nil, parent)
	row:SetHeight(ROW_HEIGHT)
	row:EnableMouse(true)
	row:RegisterForClicks("AnyUp")
	row:SetScript("OnClick", LiveRowClick)

	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints(row)
	row.bg:SetTexture(0.08, 0.08, 0.08, 0.88)

	row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
	row.highlight:SetAllPoints(row)
	row.highlight:SetTexture(1, 1, 1, 0.08)

	row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.nameText:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.nameText:SetPoint("RIGHT", row, "RIGHT", -TEXT_RIGHT_PAD, 0)
	row.nameText:SetJustifyH("LEFT")

	row.underline = row:CreateTexture(nil, "OVERLAY")
	row.underline:SetHeight(2)
	row.underline:SetPoint("LEFT", row, "LEFT", 6, -7)
	row.underline:SetPoint("RIGHT", row, "RIGHT", -TEXT_RIGHT_PAD, -7)
	row.underline:SetTexture(1, 0.82, 0, 1)
	row.underline:Hide()

	row.index = index
	return row
end

local function ToggleMenu(frame)
	if not frame or not frame.Menu then
		return
	end
	if frame.Menu:IsShown() then
		frame.Menu:Hide()
	else
		frame.Menu:Show()
	end
end

local function CreateMenuItem(menu, label, onClick, width)
	local item = CreateFrame("Button", nil, menu)
	item:SetHeight(ROW_HEIGHT)
	item:SetWidth(width or 108)
	item:RegisterForClicks("LeftButtonUp")

	item.bg = item:CreateTexture(nil, "BACKGROUND")
	item.bg:SetAllPoints(item)
	item.bg:SetTexture(0.12, 0.12, 0.12, 0.88)

	item.highlight = item:CreateTexture(nil, "HIGHLIGHT")
	item.highlight:SetAllPoints(item)
	item.highlight:SetTexture(1, 1, 1, 0.10)

	item.text = item:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	item.text:SetPoint("LEFT", item, "LEFT", 6, 0)
	item.text:SetPoint("RIGHT", item, "RIGHT", -6, 0)
	item.text:SetJustifyH("LEFT")
	item.text:SetText(label)

	item:SetScript("OnClick", onClick)
	return item
end

local function CreateHeaderMenu(frame, addon)
	local menu = CreateFrame("Frame", nil, frame)
	menu:SetWidth(142)
	menu:SetHeight(132)
	menu:SetFrameStrata("DIALOG")
	menu:SetPoint("TOPLEFT", frame.MenuButton, "BOTTOMLEFT", 0, -2)
	menu:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	menu:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
	menu:SetBackdropBorderColor(0.45, 0.45, 0.45, 1)

	menu.ToggleMode = CreateMenuItem(menu, "Toggle Mode", function()
		menu:Hide()
		if addon.ToggleMode then
			addon:ToggleMode()
		end
	end, 126)
	menu.ToggleMode:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -7)

	menu.SaveDyn = CreateMenuItem(menu, "Save Dyn as List", function()
		menu:Hide()
		if addon.SaveDynAsList then
			addon:SaveDynAsList("")
		end
	end, 126)
	menu.SaveDyn:SetPoint("TOPLEFT", menu.ToggleMode, "BOTTOMLEFT", 0, -1)

	menu.Options = CreateMenuItem(menu, "Options", function()
		menu:Hide()
		addon:OpenOptions()
	end, 126)
	menu.Options:SetPoint("TOPLEFT", menu.SaveDyn, "BOTTOMLEFT", 0, -1)

	menu.Clear = CreateMenuItem(menu, "Clear", function()
		menu:Hide()
		if addon.ClearUnlockedCache then
			addon:ClearUnlockedCache()
		end
	end, 126)
	menu.Clear:SetPoint("TOPLEFT", menu.Options, "BOTTOMLEFT", 0, -1)

	menu.ClearAll = CreateMenuItem(menu, "Clear All", function()
		menu:Hide()
		if addon.ClearAllCache then
			addon:ClearAllCache()
		end
	end, 126)
	menu.ClearAll:SetPoint("TOPLEFT", menu.Clear, "BOTTOMLEFT", 0, -1)

	menu:Hide()
	return menu
end

local function TargetMenuAction(self)
	local menu = self:GetParent()
	local addon = menu.ownerAddon
	local name = menu.targetName
	if not addon or not name then
		menu:Hide()
		return
	end

	if self.action == "ref" and addon.RefTarget then
		addon:RefTarget(name)
	elseif self.action == "unref" and addon.UnrefTarget then
		addon:UnrefTarget(name)
	elseif self.action == "lock" and addon.LockTarget then
		addon:LockTarget(name)
	end
	menu:Hide()
end

local function CreateTargetMenu(frame, addon)
	local menu = CreateFrame("Frame", nil, frame)
	menu.ownerAddon = addon
	menu:SetWidth(82)
	menu:SetHeight(82)
	menu:SetFrameStrata("DIALOG")
	menu:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	menu:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
	menu:SetBackdropBorderColor(0.45, 0.45, 0.45, 1)

	menu.Ref = CreateMenuItem(menu, "Ref", TargetMenuAction, 66)
	menu.Ref.action = "ref"
	menu.Ref:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -7)

	menu.Unref = CreateMenuItem(menu, "Unref", TargetMenuAction, 66)
	menu.Unref.action = "unref"
	menu.Unref:SetPoint("TOPLEFT", menu.Ref, "BOTTOMLEFT", 0, -1)

	menu.Lock = CreateMenuItem(menu, "Lock", TargetMenuAction, 66)
	menu.Lock.action = "lock"
	menu.Lock:SetPoint("TOPLEFT", menu.Unref, "BOTTOMLEFT", 0, -1)

	menu:Hide()
	return menu
end

ShowTargetMenu = function(frame, addon, name, anchor)
	if not frame or not frame.TargetMenu or not name then
		return
	end

	local menu = frame.TargetMenu
	menu.targetName = name
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", anchor or frame, "TOPRIGHT", 2, 0)
	menu:Show()
end

RowOnClick = function(row, button)
	if button == "RightButton" and row and row.targetName and ShowTargetMenu then
		ShowTargetMenu(row:GetParent(), XTargets, row.targetName, row)
	end
end

local function SetRowLocked(row, locked)
	row.locked = locked and true or false
	if row.underline then
		-- Use a row-level underline instead of relying on FontString baselines.
		-- WotLK font string anchors can render the old 1px underline inconsistently.
		row.underline:ClearAllPoints()
		row.underline:SetHeight(2)
		row.underline:SetPoint("LEFT", row, "LEFT", 6, -7)
		row.underline:SetPoint("RIGHT", row, "RIGHT", -TEXT_RIGHT_PAD, -7)
		row.underline:SetTexture(1, 0.82, 0, 1)
		if row.locked then
			row.underline:Show()
		else
			row.underline:Hide()
		end
	end
end

local function SetRowVisual(row, visible)
	if row.bg then
		if visible then
			row.bg:Show()
		else
			row.bg:Hide()
		end
	end
	if row.highlight then
		if visible then
			row.highlight:Show()
		else
			row.highlight:Hide()
		end
	end
end

local function SetLiveRowText(row, displayName)
	row.nameText:SetText(displayName or "")
	SetRowVisual(row, displayName ~= nil)
	if not displayName then
		row.targetName = nil
		SetRowLocked(row, false)
	end
end

local function SetLiveRowMode(row, mode)
	row.mode = mode
	if mode == "clickable" then
		row:EnableMouse(false)
		row.bg:SetTexture(0.10, 0.12, 0.10, 0.82)
		row.nameText:SetTextColor(1, 1, 1, 1)
	elseif mode == "missing" then
		-- Missing means only "no current nameplate", not "untargetable".
		-- Do not eat clicks here; let the prepared secure row underneath fire /targetexact.
		row:EnableMouse(false)
		row.bg:SetTexture(0.18, 0.05, 0.05, 0.88)
		row.nameText:SetTextColor(1, 0.32, 0.28, 1)
	elseif mode == "extra-clickable" then
		row:EnableMouse(false)
		row.bg:SetTexture(0.12, 0.12, 0.12, 0.88)
		row.nameText:SetTextColor(0.62, 0.62, 0.62, 1)
	elseif mode == "extra" then
		row:EnableMouse(true)
		row.bg:SetTexture(0.12, 0.12, 0.12, 0.88)
		row.nameText:SetTextColor(0.62, 0.62, 0.62, 1)
	elseif mode == "new" then
		row:EnableMouse(true)
		row.bg:SetTexture(0.10, 0.13, 0.20, 0.88)
		row.nameText:SetTextColor(0.55, 0.75, 1, 1)
	elseif mode == "blank" then
		row:EnableMouse(true)
		row.nameText:SetTextColor(1, 1, 1, 1)
	else
		row:EnableMouse(true)
		row.nameText:SetTextColor(1, 1, 1, 1)
	end
end

local function BuildTargetLookup(targets)
	local byName = {}
	targets = targets or {}
	for i = 1, #targets do
		local target = targets[i]
		if target and target.name then
			target.liveIndex = i
			byName[lower(target.name)] = target
		end
	end
	return byName
end

local function AddIntakeTargetToLookup(addon, byName)
	local target = addon and addon.intakeTarget
	if target and target.name then
		local key = lower(target.name)
		if not byName[key] then
			byName[key] = target
		end
	end
end

local function BuildRenderTargets(addon, targets)
	local renderTargets = {}
	local seen = {}
	targets = targets or {}
	for i = 1, #targets do
		local target = targets[i]
		if target and target.name then
			renderTargets[#renderTargets + 1] = target
			seen[lower(target.name)] = true
		end
	end

	local intakeTarget = addon and addon.intakeTarget
	if intakeTarget and intakeTarget.name and not seen[lower(intakeTarget.name)] then
		renderTargets[#renderTargets + 1] = intakeTarget
	end
	return renderTargets
end

local function NoteCombatSeen(addon, targets)
	addon.combatSeenLookup = addon.combatSeenLookup or {}
	addon.combatSeenOrder = addon.combatSeenOrder or {}

	for i = 1, #targets do
		local target = targets[i]
		if target and target.name then
			local key = lower(target.name)
			if not addon.combatSeenLookup[key] then
				addon.combatSeenLookup[key] = target.name
				addon.combatSeenOrder[#addon.combatSeenOrder + 1] = target.name
			end
		end
	end
end

local function SetSecureRow(addon, index, slot, target)
	local frame = addon.MainWindow
	local row = frame.rows[index]
	if not row then
		return
	end

	if slot and slot.name then
		local canTarget = slot.canTarget ~= false
		row.targetName = slot.name
		if canTarget then
			row:SetAttribute("macrotext1", "/targetexact " .. slot.name)
		else
			row:SetAttribute("macrotext1", "")
		end
		row:Show()
		addon.secureSlots[index] = {
			name = slot.name,
			displayName = slot.displayName or slot.name,
			showWhenMissing = slot.showWhenMissing and true or false,
			cached = slot.cached and true or false,
			locked = slot.locked and true or false,
			activeIndex = slot.activeIndex,
			mode = slot.mode,
			canTarget = canTarget,
			listEntry = slot.listEntry and true or false,
		}

		SetRowLocked(row, slot.locked)

		local displayText = FormatDisplay(slot.activeIndex, { name = slot.name, displayName = slot.displayName or (target and target.displayName) or slot.name })
		if target then
			row.nameText:SetText(displayText)
			row.bg:Show()
			row.highlight:Show()
			if slot.mode == "list-extra" then
				row.bg:SetTexture(0.12, 0.12, 0.12, 0.88)
				row.nameText:SetTextColor(0.62, 0.62, 0.62, 1)
			else
				row.bg:SetTexture(0.12, 0.12, 0.12, 0.82)
				row.nameText:SetTextColor(1, 1, 1, 1)
			end
			if frame.liveRows and frame.liveRows[index] then
				frame.liveRows[index]:Hide()
			end
		elseif slot.showWhenMissing then
			row.nameText:SetText(displayText)
			row.bg:Show()
			row.highlight:Show()
			row.bg:SetTexture(0.18, 0.05, 0.05, 0.88)
			row.nameText:SetTextColor(1, 0.32, 0.28, 1)
			if frame.liveRows and frame.liveRows[index] then
				frame.liveRows[index]:Hide()
			end
		else
			SetRowLocked(row, false)
			row.nameText:SetText("")
			row.bg:Hide()
			row.highlight:Hide()
			if frame.liveRows and frame.liveRows[index] then
				SetLiveRowMode(frame.liveRows[index], "blank")
				SetLiveRowText(frame.liveRows[index], nil)
				frame.liveRows[index]:Show()
			end
		end
	else
		row.targetName = nil
		SetRowLocked(row, false)
		row.nameText:SetText("")
		row:SetAttribute("macrotext1", "")
		addon.secureSlots[index] = nil
		row:Hide()
		if frame.liveRows and frame.liveRows[index] then
			frame.liveRows[index]:Hide()
		end
	end
end

local function RenderVisualRow(addon, index, mode, displayName, targetName, locked)
	local frame = addon.MainWindow
	local row = frame.liveRows and frame.liveRows[index]
	if not row then
		return
	end

	row.targetName = targetName
	SetLiveRowMode(row, mode)
	SetLiveRowText(row, displayName)
	SetRowLocked(row, locked)
	row:Show()
end

local function ClearVisualRows(addon, startIndex, visibleRows)
	local frame = addon.MainWindow
	if not frame.liveRows then
		return
	end

	for i = startIndex, visibleRows do
		frame.liveRows[i]:Hide()
	end
end

local function RenderFrozenState(addon, targets, slots, includeCombatSeen)
	local visibleRows = GetVisibleRows(addon)
	local byName = BuildTargetLookup(targets)
	AddIntakeTargetToLookup(addon, byName)
	local renderTargets = BuildRenderTargets(addon, targets)
	local used = {}
	local freeRows = {}
	local listMode = addon.GetMode and addon:GetMode() == "list"

	ClearVisualRows(addon, 1, visibleRows)

	if includeCombatSeen then
		NoteCombatSeen(addon, renderTargets)
	end

	local activeIndex = 0
	for i = 1, visibleRows do
		local slot = slots and slots[i]
		local key = slot and slot.name and lower(slot.name)
		local target = key and byName[key]
		local entry = slot and slot.name and addon.GetCacheEntry and addon:GetCacheEntry(slot.name)
		local locked = slot and (slot.locked or (entry and (entry.locked or entry.timestamp == ns.CACHE_LOCKED_TIMESTAMP)))
		local displayIndex = slot and slot.activeIndex
		-- During combat, target-number bindings must remain the numbers that were
		-- prepared out of combat.  Do not assign new numbers to list entries just
		-- because they become visible; only slots that already had an activeIndex
		-- keep one.  Locked entries receive that activeIndex before combat.
		if displayIndex and displayIndex > activeIndex then
			activeIndex = displayIndex
		end

		if slot and slot.name then
			used[key] = true
			if target then
				local mode = "clickable"
				if slot.mode == "list-extra" then
					mode = slot.canTarget ~= false and "extra-clickable" or "extra"
				end
				RenderVisualRow(addon, i, mode, FormatDisplay(displayIndex, { name = slot.name, displayName = slot.displayName or target.displayName or target.name }), slot.name, locked)
			elseif slot.showWhenMissing or (includeCombatSeen and addon.combatSeenLookup and addon.combatSeenLookup[key]) then
				RenderVisualRow(addon, i, "missing", FormatDisplay(displayIndex, { name = slot.name, displayName = slot.displayName or slot.name }), slot.name, locked)
			else
				RenderVisualRow(addon, i, "blank", nil, nil, false)
				freeRows[#freeRows + 1] = i
			end
		else
			RenderVisualRow(addon, i, "blank", nil, nil, false)
			freeRows[#freeRows + 1] = i
		end
	end

	local showListExtras = true
	if listMode and addon.GetActiveList then
		local list = addon:GetActiveList()
		if list then
			showListExtras = list.showExtras ~= false
		end
	end

	local freeIndex = 1
	for i = 1, #renderTargets do
		local target = renderTargets[i]
		local key = target and target.name and lower(target.name)
		if key and not used[key] and freeIndex <= #freeRows then
			if (not listMode) or showListExtras then
				activeIndex = activeIndex + 1
				local mode = listMode and "extra" or "new"
				RenderVisualRow(addon, freeRows[freeIndex], mode, FormatDisplay(activeIndex, target), target.name, false)
				used[key] = true
				freeIndex = freeIndex + 1
			end
		end
	end
end

local function EnsureRows(addon)
	local frame = addon.MainWindow
	local count = GetVisibleRows(addon)

	frame.rows = frame.rows or {}
	frame.liveRows = frame.liveRows or {}
	for i = 1, count do
		if not frame.rows[i] then
			frame.rows[i] = CreateRow(frame, i)
		end
		if not frame.liveRows[i] then
			frame.liveRows[i] = CreateLiveRow(frame, i)
		end
		if frame.ScrollFrame then
			frame.rows[i]:SetFrameLevel(frame.ScrollFrame:GetFrameLevel() + 1)
			frame.liveRows[i]:SetFrameLevel(frame.ScrollFrame:GetFrameLevel() + 2)
		end
		frame.rows[i]:ClearAllPoints()
		frame.liveRows[i]:ClearAllPoints()
		if i == 1 then
			frame.rows[i]:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -HEADER_HEIGHT)
			frame.rows[i]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -28, -HEADER_HEIGHT)
			frame.liveRows[i]:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -HEADER_HEIGHT)
			frame.liveRows[i]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -28, -HEADER_HEIGHT)
		else
			frame.rows[i]:SetPoint("TOPLEFT", frame.rows[i - 1], "BOTTOMLEFT", 0, -2)
			frame.rows[i]:SetPoint("TOPRIGHT", frame.rows[i - 1], "BOTTOMRIGHT", 0, -2)
			frame.liveRows[i]:SetPoint("TOPLEFT", frame.liveRows[i - 1], "BOTTOMLEFT", 0, -2)
			frame.liveRows[i]:SetPoint("TOPRIGHT", frame.liveRows[i - 1], "BOTTOMRIGHT", 0, -2)
		end
	end

	for i = count + 1, #frame.rows do
		frame.rows[i]:Hide()
	end
	for i = count + 1, #frame.liveRows do
		frame.liveRows[i]:Hide()
	end
end

local function EnsureLiveRows(addon)
	local frame = addon.MainWindow
	local count = GetVisibleRows(addon)

	frame.liveRows = frame.liveRows or {}
	for i = 1, count do
		if not frame.liveRows[i] then
			frame.liveRows[i] = CreateLiveRow(frame, i)
		end
		if frame.ScrollFrame then
			frame.liveRows[i]:SetFrameLevel(frame.ScrollFrame:GetFrameLevel() + 2)
		end
		frame.liveRows[i]:ClearAllPoints()
		if i == 1 then
			frame.liveRows[i]:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -HEADER_HEIGHT)
			frame.liveRows[i]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -28, -HEADER_HEIGHT)
		else
			frame.liveRows[i]:SetPoint("TOPLEFT", frame.liveRows[i - 1], "BOTTOMLEFT", 0, -2)
			frame.liveRows[i]:SetPoint("TOPRIGHT", frame.liveRows[i - 1], "BOTTOMRIGHT", 0, -2)
		end
	end

	for i = count + 1, #frame.liveRows do
		frame.liveRows[i]:Hide()
	end
end

local function GetEnhancedMaxTargets(addon)
	local cache = addon.db and addon.db.profile and addon.db.profile.cache or {}
	local maxTargets = tonumber(cache.maxTargets) or 20
	if maxTargets < 0 then
		maxTargets = 0
	end
	return math.floor(maxTargets)
end

local function HideVanillaSecureRows(addon)
	local frame = addon.MainWindow
	if not frame or not frame.rows then
		return
	end
	if InCombatLockdown and InCombatLockdown() then
		return
	end
	for i = 1, #frame.rows do
		if frame.rows[i] then
			frame.rows[i]:Hide()
		end
	end
end

local function EnsureEnhancedButton(addon, index)
	local frame = addon.MainWindow
	if not frame then
		return nil
	end
	frame.enhancedButtons = frame.enhancedButtons or {}
	if frame.enhancedButtons[index] then
		return frame.enhancedButtons[index]
	end

	local name = "XTargets_EnhancedTarget" .. tostring(index)
	local button = _G[name] or CreateFrame("Button", name, frame, "SecureActionButtonTemplate")
	button.xtOwnerAddon = addon
	button:SetWidth(1)
	button:SetHeight(1)
	button:RegisterForClicks("AnyUp")
	button:SetAttribute("type1", "macro")
	button:SetAttribute("macrotext1", "")
	if not button.xtTargetMenuHooked then
		button:HookScript("OnClick", function(self, mouseButton)
			if mouseButton == "RightButton" and self.preparedName and ShowTargetMenu then
				local owner = self.xtOwnerAddon or addon
				local ownerFrame = owner and owner.MainWindow or self:GetParent()
				ShowTargetMenu(ownerFrame, owner or XTargets, self.preparedName, self)
			end
		end)
		button.xtTargetMenuHooked = true
	end
	button:Disable()
	button:Hide()
	frame.enhancedButtons[index] = button
	return button
end

local function ResetEnhancedMaps(addon)
	local frame = addon.MainWindow
	if not frame then
		return
	end
	frame.enhancedByName = {}
	frame.enhancedButtonNames = {}
end

local function PrepareEnhancedButtons(addon, entries)
	if InCombatLockdown and InCombatLockdown() then
		return
	end

	local frame = addon.MainWindow
	if not frame then
		return
	end

	local maxTargets = GetEnhancedMaxTargets(addon)
	ResetEnhancedMaps(addon)

	local used = 0
	local seen = {}
	entries = entries or {}
	for i = 1, #entries do
		local entry = entries[i]
		local key = entry and entry.name and lower(entry.name)
		if key and entry.canTarget ~= false and not seen[key] and used < maxTargets then
			used = used + 1
			seen[key] = true
			local button = EnsureEnhancedButton(addon, used)
			if button then
				button.preparedName = entry.name
				button.preparedKey = key
				button:SetAttribute("macrotext1", "/targetexact " .. entry.name)
				button:Disable()
				button:Hide()
				frame.enhancedByName[key] = button
				frame.enhancedButtonNames[used] = entry.name
			end
		end
	end

	for i = used + 1, #(frame.enhancedButtons or {}) do
		local button = frame.enhancedButtons[i]
		if button then
			button.preparedName = nil
			button.preparedKey = nil
			button:SetAttribute("macrotext1", "")
			button:Disable()
			button:Hide()
		end
	end
end

local function HideUnusedEnhancedButtons(addon, usedButtons)
	local frame = addon.MainWindow
	if not frame or not frame.enhancedButtons then
		return
	end
	usedButtons = usedButtons or {}
	for i = 1, #frame.enhancedButtons do
		local button = frame.enhancedButtons[i]
		if button and not usedButtons[button] then
			button:Disable()
			button:Hide()
		end
	end
end

local function PlaceEnhancedButton(addon, rowIndex, targetName, usedButtons)
	local frame = addon.MainWindow
	if not frame or not frame.enhancedByName or not targetName then
		return false
	end

	local key = lower(targetName)
	local button = frame.enhancedByName[key]
	local row = frame.liveRows and frame.liveRows[rowIndex]
	if not button or not row then
		return false
	end

	button:Disable()
	button:ClearAllPoints()
	button:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
	button:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
	if not (InCombatLockdown and InCombatLockdown()) and button.SetFrameLevel and row.GetFrameLevel then
		button:SetFrameLevel(row:GetFrameLevel() + 1)
	end
	button:Show()
	button:Enable()
	usedButtons[button] = true
	return true
end

local function RenderEnhancedState(addon, targets, slots, includeCombatSeen)
	local visibleRows = GetVisibleRows(addon)
	local byName = BuildTargetLookup(targets)
	AddIntakeTargetToLookup(addon, byName)
	local renderTargets = BuildRenderTargets(addon, targets)
	local used = {}
	local freeRows = {}
	local usedButtons = {}
	local listMode = addon.GetMode and addon:GetMode() == "list"

	ClearVisualRows(addon, 1, visibleRows)

	if includeCombatSeen then
		NoteCombatSeen(addon, renderTargets)
	end

	local activeIndex = 0
	for i = 1, visibleRows do
		local slot = slots and slots[i]
		local key = slot and slot.name and lower(slot.name)
		local target = key and byName[key]
		local entry = slot and slot.name and addon.GetCacheEntry and addon:GetCacheEntry(slot.name)
		local locked = slot and (slot.locked or (entry and (entry.locked or entry.timestamp == ns.CACHE_LOCKED_TIMESTAMP)))
		local displayIndex = slot and slot.activeIndex
		if displayIndex and displayIndex > activeIndex then
			activeIndex = displayIndex
		end

		if slot and slot.name then
			used[key] = true
			local displayName = FormatDisplay(displayIndex, { name = slot.name, displayName = slot.displayName or (target and target.displayName) or slot.name })
			local mode
			local shouldShow = false
			if target then
				mode = "clickable"
				if slot.mode == "list-extra" then
					mode = slot.canTarget ~= false and "extra-clickable" or "extra"
				end
				shouldShow = true
			elseif slot.showWhenMissing or (includeCombatSeen and addon.combatSeenLookup and addon.combatSeenLookup[key]) then
				mode = "missing"
				shouldShow = true
			end

			if shouldShow then
				local hasButton = slot.canTarget ~= false and PlaceEnhancedButton(addon, i, slot.name, usedButtons)
				if not hasButton then
					if mode == "clickable" or mode == "missing" then
						mode = "new"
					elseif mode == "extra-clickable" then
						mode = "extra"
					end
				end
				RenderVisualRow(addon, i, mode, displayName, slot.name, locked)
			else
				RenderVisualRow(addon, i, "blank", nil, nil, false)
				freeRows[#freeRows + 1] = i
			end
		else
			RenderVisualRow(addon, i, "blank", nil, nil, false)
			freeRows[#freeRows + 1] = i
		end
	end

	local showListExtras = true
	if listMode and addon.GetActiveList then
		local list = addon:GetActiveList()
		if list then
			showListExtras = list.showExtras ~= false
		end
	end

	local freeIndex = 1
	for i = 1, #renderTargets do
		local target = renderTargets[i]
		local key = target and target.name and lower(target.name)
		if key and not used[key] and freeIndex <= #freeRows then
			if (not listMode) or showListExtras then
				activeIndex = activeIndex + 1
				local mode = listMode and "extra" or "new"
				local rowIndex = freeRows[freeIndex]
				local hasButton = PlaceEnhancedButton(addon, rowIndex, target.name, usedButtons)
				if hasButton then
					mode = listMode and "extra-clickable" or "clickable"
				end
				RenderVisualRow(addon, rowIndex, mode, FormatDisplay(activeIndex, target), target.name, false)
				used[key] = true
				freeIndex = freeIndex + 1
			end
		end
	end

	HideUnusedEnhancedButtons(addon, usedButtons)
end

local function UpdateEnhancedWindow(addon, targets)
	local frame = addon.MainWindow
	if not frame then
		return
	end

	targets = targets or {}
	local total = #targets
	local visibleRows = GetVisibleRows(addon)
	EnsureLiveRows(addon)
	HideVanillaSecureRows(addon)

	local offset = FauxScrollFrame_GetOffset(frame.ScrollFrame)
	local entries = addon.GetDisplayEntries and addon:GetDisplayEntries(targets) or {}
	local displayTotal = #entries
	FauxScrollFrame_Update(frame.ScrollFrame, displayTotal, visibleRows, ROW_STEP)

	local mobCount = 0
	for i = 1, total do
		mobCount = mobCount + (targets[i].count or 1)
	end
	frame.CountText:SetText(mobCount .. " found")
	if frame.ModeText and addon.GetModeLabel then
		frame.ModeText:SetText(addon:GetModeLabel() .. " +")
	end

	local slots = addon.BuildSecureSlots and addon:BuildSecureSlots(targets, visibleRows, offset) or {}
	if not (InCombatLockdown and InCombatLockdown()) then
		local prepareEntries = {}
		for i = 1, visibleRows do
			if slots[i] then
				prepareEntries[#prepareEntries + 1] = slots[i]
			end
		end
		for i = 1, #entries do
			prepareEntries[#prepareEntries + 1] = entries[i]
		end
		PrepareEnhancedButtons(addon, prepareEntries)
	end

	RenderEnhancedState(addon, targets, slots, true)
end

function ns.ResizeWindow(addon)
	if not addon.MainWindow then
		return
	end

	local frame = addon.MainWindow
	frame:SetWidth(Clamp(frame:GetWidth() or 320, MIN_WIDTH, MAX_WIDTH))
	frame:SetHeight(Clamp(frame:GetHeight() or GetSavedHeight(addon), RowsToHeight(MIN_ROWS), RowsToHeight(MAX_ROWS)))
	if addon.IsEnhancedUIEnabled and addon:IsEnhancedUIEnabled() then
		EnsureLiveRows(addon)
	elseif InCombatLockdown and InCombatLockdown() then
		EnsureLiveRows(addon)
	else
		EnsureRows(addon)
	end
	ns.UpdateWindow(addon, addon.targets or {})
end

function ns.CreateWindow(addon)
	if addon.MainWindow then
		return
	end

	local frame = CreateFrame("Frame", "XTargets_MainWindow", UIParent)
	addon.MainWindow = frame
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	if frame.SetResizable then
		frame:SetResizable(true)
	end
	frame:EnableMouse(true)
	frame:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	frame:SetBackdropColor(0.05, 0.05, 0.05, 0.94)
	frame:SetBackdropBorderColor(0.45, 0.45, 0.45, 1)

	ApplyWindowState(addon)
	ns.ApplyScale(addon)

	frame.MenuButton = CreateFrame("Button", nil, frame)
	frame.MenuButton:SetWidth(18)
	frame.MenuButton:SetHeight(18)
	frame.MenuButton:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -6)
	frame.MenuButton.icon = frame.MenuButton:CreateTexture(nil, "ARTWORK")
	frame.MenuButton.icon:SetPoint("TOPLEFT", frame.MenuButton, "TOPLEFT", 1, -1)
	frame.MenuButton.icon:SetPoint("BOTTOMRIGHT", frame.MenuButton, "BOTTOMRIGHT", -1, 1)
	frame.MenuButton.icon:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")
	frame.MenuButton.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	frame.MenuButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
	frame.MenuButton:SetScript("OnClick", function()
		ToggleMenu(frame)
	end)

	frame.Title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	frame.Title:SetPoint("TOPLEFT", frame, "TOPLEFT", 30, -10)
	frame.Title:SetText("XTargets")

	frame.Menu = CreateHeaderMenu(frame, addon)
	frame.TargetMenu = CreateTargetMenu(frame, addon)

	frame.ModeText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	frame.ModeText:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -32, -11)
	frame.ModeText:SetText("Dyn")

	frame.CountText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	frame.CountText:SetPoint("RIGHT", frame.ModeText, "LEFT", -6, 0)
	frame.CountText:SetText("0 found")

	frame.Close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	frame.Close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
	frame.Close:SetScript("OnClick", function()
		addon.db.profile.showWindow = false
		frame:Hide()
	end)


	frame.ResizeGrip = CreateFrame("Button", nil, frame)
	frame.ResizeGrip:SetWidth(16)
	frame.ResizeGrip:SetHeight(16)
	frame.ResizeGrip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 6)
	frame.ResizeGrip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	frame.ResizeGrip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	frame.ResizeGrip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	frame.ResizeGrip:SetScript("OnMouseDown", function(self, button)
		if button == "LeftButton" and not addon.db.profile.lockWindow then
			frame:StartSizing("BOTTOMRIGHT")
			frame.isSizing = true
		end
	end)
	frame.ResizeGrip:SetScript("OnMouseUp", function()
		if frame.isSizing then
			frame:StopMovingOrSizing()
			frame.isSizing = false
			SaveWindowState(addon)
			ns.ResizeWindow(addon)
		end
	end)
	ns.UpdateLockState(addon)

	frame.ScrollFrame = CreateFrame("ScrollFrame", "XTargets_ScrollFrame", frame, "FauxScrollFrameTemplate")
	frame.ScrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -HEADER_HEIGHT)
	frame.ScrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -28, FOOTER_HEIGHT)
	frame.ScrollFrame:SetScript("OnVerticalScroll", function(self, offset)
		FauxScrollFrame_OnVerticalScroll(self, offset, ROW_STEP, function()
			ns.UpdateWindow(addon, addon.targets or {})
		end)
	end)

	frame:SetScript("OnMouseDown", function(self, button)
		if button == "LeftButton" and not addon.db.profile.lockWindow then
			self:StartMoving()
			self.isMoving = true
		end
	end)
	frame:SetScript("OnMouseUp", function(self)
		if self.isMoving then
			self:StopMovingOrSizing()
			self.isMoving = false
			SaveWindowState(addon)
		end
	end)
	frame:SetScript("OnHide", function()
		addon.db.profile.showWindow = false
	end)
	frame:SetScript("OnShow", function()
		addon.db.profile.showWindow = true
		addon:Refresh()
	end)
	frame:SetScript("OnSizeChanged", function(self)
		SaveWindowState(addon)
	end)

	ns.ResizeWindow(addon)
end

function ns.UpdateWindow(addon, targets)
	local frame = addon.MainWindow
	if not frame then
		return
	end

	if addon.IsEnhancedUIEnabled and addon:IsEnhancedUIEnabled() then
		UpdateEnhancedWindow(addon, targets or {})
		return
	end

	if not (InCombatLockdown and InCombatLockdown()) then
		HideUnusedEnhancedButtons(addon, {})
	end

	targets = targets or {}
	local total = #targets
	local visibleRows = GetVisibleRows(addon)
	local inCombat = InCombatLockdown and InCombatLockdown()
	if inCombat then
		EnsureLiveRows(addon)
	else
		EnsureRows(addon)
	end

	local offset = FauxScrollFrame_GetOffset(frame.ScrollFrame)
	local displayTotal = total
	if addon.GetDisplayEntries then
		local displayEntries = addon:GetDisplayEntries(targets)
		displayTotal = #displayEntries
	end
	FauxScrollFrame_Update(frame.ScrollFrame, displayTotal, visibleRows, ROW_STEP)

	local mobCount = 0
	for i = 1, total do
		mobCount = mobCount + (targets[i].count or 1)
	end
	frame.CountText:SetText(mobCount .. " found")
	if frame.ModeText and addon.GetModeLabel then
		frame.ModeText:SetText(addon:GetModeLabel())
	end

	if inCombat then
		RenderFrozenState(addon, targets, addon.secureSlots or {}, true)
		return
	end

	addon.secureSlots = addon.secureSlots or {}
	local slots = addon.BuildSecureSlots and addon:BuildSecureSlots(targets, visibleRows, offset) or {}
	local byName = BuildTargetLookup(targets)
	AddIntakeTargetToLookup(addon, byName)

	for i = 1, visibleRows do
		local slot = slots[i]
		local target = slot and slot.name and byName[lower(slot.name)]
		SetSecureRow(addon, i, slot, target)
	end

	for i = visibleRows + 1, MAX_ROWS do
		addon.secureSlots[i] = nil
	end
end
