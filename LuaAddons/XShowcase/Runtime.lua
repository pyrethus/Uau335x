local addonName, ns = ...
local XShowcase = ns.addon

local FEATURE_BITS = {
	loader = 1,
	["ui-state"] = 2,
	["dead-chat"] = 4,
	cgobject = 8,
}

local function SafeCall(fn, ...)
	if type(fn) ~= "function" then
		return false
	end
	return pcall(fn, ...)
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

function XShowcase:GetFeatureBit(feature)
	return FEATURE_BITS[feature]
end

function XShowcase:DetectRuntime()
	local runtime = {
		loaded = false,
		clientType = "vanilla-335a",
		version = nil,
		versionValues = {},
		featureMask = 0,
		featureText = "none",
		features = {},
		raw = {},
	}

	local loaded = _G.isUau335x == true
	runtime.raw.isUau335x = _G.isUau335x

	local ok, value = SafeCall(_G.IsUau335x)
	if ok then
		runtime.raw.IsUau335x = value
		loaded = BoolResult(value)
	end

	if not loaded then
		return runtime
	end

	runtime.loaded = true

	ok, value = SafeCall(_G.GetUau335xClientTypeString)
	if ok and value ~= nil then
		runtime.clientType = tostring(value)
	else
		ok, value = SafeCall(_G.GetUau335xClientType)
		if ok and value ~= nil then
			runtime.clientType = tostring(value)
		else
			runtime.clientType = "uau335x"
		end
	end

	local a, b, c, d
	ok, a, b, c, d = SafeCall(_G.GetUau335xVersion)
	if ok then
		runtime.versionValues = { a, b, c, d }
		runtime.version = VersionToString(a, b, c, d)
	end
	if not runtime.version then
		ok, value = SafeCall(_G.GetUau335xVersionString)
		if ok and value ~= nil then
			runtime.version = tostring(value)
		end
	end

	ok, value = SafeCall(_G.GetUau335xFeatureMask)
	if ok and value ~= nil then
		runtime.featureMask = tonumber(value) or 0
	end

	ok, value = SafeCall(_G.GetUau335xFeatureMaskString)
	if ok and value ~= nil then
		runtime.featureText = tostring(value)
	else
		ok, value = SafeCall(_G.GetUau335xFeatures)
		if ok and value ~= nil then
			runtime.featureText = tostring(value)
		end
	end

	for name, bit in pairs(FEATURE_BITS) do
		local fromMask = MaskHas(runtime.featureMask, bit)
		local fromGlobal = nil
		ok, value = SafeCall(_G.HasUau335xFeature, name)
		if ok then
			fromGlobal = BoolResult(value)
		else
			ok, value = SafeCall(_G.HasUau335xFeature, bit)
			if ok then
				fromGlobal = BoolResult(value)
			end
		end
		runtime.features[name] = (fromGlobal ~= nil and fromGlobal) or fromMask
		runtime.raw["feature." .. name .. ".global"] = fromGlobal
		runtime.raw["feature." .. name .. ".mask"] = fromMask
	end

	return runtime
end

function XShowcase:RefreshRuntime()
	self.runtime = self:DetectRuntime()
	return self.runtime
end

function XShowcase:GetRuntime()
	if not self.runtime then
		return self:RefreshRuntime()
	end
	return self.runtime
end

function XShowcase:HasFeature(feature)
	local runtime = self:GetRuntime()
	return runtime and runtime.features and runtime.features[feature] == true
end

function XShowcase:RuntimeSummaryLines()
	local runtime = self:GetRuntime()
	local lines = {}
	lines[#lines + 1] = "Runtime loaded: " .. (runtime.loaded and "yes" or "no")
	lines[#lines + 1] = "Client type: " .. tostring(runtime.clientType or "unknown")
	lines[#lines + 1] = "Version: " .. tostring(runtime.version or "n/a")
	lines[#lines + 1] = string.format("Feature mask: 0x%08X", tonumber(runtime.featureMask) or 0)
	lines[#lines + 1] = "Features: " .. tostring(runtime.featureText or "none")
	lines[#lines + 1] = "Feature loader: " .. tostring(runtime.features.loader == true)
	lines[#lines + 1] = "Feature ui-state: " .. tostring(runtime.features["ui-state"] == true)
	lines[#lines + 1] = "Feature dead-chat: " .. tostring(runtime.features["dead-chat"] == true)
	lines[#lines + 1] = "Feature cgobject: " .. tostring(runtime.features.cgobject == true)
	return lines
end
