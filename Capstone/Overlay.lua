local _, ns = ...
local frame = CapstoneFrame
local db = frame.db

local AV_MAPS = { [30] = true, [2197] = true }

local function InBattleground()
	local inInstance, instanceType = IsInInstance()
	return inInstance and instanceType == "pvp"
end

local function InQueue()
	local max = GetMaxBattlefieldID and GetMaxBattlefieldID() or 3
	for i = 1, max do
		local status = GetBattlefieldStatus(i)
		if status and status ~= "none" then
			return true
		end
	end
	return false
end

local function ShouldShow()
	local p = db.profile
	if p.hidden then
		return false
	end
	if p.hideInCombat and InCombatLockdown() then
		return false
	end
	if p.showWhere == "bg" then
		return InBattleground() or InQueue()
	elseif p.showWhere == "av" then
		local _, _, _, _, _, _, _, mapID = GetInstanceInfo()
		return AV_MAPS[mapID] and true or false
	end
	return true
end

function frame.UpdateVisibility()
	frame:SetShown(ShouldShow())
end

function frame.OnProfileUpdated()
	frame:SetScale(db.profile.scale or 1)
	frame.UpdateVisibility()
	if frame.UpdateReputation then
		frame.UpdateReputation()
	end
	if frame.UpdateMinimapButton then
		frame.UpdateMinimapButton()
	end
	if frame.RefreshOptions then
		frame.RefreshOptions()
	end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_BATTLEFIELD_STATUS" }) do
	pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_DISABLED" then
		if db.profile.hideInCombat then
			frame:Hide()
		end
		return
	end
	frame.UpdateVisibility()
end)

ns.InBattleground = InBattleground

local warned = false
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
	if warned then
		return
	end
	warned = true
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	local clash = {}
	for _, name in ipairs({ "Capping", "AVRep" }) do
		if loaded and loaded(name) then
			clash[#clash + 1] = name
		end
	end
	if #clash > 0 then
		print("|cffffd100Capstone:|r " .. table.concat(clash, " and ") .. (#clash > 1 and " are" or " is") .. " also enabled. Capstone already covers it, so turn it off to avoid duplicate bars.")
	end
end)
