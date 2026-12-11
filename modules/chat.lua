local _, addon = ...

-- ElvUI / ToxiUI safe chat tab configuration:
-- Configures tabs, message groups, channels, and class-colored names,
-- leaving fonts, textures, alpha, and panel layout to ElvUI/ToxiUI.

local CHAT_TABS = {
	-- ChatFrame1 (General / Trade / World / System)
	{
		index = 1,
		name = 'Gen',
		keepChannels = true,
		channels = {
			'General',
			'Trade',
			'LocalDefense',
			'LookingForGroup',
			'Services',
			'NewcomerChat',
		},
		groups = {
			'SYSTEM',
			'SYSTEM_NOMENU',
			'SAY',
			'EMOTE',
			'YELL',
			'ERRORS',
			'CHANNEL',
			'ACHIEVEMENT',
			'MONSTER_SAY',
			'MONSTER_YELL',
			'MONSTER_EMOTE',
			'MONSTER_WHISPER',
			'MONSTER_BOSS_EMOTE',
			'MONSTER_BOSS_WHISPER',
			'ENCOUNTER_EVENT',
			'BG_HORDE',
			'BG_ALLIANCE',
			'BG_NEUTRAL',
			'PING',
		},
	},
	-- ChatFrame2 (Combat Log - Blizzard hardwires frame 2)
	{
		index = 2,
		name = 'Log',
		isCombatLog = true,
	},
	-- Additional docked tabs (created after ChatFrame2; ChatFrame3 is Voice)
	{
		name = 'Gld',
		groups = {
			'GUILD',
			'OFFICER',
			'GUILD_ACHIEVEMENT',
			'GUILD_ITEM_LOOTED',
			'GUILD_DISCORD',
		},
	},
	{
		name = 'Grp',
		groups = {
			'PARTY',
			'PARTY_LEADER',
			'RAID',
			'RAID_LEADER',
			'RAID_WARNING',
			'INSTANCE_CHAT',
			'INSTANCE_CHAT_LEADER',
			'BG_HORDE',
			'BG_ALLIANCE',
			'BG_NEUTRAL',
			'MONSTER_BOSS_EMOTE',
			'MONSTER_BOSS_WHISPER',
			'TARGETICONS',
			'PING',
		},
	},
	{
		name = 'Tell',
		groups = {
			'WHISPER',
			'WHISPER_INFORM',
			'BN_WHISPER',
			'BN_WHISPER_INFORM',
			'BN_INLINE_TOAST_ALERT',
			'BN_WHISPER_PLAYER_OFFLINE',
			'AFK',
			'DND',
			'IGNORED',
		},
	},
	{
		name = 'Loot',
		groups = {
			'LOOT',
			'CURRENCY',
			'MONEY',
			'SKILL',
			'COMBAT_XP_GAIN',
			'COMBAT_HONOR_GAIN',
			'COMBAT_FACTION_CHANGE',
			'TRADESKILLS',
			'OPENING',
			'PET_INFO',
			'COMBAT_MISC_INFO',
		},
	},
}

local CLASS_COLOR_GROUPS = {
	'SAY',
	'EMOTE',
	'YELL',
	'WHISPER',
	'PARTY',
	'PARTY_LEADER',
	'RAID',
	'RAID_LEADER',
	'RAID_WARNING',
	'INSTANCE_CHAT',
	'INSTANCE_CHAT_LEADER',
	'GUILD',
	'OFFICER',
	'ACHIEVEMENT',
	'GUILD_ACHIEVEMENT',
	'CHANNEL1',
	'CHANNEL2',
	'CHANNEL3',
	'CHANNEL4',
	'CHANNEL5',
	'CHANNEL6',
	'CHANNEL7',
	'CHANNEL8',
	'CHANNEL9',
	'CHANNEL10',
}

local function removeAllMessageGroups(chatFrame)
	if chatFrame.RemoveAllMessageGroups then
		chatFrame:RemoveAllMessageGroups()
	elseif ChatFrame_RemoveAllMessageGroups then
		ChatFrame_RemoveAllMessageGroups(chatFrame)
	end
end

local function removeAllChannels(chatFrame)
	if chatFrame.RemoveAllChannels then
		chatFrame:RemoveAllChannels()
	elseif ChatFrame_RemoveAllChannels then
		ChatFrame_RemoveAllChannels(chatFrame)
	end
end

local function addMessageGroup(chatFrame, group)
	if ChatTypeGroup and not ChatTypeGroup[group] then
		return
	end

	if chatFrame.AddMessageGroup then
		chatFrame:AddMessageGroup(group)
	elseif ChatFrame_AddMessageGroup then
		ChatFrame_AddMessageGroup(chatFrame, group)
	end
end

local function addChannel(chatFrame, channel)
	if chatFrame.AddChannel then
		chatFrame:AddChannel(channel)
	elseif ChatFrame_AddChannel then
		ChatFrame_AddChannel(chatFrame, channel)
	end
end

local function enableClassColors()
	for _, group in ipairs(CLASS_COLOR_GROUPS) do
		if ToggleChatColorNamesByClassGroup then
			ToggleChatColorNamesByClassGroup(true, group)
		elseif SetChatColorNameByClass then
			SetChatColorNameByClass(group, true)
		end
	end
end

local function setupTab(info, fontSize)
	local chatFrame
	if info.index then
		chatFrame = _G['ChatFrame' .. info.index]
		if chatFrame and info.name then
			FCF_SetWindowName(chatFrame, info.name)
		end
	else
		chatFrame = FCF_OpenNewWindow(info.name, true)
	end

	if not chatFrame then
		return
	end

	-- Preserve existing font size (FCF_ResetChatWindows / FCF_OpenNewWindow reset it to Blizzard's default)
	if fontSize and fontSize > 0 then
		FCF_SetChatWindowFontSize(nil, chatFrame, fontSize)
	end

	-- Leave Blizzard's Combat Log filters intact; only rename/dock/restore size
	if info.isCombatLog then
		return
	end

	removeAllMessageGroups(chatFrame)

	if not info.keepChannels then
		removeAllChannels(chatFrame)
	end

	if info.groups then
		for _, group in ipairs(info.groups) do
			addMessageGroup(chatFrame, group)
		end
	end

	if info.channels then
		for _, channel in ipairs(info.channels) do
			addChannel(chatFrame, channel)
		end
	end

	-- Ensure tab stays docked in the main chat panel (ElvUI/ToxiUI left dock)
	if info.index ~= 1 and FCF_DockFrame and not chatFrame.isDocked then
		FCF_DockFrame(chatFrame)
	end
end

local function resetChat(msg)
	if InCombatLockdown() then
		addon:Print('Cannot reset chat frames in combat.')
		return
	end

	-- Snapshot current font size before FCF_ResetChatWindows wipes it (or allow `/colugo chat <size>`)
	local fontSize = tonumber((msg or ''):match('%d+'))
	if not fontSize or fontSize <= 0 then
		local _, currentSize = FCF_GetChatWindowInfo(1)
		if currentSize and currentSize > 0 then
			fontSize = currentSize
		elseif DEFAULT_CHAT_FRAME then
			local _, actualSize = DEFAULT_CHAT_FRAME:GetFont()
			fontSize = actualSize and math.floor(actualSize + 0.5)
		end
	end

	FCF_ResetChatWindows()

	-- Close extra windows (leave ChatFrame1 General and ChatFrame2 Combat Log open)
	local maxWindows = (Constants and Constants.ChatFrameConstants and Constants.ChatFrameConstants.MaxChatWindows)
		or NUM_CHAT_WINDOWS
		or 10
	for index = 3, maxWindows do
		local frame = _G['ChatFrame' .. index]
		if frame and frame ~= VoiceTranscriptionFrame then
			FCF_Close(frame)
		end
	end

	for _, info in ipairs(CHAT_TABS) do
		setupTab(info, fontSize)
	end

	enableClassColors()
	FCF_SelectDockFrame(DEFAULT_CHAT_FRAME)

	-- Let ElvUI / ToxiUI re-style and re-snap all chat tabs into its panel layout
	local E = _G.ElvUI and _G.ElvUI[1]
	local CH = E and E:GetModule('Chat', true)
	if CH then
		if CH.SetupChat then
			CH:SetupChat()
		elseif CH.PositionChats then
			CH:PositionChats()
		end
	end

	addon:Print('Chat tabs configured (Gen, Log, Gld, Grp, Tell, Loot).')
end

addon:RegisterCommand('chat', resetChat, {
	aliases = { 'chatreset' },
	slash = { '/chatreset' },
	usage = '[fontSize]',
	description = 'Reset and configure Colugo chat tabs',
})
