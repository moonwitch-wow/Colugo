local _, addon = ...

-- Smart minimap tracking (adapted from Inomena):
-- Tracks Repair vendors only when gear is damaged, and Mailboxes only when you have unread mail.

local REPAIR_TEXTURE = 136465
local MAILBOX_TEXTURE = 136459

local function findTrackingIndex(localizedName, fallbackTexture)
	if not C_Minimap or not C_Minimap.GetNumTrackingTypes then
		return
	end

	for index = 1, C_Minimap.GetNumTrackingTypes() do
		local info = C_Minimap.GetTrackingInfo(index)
		if type(info) == 'table' then
			if (localizedName and info.name == localizedName) or (fallbackTexture and info.texture == fallbackTexture) then
				return index, info.active
			end
		end
	end
end

local function setTrackingIfChanged(localizedName, fallbackTexture, shouldEnable)
	local index, isActive = findTrackingIndex(localizedName, fallbackTexture)
	if index and isActive ~= shouldEnable then
		C_Minimap.SetTracking(index, shouldEnable)
	end
end

local function updateRepairTracking()
	local needsRepair = false

	if INVENTORY_ALERT_STATUS_SLOTS and GetInventoryAlertStatus then
		for index in pairs(INVENTORY_ALERT_STATUS_SLOTS) do
			local status = GetInventoryAlertStatus(index)
			if status and status > 0 then
				needsRepair = true
				break
			end
		end
	elseif GetInventoryItemDurability then
		for slot = 1, 18 do
			local cur, max = GetInventoryItemDurability(slot)
			if cur and max and max > 0 and (cur / max) <= 0.2 then
				needsRepair = true
				break
			end
		end
	end

	setTrackingIfChanged(MINIMAP_TRACKING_REPAIR, REPAIR_TEXTURE, needsRepair)
end

local function updateMailTracking()
	local hasMail = HasNewMail and HasNewMail() and true or false
	setTrackingIfChanged(MINIMAP_TRACKING_MAILBOX, MAILBOX_TEXTURE, hasMail)
end

addon:OnLogin(function()
	updateRepairTracking()
	updateMailTracking()
end)

addon:RegisterEvent('PLAYER_ENTERING_WORLD', function()
	updateRepairTracking()
	updateMailTracking()
end)

addon:RegisterEvent('UPDATE_INVENTORY_DURABILITY', updateRepairTracking)
addon:RegisterEvent('UPDATE_PENDING_MAIL', updateMailTracking)
