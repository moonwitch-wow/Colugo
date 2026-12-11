local _, addon = ...

-- Smart Fishing (adapted from Inomena, with ElvUI + Blizzard action bar support):
-- While channeling Fishing, temporarily emphasizes SFX sound and overrides your
-- Fishing hotkey to INTERACTTARGET so one key both casts and reels in the bobber.

local FISHING_CVARS = {
	Sound_EnableSFX = 1,
	Sound_MasterVolume = 1,
	Sound_MusicVolume = 0,
	Sound_AmbienceVolume = 0,
	Sound_SFXVolume = 1,

	SoftTargetInteract = 3,
	SoftTargetInteractArc = 2,
	SoftTargetInteractRange = 30,
	SoftTargetIconInteract = 1,
	SoftTargetIconGameObject = 1,
}

local FISHING_SPELLS = {
	[7620] = true,    -- Apprentice Fishing (Forever / Classic)
	[7731] = true,    -- Journeyman Fishing (Forever / Classic)
	[7732] = true,    -- Expert Fishing (Forever / Classic)
	[18248] = true,   -- Artisan Fishing (Forever / Classic)
	[33095] = true,   -- Master Fishing (TBC)
	[51294] = true,   -- Grand Master Fishing (Wrath)
	[88868] = true,   -- Illustrious Grand Master Fishing (Cataclysm)
	[110410] = true,  -- Zen Master Fishing (MoP)
	[131474] = true,  -- Fishing (Modern cast)
	[131476] = true,  -- Fishing (Modern cast variant)
	[131490] = true,  -- Fishing (Modern channel)
	[295727] = true,  -- Compressed Ocean Fishing
	[377895] = true,  -- Ice Fishing
}

local function getSpellNameCompat(spellID)
	if C_Spell and C_Spell.GetSpellName then
		return C_Spell.GetSpellName(spellID)
	elseif GetSpellInfo then
		return GetSpellInfo(spellID)
	end
end

local function isFishingSpell(spellID)
	if not spellID then
		return false
	end
	if FISHING_SPELLS[spellID] then
		return true
	end
	local fishingName = getSpellNameCompat(7620) or getSpellNameCompat(131474)
	local castName = getSpellNameCompat(spellID)
	if fishingName and castName and castName == fishingName then
		return true
	end
	return false
end

local handler = CreateFrame('Frame', 'ColugoFishingHandler', UIParent, 'SecureHandlerStateTemplate, SecureHandlerAttributeTemplate')
handler:SetAttribute('_onattributechanged', [[
	if name == 'state-combat' and value == 'clear' then
		self:ClearBindings()
	end
]])
RegisterStateDriver(handler, 'combat', '[combat] clear; noop')

local storedCVars = {}
local isFishing = false
local activeFishingSpell

local function getCVarCompat(name)
	if C_CVar and C_CVar.GetCVar then
		return C_CVar.GetCVar(name)
	elseif GetCVar then
		return GetCVar(name)
	end
end

local function setCVarCompat(name, value)
	if C_CVar and C_CVar.SetCVar then
		C_CVar.SetCVar(name, value)
	elseif SetCVar then
		SetCVar(name, value)
	end
end

local function restoreCVars()
	for name, value in pairs(storedCVars) do
		addon:Defer(setCVarCompat, name, value)
		storedCVars[name] = nil
	end
end

local function isFishingAction(actionSlot)
	if not actionSlot then
		return false
	end

	local actionType, actionID = GetActionInfo(actionSlot)
	if actionType == 'spell' then
		return actionID == activeFishingSpell or isFishingSpell(actionID)
	elseif actionType == 'macro' and GetMacroSpell then
		local macroSpellID = GetMacroSpell(actionID)
		return macroSpellID and (macroSpellID == activeFishingSpell or isFishingSpell(macroSpellID))
	end
	return false
end

local function bindKeysForCommand(bindingCommand)
	if not bindingCommand then
		return
	end

	local key1, key2 = GetBindingKey(bindingCommand)
	if key1 then
		SetOverrideBinding(handler, true, key1, 'INTERACTTARGET')
	end
	if key2 then
		SetOverrideBinding(handler, true, key2, 'INTERACTTARGET')
	end
end

local function overrideFishingKeys()
	if InCombatLockdown() then
		return
	end

	-- 1. Check ElvUI action bars if loaded
	local E = _G.ElvUI and _G.ElvUI[1]
	local AB = E and E:GetModule('ActionBars', true)
	if AB and AB.handledBars then
		for _, bar in pairs(AB.handledBars) do
			if bar and bar.buttons then
				for index, button in ipairs(bar.buttons) do
					local slot = button._state_action or (button.GetAttribute and button:GetAttribute('action'))
					if isFishingAction(slot) then
						local cmd = button.keyBoundTarget
							or (bar.bindButtons and (bar.bindButtons .. index))
							or (button:GetName() and ('CLICK ' .. button:GetName() .. ':LeftButton'))
						bindKeysForCommand(cmd)
					end
				end
			end
		end
	end

	-- 2. Check standard Blizzard action bars
	local barNames = (ActionButtonUtil and ActionButtonUtil.ActionBarButtonNames) or {
		'ActionButton',
		'MultiBarBottomLeftButton',
		'MultiBarBottomRightButton',
		'MultiBarRightButton',
		'MultiBarLeftButton',
	}
	local numButtons = NUM_ACTIONBAR_BUTTONS or 12

	for _, barName in ipairs(barNames) do
		for index = 1, numButtons do
			local button = _G[barName .. index]
			if button and isFishingAction(button.action) then
				bindKeysForCommand(button.bindingAction)
			end
		end
	end
end

local function stopFishing()
	if not isFishing then
		return
	end

	isFishing = false
	restoreCVars()

	if not InCombatLockdown() then
		ClearOverrideBindings(handler)
	end

	addon:UnregisterEvent('PLAYER_LOGOUT', restoreCVars)
end

local function startFishing()
	if not isFishing then
		isFishing = true
		for name, value in pairs(FISHING_CVARS) do
			if getCVarCompat(name) ~= nil then
				storedCVars[name] = getCVarCompat(name)
				addon:Defer(setCVarCompat, name, value)
			end
		end
		addon:RegisterEvent('PLAYER_LOGOUT', restoreCVars)
	end

	overrideFishingKeys()
end

local unitFrame = CreateFrame('Frame')
unitFrame:RegisterUnitEvent('UNIT_SPELLCAST_CHANNEL_START', 'player')
unitFrame:RegisterUnitEvent('UNIT_SPELLCAST_CHANNEL_STOP', 'player')
unitFrame:SetScript('OnEvent', function(_, event, _, _, spellID)
	if event == 'UNIT_SPELLCAST_CHANNEL_START' then
		if isFishingSpell(spellID) then
			startFishing()
		end
	elseif event == 'UNIT_SPELLCAST_CHANNEL_STOP' then
		if isFishing or isFishingSpell(spellID) then
			stopFishing()
		end
	end
end)

addon:RegisterEvent('UNIT_SPELLCAST_SENT', function(_, _, unit, _, _, spellID)
	if unit == 'player' and isFishingSpell(spellID) then
		activeFishingSpell = spellID
	end
end)
