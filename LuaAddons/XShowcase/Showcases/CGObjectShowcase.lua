local addonName, ns = ...
local XShowcase = ns.addon

XShowcase:RegisterShowcase({
	id = "cgobject.snapshot",
	name = "CGObject snapshot showcase",
	description = "Displays a read-only snapshot of native ObjectClient/CGObject state.",
	requiredFeature = "cgobject",
	run = function(addon)
		if addon.OpenCGObjectExplorer then
			addon:OpenCGObjectExplorer()
		elseif addon.ShowCGObjectShowcase then
			addon:ShowCGObjectShowcase()
		elseif addon.SetOutputText then
			addon:SetOutputText("CGObject showcase unavailable: CGObject.lua did not load.")
		end
	end,
})
