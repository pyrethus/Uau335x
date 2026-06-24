local addonName, ns = ...
local XShowcase = ns.addon

local function CreateButton(parent, text, width, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetWidth(width or 100)
	button:SetHeight(22)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	return button
end

function XShowcase:CreateCopyDialog()
	if self.CopyDialog then
		return self.CopyDialog
	end

	local frame = CreateFrame("Frame", "XShowcase_CopyDialog", UIParent)
	self.CopyDialog = frame
	frame:SetWidth(680)
	frame:SetHeight(460)
	frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	frame:SetFrameLevel(100)
	frame:SetToplevel(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:SetScript("OnMouseDown", function(self)
		self:Raise()
	end)
	frame:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	frame:SetBackdropColor(0.04, 0.04, 0.04, 0.98)
	frame:SetBackdropBorderColor(0.45, 0.45, 0.45, 1)

	frame.Title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	frame.Title:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -12)
	frame.Title:SetText("XShowcase report")

	frame.Close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	frame.Close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)

	frame.Scroll = CreateFrame("ScrollFrame", "XShowcase_CopyDialogScroll", frame, "UIPanelScrollFrameTemplate")
	frame.Scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -42)
	frame.Scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -34, 48)

	frame.EditBox = CreateFrame("EditBox", nil, frame.Scroll)
	frame.EditBox:SetMultiLine(true)
	frame.EditBox:SetAutoFocus(false)
	frame.EditBox:SetFontObject(ChatFontNormal)
	frame.EditBox:SetWidth(610)
	frame.EditBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	frame.Scroll:SetScrollChild(frame.EditBox)

	frame.SelectAll = CreateButton(frame, "Select All", 110, function()
		frame.EditBox:SetFocus()
		frame.EditBox:HighlightText()
	end)
	frame.SelectAll:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 16)

	frame.CloseButton = CreateButton(frame, "Close", 90, function()
		frame:Hide()
	end)
	frame.CloseButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 16)

	frame:Hide()
	return frame
end

function XShowcase:OpenCopyDialog(title, text)
	local frame = self:CreateCopyDialog()
	frame.Title:SetText(title or "XShowcase report")
	frame.EditBox:SetText(text or "")
	frame.EditBox:SetCursorPosition(0)
	frame:Show()
	frame:Raise()
	frame.EditBox:SetFocus()
	frame.EditBox:HighlightText()
end

function XShowcase:OpenCopyReport()
	local report = self:BuildReport(self.lastResults or {})
	self:OpenCopyDialog("XShowcase report", report)
end
