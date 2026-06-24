local addonName, ns = ...
local XShowcase = ns.addon

XShowcase:RegisterTestSuite({
	id = "runtime",
	name = "Runtime API",
	description = "Validates runtime detection and core Uau335x identity APIs.",
	tests = {
		{
			id = "runtime.detect",
			name = "Runtime detection returns a stable table",
			run = function(addon)
				local runtime = addon:RefreshRuntime()
				if type(runtime) ~= "table" then
					return addon:Fail("Runtime detection did not return a table.")
				end
				return addon:Pass("Runtime detection completed.", "loaded=" .. tostring(runtime.loaded) .. ", clientType=" .. tostring(runtime.clientType))
			end,
		},
		{
			id = "runtime.sentinel",
			name = "Uau335x sentinel is coherent",
			run = function(addon)
				local runtime = addon:GetRuntime()
				if not runtime.loaded then
					return addon:Skip("Uau335x is not loaded; vanilla client path is valid.")
				end
				if _G.isUau335x ~= true and type(_G.IsUau335x) ~= "function" then
					return addon:Fail("Runtime is loaded but no isUau335x / IsUau335x sentinel exists.")
				end
				return addon:Pass("Runtime sentinel exists and reports loaded.")
			end,
		},
		{
			id = "runtime.version",
			name = "Uau335x version is exposed",
			run = function(addon)
				local runtime = addon:GetRuntime()
				if not runtime.loaded then
					return addon:Skip("Uau335x is not loaded.")
				end
				if not runtime.version or runtime.version == "" then
					return addon:Fail("Uau335x loaded but no version string/tuple was exposed.")
				end
				return addon:Pass("Version exposed: " .. tostring(runtime.version))
			end,
		},
		{
			id = "runtime.client-type",
			name = "Client type is exposed",
			run = function(addon)
				local runtime = addon:GetRuntime()
				if not runtime.loaded then
					return addon:Skip("Uau335x is not loaded.")
				end
				if not runtime.clientType or runtime.clientType == "" or runtime.clientType == "vanilla-335a" then
					return addon:Fail("Uau335x loaded but client type did not identify Uau335x/WoW flavor.")
				end
				return addon:Pass("Client type exposed: " .. tostring(runtime.clientType))
			end,
		},
	},
})
