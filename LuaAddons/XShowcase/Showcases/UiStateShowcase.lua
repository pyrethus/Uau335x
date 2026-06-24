local addonName, ns = ...
local XShowcase = ns.addon

XShowcase:RegisterShowcase({
	id = "ui-state.manual",
	name = "UI-state manual showcase",
	description = "GUI-driven manual validation for enhanced UI movement/state operations.",
	requiredFeature = "ui-state",
	run = function(addon)
		if addon.OpenUiStateProbe then
			addon:OpenUiStateProbe()
		end
		if addon.SetOutputText then
			addon:SetOutputText(table.concat({
				"UI-state manual showcase",
				"",
				"Purpose:",
				"  Manually validate that Uau335x ui-state allows X-style live UI presentation updates.",
				"",
				"Steps:",
				"  1. Open the UI-state probe frame.",
				"  2. Use Move, Show, Hide, Enable, Disable, and Repoint.",
				"  3. Enter combat in a safe sandbox and repeat presentation-only operations.",
				"  4. Confirm there are no blocked-action/UI errors for presentation changes.",
				"",
				"Expected:",
				"  The probe remains manually controllable as a visual/UI-state object.",
				"  Secure action meaning is not changed in combat.",
			}, "\n"))
		end
	end,
})
