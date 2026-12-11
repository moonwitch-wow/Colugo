local _, addon = ...

-- Smart minimap tracking (adapted from Inomena):
-- Tracks Repair vendors only when gear is damaged, and Mailboxes only when you have unread mail.

local REPAIR_TEXTURE = 136465
local MAILBOX_TEXTURE = 136459

local function getTrackingInfoCompat(index)
	if C_Minimap and C_Minimap.GetTrackingInfo then
		local a, b, c = C_Minimap.GetTrackingInfo(index)
		if type(a) == 'table' then
			return a.name, a.texture, a.active
		end
		return a, b, c
	elseif GetTrackingInfo then
		local name, texture, active = GetTrackingInfo(index)
		return name, texture, active
	end
end

local function findTrackingIndex(localizedName, fallbackTexture)
	local numTypes = (C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetNumTrackingTypes())
		or (GetNumTrackingTypes and GetNumTrackingTypes())
		or 0
	if numTypes <= 0 then
		return
	end

	for index = 1, numTypes do
		local name, texture, active = getTrackingInfoCompat(index)
		if (localizedName and name == localizedName) or (fallbackTexture and texture == fallbackTexture) then
			return index, active
		end
	end
end

local function setTrackingIfChanged(localizedName, fallbackTexture, shouldEnable)
	local index, isActive = findTrackingIndex(localizedName, fallbackTexture)
	if index and isActive ~= shouldEnable then
		if C_Minimap and C_Minimap.SetTracking then
			C_Minimap.SetTracking(index, shouldEnable)
		elseif SetTracking then
			SetTracking(index, shouldEnable)
		end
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
