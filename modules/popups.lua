local _, addon = ...

-- Popup & dialog QoL (adapted from Inomena):
-- Prevents Esc from accidentally dismissing invites/summons/logout,
-- makes Enter confirm delete/non-refundable popups, auto-confirms solo BoP & trade-timer prompts,
-- makes event toasts click-through, and silences repetitive help tips.

local function setDialogField(name, key, value)
	if StaticPopupDialogs and StaticPopupDialogs[name] then
		StaticPopupDialogs[name][key] = value
	end
end

-- Don't accidentally decline invites, summons, spirit res, or logout via Escape
setDialogField('PARTY_INVITE', 'hideOnEscape', nil)
setDialogField('CONFIRM_SUMMON', 'hideOnEscape', nil)
setDialogField('AREA_SPIRIT_HEAL', 'hideOnEscape', nil)
setDialogField('CAMP', 'hideOnEscape', nil)

-- Allow Enter to confirm item deletion and non-refundable purchases
setDialogField('DELETE_ITEM', 'enterClicksFirstButton', true)
setDialogField('DELETE_GOOD_ITEM', 'enterClicksFirstButton', true)
setDialogField('DELETE_GOOD_QUEST_ITEM', 'enterClicksFirstButton', true)
setDialogField('CONFIRM_PURCHASE_NONREFUNDABLE_ITEM', 'enterClicksFirstButton', true)

-- Pre-fill "DELETE" on rare/epic item delete popups so you can review and hit Enter
hooksecurefunc('StaticPopup_Show', function(which)
	if (which == 'DELETE_GOOD_ITEM' or which == 'DELETE_GOOD_QUEST_ITEM') and DELETE_ITEM_CONFIRM_STRING then
		for index = 1, STATICPOPUP_NUMDIALOGS or 4 do
			local dialog = _G['StaticPopup' .. index]
			if dialog and dialog:IsShown() and dialog.which == which then
				local editBox = dialog.editBox or _G['StaticPopup' .. index .. 'EditBox']
				if editBox then
					editBox:SetText(DELETE_ITEM_CONFIRM_STRING)
				end
				break
			end
		end
	end
end)

-- Remove arbitrary confirmation delays on load-on-demand Blizzard UIs
addon:RegisterEvent('ADDON_LOADED', function(_, _, loadedName)
	if loadedName == 'Blizzard_ItemInteractionUI' then
		setDialogField('ITEM_INTERACTION_CONFIRMATION_DELAYED', 'acceptDelay', nil)
		setDialogField('ITEM_INTERACTION_CONFIRMATION_DELAYED_WITH_CHARGE_INFO', 'acceptDelay', nil)
	elseif loadedName == 'Blizzard_WeeklyRewards' then
		setDialogField('CONFIRM_SELECT_WEEKLY_REWARD', 'acceptDelay', nil)
	end
end)

-- Auto-confirm BoP loot when solo (never ninja-confirms in groups/raids)
addon:RegisterEvent('LOOT_BIND_CONFIRM', function(_, _, lootSlot)
	if GetNumGroupMembers() == 0 and ConfirmLootSlot then
		ConfirmLootSlot(lootSlot)
		if StaticPopup_Hide then
			StaticPopup_Hide('LOOT_BIND')
		end
	end
end)

-- Auto-confirm equipping tradeable BoP items (out of combat)
addon:RegisterEvent('EQUIP_BIND_TRADEABLE_CONFIRM', function(_, _, inventorySlot)
	if not InCombatLockdown() and EquipPendingItem then
		EquipPendingItem(inventorySlot)
		if StaticPopup_Hide then
			StaticPopup_Hide('EQUIP_BIND_TRADEABLE')
		end
	end
end)

-- Auto-confirm vendoring items with active trade timer
addon:RegisterEvent('MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL', function()
	if CursorHasItem and CursorHasItem() and SellCursorItem then
		SellCursorItem()
		if StaticPopup_Hide then
			StaticPopup_Hide('CONFIRM_MERCHANT_TRADE_TIMER_REMOVAL')
		end
	end
end)

-- Make Event Toasts click-through so they don't block clicks
if EventToastManagerFrame and EventToastManagerFrame.DisplayToast then
	hooksecurefunc(EventToastManagerFrame, 'DisplayToast', function(self)
		self:EnableMouse(false)

		local toast = self.currentDisplayingToast
		if toast then
			toast:EnableMouse(false)
			if toast.TitleTextMouseOverFrame then
				toast.TitleTextMouseOverFrame:EnableMouse(false)
			end
			if toast.SubTitleMouseOverFrame then
				toast.SubTitleMouseOverFrame:EnableMouse(false)
			end
		end
	end)
end

-- Silence repetitive tutorial help tips
addon:OnLogin(function()
	if C_CVar and C_CVar.SetCVarBitfield then
		if NUM_LE_FRAME_TUTORIALS then
			for index = 1, NUM_LE_FRAME_TUTORIALS do
				C_CVar.SetCVarBitfield('closedInfoFrames', index, true)
			end
		end
		if Enum and Enum.FrameTutorialAccount then
			for _, index in pairs(Enum.FrameTutorialAccount) do
				if type(index) == 'number' and index >= 1 then
					C_CVar.SetCVarBitfield('closedInfoFramesAccountWide', index, true)
				end
			end
		end
	end
end)
