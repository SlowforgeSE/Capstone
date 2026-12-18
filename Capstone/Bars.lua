local addonName, ns = ...
local frame = ns.frame
local db = ns.db
local LSM = LibStub("LibSharedMedia-3.0")

local B = {}
ns.bars = B

local active = {}
local pool = {}
local driver = CreateFrame("Frame")

local POI_ICONS = 136441

function B.PoiIcon(textureIndex)
	if not textureIndex or not C_Minimap or not C_Minimap.GetPOITextureCoords then
		return nil
	end
	local l, r, t, b = C_Minimap.GetPOITextureCoords(textureIndex)
	if not l then
		return nil
	end
	return { POI_ICONS, l, r, t, b }
end

function B.AtlasIcon(atlas)
	local info = atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
	if not info then
		return nil
	end
	return { info.file or info.filename, info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord }
end

local function FormatTime(remaining)
	if remaining < (db.profile.timeDecimals or 0) and remaining < 60 then
		return string.format("%.1f", remaining)
	end
	local s = math.floor(remaining)
	if s >= 3600 then
		return string.format("%d:%02d:%02d", math.floor(s / 3600), math.floor(s % 3600 / 60), s % 60)
	elseif s >= 60 then
		return string.format("%d:%02d", math.floor(s / 60), s % 60)
	end
	return tostring(s)
end
B.FormatTime = FormatTime

local function Color(key)
	local c = db.profile[key] or db.profile.colorOther
	return c[1], c[2], c[3], c[4] or 1
end

local function MakeEdge(parent)
	local t = parent:CreateTexture(nil, "OVERLAY", nil, 7)
	t:SetTexture("Interface\\Buttons\\WHITE8X8")
	return t
end

local function ApplyBorder(bar)
	local p = db.profile
	local name = p.borderName or "None"
	local size = p.borderSize or 1
	local c = p.borderColor or { 1, 1, 1, 0.08 }
	local thin = name == "Capstone Thin"
	for _, e in ipairs(bar.edges) do
		e:SetShown(thin)
		e:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
	end
	if thin then
		local e = bar.edges
		e[1]:ClearAllPoints()
		e[1]:SetPoint("TOPLEFT", bar.box, "TOPLEFT", -size, size)
		e[1]:SetPoint("TOPRIGHT", bar.box, "TOPRIGHT", size, size)
		e[1]:SetHeight(size)
		e[2]:ClearAllPoints()
		e[2]:SetPoint("BOTTOMLEFT", bar.box, "BOTTOMLEFT", -size, -size)
		e[2]:SetPoint("BOTTOMRIGHT", bar.box, "BOTTOMRIGHT", size, -size)
		e[2]:SetHeight(size)
		e[3]:ClearAllPoints()
		e[3]:SetPoint("TOPLEFT", bar.box, "TOPLEFT", -size, 0)
		e[3]:SetPoint("BOTTOMLEFT", bar.box, "BOTTOMLEFT", -size, 0)
		e[3]:SetWidth(size)
		e[4]:ClearAllPoints()
		e[4]:SetPoint("TOPRIGHT", bar.box, "TOPRIGHT", size, 0)
		e[4]:SetPoint("BOTTOMRIGHT", bar.box, "BOTTOMRIGHT", size, 0)
		e[4]:SetWidth(size)
	end
	if bar.backdrop then
		local file = not thin and name ~= "None" and LSM:Fetch("border", name, true)
		if file then
			bar.backdrop:ClearAllPoints()
			bar.backdrop:SetPoint("TOPLEFT", bar.box, "TOPLEFT", -size / 2, size / 2)
			bar.backdrop:SetPoint("BOTTOMRIGHT", bar.box, "BOTTOMRIGHT", size / 2, -size / 2)
			bar.backdrop:SetBackdrop({ edgeFile = file, edgeSize = size })
			bar.backdrop:SetBackdropBorderColor(c[1], c[2], c[3], c[4] or 1)
			bar.backdrop:Show()
		else
			bar.backdrop:Hide()
		end
	end
end

local function Create()
	-- A Button, so clicks arrive through OnClick, which the game counts as a
	-- hardware event; SendChatMessage needs one for Say in the open world.
	local bar = CreateFrame("Button", nil, frame)
	bar.box = CreateFrame("Frame", nil, bar)
	bar.bg = bar.box:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetAllPoints()
	bar.status = CreateFrame("StatusBar", nil, bar.box)
	bar.status:SetMinMaxValues(0, 1)
	bar.icon = bar.box:CreateTexture(nil, "ARTWORK")
	bar.label = bar.status:CreateFontString(nil, "OVERLAY")
	bar.time = bar.status:CreateFontString(nil, "OVERLAY")
	bar.label:SetJustifyH("LEFT")
	bar.time:SetJustifyH("RIGHT")
	bar.label:SetWordWrap(false)
	bar.edges = { MakeEdge(bar.box), MakeEdge(bar.box), MakeEdge(bar.box), MakeEdge(bar.box) }
	local ok, backdrop = pcall(CreateFrame, "Frame", nil, bar.box, "BackdropTemplate")
	if ok and backdrop then
		bar.backdrop = backdrop
	end
	-- Always clickable: toggling mouse on a modifier press doesn't take effect
	-- until the cursor moves, so modifier-clicks were falling through.
	bar:EnableMouse(true)
	bar:RegisterForClicks("AnyUp")
	bar:SetScript("OnClick", function(self)
		B.Report(self)
	end)
	bar:SetScript("OnEnter", function(self)
		B.ShowTooltip(self)
	end)
	bar:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	return bar
end

local function Style(bar)
	local p = db.profile
	local h = p.height
	bar:SetSize(p.width, h)
	bar.box:ClearAllPoints()
	bar.icon:ClearAllPoints()
	local showIcon = p.icon and bar.iconData
	if showIcon and p.detachedIcon then
		bar.icon:SetSize(h, h)
		bar.icon:SetPoint("RIGHT", bar, "LEFT", -2, 0)
		bar.box:SetAllPoints(bar)
	elseif showIcon then
		bar.icon:SetSize(h, h)
		bar.icon:SetPoint("LEFT", bar, "LEFT")
		bar.box:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
		bar.box:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
	else
		bar.box:SetAllPoints(bar)
	end
	bar.status:ClearAllPoints()
	bar.status:SetPoint("TOPLEFT", bar.box, "TOPLEFT", showIcon and not p.detachedIcon and h or 0, 0)
	bar.status:SetPoint("BOTTOMRIGHT", bar.box, "BOTTOMRIGHT")
	bar.icon:SetShown(showIcon and true or false)
	if showIcon then
		local d = bar.iconData
		if type(d) == "table" then
			bar.icon:SetTexture(d[1])
			bar.icon:SetTexCoord(d[2] or 0, d[3] or 1, d[4] or 0, d[5] or 1)
		else
			bar.icon:SetTexture(d)
			bar.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		end
	end
	local bg = p.backgroundColor
	bar.bg:SetColorTexture(bg[1], bg[2], bg[3], bg[4] or 0.75)
	bar.status:SetStatusBarTexture(LSM:Fetch("statusbar", p.barTexture, true) or "Interface\\TargetingFrame\\UI-StatusBar")
	bar.status:SetStatusBarColor(Color(bar.color))
	local font = LSM:Fetch("font", p.font, true) or STANDARD_TEXT_FONT
	local outline = p.outline ~= "NONE" and p.outline or ""
	local tc = p.colorText
	for _, fs in ipairs({ bar.label, bar.time }) do
		fs:SetFont(font, p.fontSize, outline)
		fs:SetTextColor(tc[1], tc[2], tc[3], tc[4] or 1)
		fs:SetShadowColor(0, 0, 0, outline == "" and 1 or 0)
		fs:SetShadowOffset(1, -1)
	end
	bar.label:ClearAllPoints()
	bar.label:SetPoint("LEFT", bar.status, "LEFT", 4, 0)
	bar.label:SetPoint("RIGHT", bar.time, "LEFT", -4, 0)
	bar.time:ClearAllPoints()
	bar.time:SetPoint("RIGHT", bar.status, "RIGHT", -4, 0)
	bar.label:SetShown(p.text)
	bar.label:SetText(bar.text)
	ApplyBorder(bar)
end

local reported = false

local function SafeStyle(bar)
	local ok, err = pcall(Style, bar)
	if not ok and not reported then
		reported = true
		geterrorhandler()(err)
	end
end

local function Remaining(bar)
	if bar.paused then
		return bar.pausedAt or 0
	end
	return math.max(0, bar.expires - GetTime())
end

local function Refresh(bar)
	local remaining = Remaining(bar)
	local fraction = bar.maxTime > 0 and math.min(1, remaining / bar.maxTime) or 1
	if bar.paused and not bar.pausedAt then
		fraction = 1
	end
	bar.status:SetValue(db.profile.fill and (1 - fraction) or fraction)
	if not db.profile.timeText then
		bar.time:SetText("")
	elseif bar.paused and not bar.pausedAt then
		bar.time:SetText(bar.pausedText or "")
	else
		bar.time:SetText(FormatTime(remaining))
	end
end

local function Sorted()
	local list = {}
	for _, bar in pairs(active) do
		list[#list + 1] = bar
	end
	table.sort(list, function(a, b)
		if a.priority ~= b.priority then
			return a.priority > b.priority
		end
		local ra, rb = a.paused and math.huge or Remaining(a), b.paused and math.huge or Remaining(b)
		if ra ~= rb then
			return ra < rb
		end
		return a.started < b.started
	end)
	return list
end

function B.Layout()
	local p = db.profile
	local step = p.height + p.spacing + ((p.borderName == "Capstone Thin" and p.borderSize) or 0)
	for i, bar in ipairs(Sorted()) do
		bar:ClearAllPoints()
		if p.growUp then
			bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, (i - 1) * step)
		else
			bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(i - 1) * step)
		end
	end
end

local elapsedSince = 0
driver:SetScript("OnUpdate", function(_, elapsed)
	elapsedSince = elapsedSince + elapsed
	if elapsedSince < 0.05 then
		return
	end
	elapsedSince = 0
	local expired
	for key, bar in pairs(active) do
		if not bar.paused and Remaining(bar) <= 0 then
			if bar.pauseWhenDone then
				bar.paused = true
				bar.pausedAt = nil
				bar.pausedText = bar.doneText or ""
			else
				expired = expired or {}
				expired[#expired + 1] = key
			end
		end
		pcall(Refresh, bar)
	end
	if expired then
		for _, key in ipairs(expired) do
			B.Stop(key)
		end
	end
end)

function B.Start(key, text, duration, icon, color, opts)
	opts = opts or {}
	local bar = active[key]
	if not bar then
		bar = table.remove(pool) or Create()
		active[key] = bar
		bar.started = GetTime()
	end
	bar.key = key
	bar.text = text
	bar.iconData = icon
	bar.color = color or "colorOther"
	bar.group = opts.group or "zone"
	bar.priority = opts.priority or 0
	bar.data = opts.data or {}
	bar.pauseWhenDone = opts.pauseWhenDone
	bar.doneText = opts.doneText
	bar.paused = opts.paused or false
	bar.pausedAt = nil
	bar.pausedText = opts.pausedText
	duration = duration or 0
	bar.maxTime = math.max(duration, opts.maxTime or duration)
	bar.expires = GetTime() + duration
	bar:Show()
	SafeStyle(bar)
	pcall(Refresh, bar)
	B.Layout()
	return bar
end

function B.Stop(key)
	local bar = active[key]
	if not bar then
		return
	end
	active[key] = nil
	bar:Hide()
	bar:ClearAllPoints()
	pool[#pool + 1] = bar
	B.Layout()
end

function B.Get(key)
	return active[key]
end

function B.Remaining(key)
	local bar = active[key]
	return bar and Remaining(bar)
end

function B.SetText(key, text)
	local bar = active[key]
	if bar then
		bar.text = text
		bar.label:SetText(text)
	end
end

function B.StopGroup(group)
	local keys = {}
	for key, bar in pairs(active) do
		if bar.group == group then
			keys[#keys + 1] = key
		end
	end
	for _, key in ipairs(keys) do
		B.Stop(key)
	end
end

function B.Each(fn)
	for key, bar in pairs(active) do
		fn(key, bar, Remaining(bar))
	end
end

function B.Restyle()
	for _, bar in pairs(active) do
		SafeStyle(bar)
		pcall(Refresh, bar)
	end
	B.Layout()
end

local TESTS = {
	{ "Queue", 100, 236396, "colorQueue" },
	{ "Other", 75, 1582141, "colorOther" },
	{ "Alliance", 45, 132486, "colorAlliance" },
	{ "Horde", 25, 132485, "colorHorde" },
}

function B.TestActive()
	for i in ipairs(TESTS) do
		if active["test:" .. i] then
			return true
		end
	end
	return false
end

function B.ToggleTest()
	if B.TestActive() then
		B.StopGroup("test")
		return
	end
	for i, t in ipairs(TESTS) do
		B.Start("test:" .. i, t[1], t[2], t[3], t[4], { group = "test" })
	end
end

local CHANNEL_OK = { SAY = true, INSTANCE_CHAT = true, RAID = true, PARTY = true }
local BLOCKED_REASONS = {
	INSTANCE_CHAT = "you aren't in an instance group",
	RAID = "you aren't in a raid",
	PARTY = "you aren't in a party",
}

local function InInstanceGroup()
	if not IsInGroup then
		return false
	end
	local ok, res = pcall(IsInGroup, LE_PARTY_CATEGORY_INSTANCE or 2)
	return ok and res or false
end

-- Group channels drop the message silently when you're not in that group, so
-- check first and say why instead of doing nothing.
local function CanUse(channel)
	if channel == "INSTANCE_CHAT" then
		return InInstanceGroup()
	elseif channel == "RAID" then
		return IsInRaid and IsInRaid() or false
	elseif channel == "PARTY" then
		return (IsInGroup and IsInGroup()) or InInstanceGroup()
	end
	return true
end

local function ClickChannel()
	local p = db.profile
	if IsShiftKeyDown() then
		return p.barOnShift
	elseif IsControlKeyDown() then
		return p.barOnControl
	elseif IsAltKeyDown() then
		return p.barOnAlt
	end
end

local CHANNEL_LABELS = { SAY = "Say", INSTANCE_CHAT = "Instance chat", RAID = "Raid", PARTY = "Party" }
local CHANNEL_SLASH = { SAY = "/s ", INSTANCE_CHAT = "/i ", RAID = "/raid ", PARTY = "/p " }

-- Since 12.0 the game blocks addon chat messages during its chat-messaging
-- lockdown (instanced content such as battlegrounds), even on a click.
local function InLockdown()
	local f = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
	if not f then
		return false
	end
	local ok, res = pcall(f)
	return ok and res and true or false
end

-- A message the player sends themselves isn't blocked, so put it in the chat
-- box ready for Enter.
local hinted = false
local function Prefill(msg, channel)
	local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
	if not open or not pcall(open, CHANNEL_SLASH[channel] .. msg) then
		print("|cffffd100Capstone:|r the game blocks addons from posting to chat here.")
		return
	end
	if not hinted then
		hinted = true
		print("|cffffd100Capstone:|r the game blocks addons from posting to chat here, so the timer is in your chat box: press Enter to send it.")
	end
end

-- ADDON_ACTION_BLOCKED fires synchronously inside the blocked call, so a flag
-- set here tells Report its send didn't go through.
local sendBlocked = false
local blockWatch = CreateFrame("Frame")
blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
blockWatch:SetScript("OnEvent", function(_, _, addon)
	if addon == addonName then
		sendBlocked = true
	end
end)

function B.ShowTooltip(bar)
	local p = db.profile
	GameTooltip:SetOwner(bar, "ANCHOR_RIGHT")
	GameTooltip:AddLine(bar.text or "Capstone")
	local any = false
	for _, m in ipairs({ { "barOnShift", "Shift" }, { "barOnControl", "Ctrl" }, { "barOnAlt", "Alt" } }) do
		local label = CHANNEL_LABELS[p[m[1]]]
		if label then
			GameTooltip:AddLine(m[2] .. "-click: post to " .. label, 1, 1, 1)
			any = true
		end
	end
	if not any then
		GameTooltip:AddLine("Set up click-to-post in the options.", 0.6, 0.6, 0.6)
	end
	GameTooltip:Show()
end

function B.Report(bar)
	local channel = ClickChannel()
	if not CHANNEL_OK[channel] then
		return
	end
	if not CanUse(channel) then
		print("|cffffd100Capstone:|r can't post the timer: " .. BLOCKED_REASONS[channel] .. ".")
		return
	end
	local msg
	if bar.paused and not bar.pausedAt then
		msg = bar.text
	else
		msg = string.format("%s: %s", bar.text, FormatTime(Remaining(bar)))
	end
	if InLockdown() or InCombatLockdown() then
		Prefill(msg, channel)
		return
	end
	local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
	sendBlocked = false
	local ok, err = pcall(send, msg, channel)
	if sendBlocked then
		-- Blocked without the lockdown flag set (or the flag isn't available):
		-- hand it to the player instead.
		Prefill(msg, channel)
	elseif not ok then
		print("|cffffd100Capstone:|r couldn't post the timer: " .. tostring(err))
	end
end
