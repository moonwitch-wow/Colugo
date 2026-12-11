local _, addon = ...

-- Sparkly gathering nodes for WoW Forever / Modern clients:
-- Anchors an animated cluster of subtle golden glints onto the `softinteract`
-- nameplate when approaching a herb with Find Herbs active (or ore with Find Minerals),
-- adapted from ForeverLootSparkles_Coloring:
--   * Glints are parented to the nameplate (independent of UIParent scale)
--   * Dynamic SoftTargetNameplateInteract gate (only opened for matching nodes)
--   * Veils underlying nameplate bars/text while keeping the SoftTargetFrame icon visible
--   * Safe self-cast pause in combat & on living non-service units
--   * Raises nameplateGameObjectMaxDistance while moving out of combat
--   * Never touches CVars while an NPC/auction/mailbox window is open

local FIND_HERBS_TEXTURE = 133939 -- INV_Misc_Flower_02
local FIND_MINERALS_TEXTURE = 136025 -- Spell_Nature_Earthquake
local FIND_HERBS_SPELL_ID = 2383
local FIND_MINERALS_SPELL_ID = 2580

local SOFT = 'softinteract'
local GLINT_TEXTURE = [[Interface\Cooldown\star4]]
local DEFAULT_OFFSET_Y = -50
local SETTINGS_VERSION = 3

local RANGE = 60
local ARC = 2
local SPREAD = 40
local GLINT_SIZE = 24
local GLINT_COUNT = 7
local TINT_ALPHA = 0.28
local TINT_SCALE = 1.15

local GOLD = { 1.00, 0.86, 0.30 }
local GREY = { 0.62, 0.62, 0.62 }

local POLL_INTERVAL = 0.12
local FADE_IN = 0.35
local BLEND_TIME = 0.30
local STATE_DELAY = 0.15
local LOCK_DELAY = 0.60

local PLATE_CVAR = 'nameplateGameObjectMaxDistance'
local PLATE_DISTANCE = 60
local STOP_DELAY = 1

local RESUME_DISTANCE = 5
local RESUME_TIME = 3
local BACKOFF_WINDOW = 10
local BACKOFF_MAX = 4

local sin, cos, sqrt, random, min, max, pi = math.sin, math.cos, math.sqrt, math.random, math.min, math.max, math.pi

-- Cursor FileDataIDs: value = true if blocked/unable, false if usable
local HERB_CURSOR_IDS = {
	[131018] = false, -- Interface\Cursor\GatherHerbs.blp
	[131045] = true,  -- Interface\Cursor\UnableGatherHerbs.blp
}

local ORE_CURSOR_IDS = {
	[131025] = false, -- Interface\Cursor\Mine.blp
	[131052] = true,  -- Interface\Cursor\UnableMine.blp
}

if GetFileIDFromPath then
	local id
	id = GetFileIDFromPath('Interface\\Cursor\\GatherHerbs')
	if id then HERB_CURSOR_IDS[id] = false end
	id = GetFileIDFromPath('Interface\\Cursor\\UnableGatherHerbs')
	if id then HERB_CURSOR_IDS[id] = true end
	id = GetFileIDFromPath('Interface\\Cursor\\Mine')
	if id then ORE_CURSOR_IDS[id] = false end
	id = GetFileIDFromPath('Interface\\Cursor\\UnableMine')
	if id then ORE_CURSOR_IDS[id] = true end
end

local SERVICE_CURSORS = {
	'Speak', 'Buy', 'Repair', 'Taxi', 'Trainer', 'Innkeeper', 'Mail', 'Directions',
	'Quest', 'QuestRepeatable', 'QuestTurnIn', 'Interact', 'Transmogrify', 'Reforge',
}
local SERVICE_KEYWORDS = {
	'speak', 'buy', 'repair', 'taxi', 'trainer', 'innkeeper', 'mail', 'directions',
	'quest', 'interact', 'transmog', 'reforge', 'bank', 'auction',
}
local serviceCursorIDs = {}
if GetFileIDFromPath then
	for _, name in ipairs(SERVICE_CURSORS) do
		for _, prefix in ipairs({ '', 'Unable' }) do
			local path = 'Interface\\Cursor\\' .. prefix .. name
			local id = GetFileIDFromPath(path) or GetFileIDFromPath(path .. '.blp')
			if id then
				serviceCursorIDs[id] = true
			end
		end
	end
end

-- Classic / Forever / TBC herb & ore names (backup alongside cursor detection)
local HERB_NAMES = {
	['Peacebloom'] = true,
	['Silverleaf'] = true,
	['Earthroot'] = true,
	['Mageroyal'] = true,
	['Briarthorn'] = true,
	['Stranglekelp'] = true,
	['Bruiseweed'] = true,
	['Wild Steelbloom'] = true,
	['Grave Moss'] = true,
	['Kingsblood'] = true,
	['Liferoot'] = true,
	['Fadeleaf'] = true,
	['Goldthorn'] = true,
	["Khadgar's Whisker"] = true,
	['Wintersbite'] = true,
	["Dragon's Teeth"] = true,
	['Firebloom'] = true,
	['Purple Lotus'] = true,
	["Arthas' Tears"] = true,
	['Sungrass'] = true,
	['Blindweed'] = true,
	['Ghost Mushroom'] = true,
	['Gromsblood'] = true,
	['Golden Sansam'] = true,
	['Dreamfoil'] = true,
	['Mountain Silversage'] = true,
	['Plaguebloom'] = true,
	['Sorrowmoss'] = true,
	['Icecap'] = true,
	['Black Lotus'] = true,
	['Bloodthistle'] = true,
	['Felweed'] = true,
	['Dreaming Glory'] = true,
	['Ragveil'] = true,
	['Flame Cap'] = true,
	['Terocone'] = true,
	['Ancient Lichen'] = true,
	['Netherbloom'] = true,
	['Nightmare Vine'] = true,
	['Mana Thistle'] = true,
	-- Wrath
	['Goldclover'] = true,
	['Firethorn'] = true,
	['Tiger Lily'] = true,
	["Talandra's Rose"] = true,
	["Adder's Tongue"] = true,
	['Frozen Herb'] = true,
	['Lichbloom'] = true,
	['Icethorn'] = true,
	['Frost Lotus'] = true,
	-- Cataclysm
	['Cinderbloom'] = true,
	['Stormvine'] = true,
	["Azshara's Veil"] = true,
	['Heartblossom'] = true,
	['Whiptail'] = true,
	['Twilight Jasmine'] = true,
	-- Mists of Pandaria
	['Green Tea Leaf'] = true,
	['Rain Poppy'] = true,
	['Silkweed'] = true,
	['Snow Lily'] = true,
	["Fool's Cap"] = true,
	['Golden Lotus'] = true,
	['Sha-Touched Herb'] = true,
}

local ORE_NAMES = {
	['Copper Vein'] = true,
	['Tin Vein'] = true,
	['Silver Vein'] = true,
	['Incendicite Mineral Vein'] = true,
	['Lesser Bloodstone Deposit'] = true,
	['Iron Deposit'] = true,
	['Indurium Mineral Vein'] = true,
	['Gold Vein'] = true,
	['Mithril Deposit'] = true,
	['Ooze Covered Mithril Deposit'] = true,
	['Truesilver Deposit'] = true,
	['Ooze Covered Truesilver Deposit'] = true,
	['Dark Iron Deposit'] = true,
	['Small Thorium Vein'] = true,
	['Ooze Covered Thorium Vein'] = true,
	['Rich Thorium Vein'] = true,
	['Ooze Covered Rich Thorium Vein'] = true,
	['Hakkari Thorium Vein'] = true,
	['Small Obsidian Chunk'] = true,
	['Large Obsidian Chunk'] = true,
	['Fel Iron Deposit'] = true,
	['Adamantite Deposit'] = true,
	['Rich Adamantite Deposit'] = true,
	['Khorium Vein'] = true,
	['Nethercite Deposit'] = true,
	-- Wrath
	['Cobalt Deposit'] = true,
	['Rich Cobalt Deposit'] = true,
	['Saronite Deposit'] = true,
	['Rich Saronite Deposit'] = true,
	['Pure Saronite Deposit'] = true,
	['Titanium Vein'] = true,
	-- Cataclysm
	['Obsidium Deposit'] = true,
	['Rich Obsidium Deposit'] = true,
	['Elementium Vein'] = true,
	['Rich Elementium Vein'] = true,
	['Pyrite Deposit'] = true,
	['Rich Pyrite Deposit'] = true,
	-- Mists of Pandaria
	['Ghost Iron Deposit'] = true,
	['Rich Ghost Iron Deposit'] = true,
	['Kyparite Deposit'] = true,
	['Rich Kyparite Deposit'] = true,
	['Trillium Vein'] = true,
	['Rich Trillium Vein'] = true,
}

local MANAGED_CVARS = {
	'SoftTargetInteract',
	'SoftTargetNameplateInteract',
	'SoftTargetInteractRange',
	'SoftTargetInteractArc',
	'SoftTargetInteractOnlyInRange',
	'SoftTargetIconGameObject',
	'SoftTargetLowPriorityIcons',
}

local INTERACTION_FRAMES = {
	'AuctionFrame', 'AuctionHouseFrame', 'MerchantFrame', 'MailFrame', 'BankFrame',
	'GossipFrame', 'QuestFrame', 'TaxiFrame', 'ClassTrainerFrame', 'TradeFrame',
	'GuildRegistrarFrame', 'PetStableFrame', 'TabardFrame',
}

local function isSecret(value)
	return issecretvalue and issecretvalue(value)
end

local function safeCall(fn, ...)
	if not fn then
		return nil
	end
	local ok, res = pcall(fn, ...)
	if not ok or isSecret(res) then
		return nil
	end
	return res
end

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function approach(value, target, step)
	if value < target then
		return min(value + step, target)
	end
	return max(value - step, target)
end

local function getCVarValue(name)
	if C_CVar and C_CVar.GetCVar then
		return C_CVar.GetCVar(name)
	elseif GetCVar then
		return GetCVar(name)
	end
end

local function setCVarValue(name, value)
	local strVal = tostring(value)
	local current = getCVarValue(name)
	if current == nil or current == strVal then
		return
	end
	if C_CVar and C_CVar.SetCVar then
		pcall(C_CVar.SetCVar, name, strVal)
	elseif SetCVar then
		pcall(SetCVar, name, strVal)
	end
end

local function getSettings()
	ColugoDB = ColugoDB or {}
	if type(ColugoDB.sparkles) ~= 'table' then
		ColugoDB.sparkles = {
			enabled = true,
			herbs = true,
			ore = true,
			offsetY = DEFAULT_OFFSET_Y,
			version = SETTINGS_VERSION,
		}
	end
	if (ColugoDB.sparkles.version or 1) < SETTINGS_VERSION then
		ColugoDB.sparkles.offsetY = DEFAULT_OFFSET_Y
		ColugoDB.sparkles.version = SETTINGS_VERSION
	end
	if type(ColugoDB.sparkles.offsetY) ~= 'number' then
		ColugoDB.sparkles.offsetY = DEFAULT_OFFSET_Y
	end
	return ColugoDB.sparkles
end

-- State
local trackingState = { herbs = false, ore = false }
local activeUnits = {}
local interactionTypes = {}
local directWorks = false
local gateOpen
local paused
local pausedAt, pausedY, pausedX
local pausedGUID, resumedAt, backoff = nil, nil, 0
local stoppedAt
local pendingCVars = false
local previewTimer
local ready = false

local sparkle = {}

-- Tracking state (Find Herbs / Find Minerals)
local function getSpellNameCompat(spellID)
	if C_Spell and C_Spell.GetSpellName then
		return C_Spell.GetSpellName(spellID)
	elseif GetSpellInfo then
		return GetSpellInfo(spellID)
	end
end

local function getTrackingInfoCompat(index)
	if C_Minimap and C_Minimap.GetTrackingInfo then
		local a, b, c, _, _, f = C_Minimap.GetTrackingInfo(index)
		if type(a) == 'table' then
			return a.name, a.texture, a.active, a.spellID
		end
		return a, b, c, f
	elseif GetTrackingInfo then
		local name, texture, active, _, _, spellID = GetTrackingInfo(index)
		return name, texture, active, spellID
	end
end

local function hasAuraBySpellID(spellID)
	if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
		local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
		return ok and aura ~= nil
	end
	return false
end

local function updateTrackingState()
	trackingState.herbs = false
	trackingState.ore = false

	local herbsSpellName = getSpellNameCompat(FIND_HERBS_SPELL_ID)
	local mineralsSpellName = getSpellNameCompat(FIND_MINERALS_SPELL_ID)

	local numTypes = (C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetNumTrackingTypes())
		or (GetNumTrackingTypes and GetNumTrackingTypes())
		or 0

	for index = 1, numTypes do
		local name, tex, active, spellID = getTrackingInfoCompat(index)
		if active then
			local texLower = type(tex) == 'string' and tex:lower() or nil
			local nameLower = type(name) == 'string' and name:lower() or nil
			if spellID == FIND_HERBS_SPELL_ID
				or tex == FIND_HERBS_TEXTURE
				or (texLower and texLower:find('flower_02', 1, true))
				or (herbsSpellName and name == herbsSpellName)
				or (nameLower and nameLower:find('herb', 1, true))
			then
				trackingState.herbs = true
			elseif spellID == FIND_MINERALS_SPELL_ID
				or tex == FIND_MINERALS_TEXTURE
				or (texLower and texLower:find('earthquake', 1, true))
				or (mineralsSpellName and name == mineralsSpellName)
				or (nameLower and nameLower:find('mineral', 1, true))
			then
				trackingState.ore = true
			end
		end
	end

	if not trackingState.herbs and not trackingState.ore and GetTrackingTexture then
		local tex = GetTrackingTexture()
		local texLower = type(tex) == 'string' and tex:lower() or nil
		if tex == FIND_HERBS_TEXTURE or (texLower and texLower:find('flower_02', 1, true)) then
			trackingState.herbs = true
		elseif tex == FIND_MINERALS_TEXTURE or (texLower and texLower:find('earthquake', 1, true)) then
			trackingState.ore = true
		end
	end

	if not trackingState.herbs and hasAuraBySpellID(FIND_HERBS_SPELL_ID) then
		trackingState.herbs = true
	end
	if not trackingState.ore and hasAuraBySpellID(FIND_MINERALS_SPELL_ID) then
		trackingState.ore = true
	end
end

-- NPC window & combat helpers
local function interactionWindowOpen()
	if next(interactionTypes) then
		return true
	end
	for _, name in ipairs(INTERACTION_FRAMES) do
		local frame = _G[name]
		if type(frame) == 'table' and frame.IsShown then
			local ok, shown = pcall(frame.IsShown, frame)
			if ok and shown == true then
				return true
			end
		end
	end
	return false
end

local function isActive()
	local settings = getSettings()
	return settings.enabled and (settings.herbs or settings.ore)
end

-- Dynamic gate + CVars
local evaluate

local function setGate(open)
	if InCombatLockdown() or interactionWindowOpen() then
		return
	end
	gateOpen = open
	setCVarValue('SoftTargetNameplateInteract', open and 1 or 0)
end

local function applyCVars()
	local settings = getSettings()
	if InCombatLockdown() then
		pendingCVars = 'apply'
		return
	end
	if interactionWindowOpen() then
		return
	end

	settings.savedCVars = settings.savedCVars or {}
	for _, name in ipairs(MANAGED_CVARS) do
		if settings.savedCVars[name] == nil then
			settings.savedCVars[name] = getCVarValue(name) or false
		end
	end

	paused, settings.pausedInteract = nil, nil
	setCVarValue('SoftTargetInteract', 3)
	setCVarValue('SoftTargetIconGameObject', 1)
	setCVarValue('SoftTargetLowPriorityIcons', 1)
	setCVarValue('SoftTargetInteractRange', RANGE)
	setCVarValue('SoftTargetInteractArc', ARC)
	setCVarValue('SoftTargetInteractOnlyInRange', 0)
	gateOpen = nil
	if ready then
		evaluate()
	end
end

local function restoreCVars()
	local settings = getSettings()
	if InCombatLockdown() then
		pendingCVars = 'restore'
		return
	end
	paused = nil
	settings.pausedInteract = nil
	if not settings.savedCVars then
		return
	end
	for name, value in pairs(settings.savedCVars) do
		if value ~= false then
			setCVarValue(name, value)
		end
	end
	settings.savedCVars = nil
	gateOpen = nil
end

-- Nameplate distance boost while moving
local function restorePlateDistance()
	local settings = getSettings()
	if settings.savedPlateDistance == nil or InCombatLockdown() then
		return
	end
	setCVarValue(PLATE_CVAR, settings.savedPlateDistance)
	settings.savedPlateDistance = nil
end

local function raisePlateDistance()
	if InCombatLockdown() then
		return
	end
	local current = getCVarValue(PLATE_CVAR)
	if current == nil then
		return
	end
	local settings = getSettings()
	if settings.savedPlateDistance == nil then
		if (tonumber(current) or 0) >= PLATE_DISTANCE then
			return
		end
		settings.savedPlateDistance = current
	end
	setCVarValue(PLATE_CVAR, PLATE_DISTANCE)
end

local function playerMoving()
	local speed = GetUnitSpeed and safeCall(GetUnitSpeed, 'player')
	return type(speed) == 'number' and speed > 0
end

local function updatePlateDistance()
	if InCombatLockdown() or interactionWindowOpen() then
		stoppedAt = nil
		restorePlateDistance()
		return
	end
	if playerMoving() then
		stoppedAt = nil
		raisePlateDistance()
		return
	end
	local now = GetTime()
	stoppedAt = stoppedAt or now
	if now - stoppedAt >= STOP_DELAY then
		restorePlateDistance()
	end
end

-- Safe self-cast pause / resume
local function playerPosition()
	if not UnitPosition then
		return nil
	end
	local ok, y, x = pcall(UnitPosition, 'player')
	if ok and type(y) == 'number' and type(x) == 'number' and not isSecret(y) and not isSecret(x) then
		return y, x
	end
end

local function pauseSoftInteract(reason, guid)
	if paused then
		if reason == 'combat' then
			paused = 'combat'
		end
		return
	end
	if InCombatLockdown() then
		return
	end
	local current = getCVarValue('SoftTargetInteract')
	if current == nil or current == '0' then
		return
	end
	local now = GetTime()
	if reason == 'unit' then
		if guid and guid == pausedGUID and resumedAt and now - resumedAt < BACKOFF_WINDOW then
			backoff = min(backoff + 1, BACKOFF_MAX)
		else
			backoff = 0
		end
		pausedGUID = guid
	end
	getSettings().pausedInteract = current
	paused = reason
	pausedAt = now
	pausedY, pausedX = playerPosition()
	setCVarValue('SoftTargetInteract', 0)
end

local function resumeSoftInteract()
	if InCombatLockdown() then
		return
	end
	if paused == 'unit' then
		resumedAt = GetTime()
	end
	paused = nil
	local settings = getSettings()
	if settings.pausedInteract ~= nil then
		if getCVarValue('SoftTargetInteract') == '0' then
			setCVarValue('SoftTargetInteract', settings.pausedInteract)
		end
		settings.pausedInteract = nil
	end
	gateOpen = nil
end

local function readyToResume()
	local waited = GetTime() - pausedAt
	if waited < RESUME_TIME * (2 ^ backoff) - RESUME_TIME then
		return false
	end
	local y, x = playerPosition()
	if y and pausedY then
		local dy, dx = y - pausedY, x - pausedX
		return dy * dy + dx * dx >= RESUME_DISTANCE * RESUME_DISTANCE
	end
	return waited >= RESUME_TIME * (2 ^ backoff)
end

-- Hidden probe texture for cursor inspection
local probeFrame = CreateFrame('Frame')
local probeTexture = probeFrame:CreateTexture()
probeTexture:Hide()

local function getCursorTexture(unit)
	if not SetUnitCursorTexture then
		return nil, nil
	end
	probeTexture:SetTexture(nil)
	local ok, hasCursor = pcall(SetUnitCursorTexture, probeTexture, unit, nil, true)
	if not ok or not hasCursor then
		return nil, nil
	end
	local fileID = safeCall(probeTexture.GetTextureFileID, probeTexture)
	local tex = safeCall(probeTexture.GetTexture, probeTexture)
	local atlas = safeCall(probeTexture.GetAtlas, probeTexture)
	return tonumber(fileID) or tonumber(tex) or tex, atlas
end

local function isServiceCursorName(name)
	if type(name) ~= 'string' then
		return false
	end
	local lower = name:lower()
	for _, keyword in ipairs(SERVICE_KEYWORDS) do
		if lower:find(keyword, 1, true) then
			return true
		end
	end
	return false
end

local function isLivingUnit(unit)
	return safeCall(UnitIsDead, unit) == false and safeCall(UnitExists, unit) == true
end

local function isServiceNPC(unit)
	if safeCall(UnitIsPlayer, unit) ~= false
		or safeCall(UnitPlayerControlled, unit) == true
		or safeCall(UnitCanAttack, 'player', unit) == true
	then
		return false
	end
	local tex, atlas = getCursorTexture(unit)
	if type(tex) == 'number' and serviceCursorIDs[tex] then
		return true
	end
	return isServiceCursorName(tex) or isServiceCursorName(atlas)
end

-- Classification
local function classifyTextureRegion(region)
	if not region then
		return nil, false
	end

	local fileID = safeCall(region.GetTextureFileID, region)
	local tex = safeCall(region.GetTexture, region)
	local id = tonumber(fileID) or tonumber(tex)
	if id then
		if HERB_CURSOR_IDS[id] ~= nil then
			return 'herbs', HERB_CURSOR_IDS[id]
		elseif ORE_CURSOR_IDS[id] ~= nil then
			return 'ore', ORE_CURSOR_IDS[id]
		end
	end

	if type(tex) == 'string' then
		local lower = tex:lower()
		local unable = lower:find('unable', 1, true) ~= nil
		if lower:find('herb', 1, true) then
			return 'herbs', unable
		elseif lower:find('mine', 1, true) then
			return 'ore', unable
		end
	end

	local atlas = safeCall(region.GetAtlas, region)
	if type(atlas) == 'string' then
		local lower = atlas:lower()
		local unable = lower:find('unable', 1, true) ~= nil
		if lower:find('herb', 1, true) then
			return 'herbs', unable
		elseif lower:find('mine', 1, true) or lower:find('pick', 1, true) then
			return 'ore', unable
		end
	end

	return nil, false
end

local function getSoftTargetHolder(plate)
	local uf = plate.UnitFrame
	local euf = plate.unitFrame
	local holder = (type(uf) == 'table' and uf.SoftTargetFrame)
		or (type(euf) == 'table' and euf.softTargetFrame)
		or plate.SoftTargetFrame
	return type(holder) == 'table' and holder or nil
end

local function classifySoftInteract(unit, plate)
	if SetUnitCursorTexture then
		probeTexture:SetTexture(nil)
		local ok, hasCursor = pcall(SetUnitCursorTexture, probeTexture, unit, nil, true)
		if ok and hasCursor then
			local kind, unable = classifyTextureRegion(probeTexture)
			if kind then
				return kind, unable
			end
		end
	end

	if plate then
		local holder = getSoftTargetHolder(plate)
		local icon = holder and holder.Icon
		local kind, unable = classifyTextureRegion(icon)
		if kind then
			return kind, unable
		end
	end

	local name = safeCall(UnitName, unit)
	if type(name) == 'string' then
		if HERB_NAMES[name] then
			return 'herbs', false
		elseif ORE_NAMES[name] then
			return 'ore', false
		end
	end

	return nil, false
end

local function readState(unit, blocked)
	local inRange = UnitIsInInteractRange and safeCall(UnitIsInInteractRange, unit)
	if inRange == false then
		return 'far'
	end
	if blocked then
		return inRange == true and 'locked' or 'far'
	end
	return 'ready'
end

-- Target resolution
local function getNamePlate(unit)
	if not C_NamePlate or not C_NamePlate.GetNamePlateForUnit then
		return nil
	end
	local plate = safeCall(C_NamePlate.GetNamePlateForUnit, unit)
	if plate and plate.IsForbidden and plate:IsForbidden() then
		return nil
	end
	return plate
end

local function softTargetExists()
	local isUnit = safeCall(UnitExists, SOFT)
	local isObject = safeCall(UnitIsGameObject, SOFT)
	if isUnit == true or isObject == true then
		return true
	end
	if isUnit == false and isObject == false then
		return false
	end
	return nil
end

local function resolveTarget()
	local exists = softTargetExists()
	if exists == false then
		return nil
	end
	local plate = getNamePlate(SOFT)
	if plate then
		if not directWorks and safeCall(UnitIsGameObject, SOFT) == true then
			directWorks = true
		end
		return SOFT, plate
	end
	for unit in pairs(activeUnits) do
		if safeCall(UnitIsUnit, unit, SOFT) == true
			or (not directWorks and safeCall(UnitIsGameObject, unit) == true)
		then
			plate = getNamePlate(unit)
			if plate then
				return unit, plate
			end
		end
	end
	if exists then
		return SOFT, nil
	end
	return nil, nil, true
end

-- Glint sparkle animation
local function respawnGlint(glint, immediate)
	local angle, reach = random() * 2 * pi, sqrt(random())
	glint.x = cos(angle) * reach * SPREAD
	glint.y = sin(angle) * reach * SPREAD * 0.75
	glint.life = 0.6 + 0.8 * random()
	glint.scale = 0.5 + 0.7 * random()
	glint.angle = random() * 2 * pi
	glint.turn = (random() - 0.5) * 2
	glint.age = immediate and 0 or -0.6 * random()
end

local function animateSparkle(self, elapsed)
	if elapsed > 0.1 then
		elapsed = 0.1
	end
	sparkle.appear = approach(sparkle.appear, 1, elapsed / FADE_IN)
	sparkle.ready = approach(sparkle.ready, sparkle.state == 'ready' and 1 or 0, elapsed / BLEND_TIME)
	sparkle.locked = approach(sparkle.locked, sparkle.state == 'locked' and 1 or 0, elapsed / BLEND_TIME)

	local isReady, isLocked = sparkle.ready, sparkle.locked
	local alpha = sparkle.appear * lerp(0.55, 1, isReady) * (1 - 0.55 * isLocked)
	local speed = lerp(0.8, 1.2, isReady) * (1 - 0.5 * isLocked)

	local r = lerp(GOLD[1], GREY[1], isLocked)
	local g = lerp(GOLD[2], GREY[2], isLocked)
	local b = lerp(GOLD[3], GREY[3], isLocked)

	for _, glint in ipairs(sparkle.glints) do
		glint.age = glint.age + elapsed * speed
		if glint.age >= glint.life then
			respawnGlint(glint)
		end
		local shine = glint.age > 0 and sin(pi * glint.age / glint.life) or 0
		local agePos = max(glint.age, 0)
		local size = max(GLINT_SIZE * glint.scale * (0.35 + 0.65 * shine), 0.01)
		local rot = glint.angle + glint.turn * agePos

		local tex = glint.texture
		tex:SetPoint('CENTER', self, 'CENTER', glint.x, glint.y + 10 * agePos)
		tex:SetSize(size, size)
		tex:SetRotation(rot)
		tex:SetVertexColor(r, g, b, min(alpha * shine, 1))

		local tint = glint.tint
		tint:SetPoint('CENTER', tex, 'CENTER', 0, 0)
		tint:SetSize(size * TINT_SCALE, size * TINT_SCALE)
		tint:SetRotation(rot)
		tint:SetVertexColor(r, g, b, min(alpha * shine * TINT_ALPHA, 1))
	end
end

local function createSparkleFrame()
	local frame = CreateFrame('Frame', 'ColugoSparkleFrame', UIParent)
	frame:SetSize(1, 1)
	frame:EnableMouse(false)
	frame:Hide()

	sparkle.glints = {}
	for i = 1, GLINT_COUNT do
		local tex = frame:CreateTexture(nil, 'OVERLAY')
		tex:SetTexture(GLINT_TEXTURE)
		tex:SetBlendMode('ADD')
		tex:SetVertexColor(1, 1, 1, 0)
		if tex.SetSnapToPixelGrid then
			tex:SetSnapToPixelGrid(false)
			tex:SetTexelSnappingBias(0)
		end

		local tint = frame:CreateTexture(nil, 'ARTWORK')
		tint:SetTexture(GLINT_TEXTURE)
		tint:SetBlendMode('BLEND')
		tint:SetVertexColor(1, 1, 1, 0)
		if tint.SetSnapToPixelGrid then
			tint:SetSnapToPixelGrid(false)
			tint:SetTexelSnappingBias(0)
		end

		sparkle.glints[i] = { texture = tex, tint = tint }
	end

	frame:SetScript('OnUpdate', animateSparkle)
	sparkle.frame = frame
	return frame
end

-- Veil underlying nameplate bars/text while keeping SoftTargetFrame icon visible
local veiled = {}
local veiledPlate
local reveiling = false
local veilHooked = {}
local shownIcon

local function keepVeiled(frame, alpha)
	if reveiling or veiled[frame] == nil then
		return
	end
	if type(alpha) == 'number' and not isSecret(alpha) then
		veiled[frame] = alpha
	end
	if alpha ~= 0 then
		reveiling = true
		pcall(frame.SetAlpha, frame, 0)
		reveiling = false
	end
end

local function veilFrame(frame)
	if type(frame) ~= 'table' or veiled[frame] ~= nil or frame == sparkle.frame or not frame.SetAlpha then
		return
	end
	if frame.IsForbidden and frame:IsForbidden() then
		return
	end
	local ok, alpha = pcall(frame.GetAlpha, frame)
	veiled[frame] = (ok and type(alpha) == 'number' and not isSecret(alpha)) and alpha or 1
	if not veilHooked[frame] and hooksecurefunc then
		veilHooked[frame] = true
		pcall(hooksecurefunc, frame, 'SetAlpha', keepVeiled)
	end
	reveiling = true
	pcall(frame.SetAlpha, frame, 0)
	reveiling = false
end

local function getChildren(frame)
	local ok, children = pcall(function() return { frame:GetChildren() } end)
	return ok and children or {}
end

local function showIconThrough(holder)
	if shownIcon or not holder.SetIgnoreParentAlpha then
		return
	end
	local ok, ignores = pcall(holder.IsIgnoringParentAlpha, holder)
	shownIcon = { frame = holder, ignored = ok and ignores == true }
	pcall(holder.SetIgnoreParentAlpha, holder, true)
end

local function veilUnitFrame(uf, holder)
	if type(uf) ~= 'table' then
		return
	end
	veilFrame(uf)
	if uf.GetChildren then
		for _, child in ipairs(getChildren(uf)) do
			local ok, ignores = pcall(function() return child:IsIgnoringParentAlpha() end)
			if ok and ignores == true and child ~= holder then
				veilFrame(child)
			end
		end
	end
end

local function veilContent(plate)
	local holder = getSoftTargetHolder(plate)
	veilUnitFrame(plate.UnitFrame, holder)
	veilUnitFrame(plate.unitFrame, holder)
	for _, child in ipairs(getChildren(plate)) do
		if child ~= holder and child ~= sparkle.frame then
			veilFrame(child)
		end
	end
	if holder then
		showIconThrough(holder)
	end
end

local function unveil()
	veiledPlate = nil
	reveiling = true
	for frame, alpha in pairs(veiled) do
		pcall(frame.SetAlpha, frame, alpha)
	end
	reveiling = false
	wipe(veiled)
	if shownIcon then
		pcall(shownIcon.frame.SetIgnoreParentAlpha, shownIcon.frame, shownIcon.ignored)
		shownIcon = nil
	end
end

local function veil(plate)
	unveil()
	if type(plate) ~= 'table' then
		return
	end
	veiledPlate = plate
	veilContent(plate)
end

local function release()
	if previewTimer then
		return
	end
	unveil()
	if not sparkle.anchor then
		return
	end
	sparkle.frame:Hide()
	sparkle.frame:ClearAllPoints()
	sparkle.frame:SetParent(UIParent)
	sparkle.anchor, sparkle.retarget = nil, nil
end

local function attach(plate, state, category)
	local frame = sparkle.frame or createSparkleFrame()
	local settings = getSettings()
	sparkle.category = category
	veil(plate)

	frame:SetParent(plate)
	local okStrata, strata = pcall(plate.GetFrameStrata, plate)
	if okStrata and type(strata) == 'string' and not isSecret(strata) then
		frame:SetFrameStrata(strata)
	end
	local okLevel, level = pcall(plate.GetFrameLevel, plate)
	if okLevel and type(level) == 'number' and not isSecret(level) then
		frame:SetFrameLevel(max(level - 1, 0))
	end
	frame:ClearAllPoints()
	frame:SetPoint('CENTER', plate, 'CENTER', 0, settings.offsetY)
	frame:SetIgnoreParentAlpha(true)

	sparkle.anchor = plate
	sparkle.state, sparkle.pending = state, nil
	sparkle.ready = state == 'ready' and 1 or 0
	sparkle.locked = state == 'locked' and 1 or 0
	sparkle.appear = 0
	for _, glint in ipairs(sparkle.glints) do
		respawnGlint(glint)
	end
	frame:Show()
end

local function proposeState(state)
	if state == sparkle.state then
		sparkle.pending = nil
		return
	end
	local now = GetTime()
	if sparkle.pending ~= state then
		sparkle.pending, sparkle.pendingSince = state, now
	elseif now - sparkle.pendingSince >= (state == 'locked' and LOCK_DELAY or STATE_DELAY) then
		sparkle.pending = nil
		sparkle.state = state
		if state == 'ready' then
			for _, glint in ipairs(sparkle.glints) do
				respawnGlint(glint, true)
			end
		end
	end
end

evaluate = function()
	if not ready or previewTimer then
		return
	end
	if interactionWindowOpen() then
		return
	end
	if not isActive() then
		release()
		return
	end

	local unit, plate, unknown = resolveTarget()
	if not unit then
		setGate(unknown == true)
		release()
		return
	end

	local settings = getSettings()
	if safeCall(UnitIsGameObject, unit) ~= true then
		setGate(false)
		release()
		if not InCombatLockdown() and isLivingUnit(unit) and not isServiceNPC(unit) then
			pauseSoftInteract('unit', safeCall(UnitGUID, unit))
		end
		return
	end

	local kind, blocked = classifySoftInteract(unit, plate)
	local wanted = (kind == 'herbs' and settings.herbs and trackingState.herbs)
		or (kind == 'ore' and settings.ore and trackingState.ore)

	setGate(wanted == true)
	if not wanted or not plate then
		release()
		return
	end

	local state = readState(unit, blocked)
	if sparkle.anchor ~= plate or sparkle.retarget or sparkle.category ~= kind then
		release()
		attach(plate, state, kind)
	else
		sparkle.category = kind
		proposeState(state)
		if veiledPlate == plate then
			veilContent(plate)
		end
	end
end

-- Poller for smooth range transitions and moving plate distance
local poller = CreateFrame('Frame')
poller:Hide()
local sinceCheck = 0
poller:SetScript('OnUpdate', function(_, elapsed)
	sinceCheck = sinceCheck + elapsed
	if sinceCheck >= POLL_INTERVAL then
		sinceCheck = 0
		if paused == 'unit' and readyToResume() and not interactionWindowOpen() then
			resumeSoftInteract()
		end
		updatePlateDistance()
		evaluate()
	end
end)

local function updatePoller()
	poller:SetShown(ready and isActive())
end

local function refreshSparkles()
	if isActive() then
		applyCVars()
	else
		release()
		restoreCVars()
		restorePlateDistance()
	end
	updatePoller()
end

-- Events
addon:OnLogin(function()
	local settings = getSettings()
	ready = true
	restorePlateDistance()
	if settings.pausedInteract ~= nil and not InCombatLockdown() then
		resumeSoftInteract()
	end
	updateTrackingState()
	if isActive() then
		applyCVars()
	end
	updatePoller()
end)

addon:RegisterEvent('PLAYER_ENTERING_WORLD', function()
	wipe(interactionTypes)
	updateTrackingState()
	if ready and isActive() and not paused and not InCombatLockdown() and not interactionWindowOpen() then
		applyCVars()
	else
		evaluate()
	end
end)

addon:RegisterEvent('MINIMAP_UPDATE_TRACKING', function()
	updateTrackingState()
	evaluate()
end)

addon:RegisterEvent('UNIT_AURA', function(_, _, unit)
	if not isSecret(unit) and unit == 'player' then
		updateTrackingState()
		evaluate()
	end
end)

addon:RegisterEvent('SPELLS_CHANGED', function()
	updateTrackingState()
	evaluate()
end)

addon:RegisterEvent('PLAYER_REGEN_DISABLED', function()
	restorePlateDistance()
	if ready and isActive() then
		setGate(false)
		release()
		pauseSoftInteract('combat')
	end
end)

addon:RegisterEvent('PLAYER_REGEN_ENABLED', function()
	if pendingCVars == 'apply' then
		applyCVars()
	elseif pendingCVars == 'restore' then
		restoreCVars()
	end
	pendingCVars = false
	if paused == 'combat' then
		resumeSoftInteract()
	end
	evaluate()
end)

addon:RegisterEvent('PLAYER_LOGOUT', function()
	restorePlateDistance()
	if not InCombatLockdown() and getSettings().pausedInteract ~= nil then
		resumeSoftInteract()
	end
end)

addon:RegisterEvent('PLAYER_SOFT_INTERACT_CHANGED', function(_, _, oldTarget, newTarget)
	if not isSecret(oldTarget) and not isSecret(newTarget) and oldTarget and newTarget and oldTarget ~= newTarget then
		sparkle.retarget = sparkle.anchor ~= nil
	end
	evaluate()
end)

addon:RegisterEvent('NAME_PLATE_UNIT_ADDED', function(_, _, unit)
	if unit then
		activeUnits[unit] = true
	end
	evaluate()
end)

addon:RegisterEvent('NAME_PLATE_UNIT_REMOVED', function(_, _, unit)
	if unit then
		activeUnits[unit] = nil
	end
	local plate = unit and getNamePlate(unit)
	if plate and plate == sparkle.anchor then
		release()
	end
end)

addon:RegisterEvent('PLAYER_INTERACTION_MANAGER_FRAME_SHOW', function(_, _, interactionType)
	interactionTypes[interactionType or '?'] = true
end)

addon:RegisterEvent('PLAYER_INTERACTION_MANAGER_FRAME_HIDE', function(_, _, interactionType)
	if interactionType ~= nil and interactionTypes[interactionType] then
		interactionTypes[interactionType] = nil
	else
		wipe(interactionTypes)
	end
	evaluate()
end)

-- Command: /colugo sparkles [test|ore|herbs|offset <y>|status] (alias: sparkle)
addon:RegisterCommand('sparkles', function(msg)
	local cmd, arg = (msg or ''):match('^%s*(%S*)%s*(.-)%s*$')
	cmd = cmd and cmd:lower() or ''
	local settings = getSettings()

	if cmd == 'test' then
		if previewTimer then
			previewTimer:Cancel()
			previewTimer = nil
		end
		unveil()
		local frame = sparkle.frame or createSparkleFrame()
		sparkle.anchor = nil
		sparkle.state, sparkle.pending = 'ready', nil
		sparkle.ready, sparkle.locked, sparkle.appear = 1, 0, 0
		for _, glint in ipairs(sparkle.glints) do
			respawnGlint(glint)
		end
		frame:SetParent(UIParent)
		frame:SetFrameStrata('LOW')
		frame:ClearAllPoints()
		frame:SetPoint('CENTER', UIParent, 'CENTER', 0, 40)
		frame:Show()
		addon:Print('Previewing sparkles for 5 seconds...')
		previewTimer = C_Timer.NewTimer(5, function()
			previewTimer = nil
			release()
			frame:Hide()
			frame:ClearAllPoints()
			evaluate()
		end)
	elseif cmd == 'herbs' then
		settings.herbs = not settings.herbs
		addon:Print('Herb sparkles:', settings.herbs and '|cff00ff00ON|r' or '|cffff5555OFF|r')
		refreshSparkles()
	elseif cmd == 'ore' or cmd == 'minerals' then
		settings.ore = not settings.ore
		addon:Print('Ore sparkles:', settings.ore and '|cff00ff00ON|r' or '|cffff5555OFF|r')
		refreshSparkles()
	elseif cmd == 'offset' or cmd == 'y' then
		local value = tonumber(arg)
		if not value then
			addon:Print('Sparkle Y offset:', settings.offsetY, '(usage: /colugo sparkles offset <number>, default ' .. DEFAULT_OFFSET_Y .. ')')
		else
			settings.offsetY = value
			addon:Print('Sparkle Y offset set to:', settings.offsetY)
			if sparkle.anchor and sparkle.frame then
				sparkle.frame:ClearAllPoints()
				sparkle.frame:SetPoint('CENTER', sparkle.anchor, 'CENTER', 0, settings.offsetY)
			end
		end
	elseif cmd == 'status' then
		updateTrackingState()
		local unit, plate = resolveTarget()
		local kind, blocked
		if unit then
			kind, blocked = classifySoftInteract(unit, plate)
		end
		local npCvar = getCVarValue('SoftTargetNameplateInteract') or '?'
		addon:Print(string.format(
			'Sparkles: %s | Herbs: %s (Find Herbs: %s) | Ore: %s (Find Minerals: %s) | OffsetY: %d',
			settings.enabled and 'ON' or 'OFF',
			settings.herbs and 'ON' or 'OFF',
			trackingState.herbs and 'active' or 'off',
			settings.ore and 'ON' or 'OFF',
			trackingState.ore and 'active' or 'off',
			settings.offsetY
		))
		addon:Print(string.format(
			'SoftInteract: %s | Plate: %s | Kind: %s%s | Gate: %s | Paused: %s',
			unit and 'yes' or 'no',
			(plate and plate:IsShown()) and 'shown' or (plate and 'hidden' or 'none'),
			kind or 'none',
			blocked and ' (blocked)' or '',
			tostring(npCvar),
			tostring(paused or 'no')
		))
	else
		settings.enabled = not settings.enabled
		addon:Print('Sparkles:', settings.enabled and '|cff00ff00ON|r' or '|cffff5555OFF|r')
		refreshSparkles()
	end
end, {
	aliases = { 'sparkle' },
	usage = '[test herbs ore offset status]',
	description = 'Toggle gathering node sparkles',
})
