local addonName, ns = ...

local TARGET_BUTTON_PREFIX = "XTargets_KeyTarget"
local LIST_BUTTON_PREFIX = "XTargets_SelectList_"
local TOGGLE_BUTTON_NAME = "XTargets_ToggleModeButton"
local OWNER_FRAME_NAME = "XTargets_BindingOwner"

local gsub = string.gsub
local lower = string.lower
local floor = math.floor

local function Trim(value)
	value = value or ""
	value = gsub(value, "^%s+", "")
	value = gsub(value, "%s+$", "")
	return value
end

local function SafeId(id)
	return gsub(tostring(id or ""), "[^%w_]", "_")
end

local function ClickAction(buttonName)
	return "CLICK " .. buttonName .. ":LeftButton"
end

local function EnsureBindingProfile(addon)
	local profile = addon.db.profile
	profile.bindings = profile.bindings or {}
	profile.bindings.targets = profile.bindings.targets or {}
	return profile.bindings
end

local function GetCacheMax(addon)
	local cache = addon.db.profile.cache or {}
	local maxTargets = tonumber(cache.maxTargets) or 20
	if maxTargets < 0 then
		maxTargets = 0
	end
	return floor(maxTargets)
end

local function GetTargetButtonName(index)
	return TARGET_BUTTON_PREFIX .. tostring(index)
end

local function GetListButtonName(id)
	return LIST_BUTTON_PREFIX .. SafeId(id)
end

local function EnsureOwnerFrame(addon)
	if addon.bindingOwnerFrame then
		return addon.bindingOwnerFrame
	end

	local frame = _G[OWNER_FRAME_NAME] or CreateFrame("Frame", OWNER_FRAME_NAME, UIParent)
	addon.bindingOwnerFrame = frame
	return frame
end

local function EnsureToggleButton(addon)
	if addon.toggleModeButton then
		return addon.toggleModeButton
	end

	local button = _G[TOGGLE_BUTTON_NAME] or CreateFrame("Button", TOGGLE_BUTTON_NAME, UIParent)
	button:SetWidth(1)
	button:SetHeight(1)
	button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -10, -10)
	button:RegisterForClicks("AnyUp")
	button:SetScript("OnClick", function()
		if XTargets and XTargets.ToggleMode then
			XTargets:ToggleMode()
		end
	end)
	button:Show()
	addon.toggleModeButton = button
	return button
end

local function EnsureListButton(addon, id)
	addon.listBindingButtons = addon.listBindingButtons or {}
	if addon.listBindingButtons[id] then
		return addon.listBindingButtons[id]
	end

	local name = GetListButtonName(id)
	local button = _G[name] or CreateFrame("Button", name, UIParent)
	button:SetWidth(1)
	button:SetHeight(1)
	button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -10, -10)
	button:RegisterForClicks("AnyUp")
	button.listId = id
	button:SetScript("OnClick", function(self)
		if XTargets and XTargets.SelectListByBinding then
			XTargets:SelectListByBinding(self.listId)
		end
	end)
	button:Show()
	addon.listBindingButtons[id] = button
	return button
end

local function EnsureTargetButton(addon, index)
	addon.keyTargetButtons = addon.keyTargetButtons or {}
	if addon.keyTargetButtons[index] then
		return addon.keyTargetButtons[index]
	end

	local name = GetTargetButtonName(index)
	local button = _G[name] or CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
	button:SetWidth(1)
	button:SetHeight(1)
	button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -10, -10)
	button:RegisterForClicks("AnyUp")
	button:SetAttribute("type1", "macro")
	button:SetAttribute("macrotext1", "")
	button:Show()
	addon.keyTargetButtons[index] = button
	return button
end

local function EnsureTargetButtons(addon)
	if InCombatLockdown and InCombatLockdown() then
		addon.pendingBindingButtonSetup = true
		return
	end

	local maxTargets = GetCacheMax(addon)
	for i = 1, maxTargets do
		EnsureTargetButton(addon, i)
	end
end

local function EnsureBindingButtons(addon)
	if InCombatLockdown and InCombatLockdown() then
		addon.pendingBindingButtonSetup = true
		return
	end

	EnsureOwnerFrame(addon)
	EnsureToggleButton(addon)
	EnsureTargetButtons(addon)

	local lists = addon.db.profile.lists or {}
	for id in pairs(lists) do
		EnsureListButton(addon, id)
	end
	addon.pendingBindingButtonSetup = nil
end

local function GetAction(kind, id)
	if kind == "target" then
		return ClickAction(GetTargetButtonName(id))
	elseif kind == "toggleMode" then
		return ClickAction(TOGGLE_BUTTON_NAME)
	elseif kind == "list" then
		return ClickAction(GetListButtonName(id))
	end
	return nil
end

local function IsXTargetsAction(action)
	return action and action ~= "" and string.find(action, "^CLICK XTargets_") ~= nil
end

local function GetActionLabel(kind, id)
	if kind == "target" then
		return "XTargets Target " .. tostring(id)
	elseif kind == "toggleMode" then
		return "XTargets Toggle Mode"
	elseif kind == "list" then
		local list = XTargets and XTargets.db and XTargets.db.profile.lists and XTargets.db.profile.lists[id]
		return "XTargets List " .. (list and list.name or tostring(id))
	end
	return "XTargets Binding"
end

local function ClearProfileKey(addon, key, keepKind, keepId)
	if not key or key == "" then
		return
	end

	local bindings = EnsureBindingProfile(addon)
	if not (keepKind == "toggleMode") and bindings.toggleMode == key then
		bindings.toggleMode = nil
	end

	for index, boundKey in pairs(bindings.targets) do
		if boundKey == key and not (keepKind == "target" and tostring(keepId) == tostring(index)) then
			bindings.targets[index] = nil
		end
	end

	local lists = addon.db.profile.lists or {}
	for id, list in pairs(lists) do
		if list.binding == key and not (keepKind == "list" and tostring(keepId) == tostring(id)) then
			list.binding = nil
		end
	end
end

local function StoreProfileBinding(addon, kind, id, key)
	local bindings = EnsureBindingProfile(addon)
	key = Trim(key)
	if key == "" then
		if kind == "target" then
			bindings.targets[tostring(id)] = nil
		elseif kind == "toggleMode" then
			bindings.toggleMode = nil
		elseif kind == "list" then
			local list = addon.db.profile.lists and addon.db.profile.lists[id]
			if list then
				list.binding = nil
			end
		end
		return
	end

	ClearProfileKey(addon, key, kind, id)
	if kind == "target" then
		bindings.targets[tostring(id)] = key
	elseif kind == "toggleMode" then
		bindings.toggleMode = key
	elseif kind == "list" then
		local list = addon.db.profile.lists and addon.db.profile.lists[id]
		if list then
			list.binding = key
		end
	end
end

local function ClearPersistentAction(action)
	if not action or not GetBindingKey or not SetBinding then
		return
	end

	while true do
		local key = GetBindingKey(action)
		if not key then
			break
		end
		SetBinding(key)
	end
end

local function ApplyOneBinding(addon, key, buttonName)
	if not key or key == "" or not buttonName then
		return
	end

	if SetOverrideBindingClick and addon.bindingOwnerFrame then
		SetOverrideBindingClick(addon.bindingOwnerFrame, false, key, buttonName, "LeftButton")
	elseif SetBinding then
		SetBinding(key, ClickAction(buttonName))
	end
end

function ns.SetupBindings(addon)
	EnsureBindingProfile(addon)
	EnsureBindingButtons(addon)
end

function ns.ApplyBindings(addon)
	if InCombatLockdown and InCombatLockdown() then
		addon.pendingBindingApply = true
		return
	end

	EnsureBindingProfile(addon)
	EnsureBindingButtons(addon)
	local owner = EnsureOwnerFrame(addon)
	local usingOverrides = SetOverrideBindingClick and ClearOverrideBindings

	if usingOverrides then
		ClearOverrideBindings(owner)
	else
		local bindings = EnsureBindingProfile(addon)
		for index in pairs(bindings.targets) do
			ClearPersistentAction(GetAction("target", index))
		end
		ClearPersistentAction(GetAction("toggleMode"))
		local lists = addon.db.profile.lists or {}
		for id in pairs(lists) do
			ClearPersistentAction(GetAction("list", id))
		end
	end

	local bindings = EnsureBindingProfile(addon)
	local maxTargets = GetCacheMax(addon)
	for i = 1, maxTargets do
		local key = bindings.targets[tostring(i)]
		if key and key ~= "" then
			EnsureTargetButton(addon, i)
			ApplyOneBinding(addon, key, GetTargetButtonName(i))
		end
	end

	if bindings.toggleMode and bindings.toggleMode ~= "" then
		EnsureToggleButton(addon)
		ApplyOneBinding(addon, bindings.toggleMode, TOGGLE_BUTTON_NAME)
	end

	local lists = addon.db.profile.lists or {}
	for id, list in pairs(lists) do
		if list.binding and list.binding ~= "" then
			EnsureListButton(addon, id)
			ApplyOneBinding(addon, list.binding, GetListButtonName(id))
		end
	end

	if not usingOverrides and SaveBindings and GetCurrentBindingSet then
		SaveBindings(GetCurrentBindingSet())
	end

	addon.pendingBindingApply = nil
end

function ns.UpdateKeyTargetButtons(addon, targets)
	if InCombatLockdown and InCombatLockdown() then
		return
	end
	if not addon.GetDisplayEntries then
		return
	end

	EnsureTargetButtons(addon)
	local maxTargets = GetCacheMax(addon)
	local entries = addon:GetDisplayEntries(targets or {})
	local names = {}
	for i = 1, #entries do
		local entry = entries[i]
		local index = entry and tonumber(entry.activeIndex)
		if index and index >= 1 and index <= maxTargets and entry.name and entry.canTarget ~= false and not names[index] then
			names[index] = entry.name
		end
	end

	for i = 1, maxTargets do
		local button = EnsureTargetButton(addon, i)
		if button then
			local name = names[i]
			if name and name ~= "" then
				button:SetAttribute("macrotext1", "/targetexact " .. name)
			else
				button:SetAttribute("macrotext1", "")
			end
		end
	end
end

function ns.NotifyBindingOptionsChanged(addon)
	local registry = LibStub and LibStub("AceConfigRegistry-3.0", true)
	if registry then
		registry:NotifyChange("XTargets")
	end
end

StaticPopupDialogs = StaticPopupDialogs or {}
StaticPopupDialogs["XTARGETS_BINDING_CONFLICT"] = {
	text = "%s is already bound to %s. Replace it?",
	button1 = YES or "Yes",
	button2 = NO or "No",
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
	OnAccept = function(self, data)
		if data and data.addon and data.addon.SetBindingKey then
			data.addon:SetBindingKey(data.kind, data.id, data.key, true)
		end
	end,
	OnCancel = function(self, data)
		if data and data.addon and ns.NotifyBindingOptionsChanged then
			ns.NotifyBindingOptionsChanged(data.addon)
		end
	end,
}

local function ExistingBindingConflicts(key, ownAction)
	if not key or key == "" or not GetBindingAction then
		return nil
	end
	local oldAction = GetBindingAction(key)
	if oldAction and oldAction ~= "" and oldAction ~= ownAction and not IsXTargetsAction(oldAction) then
		return oldAction
	end
	return nil
end

function XTargets:GetBindingKey(kind, id)
	local bindings = EnsureBindingProfile(self)
	if kind == "target" then
		return bindings.targets[tostring(id)] or ""
	elseif kind == "toggleMode" then
		return bindings.toggleMode or ""
	elseif kind == "list" then
		local list = self.db.profile.lists and self.db.profile.lists[id]
		return list and list.binding or ""
	end
	return ""
end

function XTargets:SetBindingKey(kind, id, key, confirmed)
	if InCombatLockdown and InCombatLockdown() then
		self:Print("Cannot change keybindings during combat.")
		ns.NotifyBindingOptionsChanged(self)
		return
	end

	key = Trim(key)
	local action = GetAction(kind, id)
	if not action then
		return
	end

	if key ~= "" and not confirmed then
		local conflict = ExistingBindingConflicts(key, action)
		if conflict then
			if StaticPopup_Show then
				StaticPopup_Show("XTARGETS_BINDING_CONFLICT", key, conflict, {
					addon = self,
					kind = kind,
					id = id,
					key = key,
				})
			else
				self:Print(key .. " is already bound to " .. conflict .. ".")
			end
			ns.NotifyBindingOptionsChanged(self)
			return
		end
	end

	StoreProfileBinding(self, kind, id, key)
	ns.ApplyBindings(self)
	ns.NotifyBindingOptionsChanged(self)
end

function XTargets:GetBindingLabel(kind, id)
	return GetActionLabel(kind, id)
end

function XTargets:ApplyProfileBindings()
	ns.ApplyBindings(self)
end

function XTargets:RefreshBindingOptions()
	ns.NotifyBindingOptionsChanged(self)
end
