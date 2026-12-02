local _, addon = ...

-- Sparkly gathering nodes for WoW Forever / Modern clients:
-- Anchors an animated golden loot-sparkle cluster onto the `softinteract` nameplate
-- whenever you approach a herb with Find Herbs active (and optionally ore with Find Minerals).

local FIND_HERBS_TEXTURE = 133939 -- INV_Misc_Flower_02
local FIND_MINERALS_TEXTURE = 136025 -- Spell_Nature_Earthquake
local FIND_HERBS_SPELL_ID = 2383
local FIND_MINERALS_SPELL_ID = 2580

-- Classic / Forever / TBC herb names (backup alongside soft-target icon detection)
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
	['Dragon\'s Teeth'] = true,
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
}

local function isSecret(value)
	return issecretvalue and issecretvalue(value)
end

local function getSettings()
	ColugoDB = ColugoDB or {}
	if type(ColugoDB.sparkles) ~= 'table' then
		ColugoDB.sparkles = {
			enabled = true,
			herbs = true,
			ore = true,
		}
	end
	return ColugoDB.sparkles
end

-- Tracking state cache
local trackingState = {
	herbs = false,
	ore = false,
}

local function updateTrackingState()
	trackingState.herbs = false
	trackingState.ore = false

	if not C_Minimap or not C_Minimap.GetNumTrackingTypes then
		return
	end

	local herbsSpellName = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(FIND_HERBS_SPELL_ID)
	local mineralsSpellName = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(FIND_MINERALS_SPELL_ID)

	for index = 1, C_Minimap.GetNumTrackingTypes() do
		local info = C_Minimap.GetTrackingInfo(index)
		if type(info) == 'table' and info.active then
			local tex = info.texture
			local name = info.name
			if tex == FIND_HERBS_TEXTURE
				or (herbsSpellName and name == herbsSpellName)
				or (name and name:lower():find('herb', 1, true))
			then
				trackingState.herbs = true
			elseif tex == FIND_MINERALS_TEXTURE
				or (mineralsSpellName and name == mineralsSpellName)
				or (name and name:lower():find('mineral', 1, true))
			then
				trackingState.ore = true
			end
		end
	end
end

-- Inspect the soft-interact target to see if it's a herb or ore node
local function classifySoftInteract(plate)
	-- 1. Check Blizzard's soft-target cursor icon (catches any custom/localized herbs & veins too)
	local icon = plate and plate.UnitFrame and plate.UnitFrame.SoftTargetFrame and plate.UnitFrame.SoftTargetFrame.Icon
	if icon then
		local atlas = icon.GetAtlas and icon:GetAtlas()
		if atlas and not isSecret(atlas) and type(atlas) == 'string' then
			local lower = atlas:lower()
			if lower:find('herb', 1, true) then
				return 'herbs'
			elseif lower:find('mine', 1, true) or lower:find('pick', 1, true) then
				return 'ore'
			end
		end

		local tex = icon.GetTexture and icon:GetTexture()
		if tex and not isSecret(tex) and type(tex) == 'string' then
			local lower = tex:lower()
			if lower:find('herb', 1, true) then
				return 'herbs'
			elseif lower:find('mine', 1, true) then
				return 'ore'
			end
		end
	end

	-- 2. Check GameObject name against our herb/ore tables
	local name = UnitName('softinteract')
	if name and not isSecret(name) then
		if HERB_NAMES[name] then
			return 'herbs'
		elseif ORE_NAMES[name] then
			return 'ore'
		end
	end

	return nil
end

-- Build the animated loot-sparkle cluster
local sparkleFrame

local SPARKLE_SPECS = {
	{ x = 0,   y = -6,  size = 24, delay = 0.00, dur = 1.15, rise = 22, r = 1.00, g = 0.94, b = 0.58 },
	{ x = -14, y = -10, size = 18, delay = 0.22, dur = 1.05, rise = 18, r = 1.00, g = 0.98, b = 0.80 },
	{ x = 15,  y = -8,  size = 20, delay = 0.45, dur = 1.20, rise = 20, r = 1.00, g = 0.90, b = 0.45 },
	{ x = -8,  y = 2,   size = 16, delay = 0.65, dur = 0.95, rise = 16, r = 1.00, g = 1.00, b = 0.90 },
	{ x = 10,  y = 4,   size = 17, delay = 0.85, dur = 1.10, rise = 18, r = 1.00, g = 0.92, b = 0.50 },
	{ x = -20, y = -2,  size = 14, delay = 0.35, dur = 1.00, rise = 15, r = 1.00, g = 0.95, b = 0.68 },
	{ x = 21,  y = -1,  size = 15, delay = 0.72, dur = 1.08, rise = 17, r = 1.00, g = 0.95, b = 0.68 },
	{ x = -3,  y = -14, size = 19, delay = 0.52, dur = 1.25, rise = 24, r = 1.00, g = 0.97, b = 0.76 },
	{ x = 6,   y = -12, size = 14, delay = 0.12, dur = 0.98, rise = 19, r = 1.00, g = 1.00, b = 0.92 },
}

local function createSparkleFrame()
	if sparkleFrame then
		return sparkleFrame
	end

	local frame = CreateFrame('Frame', 'ColugoSparkleFrame', UIParent)
	frame:SetSize(72, 72)
	frame:SetFrameStrata('LOW')
	frame:EnableMouse(false)
	frame:SetIgnoreParentAlpha(true)
	frame:Hide()

	-- Subtle pulsing ambient glow behind the stars
	local glow = frame:CreateTexture(nil, 'BACKGROUND')
	glow:SetTexture([[Interface\Cooldown\starburst]])
	glow:SetBlendMode('ADD')
	glow:SetSize(56, 56)
	glow:SetPoint('CENTER', frame, 'CENTER', 0, -4)
	glow:SetVertexColor(1.0, 0.92, 0.50, 0.28)

	local glowAnim = glow:CreateAnimationGroup()
	glowAnim:SetLooping('BOUNCE')

	local glowAlpha = glowAnim:CreateAnimation('Alpha')
	glowAlpha:SetFromAlpha(0.14)
	glowAlpha:SetToAlpha(0.36)
	glowAlpha:SetDuration(0.9)
	glowAlpha:SetSmoothing('IN_OUT')

	local glowSpin = glowAnim:CreateAnimation('Rotation')
	glowSpin:SetDegrees(45)
	glowSpin:SetDuration(1.8)

	frame.animGroups = { glowAnim }

	-- Individual rising & twinkling sparkle stars
	for _, spec in ipairs(SPARKLE_SPECS) do
		local star = frame:CreateTexture(nil, 'OVERLAY')
		star:SetTexture([[Interface\Cooldown\star4]])
		star:SetBlendMode('ADD')
		star:SetSize(spec.size, spec.size)
		star:SetPoint('CENTER', frame, 'CENTER', spec.x, spec.y)
		star:SetVertexColor(spec.r, spec.g, spec.b, 1)
		star:SetAlpha(0)

		local ag = star:CreateAnimationGroup()
		ag:SetLooping('REPEAT')

		local half = spec.dur * 0.5
		local halfRise = spec.rise * 0.5

		-- Phase 1: fade in, pop up, rise halfway
		local fadeIn = ag:CreateAnimation('Alpha')
		fadeIn:SetFromAlpha(0)
		fadeIn:SetToAlpha(0.95)
		fadeIn:SetStartDelay(spec.delay)
		fadeIn:SetDuration(half)
		fadeIn:SetOrder(1)
		fadeIn:SetSmoothing('OUT')

		local move1 = ag:CreateAnimation('Translation')
		move1:SetOffset(0, halfRise)
		move1:SetStartDelay(spec.delay)
		move1:SetDuration(half)
		move1:SetOrder(1)

		local grow = ag:CreateAnimation('Scale')
		grow:SetScaleFrom(0.35, 0.35)
		grow:SetScaleTo(1.15, 1.15)
		grow:SetStartDelay(spec.delay)
		grow:SetDuration(half)
		grow:SetOrder(1)
		grow:SetSmoothing('OUT')

		local spin1 = ag:CreateAnimation('Rotation')
		spin1:SetDegrees(45)
		spin1:SetStartDelay(spec.delay)
		spin1:SetDuration(half)
		spin1:SetOrder(1)

		-- Phase 2: fade out, shrink, finish rising
		local fadeOut = ag:CreateAnimation('Alpha')
		fadeOut:SetFromAlpha(0.95)
		fadeOut:SetToAlpha(0)
		fadeOut:SetDuration(half)
		fadeOut:SetOrder(2)
		fadeOut:SetSmoothing('IN')

		local move2 = ag:CreateAnimation('Translation')
		move2:SetOffset(0, halfRise)
		move2:SetDuration(half)
		move2:SetOrder(2)

		local shrink = ag:CreateAnimation('Scale')
		shrink:SetScaleFrom(1.15, 1.15)
		shrink:SetScaleTo(0.4, 0.4)
		shrink:SetDuration(half)
		shrink:SetOrder(2)
		shrink:SetSmoothing('IN')

		local spin2 = ag:CreateAnimation('Rotation')
		spin2:SetDegrees(45)
		spin2:SetDuration(half)
		spin2:SetOrder(2)

		table.insert(frame.animGroups, ag)
	end

	frame:SetScript('OnShow', function(self)
		for _, ag in ipairs(self.animGroups) do
			ag:Play()
		end
	end)

	frame:SetScript('OnHide', function(self)
		for _, ag in ipairs(self.animGroups) do
			ag:Stop()
		end
	end)

	sparkleFrame = frame
	return frame
end

local previewTimer

local function hideSparkles()
	if previewTimer then
		return
	end
	if sparkleFrame and sparkleFrame:IsShown() then
		sparkleFrame:Hide()
		sparkleFrame:ClearAllPoints()
	end
end

local function updateSparkles()
	if previewTimer then
		return
	end

	local settings = getSettings()
	if not settings.enabled then
		hideSparkles()
		return
	end

	if not UnitExists('softinteract') then
		hideSparkles()
		return
	end

	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit('softinteract')
	if not plate then
		hideSparkles()
		return
	end

	local kind = classifySoftInteract(plate)
	local shouldShow = (kind == 'herbs' and settings.herbs and trackingState.herbs)
		or (kind == 'ore' and settings.ore and trackingState.ore)

	if not shouldShow then
		hideSparkles()
		return
	end

	local frame = createSparkleFrame()
	frame:ClearAllPoints()
	-- Anchor slightly below the nameplate center so the sparkles sit right over the herb/node
	frame:SetPoint('CENTER', plate, 'CENTER', 0, -18)
	frame:Show()
end

-- Soft-target CVars required for WoW to attach softinteract nameplates to herbs & veins
local SPARKLE_CVARS = {
	SoftTargetInteract = 3,
	SoftTargetInteractArc = 2,
	SoftTargetInteractRangeIsHard = 0,
	SoftTargetIconGameObject = 1,
	SoftTargetLowPriorityIcons = 1,
}

local function applySoftTargetCVars()
	local settings = getSettings()
	if not settings.enabled or not C_CVar or not C_CVar.SetCVar then
		return
	end

	for key, value in pairs(SPARKLE_CVARS) do
		if C_CVar.GetCVar(key) ~= nil then
			C_CVar.SetCVar(key, value)
		end
	end
end

addon:OnLogin(function()
	applySoftTargetCVars()
	updateTrackingState()
	updateSparkles()
end)

addon:RegisterEvent('PLAYER_ENTERING_WORLD', function()
	updateTrackingState()
	updateSparkles()
end)

addon:RegisterEvent('MINIMAP_UPDATE_TRACKING', function()
	updateTrackingState()
	updateSparkles()
end)

addon:RegisterEvent('PLAYER_SOFT_INTERACT_CHANGED', function()
	updateSparkles()
	-- Sometimes the softinteract nameplate attaches on the next frame
	if UnitExists('softinteract') and C_Timer and C_Timer.After then
		C_Timer.After(0, updateSparkles)
	end
end)

addon:RegisterEvent('NAME_PLATE_UNIT_ADDED', function(_, _, unit)
	if unit == 'softinteract' then
		updateSparkles()
	end
end)

addon:RegisterEvent('NAME_PLATE_UNIT_REMOVED', function(_, _, unit)
	if unit == 'softinteract' then
		hideSparkles()
	end
end)

-- Slash command: /sparkles [test|ore|herbs|status]
addon:RegisterSlash('/sparkles', '/sparkle', function(msg)
	local cmd = (msg or ''):match('^%s*(%S*)')
	cmd = cmd and cmd:lower() or ''
	local settings = getSettings()

	if cmd == 'test' then
		if previewTimer then
			previewTimer:Cancel()
			previewTimer = nil
		end
		local frame = createSparkleFrame()
		frame:ClearAllPoints()
		frame:SetPoint('CENTER', UIParent, 'CENTER', 0, 40)
		frame:Show()
		addon:Print('Previewing sparkles for 5 seconds...')
		previewTimer = C_Timer.NewTimer(5, function()
			previewTimer = nil
			hideSparkles()
			updateSparkles()
		end)
	elseif cmd == 'herbs' then
		settings.herbs = not settings.herbs
		addon:Print('Herb sparkles:', settings.herbs and '|cff00ff00ON|r' or '|cffff5555OFF|r')
		updateSparkles()
	elseif cmd == 'ore' or cmd == 'minerals' then
		settings.ore = not settings.ore
		addon:Print('Ore sparkles:', settings.ore and '|cff00ff00ON|r' or '|cffff5555OFF|r')
		updateSparkles()
	elseif cmd == 'status' then
		updateTrackingState()
		addon:Print(string.format(
			'Sparkles: %s | Herbs: %s (Find Herbs: %s) | Ore: %s (Find Minerals: %s)',
			settings.enabled and 'ON' or 'OFF',
			settings.herbs and 'ON' or 'OFF',
			trackingState.herbs and 'active' or 'off',
			settings.ore and 'ON' or 'OFF',
			trackingState.ore and 'active' or 'off'
		))
	else
		settings.enabled = not settings.enabled
		if settings.enabled then
			applySoftTargetCVars()
		end
		addon:Print('Sparkles:', settings.enabled and '|cff00ff00ON|r' or '|cffff5555OFF|r')
		updateSparkles()
	end
end)
