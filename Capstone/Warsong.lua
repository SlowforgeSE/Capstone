local _, ns = ...
local bars = ns.bars

local WIDGETS = { [1891] = "Alliance", [1892] = "Horde" }
local RESPAWN = 11

local scores = {}

local function ReadScore(widgetID)
	local W = C_UIWidgetManager
	local info = W.GetIconAndTextWidgetVisualizationInfo and W.GetIconAndTextWidgetVisualizationInfo(widgetID)
	if not info or not info.state or info.state == 0 or not info.text then
		return nil
	end
	local score, max = string.match(info.text, "(%d+)[^%d]+(%d+)")
	score, max = tonumber(score), tonumber(max)
	if score and max and max > 0 then
		return score
	end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, info)
	local id = info and info.widgetID
	if not id or not WIDGETS[id] then
		return
	end
	local score = ReadScore(id)
	if not score then
		return
	end
	local prev = scores[id]
	scores[id] = score
	if prev and score > prev then
		bars.Start("flag", "Flag respawns", RESPAWN, bars.PoiIcon(45), "colorOther")
	end
end)

ns.OnZone({ [489] = true, [2106] = true }, "modWSG", function()
	scores = {}
	for id in pairs(WIDGETS) do
		scores[id] = ReadScore(id)
	end
	events:RegisterEvent("UPDATE_UI_WIDGET")
end, function()
	events:UnregisterEvent("UPDATE_UI_WIDGET")
	scores = {}
end)
