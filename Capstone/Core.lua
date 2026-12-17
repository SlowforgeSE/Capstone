local addonName, ns = ...

local LSM = LibStub("LibSharedMedia-3.0")
LSM:Register("border", "Capstone Thin", "Interface\\Buttons\\WHITE8X8")

local DEFAULTS = {
	lock = false,
	position = { "CENTER", "CENTER", 0, 0 },
	fontSize = 10,
	barTexture = "Blizzard Raid Bar",
	outline = "NONE",
	font = LSM:GetDefault("font"),
	width = 200,
	height = 20,
	icon = true,
	detachedIcon = false,
	text = true,
	timeText = true,
	timeDecimals = 10,
	fill = false,
	growUp = false,
	spacing = 2,
	borderName = "Capstone Thin",
	borderColor = { 1, 1, 1, 0.08 },
	borderSize = 1,
	backgroundColor = { 0, 0, 0, 0.75 },
	colorText = { 1, 1, 1, 1 },
	colorAlliance = { 0.18, 0.44, 0.84, 1 },
	colorHorde = { 0.76, 0.25, 0.18, 1 },
	colorQueue = { 0.6, 0.6, 0.6, 1 },
	colorOther = { 0.48, 0.36, 0.78, 1 },
	queueBars = true,
	useMasterForQueue = true,
	barOnShift = "SAY",
	barOnControl = "INSTANCE_CHAT",
	barOnAlt = "NONE",
	autoTurnIn = true,
	hidden = false,
	showWhere = "all",
	hideInCombat = false,
	minimapHide = false,
	minimapAngle = 220,
	scale = 1,
	modAV = true,
	modAB = true,
	modWSG = true,
	modDI = true,
	inviteBars = true,
	beginsBar = true,
	avCapture = true,
	avBuffs = true,
	trackAv = true,
	trackDi = true,
	trackWsg = false,
	trackAb = false,
	repHeader = true,
	repProgress = true,
	repAverages = true,
	repChat = true,
	repExalted = "hideBg",
	repAvgCount = 30,
	repStartAvg = 0,
}

local CAPPING_KEYS = {
	"lock", "fontSize", "barTexture", "outline", "font", "width", "height", "icon", "detachedIcon",
	"text", "timeText", "timeDecimals", "fill", "growUp", "spacing", "colorText", "colorAlliance",
	"colorHorde", "colorQueue", "colorOther", "queueBars", "useMasterForQueue", "barOnShift",
	"barOnControl", "barOnAlt", "autoTurnIn",
}

local function Copy(v)
	if type(v) ~= "table" then
		return v
	end
	local t = {}
	for k, x in pairs(v) do
		t[k] = Copy(x)
	end
	return t
end

local function CharacterKey()
	local name, realm = UnitName("player"), GetRealmName()
	if name and realm then
		return name .. " - " .. realm
	end
end

local function PickAceProfile(saved)
	if type(saved) ~= "table" or type(saved.profiles) ~= "table" then
		return nil
	end
	local key = CharacterKey()
	local profileName = key and type(saved.profileKeys) == "table" and saved.profileKeys[key] or "Default"
	return saved.profiles[profileName] or saved.profiles.Default
end

local function LoadSettings()
	local saved = CapstoneSettings
	local profile
	if type(saved) == "table" and type(saved.profile) == "table" then
		profile = saved.profile
	else
		profile = {}
		local old = PickAceProfile(saved)
		if old then
			for k, v in pairs(old) do
				if DEFAULTS[k] ~= nil and k ~= "position" then
					profile[k] = Copy(v)
				end
			end
		end
		local capping = not old and PickAceProfile(CappingSettings)
		if capping then
			for _, k in ipairs(CAPPING_KEYS) do
				if capping[k] ~= nil then
					profile[k] = Copy(capping[k])
				end
			end
			profile.migratedFromCapping = true
		end
		local pos = (old or capping or {}).position
		if type(pos) == "table" and (pos[5] == nil or pos[5] == "UIParent") and pos[1] and pos[2] then
			profile.position = { pos[1], pos[2], pos[3] or 0, pos[4] or 0 }
		end
	end
	for k, v in pairs(DEFAULTS) do
		if profile[k] == nil or type(profile[k]) ~= type(v) then
			profile[k] = Copy(v)
		elseif type(v) == "table" then
			for i, x in pairs(v) do
				if type(profile[k][i]) ~= type(x) then
					profile[k][i] = x
				end
			end
		end
	end
	CapstoneSettings = { profile = profile, version = 2 }
	return CapstoneSettings
end

local db = { profile = LoadSettings().profile }

local frame = CreateFrame("Frame", "CapstoneFrame", UIParent)
frame.db = db
frame.minBarWidth = 100
frame.maxBarWidth = 400
frame.minBarHeight = 10
frame:SetClampedToScreen(true)
frame:SetMovable(true)
ns.frame = frame
ns.db = db

function db:ResetProfile()
	local p = self.profile
	for k in pairs(p) do
		p[k] = nil
	end
	for k, v in pairs(DEFAULTS) do
		p[k] = Copy(v)
	end
	frame.UpdateProfile()
end

local function PlacePosition()
	local pos = db.profile.position
	frame:ClearAllPoints()
	frame:SetPoint(pos[1] or "CENTER", UIParent, pos[2] or "CENTER", pos[3] or 0, pos[4] or 0)
end

local mover = CreateFrame("Frame", nil, frame)
mover:SetHeight(15)
mover:EnableMouse(true)
mover:RegisterForDrag("LeftButton")
frame.mover = mover
local moverBg = mover:CreateTexture(nil, "BACKGROUND")
moverBg:SetAllPoints()
moverBg:SetColorTexture(1, 0.82, 0, 0.35)
local moverText = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
moverText:SetAllPoints()
moverText:SetText(addonName)

mover:SetScript("OnDragStart", function()
	if not db.profile.lock then
		frame:StartMoving()
	end
end)
mover:SetScript("OnDragStop", function()
	frame:StopMovingOrSizing()
	local point, _, relPoint, x, y = frame:GetPoint()
	db.profile.position = { point, relPoint, math.floor(x + 0.5), math.floor(y + 0.5) }
	PlacePosition()
end)
mover:SetScript("OnMouseUp", function(_, button)
	if button == "RightButton" and frame.OpenOptions then
		frame.OpenOptions()
	end
end)
mover:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, db.profile.growUp and "ANCHOR_BOTTOM" or "ANCHOR_TOP")
	GameTooltip:AddLine("Capstone")
	GameTooltip:AddLine("Drag to move. Right-click for options.", 1, 1, 1)
	GameTooltip:AddLine("Lock the frame in the options to hide this bar.", 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end)
mover:SetScript("OnLeave", function()
	GameTooltip:Hide()
end)

local function UpdateMover()
	mover:ClearAllPoints()
	if db.profile.lock then
		frame:StopMovingOrSizing()
		mover:Hide()
		frame:SetClampRectInsets(0, 0, 0, 0)
		return
	end
	if db.profile.growUp then
		mover:SetPoint("TOPLEFT", frame, "BOTTOMLEFT")
		mover:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT")
		frame:SetClampRectInsets(0, 0, 0, -15)
	else
		mover:SetPoint("BOTTOMLEFT", frame, "TOPLEFT")
		mover:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT")
		frame:SetClampRectInsets(0, 0, 15, 0)
	end
	mover:Show()
end

function frame.UpdateProfile()
	local p = db.profile
	p.width = math.min(frame.maxBarWidth, math.max(frame.minBarWidth, p.width))
	p.height = math.max(frame.minBarHeight, p.height)
	frame:SetSize(p.width, p.height)
	PlacePosition()
	UpdateMover()
	if ns.bars then
		ns.bars.Restyle()
	end
	if frame.OnProfileUpdated then
		frame.OnProfileUpdated()
	end
end

local zoneHandlers = {}
local currentMap

function ns.OnZone(maps, optionKey, enter, exit)
	local handler = { optionKey = optionKey, enter = enter, exit = exit }
	for mapID in pairs(maps) do
		zoneHandlers[mapID] = zoneHandlers[mapID] or {}
		table.insert(zoneHandlers[mapID], handler)
	end
end

local function ExitZone()
	if not currentMap then
		return
	end
	for _, h in ipairs(zoneHandlers[currentMap] or {}) do
		if h.active then
			h.active = false
			if h.exit then
				local ok, err = pcall(h.exit, currentMap)
				if not ok then
					geterrorhandler()(err)
				end
			end
		end
	end
	currentMap = nil
	if ns.bars then
		ns.bars.StopGroup("zone")
	end
end

local function CheckZone()
	local _, instanceType, _, _, _, _, _, mapID = GetInstanceInfo()
	if instanceType ~= "pvp" then
		mapID = nil
	end
	if mapID == currentMap then
		return
	end
	ExitZone()
	if not mapID or not zoneHandlers[mapID] then
		return
	end
	currentMap = mapID
	for _, h in ipairs(zoneHandlers[mapID]) do
		if not h.optionKey or db.profile[h.optionKey] then
			h.active = true
			if h.enter then
				local ok, err = pcall(h.enter, mapID)
				if not ok then
					geterrorhandler()(err)
				end
			end
		end
	end
end

function ns.CurrentZone()
	return currentMap
end

function ns.PlayerFaction()
	local index = GetBattlefieldArenaFaction and GetBattlefieldArenaFaction()
	if index == 1 then
		return "Alliance"
	elseif index == 0 then
		return "Horde"
	end
	return UnitFactionGroup("player")
end

function ns.FactionColor(faction)
	return faction == "Alliance" and "colorAlliance" or "colorHorde"
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("PLAYER_LEAVING_WORLD")
events:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		frame.UpdateProfile()
	elseif event == "PLAYER_LEAVING_WORLD" then
		ExitZone()
	else
		C_Timer.After(0.5, CheckZone)
	end
end)

PlacePosition()
frame:SetSize(db.profile.width, db.profile.height)
UpdateMover()
