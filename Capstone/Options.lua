local addonName, ns = ...
local frame = CapstoneFrame
local db = frame.db
local LSM = LibStub("LibSharedMedia-3.0")

local PAD = 16
local COLW = 240
local SW, SGAP = 160, 178
local WIN_W, WIN_H = 3 * COLW + PAD * 2 + 20, 500

local win, pages, tabButtons, controls = nil, {}, {}, {}
local currentPage = "general"

local function Apply()
	frame.UpdateProfile()
end

local function SyncControls()
	for _, c in ipairs(controls) do
		c.Sync()
	end
end

local function Backdrop(f, edgeSize, r, g, b, a, br, bg, bb, ba)
	if f.SetBackdrop then
		f:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8X8",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = edgeSize,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		f:SetBackdropColor(r, g, b, a)
		f:SetBackdropBorderColor(br, bg, bb, ba)
	end
end

local function SectionHeader(parent, text, x, y)
	local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	h:SetPoint("TOPLEFT", x, y)
	h:SetText(text)
	h:SetTextColor(1, 0.82, 0)
	return h
end

local function Note(parent, text, x, y, w)
	local n = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	n:SetPoint("TOPLEFT", x, y)
	n:SetWidth(w or COLW * 3)
	n:SetJustifyH("LEFT")
	n:SetText(text)
	return n
end

local function MakeCheck(parent, size, radio)
	local tpl = radio and "UIRadioButtonTemplate" or "UICheckButtonTemplate"
	local ok, b = pcall(CreateFrame, "CheckButton", nil, parent, tpl)
	if ok and b then
		b:SetSize(size, size)
		if b.text then b.text:SetText("") end
		if b.Text then b.Text:SetText("") end
		b.SetOn = function(self, v) self:SetChecked(v and true or false) end
		return b
	end
	b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	local box = b:CreateTexture(nil, "ARTWORK")
	box:SetSize(size * 0.6, size * 0.6)
	box:SetPoint("CENTER")
	box:SetColorTexture(1, 1, 1, 0.15)
	local mark = b:CreateTexture(nil, "OVERLAY")
	mark:SetSize(size * 0.35, size * 0.35)
	mark:SetPoint("CENTER")
	mark:SetColorTexture(1, 0.82, 0, 1)
	b.SetOn = function(_, v) mark:SetShown(v and true or false) end
	return b
end

local function CheckBox(parent, label, x, y, get, set, radio)
	local b = MakeCheck(parent, radio and 16 or 22, radio)
	b:SetPoint("TOPLEFT", x, y)
	local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("LEFT", b, "RIGHT", radio and 4 or 2, 0)
	text:SetText(label)
	b:SetHitRectInsets(0, -(text:GetStringWidth() + 6), 0, 0)
	b:SetScript("OnClick", function()
		set(not get())
		Apply()
		SyncControls()
	end)
	b.Sync = function() b:SetOn(get()) end
	b.label = text
	controls[#controls + 1] = b
	return b
end

local function ProfileCheck(parent, label, key, x, y, invert)
	return CheckBox(parent, label, x, y,
		function()
			if invert then
				return not db.profile[key]
			end
			return db.profile[key] and true or false
		end,
		function(v)
			if invert then
				db.profile[key] = not v
			else
				db.profile[key] = v
			end
		end)
end

local function Radios(parent, key, options, x, y)
	for i, opt in ipairs(options) do
		CheckBox(parent, opt[2], x + 3 + COLW * (i - 1), y,
			function() return db.profile[key] == opt[1] end,
			function() db.profile[key] = opt[1] end,
			true)
	end
end

local function Slider(parent, label, x, y, w, minV, maxV, step, get, set, fmt)
	local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	lbl:SetPoint("TOPLEFT", x + 2, y)

	local ok, s = pcall(CreateFrame, "Slider", nil, parent, "OptionsSliderTemplate")
	if ok and s then
		for _, k in ipairs({ "Low", "High", "Text" }) do
			if s[k] then s[k]:Hide() end
		end
		s:SetWidth(w)
	else
		s = CreateFrame("Slider", nil, parent)
		s:SetSize(w, 12)
		local track = s:CreateTexture(nil, "BACKGROUND")
		track:SetColorTexture(1, 1, 1, 0.15)
		track:SetPoint("LEFT")
		track:SetPoint("RIGHT")
		track:SetHeight(2)
		local thumb = s:CreateTexture(nil, "OVERLAY")
		thumb:SetColorTexture(1, 0.82, 0, 1)
		thumb:SetSize(6, 12)
		s:SetThumbTexture(thumb)
	end
	s:SetPoint("TOPLEFT", x, y - 16)
	s:SetOrientation("HORIZONTAL")
	s:SetMinMaxValues(minV, maxV)
	s:SetValueStep(step)
	if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
	s:EnableMouse(true)
	s:EnableMouseWheel(true)

	local function show(v) lbl:SetText(label .. ": " .. fmt(v)) end
	local function snap(v) return math.floor(v / step + 0.5) * step end
	s:SetScript("OnValueChanged", function(self, v)
		if self.syncing then return end
		v = snap(v)
		set(v)
		show(v)
		Apply()
	end)
	s:SetScript("OnMouseWheel", function(self, delta)
		self:SetValue(math.max(minV, math.min(maxV, self:GetValue() + delta * step)))
	end)
	s.Sync = function()
		s.syncing = true
		s:SetValue(get())
		s.syncing = false
		show(get())
	end
	controls[#controls + 1] = s
	return s
end

local function ProfileSlider(parent, label, key, x, y, minV, maxV, step, fmt)
	return Slider(parent, label, x, y, SW, minV, maxV, step,
		function() return db.profile[key] end,
		function(v) db.profile[key] = v end,
		fmt)
end

local function Button(parent, label, w, onClick, red)
	local ok, b = pcall(CreateFrame, "Button", nil, parent, "UIPanelButtonTemplate")
	if ok and b then
		b:SetSize(w, 22)
		b:SetText(label)
	else
		b = CreateFrame("Button", nil, parent)
		b:SetSize(w, 22)
		local bg = b:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		if red then
			bg:SetColorTexture(0.45, 0.05, 0.05, 0.9)
		else
			bg:SetColorTexture(0.16, 0.16, 0.16, 0.9)
		end
		local t = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		t:SetPoint("CENTER")
		t:SetText(label)
	end
	b:SetScript("OnClick", onClick)
	return b
end

local function Cycle(parent, label, x, y, w, getList, get, set, display)
	local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	lbl:SetPoint("TOPLEFT", x + 2, y)
	lbl:SetText(label)
	local b = Button(parent, "", w, nil)
	b:SetPoint("TOPLEFT", x, y - 16)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local function text(v)
		return display and display(v) or tostring(v)
	end
	b:SetScript("OnClick", function(_, btn)
		local list = getList()
		local cur = get()
		local idx = 1
		for i, v in ipairs(list) do
			if v == cur then
				idx = i
				break
			end
		end
		idx = idx + (btn == "RightButton" and -1 or 1)
		if idx > #list then idx = 1 elseif idx < 1 then idx = #list end
		set(list[idx])
		Apply()
		SyncControls()
	end)
	b.Sync = function() b:SetText(text(get())) end
	controls[#controls + 1] = b
	return b
end

local function Swatch(parent, label, key, x, y)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(20, 20)
	b:SetPoint("TOPLEFT", x, y)
	local border = b:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints()
	border:SetColorTexture(0.45, 0.45, 0.45, 1)
	local tex = b:CreateTexture(nil, "ARTWORK")
	tex:SetPoint("TOPLEFT", 2, -2)
	tex:SetPoint("BOTTOMRIGHT", -2, 2)
	local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("LEFT", b, "RIGHT", 6, 0)
	text:SetText(label)
	b.Sync = function()
		local c = db.profile[key]
		tex:SetColorTexture(c[1], c[2], c[3], 1)
	end
	b:SetScript("OnClick", function()
		local c = db.profile[key]
		local prev = { c[1], c[2], c[3], c[4] }
		local function apply(r, g, bl)
			db.profile[key] = { r, g, bl, prev[4] or 1 }
			Apply()
			b.Sync()
		end
		local info = {
			r = c[1], g = c[2], b = c[3], hasOpacity = false,
			swatchFunc = function()
				local r, g, bl = ColorPickerFrame:GetColorRGB()
				apply(r, g, bl)
			end,
			cancelFunc = function()
				apply(prev[1], prev[2], prev[3])
			end,
		}
		if ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow then
			ColorPickerFrame:SetupColorPickerAndShow(info)
		elseif ColorPickerFrame then
			ColorPickerFrame.func = info.swatchFunc
			ColorPickerFrame.cancelFunc = info.cancelFunc
			ColorPickerFrame.hasOpacity = false
			ColorPickerFrame:SetColorRGB(c[1], c[2], c[3])
			ColorPickerFrame:Show()
		end
	end)
	controls[#controls + 1] = b
	return b
end

local function TestBarsActive()
	return ns.bars.TestActive()
end

function frame.ToggleTestBars()
	if not TestBarsActive() then
		frame:Show()
	end
	ns.bars.ToggleTest()
	SyncControls()
	C_Timer.After(101, function()
		if win and win:IsShown() then
			SyncControls()
		end
	end)
end

local function Pct(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end
local function Int(v) return tostring(math.floor(v + 0.5)) end

local CHANNELS = { "SAY", "INSTANCE_CHAT", "RAID", "PARTY", "NONE" }
local CHANNEL_NAMES = { SAY = "Say", INSTANCE_CHAT = "Instance chat", RAID = "Raid", PARTY = "Party", NONE = "Nothing" }

function frame.ConfirmClearHistory(key, label)
	StaticPopupDialogs.CAPSTONE_CLEAR_HISTORY = {
		text = "Clear all recorded %s matches and the rep-per-win average?",
		button1 = YES,
		button2 = NO,
		OnAccept = function(self)
			ns.rep.ClearHistory(self.data)
			if frame.RefreshHistory then frame.RefreshHistory() end
		end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
	}
	local dialog = StaticPopup_Show("CAPSTONE_CLEAR_HISTORY", label)
	if dialog then
		dialog.data = key
	end
end

local function BuildGeneral(p)
	local X = PAD
	SectionHeader(p, "Overlay", X, -4)
	ProfileCheck(p, "Show the overlay", "hidden", X, -24, true)
	ProfileCheck(p, "Lock the frame", "lock", X + COLW, -24)
	ProfileCheck(p, "Hide in combat", "hideInCombat", X + COLW * 2, -24)
	ProfileCheck(p, "Show minimap button", "minimapHide", X, -50, true)

	SectionHeader(p, "Where to show it", X, -88)
	Radios(p, "showWhere", { { "all", "Everywhere" }, { "bg", "Battlegrounds and queues" }, { "av", "Only in Alterac Valley" } }, X, -108)

	SectionHeader(p, "Window", X, -142)
	Slider(p, "Background opacity", X, -162, SW, 0, 1, 0.05,
		function() return db.profile.backgroundColor[4] or 0.75 end,
		function(v)
			local c = db.profile.backgroundColor
			db.profile.backgroundColor = { c[1], c[2], c[3], v }
		end,
		Pct)
	ProfileSlider(p, "Scale", "scale", X + SGAP, -162, 0.5, 2, 0.05, Pct)

	SectionHeader(p, "Profile", X, -216)
	local test = Button(p, "Show test bars", 130, function()
		frame.ToggleTestBars()
	end)
	test:SetPoint("TOPLEFT", X, -236)
	test.Sync = function()
		test:SetText(TestBarsActive() and "Hide test bars" or "Show test bars")
	end
	controls[#controls + 1] = test
	local reset = Button(p, "Reset to defaults", 140, function()
		db:ResetProfile()
		SyncControls()
	end, true)
	reset:SetPoint("LEFT", test, "RIGHT", 8, 0)

	Note(p, "Chat: /capstone opens this window. /capstone hide, show, lock, test and hist work too. A hidden overlay keeps recording matches. Minimap button: left-click opens this window, right-click shows or hides the overlay, drag to move it.", X, -274)
end

local function BuildBars(p)
	local X = PAD
	SectionHeader(p, "Layout", X, -4)
	ProfileCheck(p, "Grow bars upwards", "growUp", X, -24)
	ProfileCheck(p, "Fill instead of draining", "fill", X + COLW, -24)
	ProfileCheck(p, "Show bar icons", "icon", X + COLW * 2, -24)
	ProfileCheck(p, "Show time left", "timeText", X, -50)
	ProfileCheck(p, "Show bar text", "text", X + COLW, -50)
	ProfileCheck(p, "Detached icon", "detachedIcon", X + COLW * 2, -50)

	SectionHeader(p, "Size", X, -86)
	ProfileSlider(p, "Width", "width", X, -106, frame.minBarWidth, frame.maxBarWidth, 5, Int)
	ProfileSlider(p, "Height", "height", X + SGAP, -106, frame.minBarHeight, 40, 1, Int)
	ProfileSlider(p, "Spacing", "spacing", X + SGAP * 2, -106, 0, 10, 1, function(v) return v <= 0 and "None" or Int(v) end)
	ProfileSlider(p, "Font size", "fontSize", X + SGAP * 3, -106, 6, 24, 1, Int)
	ProfileSlider(p, "Decimals below", "timeDecimals", X, -148, 0, 60, 1, function(v) return v <= 0 and "Off" or (Int(v) .. "s") end)

	SectionHeader(p, "Font outline", X, -190)
	Radios(p, "outline", { { "NONE", "None" }, { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" } }, X, -210)

	SectionHeader(p, "Look", X, -244)
	Cycle(p, "Texture", X, -264, 200,
		function() return LSM:List("statusbar") end,
		function() return db.profile.barTexture end,
		function(v) db.profile.barTexture = v end)
	Cycle(p, "Font", X + COLW, -264, 200,
		function() return LSM:List("font") end,
		function() return db.profile.font end,
		function(v) db.profile.font = v end)
	Cycle(p, "Border", X + COLW * 2, -264, 200,
		function()
			local list = { "None" }
			for _, v in ipairs(LSM:List("border")) do
				if v ~= "None" then list[#list + 1] = v end
			end
			return list
		end,
		function() return db.profile.borderName end,
		function(v)
			db.profile.borderName = v
			if v == "Capstone Thin" then
				db.profile.borderSize = 1
				db.profile.borderColor = { 1, 1, 1, 0.08 }
			elseif v ~= "None" and db.profile.borderSize < 8 then
				db.profile.borderSize = 12
				db.profile.borderColor = { 1, 1, 1, 1 }
			end
		end)

	SectionHeader(p, "Colors", X, -318)
	Swatch(p, "Alliance", "colorAlliance", X, -340)
	Swatch(p, "Horde", "colorHorde", X + 140, -340)
	Swatch(p, "Queue", "colorQueue", X + 280, -340)
	Swatch(p, "Other", "colorOther", X + 420, -340)
	Swatch(p, "Text", "colorText", X + 560, -340)
	Note(p, "Left-click a look button for the next choice, right-click for the previous one.", X, -372)
end

local function BuildReputation(p)
	local X = PAD
	local rep = ns.rep
	local fac = rep.PlayerFaction()
	SectionHeader(p, "Track", X, -4)
	for i, t in ipairs(rep.TRACKS) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		ProfileCheck(p, t.label .. " (" .. t.names[fac] .. ")", t.option, X + col * COLW * 1.5, -24 - row * 26)
	end

	SectionHeader(p, "Display", X, -88)
	ProfileCheck(p, "Show the reputation header", "repHeader", X, -108)
	ProfileCheck(p, "Show the progress line", "repProgress", X + COLW, -108)
	ProfileCheck(p, "Show the averages line", "repAverages", X + COLW * 2, -108)
	ProfileCheck(p, "Print a match summary", "repChat", X, -134)

	SectionHeader(p, "Once Exalted", X, -170)
	Radios(p, "repExalted", { { "hideBg", "Hide in its battleground" }, { "show", "Always show" }, { "hide", "Always hide" } }, X, -190)

	SectionHeader(p, "Tracking", X, -224)
	ProfileSlider(p, "Average over last", "repAvgCount", X, -244, 5, 50, 1, function(v) return Int(v) .. " matches" end)
	ProfileSlider(p, "Starting rep per win", "repStartAvg", X + SGAP, -244, 0, 1000, 5, function(v) return v <= 0 and "Off" or ("+" .. Int(v)) end)
	local open = Button(p, "Open match history", 150, function()
		frame.ToggleHistory("av")
	end)
	open:SetPoint("TOPLEFT", X + SGAP * 2 + 10, -256)

	Note(p, "A battleground shows in the header only while its track is on, both in the world and inside the match. Matches are recorded either way. Warsong Gulch and Arathi Basin start off. Starting rep per win is used until the first win is recorded. Clear a history from the match history window.", X, -296)
end

local function BuildBattlegrounds(p)
	local X = PAD
	SectionHeader(p, "Timers", X, -4)
	ProfileCheck(p, "Alterac Valley", "modAV", X, -24)
	ProfileCheck(p, "Arathi Basin", "modAB", X + COLW, -24)
	ProfileCheck(p, "Warsong Gulch", "modWSG", X + COLW * 2, -24)
	ProfileCheck(p, "Darkspear Islands", "modDI", X, -50)

	SectionHeader(p, "Queue", X, -86)
	ProfileCheck(p, "Queue wait bars", "queueBars", X, -106)
	ProfileCheck(p, "Invite countdown", "inviteBars", X + COLW, -106)
	ProfileCheck(p, "Battle begins timer", "beginsBar", X + COLW * 2, -106)
	ProfileCheck(p, "Loud queue pop sound", "useMasterForQueue", X, -132)

	SectionHeader(p, "Clicking a bar posts its timer", X, -168)
	local mods = { { "barOnShift", "Shift-click" }, { "barOnControl", "Ctrl-click" }, { "barOnAlt", "Alt-click" } }
	for i, m in ipairs(mods) do
		Cycle(p, m[2], X + COLW * (i - 1), -188, 200,
			function() return CHANNELS end,
			function() return db.profile[m[1]] end,
			function(v) db.profile[m[1]] = v end,
			function(v) return CHANNEL_NAMES[v] or v end)
	end

	Note(p, "Changes to the timer switches apply from the next battleground you enter.", X, -240)
end

local function BuildAlterac(p)
	local X = PAD
	SectionHeader(p, "Alterac Valley", X, -4)
	ProfileCheck(p, "Tower and graveyard timers", "avCapture", X, -24)
	ProfileCheck(p, "NPC buff stack timer", "avBuffs", X + COLW, -24)
	ProfileCheck(p, "Hand in quest items", "autoTurnIn", X + COLW * 2, -24)
	Note(p, "Changes apply from the next Alterac Valley you enter.", X, -60)
end

local PAGES = {
	{ "general", "General", BuildGeneral },
	{ "bars", "Bars", BuildBars },
	{ "rep", "Reputation", BuildReputation },
	{ "bg", "Battlegrounds", BuildBattlegrounds },
	{ "av", "Alterac Valley", BuildAlterac },
}

local function ShowPage(key)
	currentPage = key
	for k, page in pairs(pages) do
		page:SetShown(k == key)
	end
	for k, b in pairs(tabButtons) do
		if k == key then
			b:LockHighlight()
		else
			b:UnlockHighlight()
		end
	end
end

local function Build()
	local ok, f = pcall(CreateFrame, "Frame", "CapstoneOptionsFrame", UIParent, "BackdropTemplate")
	if not ok or not f then
		f = CreateFrame("Frame", "CapstoneOptionsFrame", UIParent)
	end
	f:SetSize(WIN_W, WIN_H)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	Backdrop(f, 14, 0, 0, 0, 0.85, 0.85, 0.85, 0.85, 1)
	tinsert(UISpecialFrames, "CapstoneOptionsFrame")

	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", PAD, -12)
	title:SetText("Capstone")
	title:SetTextColor(1, 0.82, 0)

	local okC, close = pcall(CreateFrame, "Button", nil, f, "UIPanelCloseButton")
	if okC and close then
		close:SetPoint("TOPRIGHT", -3, -3)
		close:SetScript("OnClick", function() f:Hide() end)
	end

	local x = PAD
	for _, def in ipairs(PAGES) do
		local b = Button(f, def[2], 120, function() ShowPage(def[1]) end)
		b:SetPoint("TOPLEFT", x, -38)
		tabButtons[def[1]] = b
		x = x + 124
	end

	local okI, inset = pcall(CreateFrame, "Frame", nil, f, "BackdropTemplate")
	if not okI or not inset then
		inset = CreateFrame("Frame", nil, f)
	end
	inset:SetPoint("TOPLEFT", PAD - 6, -66)
	inset:SetPoint("BOTTOMRIGHT", -PAD + 6, PAD - 6)
	Backdrop(inset, 12, 0, 0, 0, 0.35, 0.6, 0.6, 0.6, 1)

	for _, def in ipairs(PAGES) do
		local page = CreateFrame("Frame", nil, inset)
		page:SetPoint("TOPLEFT", 0, -10)
		page:SetPoint("BOTTOMRIGHT")
		def[3](page)
		page:Hide()
		pages[def[1]] = page
	end

	f:SetScript("OnShow", SyncControls)
	f:Hide()
	win = f
	ShowPage(currentPage)
end

function frame.OpenOptions()
	if not win then
		Build()
	end
	if win:IsShown() then
		win:Hide()
	else
		win:Show()
		SyncControls()
	end
end

function frame.RefreshOptions()
	if win and win:IsShown() then
		SyncControls()
	end
end

local function TrackArg(word)
	word = (word or ""):lower()
	if word == "av" or word == "alterac" then
		return "av"
	elseif word == "di" or word == "darkspear" or word == "ds" then
		return "di"
	elseif word == "wsg" or word == "warsong" then
		return "wsg"
	elseif word == "ab" or word == "arathi" then
		return "ab"
	end
end

SLASH_CAPSTONE1 = "/capstone"
SLASH_CAPSTONE2 = "/cstone"
SlashCmdList.CAPSTONE = function(msg)
	msg = (msg or ""):lower()
	local cmd, a, b = msg:match("^(%S*)%s*(%S*)%s*(%S*)")
	local rep = ns.rep
	if cmd == "" or cmd == "options" or cmd == "config" then
		frame.OpenOptions()
	elseif cmd == "hide" then
		db.profile.hidden = true
		Apply()
	elseif cmd == "show" then
		db.profile.hidden = false
		Apply()
	elseif cmd == "lock" or cmd == "unlock" then
		db.profile.lock = cmd == "lock"
		Apply()
		rep.Print(db.profile.lock and "frame locked." or "frame unlocked, drag the gold bar to move it.")
	elseif cmd == "test" then
		frame.ToggleTestBars()
	elseif cmd == "minimap" then
		db.profile.minimapHide = not db.profile.minimapHide
		Apply()
	elseif cmd == "hist" or cmd == "history" then
		frame.ToggleHistory(TrackArg(a))
	elseif cmd == "avg" or cmd == "add" then
		local key, n = TrackArg(a), tonumber(b)
		if not key or not n or n <= 0 then
			rep.Print("usage: /capstone " .. cmd .. " av|di|wsg|ab <rep>")
		elseif cmd == "avg" then
			rep.SetManualAverage(key, n)
			rep.Print("starting average for " .. rep.TRACK_BY_KEY[key].label .. " set to +" .. rep.Comma(n) .. ".")
		else
			rep.AddWin(key, n)
			rep.Print("win of +" .. rep.Comma(n) .. " added to " .. rep.TRACK_BY_KEY[key].label .. ".")
		end
	else
		rep.Print("commands:")
		print("  /capstone - open the options")
		print("  /capstone hide | show | lock | unlock | test | minimap")
		print("  /capstone hist [av|di|wsg|ab] - match history")
		print("  /capstone avg av|di|wsg|ab <rep> - set a starting rep-per-win average")
		print("  /capstone add av|di|wsg|ab <rep> - add a win by hand")
	end
end

function Capstone_OnCompartmentClick()
	frame.OpenOptions()
end
