local addonName, ns = ...
local XShowcase = ns.addon

XShowcase:RegisterTestSuite({
	id = "features",
	name = "Feature advertisement",
	description = "Validates feature-mask and feature-query API behavior.",
	tests = {
		{
			id = "features.mask",
			name = "Feature mask is available",
			run = function(addon)
				local runtime = addon:GetRuntime()
				if not runtime.loaded then
					return addon:Skip("Uau335x is not loaded.")
				end
				if type(runtime.featureMask) ~= "number" then
					return addon:Fail("Feature mask is not numeric.")
				end
				return addon:Pass(string.format("Feature mask exposed: 0x%08X", runtime.featureMask))
			end,
		},
		{
			id = "features.text",
			name = "Feature text is available",
			run = function(addon)
				local runtime = addon:GetRuntime()
				if not runtime.loaded then
					return addon:Skip("Uau335x is not loaded.")
				end
				if not runtime.featureText or runtime.featureText == "" then
					return addon:Fail("Feature text was not exposed.")
				end
				return addon:Pass("Feature text exposed: " .. tostring(runtime.featureText))
			end,
		},
		{
			id = "features.loader",
			name = "Loader feature is coherent",
			run = function(addon)
				local runtime = addon:GetRuntime()
				if not runtime.loaded then
					return addon:Skip("Uau335x is not loaded.")
				end
				if runtime.features.loader ~= true then
					return addon:Fail("Uau335x loaded but loader feature was not advertised.")
				end
				return addon:Pass("Loader feature advertised.")
			end,
		},
		{
			id = "features.ui-state-consistency",
			name = "ui-state mask/global consistency",
			run = function(addon)
				local runtime = addon:GetRuntime()
				if not runtime.loaded then
					return addon:Skip("Uau335x is not loaded.")
				end
				local byGlobal = runtime.raw["feature.ui-state.global"]
				local byMask = runtime.raw["feature.ui-state.mask"]
				if byGlobal ~= nil and byGlobal ~= byMask then
					return addon:Fail("HasUau335xFeature('ui-state') disagrees with feature mask.", "global=" .. tostring(byGlobal) .. ", mask=" .. tostring(byMask))
				end
				return addon:Pass("ui-state advertisement is coherent.", "ui-state=" .. tostring(runtime.features["ui-state"]))
			end,
		},
	},
})
