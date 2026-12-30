local _, addon = ...

-- Highlights trade goods that match the professions of the selected mail recipient.
local TRADE_GOODS_CLASS = 7

local PROFESSION_SPELLS = {
	Alchemy = { 2259 },
	Blacksmithing = { 2018 },
	Cooking = { 2550 },
	Enchanting = { 7411 },
	Engineering = { 4036 },
	Fishing = { 7620 },
	Herbalism = { 2366 },
	Inscription = { 45357 },
	Jewelcrafting = { 25229 },
	Leatherworking = { 2108 },
	Mining = { 2575 },
	Skinning = { 8613 },
	Tailoring = { 3908 },
}

-- Trade Goods subclass IDs; values are the professions that use those materials.
local SUBCLASS_PROFESSIONS = {
	[1] = { 'Engineering' },                         -- Parts
	[2] = { 'Engineering' },                         -- Explosives
	[3] = { 'Engineering' },                         -- Devices
	[4] = { 'Jewelcrafting' },                       -- Jewelcrafting
	[5] = { 'Tailoring' },                           -- Cloth
	[6] = { 'Leatherworking', 'Skinning' },           -- Leather
	[7] = { 'Blacksmithing', 'Engineering', 'Mining', 'Jewelcrafting' }, -- Metal & Stone
	[8] = { 'Cooking', 'Fishing' },                   -- Cooking
	[9] = { 'Alchemy', 'Herbalism', 'Inscription' },  -- Herb
	[10] = { 'Alchemy' },                            -- Elemental
	[12] = { 'Enchanting' },                         -- Enchanting
	[13] = { 'Inscription' },                        -- Materials (inks, etc.)
}

local selectedAlt
local hookedFunctions = {}

local function getSpellName(spellID)
	if C_Spell and C_Spell.GetSpellName then
		return C_Spell.GetSpellName(spellID)
	elseif GetSpellInfo then
		return GetSpellInfo(spellID)
	end
end

local function getAltProfessionSet(alt)
	local result = {}
	if not alt then
		return result
	end

	for _, list in ipairs({ alt.professions or {}, alt.secondary or {} }) do
		for _, profession in ipairs(list) do
			local name = profession.name
			if name then
				result[name:lower()] = true
			end
		end
	end

	for professionName, spellIDs in pairs(PROFESSION_SPELLS) do
		for _, spellID in ipairs(spellIDs) do
			local localizedName = getSpellName(spellID)
			if localizedName and result[localizedName:lower()] then
				result[professionName] = true
			end
		end
	end

	-- English names also cover clients where profession spell data is not loaded yet.
	for professionName in pairs(PROFESSION_SPELLS) do
		if result[professionName:lower()] then
			result[professionName] = true
		end
	end
	return result
end

local function getItemClassAndSubclass(itemID)
	if not itemID then
		return
	end
	if GetItemInfoInstant then
		local _, _, _, _, _, classID, subclassID = GetItemInfoInstant(itemID)
		if classID then
			return classID, subclassID
		end
	end
	if C_Item and C_Item.GetItemInfoInstant then
		local info = C_Item.GetItemInfoInstant(itemID)
		if type(info) == 'table' then
			return info.classID, info.subclassID
		end
	end
end

local function itemMatchesAlt(itemID, professions)
	local classID, subclassID = getItemClassAndSubclass(itemID)
	if classID ~= TRADE_GOODS_CLASS then
		return false
	end
	for _, professionName in ipairs(SUBCLASS_PROFESSIONS[subclassID] or {}) do
		if professions[professionName] then
			return true
		end
	end
	return false
end

local function getContainerItemID(bag, slot)
	if C_Container and C_Container.GetContainerItemID then
		return C_Container.GetContainerItemID(bag, slot)
	elseif GetContainerItemID then
		return GetContainerItemID(bag, slot)
	end
end

local function getButtonBagAndSlot(button)
	local bagID
	if button.GetBagID then
		bagID = button:GetBagID()
	end
	local slot = button.GetID and button:GetID()
	if bagID == nil then
		local parent = button:GetParent()
		if parent and parent.GetID then
			bagID = parent:GetID() - 1
		end
	end
	return bagID, slot
end

local function setButtonHighlighted(button, shouldHighlight)
	if shouldHighlight and not button.colugoAltRing then
		local ring = button:CreateTexture(nil, 'OVERLAY', nil, 7)
		ring:SetTexture('Interface\\Buttons\\UI-ActionButton-Border')
		ring:SetBlendMode('ADD')
		ring:SetVertexColor(0.25, 1, 0.35, 0.9)
		ring:SetAllPoints(button.icon or button)
		button.colugoAltRing = ring
	end
	if button.colugoAltRing and shouldHighlight then
		button.colugoAltRing:Show()
	elseif button.colugoAltRing then
		button.colugoAltRing:Hide()
	end
end

local function updateBagHighlights()
	local professionSet = getAltProfessionSet(selectedAlt)
	local bagFrames = NUM_CONTAINER_FRAMES or 13
	local slotsPerBag = MAX_CONTAINER_ITEMS or 40

	for frameIndex = 1, bagFrames do
		for slot = 1, slotsPerBag do
			local button = _G['ContainerFrame' .. frameIndex .. 'Item' .. slot]
			if button then
				local bag, buttonSlot = getButtonBagAndSlot(button)
				local itemID = bag ~= nil and buttonSlot and getContainerItemID(bag, buttonSlot)
				setButtonHighlighted(button, itemID and itemMatchesAlt(itemID, professionSet) or false)
			end
		end
	end
end

function addon:SetMailAltHighlight(alt)
	selectedAlt = alt
	updateBagHighlights()
end

local function hookBagUpdates()
	for _, functionName in ipairs({
		'ContainerFrameItemButton_Update',
		'ContainerFrameItemButton_UpdateLocked',
		'ContainerFrame_Update',
	}) do
		if not hookedFunctions[functionName] and type(_G[functionName]) == 'function' then
			hooksecurefunc(functionName, updateBagHighlights)
			hookedFunctions[functionName] = true
		end
	end
end

addon:OnLogin(function()
	hookBagUpdates()
	updateBagHighlights()
end)

addon:RegisterEvent('BAG_UPDATE', updateBagHighlights)
addon:RegisterEvent('BAG_UPDATE_DELAYED', updateBagHighlights)
addon:RegisterEvent('PLAYER_ENTERING_WORLD', updateBagHighlights)
addon:RegisterEvent('ADDON_LOADED', hookBagUpdates)
