local addonName, ns = ...

local lower = string.lower
local sort = table.sort
local tinsert = table.insert

local WRATH_NAMEPLATE_TEXTURE = "Interface\\TargetingFrame\\UI-TargetingFrame-Flash"
local LEGACY_NAMEPLATE_TEXTURE = "Interface\\Tooltips\\Nameplate-Border"

local function IsNameText(text)
	if not text or text == "" or text == " " then
		return false
	end
	if string.len(text) >= 64 then
		return false
	end
	if string.match(text, "^%d+$") then
		return false
	end
	if string.find(text, "%%") or string.find(text, "/") then
		return false
	end
	return true
end

local function IsNameplateFrame(frame)
	if not frame or frame:GetName() then
		return false
	end

	local region = frame:GetRegions()
	if not region or not region.GetObjectType or region:GetObjectType() ~= "Texture" then
		return false
	end

	local texture = region.GetTexture and region:GetTexture()
	return texture == WRATH_NAMEPLATE_TEXTURE or texture == LEGACY_NAMEPLATE_TEXTURE
end

local function GetNameplateName(frame)
	local nameText = select(7, frame:GetRegions())
	if not nameText or not nameText.GetText then
		return nil
	end

	local text = nameText:GetText()
	if IsNameText(text) then
		return text
	end

	return nil
end

local function FormatNameCount(name, count)
	count = tonumber(count) or 1
	if count > 1 then
		return name .. " x" .. count
	end
	return name
end

local function AddNameplate(results, lookup, name)
	if not name or name == "" then
		return
	end

	local key = lower(name)
	local target = lookup[key]
	if target then
		target.count = target.count + 1
		target.displayName = FormatNameCount(target.name, target.count)
		return
	end

	target = {
		name = name,
		count = 1,
		displayName = name,
	}
	lookup[key] = target
	tinsert(results, target)
end

function ns.ScanTargets()
	local results = {}
	local lookup = {}

	if not WorldFrame or not WorldFrame.GetChildren then
		return results
	end

	local children = { WorldFrame:GetChildren() }
	for i = 1, #children do
		local frame = children[i]
		if frame and frame:IsShown() and IsNameplateFrame(frame) then
			AddNameplate(results, lookup, GetNameplateName(frame))
		end
	end

	sort(results, function(a, b)
		return lower(a.name) < lower(b.name)
	end)

	return results
end
