local _, addon = ...

-- Adds crafted item level and material availability to the legacy TradeSkillFrame recipe list.
local DISPLAYED_ROWS = 8
local MAX_VENDOR_CRAFTS = 999
local merchantItems = {}
local hookedUpdate = false
local hookedSelection = false

local function itemIDFromLink(link)
	return link and tonumber(link:match('item:(%d+)')) or nil
end

local function getMerchantItemData(index)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local info = C_MerchantFrame.GetItemInfo(index)
		if type(info) == 'table' then
			return {
				itemID = info.itemID,
				price = info.price or 0,
				stackCount = info.stackCount or 1,
				numAvailable = info.numAvailable,
				hasExtendedCost = info.hasExtendedCost or info.extendedCost,
				isPurchasable = info.isPurchasable,
			}
		end
	end

	if not GetMerchantItemInfo then
		return nil
	end

	local name, _, price, stackCount, numAvailable, result6, result7, result8 = GetMerchantItemInfo(index)
	if not name then
		return nil
	end

	local isPurchasable, hasExtendedCost
	if result8 ~= nil then
		isPurchasable, hasExtendedCost = result6, result8
	else
		isPurchasable, hasExtendedCost = true, result7
	end
	return {
		price = price or 0,
		stackCount = stackCount or 1,
		numAvailable = numAvailable,
		hasExtendedCost = hasExtendedCost,
		isPurchasable = isPurchasable,
	}
end

local function getBagCount(itemID)
	local total = 0
	local bagCount = NUM_BAG_SLOTS or 4
	for bag = 0, bagCount do
		local slots
		if C_Container and C_Container.GetContainerNumSlots then
			slots = C_Container.GetContainerNumSlots(bag)
		elseif GetContainerNumSlots then
			slots = GetContainerNumSlots(bag)
		end
		for slot = 1, slots or 0 do
			local currentID
			local stackCount
			if C_Container and C_Container.GetContainerItemID then
				currentID = C_Container.GetContainerItemID(bag, slot)
				local info = C_Container.GetContainerItemInfo(bag, slot)
				stackCount = type(info) == 'table' and info.stackCount
			elseif GetContainerItemID then
				currentID = GetContainerItemID(bag, slot)
				local _, count = GetContainerItemInfo(bag, slot)
				stackCount = count
			end
			if currentID == itemID then
				total = total + (stackCount or 1)
			end
		end
	end
	return total
end

local function getMerchantItems()
	wipe(merchantItems)
	local count = GetMerchantNumItems and GetMerchantNumItems() or 0
	for index = 1, count do
		local link = GetMerchantItemLink and GetMerchantItemLink(index)
		local info = getMerchantItemData(index)
		local itemID = itemIDFromLink(link) or (info and info.itemID)
		if itemID and info and not info.hasExtendedCost and info.isPurchasable ~= false then
			local stock = math.huge
			if type(info.numAvailable) == 'number' and info.numAvailable >= 0 then
				stock = info.numAvailable
			end
			local stackCount = math.max(info.stackCount or 1, 1)
			merchantItems[itemID] = {
				price = (info.price or 0) / stackCount,
				stack = stackCount,
				stock = stock,
			}
		end
	end
end

local function getRecipeData(skillIndex)
	if not GetTradeSkillNumReagents or not GetTradeSkillReagentInfo then
		return nil
	end
	local reagents = {}
	local reagentCount = GetTradeSkillNumReagents(skillIndex) or 0
	for reagentIndex = 1, reagentCount do
		local _, _, required = GetTradeSkillReagentInfo(skillIndex, reagentIndex)
		local link = GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(skillIndex, reagentIndex)
		local itemID = itemIDFromLink(link)
		if itemID and required and required > 0 then
			table.insert(reagents, {
				itemID = itemID,
				required = required,
				owned = getBagCount(itemID),
			})
		end
	end
	return reagents
end

local function getVendorCraftCount(reagents, currentCrafts)
	local money = GetMoney and GetMoney() or 0
	local best = currentCrafts
	local hasVendorReagent = false
	for _, reagent in ipairs(reagents) do
		if merchantItems[reagent.itemID] then
			hasVendorReagent = true
			break
		end
	end
	if not hasVendorReagent then
		return best
	end

	for crafts = currentCrafts + 1, MAX_VENDOR_CRAFTS do
		local totalCost = 0
		local possible = true
		for _, reagent in ipairs(reagents) do
			local needed = crafts * reagent.required - reagent.owned
			if needed > 0 then
				local vendor = merchantItems[reagent.itemID]
				if not vendor then
					possible = false
					break
				end
				local purchases = math.ceil(needed / vendor.stack)
				if purchases > vendor.stock then
					possible = false
					break
				end
				totalCost = totalCost + (purchases * vendor.price * vendor.stack)
			end
		end
		if not possible or totalCost > money then
			break
		end
		best = crafts
	end
	return best
end

local function getCraftCounts(skillIndex)
	local reagents = getRecipeData(skillIndex)
	if not reagents or #reagents == 0 then
		return nil, nil
	end

	local currentCrafts = math.huge
	for _, reagent in ipairs(reagents) do
		currentCrafts = math.min(currentCrafts, math.floor(reagent.owned / reagent.required))
	end
	if currentCrafts == math.huge then
		currentCrafts = 0
	end
	return currentCrafts, getVendorCraftCount(reagents, currentCrafts)
end

local function getCraftedItemLevel(skillIndex)
	local link = GetTradeSkillItemLink and GetTradeSkillItemLink(skillIndex)
	if not link then
		return nil
	end
	if GetDetailedItemLevelInfo then
		local level = GetDetailedItemLevelInfo(link)
		if type(level) == 'number' and level > 0 then
			return level
		end
	end
	local _, _, _, level = GetItemInfo(link)
	return type(level) == 'number' and level > 0 and level or nil
end

local function getRowSkillIndex(button, row, offset)
	if button.skillIndex then
		return button.skillIndex
	elseif button.GetID then
		return button:GetID() + offset
	elseif row.GetID then
		return row:GetID() + offset
	end
end

local selectedInfo

local function ensureSelectedInfo()
	if selectedInfo or not TradeSkillFrame then
		return
	end

	local parent = (TradeSkillCreateButton and TradeSkillCreateButton:GetParent()) or TradeSkillFrame
	selectedInfo = parent:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
	selectedInfo:SetWidth(300)
	selectedInfo:SetJustifyH('CENTER')
	selectedInfo:SetTextColor(0.75, 0.9, 1)
	if TradeSkillCreateButton then
		selectedInfo:SetPoint('BOTTOM', TradeSkillCreateButton, 'TOP', 40, 4)
	else
		selectedInfo:SetPoint('BOTTOM', TradeSkillFrame, 'BOTTOM', 0, 58)
	end
end

local function updateSelectedInfo(skillIndex)
	ensureSelectedInfo()
	if not selectedInfo then
		return
	end
	if not skillIndex and GetTradeSkillSelectionIndex then
		skillIndex = GetTradeSkillSelectionIndex()
	end
	if not skillIndex or skillIndex == 0 or not GetTradeSkillInfo then
		selectedInfo:Hide()
		return
	end

	local recipeName, skillType = GetTradeSkillInfo(skillIndex)
	if not recipeName or skillType == 'header' then
		selectedInfo:Hide()
		return
	end

	local parts = {}
	local itemLevel = getCraftedItemLevel(skillIndex)
	if itemLevel then
		table.insert(parts, 'Item level ' .. itemLevel)
	end
	local currentCrafts, vendorCrafts = getCraftCounts(skillIndex)
	if currentCrafts ~= nil then
		table.insert(parts, currentCrafts .. (currentCrafts == 1 and ' craft' or ' crafts'))
		if vendorCrafts and vendorCrafts > currentCrafts then
			table.insert(parts, vendorCrafts .. ' with vendor items')
		end
	end
	if #parts == 0 then
		selectedInfo:Hide()
		return
	end

	selectedInfo:SetText(table.concat(parts, '  |  '))
	selectedInfo:Show()
end

local function updateRows()
	if not TradeSkillFrame or not TradeSkillFrame:IsShown() then
		return
	end
	local offset = 0
	if TradeSkillListScrollFrame and FauxScrollFrame_GetOffset then
		offset = FauxScrollFrame_GetOffset(TradeSkillListScrollFrame) or 0
	end
	local rowCount = TRADE_SKILLS_DISPLAYED or DISPLAYED_ROWS

	for rowIndex = 1, rowCount do
		local row = _G['TradeSkillSkill' .. rowIndex] or _G['TradeSkillSkillButton' .. rowIndex]
		if row then
			if not row.colugoRecipeInfo then
				row.colugoRecipeInfo = row:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
				row.colugoRecipeInfo:SetPoint('RIGHT', row, 'RIGHT', -20, 0)
				row.colugoRecipeInfo:SetJustifyH('RIGHT')
				row.colugoRecipeInfo:SetWidth(112)
				row.colugoRecipeInfo:SetTextColor(0.75, 0.9, 1)
			end

			local skillIndex = getRowSkillIndex(row, row, offset)
			local name, skillType
			if skillIndex and GetTradeSkillInfo then
				name, skillType = GetTradeSkillInfo(skillIndex)
			end
			if name and skillType ~= 'header' then
				local itemLevel = getCraftedItemLevel(skillIndex)
				local currentCrafts, vendorCrafts = getCraftCounts(skillIndex)
				local parts = {}
				if itemLevel then
					table.insert(parts, 'ilvl ' .. itemLevel)
				end
				if currentCrafts ~= nil then
					table.insert(parts, tostring(currentCrafts) .. (currentCrafts == 1 and ' craft' or ' crafts'))
				end
				if currentCrafts ~= nil and vendorCrafts and vendorCrafts > currentCrafts then
					table.insert(parts, '(' .. vendorCrafts .. ' w/vendor)')
				end
				if #parts > 0 then
					row.colugoRecipeInfo:SetText(table.concat(parts, ' · '))
					row.colugoRecipeInfo:Show()
				else
					row.colugoRecipeInfo:Hide()
				end
			else
				row.colugoRecipeInfo:Hide()
			end
		end
	end
	updateSelectedInfo()
end

local function hookTradeSkillUpdates()
	if not hookedUpdate and type(TradeSkillFrame_Update) == 'function' then
		hooksecurefunc('TradeSkillFrame_Update', updateRows)
		hookedUpdate = true
	end
	if not hookedSelection and type(TradeSkillFrame_SetSelection) == 'function' then
		hooksecurefunc('TradeSkillFrame_SetSelection', function(skillIndex)
			updateSelectedInfo(skillIndex)
		end)
		hookedSelection = true
	end
end

local function refresh()
	hookTradeSkillUpdates()
	if C_Timer and C_Timer.After then
		C_Timer.After(0, updateRows)
	else
		updateRows()
	end
end

addon:RegisterEvent('TRADE_SKILL_SHOW', refresh)
addon:RegisterEvent('TRADE_SKILL_LIST_UPDATE', refresh)
addon:RegisterEvent('TRADE_SKILL_UPDATE', refresh)
addon:RegisterEvent('BAG_UPDATE_DELAYED', refresh)
addon:RegisterEvent('MERCHANT_SHOW', function()
	getMerchantItems()
	refresh()
end)
addon:RegisterEvent('MERCHANT_UPDATE', function()
	getMerchantItems()
	refresh()
end)
addon:RegisterEvent('MERCHANT_CLOSED', function()
	refresh()
end)

addon:RegisterEvent('ADDON_LOADED', function(_, _, loadedName)
	if loadedName == 'Blizzard_TradeSkillUI' then
		hookTradeSkillUpdates()
	end
end)
