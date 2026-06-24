local addonName, ns = ...
local XShowcase = ns.addon

local function InCombat()
	return InCombatLockdown and InCombatLockdown()
end

XShowcase:RegisterTestSuite({
	id = "ui-state",
	name = "UI-state API surface",
	description = "Automated smoke tests for the Uau335x ui-state feature. Combat-time behavior remains manual-showcase territory.",
	tests = {
		{
			id = "ui-state.advertised",
			name = "ui-state feature advertisement",
			run = function(addon)
				local runtime = addon:GetRuntime()
				if not runtime.loaded then
					return addon:Skip("Uau335x is not loaded.")
				end
				if not runtime.features["ui-state"] then
					return addon:Skip("Uau335x is loaded but ui-state is not advertised.")
				end
				return addon:Pass("ui-state is advertised.")
			end,
		},
		{
			id = "ui-state.frame-methods",
			name = "Frame state methods are callable out of combat",
			run = function(addon)
				if not addon:HasFeature("ui-state") then
					return addon:Skip("ui-state is not advertised.")
				end
				if InCombat() then
					return addon:Skip("Out-of-combat smoke test skipped during combat.")
				end

				local frame = _G.XShowcase_AutoUiStateProbe or CreateFrame("Frame", "XShowcase_AutoUiStateProbe", UIParent)
				frame:SetWidth(32)
				frame:SetHeight(32)
				frame:ClearAllPoints()
				frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
				frame:Show()
				if not frame:IsShown() then
					return addon:Fail("Frame did not show after Show().")
				end
				frame:Hide()
				if frame:IsShown() then
					return addon:Fail("Frame remained visible after Hide().")
				end
				return addon:Pass("Show/Hide/ClearAllPoints/SetPoint out-of-combat smoke test passed.")
			end,
		},
		{
			id = "ui-state.secure-button-prepare",
			name = "Secure button can be prepared out of combat",
			run = function(addon)
				if not addon:HasFeature("ui-state") then
					return addon:Skip("ui-state is not advertised.")
				end
				if InCombat() then
					return addon:Skip("Secure preparation skipped during combat.")
				end

				local button = _G.XShowcase_AutoSecureButton or CreateFrame("Button", "XShowcase_AutoSecureButton", UIParent, "SecureActionButtonTemplate")
				button:RegisterForClicks("AnyUp")
				button:SetAttribute("type1", "macro")
				button:SetAttribute("macrotext1", "/targetexact XShowcaseProbe")
				button:SetWidth(1)
				button:SetHeight(1)
				button:Hide()
				return addon:Pass("SecureActionButtonTemplate preparation succeeded out of combat.")
			end,
		},
	},
})
