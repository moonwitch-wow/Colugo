local _, addon = ...

-- Modernized CVar defaults (merged from Eavu + Inomena for WoW Forever / Modern clients).
-- Applied once per version (tracked in ColugoDB.cvarsVersion); use /cvars or /colugo cvars to re-apply.
-- `outlineModeShowLootEffectWhenDisabled` (quest/loot sparkles) is actively kept enabled on login
-- and after graphics preset changes, since presets reset it back to 0.

local CVARS_VERSION = 2

local CVARS = {
	-- Controls & Camera
	deselectOnClick = 1,
	autoClearAFK = 1,
	interactOnLeftClick = 0,
	lootUnderMouse = 1,
	autoLootDefault = 1,
	rawMouseEnable = 1,
	cameraDistanceMaxZoomFactor = 2.6,
	autoDismount = 1,
	autoStand = 1,

	-- Combat & Action Bars
	autoSelfCast = 1,
	autoUnshift = 1,
	ActionButtonUseKeyDown = 1,
	AutoPushSpellToActionBar = 0,
	lossOfControl = 1,
	SpellQueueWindow = 200,

	-- Social & Chat
	profanityFilter = 0,
	guildMemberNotify = 1,
	whisperMode = 'inline',
	chatMouseScroll = 1,
	wholeChatWindowClickable = 1,
	removeChatDelay = 1,

	-- UI, Graphics & QoL
	showTutorials = 0,
	instantQuestText = 1,
	UberTooltips = 1,
	minimapTrackingShowAll = 1,
	outlineModeShowLootEffectWhenDisabled = 1,
	ffxDeath = 1,
	maxFPSBk = 30,
	Sound_EnableErrorSpeech = 0,
	screenshotFormat = 'png',
	screenshotQuality = 10,
	scriptErrors = 1,
	taintLog = 0,
}

local WATCHED_SPARKLE_CVARS = {
	graphicsquality = true,
	raidgraphicsquality = true,
	outlinemodeshowlooteffectwhendisabled = true,
}

local guardingLootSparkles = false
local sparkleCheckPending = false

local function getCVarCompat(key)
	if C_CVar and C_CVar.GetCVar then
		return C_CVar.GetCVar(key)
	elseif GetCVar then
		return GetCVar(key)
	end
end

local function setCVarCompat(key, value)
	if C_CVar and C_CVar.SetCVar then
		pcall(C_CVar.SetCVar, key, value)
	elseif SetCVar then
		pcall(SetCVar, key, value)
	end
end

local function ensureLootSparkles()
	sparkleCheckPending = false
	if InCombatLockdown() then
		addon:Defer(ensureLootSparkles)
		return
	end

	local current = getCVarCompat('outlineModeShowLootEffectWhenDisabled')
	if current ~= nil and tostring(current) ~= '1' then
		guardingLootSparkles = true
		setCVarCompat('outlineModeShowLootEffectWhenDisabled', 1)
		guardingLootSparkles = false
	end
end

local function applyCVars(verbose, markApplied)
	if InCombatLockdown() then
		if verbose then
			addon:Print('Cannot apply CVars in combat.')
		else
			addon:Defer(applyCVars, verbose, markApplied)
		end
		return
	end

	local applied = 0
	guardingLootSparkles = true
	for key, value in pairs(CVARS) do
		if getCVarCompat(key) ~= nil then
			setCVarCompat(key, value)
			applied = applied + 1
		end
	end
	guardingLootSparkles = false

	if markApplied then
		ColugoDB = ColugoDB or {}
		ColugoDB.cvarsApplied = true
		ColugoDB.cvarsVersion = CVARS_VERSION
	end

	if verbose then
		addon:Print('Applied ' .. applied .. ' Colugo CVars.')
	end
end

addon:OnLogin(function()
	ColugoDB = ColugoDB or {}
	if not ColugoDB.cvarsApplied or (ColugoDB.cvarsVersion or 0) < CVARS_VERSION then
		applyCVars(true, true)
	end

	ensureLootSparkles()
	if C_Timer and C_Timer.After then
		C_Timer.After(2, ensureLootSparkles)
	end
end)

addon:RegisterEvent('CVAR_UPDATE', function(_, _, cvarName)
	if guardingLootSparkles or not cvarName then
		return
	end
	if WATCHED_SPARKLE_CVARS[cvarName:lower()] and not sparkleCheckPending then
		sparkleCheckPending = true
		if C_Timer and C_Timer.After then
			C_Timer.After(0.1, ensureLootSparkles)
		else
			ensureLootSparkles()
		end
	end
end)

addon:RegisterCommand('cvars', function()
	applyCVars(true, true)
end, {
	slash = true,
	description = 'Apply Colugo CVar defaults',
})
