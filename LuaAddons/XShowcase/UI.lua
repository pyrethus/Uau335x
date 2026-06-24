local addonName, ns = ...
local XShowcase = ns.addon

local function Clamp(value, minValue, maxValue)
	if value < minValue then return minValue end
	if value > maxValue then return maxValue end
	return value
end

local function CreateButton(parent, text, width, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetWidth(width or 100)
	button:SetHeight(22)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	return button
end

function XShowcase:BuildRuntimeText()
	local lines = { "XShowcase Runtime", "" }
	local runtimeLines = self:RuntimeSummaryLines()
	for i = 1, #runtimeLines do
		lines[#lines + 1] = runtimeLines[i]
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "Registered test suites and test ids:"
	lines[#lines + 1] = self:ListTestIds()
	return table.concat(lines, "\n")
end

function XShowcase:SetOutputText(text)
	if self.MainWindow and self.MainWindow.OutputBox then
		self.MainWindow.OutputBox:SetText(text or "")
		self.MainWindow.OutputBox:SetCursorPosition(0)
	end
end

function XShowcase:RunAndDisplayAll(openCopy)
	local results = self:RunAllTests()
	local report = self:BuildReport(results)
	self:SetOutputText(report)
	if openCopy then
		self:OpenCopyDialog("XShowcase — all tests", report)
	end
	self:RefreshMainWindow()
end

function XShowcase:RunAndDisplaySuite(suiteId, openCopy)
	suiteId = tostring(suiteId or "")
	local results = self:RunSuite(suiteId)
	local report = self:BuildReport(results)
	self:SetOutputText(report)
	if openCopy then
		self:OpenCopyDialog("XShowcase — suite " .. suiteId, report)
	end
	self:RefreshMainWindow()
end

function XShowcase:RunAndDisplayTest(testId, openCopy)
	testId = tostring(testId or "")
	local results = self:RunTest(testId)
	local report = self:BuildReport(results)
	self:SetOutputText(report)
	if openCopy then
		self:OpenCopyDialog("XShowcase — test " .. testId, report)
	end
	self:RefreshMainWindow()
end

function XShowcase:RefreshMainWindow()
	local frame = self.MainWindow
	if not frame then
		return
	end
	self:RefreshRuntime()
	local runtime = self:GetRuntime()
	local summary = self:SummarizeResults(self.lastResults or {})
	frame.RuntimeText:SetText("Runtime: " .. (runtime.loaded and "Uau335x" or "vanilla") .. " | Client: " .. tostring(runtime.clientType or "unknown") .. " | Features: " .. tostring(runtime.featureText or "none"))
	frame.ResultText:SetText(string.format("Last results: %d total / %d pass / %d fail / %d skip", summary.total, summary.pass or 0, summary.fail or 0, summary.skip or 0))
end

function XShowcase:SaveWindowState()
	local frame = self.MainWindow
	if not frame or not self.db then return end
	local point, _, relativePoint, x, y = frame:GetPoint(1)
	local window = self.db.window
	window.point = point or "CENTER"
	window.relativePoint = relativePoint or "CENTER"
	window.x = x or 0
	window.y = y or 0
	window.width = Clamp(frame:GetWidth() or 720, 560, 1000)
	window.height = Clamp(frame:GetHeight() or 520, 360, 760)
end

function XShowcase:CreateMainWindow()
	if self.MainWindow then
		return self.MainWindow
	end

	local window = self.db and self.db.window or { point = "CENTER", relativePoint = "CENTER", x = 0, y = 0, width = 720, height = 520 }
	local frame = CreateFrame("Frame", "XShowcase_MainWindow", UIParent)
	self.MainWindow = frame
	frame:SetWidth(window.width or 720)
	frame:SetHeight(window.height or 520)
	frame:SetPoint(window.point or "CENTER", UIParent, window.relativePoint or "CENTER", window.x or 0, window.y or 0)
	frame:SetFrameStrata("DIALOG")
	frame:SetFrameLevel(10)
	frame:SetToplevel(true)
	frame:SetMovable(true)
	if frame.SetResizable then
		frame:SetResizable(true)
	end
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnMouseDown", function(self)
		self:Raise()
	end)
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		XShowcase:SaveWindowState()
	end)
	frame:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	frame:SetBackdropColor(0.035, 0.035, 0.04, 0.96)
	frame:SetBackdropBorderColor(0.45, 0.45, 0.45, 1)

	frame.Title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	frame.Title:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -12)
	frame.Title:SetText("XShowcase")

	frame.Close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	frame.Close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)

	frame.RuntimeText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.RuntimeText:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -38)
	frame.RuntimeText:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
	frame.RuntimeText:SetJustifyH("LEFT")
	frame.RuntimeText:SetText("Runtime: unknown")

	frame.ResultText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	frame.ResultText:SetPoint("TOPLEFT", frame.RuntimeText, "BOTTOMLEFT", 0, -4)
	frame.ResultText:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
	frame.ResultText:SetJustifyH("LEFT")
	frame.ResultText:SetText("Last results: none")

	local top = -78
	frame.RunAll = CreateButton(frame, "Run All Tests", 116, function() XShowcase:RunAndDisplayAll(true) end)
	frame.RunAll:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, top)

	frame.RunRuntime = CreateButton(frame, "Runtime Suite", 112, function() XShowcase:RunAndDisplaySuite("runtime", true) end)
	frame.RunRuntime:SetPoint("LEFT", frame.RunAll, "RIGHT", 6, 0)

	frame.RunFeatures = CreateButton(frame, "Feature Suite", 112, function() XShowcase:RunAndDisplaySuite("features", true) end)
	frame.RunFeatures:SetPoint("LEFT", frame.RunRuntime, "RIGHT", 6, 0)

	frame.RunUiState = CreateButton(frame, "UI-State Suite", 112, function() XShowcase:RunAndDisplaySuite("ui-state", true) end)
	frame.RunUiState:SetPoint("LEFT", frame.RunFeatures, "RIGHT", 6, 0)

	frame.Copy = CreateButton(frame, "Copy Report", 104, function() XShowcase:OpenCopyReport() end)
	frame.Copy:SetPoint("LEFT", frame.RunUiState, "RIGHT", 6, 0)

	frame.Refresh = CreateButton(frame, "Refresh", 82, function()
		XShowcase:RefreshRuntime()
		XShowcase:SetOutputText(XShowcase:BuildRuntimeText())
		XShowcase:RefreshMainWindow()
	end)
	frame.Refresh:SetPoint("LEFT", frame.Copy, "RIGHT", 6, 0)

	frame.RuntimeShow = CreateButton(frame, "Runtime Showcase", 132, function() XShowcase:StartShowcase("runtime.info") end)
	frame.RuntimeShow:SetPoint("TOPLEFT", frame.RunAll, "BOTTOMLEFT", 0, -6)

	frame.UiStateShow = CreateButton(frame, "UI-State Showcase", 132, function() XShowcase:StartShowcase("ui-state.manual") end)
	frame.UiStateShow:SetPoint("LEFT", frame.RuntimeShow, "RIGHT", 6, 0)

	frame.CGObjectShow = CreateButton(frame, "CGObject Showcase", 132, function() XShowcase:StartShowcase("cgobject.snapshot") end)
	frame.CGObjectShow:SetPoint("LEFT", frame.UiStateShow, "RIGHT", 6, 0)

	frame.TestId = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
	frame.TestId:SetWidth(230)
	frame.TestId:SetHeight(22)
	frame.TestId:SetAutoFocus(false)
	frame.TestId:SetText("runtime.detect")
	frame.TestId:SetPoint("TOPLEFT", frame.RuntimeShow, "BOTTOMLEFT", 0, -8)
	frame.TestId:SetScript("OnEnterPressed", function(self)
		XShowcase:RunAndDisplayTest(self:GetText(), true)
		self:ClearFocus()
	end)
	frame.TestId:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

	frame.RunTest = CreateButton(frame, "Run Test ID", 104, function()
		XShowcase:RunAndDisplayTest(frame.TestId:GetText(), true)
	end)
	frame.RunTest:SetPoint("LEFT", frame.TestId, "RIGHT", 8, 0)

	frame.Scroll = CreateFrame("ScrollFrame", "XShowcase_OutputScroll", frame, "UIPanelScrollFrameTemplate")
	frame.Scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -164)
	frame.Scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -34, 18)

	frame.OutputBox = CreateFrame("EditBox", nil, frame.Scroll)
	frame.OutputBox:SetMultiLine(true)
	frame.OutputBox:SetAutoFocus(false)
	frame.OutputBox:SetFontObject(ChatFontNormal)
	frame.OutputBox:SetWidth((window.width or 720) - 70)
	frame.OutputBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	frame.Scroll:SetScrollChild(frame.OutputBox)

	frame:SetScript("OnSizeChanged", function(self, width, height)
		if self.OutputBox then
			self.OutputBox:SetWidth(width - 70)
		end
		XShowcase:SaveWindowState()
	end)

	self:SetOutputText(self:BuildRuntimeText())
	self:RefreshMainWindow()
	return frame
end

function XShowcase:ShowRuntimeShowcase()
	self:SetOutputText(self:BuildRuntimeText())
	self:RefreshMainWindow()
end

function XShowcase:OpenUiStateProbe()
	if self.UiStateProbe then
		self.UiStateProbe:Show()
		return self.UiStateProbe
	end

	local probe = CreateFrame("Frame", "XShowcase_UiStateProbe", UIParent)
	self.UiStateProbe = probe
	probe:SetWidth(260)
	probe:SetHeight(160)
	probe:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
	probe:SetFrameStrata("DIALOG")
	probe:SetMovable(true)
	probe:EnableMouse(true)
	probe:RegisterForDrag("LeftButton")
	probe:SetScript("OnDragStart", probe.StartMoving)
	probe:SetScript("OnDragStop", probe.StopMovingOrSizing)
	probe:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	probe:SetBackdropColor(0.06, 0.04, 0.08, 0.96)
	probe:SetBackdropBorderColor(0.65, 0.45, 0.9, 1)

	probe.Title = probe:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	probe.Title:SetPoint("TOPLEFT", probe, "TOPLEFT", 12, -10)
	probe.Title:SetText("UI-state probe")

	probe.Status = probe:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	probe.Status:SetPoint("TOPLEFT", probe.Title, "BOTTOMLEFT", 0, -8)
	probe.Status:SetPoint("RIGHT", probe, "RIGHT", -12, 0)
	probe.Status:SetJustifyH("LEFT")
	probe.Status:SetText("Manual visual probe. Drag me; use buttons below.")

	probe.Close = CreateFrame("Button", nil, probe, "UIPanelCloseButton")
	probe.Close:SetPoint("TOPRIGHT", probe, "TOPRIGHT", -2, -2)

	local function Repoint()
		probe:ClearAllPoints()
		probe:SetPoint("CENTER", UIParent, "CENTER", math.random(-220, 220), math.random(90, 250))
		probe.Status:SetText("Repointed at " .. date("%H:%M:%S"))
	end

	probe.HideButton = CreateButton(probe, "Hide", 70, function() probe:Hide() end)
	probe.HideButton:SetPoint("BOTTOMLEFT", probe, "BOTTOMLEFT", 12, 12)

	probe.RepointButton = CreateButton(probe, "Repoint", 80, Repoint)
	probe.RepointButton:SetPoint("LEFT", probe.HideButton, "RIGHT", 6, 0)

	probe.DisableButton = CreateButton(probe, "Disable", 80, function()
		probe.RepointButton:Disable()
		probe.Status:SetText("Repoint button disabled")
	end)
	probe.DisableButton:SetPoint("LEFT", probe.RepointButton, "RIGHT", 6, 0)

	probe.EnableButton = CreateButton(probe, "Enable", 70, function()
		probe.RepointButton:Enable()
		probe.Status:SetText("Repoint button enabled")
	end)
	probe.EnableButton:SetPoint("TOPLEFT", probe.HideButton, "TOPLEFT", 0, 26)

	probe:Show()
	return probe
end
