local _, ns = ...
local frame = CapstoneFrame

local GOOD = "|cff5ee08a"
local DIM = "|cff7a7f87"
local ROW_H = 18
local PAD = 14
local COLS = { { "Date", 110, "LEFT" }, { "Result", 70, "LEFT" }, { "Length", 70, "RIGHT" }, { "Rep", 80, "RIGHT" }, { "Honor", 80, "RIGHT" }, { "Rep/h", 80, "RIGHT" } }

local win, content, rows, tabs, stats = nil, nil, {}, {}, {}
local current = "av"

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

local function GetRow(i)
	if rows[i] then
		return rows[i]
	end
	local row = CreateFrame("Frame", nil, content)
	row:SetHeight(ROW_H)
	row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * ROW_H)
	row:SetPoint("RIGHT", content, "RIGHT")
	local stripe = row:CreateTexture(nil, "BACKGROUND")
	stripe:SetAllPoints()
	stripe:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
	local r, x = { row = row }, 6
	for c, col in ipairs(COLS) do
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("LEFT", row, "LEFT", x, 0)
		fs:SetWidth(col[2] - 8)
		fs:SetJustifyH(col[3])
		fs:SetWordWrap(false)
		r[c] = fs
		x = x + col[2]
	end
	rows[i] = r
	return r
end

local function Refresh()
	if not win or not win:IsShown() or not ns.rep then
		return
	end
	local rep = ns.rep
	local data = rep.TrackData(current)
	if not data then
		return
	end
	for key, tab in pairs(tabs) do
		if key == current then
			tab:LockHighlight()
		else
			tab:UnlockHighlight()
		end
	end
	local s = rep.HistoryStats(current)
	stats[1]:SetText(string.format("%d – %d", s.won, s.lost))
	stats[2]:SetText(s.n > 0 and rep.FormatTime(s.time / s.n) or "–")
	stats[3]:SetText(s.repPerHour and (GOOD .. rep.Comma(s.repPerHour) .. "|r") or "–")
	stats[4]:SetText(s.n > 0 and ("+" .. rep.Comma(s.honor / s.n)) or "–")

	local h = data.history
	local n = #h
	for i = 1, math.max(n, #rows) do
		local r = GetRow(i)
		local m = h[n - i + 1]
		if m then
			r[1]:SetText(date("%m/%d %H:%M", m.date or 0))
			r[2]:SetText(rep.ResultText(m.won))
			r[3]:SetText(rep.FormatTime(m.duration))
			r[4]:SetText(GOOD .. "+" .. rep.Comma(math.max(m.rep or 0, 0)) .. "|r")
			r[5]:SetText(DIM .. "+" .. rep.Comma(m.honor or 0) .. "|r")
			local perHour = (m.duration and m.duration > 0) and (math.max(m.rep or 0, 0) / m.duration * 3600) or nil
			r[6]:SetText(perHour and rep.Comma(perHour) or "–")
			r.row:Show()
		else
			r.row:Hide()
		end
	end
	content:SetHeight(math.max(n * ROW_H, 1))
	win.empty:SetShown(n == 0)
end

local function Build()
	local width = PAD * 2 + 30
	for _, col in ipairs(COLS) do
		width = width + col[2]
	end
	local ok, f = pcall(CreateFrame, "Frame", "CapstoneHistoryFrame", UIParent, "BackdropTemplate")
	if not ok or not f then
		f = CreateFrame("Frame", "CapstoneHistoryFrame", UIParent)
	end
	f:SetSize(width, 440)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	Backdrop(f, 14, 0.04, 0.04, 0.05, 0.97, 0.85, 0.85, 0.85, 1)
	tinsert(UISpecialFrames, "CapstoneHistoryFrame")

	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", PAD, -12)
	title:SetText("Match history")
	title:SetTextColor(1, 0.82, 0)

	local okC, close = pcall(CreateFrame, "Button", nil, f, "UIPanelCloseButton")
	if okC and close then
		close:SetPoint("TOPRIGHT", -3, -3)
		close:SetScript("OnClick", function() f:Hide() end)
	end

	local x = PAD
	for _, t in ipairs(ns.rep.TRACKS) do
		local okB, b = pcall(CreateFrame, "Button", nil, f, "UIPanelButtonTemplate")
		if not okB or not b then
			b = CreateFrame("Button", nil, f)
		end
		b:SetSize(118, 22)
		b:SetPoint("TOPLEFT", x, -38)
		b:SetText(t.label)
		b:SetScript("OnClick", function()
			current = t.key
			Refresh()
		end)
		tabs[t.key] = b
		x = x + 122
	end

	local labels = { "Record", "Avg length", "Rep per hour", "Avg honor" }
	local sw = (width - PAD * 2) / 4
	for i, text in ipairs(labels) do
		local l = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		l:SetPoint("TOPLEFT", PAD + (i - 1) * sw, -72)
		l:SetText(text)
		l:SetTextColor(0.85, 0.85, 0.85)
		local v = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
		v:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -3)
		stats[i] = v
	end

	local okI, inset = pcall(CreateFrame, "Frame", nil, f, "BackdropTemplate")
	if not okI or not inset then
		inset = CreateFrame("Frame", nil, f)
	end
	inset:SetPoint("TOPLEFT", PAD - 4, -118)
	inset:SetPoint("BOTTOMRIGHT", -PAD + 4, PAD + 28)

	local okR, clear = pcall(CreateFrame, "Button", nil, f, "UIPanelButtonTemplate")
	if not okR or not clear then
		clear = CreateFrame("Button", nil, f)
	end
	clear:SetSize(150, 22)
	clear:SetPoint("BOTTOMRIGHT", -PAD, 10)
	clear:SetText("Clear this history")
	clear:SetScript("OnClick", function()
		local t = ns.rep.TRACK_BY_KEY[current]
		if t and frame.ConfirmClearHistory then
			frame.ConfirmClearHistory(current, t.label)
		end
	end)
	Backdrop(inset, 12, 0, 0, 0, 0.35, 0.6, 0.6, 0.6, 1)

	local cx = 10
	for _, col in ipairs(COLS) do
		local h = inset:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		h:SetPoint("TOPLEFT", inset, "TOPLEFT", cx, -8)
		h:SetWidth(col[2] - 8)
		h:SetJustifyH(col[3])
		h:SetText(col[1])
		h:SetTextColor(0.85, 0.85, 0.85)
		cx = cx + col[2]
	end

	local okS, scroll = pcall(CreateFrame, "ScrollFrame", nil, inset, "UIPanelScrollFrameTemplate")
	if not okS or not scroll then
		scroll = CreateFrame("ScrollFrame", nil, inset)
		scroll:EnableMouseWheel(true)
		scroll:SetScript("OnMouseWheel", function(self, delta)
			local max = self:GetVerticalScrollRange()
			self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - delta * ROW_H * 3)))
		end)
	end
	scroll:SetPoint("TOPLEFT", inset, "TOPLEFT", 4, -24)
	scroll:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -26, 6)
	content = CreateFrame("Frame", nil, scroll)
	content:SetSize(width - PAD * 2 - 30, 1)
	scroll:SetScrollChild(content)

	f.empty = inset:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.empty:SetPoint("CENTER")
	f.empty:SetText("No matches recorded yet")

	f:SetScript("OnShow", Refresh)
	f:Hide()
	win = f
end

function frame.ToggleHistory(key)
	if not win then
		Build()
	end
	if key then
		current = key
	end
	if win:IsShown() and not key then
		win:Hide()
	else
		win:Show()
		win:Raise()
		Refresh()
	end
end

frame.RefreshHistory = Refresh
