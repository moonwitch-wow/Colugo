local _, addon = ...

-- World Map Zone & Fishing Levels (World Map only, top summary bar + continent labels).
-- Shows combat level ranges, faction tags (A/H/C), and Fishing skill requirements
-- (minimum skill + 0% escape skill) for Classic & WoW Forever zones.

local DEFAULTS = {
	enabled = true,
	labels = true,
	header = true,
	fishing = true,
	faction = true,
}

local db

local ZONE_LEVELS = {
	-- Eastern Kingdoms (1415)
	[1429] = { lo = 1, hi = 10, faction = 'A' }, -- Elwynn Forest
	[1420] = { lo = 1, hi = 10, faction = 'H' }, -- Tirisfal Glades
	[1426] = { lo = 1, hi = 10, faction = 'A' }, -- Dun Morogh
	[1436] = { lo = 10, hi = 20, faction = 'A' }, -- Westfall
	[1432] = { lo = 10, hi = 20, faction = 'A' }, -- Loch Modan
	[1421] = { lo = 10, hi = 20, faction = 'H' }, -- Silverpine Forest
	[1433] = { lo = 15, hi = 25, faction = 'A' }, -- Redridge Mountains
	[1431] = { lo = 18, hi = 30, faction = 'C' }, -- Duskwood
	[1437] = { lo = 20, hi = 30, faction = 'A' }, -- Wetlands
	[1424] = { lo = 20, hi = 30, faction = 'C' }, -- Hillsbrad Foothills
	[1416] = { lo = 30, hi = 40, faction = 'C' }, -- Alterac Mountains
	[1417] = { lo = 30, hi = 40, faction = 'C' }, -- Arathi Highlands
	[1434] = { lo = 30, hi = 45, faction = 'C' }, -- Stranglethorn Vale
	[1418] = { lo = 35, hi = 45, faction = 'C' }, -- Badlands
	[1435] = { lo = 35, hi = 45, faction = 'C' }, -- Swamp of Sorrows
	[2548] = { lo = 35, hi = 45, faction = 'C' }, -- Riverglades (Forever)
	[1425] = { lo = 40, hi = 50, faction = 'C' }, -- The Hinterlands
	[1427] = { lo = 45, hi = 50, faction = 'C' }, -- Searing Gorge
	[1419] = { lo = 45, hi = 55, faction = 'C' }, -- Blasted Lands
	[1428] = { lo = 50, hi = 58, faction = 'C' }, -- Burning Steppes
	[1422] = { lo = 51, hi = 58, faction = 'C' }, -- Western Plaguelands
	[1423] = { lo = 53, hi = 60, faction = 'C' }, -- Eastern Plaguelands
	[1430] = { lo = 55, hi = 60, faction = 'C' }, -- Deadwind Pass

	-- Kalimdor (1414)
	[1411] = { lo = 1, hi = 10, faction = 'H' }, -- Durotar
	[1412] = { lo = 1, hi = 10, faction = 'H' }, -- Mulgore
	[1438] = { lo = 1, hi = 10, faction = 'A' }, -- Teldrassil
	[2521] = { lo = 1, hi = 12, faction = 'C' }, -- Zephras Isle (Forever)
	[1439] = { lo = 10, hi = 20, faction = 'A' }, -- Darkshore
	[1413] = { lo = 10, hi = 25, faction = 'H' }, -- The Barrens
	[1442] = { lo = 15, hi = 27, faction = 'C' }, -- Stonetalon Mountains
	[1440] = { lo = 18, hi = 30, faction = 'C' }, -- Ashenvale
	[1441] = { lo = 25, hi = 35, faction = 'C' }, -- Thousand Needles
	[1443] = { lo = 30, hi = 40, faction = 'C' }, -- Desolace
	[2652] = { lo = 35, hi = 45, faction = 'C' }, -- Shen'dralas (Forever)
	[1445] = { lo = 35, hi = 45, faction = 'C' }, -- Dustwallow Marsh
	[1444] = { lo = 40, hi = 50, faction = 'C' }, -- Feralas
	[1446] = { lo = 40, hi = 50, faction = 'C' }, -- Tanaris
	[1447] = { lo = 42, hi = 55, faction = 'C' }, -- Azshara
	[1448] = { lo = 48, hi = 55, faction = 'C' }, -- Felwood
	[1449] = { lo = 48, hi = 55, faction = 'C' }, -- Un'Goro Crater
	[1452] = { lo = 55, hi = 60, faction = 'C' }, -- Winterspring
	[1451] = { lo = 55, hi = 60, faction = 'C' }, -- Silithus
	[1450] = { lo = 55, hi = 60, faction = 'C' }, -- Moonglade
	[2482] = { lo = 60, hi = 60, faction = 'C' }, -- Mount Hyjal (Forever)

	-- Capital cities (shown in top header bar on hover or when zoomed in)
	[1453] = { faction = 'A', city = true }, -- Stormwind City
	[1455] = { faction = 'A', city = true }, -- Ironforge
	[1457] = { faction = 'A', city = true }, -- Darnassus
	[1454] = { faction = 'H', city = true }, -- Orgrimmar
	[1456] = { faction = 'H', city = true }, -- Thunder Bluff
	[1458] = { faction = 'H', city = true }, -- Undercity
}

-- Fishing skill requirements: min = skill needed to cast/catch, safe = 0% getaway skill
local FISHING_LEVELS = {
	-- Tier 1: 1 (safe 75)
	[1429] = { min = 1, safe = 75 }, -- Elwynn Forest
	[1420] = { min = 1, safe = 75 }, -- Tirisfal Glades
	[1426] = { min = 1, safe = 75 }, -- Dun Morogh
	[1411] = { min = 1, safe = 75 }, -- Durotar
	[1412] = { min = 1, safe = 75 }, -- Mulgore
	[1438] = { min = 1, safe = 75 }, -- Teldrassil
	[2521] = { min = 1, safe = 75 }, -- Zephras Isle
	[1453] = { min = 1, safe = 75 }, -- Stormwind City
	[1455] = { min = 1, safe = 75 }, -- Ironforge
	[1457] = { min = 1, safe = 75 }, -- Darnassus
	[1454] = { min = 1, safe = 75 }, -- Orgrimmar
	[1456] = { min = 1, safe = 75 }, -- Thunder Bluff
	[1458] = { min = 1, safe = 75 }, -- Undercity

	-- Tier 2: 20 (safe 115)
	[1413] = { min = 20, safe = 115 }, -- The Barrens
	[1439] = { min = 20, safe = 115 }, -- Darkshore
	[1432] = { min = 20, safe = 115 }, -- Loch Modan
	[1421] = { min = 20, safe = 115 }, -- Silverpine Forest
	[1436] = { min = 20, safe = 115 }, -- Westfall

	-- Tier 3: 55 (safe 150)
	[1440] = { min = 55, safe = 150 }, -- Ashenvale
	[1431] = { min = 55, safe = 150 }, -- Duskwood
	[1424] = { min = 55, safe = 150 }, -- Hillsbrad Foothills
	[1433] = { min = 55, safe = 150 }, -- Redridge Mountains
	[1442] = { min = 55, safe = 150 }, -- Stonetalon Mountains
	[1437] = { min = 55, safe = 150 }, -- Wetlands

	-- Tier 4: 130 (safe 225)
	[1416] = { min = 130, safe = 225 }, -- Alterac Mountains
	[1417] = { min = 130, safe = 225 }, -- Arathi Highlands
	[1443] = { min = 130, safe = 225 }, -- Desolace
	[1445] = { min = 130, safe = 225 }, -- Dustwallow Marsh
	[1434] = { min = 130, safe = 225 }, -- Stranglethorn Vale
	[1435] = { min = 130, safe = 225 }, -- Swamp of Sorrows
	[1441] = { min = 130, safe = 225 }, -- Thousand Needles
	[2548] = { min = 130, safe = 225 }, -- Riverglades
	[2652] = { min = 130, safe = 225 }, -- Shen'dralas

	-- Tier 5: 205 (safe 300)
	[1448] = { min = 205, safe = 300 }, -- Felwood
	[1444] = { min = 205, safe = 300 }, -- Feralas (inland; coast 330)
	[1425] = { min = 205, safe = 300 }, -- The Hinterlands
	[1446] = { min = 205, safe = 300 }, -- Tanaris
	[1449] = { min = 205, safe = 300 }, -- Un'Goro Crater
	[1422] = { min = 205, safe = 300 }, -- Western Plaguelands
	[1450] = { min = 205, safe = 300 }, -- Moonglade

	-- Mixed / Tier 6: 330 (safe 425)
	[1447] = { min = 205, max = 330, safe = 425 }, -- Azshara
	[1430] = { min = 330, safe = 425 }, -- Deadwind Pass
	[1423] = { min = 330, safe = 425 }, -- Eastern Plaguelands
	[1452] = { min = 330, safe = 425 }, -- Winterspring
	[2482] = { min = 330, safe = 425 }, -- Mount Hyjal
}

local FACTION_COLORS = {
	A = '|cff4a9effA|r',
	H = '|cffff4a4aH|r',
	C = '|cffffd100C|r',
}

local labelLayer
local headerFrame
local headerText
local labelPool = {}
local hooksInstalled = false
local hoverElapsed = 0
local lastHoverID

local function ensureDB()
	ColugoDB = ColugoDB or {}
	ColugoDB.maplevels = ColugoDB.maplevels or {}
	db = ColugoDB.maplevels

	for key, default in pairs(DEFAULTS) do
		if db[key] == nil then
			db[key] = default
		end
	end
end

local function getFishingSkill()
	if GetProfessions and GetProfessionInfo then
		local _, _, _, fish = GetProfessions()
		if fish then
			local _, _, skill = GetProfessionInfo(fish)
			return skill or 0
		end
		return nil
	end

	if GetNumSkillLines and GetSkillLineInfo then
		local fishingSpellName
		if C_Spell and C_Spell.GetSpellName then
			fishingSpellName = C_Spell.GetSpellName(7620)
		elseif GetSpellInfo then
			fishingSpellName = GetSpellInfo(7620)
		end

		local secondaryHeader = SECONDARY_SKILLS or 'Secondary Skills'
		local inSecondary = false
		for i = 1, GetNumSkillLines() do
			local name, isHeader, _, skillRank = GetSkillLineInfo(i)
			if isHeader then
				inSecondary = (name == secondaryHeader)
			elseif inSecondary and name and (name == 'Fishing' or (fishingSpellName and name == fishingSpellName)) then
				return skillRank or 0
			end
		end
	end

	return nil
end

local function getZoneData(mapID, mapInfo)
	if not mapID then
		return nil
	end

	local data = ZONE_LEVELS[mapID]
	if data then
		return data
	end

	local info = mapInfo or (C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID))
	local zoneType = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3
	local microType = (Enum and Enum.UIMapType and Enum.UIMapType.Micro) or 4
	if info and info.mapType ~= zoneType and info.mapType ~= microType then
		return nil
	end

	if C_Map and C_Map.GetMapLevels then
		local minLevel, maxLevel = C_Map.GetMapLevels(mapID)
		if minLevel and maxLevel and maxLevel > 0 then
			return { lo = minLevel, hi = maxLevel }
		end
	end

	return nil
end

local function getLevelColor(lo, hi)
	if not lo or not hi then
		return '|cffffffff'
	end

	local playerLevel = UnitLevel('player') or 1
	if playerLevel > hi + 5 then
		return '|cff9d9d9d' -- grey
	elseif playerLevel > hi then
		return '|cff40c040' -- green
	elseif playerLevel >= lo then
		return '|cffffd100' -- yellow
	elseif playerLevel >= lo - 3 then
		return '|cffff8040' -- orange
	end
	return '|cffff4040' -- red
end

local function getFishingColor(fishData, skill)
	if not skill then
		return '|cff69ccf0'
	end

	if skill >= fishData.safe then
		return '|cff40c040' -- 0% escape
	elseif skill >= fishData.min then
		return '|cffffd100' -- can fish, escapes possible
	end
	return '|cffff4040' -- skill too low
end

local function formatZoneRange(data)
	if not data or not data.lo or not data.hi then
		return nil
	end
	if data.lo == data.hi then
		return tostring(data.lo)
	end
	return data.lo .. '-' .. data.hi
end

local function formatFishingShort(fishData)
	if not fishData then
		return nil
	end
	if fishData.max then
		return fishData.min .. '-' .. fishData.max
	end
	return tostring(fishData.min)
end

local function formatFishingFull(fishData)
	if not fishData then
		return nil
	end
	return formatFishingShort(fishData) .. ' (' .. fishData.safe .. ')'
end

local function applyOpenMapCompatibility()
	local api = _G.OpenMapAPI
	if not (api and api.IsStitched and api.IsStitched() and api.ArtTopLevel) then
		return
	end

	local ok, topLevel = pcall(api.ArtTopLevel)
	if not ok or type(topLevel) ~= 'number' then
		return
	end

	addon:Defer(function()
		if labelLayer and labelLayer:GetFrameLevel() <= topLevel + 1 then
			labelLayer:SetFrameLevel(topLevel + 2)
		end
		if headerFrame and headerFrame:GetFrameLevel() <= topLevel + 4 then
			headerFrame:SetFrameLevel(topLevel + 5)
		end
	end)
end

local function acquireLabel(index)
	local entry = labelPool[index]
	if entry then
		return entry
	end

	local levelText = labelLayer:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
	levelText:SetFont(STANDARD_TEXT_FONT, 12, 'OUTLINE')
	levelText:SetJustifyH('CENTER')
	levelText:SetShadowColor(0, 0, 0, 0.9)
	levelText:SetShadowOffset(1, -1)

	local fishText = labelLayer:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
	fishText:SetFont(STANDARD_TEXT_FONT, 10, 'OUTLINE')
	fishText:SetJustifyH('CENTER')
	fishText:SetShadowColor(0, 0, 0, 0.9)
	fishText:SetShadowOffset(1, -1)

	entry = {
		level = levelText,
		fish = fishText,
	}
	labelPool[index] = entry
	return entry
end

local function hideAllLabels()
	for _, entry in ipairs(labelPool) do
		entry.level:Hide()
		entry.fish:Hide()
	end
end

local function refreshContinentLabels()
	if not labelLayer then
		return
	end

	hideAllLabels()

	if not (db.enabled and db.labels) then
		return
	end
	if not (WorldMapFrame and WorldMapFrame:IsShown()) then
		return
	end

	local mapID = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
	if not mapID or not (C_Map and C_Map.GetMapChildrenInfo and C_Map.GetMapRectOnMap) then
		return
	end

	local canvas = WorldMapFrame:GetCanvas()
	if not canvas then
		return
	end

	local width = canvas:GetWidth()
	local height = canvas:GetHeight()
	if not width or width <= 0 or not height or height <= 0 then
		return
	end

	local zoneType = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3
	local children = C_Map.GetMapChildrenInfo(mapID, zoneType, true)
	if not children or #children == 0 then
		return
	end

	local fishingSkill = db.fishing and getFishingSkill() or nil
	local used = 0

	for _, child in ipairs(children) do
		local zoneData = child.mapID and getZoneData(child.mapID, child)
		if zoneData and not zoneData.city then
			local rangeText = formatZoneRange(zoneData)
			if rangeText then
				local l, r, t, b = C_Map.GetMapRectOnMap(child.mapID, mapID)
				if l and r and t and b and (r > l) and (b > t) then
					used = used + 1
					local entry = acquireLabel(used)

					local cx = ((l + r) * 0.5) * width
					local cy = -((t + b) * 0.5) * height

					local line1 = getLevelColor(zoneData.lo, zoneData.hi) .. rangeText .. '|r'
					if db.faction and zoneData.faction and FACTION_COLORS[zoneData.faction] then
						line1 = line1 .. ' ' .. FACTION_COLORS[zoneData.faction]
					end

					entry.level:ClearAllPoints()
					entry.level:SetPoint('CENTER', labelLayer, 'TOPLEFT', cx, cy)
					entry.level:SetText(line1)
					entry.level:Show()

					local fishData = db.fishing and FISHING_LEVELS[child.mapID]
					if fishData then
						local line2 = getFishingColor(fishData, fishingSkill) .. 'Fish ' .. formatFishingShort(fishData) .. '|r'
						entry.fish:ClearAllPoints()
						entry.fish:SetPoint('TOP', entry.level, 'BOTTOM', 0, -1)
						entry.fish:SetText(line2)
						entry.fish:Show()
					else
						entry.fish:Hide()
					end
				end
			end
		end
	end

	applyOpenMapCompatibility()
end

local function buildHeaderText(targetMapID)
	if not targetMapID then
		return nil
	end

	local mapInfo = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(targetMapID)
	local zoneData = getZoneData(targetMapID, mapInfo)
	local fishData = db.fishing and FISHING_LEVELS[targetMapID] or nil

	if not zoneData and not fishData then
		return nil
	end

	local parts = {}
	local zoneName = mapInfo and mapInfo.name
	if zoneName and zoneName ~= '' then
		table.insert(parts, '|cffffe6a8' .. zoneName .. '|r')
	end

	if zoneData then
		local rangeText = formatZoneRange(zoneData)
		local seg = ''
		if rangeText then
			seg = getLevelColor(zoneData.lo, zoneData.hi) .. 'Lv ' .. rangeText .. '|r'
		end
		if db.faction and zoneData.faction and FACTION_COLORS[zoneData.faction] then
			if seg ~= '' then
				seg = seg .. ' ' .. FACTION_COLORS[zoneData.faction]
			else
				seg = FACTION_COLORS[zoneData.faction]
			end
		end
		if seg ~= '' then
			table.insert(parts, seg)
		end
	end

	if fishData then
		local skill = getFishingSkill()
		local fishText = getFishingColor(fishData, skill) .. 'Fish ' .. formatFishingFull(fishData) .. '|r'
		table.insert(parts, fishText)
	end

	if #parts == 0 then
		return nil
	end

	return table.concat(parts, '  |cff666c7a|||r  ')
end

local function updateHeader(force)
	if not headerFrame or not headerText then
		return
	end

	if not (db.enabled and db.header and WorldMapFrame and WorldMapFrame:IsShown()) then
		headerFrame:Hide()
		lastHoverID = nil
		return
	end

	local mapID = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
	if not mapID then
		headerFrame:Hide()
		lastHoverID = nil
		return
	end

	local targetMapID = mapID
	local sc = WorldMapFrame.ScrollContainer
	if sc and sc:IsMouseOver() and C_Map and C_Map.GetMapInfoAtPosition then
		local cx, cy
		if sc.GetNormalizedCursorPosition then
			cx, cy = sc:GetNormalizedCursorPosition()
		elseif WorldMapFrame.GetNormalizedCursorPosition then
			cx, cy = WorldMapFrame:GetNormalizedCursorPosition()
		end
		if cx and cy and cx >= 0 and cx <= 1 and cy >= 0 and cy <= 1 then
			local info = C_Map.GetMapInfoAtPosition(mapID, cx, cy)
			if info and info.mapID then
				targetMapID = info.mapID
			end
		end
	end

	if not force and targetMapID == lastHoverID then
		return
	end
	lastHoverID = targetMapID

	local text = buildHeaderText(targetMapID)
	if not text then
		headerFrame:Hide()
		return
	end

	headerText:SetText(text)
	local textWidth = headerText:GetStringWidth() or 120
	headerFrame:SetWidth(math.max(120, textWidth + 24))
	headerFrame:Show()
end

local function refreshAll()
	ensureDB()
	refreshContinentLabels()
	updateHeader(true)
end

addon.RefreshMapLevels = refreshAll

local function createOverlayFrames()
	if hooksInstalled then
		return true
	end
	if not (WorldMapFrame and WorldMapFrame.ScrollContainer) then
		return false
	end

	local sc = WorldMapFrame.ScrollContainer
	local canvas = WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas() or (sc.GetChild and sc:GetChild())
	if not canvas then
		return false
	end

	labelLayer = CreateFrame('Frame', 'ColugoMapLevelsLayer', canvas)
	labelLayer:SetAllPoints(canvas)
	labelLayer:SetFrameLevel(canvas:GetFrameLevel() + 10)
	labelLayer:EnableMouse(false)

	headerFrame = CreateFrame('Frame', 'ColugoMapLevelsHeader', sc, 'BackdropTemplate')
	headerFrame:SetHeight(24)
	headerFrame:SetPoint('TOP', sc, 'TOP', 0, -10)
	headerFrame:SetFrameLevel(sc:GetFrameLevel() + 50)
	headerFrame:EnableMouse(false)
	headerFrame:SetBackdrop({
		bgFile = [[Interface\Buttons\WHITE8x8]],
		edgeFile = [[Interface\Buttons\WHITE8x8]],
		edgeSize = 1,
	})
	headerFrame:SetBackdropColor(0.06, 0.06, 0.08, 0.85)
	headerFrame:SetBackdropBorderColor(0.28, 0.30, 0.36, 0.90)
	headerFrame:Hide()

	headerText = headerFrame:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
	headerText:SetFont(STANDARD_TEXT_FONT, 12, 'OUTLINE')
	headerText:SetPoint('CENTER', headerFrame, 'CENTER', 0, 0)

	WorldMapFrame:HookScript('OnShow', function()
		hoverElapsed = 0
		lastHoverID = nil
		refreshAll()
	end)

	WorldMapFrame:HookScript('OnHide', function()
		lastHoverID = nil
		if headerFrame then
			headerFrame:Hide()
		end
	end)

	canvas:HookScript('OnSizeChanged', function()
		refreshContinentLabels()
	end)

	if WorldMapFrame.OnMapChanged then
		hooksecurefunc(WorldMapFrame, 'OnMapChanged', function()
			lastHoverID = nil
			refreshAll()
		end)
	end

	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback('MapCanvas.MapSet', function()
			lastHoverID = nil
			refreshAll()
		end, 'ColugoMapLevels')
	end

	sc:HookScript('OnUpdate', function(_, elapsed)
		if not (db and db.enabled and db.header and WorldMapFrame:IsShown()) then
			return
		end
		hoverElapsed = hoverElapsed + elapsed
		if hoverElapsed < 0.05 then
			return
		end
		hoverElapsed = 0
		updateHeader(false)
	end)

	hooksInstalled = true
	return true
end

local function toggleSetting(key, label)
	db[key] = not db[key]
	addon:Print(label .. ': ' .. (db[key] and '|cff40c040ON|r' or '|cffff4040OFF|r'))
	refreshAll()
end

local function printStatus()
	addon:Print('Map Levels status:')
	print('  Enabled: ' .. (db.enabled and '|cff40c040ON|r' or '|cffff4040OFF|r'))
	print('  Continent labels: ' .. (db.labels and '|cff40c040ON|r' or '|cffff4040OFF|r'))
	print('  Top header bar: ' .. (db.header and '|cff40c040ON|r' or '|cffff4040OFF|r'))
	print('  Fishing levels: ' .. (db.fishing and '|cff40c040ON|r' or '|cffff4040OFF|r'))
	print('  Faction tags (A/H/C): ' .. (db.faction and '|cff40c040ON|r' or '|cffff4040OFF|r'))
	print('  Usage: |cff88c0d0/colugo maplevels|r [on|off|labels|header|fishing|faction|status]')
end

addon:RegisterCommand('maplevels', function(msg)
	ensureDB()
	local cmd = (msg or ''):match('^%s*(%S*)') or ''
	cmd = cmd:lower()

	if cmd == '' or cmd == 'toggle' then
		toggleSetting('enabled', 'Map Levels')
	elseif cmd == 'on' then
		db.enabled = true
		addon:Print('Map Levels: |cff40c040ON|r')
		refreshAll()
	elseif cmd == 'off' then
		db.enabled = false
		addon:Print('Map Levels: |cffff4040OFF|r')
		refreshAll()
	elseif cmd == 'labels' then
		toggleSetting('labels', 'Continent labels')
	elseif cmd == 'header' or cmd == 'top' or cmd == 'bar' then
		toggleSetting('header', 'Top header bar')
	elseif cmd == 'fishing' or cmd == 'fish' then
		toggleSetting('fishing', 'Fishing levels')
	elseif cmd == 'faction' then
		toggleSetting('faction', 'Faction tags')
	elseif cmd == 'status' or cmd == 'help' then
		printStatus()
	else
		printStatus()
	end
end, {
	aliases = { 'levels', 'ml' },
	usage = '[on|off|labels|header|fishing|faction|status]',
	description = 'Show zone & fishing levels on the World Map (top bar + continent labels)',
})

addon:OnLogin(function()
	ensureDB()
	if not createOverlayFrames() then
		addon:RegisterEvent('ADDON_LOADED', function(_, _, loadedName)
			if loadedName == 'Blizzard_WorldMap' then
				if createOverlayFrames() then
					refreshAll()
				end
			end
		end)
	elseif WorldMapFrame and WorldMapFrame:IsShown() then
		refreshAll()
	end
end)

addon:RegisterEvent('PLAYER_LEVEL_UP', function()
	if WorldMapFrame and WorldMapFrame:IsShown() then
		refreshAll()
	end
end)

addon:RegisterEvent('SKILL_LINES_CHANGED', function()
	if WorldMapFrame and WorldMapFrame:IsShown() then
		refreshAll()
	end
end)
