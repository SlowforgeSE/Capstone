local addonName = ...
local frame = CapstoneFrame
local db = frame.db

local button

local function UpdatePos()
	local a = math.rad(db.profile.minimapAngle or 220)
	local radius = (Minimap:GetWidth() / 2) + 5
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * radius, math.sin(a) * radius)
end

local function Create()
	if not Minimap or button then
		return
	end
	local b = CreateFrame("Button", "CapstoneMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local overlay = b:CreateTexture(nil, "OVERLAY")
	overlay:SetSize(53, 53)
	overlay:SetPoint("TOPLEFT")
	overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	local background = b:CreateTexture(nil, "BACKGROUND")
	background:SetSize(20, 20)
	background:SetPoint("TOPLEFT", 7, -5)
	background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize(17, 17)
	icon:SetPoint("TOPLEFT", 7, -6)
	icon:SetTexture("Interface\\AddOns\\" .. addonName .. "\\Capstone")

	b:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local cx, cy = GetCursorPosition()
			local s = Minimap:GetEffectiveScale()
			db.profile.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
			UpdatePos()
		end)
	end)
	b:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
	end)
	b:SetScript("OnClick", function(_, btn)
		if btn == "RightButton" then
			db.profile.hidden = not db.profile.hidden
			frame.UpdateProfile()
		else
			frame.OpenOptions()
		end
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("Capstone")
		GameTooltip:AddLine("Left-click: open settings", 1, 1, 1)
		GameTooltip:AddLine(db.profile.hidden and "Right-click: show the overlay" or "Right-click: hide the overlay", 1, 1, 1)
		GameTooltip:AddLine("Drag: move button", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	button = b
end

function frame.UpdateMinimapButton()
	if not button then
		return
	end
	UpdatePos()
	button:SetShown(not db.profile.minimapHide)
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
	Create()
	frame.UpdateMinimapButton()
end)
