local _, addon = ...

local function isSecret(value)
	return issecretvalue and issecretvalue(value)
end

-- Quick reload
addon:RegisterSlash('/rl', function()
	ReloadUI()
end)

-- Help / GM ticket frame
addon:RegisterSlash('/gm', function()
	if ToggleHelpFrame then
		ToggleHelpFrame()
	end
end)

-- Clear currently visible chat frame
addon:RegisterSlash('/clear', function()
	for _, frameName in ipairs(CHAT_FRAMES) do
		local frame = _G[frameName]
		if frame and frame:IsVisible() then
			frame:Clear()
			break
		end
	end
end)

-- Whisper current friendly player target (/tt <message>)
addon:RegisterSlash('/tt', function(msg)
	if not msg or msg:match('^%s*$') then
		addon:Print('Usage: /tt <message>')
		return
	end

	if UnitIsPlayer('target') and UnitIsFriend('player', 'target') then
		local name
		if NameUtil and NameUtil.GetUnmodifiedUnitFullName then
			name = NameUtil.GetUnmodifiedUnitFullName('target')
		else
			local realm
			name, realm = UnitName('target')
			if name and realm and realm ~= '' then
				name = name .. '-' .. realm
			end
		end

		if name then
			if C_ChatInfo and C_ChatInfo.SendChatMessage then
				C_ChatInfo.SendChatMessage(msg, 'WHISPER', nil, name)
			elseif SendChatMessage then
				SendChatMessage(msg, 'WHISPER', nil, name)
			end
			return
		end
	end

	addon:Print('Cannot whisper that target.')
end)

-- Open Cooldown Manager directly
addon:RegisterSlash('/cd', '/cdm', function()
	if InCombatLockdown() then
		addon:Print('Cannot open Cooldown Manager in combat.')
		return
	end

	if CooldownViewerSettings then
		ShowUIPanel(CooldownViewerSettings)
	else
		addon:Print('Cooldown Manager is not available on this client.')
	end
end)

-- Check quest completion (/complete <questID>)
addon:RegisterSlash('/complete', function(msg)
	local questID = tonumber((msg or ''):match('%d+'))
	if not questID then
		addon:Print('Usage: /complete <questID>')
		return
	end

	if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
		if C_QuestLog.IsQuestFlaggedCompleted(questID) then
			addon:Print('Quest', questID, 'is', '|cff08bc06COMPLETE|r')
		else
			addon:Print('Quest', questID, 'is', '|cffff4444NOT complete|r')
		end
	end
end)

-- Print target NPC / Creature ID (/npcid or /creatureid)
addon:RegisterSlash('/npcid', '/creatureid', function()
	if not UnitExists('target') then
		addon:Print('No target selected.')
		return
	end

	local creatureID = UnitCreatureID and UnitCreatureID('target')
	if not creatureID then
		local guid = UnitGUID('target')
		if guid and not isSecret(guid) then
			local unitType, _, _, _, _, npcID = strsplit('-', guid)
			if unitType == 'Creature' or unitType == 'Vehicle' or unitType == 'Pet' then
				creatureID = tonumber(npcID)
			end
		end
	end

	if creatureID then
		local name = UnitName('target')
		if name and not isSecret(name) then
			addon:Print('NPC ID:', creatureID, 'for', '|cffffff00' .. name .. '|r')
		else
			addon:Print('NPC ID:', creatureID)
		end
	else
		addon:Print('Target has no NPC ID.')
	end
end)

-- Print current map ID (/mapid)
addon:RegisterSlash('/mapid', function()
	local mapID
	if WorldMapFrame and WorldMapFrame:IsShown() and WorldMapFrame.GetMapID then
		mapID = WorldMapFrame:GetMapID()
	elseif C_Map and C_Map.GetBestMapForUnit then
		mapID = C_Map.GetBestMapForUnit('player')
	end

	if mapID then
		local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
		local mapName = info and info.name or 'Unknown'
		addon:Print('Map ID:', mapID, 'for', '|cffffff00' .. mapName .. '|r')
	else
		addon:Print('No valid map ID.')
	end
end)

-- Multi-line chat paste box (/paste; Ctrl+Enter sends, Esc closes)
local pasteFrame
addon:RegisterSlash('/paste', function()
	if InCombatLockdown() then
		addon:Print('Cannot open paste box in combat.')
		return
	end

	if not pasteFrame then
		pasteFrame = CreateFrame('Frame', 'ColugoPasteFrame', UIParent, 'BackdropTemplate')
		pasteFrame:SetSize(520, 260)
		pasteFrame:SetPoint('CENTER')
		pasteFrame:SetFrameStrata('DIALOG')
		pasteFrame:SetBackdrop({
			bgFile = [[Interface\Buttons\WHITE8x8]],
			edgeFile = [[Interface\Buttons\WHITE8x8]],
			edgeSize = 1,
		})
		pasteFrame:SetBackdropColor(0.06, 0.06, 0.06, 0.92)
		pasteFrame:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
		pasteFrame:Hide()
		tinsert(UISpecialFrames, 'ColugoPasteFrame')

		local hint = pasteFrame:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
		hint:SetPoint('TOPLEFT', pasteFrame, 'TOPLEFT', 10, -8)
		hint:SetText('|cff88c0d0Colugo Paste|r — |cffaaaaaaCtrl+Enter to send lines to chat, Esc to close|r')

		local editBox = CreateFrame('EditBox', nil, pasteFrame)
		editBox:SetPoint('TOPLEFT', pasteFrame, 'TOPLEFT', 10, -28)
		editBox:SetPoint('BOTTOMRIGHT', pasteFrame, 'BOTTOMRIGHT', -10, 10)
		editBox:SetFontObject('ChatFontNormal')
		editBox:SetMultiLine(true)
		editBox:SetAutoFocus(false)

		editBox:SetScript('OnEscapePressed', function(self)
			self:ClearFocus()
			pasteFrame:Hide()
		end)

		editBox:SetScript('OnEnterPressed', function(self)
			local text = self:GetText() or ''
			if IsControlKeyDown() then
				for line in text:gmatch('[^\r\n]+') do
					if ChatFrameUtil and ChatFrameUtil.OpenChat then
						local chat = ChatFrameUtil.OpenChat()
						chat:SetText(line)
						chat:SendText(false)
						chat:Deactivate()
					elseif ChatEdit_OpenChat and ChatEdit_SendText then
						local chat = ChatEdit_OpenChat()
						chat:SetText(line)
						ChatEdit_SendText(chat, false)
						ChatEdit_DeactivateChat(chat)
					end
				end

				self:ClearFocus()
				pasteFrame:Hide()
			else
				self:Insert('\n')
			end
		end)

		pasteFrame:SetScript('OnShow', function()
			editBox:SetText('')
			editBox:SetFocus()
		end)
	end

	pasteFrame:Show()
end)

-- Overview of Colugo commands
addon:RegisterSlash('/colugo', function()
	addon:Print('Commands:')
	print('  |cff88c0d0/clickcast|r (or |cff88c0d0/cb|r) [apply|dump|reset] - Click Casting UI & presets')
	print('  |cff88c0d0/chatreset|r [fontSize] - Reset and configure Colugo chat tabs')
	print('  |cff88c0d0/sparkles|r [test|herbs|ore|status] - Toggle gathering node sparkles')
	print('  |cff88c0d0/alts|r (or |cff88c0d0/profs|r) [all|remove <Name>] - Same-faction alts & professions')
	print('  |cff88c0d0/ranks|r (or |cff88c0d0/updateranks|r) [check|auto] - Upgrade action bar & click-cast spell ranks')
	print('  |cff88c0d0/vendor|r (or |cff88c0d0/gvs|r) - Toggle compact vendor list')
	print('  |cff88c0d0/cvars|r - Re-apply Colugo CVar defaults')
	print('  |cff88c0d0/tt|r <msg> | |cff88c0d0/cd|r | |cff88c0d0/complete|r <id> | |cff88c0d0/npcid|r | |cff88c0d0/mapid|r | |cff88c0d0/paste|r')
	print('  |cff88c0d0/rl|r - Reload UI | |cff88c0d0/clear|r - Clear active chat tab')
end)
