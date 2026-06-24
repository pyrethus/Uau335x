local addonName, ns = ...

local function HasActiveList(addon)
	return addon.GetActiveList and addon:GetActiveList() ~= nil
end

local intakeValues = {
	off = "Off",
	hostile = "Hostile",
	attackable = "Attackable",
}

local function GetListValues(addon)
	local values = addon.GetListValues and addon:GetListValues() or {}
	local hasAny = false
	for id in pairs(values) do
		hasAny = true
		break
	end
	if not hasAny then
		values[""] = "(no lists)"
	end
	return values
end

local function GetListTargetValues(addon)
	local values = addon.GetListTargetValues and addon:GetListTargetValues() or {}
	local hasAny = false
	for id in pairs(values) do
		hasAny = true
		break
	end
	if not hasAny then
		values[""] = "(no targets)"
	end
	return values
end

local function GetCacheTargetCount(addon)
	addon.db.profile.cache = addon.db.profile.cache or {}
	local count = tonumber(addon.db.profile.cache.maxTargets) or 20
	if count < 0 then
		count = 0
	end
	return math.floor(count)
end

local function BuildKeybindingArgs(addon)
	local args = {
		help = {
			type = "description",
			name = "Keybindings are stored in the active XTargets profile. Target bindings select the logical numbered target shown in the list.",
			order = 1,
		},
		toggleMode = {
			type = "keybinding",
			name = "Toggle Mode",
			desc = "Switch between Dyn and List mode. This refuses to run during combat.",
			order = 2,
			get = function() return addon.GetBindingKey and addon:GetBindingKey("toggleMode") or "" end,
			set = function(info, value) if addon.SetBindingKey then addon:SetBindingKey("toggleMode", nil, value or "") end end,
		},
		targetHeader = {
			type = "header",
			name = "Target selection",
			order = 10,
		},
	}

	local count = GetCacheTargetCount(addon)
	for i = 1, count do
		local index = i
		args["target" .. index] = {
			type = "keybinding",
			name = "Target " .. index,
			desc = "Select logical target " .. index .. " from the currently displayed XTargets order.",
			order = 10 + index,
			get = function() return addon.GetBindingKey and addon:GetBindingKey("target", index) or "" end,
			set = function(info, value) if addon.SetBindingKey then addon:SetBindingKey("target", index, value or "") end end,
		}
	end

	return args
end

function ns.SetupOptions(addon)
	local AceConfig = LibStub("AceConfig-3.0")
	local AceConfigDialog = LibStub("AceConfigDialog-3.0")
	local AceDBOptions = LibStub("AceDBOptions-3.0")

	local options = {
		type = "group",
		name = "XTargets",
		args = {
			general = {
				type = "group",
				name = "General",
				order = 1,
				args = {
					refreshRate = {
						type = "range",
						name = "Refresh rate",
						desc = "How often the nameplate list refreshes.",
						min = 0.25,
						max = 5,
						step = 0.25,
						order = 1,
						get = function() return addon.db.profile.refreshRate end,
						set = function(info, value)
							addon.db.profile.refreshRate = value
							addon:RestartTimer()
						end,
					},
					mode = {
						type = "select",
						name = "Mode",
						desc = "Dyn uses the timestamp cache. List uses the selected predefined list.",
						order = 2,
						values = { dyn = "Dyn", list = "List" },
						get = function() return addon.db.profile.mode == "list" and "list" or "dyn" end,
						set = function(info, value)
							if addon.SetMode then
								addon:SetMode(value)
							else
								addon.db.profile.mode = value
								addon:Refresh()
							end
						end,
					},
					targetIntake = {
						type = "select",
						name = "Dyn target intake",
						desc = "Also learn from your current target in Dyn mode. Hostile requires attackable and red/unfriendly reaction; Attackable accepts anything you can attack.",
						values = intakeValues,
						order = 3,
						get = function()
							return addon.GetDynTargetIntake and addon:GetDynTargetIntake() or "off"
						end,
						set = function(info, value)
							if addon.SetDynTargetIntake then
								addon:SetDynTargetIntake(value)
							else
								addon.db.profile.targetIntake = value or "off"
								addon:Refresh()
							end
						end,
					},
					clientRuntime = {
						type = "description",
						name = function()
							if addon.RefreshUau335xRuntime then
								addon:RefreshUau335xRuntime()
							end

							local status = addon.GetRuntimeStatusText and addon:GetRuntimeStatusText() or "Vanilla 3.3.5a; Uau335x not detected"
							local backend = (addon.IsEnhancedUIEnabled and addon:IsEnhancedUIEnabled()) and "Uau335x ui-state backend" or "vanilla-safe UI backend"
							return "Client runtime: " .. status .. "\nUI backend: " .. backend .. "\nXTargets selects this automatically; there is no manual compatibility toggle."
						end,
						order = 5,
					},

					maxCacheTargets = {
						type = "input",
						name = "Cache targets",
						desc = "Maximum number of normal LRU names kept in Dyn mode. This also controls how many target-number keybinds are exposed. Locked names are kept above this limit.",
						order = 4,
						get = function()
							return tostring(GetCacheTargetCount(addon))
						end,
						set = function(info, value)
							local count = tonumber(value) or 0
							if count < 0 then count = 0 end
							count = math.floor(count)
							addon.db.profile.cache = addon.db.profile.cache or {}
							addon.db.profile.cache.maxTargets = count
							if addon.PruneCache then
								addon:PruneCache()
							end
							if addon.RefreshBindingOptions then
								addon:RefreshBindingOptions()
							end
							if ns.ApplyBindings then
								ns.ApplyBindings(addon)
							end
							addon:Refresh()
						end,
					},
				},
			},
			window = {
				type = "group",
				name = "Window",
				order = 2,
				args = {
					showWindow = {
						type = "toggle",
						name = "Show window",
						order = 1,
						get = function() return addon.db.profile.showWindow end,
						set = function(info, value)
							addon.db.profile.showWindow = value
							if addon.MainWindow then
								if value then
									addon.MainWindow:Show()
								else
									addon.MainWindow:Hide()
								end
							end
						end,
					},
					lockWindow = {
						type = "toggle",
						name = "Lock window",
						desc = "Prevents dragging or resizing the XTargets window.",
						order = 2,
						get = function() return addon.db.profile.lockWindow end,
						set = function(info, value)
							addon.db.profile.lockWindow = value
							if ns.UpdateLockState then
								ns.UpdateLockState(addon)
							end
						end,
					},
					scale = {
						type = "range",
						name = "Scale",
						desc = "Scale the XTargets window.",
						min = 0.5,
						max = 2,
						step = 0.05,
						order = 3,
						get = function() return addon.db.profile.window.scale or 1 end,
						set = function(info, value)
							addon.db.profile.window.scale = value
							if ns.ApplyScale then
								ns.ApplyScale(addon)
							end
						end,
					},
				},
			},
			lists = {
				type = "group",
				name = "Lists",
				order = 3,
				args = {
					activeList = {
						type = "select",
						name = "Active list",
						order = 1,
						values = function() return GetListValues(addon) end,
						get = function() return addon.db.profile.activeListId or "" end,
						set = function(info, value)
							if value and value ~= "" and addon.SetActiveList then
								addon:SetActiveList(value)
							end
						end,
					},
					newListName = {
						type = "input",
						name = "New list name",
						order = 2,
						get = function() return addon.db.profile.listDraftName or "" end,
						set = function(info, value) addon.db.profile.listDraftName = value or "" end,
					},
					createList = {
						type = "execute",
						name = "Create list",
						order = 3,
						func = function()
							if addon.CreateList then
								addon:CreateList(addon.db.profile.listDraftName or "", true)
								addon.db.profile.listDraftName = ""
								if addon.SetMode then
									addon:SetMode("list")
								else
									addon.db.profile.mode = "list"
									addon:Refresh()
								end
							end
						end,
					},
					saveDyn = {
						type = "execute",
						name = "Save Dyn as list",
						order = 4,
						func = function()
							if addon.SaveDynAsList then
								addon:SaveDynAsList(addon.db.profile.listDraftName or "")
								addon.db.profile.listDraftName = ""
							end
						end,
					},
					listName = {
						type = "input",
						name = "List name",
						order = 5,
						disabled = function() return not HasActiveList(addon) end,
						get = function() return addon.GetActiveListName and addon:GetActiveListName() or "" end,
						set = function(info, value)
							if addon.RenameActiveList then
								addon:RenameActiveList(value)
							end
						end,
					},
					deleteList = {
						type = "execute",
						name = "Delete active list",
						order = 6,
						disabled = function() return not HasActiveList(addon) end,
						func = function()
							if addon.DeleteActiveList then
								addon:DeleteActiveList()
							end
						end,
					},
					showExtras = {
						type = "toggle",
						name = "Show non-list targets",
						desc = "Visible nameplates that are not part of the selected list are shown in gray after list entries.",
						order = 7,
						disabled = function() return not HasActiveList(addon) end,
						get = function()
							local list = addon:GetActiveList()
							return list and list.showExtras ~= false or false
						end,
						set = function(info, value)
							local list = addon:GetActiveList()
							if list then
								list.showExtras = value and true or false
								addon:Refresh()
							end
						end,
					},
					extrasSelectable = {
						type = "toggle",
						name = "Non-list targets selectable",
						desc = "When possible, gray non-list targets get secure target bindings out of combat.",
						order = 8,
						disabled = function() return not HasActiveList(addon) end,
						get = function()
							local list = addon:GetActiveList()
							return list and list.extrasSelectable ~= false or false
						end,
						set = function(info, value)
							local list = addon:GetActiveList()
							if list then
								list.extrasSelectable = value and true or false
								addon:Refresh()
							end
						end,
					},
					targetIntake = {
						type = "select",
						name = "List target intake",
						desc = "For this list, also show your current target when it passes the selected attack test. This does not add it to the saved list definition.",
						values = intakeValues,
						order = 9,
						disabled = function() return not HasActiveList(addon) end,
						get = function()
							return addon.GetListTargetIntake and addon:GetListTargetIntake() or "off"
						end,
						set = function(info, value)
							if addon.SetListTargetIntake then
								addon:SetListTargetIntake(value)
							end
						end,
					},
					listBinding = {
						type = "keybinding",
						name = "List keybind",
						desc = "Select this list and switch to List mode. This refuses to run during combat.",
						order = 10,
						disabled = function() return not HasActiveList(addon) end,
						get = function()
							local list, id = addon:GetActiveList()
							return id and addon.GetBindingKey and addon:GetBindingKey("list", id) or ""
						end,
						set = function(info, value)
							local list, id = addon:GetActiveList()
							if id and addon.SetBindingKey then
								addon:SetBindingKey("list", id, value or "")
							end
						end,
					},
					addTargetName = {
						type = "input",
						name = "Target name",
						desc = "Exact mob name to add. The target does not need to have been seen before.",
						order = 11,
						disabled = function() return not HasActiveList(addon) end,
						get = function() return addon.db.profile.listDraftTarget or "" end,
						set = function(info, value) addon.db.profile.listDraftTarget = value or "" end,
					},
					addTarget = {
						type = "execute",
						name = "Add target",
						order = 12,
						disabled = function() return not HasActiveList(addon) end,
						func = function()
							if addon.AddTargetToList and addon:AddTargetToList(addon.db.profile.listDraftTarget or "") then
								addon.db.profile.listDraftTarget = ""
							end
						end,
					},
					selectedTarget = {
						type = "select",
						name = "List target",
						order = 13,
						disabled = function() return not HasActiveList(addon) end,
						values = function() return GetListTargetValues(addon) end,
						get = function() return addon.db.profile.listSelectedTarget or "" end,
						set = function(info, value)
							if value and value ~= "" then
								addon.db.profile.listSelectedTarget = value
							end
						end,
					},
					moveUp = {
						type = "execute",
						name = "Move up",
						order = 14,
						disabled = function() return not HasActiveList(addon) end,
						func = function() if addon.MoveListTarget then addon:MoveListTarget(nil, -1) end end,
					},
					moveDown = {
						type = "execute",
						name = "Move down",
						order = 15,
						disabled = function() return not HasActiveList(addon) end,
						func = function() if addon.MoveListTarget then addon:MoveListTarget(nil, 1) end end,
					},
					removeTarget = {
						type = "execute",
						name = "Remove target",
						order = 16,
						disabled = function() return not HasActiveList(addon) end,
						func = function() if addon.RemoveListTarget then addon:RemoveListTarget(nil) end end,
					},
				},
			},
			keybindings = {
				type = "group",
				name = "Keybindings",
				order = 4,
				args = BuildKeybindingArgs(addon),
			},
			actions = {
				type = "group",
				name = "Actions",
				order = 5,
				args = {
					print = {
						type = "execute",
						name = "Print list",
						order = 1,
						func = function() addon:PrintTargets() end,
					},
				},
			},
		},
	}

	function addon:RefreshBindingOptions()
		options.args.keybindings.args = BuildKeybindingArgs(addon)
		if ns.NotifyBindingOptionsChanged then
			ns.NotifyBindingOptionsChanged(addon)
		else
			local registry = LibStub("AceConfigRegistry-3.0", true)
			if registry then
				registry:NotifyChange("XTargets")
			end
		end
	end

	AceConfig:RegisterOptionsTable("XTargets", options)
	AceConfigDialog:AddToBlizOptions("XTargets", "XTargets")

	local profiles = AceDBOptions:GetOptionsTable(addon.db)
	AceConfig:RegisterOptionsTable("XTargets Profiles", profiles)
	AceConfigDialog:AddToBlizOptions("XTargets Profiles", "Profiles", "XTargets")
end
