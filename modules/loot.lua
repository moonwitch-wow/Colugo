local _, addon = ...

-- Faster auto-looting (adapted from Inomena):
-- Rapidly loots all available slots when auto-loot is active (hold Shift to bypass).

local ticker
local lastLootSlot

local function attemptLoot()
	if not lastLootSlot or lastLootSlot <= 0 then
		if ticker then
			ticker:Cancel()
			ticker = nil
		end
		return
	end

	local noneType = (Enum and Enum.LootSlotType and Enum.LootSlotType.None) or 0
	local slotType = GetLootSlotType(lastLootSlot)
	if slotType == noneType then
		lastLootSlot = lastLootSlot - 1
		return
	end

	local _, _, _, _, _, isLocked = GetLootSlotInfo(lastLootSlot)
	if isLocked then
		return
	end

	LootSlot(lastLootSlot)
	lastLootSlot = lastLootSlot - 1
end

local function startLooting()
	if IsShiftKeyDown() then
		return
	end

	-- Respect user's auto-loot setting (only fast-loot when auto-loot is enabled)
	local autoLoot
	if C_CVar and C_CVar.GetCVarBool then
		autoLoot = C_CVar.GetCVarBool('autoLootDefault')
	elseif GetCVarBool then
		autoLoot = GetCVarBool('autoLootDefault')
	end
	if autoLoot == false then
		return
	end

	local count = GetNumLootItems()
	if not count or count == 0 then
		return
	end

	lastLootSlot = count

	if ticker then
		ticker:Cancel()
	end

	ticker = C_Timer.NewTicker(1 / 20, attemptLoot, count + 2)
end

addon:RegisterEvent('LOOT_READY', startLooting)
addon:RegisterEvent('LOOT_OPENED', startLooting)
addon:RegisterEvent('LOOT_CLOSED', function()
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	lastLootSlot = nil
end)
