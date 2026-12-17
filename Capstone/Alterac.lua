local _, ns = ...
local db = ns.db
local bars = ns.bars

local BUFF_TIME = 1200
local DESTROYED = {
	Horde = { [1352] = true, [1355] = true, [1380] = true, [1389] = true },
	Alliance = { [1362] = true, [1377] = true, [1405] = true, [1528] = true },
}
local BUFF_SPELL = { Horde = 1334174, Alliance = 1334175 }

local QUESTS = {
	[6781] = { 17422, 20 },
	[6741] = { 17422, 20 },
	[7385] = { 17306, 5 },
	[6801] = { 17306, 1 },
	[7386] = { 17423, 5 },
	[6881] = { 17423, 1 },
	[7026] = { 17643, 1 },
	[7002] = { 17642, 1 },
}

local faction
local buffStarted = false

local function Stacks()
	local uiMap = C_Map.GetBestMapForUnit("player")
	local ids = uiMap and C_AreaPoiInfo.GetAreaPOIForMap(uiMap)
	if not ids then
		return nil
	end
	local destroyed = 0
	for _, id in ipairs(ids) do
		if DESTROYED[faction][id] then
			destroyed = destroyed + 1
		end
	end
	return math.max(0, 4 - destroyed)
end

local function BuffText(stacks)
	return string.format("Enemy NPC buffs x%d", stacks)
end

local function StartBuff()
	if buffStarted or not db.profile.avBuffs then
		return
	end
	local state = C_PvP.GetActiveMatchState and C_PvP.GetActiveMatchState()
	if state ~= 3 then
		return
	end
	buffStarted = true
	local remaining = BUFF_TIME - (C_PvP.GetActiveMatchDuration and C_PvP.GetActiveMatchDuration() or 0)
	local stacks = Stacks() or 4
	if remaining > 0 and stacks > 0 then
		local icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(BUFF_SPELL[faction])
		local enemy = faction == "Horde" and "colorAlliance" or "colorHorde"
		bars.Start("avbuff", BuffText(stacks), remaining, icon, enemy, { maxTime = BUFF_TIME })
	end
end

local function UpdateBuff()
	if not bars.Get("avbuff") then
		return
	end
	local stacks = Stacks()
	if stacks == 0 then
		bars.Stop("avbuff")
	elseif stacks then
		bars.SetText("avbuff", BuffText(stacks))
	end
end

local function BestAvailable()
	local best, bestCount
	for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
		local need = QUESTS[q.questID]
		if need and C_Item.GetItemCount(need[1]) >= need[2] and (not bestCount or need[2] > bestCount) then
			best, bestCount = q.questID, need[2]
		end
	end
	return best
end

local function OnGossip()
	for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
		if QUESTS[q.questID] and q.isComplete then
			C_GossipInfo.SelectActiveQuest(q.questID)
			return
		end
	end
	local id = BestAvailable()
	if id then
		C_GossipInfo.SelectAvailableQuest(id)
	end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
	if event == "PVP_MATCH_STATE_CHANGED" then
		local state = C_PvP.GetActiveMatchState and C_PvP.GetActiveMatchState()
		if state == 3 then
			StartBuff()
		elseif state == 0 or (state and state >= 4) then
			bars.Stop("avbuff")
		end
		return
	elseif event == "AREA_POIS_UPDATED" then
		UpdateBuff()
		return
	end
	if not db.profile.autoTurnIn or IsShiftKeyDown() then
		return
	end
	if event == "GOSSIP_SHOW" then
		OnGossip()
	elseif event == "QUEST_PROGRESS" then
		if QUESTS[GetQuestID()] and IsQuestCompletable() then
			CompleteQuest()
		end
	elseif event == "QUEST_COMPLETE" then
		if QUESTS[GetQuestID()] and GetNumQuestChoices() <= 1 then
			GetQuestReward(GetNumQuestChoices())
		end
	end
end)

local EVENTS = { "PVP_MATCH_STATE_CHANGED", "AREA_POIS_UPDATED", "GOSSIP_SHOW", "QUEST_PROGRESS", "QUEST_COMPLETE" }

ns.OnZone({ [30] = true }, "modAV", function()
	faction = ns.PlayerFaction() == "Alliance" and "Alliance" or "Horde"
	buffStarted = false
	for _, e in ipairs(EVENTS) do
		events:RegisterEvent(e)
	end
	StartBuff()
end, function()
	for _, e in ipairs(EVENTS) do
		events:UnregisterEvent(e)
	end
	buffStarted = false
end)
