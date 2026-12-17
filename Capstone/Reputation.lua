local addonName, ns = ...
local frame = CapstoneFrame
local db = frame.db

local EXALTED = 42000
local MAX_HISTORY = 50
local MAX_WINS = 50
local WINNER_INDEX = { Horde = 0, Alliance = 1 }
local HONOR_CURRENCY_IDS = { 1792, 1901 }

local GOLD = "|cffffd100"
local GOOD = "|cff5ee08a"
local WARN = "|cfff2c94c"
local BAD = "|cffff6b6b"
local DIM = "|cff7a7f87"

local TRACKS = {
	{
		key = "av", option = "trackAv", label = "Alterac Valley", short = "AV",
		maps = { [30] = true, [2197] = true },
		factions = { Horde = 729, Alliance = 730 },
		names = { Horde = "Frostwolf Clan", Alliance = "Stormpike Guard" },
	},
	{
		key = "di", option = "trackDi", label = "Darkspear Islands", short = "Darkspear",
		maps = { [2997] = true },
		factions = { Horde = 2798, Alliance = 2799 },
		names = { Horde = "Darkspear Raiders", Alliance = "Theramore Expeditionary Force" },
	},
	{
		key = "wsg", option = "trackWsg", label = "Warsong Gulch", short = "WSG",
		maps = { [489] = true, [2106] = true },
		factions = { Horde = 889, Alliance = 890 },
		names = { Horde = "Warsong Outriders", Alliance = "Silverwing Sentinels" },
	},
	{
		key = "ab", option = "trackAb", label = "Arathi Basin", short = "AB",
		maps = { [529] = true, [2107] = true, [1681] = true, [2177] = true },
		factions = { Horde = 510, Alliance = 509 },
		names = { Horde = "The Defilers", Alliance = "League of Arathor" },
	},
}
local TRACK_BY_KEY = {}
for _, t in ipairs(TRACKS) do
	TRACK_BY_KEY[t.key] = t
end

local chardb
local header, rows, lines = nil, {}, {}

local IsSecret = issecretvalue or function() return false end

local function Clean(v)
	if v ~= nil and IsSecret(v) then
		return nil
	end
	return v
end

local function SafeCall(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, a, b, c, d, e, f, g, h, i, j, k, l = pcall(fn, ...)
	if ok then
		return Clean(a), Clean(b), Clean(c), Clean(d), Clean(e), Clean(f),
			Clean(g), Clean(h), Clean(i), Clean(j), Clean(k), Clean(l)
	end
	return nil
end

local function Field(t, key)
	if type(t) ~= "table" then
		return nil
	end
	local ok, v = pcall(function() return t[key] end)
	if not ok then
		return nil
	end
	return Clean(v)
end

local function Print(msg)
	print(GOLD .. "Capstone:|r " .. msg)
end

local function Comma(n)
	local s = tostring(math.floor((n or 0) + 0.5))
	local neg = s:sub(1, 1) == "-"
	if neg then
		s = s:sub(2)
	end
	s = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (neg and "-" or "") .. s
end

local function FormatTime(sec)
	if not sec or sec < 0 then
		return "?"
	end
	sec = math.floor(sec + 0.5)
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

local function PlayerFaction()
	local f = UnitFactionGroup("player")
	return WINNER_INDEX[f] and f or "Horde"
end

local function InBattleground()
	local inInstance, instanceType = IsInInstance()
	return inInstance and instanceType == "pvp"
end

local function CurrentMapID()
	local _, _, _, _, _, _, _, mapID = GetInstanceInfo()
	return mapID
end

local function TrackForMap(mapID)
	for _, t in ipairs(TRACKS) do
		if t.maps[mapID] then
			return t
		end
	end
end

local function TrackData(key)
	chardb.tracks[key] = chardb.tracks[key] or { wins = {}, history = {} }
	local d = chardb.tracks[key]
	d.wins = d.wins or {}
	d.history = d.history or {}
	return d
end

local function FactionData(id)
	if C_Reputation and C_Reputation.GetFactionDataByID then
		local d = SafeCall(C_Reputation.GetFactionDataByID, id)
		local standing = Field(d, "currentStanding")
		if standing then
			return standing, Field(d, "name"), Field(d, "reaction"),
				Field(d, "currentReactionThreshold"), Field(d, "nextReactionThreshold")
		end
	end
	if GetFactionInfoByID then
		local name, _, standingID, barMin, barMax, value = SafeCall(GetFactionInfoByID, id)
		if name and value then
			return value, name, standingID, barMin, barMax
		end
	end
end

local function GetRep(t)
	local value = FactionData(t.factions[PlayerFaction()])
	return value
end

local function Average(t)
	local wins = TrackData(t.key).wins
	local count = math.min(#wins, db.profile.repAvgCount or 30)
	if count == 0 then
		local manual = TrackData(t.key).manualAvg
		if manual and manual > 0 then
			return manual, 0
		end
		local start = db.profile.repStartAvg or 0
		if start > 0 then
			return start, 0
		end
		return nil, 0
	end
	local total = 0
	for i = #wins - count + 1, #wins do
		total = total + wins[i]
	end
	return total / count, count
end

local function LossAverage(t)
	local history = TrackData(t.key).history
	local limit = db.profile.repAvgCount or 30
	local total, count = 0, 0
	for i = #history, 1, -1 do
		local m = history[i]
		if m.won == false and type(m.rep) == "number" then
			total = total + math.max(m.rep, 0)
			count = count + 1
			if count >= limit then
				break
			end
		end
	end
	if count == 0 then
		return nil, 0
	end
	return total / count, count
end

local function HistoryStats(key)
	local n, time, rep, honor, won, lost = 0, 0, 0, 0, 0, 0
	for _, m in ipairs(TrackData(key).history) do
		if m.won then
			won = won + 1
		else
			lost = lost + 1
		end
		if m.duration and m.duration > 0 then
			n = n + 1
			time = time + m.duration
			rep = rep + math.max(m.rep or 0, 0)
			honor = honor + (m.honor or 0)
		end
	end
	return {
		n = n, time = time, rep = rep, honor = honor, won = won, lost = lost,
		repPerHour = (time > 0 and rep > 0) and (rep / time * 3600) or nil,
	}
end

local function TrackInfo(t)
	local fac = PlayerFaction()
	local value, name, reaction, low, high = FactionData(t.factions[fac])
	local info = { track = t, name = name or t.names[fac], value = value }
	if not value then
		return info
	end
	info.exalted = value >= EXALTED
	info.left = math.max(EXALTED - value, 0)
	info.standing = reaction and _G["FACTION_STANDING_LABEL" .. reaction] or nil
	if low and high and high > low then
		info.cur = value - low
		info.max = high - low
		info.pct = math.max(0, math.min(1, (value - low) / (high - low)))
	else
		info.pct = math.max(0, math.min(1, (value + 42000) / 84000))
	end
	info.avg, info.n = Average(t)
	if info.avg and info.avg > 0 then
		info.need = math.ceil(info.left / info.avg)
	end
	local stats = HistoryStats(t.key)
	info.lossAvg, info.lossN = LossAverage(t)
	local played = stats.won + stats.lost
	if played > 0 then
		info.winRate = stats.won / played
		local perMatch
		if info.lossN > 0 then
			perMatch = info.winRate * (info.avg or 0) + (1 - info.winRate) * info.lossAvg
			if not info.avg and info.winRate > 0 then
				perMatch = nil
			end
		end
		if perMatch and perMatch > 0 then
			info.matches = math.ceil(info.left / perMatch)
		end
	end
	info.stats = stats
	if stats.n >= 2 and stats.repPerHour then
		info.eta = info.left / stats.repPerHour * 3600
	end
	return info
end

local function GetMatchDuration()
	if C_PvP and C_PvP.GetActiveMatchDuration then
		local s = SafeCall(C_PvP.GetActiveMatchDuration)
		if s and s > 0 then
			return s
		end
	end
	if GetBattlefieldInstanceRunTime then
		local ms = SafeCall(GetBattlefieldInstanceRunTime)
		if ms and ms > 0 then
			return ms / 1000
		end
	end
	return nil
end

local function GetHonorTotal()
	if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
		for _, id in ipairs(HONOR_CURRENCY_IDS) do
			local info = SafeCall(C_CurrencyInfo.GetCurrencyInfo, id)
			local qty, name = Field(info, "quantity"), Field(info, "name")
			if qty and (name or "") ~= "" then
				return qty
			end
		end
	end
	if GetHonorCurrency then
		local h = SafeCall(GetHonorCurrency)
		if h then
			return h
		end
	end
	if GetPVPSessionStats then
		local _, honor = SafeCall(GetPVPSessionStats)
		if honor then
			return honor
		end
	end
	return nil
end

local function SameName(a, b)
	a, b = Clean(a), Clean(b)
	if type(a) ~= "string" or type(b) ~= "string" then
		return false
	end
	return a == b or a:match("^[^-]+") == b
end

local function GetScoreboardHonor()
	local myName = UnitName("player")
	if C_PvP and C_PvP.GetScoreInfoByPlayerGuid then
		local info = SafeCall(C_PvP.GetScoreInfoByPlayerGuid, UnitGUID("player"))
		local honor = Field(info, "honorGained")
		if honor then
			return honor
		end
	end
	local n = GetNumBattlefieldScores and SafeCall(GetNumBattlefieldScores) or 0
	for i = 1, n do
		if C_PvP and C_PvP.GetScoreInfo then
			local info = SafeCall(C_PvP.GetScoreInfo, i)
			if SameName(Field(info, "name"), myName) then
				return Field(info, "honorGained")
			end
		elseif GetBattlefieldScore then
			local name, _, _, _, honorGained = SafeCall(GetBattlefieldScore, i)
			if SameName(name, myName) then
				return honorGained
			end
		end
	end
	return nil
end

local function MatchHonor(m)
	local fromBoard = m.boardHonor
	if fromBoard and fromBoard > 0 then
		return fromBoard
	end
	if m.honorStart then
		local now = GetHonorTotal()
		if now and now > m.honorStart then
			return now - m.honorStart
		end
	end
	return fromBoard or 0
end

local function RepHonorText(rep, honor)
	return string.format("%s+%s rep|r %s(+%s honor)|r", GOOD, Comma(math.max(rep or 0, 0)), DIM, Comma(honor or 0))
end

local function ResultText(won)
	return won and (GOOD .. "Win|r") or (BAD .. "Loss|r")
end

local function AddBorder(f, r, g, b, a)
	local function edge(p1, p2, w, h)
		local t = f:CreateTexture(nil, "BORDER")
		t:SetColorTexture(r, g, b, a)
		t:SetPoint(p1)
		t:SetPoint(p2)
		if w then
			t:SetWidth(w)
		else
			t:SetHeight(h)
		end
	end
	edge("TOPLEFT", "TOPRIGHT", nil, 1)
	edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
	edge("TOPLEFT", "BOTTOMLEFT", 1, nil)
	edge("TOPRIGHT", "BOTTOMRIGHT", 1, nil)
end

local function CreateHeader()
	header = CreateFrame("Frame", "CapstoneRepHeader", frame)
	header:SetSize(200, 20)
	header:SetFrameLevel(frame:GetFrameLevel() + 5)
	header.bg = header:CreateTexture(nil, "BACKGROUND")
	header.bg:SetAllPoints()
	AddBorder(header, 1, 1, 1, 0.08)
	header:Hide()
end

local function GetRow(i)
	if rows[i] then
		return rows[i]
	end
	local left = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	left:SetJustifyH("LEFT")
	left:SetWordWrap(false)
	local right = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	right:SetJustifyH("RIGHT")
	right:SetWordWrap(false)
	rows[i] = { left = left, right = right }
	return rows[i]
end

local function GetLine(i)
	if lines[i] then
		return lines[i]
	end
	local track = header:CreateTexture(nil, "ARTWORK")
	track:SetColorTexture(1, 1, 1, 0.08)
	track:SetHeight(2)
	local fill = header:CreateTexture(nil, "ARTWORK", nil, 1)
	fill:SetColorTexture(0.85, 0.85, 0.85, 0.9)
	fill:SetHeight(2)
	fill:SetPoint("TOPLEFT", track, "TOPLEFT")
	lines[i] = { track = track, fill = fill }
	return lines[i]
end

local function NeedText(info)
	if not info.value then
		return DIM .. "no reputation yet|r"
	elseif info.exalted then
		return GOOD .. "Exalted!|r"
	elseif info.need and info.matches and info.matches ~= info.need then
		return info.need .. " wins · ~" .. info.matches .. " matches"
	elseif info.need then
		return info.need .. " wins to Exalted"
	elseif info.matches then
		return "~" .. info.matches .. " matches to Exalted"
	end
	return "? wins to Exalted"
end

local function ShowForExalted(info, inMatch)
	if not info.exalted then
		return true
	end
	local mode = db.profile.repExalted
	if mode == "hide" then
		return false
	elseif mode == "hideBg" then
		return not inMatch
	end
	return true
end

local function BuildMatchSpecs(specs, info)
	local t = info.track
	local d = TrackData(t.key)
	specs[#specs + 1] = { left = GOLD .. info.name .. "|r", right = NeedText(info), title = true }
	if not info.value then
		specs[#specs + 1] = { left = DIM .. "Win a match to get started|r" }
		return
	end
	if info.exalted then
		return
	end
	if db.profile.repProgress then
		specs[#specs + 1] = { line = info.pct }
	end
	local standing = info.standing and info.cur and string.format("%s %s / %s", info.standing, Comma(info.cur), Comma(info.max)) or ""
	specs[#specs + 1] = { left = standing, right = info.eta and (WARN .. "~" .. FormatTime(info.eta) .. " of play|r") or "" }
	local parts = {}
	if info.avg and info.n > 0 then
		parts[#parts + 1] = "+" .. Comma(info.avg) .. "/win"
	elseif info.avg then
		parts[#parts + 1] = "+" .. Comma(info.avg) .. "/win (start)"
	end
	if info.lossAvg then
		parts[#parts + 1] = "+" .. Comma(info.lossAvg) .. "/loss"
	end
	if info.winRate and info.lossN > 0 then
		parts[#parts + 1] = string.format("%d%% wins", math.floor(info.winRate * 100 + 0.5))
	end
	local avgText = #parts > 0 and table.concat(parts, " · ") or "play a match to start tracking"
	specs[#specs + 1] = { left = Comma(info.left) .. " rep left", right = DIM .. avgText .. "|r" }
	local m = chardb.match
	if m and m.track == t.key and InBattleground() then
		local dur = m.duration or GetMatchDuration() or (time() - (m.startTime or time()))
		local now = GetRep(t)
		local gained = (now and m.start) and (now - m.start) or 0
		specs[#specs + 1] = { left = "Current match " .. FormatTime(dur), right = RepHonorText(gained, MatchHonor(m)), sep = true }
	else
		local last = d.history[#d.history]
		if last then
			specs[#specs + 1] = { left = "Last: " .. ResultText(last.won) .. " · " .. FormatTime(last.duration), right = RepHonorText(last.rep, last.honor), sep = true }
		end
	end
	local s = info.stats
	if db.profile.repAverages and s.n >= 2 then
		specs[#specs + 1] = { left = DIM .. string.format("Avg %s per match · +%s rep · %s rep/h · +%s honor (%d)", FormatTime(s.time / s.n), Comma(s.rep / s.n), Comma(s.repPerHour or 0), Comma(s.honor / s.n), s.n) .. "|r" }
	end
end

local function BuildSpecs()
	local specs = {}
	if not db.profile.repHeader then
		return specs
	end
	if InBattleground() then
		local t = TrackForMap(CurrentMapID())
		if t and db.profile[t.option] then
			local info = TrackInfo(t)
			if ShowForExalted(info, true) then
				BuildMatchSpecs(specs, info)
			end
		end
		return specs
	end
	for _, t in ipairs(TRACKS) do
		if db.profile[t.option] then
			local info = TrackInfo(t)
			if ShowForExalted(info, false) then
				specs[#specs + 1] = { left = GOLD .. info.name .. "|r", right = NeedText(info), title = true }
				if db.profile.repProgress and info.value and not info.exalted then
					specs[#specs + 1] = { line = info.pct }
				end
			end
		end
	end
	return specs
end

local function Anchor()
	header:ClearAllPoints()
	local gap = db.profile.lock and 2 or 17
	if db.profile.growUp then
		header:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -gap)
	else
		header:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, gap)
	end
end

local PAD, ROW_GAP = 5, 3

local function Update()
	if not header or not chardb then
		return
	end
	local specs = BuildSpecs()
	for _, r in ipairs(rows) do
		r.left:Hide()
		r.right:Hide()
	end
	for _, l in ipairs(lines) do
		l.track:Hide()
		l.fill:Hide()
	end
	if #specs == 0 then
		header:Hide()
		return
	end
	header.bg:SetColorTexture(0, 0, 0, db.profile.backgroundColor and db.profile.backgroundColor[4] or 0.75)
	local width = db.profile.width
	local ri, li = 0, 0
	for _, spec in ipairs(specs) do
		if not spec.line then
			ri = ri + 1
			local r = GetRow(ri)
			r.left:SetFontObject(spec.title and "GameFontNormal" or "GameFontHighlightSmall")
			r.left:SetText(spec.left or "")
			r.right:SetText(spec.right or "")
			local need = r.left:GetStringWidth() + r.right:GetStringWidth() + PAD * 2 + 12
			if need > width then
				width = need
			end
		end
	end
	width = math.ceil(width)
	header:SetWidth(width)
	local y = -PAD
	ri, li = 0, 0
	for i, spec in ipairs(specs) do
		if spec.line then
			li = li + 1
			local l = GetLine(li)
			l.track:ClearAllPoints()
			l.track:SetPoint("TOPLEFT", header, "TOPLEFT", PAD, y - 1)
			l.track:SetPoint("TOPRIGHT", header, "TOPRIGHT", -PAD, y - 1)
			l.fill:SetWidth(math.max(1, (width - PAD * 2) * (spec.line or 0)))
			l.fill:SetShown((spec.line or 0) > 0)
			l.track:Show()
			y = y - 4 - ROW_GAP
		else
			ri = ri + 1
			local r = GetRow(ri)
			if spec.sep and i > 1 then
				y = y - 2
			end
			r.left:ClearAllPoints()
			r.left:SetPoint("TOPLEFT", header, "TOPLEFT", PAD, y)
			r.right:ClearAllPoints()
			r.right:SetPoint("TOPRIGHT", header, "TOPRIGHT", -PAD, y)
			r.left:Show()
			r.right:Show()
			y = y - math.max(r.left:GetStringHeight(), r.right:GetStringHeight(), 10) - ROW_GAP
		end
	end
	header:SetHeight(-y + PAD - ROW_GAP)
	Anchor()
	header:Show()
end

local function RefreshScore()
	local m = chardb.match
	if not m then
		return
	end
	local h = Clean(GetScoreboardHonor())
	if type(h) == "number" and h > (m.boardHonor or 0) then
		m.boardHonor = h
	end
end

local function CheckWinner(winner)
	local m = chardb.match
	if not m then
		return
	end
	winner = Clean(winner)
	if winner == nil and GetBattlefieldWinner then
		winner = SafeCall(GetBattlefieldWinner)
	end
	if winner ~= nil then
		m.won = (winner == WINNER_INDEX[PlayerFaction()])
		if not m.duration then
			m.duration = GetMatchDuration() or (time() - (m.startTime or time()))
		end
	end
	RefreshScore()
end

local function StartMatch()
	if chardb.match then
		return
	end
	local t = TrackForMap(CurrentMapID())
	if not t then
		return
	end
	chardb.match = {
		track = t.key,
		start = GetRep(t),
		honorStart = GetHonorTotal(),
		startTime = time(),
	}
	if RequestBattlefieldScoreData then
		SafeCall(RequestBattlefieldScoreData)
	end
end

local function FinishMatch()
	local m = chardb.match
	chardb.match = nil
	if not m or m.won == nil then
		return
	end
	local t = TRACK_BY_KEY[m.track]
	if not t then
		return
	end
	local d = TrackData(t.key)
	local honor = MatchHonor(m)
	local rep = GetRep(t)
	local gained = (rep and m.start) and (rep - m.start) or 0
	table.insert(d.history, { won = m.won, duration = m.duration, honor = honor, rep = gained, date = time() })
	while #d.history > MAX_HISTORY do
		table.remove(d.history, 1)
	end
	if m.won and gained > 0 then
		table.insert(d.wins, gained)
		while #d.wins > MAX_WINS do
			table.remove(d.wins, 1)
		end
	end
	if db.profile.repChat then
		Print(string.format("%s %s in %s: %s+%s reputation|r %s(+%s honor)|r",
			t.short, ResultText(m.won), FormatTime(m.duration), GOOD, Comma(math.max(gained, 0)), DIM, Comma(honor)))
	end
	if frame.RefreshHistory then
		frame.RefreshHistory()
	end
end

local function OnZoneChange()
	if InBattleground() then
		StartMatch()
	else
		FinishMatch()
	end
	Update()
end

local function MigrateAVRep()
	if type(AVRepDB) ~= "table" then
		return
	end
	local d = TrackData("av")
	if type(AVRepDB.wins) == "table" then
		for _, v in ipairs(AVRepDB.wins) do
			if type(v) == "number" then
				table.insert(d.wins, v)
			end
		end
	end
	if type(AVRepDB.history) == "table" then
		for _, m in ipairs(AVRepDB.history) do
			if type(m) == "table" then
				table.insert(d.history, { won = m.won, duration = m.duration, honor = m.honor, rep = m.rep, date = m.date })
			end
		end
	end
	if type(AVRepDB.manualAvg) == "number" then
		d.manualAvg = AVRepDB.manualAvg
	end
	chardb.migratedFromAVRep = true
end

local events = CreateFrame("Frame")
local function SafeRegister(ev)
	pcall(events.RegisterEvent, events, ev)
end

events:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_LOADED" then
		if ... ~= addonName then
			return
		end
		local fresh = type(CapstoneCharDB) ~= "table"
		CapstoneCharDB = fresh and {} or CapstoneCharDB
		chardb = CapstoneCharDB
		chardb.tracks = chardb.tracks or {}
		if fresh then
			MigrateAVRep()
		end
		for _, t in ipairs(TRACKS) do
			TrackData(t.key)
		end
		CreateHeader()
		events:UnregisterEvent("ADDON_LOADED")
		return
	end
	if not chardb then
		return
	end
	if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
		OnZoneChange()
	elseif event == "PVP_MATCH_COMPLETE" then
		CheckWinner((...))
		if RequestBattlefieldScoreData then
			SafeCall(RequestBattlefieldScoreData)
		end
		Update()
	elseif event == "UPDATE_BATTLEFIELD_SCORE" or event == "UPDATE_BATTLEFIELD_STATUS" then
		CheckWinner()
	else
		Update()
	end
end)

SafeRegister("ADDON_LOADED")
SafeRegister("PLAYER_ENTERING_WORLD")
SafeRegister("ZONE_CHANGED_NEW_AREA")
SafeRegister("UPDATE_FACTION")
SafeRegister("UPDATE_BATTLEFIELD_SCORE")
SafeRegister("UPDATE_BATTLEFIELD_STATUS")
SafeRegister("PVP_MATCH_COMPLETE")
SafeRegister("CURRENCY_DISPLAY_UPDATE")
SafeRegister("HONOR_XP_UPDATE")

C_Timer.NewTicker(15, function()
	if chardb and chardb.match and InBattleground() and RequestBattlefieldScoreData then
		SafeCall(RequestBattlefieldScoreData)
	end
end)

C_Timer.NewTicker(1, function()
	if chardb and chardb.match and header and header:IsVisible() then
		Update()
	end
end)

frame.UpdateReputation = Update

ns.rep = {
	TRACKS = TRACKS,
	TRACK_BY_KEY = TRACK_BY_KEY,
	TrackData = function(key) return chardb and TrackData(key) end,
	TrackInfo = TrackInfo,
	HistoryStats = HistoryStats,
	FormatTime = FormatTime,
	Comma = Comma,
	Print = Print,
	ResultText = ResultText,
	PlayerFaction = PlayerFaction,
	ClearHistory = function(key)
		local d = TrackData(key)
		wipe(d.wins)
		wipe(d.history)
		d.manualAvg = nil
		if chardb.match and chardb.match.track == key then
			chardb.match = nil
		end
		Update()
	end,
	SetManualAverage = function(key, n)
		TrackData(key).manualAvg = n
		Update()
	end,
	AddWin = function(key, n)
		local d = TrackData(key)
		table.insert(d.wins, n)
		while #d.wins > MAX_WINS do
			table.remove(d.wins, 1)
		end
		Update()
	end,
	Update = Update,
}
