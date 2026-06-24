local addonName, ns = ...

local XShowcase = {
	name = addonName or "XShowcase",
	version = "0.1.0",
	ns = ns,
	initialized = false,
}

_G.XShowcase = XShowcase
ns.addon = XShowcase

local function ChatPrefix()
	return "|cff66ccffXShowcase|r: "
end

function XShowcase:Print(message)
	message = tostring(message or "")
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage(ChatPrefix() .. message)
	end
end

function XShowcase:Open()
	if self.CreateMainWindow then
		self:CreateMainWindow()
	end
	if self.MainWindow then
		self.MainWindow:Show()
		if self.RefreshMainWindow then
			self:RefreshMainWindow()
		end
	end
end

function XShowcase:Close()
	if self.MainWindow then
		self.MainWindow:Hide()
	end
end

function XShowcase:Toggle()
	if self.MainWindow and self.MainWindow:IsShown() then
		self:Close()
	else
		self:Open()
	end
end

function XShowcase:HandleCommand(input)
	input = input or ""
	local command, rest = input:match("^(%S*)%s*(.-)$")
	command = string.lower(command or "")
	rest = rest or ""

	if command == "run" or command == "all" then
		self:Open()
		self:RunAndDisplayAll(true)
	elseif command == "suite" then
		self:Open()
		self:RunAndDisplaySuite(rest, true)
	elseif command == "test" then
		self:Open()
		self:RunAndDisplayTest(rest, true)
	elseif command == "copy" then
		self:OpenCopyReport()
	elseif command == "runtime" then
		self:Open()
		self:StartShowcase("runtime.info")
	elseif command == "uistate" or command == "ui-state" then
		self:Open()
		self:StartShowcase("ui-state.manual")
	elseif command == "cgobject" or command == "cg-object" then
		self:Open()
		self:StartShowcase("cgobject.snapshot")
	elseif command == "help" then
		self:Print("/xshowcase, /xshowcase run, /xshowcase runtime, /xshowcase cgobject, /xshowcase copy")
	else
		self:Toggle()
	end
end

function XShowcase:OnLoad()
	if self.initialized then
		return
	end
	self.initialized = true

	XShowcaseDB = XShowcaseDB or {}
	XShowcaseDB.window = XShowcaseDB.window or { point = "CENTER", relativePoint = "CENTER", x = 0, y = 0, width = 720, height = 520 }
	self.db = XShowcaseDB

	if self.RefreshRuntime then
		self:RefreshRuntime()
	end
	if self.CreateMainWindow then
		self:CreateMainWindow()
	end
	if self.MainWindow then
		self.MainWindow:Hide()
	end

	self:Print("loaded. Use /xshowcase or /xsc.")
end

SLASH_XSHOWCASE1 = "/xshowcase"
SLASH_XSHOWCASE2 = "/xshow"
SLASH_XSHOWCASE3 = "/xsc"
SlashCmdList.XSHOWCASE = function(input)
	XShowcase:HandleCommand(input)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function()
	XShowcase:OnLoad()
end)
