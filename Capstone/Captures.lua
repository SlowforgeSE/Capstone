local _, ns = ...
local db = ns.db
local bars = ns.bars

local A, H = "colorAlliance", "colorHorde"

local ZONES = {
	av = {
		maps = { [30] = true },
		option = "modAV",
		subOption = "avCapture",
		captureTime = 301,
		byPoi = {
			[1353] = A, [1354] = H, [1356] = A, [1357] = H, [1381] = A, [1382] = H, [1390] = A, [1391] = H,
			[1378] = H, [1379] = A, [1406] = H, [1407] = A, [1529] = H, [1530] = A, [1363] = A, [1364] = H,
			[1396] = A, [1397] = H, [1399] = A, [1400] = H, [1393] = A, [1394] = H, [1387] = H, [1388] = A,
			[1375] = A, [1376] = H, [1369] = A, [1370] = H, [1372] = H, [1373] = A,
		},
		owners = {
			[1099] = A, [1383] = H, [1358] = A, [1102] = H,
		},
	},
	ab = {
		maps = { [529] = true },
		option = "modAB",
		captureTime = 60,
		byIcon = {
			[17] = A, [19] = H, [22] = A, [24] = H, [27] = A, [29] = H, [32] = A, [34] = H, [37] = A, [39] = H,
		},
	},
	di = {
		maps = { [2997] = true },
		option = "modDI",
		captureTime = 60,
		byIcon = {
			[32] = A, [34] = H, [147] = A, [149] = H, [152] = A, [154] = H, [218] = A, [219] = H,
		},
	},
}

local zone
local seen = {}
local ready = false
local listeners = {}

function ns.OnCaptureChange(fn)
	listeners[#listeners + 1] = fn
end

local function Notify()
	for _, fn in ipairs(listeners) do
		pcall(fn)
	end
end

local function ConflictColor(info)
	if zone.byPoi then
		return zone.byPoi[info.areaPoiID]
	end
	return info.textureIndex and zone.byIcon[info.textureIndex]
end

local function IconFor(info)
	return bars.PoiIcon(info.textureIndex) or bars.AtlasIcon(info.atlasName)
end

local function Scan()
	if not zone then
		return
	end
	local uiMap = C_Map.GetBestMapForUnit("player")
	if not uiMap then
		return
	end
	local ids = C_AreaPoiInfo.GetAreaPOIForMap(uiMap)
	if not ids or #ids == 0 then
		return
	end
	local initial = not ready
	ready = true
	local changed = false
	for _, id in ipairs(ids) do
		local info = C_AreaPoiInfo.GetAreaPOIInfo(uiMap, id)
		local visual = info and (info.textureIndex or info.atlasName)
		if visual and seen[info.name] ~= visual then
			seen[info.name] = visual
			changed = true
			local color = ConflictColor(info)
			local key = "cap:" .. info.name
			bars.Stop("own:" .. info.name)
			if color then
				if not initial and (not zone.subOption or db.profile[zone.subOption]) then
					bars.Start(key, info.name, zone.captureTime, IconFor(info), color, { data = { capture = true, faction = color } })
				end
			else
				bars.Stop(key)
				local owner = zone.owners and zone.owners[info.areaPoiID]
				if owner then
					bars.Start("own:" .. info.name, info.name, 0, IconFor(info), owner, { paused = true, priority = -1 })
				end
			end
		end
	end
	if changed and not initial then
		Notify()
	end
end

function ns.PendingCaptures(color)
	local times = {}
	bars.Each(function(_, bar, remaining)
		if bar.data.capture and bar.data.faction == color and remaining > 0 then
			times[#times + 1] = remaining
		end
	end)
	table.sort(times)
	return times
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", Scan)

for _, z in pairs(ZONES) do
	ns.OnZone(z.maps, z.option, function()
		zone = z
		seen = {}
		ready = false
		events:RegisterEvent("AREA_POIS_UPDATED")
		Scan()
	end, function()
		events:UnregisterEvent("AREA_POIS_UPDATED")
		zone = nil
		seen = {}
		ready = false
	end)
end
