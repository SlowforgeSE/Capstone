local _, ns = ...
local db = ns.db
local bars = ns.bars

local ICONS = {}
for mapID, icon in pairs({ [489] = 134420, [529] = 133282, [30] = 133308, [2997] = 237427 }) do
	local name = GetRealZoneText and GetRealZoneText(mapID)
	if name and name ~= "" then
		ICONS[name] = icon
	end
end

local lastStatus = {}
local hiddenTimers = {}

local function QueueIcon(name)
	return ICONS[name] or 134400
end

local function Elapsed(seconds)
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function UpdateQueue(i)
	local status, name = GetBattlefieldStatus(i)
	local qKey, iKey = "queue:" .. i, "invite:" .. i
	local was = lastStatus[i]
	lastStatus[i] = status
	if status == "queued" and name then
		bars.Stop(iKey)
		if not db.profile.queueBars then
			bars.Stop(qKey)
			return
		end
		local estimate = math.floor((GetBattlefieldEstimatedWaitTime(i) or 0) / 1000)
		local waited = math.floor((GetBattlefieldTimeWaited(i) or 0) / 1000)
		local left = estimate - waited
		local bar = bars.Get(qKey)
		if left > 1 then
			local remaining = bars.Remaining(qKey) or 0
			if not bar or bar.paused or bar.text ~= name or math.abs(remaining - left) > 10 then
				bars.Start(qKey, name, left, QueueIcon(name), "colorQueue", { group = "queue", priority = 2, maxTime = estimate, pauseWhenDone = true, doneText = "soon" })
			end
		elseif not bar or not bar.paused or bar.text ~= name then
			bars.Start(qKey, name, 0, QueueIcon(name), "colorQueue", { group = "queue", priority = 2, paused = true, pausedText = Elapsed(waited) })
		else
			bar.pausedText = Elapsed(waited)
		end
	elseif status == "confirm" and name then
		bars.Stop(qKey)
		if db.profile.inviteBars then
			local expires = GetBattlefieldPortExpiration(i)
			if expires and expires > 0 and not bars.Get(iKey) then
				bars.Start(iKey, name, expires, 132327, "colorOther", { group = "queue", priority = 2 })
			end
		end
		if was ~= "confirm" then
			if db.profile.useMasterForQueue then
				PlaySound(8459, "Master")
			end
			if FlashClientIcon then
				FlashClientIcon()
			end
		end
	else
		bars.Stop(qKey)
		bars.Stop(iKey)
	end
end

local function UpdateAll()
	local max = GetMaxBattlefieldID and GetMaxBattlefieldID() or 3
	for i = 1, max do
		UpdateQueue(i)
	end
end

local function OnStartTimer(timerType, seconds, total)
	if timerType ~= 0 or not db.profile.beginsBar then
		return
	end
	if TimerTracker and TimerTracker.timerList then
		for _, t in ipairs(TimerTracker.timerList) do
			if t.type == 0 and t.bar then
				t.bar:Hide()
				hiddenTimers[t.bar] = true
			end
		end
	end
	if not seconds or seconds <= 0 then
		bars.Stop("begins")
		return
	end
	local remaining = bars.Remaining("begins")
	if not remaining or seconds >= 45 or math.abs(seconds - remaining) > 1 then
		bars.Start("begins", "Battle begins", seconds, 618859, "colorOther", { group = "begins", priority = 3, maxTime = total })
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("UPDATE_BATTLEFIELD_STATUS")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("START_TIMER")
events:SetScript("OnEvent", function(_, event, ...)
	if event == "START_TIMER" then
		OnStartTimer(...)
	elseif event == "PLAYER_ENTERING_WORLD" then
		for bar in pairs(hiddenTimers) do
			bar:Show()
		end
		hiddenTimers = {}
		bars.Stop("begins")
		UpdateAll()
	else
		UpdateAll()
	end
end)

C_Timer.NewTicker(5, function()
	for i, status in pairs(lastStatus) do
		if status == "queued" then
			UpdateQueue(i)
		end
	end
end)
