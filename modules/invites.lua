local _, addon = ...

-- Friend & guild invite automation (adapted from Inomena):
-- Auto-accepts party invites from Battle.net friends, friends list, and guildies (when not in queue),
-- invites friends/guildies who whisper "inv" or "invite", and auto-confirms friend-led role checks.

local function isSecret(value)
	return issecretvalue and issecretvalue(value)
end

local function isFriend(guid)
	if not guid or isSecret(guid) then
		return false
	end

	-- Battle.net friends
	if C_BattleNet and C_BattleNet.GetAccountInfoByGUID and C_BattleNet.GetAccountInfoByGUID(guid) then
		return true
	end

	-- Online guild members
	if IsInGuild and IsInGuild() and GetNumGuildMembers then
		for index = 1, GetNumGuildMembers() do
			local _, _, _, _, _, _, _, _, isOnline, _, _, _, _, _, _, _, memberGUID = GetGuildRosterInfo(index)
			if isOnline and memberGUID == guid then
				return true
			end
		end
	end

	-- Realm friends
	if C_FriendList and C_FriendList.GetNumFriends then
		for index = 1, C_FriendList.GetNumFriends() do
			local friendInfo = C_FriendList.GetFriendInfoByIndex(index)
			if friendInfo and friendInfo.guid == guid then
				return true
			end
		end
	end

	return false
end

local function isQueued()
	return (QueueStatusButton and QueueStatusButton:IsVisible())
		or (QueueStatusMinimapButton and QueueStatusMinimapButton:IsVisible())
		or (MiniMapLFGFrame and MiniMapLFGFrame:IsVisible())
end

local function hideInvitePopup()
	if not StaticPopup_Visible or not StaticPopup_Hide then
		return
	end

	if StaticPopup_Visible('PARTY_INVITE') then
		StaticPopup_Hide('PARTY_INVITE')
	elseif StaticPopup_Visible('PARTY_INVITE_XREALM') then
		StaticPopup_Hide('PARTY_INVITE_XREALM')
	elseif StaticPopup_Visible('GROUP_INVITE_CONFIRMATION') then
		StaticPopup_Hide('GROUP_INVITE_CONFIRMATION')
	end
end

local function inviteUnitCompat(target)
	if C_PartyInfo and C_PartyInfo.InviteUnit then
		C_PartyInfo.InviteUnit(target)
	elseif InviteUnit then
		InviteUnit(target)
	end
end

local function inviteByGUID(guid)
	if not guid or isSecret(guid) then
		return
	end

	local name, realmOrSurname
	if UnitNameFromGUID then
		name, realmOrSurname = UnitNameFromGUID(guid)
	elseif GetPlayerInfoByGUID then
		local _, _, _, _, _, charName, charRealm = GetPlayerInfoByGUID(guid)
		name, realmOrSurname = charName, charRealm
	end

	if not name then
		return
	end

	if realmOrSurname and realmOrSurname ~= '' then
		local sep = (Constants and Constants.CharacterNameSeparatorConsts and Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR) or '-'
		name = name .. sep .. realmOrSurname
	end

	inviteUnitCompat(name)
end

-- Auto-accept invites from friends & guildies
addon:RegisterEvent('PARTY_INVITE_REQUEST', function(_, _, _, isTank, isHealer, isDamager, _, _, inviterGUID, inviterGUID2)
	if isQueued() or isTank or isHealer or isDamager then
		return
	end

	-- Forever build >= 70888 shifted inviterGUID to the 8th argument
	local guid = (type(inviterGUID2) == 'string' and not isSecret(inviterGUID2) and inviterGUID2:find('^Player%-'))
		and inviterGUID2
		or inviterGUID

	if isFriend(guid) then
		AcceptGroup()
		hideInvitePopup()
	end
end)

addon:RegisterEvent('GROUP_INVITE_CONFIRMATION', function()
	if isQueued() or not GetNextPendingInviteConfirmation or not RespondToInviteConfirmation then
		return
	end

	local requesterGUID = GetNextPendingInviteConfirmation()
	if requesterGUID and isFriend(requesterGUID) then
		RespondToInviteConfirmation(requesterGUID, true)
		hideInvitePopup()
	end
end)

-- Whisper "inv" or "invite" auto-invite (normal whisper)
addon:RegisterEvent('CHAT_MSG_WHISPER', function(_, _, msg, _, _, _, _, _, _, _, _, _, _, requesterGUID)
	if isSecret(msg) or type(msg) ~= 'string' then
		return
	end

	local lower = msg:lower():match('^%s*(.-)%s*$')
	if (lower == 'inv' or lower == 'invite') and isFriend(requesterGUID) then
		inviteByGUID(requesterGUID)
	end
end)

-- Whisper "inv" or "invite" auto-invite (Battle.net whisper)
addon:RegisterEvent('CHAT_MSG_BN_WHISPER', function(_, _, msg, _, _, _, _, _, _, _, _, _, _, _, requesterID)
	if isSecret(msg) or type(msg) ~= 'string' or not requesterID then
		return
	end

	local lower = msg:lower():match('^%s*(.-)%s*$')
	if lower ~= 'inv' and lower ~= 'invite' then
		return
	end

	if not C_BattleNet or not C_BattleNet.GetAccountInfoByID then
		return
	end

	local accountInfo = C_BattleNet.GetAccountInfoByID(requesterID)
	local gameInfo = accountInfo and accountInfo.gameAccountInfo
	if not gameInfo or gameInfo.clientProgram ~= BNET_CLIENT_WOW then
		return
	end
	if gameInfo.wowProjectID ~= WOW_PROJECT_ID then
		return
	end
	if not gameInfo.characterName then
		return
	end

	local target = gameInfo.characterName
	if gameInfo.realmName and gameInfo.realmName ~= '' then
		target = target .. '-' .. gameInfo.realmName
	end

	inviteUnitCompat(target)
end)

-- Auto-confirm role checks started by a friend or guildmate (hold Shift to bypass)
if LFDRoleCheckPopupAcceptButton then
	LFDRoleCheckPopupAcceptButton:HookScript('OnShow', function(self)
		if IsShiftKeyDown() then
			return
		end

		for index = 1, GetNumGroupMembers() do
			local unit = 'party' .. index
			if UnitIsGroupLeader(unit) then
				if isFriend(UnitGUID(unit)) then
					self:Click()
				end
				break
			end
		end
	end)
end
