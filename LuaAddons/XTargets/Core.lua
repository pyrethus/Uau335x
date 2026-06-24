local addonName, ns = ...

local XTargets = LibStub("AceAddon-3.0"):NewAddon("XTargets", "AceConsole-3.0", "AceEvent-3.0", "AceTimer-3.0")
_G.XTargets = XTargets
ns.addon = XTargets

local lower = string.lower
local sort = table.sort
local CACHE_LOCKED_TIMESTAMP = 2147483647
ns.CACHE_LOCKED_TIMESTAMP = CACHE_LOCKED_TIMESTAMP

local defaults = {
	profile = {
		mode = "dyn",
		targetIntake = "off",
		activeListId = nil,
		listSerial = 0,
		lists = {},
		listDraftName = "",
		listDraftTarget = "",
		listSelectedTarget = nil,
		refreshRate = 1.0,
		showWindow = true,
		lockWindow = false,
		cache = {
			currentTick = 0,
			maxTargets = 20,
			entries = {},
		},
		bindings = {
			targets = {},
			toggleMode = nil,
		},
		window = {
			point = "CENTER",
			relativePoint = "CENTER",
			x = 0,
			y = 0,
			width = 320,
			height = 354,
			scale = 1,
		},
	},
}

local function Trim(value)
	value = value or ""
	value = string.gsub(value, "^%s+", "")
	value = string.gsub(value, "%s+$", "")
	return value
end

local function CacheKey(name)
	name = Trim(name)
	if name == "" then
		return nil
	end
	return lower(name)
end

local function EnsureCache(addon)
	local profile = addon.db.profile
	profile.cache = profile.cache or {}
	profile.cache.entries = profile.cache.entries or {}
	profile.cache.currentTick = profile.cache.currentTick or 0
	profile.cache.maxTargets = tonumber(profile.cache.maxTargets) or 20
	if profile.cache.maxTargets < 0 then
		profile.cache.maxTargets = 0
	end
	return profile.cache
end

local function EnsureLists(addon)
	local profile = addon.db.profile
	profile.mode = profile.mode == "list" and "list" or "dyn"
	profile.lists = profile.lists or {}
	profile.listSerial = tonumber(profile.listSerial) or 0
	profile.listDraftName = profile.listDraftName or ""
	profile.listDraftTarget = profile.listDraftTarget or ""

	if profile.activeListId and not profile.lists[profile.activeListId] then
		profile.activeListId = nil
	end

	if not profile.activeListId then
		local firstId
		for id in pairs(profile.lists) do
			if not firstId or id < firstId then
				firstId = id
			end
		end
		profile.activeListId = firstId
	end

	for id, list in pairs(profile.lists) do
		list.id = id
		list.name = list.name or id
		list.targets = list.targets or {}
		if list.showExtras == nil then
			list.showExtras = true
		end
		if list.extrasSelectable == nil then
			list.extrasSelectable = true
		end
		if list.targetIntake ~= "hostile" and list.targetIntake ~= "attackable" then
			list.targetIntake = "off"
		end
		if list.binding == "" then
			list.binding = nil
		end
	end

	return profile.lists
end

local function GetEntry(addon, name, create)
	name = Trim(name)
	local key = CacheKey(name)
	if not key then
		return nil, nil
	end

	local cache = EnsureCache(addon)
	local entry = cache.entries[key]
	if not entry and create then
		entry = {
			name = name,
			timestamp = 0,
			count = 0,
			locked = false,
		}
		cache.entries[key] = entry
	end
	if entry then
		entry.name = entry.name or name
	end
	return entry, key
end

local function CacheEntryLess(a, b)
	local aLocked = a.locked or a.timestamp == CACHE_LOCKED_TIMESTAMP
	local bLocked = b.locked or b.timestamp == CACHE_LOCKED_TIMESTAMP
	if aLocked ~= bLocked then
		return aLocked
	end
	local at = tonumber(a.timestamp) or 0
	local bt = tonumber(b.timestamp) or 0
	if at ~= bt then
		return at > bt
	end
	return lower(a.name or "") < lower(b.name or "")
end

local function ListEntryLess(a, b)
	return lower(a.name or "") < lower(b.name or "")
end

local function FormatNameCount(name, count)
	if not name then
		return nil
	end
	count = tonumber(count) or 1
	if count > 1 then
		return name .. " x" .. count
	end
	return name
end

local function FormatCacheDisplay(entry)
	if not entry or not entry.name then
		return nil
	end
	return FormatNameCount(entry.name, entry.count)
end

local function BuildTargetLookup(targets)
	local byName = {}
	targets = targets or {}
	for i = 1, #targets do
		local target = targets[i]
		local key = target and target.name and CacheKey(target.name)
		if key then
			byName[key] = target
		end
	end
	return byName
end


local UAU335X_FEATURE_UI_STATE = 2

local function SafeCall(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end

	local ok, a, b, c, d = pcall(fn, ...)
	if ok then
		return a, b, c, d
	end

	return nil
end

local function BoolResult(value)
	return value == true or value == 1
end

local function MaskHas(mask, bit)
	mask = tonumber(mask) or 0
	bit = tonumber(bit) or 0
	if mask <= 0 or bit <= 0 then
		return false
	end
	return (mask % (bit * 2)) >= bit
end

local function VersionToString(a, b, c, d)
	if type(a) == "string" then
		return a
	end
	if a ~= nil and b ~= nil and c ~= nil then
		local text = tostring(a) .. "." .. tostring(b) .. "." .. tostring(c)
		if d ~= nil then
			text = text .. " (" .. tostring(d) .. ")"
		end
		return text
	end
	return nil
end

local function DetectUau335xRuntime()
	local runtime = {
		isLoaded = false,
		clientType = "vanilla-335a",
		version = nil,
		featureMask = 0,
		featureText = "none",
		features = {},
		uiState = false,
	}

	local loaded = _G.isUau335x == true
	local isRuntime = SafeCall(_G.IsUau335x)
	if isRuntime ~= nil then
		loaded = BoolResult(isRuntime)
	end
	if not loaded then
		return runtime
	end

	runtime.isLoaded = true
	runtime.clientType = SafeCall(_G.GetUau335xClientTypeString) or SafeCall(_G.GetUau335xClientType) or "uau335x"

	local versionA, versionB, versionC, versionD = SafeCall(_G.GetUau335xVersion)
	runtime.version = VersionToString(versionA, versionB, versionC, versionD) or SafeCall(_G.GetUau335xVersionString)

	runtime.featureMask = tonumber(SafeCall(_G.GetUau335xFeatureMask)) or 0
	runtime.featureText = SafeCall(_G.GetUau335xFeatureMaskString) or SafeCall(_G.GetUau335xFeatures) or runtime.featureText

	local hasUiState = SafeCall(_G.HasUau335xFeature, "ui-state")
	if hasUiState == nil then
		hasUiState = SafeCall(_G.HasUau335xFeature, UAU335X_FEATURE_UI_STATE)
	end

	runtime.uiState = BoolResult(hasUiState) or MaskHas(runtime.featureMask, UAU335X_FEATURE_UI_STATE)
	runtime.features["ui-state"] = runtime.uiState

	return runtime
end

function XTargets:GetMode()
	EnsureLists(self)
	return self.db.profile.mode == "list" and "list" or "dyn"
end

function XTargets:SetMode(mode)
	EnsureLists(self)
	mode = mode == "list" and "list" or "dyn"
	if InCombatLockdown and InCombatLockdown() then
		self:Print("Cannot switch mode during combat.")
		return false
	end
	self.db.profile.mode = mode
	self.secureSlots = {}
	self:Refresh()
	return true
end

function XTargets:ToggleMode()
	local mode = self:GetMode() == "list" and "dyn" or "list"
	return self:SetMode(mode)
end

function XTargets:GetModeLabel()
	return self:GetMode() == "list" and "List" or "Dyn"
end

function XTargets:RefreshUau335xRuntime()
	self.uau335xRuntime = DetectUau335xRuntime()
	return self.uau335xRuntime
end

function XTargets:GetUau335xRuntime()
	if not self.uau335xRuntime then
		return self:RefreshUau335xRuntime()
	end
	return self.uau335xRuntime
end

function XTargets:IsUau335xLoaded()
	local runtime = self:GetUau335xRuntime()
	return runtime and runtime.isLoaded == true
end

function XTargets:HasUau335xFeature(feature)
	local runtime = self:GetUau335xRuntime()
	if not runtime or not runtime.features then
		return false
	end
	return runtime.features[feature] == true
end

function XTargets:GetClientFlavorLabel()
	local runtime = self:GetUau335xRuntime()
	if runtime and runtime.uiState then
		return "Uau335x / ui-state"
	elseif runtime and runtime.isLoaded then
		return "Uau335x / vanilla-safe"
	end
	return "Vanilla 3.3.5a"
end

function XTargets:GetRuntimeStatusText()
	local runtime = self:GetUau335xRuntime()
	local label = self:GetClientFlavorLabel()
	if runtime and runtime.isLoaded then
		local version = runtime.version and (" " .. runtime.version) or ""
		return label .. version .. "; features: " .. (runtime.featureText or "none")
	end
	return label .. "; Uau335x not detected"
end

function XTargets:IsEnhancedUIEnabled()
	return self:HasUau335xFeature("ui-state")
end

local function NormalizeIntakeMode(mode)
	if mode == "hostile" or mode == "attackable" then
		return mode
	end
	return "off"
end

function XTargets:GetDynTargetIntake()
	self.db.profile.targetIntake = NormalizeIntakeMode(self.db.profile.targetIntake)
	return self.db.profile.targetIntake
end

function XTargets:SetDynTargetIntake(mode)
	self.db.profile.targetIntake = NormalizeIntakeMode(mode)
	self:Refresh()
	return self.db.profile.targetIntake
end

function XTargets:GetListTargetIntake(list)
	list = list or self:GetActiveList()
	if not list then
		return "off"
	end
	list.targetIntake = NormalizeIntakeMode(list.targetIntake)
	return list.targetIntake
end

function XTargets:SetListTargetIntake(mode, list)
	list = list or self:GetActiveList()
	if not list then
		return "off"
	end
	list.targetIntake = NormalizeIntakeMode(mode)
	self:Refresh()
	return list.targetIntake
end

function XTargets:GetActiveTargetIntake()
	if self:GetMode() == "list" then
		return self:GetListTargetIntake()
	end
	return self:GetDynTargetIntake()
end

function XTargets:GetTargetDisposition(unit)
	unit = unit or "target"
	if UnitExists and not UnitExists(unit) then
		return "none", false, nil
	end

	local canAttack = UnitCanAttack and UnitCanAttack("player", unit) and true or false
	local reaction = UnitReaction and UnitReaction(unit, "player") or nil
	local hostile = canAttack and reaction and reaction <= 3 and true or false

	if hostile then
		return "hostile", canAttack, reaction
	elseif canAttack then
		return "attackable", canAttack, reaction
	elseif UnitCanAssist and UnitCanAssist("player", unit) then
		return "friendly", canAttack, reaction
	end
	return "neutral", canAttack, reaction
end

function XTargets:CurrentTargetPassesIntake(mode)
	mode = NormalizeIntakeMode(mode or self:GetActiveTargetIntake())
	if mode == "off" then
		return false
	end
	if UnitExists and not UnitExists("target") then
		return false
	end

	local disposition, canAttack, reaction = self:GetTargetDisposition("target")
	if mode == "attackable" then
		return canAttack and true or false
	end
	return canAttack and reaction and reaction <= 3 and true or false
end

function XTargets:GetCurrentIntakeTarget(mode)
	if not self:CurrentTargetPassesIntake(mode) then
		return nil
	end
	local name = self:GetCurrentTargetName()
	if not name then
		return nil
	end
	return {
		name = name,
		count = 1,
		displayName = FormatNameCount(name, 1),
		intake = true,
	}
end


function XTargets:GetCacheEntriesSorted()
	local cache = EnsureCache(self)
	local entries = {}
	for key, entry in pairs(cache.entries) do
		local timestamp = tonumber(entry.timestamp) or 0
		if entry.locked or timestamp > 0 then
			entries[#entries + 1] = entry
		end
	end
	sort(entries, CacheEntryLess)
	return entries
end

function XTargets:PruneCache()
	local cache = EnsureCache(self)
	local maxTargets = tonumber(cache.maxTargets) or 20
	if maxTargets < 0 then
		maxTargets = 0
	end

	local entries = self:GetCacheEntriesSorted()
	local keep = {}
	local keptNormal = 0
	for i = 1, #entries do
		local entry = entries[i]
		local key = entry and CacheKey(entry.name)
		local locked = entry and (entry.locked or entry.timestamp == CACHE_LOCKED_TIMESTAMP)
		if key and locked then
			keep[key] = true
		elseif key and keptNormal < maxTargets then
			keep[key] = true
			keptNormal = keptNormal + 1
		end
	end

	for key, entry in pairs(cache.entries) do
		local timestamp = tonumber(entry.timestamp) or 0
		if not keep[key] or (timestamp <= 0 and not entry.locked) then
			cache.entries[key] = nil
		end
	end
end

function XTargets:TouchVisibleTargets(targets)
	local cache = EnsureCache(self)
	cache.currentTick = (tonumber(cache.currentTick) or 0) + 1
	if cache.currentTick >= CACHE_LOCKED_TIMESTAMP - 1000 then
		cache.currentTick = 1
	end

	local tick = cache.currentTick
	targets = targets or {}
	local touched = {}
	for i = 1, #targets do
		local target = targets[i]
		if target and target.name then
			local key = CacheKey(target.name)
			if key then
				touched[key] = true
			end
			local entry = GetEntry(self, target.name, true)
			if entry then
				entry.name = target.name
				entry.count = target.count or 1
				entry.intake = false
				if entry.locked or entry.timestamp == CACHE_LOCKED_TIMESTAMP then
					entry.timestamp = CACHE_LOCKED_TIMESTAMP
					entry.locked = true
				else
					entry.timestamp = tick
					entry.locked = false
				end
			end
		end
	end

	local intakeTarget = self:GetCurrentIntakeTarget()
	self.intakeTarget = intakeTarget
	if intakeTarget and intakeTarget.name then
		local intakeKey = CacheKey(intakeTarget.name)
		local entry = GetEntry(self, intakeTarget.name, true)
		if entry then
			entry.name = intakeTarget.name
			entry.intake = true
			if not (intakeKey and touched[intakeKey]) then
				entry.count = 1
				if entry.locked or entry.timestamp == CACHE_LOCKED_TIMESTAMP then
					entry.timestamp = CACHE_LOCKED_TIMESTAMP
					entry.locked = true
				else
					entry.timestamp = tick
					entry.locked = false
				end
			end
		end
	end

	self:PruneCache()
end

function XTargets:SetCacheTimestamp(name, timestamp, locked)
	local entry = GetEntry(self, name, true)
	if not entry then
		return false
	end

	entry.timestamp = timestamp or 0
	entry.locked = locked and true or false
	if entry.locked then
		entry.timestamp = CACHE_LOCKED_TIMESTAMP
	end
	self:PruneCache()
	return true
end

function XTargets:RefTarget(name)
	local cache = EnsureCache(self)
	if self:SetCacheTimestamp(name, tonumber(cache.currentTick) or 0, false) then
		if ns.UpdateWindow then
			ns.UpdateWindow(self, self.targets or {})
		end
	end
end

function XTargets:UnrefTarget(name)
	if self:SetCacheTimestamp(name, 0, false) then
		if ns.UpdateWindow then
			ns.UpdateWindow(self, self.targets or {})
		end
	end
end

function XTargets:LockTarget(name)
	if self:SetCacheTimestamp(name, CACHE_LOCKED_TIMESTAMP, true) then
		if ns.UpdateWindow then
			ns.UpdateWindow(self, self.targets or {})
		end
	end
end

function XTargets:ClearCache(keepLocked)
	local cache = EnsureCache(self)
	if keepLocked then
		for key, entry in pairs(cache.entries) do
			local locked = entry and (entry.locked or entry.timestamp == CACHE_LOCKED_TIMESTAMP)
			if locked then
				entry.locked = true
				entry.timestamp = CACHE_LOCKED_TIMESTAMP
			else
				cache.entries[key] = nil
			end
		end
	else
		cache.entries = {}
	end

	if not (InCombatLockdown and InCombatLockdown()) then
		self.secureSlots = {}
	end

	if ns.UpdateWindow then
		ns.UpdateWindow(self, self.targets or {})
	end
end

function XTargets:ClearUnlockedCache()
	self:ClearCache(true)
	self:Print("Cleared cached targets except locked entries.")
end

function XTargets:ClearAllCache()
	self:ClearCache(false)
	self:Print("Cleared all cached targets.")
end

function XTargets:GetCacheEntry(name)
	local entry = GetEntry(self, name, false)
	return entry
end

function XTargets:GetCurrentTargetName()
	if UnitExists and not UnitExists("target") then
		return nil
	end

	local name = UnitName and UnitName("target")
	if name and name ~= "" then
		return name
	end
	return nil
end

function XTargets:RefCurrentTarget()
	local name = self:GetCurrentTargetName()
	if not name then
		self:Print("No target selected.")
		return
	end
	self:RefTarget(name)
	self:Print("Referenced: " .. name)
end

function XTargets:UnrefCurrentTarget()
	local name = self:GetCurrentTargetName()
	if not name then
		self:Print("No target selected.")
		return
	end
	self:UnrefTarget(name)
	self:Print("Unreferenced: " .. name)
end

function XTargets:LockCurrentTarget()
	local name = self:GetCurrentTargetName()
	if not name then
		self:Print("No target selected.")
		return
	end
	self:LockTarget(name)
	self:Print("Locked: " .. name)
end

function XTargets:GetListValues()
	EnsureLists(self)
	local values = {}
	for id, list in pairs(self.db.profile.lists) do
		values[id] = list.name or id
	end
	return values
end

function XTargets:GetActiveList()
	EnsureLists(self)
	local id = self.db.profile.activeListId
	if id then
		return self.db.profile.lists[id], id
	end
	return nil, nil
end

function XTargets:GetActiveListName()
	local list = self:GetActiveList()
	return list and list.name or ""
end

function XTargets:SetActiveList(id)
	EnsureLists(self)
	if InCombatLockdown and InCombatLockdown() then
		self:Print("Cannot switch lists during combat.")
		return false
	end
	if id and self.db.profile.lists[id] then
		self.db.profile.activeListId = id
		self.db.profile.listSelectedTarget = nil
		self.secureSlots = {}
		self:Refresh()
		return true
	end
	return false
end

function XTargets:SelectListByBinding(id)
	EnsureLists(self)
	if InCombatLockdown and InCombatLockdown() then
		self:Print("Cannot switch lists during combat.")
		return false
	end
	if id and self.db.profile.lists[id] then
		self.db.profile.activeListId = id
		self.db.profile.mode = "list"
		self.db.profile.listSelectedTarget = nil
		self.secureSlots = {}
		self:Refresh()
		return true
	end
	return false
end

function XTargets:CreateList(name, makeActive)
	EnsureLists(self)
	name = Trim(name)
	if name == "" then
		name = "List " .. tostring((tonumber(self.db.profile.listSerial) or 0) + 1)
	end

	self.db.profile.listSerial = (tonumber(self.db.profile.listSerial) or 0) + 1
	local id = "list" .. tostring(self.db.profile.listSerial)
	self.db.profile.lists[id] = {
		id = id,
		name = name,
		targets = {},
		showExtras = true,
		extrasSelectable = true,
		targetIntake = "off",
		binding = nil,
	}
	if makeActive ~= false then
		self.db.profile.activeListId = id
		self.db.profile.listSelectedTarget = nil
	end
	return id
end

function XTargets:RenameActiveList(name)
	local list = self:GetActiveList()
	name = Trim(name)
	if list and name ~= "" then
		list.name = name
		self:Refresh()
		return true
	end
	return false
end

function XTargets:DeleteActiveList()
	EnsureLists(self)
	local id = self.db.profile.activeListId
	if id and self.db.profile.lists[id] then
		self.db.profile.lists[id] = nil
		self.db.profile.activeListId = nil
		self.db.profile.listSelectedTarget = nil
		EnsureLists(self)
		if not (InCombatLockdown and InCombatLockdown()) then
			self.secureSlots = {}
		end
		self:Refresh()
		return true
	end
	return false
end

function XTargets:AddTargetToList(name, listId)
	EnsureLists(self)
	local list = listId and self.db.profile.lists[listId] or self:GetActiveList()
	name = Trim(name)
	if not list or name == "" then
		return false
	end

	local key = CacheKey(name)
	for i = 1, #list.targets do
		if CacheKey(list.targets[i]) == key then
			return false
		end
	end
	list.targets[#list.targets + 1] = name
	self.db.profile.listSelectedTarget = tostring(#list.targets)
	if not (InCombatLockdown and InCombatLockdown()) then
		self.secureSlots = {}
	end
	self:Refresh()
	return true
end

function XTargets:RemoveListTarget(index)
	local list = self:GetActiveList()
	index = tonumber(index or (self.db.profile and self.db.profile.listSelectedTarget))
	if not list or not index or index < 1 or index > #list.targets then
		return false
	end
	table.remove(list.targets, index)
	if index > #list.targets then
		index = #list.targets
	end
	if index > 0 then
		self.db.profile.listSelectedTarget = tostring(index)
	else
		self.db.profile.listSelectedTarget = nil
	end
	if not (InCombatLockdown and InCombatLockdown()) then
		self.secureSlots = {}
	end
	self:Refresh()
	return true
end

function XTargets:MoveListTarget(index, delta)
	local list = self:GetActiveList()
	index = tonumber(index or (self.db.profile and self.db.profile.listSelectedTarget))
	delta = tonumber(delta) or 0
	if not list or not index then
		return false
	end
	local newIndex = index + delta
	if index < 1 or index > #list.targets or newIndex < 1 or newIndex > #list.targets then
		return false
	end
	list.targets[index], list.targets[newIndex] = list.targets[newIndex], list.targets[index]
	self.db.profile.listSelectedTarget = tostring(newIndex)
	if not (InCombatLockdown and InCombatLockdown()) then
		self.secureSlots = {}
	end
	self:Refresh()
	return true
end

function XTargets:GetListTargetValues()
	local list = self:GetActiveList()
	local values = {}
	if list then
		for i = 1, #list.targets do
			values[tostring(i)] = tostring(i) .. ". " .. list.targets[i]
		end
	end
	return values
end

function XTargets:SaveDynAsList(name)
	name = Trim(name)
	local id = self:CreateList(name ~= "" and name or "Dyn List", true)
	local list = self.db.profile.lists[id]
	local entries = self:GetDisplayEntries(self.targets or {}, "dyn")
	local seen = {}
	for i = 1, #entries do
		local entry = entries[i]
		local key = entry and entry.name and CacheKey(entry.name)
		if key and not seen[key] then
			list.targets[#list.targets + 1] = entry.name
			seen[key] = true
		end
	end
	self.db.profile.listSelectedTarget = nil
	if InCombatLockdown and InCombatLockdown() then
		self.db.profile.pendingMode = "list"
	else
		self.db.profile.mode = "list"
		self.secureSlots = {}
	end
	self:Refresh()
	self:Print("Saved Dyn entries as list: " .. list.name)
	return id
end

function XTargets:GetDisplayEntries(targets, forcedMode)
	targets = targets or {}
	local mode = forcedMode or self:GetMode()
	local byName = BuildTargetLookup(targets)
	local intakeTarget = self.intakeTarget or self:GetCurrentIntakeTarget()
	local intakeKey = intakeTarget and intakeTarget.name and CacheKey(intakeTarget.name)
	if intakeKey and not byName[intakeKey] then
		byName[intakeKey] = intakeTarget
	end
	local entries = {}
	local activeIndex = 0

	if mode == "list" then
		local list = self:GetActiveList()
		local inList = {}
		if list then
			for i = 1, #list.targets do
				local name = Trim(list.targets[i])
				local key = CacheKey(name)
				if key then
					local target = byName[key]
					local cacheEntry = self:GetCacheEntry(name)
					local count = target and target.count or (cacheEntry and cacheEntry.count) or 1
					local locked = cacheEntry and (cacheEntry.locked or cacheEntry.timestamp == CACHE_LOCKED_TIMESTAMP)
					local numbered = target or locked
					if numbered then
						activeIndex = activeIndex + 1
					end
					entries[#entries + 1] = {
						name = target and target.name or name,
						displayName = target and target.displayName or FormatNameCount(name, count),
						showWhenMissing = true,
						cached = not target,
						locked = locked and true or false,
						activeIndex = numbered and activeIndex or nil,
						mode = target and "list-active" or "list-missing",
						canTarget = true,
						listEntry = true,
					}
					inList[key] = true
				end
			end
		end

		local showExtras = true
		local extrasSelectable = true
		if list then
			showExtras = list.showExtras ~= false
			extrasSelectable = list.extrasSelectable ~= false
		end
		if showExtras then
			local extras = {}
			local extraSeen = {}
			for i = 1, #targets do
				local target = targets[i]
				local key = target and target.name and CacheKey(target.name)
				if key and not inList[key] then
					extras[#extras + 1] = target
					extraSeen[key] = true
				end
			end
			if intakeTarget and intakeKey and not inList[intakeKey] and not extraSeen[intakeKey] then
				extras[#extras + 1] = intakeTarget
				extraSeen[intakeKey] = true
			end
			sort(extras, ListEntryLess)
			for i = 1, #extras do
				local target = extras[i]
				activeIndex = activeIndex + 1
				entries[#entries + 1] = {
					name = target.name,
					displayName = target.displayName or FormatNameCount(target.name, target.count),
					showWhenMissing = false,
					cached = false,
					locked = false,
					activeIndex = activeIndex,
					mode = "list-extra",
					canTarget = extrasSelectable,
					listEntry = false,
				}
			end
		end
		return entries
	end

	local cacheEntries = self:GetCacheEntriesSorted()
	for i = 1, #cacheEntries do
		local entry = cacheEntries[i]
		local key = entry and CacheKey(entry.name)
		local target = key and byName[key]
		if entry and key then
			local locked = entry.locked or entry.timestamp == CACHE_LOCKED_TIMESTAMP
			local numbered = target or locked
			if numbered then
				activeIndex = activeIndex + 1
			end
			entries[#entries + 1] = {
				name = entry.name,
				displayName = target and target.displayName or FormatCacheDisplay(entry) or entry.name,
				showWhenMissing = true,
				cached = not target,
				locked = locked,
				activeIndex = numbered and activeIndex or nil,
				mode = target and "dyn-active" or "dyn-missing",
				canTarget = true,
			}
		end
	end
	return entries
end

function XTargets:BuildSecureSlots(targets, visibleRows, offset)
	targets = targets or {}
	visibleRows = visibleRows or 12
	offset = offset or 0

	local slots = {}
	local entries = self:GetDisplayEntries(targets)
	local row = 1
	local startIndex = offset + 1
	for i = startIndex, #entries do
		local entry = entries[i]
		if entry and entry.name then
			slots[row] = entry
			row = row + 1
		end
		if row > visibleRows then
			break
		end
	end
	return slots
end

function XTargets:OnInitialize()
	self.db = LibStub("AceDB-3.0"):New("XTargetsDB", defaults, "Default")
	ns.db = self.db
	EnsureCache(self)
	EnsureLists(self)
	self:RefreshUau335xRuntime()
	if ns.SetupBindings then
		ns.SetupBindings(self)
	end
	self.db.RegisterCallback(self, "OnProfileChanged", "ProfileChanged")
	self.db.RegisterCallback(self, "OnProfileCopied", "ProfileChanged")
	self.db.RegisterCallback(self, "OnProfileReset", "ProfileChanged")

	self.targets = {}
	self:RegisterChatCommand("xtargets", "ChatCommand")
	self:RegisterChatCommand("xtarget", "ChatCommand")
	self:RegisterChatCommand("xt", "ChatCommand")
	self:RegisterChatCommand("xlist", "ChatCommand")

	if ns.SetupOptions then
		ns.SetupOptions(self)
	end
end

function XTargets:OnEnable()
	self:RefreshUau335xRuntime()
	self:RegisterEvent("PLAYER_TARGET_CHANGED", "Refresh")
	self:RegisterEvent("UPDATE_MOUSEOVER_UNIT", "Refresh")
	self:RegisterEvent("PARTY_MEMBERS_CHANGED", "Refresh")
	self:RegisterEvent("RAID_ROSTER_UPDATE", "Refresh")
	self:RegisterEvent("PLAYER_REGEN_DISABLED", "CombatStarted")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "CombatEnded")

	if ns.CreateWindow then
		ns.CreateWindow(self)
	end
	if ns.SetupBindings then
		ns.SetupBindings(self)
	end
	if ns.ApplyBindings then
		ns.ApplyBindings(self)
	end

	self:RestartTimer()
	self:Refresh()

	if self.db.profile.showWindow and self.MainWindow then
		self.MainWindow:Show()
	end
end

function XTargets:OnDisable()
	if self.refreshTimer then
		self:CancelTimer(self.refreshTimer)
		self.refreshTimer = nil
	end
end

function XTargets:RestartTimer()
	if self.refreshTimer then
		self:CancelTimer(self.refreshTimer)
		self.refreshTimer = nil
	end

	local rate = tonumber(self.db.profile.refreshRate) or 1
	if rate < 0.25 then
		rate = 0.25
	end

	self.refreshTimer = self:ScheduleRepeatingTimer("Refresh", rate)
end

function XTargets:Refresh()
	if ns.ScanTargets then
		self.targets = ns.ScanTargets(self.db.profile)
	end

	self:TouchVisibleTargets(self.targets)

	if ns.UpdateKeyTargetButtons then
		ns.UpdateKeyTargetButtons(self, self.targets)
	end

	if ns.UpdateWindow then
		ns.UpdateWindow(self, self.targets)
	end
end

function XTargets:CombatStarted()
	self.combatSeenLookup = {}
	self.combatSeenOrder = {}
	self:Refresh()
end

function XTargets:CombatEnded()
	self.combatSeenLookup = nil
	self.combatSeenOrder = nil
	if self.db.profile.pendingMode then
		self.db.profile.pendingMode = nil
	end
	if ns.SetupBindings then
		ns.SetupBindings(self)
	end
	if ns.ApplyBindings then
		ns.ApplyBindings(self)
	end
	self:Refresh()
end

function XTargets:ProfileChanged()
	EnsureCache(self)
	EnsureLists(self)
	self.secureSlots = {}
	if ns.SetupBindings then
		ns.SetupBindings(self)
	end
	if ns.ApplyBindings then
		ns.ApplyBindings(self)
	end
	if self.RefreshBindingOptions then
		self:RefreshBindingOptions()
	end
	self:Refresh()
end

function XTargets:TargetName(name)
	if not name or name == "" then
		return
	end
end

function XTargets:PrintTargets()
	self:Refresh()

	local entries = self:GetDisplayEntries(self.targets or {})
	if not entries or #entries == 0 then
		self:Print("No targets found. Try enabling nameplates with V or adding entries in Options.")
		return
	end

	self:Print("XTargets " .. self:GetModeLabel() .. " entries:")
	for i, entry in ipairs(entries) do
		self:Print(string.format("%d. %s", i, entry.displayName or entry.name))
	end
end

function XTargets:OpenOptions()
	if InterfaceOptionsFrame_OpenToCategory then
		InterfaceOptionsFrame_OpenToCategory("XTargets")
		InterfaceOptionsFrame_OpenToCategory("XTargets")
	end
end

function XTargets:ChatCommand(input)
	input = input or ""
	local command, rest = input:match("^(%S*)%s*(.-)$")
	command = string.lower(command or "")
	rest = Trim(rest or "")

	if command == "show" then
		if self.MainWindow then
			self.MainWindow:Show()
			self.db.profile.showWindow = true
		end
	elseif command == "hide" then
		if self.MainWindow then
			self.MainWindow:Hide()
			self.db.profile.showWindow = false
		end
	elseif command == "toggle" or command == "" then
		if self.MainWindow and self.MainWindow:IsShown() then
			self.MainWindow:Hide()
			self.db.profile.showWindow = false
		elseif self.MainWindow then
			self.MainWindow:Show()
			self.db.profile.showWindow = true
			self:Refresh()
		end
	elseif command == "refresh" or command == "scan" then
		self:Refresh()
	elseif command == "togglemode" or command == "mode_toggle" then
		self:ToggleMode()
	elseif command == "mode" then
		if rest == "list" or rest == "dyn" then
			self:SetMode(rest)
		else
			self:Print("Usage: /xt mode dyn or /xt mode list")
		end
	elseif command == "dyn" then
		self:SetMode("dyn")
	elseif command == "listmode" or command == "listmodeon" then
		self:SetMode("list")
	elseif command == "client" or command == "runtime" or command == "enhanced" or command == "enhancedui" then
		self:RefreshUau335xRuntime()
		self:Print(self:GetRuntimeStatusText())
		if self:IsEnhancedUIEnabled() then
			self:Print("XTargets is using the Uau335x ui-state backend.")
		else
			self:Print("XTargets is using the vanilla-safe UI backend.")
		end
	elseif command == "newlist" then
		local id = self:CreateList(rest ~= "" and rest or nil, true)
		self:SetMode("list")
		self:Print("Created list: " .. (self.db.profile.lists[id].name or id))
	elseif command == "savelist" then
		self:SaveDynAsList(rest)
	elseif command == "selectlist" then
		if not self:SelectListByBinding(rest) then
			self:Print("Usage: /xt selectlist [list id]")
		end
	elseif command == "addlist" then
		if self:AddTargetToList(rest) then
			self:Print("Added to list: " .. rest)
		else
			self:Print("Could not add target to active list.")
		end
	elseif command == "intake" then
		if rest == "off" or rest == "hostile" or rest == "attackable" then
			local mode = self:SetDynTargetIntake(rest)
			self:Print("Dyn current target intake: " .. mode .. ".")
		else
			self:Print("Usage: /xt intake off | hostile | attackable")
		end
	elseif command == "ref" then
		if rest ~= "" then
			self:RefTarget(rest)
		else
			self:RefCurrentTarget()
		end
	elseif command == "unref" then
		if rest ~= "" then
			self:UnrefTarget(rest)
		else
			self:UnrefCurrentTarget()
		end
	elseif command == "locktarget" or command == "lockname" then
		if rest ~= "" then
			self:LockTarget(rest)
		else
			self:LockCurrentTarget()
		end
	elseif command == "clear" then
		self:ClearUnlockedCache()
	elseif command == "clearall" or command == "clear_all" then
		self:ClearAllCache()
	elseif command == "print" or command == "list" then
		self:PrintTargets()
	elseif command == "scale" then
		local scale = tonumber(rest)
		if not scale then
			self:Print("Usage: /xt scale 1.0")
			return
		end
		if scale < 0.5 then
			scale = 0.5
		elseif scale > 2 then
			scale = 2
		end
		self.db.profile.window.scale = scale
		if ns.ApplyScale then
			ns.ApplyScale(self)
		end
		self:Print("Window scale set to " .. string.format("%.2f", scale) .. ".")
	elseif command == "lock" then
		self.db.profile.lockWindow = true
		if ns.UpdateLockState then
			ns.UpdateLockState(self)
		end
		self:Print("Window locked.")
	elseif command == "unlock" then
		self.db.profile.lockWindow = false
		if ns.UpdateLockState then
			ns.UpdateLockState(self)
		end
		self:Print("Window unlocked.")
	elseif command == "config" or command == "options" then
		self:OpenOptions()
	else
		self:Print("Commands: /xt, /xt print, /xt refresh, /xt togglemode, /xt mode dyn, /xt mode list, /xt enhanced on|off, /xt newlist [name], /xt savelist [name], /xt addlist [name], /xt intake off|hostile|attackable, /xt ref [name], /xt unref [name], /xt lockname [name], /xt clear, /xt clearall, /xt scale 1.0, /xt options, /xt lock, /xt unlock")
	end
end
