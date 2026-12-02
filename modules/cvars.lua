local _, addon = ...

-- Modernized CVar defaults (merged from Eavu + Inomena for WoW Forever / Modern clients).
-- Leaves sound volumes, nameplates, mouseover cast, and ElvUI/ToxiUI settings untouched.

local CVARS = {
	-- Controls & Camera
	deselectOnClick = 1,
	autoClearAFK = 1,
	interactOnLeftClick = 0,
	lootUnderMouse = 1,
	autoLootDefault = 1,
	rawMouseEnable = 1,
	cameraDistanceMaxZoomFactor = 2.6,

	-- Combat & Action Bars
	autoSelfCast = 1,
	autoUnshift = 1,
	ActionButtonUseKeyDown = 1,
	AutoPushSpellToActionBar = 0,
	lossOfControl = 1,

	-- Social & Chat
	profanityFilter = 0,
	guildMemberNotify = 1,
	whisperMode = 'inline',
	chatMouseScroll = 1,
	wholeChatWindowClickable = 1,
	removeChatDelay = 1,

	-- UI & QoL
	showTutorials = 0,
	UberTooltips = 1,
	minimapTrackingShowAll = 1,
	outlineModeShowLootEffectWhenDisabled = 1,
	screenshotFormat = 'png',
	screenshotQuality = 10,
	scriptErrors = 1,
	taintLog = 0,
}

local function applyCVars(verbose)
	if not C_CVar or not C_CVar.SetCVar then
		return
	end

	local applied = 0
	for key, value in pairs(CVARS) do
		if C_CVar.GetCVar(key) ~= nil then
			C_CVar.SetCVar(key, value)
			applied = applied + 1
		end
	end

	if verbose then
		addon:Print('Applied ' .. applied .. ' Colugo CVars.')
	end
end

addon:OnLogin(function()
	applyCVars(false)
end)

addon:RegisterSlash('/cvars', function()
	applyCVars(true)
end)
