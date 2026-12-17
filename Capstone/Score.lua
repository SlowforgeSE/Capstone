local _, ns = ...
local bars = ns.bars

local SCORE_WIDGET = 7467
local ASSAULT_CAST = 10

local ZONES = {
	[529] = {
		option = "modAB",
		basesWidget = 1645,
		rates = { 10 / 12, 10 / 9, 10 / 6, 10 / 3, 30 },
		captureTime = 60,
		step = 10,
	},
	[2997] = {
		option = "modDI",
		basesWidget = 7860,
		rates = { 1, 1.5, 2, 25 },
		captureTime = 60,
		step = 1,
		flagJump = 65,
		flagRespawn = 23,
	},
}

local zone
local prevA, prevH
local pendingUpdate

local function Rate(n)
	if n <= 0 then
		return 0
	end
	return zone.rates[math.min(n, #zone.rates)]
end

local function Simulate(score, bases, pending, target, stopAt)
	local t, i = 0, 1
	while true do
		local rate = Rate(bases)
		local nextT = pending[i]
		local limit = stopAt
		if nextT and (not limit or nextT < limit) then
			limit = nextT
		end
		if rate > 0 then
			local reach = t + (target - score) / rate
			if not limit or reach <= limit then
				if stopAt and reach > stopAt then
					return score + rate * (stopAt - t), math.huge
				end
				return target, reach
			end
		end
		if not limit then
			return score, math.huge
		end
		score = score + rate * (limit - t)
		t = limit
		if stopAt and t >= stopAt then
			return score, math.huge
		end
		bases = math.min(#zone.rates, bases + 1)
		i = i + 1
	end
end

local function TimeToMax(side, max)
	local _, t = Simulate(side.score, side.bases, side.pending, max)
	return t
end

local function ScoreAt(side, max, at)
	local score, reached = Simulate(side.score, side.bases, side.pending, max, at)
	if reached <= at then
		return max
	end
	return math.min(max, score)
end

local function Wins(loser, winner, max, n, startIn)
	local total = #zone.rates
	local done = startIn + ASSAULT_CAST + zone.captureTime
	if TimeToMax(winner, max) <= done then
		return false
	end
	local restL = max - ScoreAt(loser, max, done)
	local restW = max - ScoreAt(winner, max, done)
	local rateL, rateW = Rate(n), Rate(total - n)
	if rateL <= 0 then
		return false
	end
	local timeL = restL / rateL
	local timeW = rateW > 0 and restW / rateW or math.huge
	return timeL < timeW
end

local function FactionIcon(faction)
	return faction == "Alliance" and 132486 or 132485
end

local function SetBar(key, text, duration, icon, color)
	local bar = bars.Get(key)
	local remaining = bars.Remaining(key)
	if bar and bar.text == text and bar.color == color and math.abs(remaining - duration) < 2 then
		return
	end
	bars.Start(key, text, duration, icon, color, { priority = 1 })
end

local function CountBases(icons)
	local n = 0
	for _, icon in ipairs(icons or {}) do
		if icon.iconState == 2 then
			n = n + 1
		end
	end
	return n
end

local function Read()
	local W = C_UIWidgetManager
	local score = W.GetDoubleStatusBarWidgetVisualizationInfo and W.GetDoubleStatusBarWidgetVisualizationInfo(SCORE_WIDGET)
	local row = W.GetDoubleStateIconRowVisualizationInfo and W.GetDoubleStateIconRowVisualizationInfo(zone.basesWidget)
	if not score or not score.leftBarMax or score.leftBarMax == 0 then
		return nil
	end
	local basesA, basesH = 0, 0
	if row and row.shownState == 1 then
		basesA, basesH = CountBases(row.leftIcons), CountBases(row.rightIcons)
	end
	return score.leftBarValue, score.rightBarValue, score.leftBarMax, basesA, basesH
end

local function Clear()
	bars.Stop("score:final")
	bars.Stop("score:need")
end

local function Update()
	pendingUpdate = nil
	if not zone then
		return
	end
	local scoreA, scoreH, max, basesA, basesH = Read()
	if not scoreA then
		return
	end
	if zone.flagJump and prevA and prevH and scoreA < max and scoreH < max then
		if scoreA - prevA > zone.flagJump or scoreH - prevH > zone.flagJump then
			bars.Start("flag", "Flag respawns", zone.flagRespawn, bars.PoiIcon(45), "colorOther")
		end
	end
	prevA, prevH = scoreA, scoreH
	if scoreA >= max or scoreH >= max then
		Clear()
		return
	end
	local alliance = { faction = "Alliance", score = scoreA, bases = basesA, pending = ns.PendingCaptures("colorAlliance") }
	local horde = { faction = "Horde", score = scoreH, bases = basesH, pending = ns.PendingCaptures("colorHorde") }
	local timeA, timeH = TimeToMax(alliance, max), TimeToMax(horde, max)
	if timeA == math.huge and timeH == math.huge then
		Clear()
		return
	end
	local winner, loser = alliance, horde
	if timeH < timeA then
		winner, loser = horde, alliance
	end
	local endsIn = math.min(timeA, timeH)
	local loserFinal = math.floor(ScoreAt(loser, max, endsIn) / zone.step) * zone.step
	loserFinal = math.min(loserFinal, max - zone.step)
	local finalA = winner == alliance and max or loserFinal
	local finalH = winner == horde and max or loserFinal
	SetBar("score:final", string.format("Final: %d - %d", finalA, finalH), endsIn, FactionIcon(winner.faction), ns.FactionColor(winner.faction))

	local need
	for n = 1, #zone.rates do
		if Wins(loser, winner, max, n, 0) then
			need = n
			break
		end
	end
	if not need then
		bars.Stop("score:need")
		return
	end
	local lo, hi = 0, endsIn
	for _ = 1, 24 do
		local mid = (lo + hi) / 2
		if Wins(loser, winner, max, need, mid) then
			lo = mid
		else
			hi = mid
		end
	end
	if lo < 1 then
		bars.Stop("score:need")
		return
	end
	local who = loser.faction == ns.PlayerFaction() and "You need" or "Enemy needs"
	local text = string.format("%s %d %s", who, need, need == 1 and "base" or "bases")
	SetBar("score:need", text, lo, FactionIcon(loser.faction), ns.FactionColor(loser.faction))
end

local function Schedule(delay)
	if pendingUpdate then
		return
	end
	pendingUpdate = true
	C_Timer.After(delay, Update)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, info)
	if zone and info and (info.widgetID == SCORE_WIDGET or info.widgetID == zone.basesWidget) then
		Schedule(0.2)
	end
end)

ns.OnCaptureChange(function()
	if zone then
		Schedule(0.5)
	end
end)

for mapID, z in pairs(ZONES) do
	ns.OnZone({ [mapID] = true }, z.option, function()
		zone = z
		prevA, prevH = nil, nil
		pendingUpdate = nil
		events:RegisterEvent("UPDATE_UI_WIDGET")
		Schedule(1)
	end, function()
		events:UnregisterEvent("UPDATE_UI_WIDGET")
		zone = nil
		prevA, prevH = nil, nil
	end)
end
