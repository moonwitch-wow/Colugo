local _, addon = ...

-- Mail QoL:
-- 1. Auto-fills subject when attaching items or entering gold/silver/copper
-- 2. Remembers last recipient while the mailbox stays open
-- 3. Adds a same-faction "Alts" picker button next to the "To:" field showing each alt's professions

local userEditedSubject = false
local settingSubject = false
local lastRecipient

local function formatMoneySubject(copper)
	local gold = math.floor(copper / 10000)
	local silver = math.floor((copper % 10000) / 100)
	local cop = copper % 100

	local parts = {}
	if gold > 0 then
		table.insert(parts, gold .. 'g')
	end
	if silver > 0 then
		table.insert(parts, silver .. 's')
	end
	if cop > 0 and gold == 0 then
		table.insert(parts, cop .. 'c')
	end

	if #parts > 0 then
		return table.concat(parts, ' ')
	end
	return MONEY or 'Gold'
end

local function buildAutoSubject()
	local maxSlots = ATTACHMENTS_MAX_SEND or 12
	local itemCount = 0
	local firstItemName
	local firstItemStack = 1

	for slot = 1, maxSlots do
		local name, _, _, count = GetSendMailItem(slot)
		if name then
			itemCount = itemCount + 1
			if not firstItemName then
				firstItemName = name
				firstItemStack = count or 1
			end
		end
	end

	local copper = SendMailMoney and MoneyInputFrame_GetCopper and MoneyInputFrame_GetCopper(SendMailMoney) or 0

	if itemCount == 1 then
		if firstItemStack > 1 then
			return string.format('%s x%d', firstItemName, firstItemStack)
		end
		return firstItemName
	elseif itemCount > 1 then
		return string.format('%s (+%d more)', firstItemName, itemCount - 1)
	elseif copper > 0 then
		return formatMoneySubject(copper)
	end

	return ''
end

local function updateAutoSubject()
	if not SendMailSubjectEditBox then
		return
	end

	local current = SendMailSubjectEditBox:GetText() or ''
	if userEditedSubject and current ~= '' then
		return
	end

	local newSubject = buildAutoSubject()
	if newSubject ~= current then
		settingSubject = true
		SendMailSubjectEditBox:SetText(newSubject)
		settingSubject = false

		if SendMailFrame_CanSend then
			SendMailFrame_CanSend()
		end
	end
end

-- Simple fallback popup menu if MenuUtil is unavailable
local fallbackMenu

local function showFallbackAltMenu(owner, alts)
	if not fallbackMenu then
		fallbackMenu = CreateFrame('Frame', 'ColugoAltMailMenu', UIParent, 'BackdropTemplate')
		fallbackMenu:SetFrameStrata('DIALOG')
		fallbackMenu:SetBackdrop({
			bgFile = [[Interface\Buttons\WHITE8x8]],
			edgeFile = [[Interface\Buttons\WHITE8x8]],
			edgeSize = 1,
		})
		fallbackMenu:SetBackdropColor(0.08, 0.08, 0.08, 0.95)
		fallbackMenu:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
		fallbackMenu:EnableMouse(true)
		fallbackMenu.rows = {}
		tinsert(UISpecialFrames, 'ColugoAltMailMenu')
	end

	if fallbackMenu:IsShown() then
		fallbackMenu:Hide()
		return
	end

	for _, row in ipairs(fallbackMenu.rows) do
		row:Hide()
	end

	local rowHeight = 20
	local padding = 8
	local maxWidth = 200

	for index, alt in ipairs(alts) do
		local rowAlt = alt
		local row = fallbackMenu.rows[index]
		if not row then
			row = CreateFrame('Button', nil, fallbackMenu)
			row:SetHeight(rowHeight)
			row.text = row:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
			row.text:SetPoint('LEFT', row, 'LEFT', 6, 0)
			row.text:SetJustifyH('LEFT')
			row.hl = row:CreateTexture(nil, 'HIGHLIGHT')
			row.hl:SetAllPoints()
			row.hl:SetColorTexture(1, 1, 1, 0.12)
			fallbackMenu.rows[index] = row
		end

		row.text:SetText(addon:FormatAltMailLabel(rowAlt))
		local width = row.text:GetStringWidth() + 16
		if width > maxWidth then
			maxWidth = width
		end

		row:ClearAllPoints()
		row:SetPoint('TOPLEFT', fallbackMenu, 'TOPLEFT', padding, -padding - (index - 1) * rowHeight)
		row:SetPoint('TOPRIGHT', fallbackMenu, 'TOPRIGHT', -padding, -padding - (index - 1) * rowHeight)
		row:SetScript('OnClick', function()
			SendMailNameEditBox:SetText(addon:FormatAltFullName(rowAlt))
			SendMailNameEditBox:ClearFocus()
			if addon.SetMailAltHighlight then
				addon:SetMailAltHighlight(rowAlt)
			end
			fallbackMenu:Hide()
		end)
		row:Show()
	end

	fallbackMenu:SetSize(maxWidth + padding * 2, (#alts * rowHeight) + padding * 2)
	fallbackMenu:ClearAllPoints()
	fallbackMenu:SetPoint('TOPLEFT', owner, 'BOTTOMLEFT', 0, -2)
	fallbackMenu:Show()
end

local function openAltPicker(owner)
	local alts = addon:GetFactionAlts(false)
	local faction = UnitFactionGroup('player') or ''
	local function selectAlt(alt)
		SendMailNameEditBox:SetText(addon:FormatAltFullName(alt))
		SendMailNameEditBox:ClearFocus()
		if addon.SetMailAltHighlight then
			addon:SetMailAltHighlight(alt)
		end
	end

	if MenuUtil and MenuUtil.CreateContextMenu then
		MenuUtil.CreateContextMenu(owner, function(_, rootDescription)
			rootDescription:CreateTitle(faction .. ' Alts')

			if #alts == 0 then
				rootDescription:CreateTitle('|cff888888Log into other ' .. faction .. ' alts once|r')
				return
			end

			for _, alt in ipairs(alts) do
				local menuAlt = alt
				rootDescription:CreateButton(addon:FormatAltMailLabel(menuAlt), function()
					selectAlt(menuAlt)
				end)
			end
		end)
	else
		if #alts == 0 then
			addon:Print('No other ' .. faction .. ' alts recorded yet. Log into them once with Colugo enabled.')
			return
		end
		showFallbackAltMenu(owner, alts)
	end
end

local altButton

local function setupMailUI()
	if altButton or not SendMailNameEditBox then
		return
	end

	-- Track manual subject edits so we never overwrite custom subjects
	if SendMailSubjectEditBox then
		SendMailSubjectEditBox:HookScript('OnTextChanged', function(self, isUserInput)
			if isUserInput and not settingSubject then
				userEditedSubject = ((self:GetText() or '') ~= '')
			end
		end)
	end
	SendMailNameEditBox:HookScript('OnTextChanged', function(_, isUserInput)
		if isUserInput and addon.SetMailAltHighlight then
			addon:SetMailAltHighlight(nil)
		end
	end)

	-- Update subject live when typing gold/silver/copper
	for _, box in ipairs({ SendMailMoneyGold, SendMailMoneySilver, SendMailMoneyCopper }) do
		if box then
			box:HookScript('OnTextChanged', updateAutoSubject)
		end
	end

	-- Safety net right before clicking Send
	if SendMailMailButton then
		SendMailMailButton:HookScript('PreClick', updateAutoSubject)
	end

	-- Remember last recipient while sending batches to the same alt
	hooksecurefunc('SendMail', function(recipient)
		if recipient and recipient ~= '' then
			lastRecipient = recipient
		end
	end)

	-- Add "Alts" picker button next to SendMailNameEditBox
	local btn = CreateFrame('Button', 'ColugoMailAltsButton', SendMailFrame, 'UIPanelButtonTemplate')
	btn:SetSize(44, 20)
	btn:SetText('Alts')
	btn:SetPoint('LEFT', SendMailNameEditBox, 'RIGHT', 4, 0)
	btn:SetScript('OnClick', function(self)
		openAltPicker(self)
	end)
	btn:SetScript('OnEnter', function(self)
		GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
		local faction = UnitFactionGroup('player') or ''
		local alts = addon:GetFactionAlts(false)
		GameTooltip:SetText(faction .. ' Alts (' .. #alts .. ')', 1, 1, 1)
		GameTooltip:AddLine('Choose an alt to see professions and highlight matching bag items.', 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	btn:SetScript('OnLeave', function()
		GameTooltip:Hide()
	end)

	-- Skin cleanly with ElvUI if present
	local E = _G.ElvUI and _G.ElvUI[1]
	local S = E and E:GetModule('Skins', true)
	if S and S.HandleButton then
		S:HandleButton(btn)
	end

	altButton = btn
end

addon:OnLogin(setupMailUI)

addon:RegisterEvent('MAIL_SHOW', function()
	setupMailUI()
	userEditedSubject = false
end)

addon:RegisterEvent('MAIL_SEND_INFO_UPDATE', function()
	updateAutoSubject()
end)

addon:RegisterEvent('MAIL_SEND_SUCCESS', function()
	userEditedSubject = false
	if lastRecipient and SendMailNameEditBox then
		SendMailNameEditBox:SetText(lastRecipient)
		SendMailNameEditBox:ClearFocus()
	end
end)

addon:RegisterEvent('MAIL_CLOSED', function()
	userEditedSubject = false
	lastRecipient = nil
	if fallbackMenu then
		fallbackMenu:Hide()
	end
	if addon.SetMailAltHighlight then
		addon:SetMailAltHighlight(nil)
	end
end)
