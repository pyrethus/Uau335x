local addonName, ns = ...
local XShowcase = ns.addon

XShowcase:RegisterTestSuite({
	id = "cgobject",
	name = "CGObject API",
	description = "Validates read-only ObjectClient/CGObject Lua access.",
	tests = {
		{
			id = "cgobject.functions",
			name = "CGObject Lua functions are registered",
			run = function(addon)
				local runtime = addon:GetRuntime()
				if not runtime.loaded then
					return addon:Skip("Uau335x is not loaded.")
				end
				if not runtime.features.cgobject then
					return addon:Skip("cgobject feature is not advertised.")
				end
				local required = {
					"Uau335x_ObjectClient__RefreshCGObjectSnapshot",
					"Uau335x_ObjectClient__GetCGObjectSnapshotCount",
					"Uau335x_ObjectClient__GetCGObjectSnapshotEntry",
					"Uau335x_CGGameUI__GetCurrentTargetGuid",
				}
				for i = 1, #required do
					if type(_G[required[i]]) ~= "function" then
						return addon:Fail("Missing Lua function: " .. required[i])
					end
				end
				return addon:Pass("CGObject Lua functions are registered.")
			end,
		},
		{
			id = "cgobject.snapshot",
			name = "CGObject snapshot refresh returns a count",
			run = function(addon)
				local runtime = addon:GetRuntime()
				if not runtime.loaded then
					return addon:Skip("Uau335x is not loaded.")
				end
				if type(_G.Uau335x_ObjectClient__RefreshCGObjectSnapshot) ~= "function" then
					return addon:Skip("CGObject snapshot API is unavailable.")
				end
				local snapshot = addon:RefreshCGObjectSnapshot()
				if not snapshot.available then
					return addon:Fail("CGObject snapshot was not available.", tostring(snapshot.error or ""))
				end
				if type(snapshot.count) ~= "number" then
					return addon:Fail("CGObject snapshot count is not numeric.")
				end
				return addon:Pass("CGObject snapshot refreshed.", "count=" .. tostring(snapshot.count) .. ", truncated=" .. tostring(snapshot.truncated))
			end,
		},
		{
			id = "cgobject.entry-shape",
			name = "CGObject snapshot entries have expected shape",
			run = function(addon)
				local snapshot = addon:RefreshCGObjectSnapshot()
				if not snapshot.available then
					return addon:Skip("CGObject snapshot API is unavailable.")
				end
				if snapshot.count <= 0 then
					return addon:Skip("No CGObjects were visible in the current client state.")
				end
				local entry = addon:GetCGObjectSnapshotEntry(1)
				if type(entry) ~= "table" then
					return addon:Fail("First CGObject snapshot entry did not decode.")
				end
				if type(entry.name) ~= "string" or type(entry.guidLow) ~= "number" or type(entry.guidHigh) ~= "number" or type(entry.typeFlags) ~= "number" then
					return addon:Fail("First CGObject entry has unexpected field types.")
				end
				if entry.hasPosition and (type(entry.x) ~= "number" or type(entry.y) ~= "number" or type(entry.z) ~= "number") then
					return addon:Fail("First CGObject entry has unexpected position field types.")
				end
				if entry.hasDistanceToPlayer and (type(entry.distanceSquaredToPlayer) ~= "number" or type(entry.distanceToPlayer) ~= "number") then
					return addon:Fail("First CGObject entry has unexpected distance field types.")
				end
				return addon:Pass("First CGObject entry decoded.", "guid=" .. tostring(entry.guid) .. ", name=" .. tostring(entry.name))
			end,
		},
	},
})
