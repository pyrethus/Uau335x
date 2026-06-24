local addonName, ns = ...
local XShowcase = ns.addon

XShowcase.showcases = XShowcase.showcases or {}
XShowcase.showcaseOrder = XShowcase.showcaseOrder or {}

function XShowcase:RegisterShowcase(showcase)
	if not showcase or not showcase.id then
		return
	end
	if not self.showcases[showcase.id] then
		self.showcaseOrder[#self.showcaseOrder + 1] = showcase.id
	end
	self.showcases[showcase.id] = showcase
end

function XShowcase:StartShowcase(id)
	local showcase = self.showcases and self.showcases[id]
	if not showcase then
		self:Print("Unknown showcase: " .. tostring(id))
		return false
	end
	if showcase.requiredFeature and not self:HasFeature(showcase.requiredFeature) then
		self:Print("Showcase requires Uau335x feature: " .. tostring(showcase.requiredFeature))
		if self.SetOutputText then
			self:SetOutputText("Showcase skipped: " .. tostring(showcase.name or id) .. "\nRequired feature: " .. tostring(showcase.requiredFeature) .. "\n\n" .. self:BuildRuntimeText())
		end
		return false
	end
	if showcase.run then
		showcase.run(self, showcase)
	end
	return true
end

XShowcase:RegisterShowcase({
	id = "runtime.info",
	name = "Runtime API showcase",
	description = "Displays the Uau335x runtime identity, version, and advertised feature set.",
	run = function(addon)
		addon:RefreshRuntime()
		if addon.ShowRuntimeShowcase then
			addon:ShowRuntimeShowcase()
		elseif addon.SetOutputText then
			addon:SetOutputText(addon:BuildRuntimeText())
		end
	end,
})
