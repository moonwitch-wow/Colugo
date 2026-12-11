local _, addon = ...

-- Compact scrollable vendor list (inspired by Tekkub's GnomishVendorShrinker):
-- Replaces the multi-page 2x5 vendor grid with a searchable, single-column scrollable list.
-- Right-Click to buy, Alt+Right-Click to buy a full stack, Shift+Click to split/link, Ctrl+Click to preview.

local ROW_HEIGHT = 22
local NUM_ROWS = 11

local function isEnabled()
	ColugoDB = ColugoDB or {}
	if ColugoDB.vendorShrinker == nil then
		ColugoDB.vendorShrinker = true
	end
	return ColugoDB.vendorShrinker
end

local function getMerchantItem(index)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local info = C_MerchantFrame.GetItemInfo(index)
		if type(info) == 'table' then
			return info
		end
	end
	if GetMerchantItemInfo then
		local name, texture, price, stackCount, numAvailable, r6, r7, r8 = GetMerchantItemInfo(index)
		if name then
			-- Classic Era returns 7 values (r6=isUsable, r7=extendedCost);
			-- MoP Classic / modern returns 8+ values (r6=isPurchasable, r7=isUsable, r8=extendedCost)
			local isPurchasable, isUsable, extendedCost
			if r8 ~= nil then
				isPurchasable, isUsable, extendedCost = r6, r7, r8
			else
				isPurchasable, isUsable, extendedCost = true, r6, r7
			end
			return {
				name = name,
				texture = texture,
				price = price or 0,
				stackCount = stackCount or 1,
				numAvailable = numAvailable or -1,
				isPurchasable = isPurchasable,
				isUsable = isUsable,
				hasExtendedCost = extendedCost,
			}
		end
	end
end

local function getItemQualityColor(link)
	if not link then
		return 1, 1, 1
	end

	local quality
	if C_Item and C_Item.GetItemInfo then
		quality = select(3, C_Item.GetItemInfo(link))
	elseif GetItemInfo then
		quality = select(3, GetItemInfo(link))
	end

	if quality then
		if C_Item and C_Item.GetItemQualityColor then
			local r, g, b = C_Item.GetItemQualityColor(quality)
			if r then
				return r, g, b
			end
		end
		local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		if c then
			return c.r, c.g, c.b
		end
	end

	return 1, 1, 1
end

local function formatMoney(copper)
	copper = tonumber(copper) or 0
	if copper <= 0 then
		return ''
	end

	if GetCoinTextureString then
		return GetCoinTextureString(copper, 11)
	end

	local gold = math.floor(copper / 10000)
	local silver = math.floor((copper % 10000) / 100)
	local cop = copper % 100
	local parts = {}
	if gold > 0 then table.insert(parts, gold .. '|cffffd100g|r') end
	if silver > 0 or gold > 0 then table.insert(parts, silver .. '|cffc7c7cfs|r') end
	if cop > 0 or #parts == 0 then table.insert(parts, cop .. '|cffeda55fc|r') end
	return table.concat(parts, ' ')
end

local function formatCost(index, info)
	local parts = {}

	if info.price and info.price > 0 then
		table.insert(parts, formatMoney(info.price))
	end

	if info.hasExtendedCost and GetMerchantItemCostInfo and GetMerchantItemCostItem then
		local itemCount = GetMerchantItemCostInfo(index) or 0
		for i = 1, itemCount do
			local itemTexture, itemValue = GetMerchantItemCostItem(index, i)
			if itemTexture and itemValue and itemValue > 0 then
				table.insert(parts, string.format('%d|T%s:13:13:0:0|t', itemValue, tostring(itemTexture)))
			end
		end
	end

	return table.concat(parts, ' ')
end

local container
local searchBox
local rows = {}
local scrollTrack
local scrollThumb
local filteredItems = {}
local scrollOffset = 0

local function setBlizzardMerchantShown(show)
	local perPage = MERCHANT_ITEMS_PER_PAGE or 10
	for i = 1, perPage do
		local item = _G['MerchantItem' .. i]
		if item then
			item:SetShown(show)
		end
	end

	if MerchantPrevPageButton then MerchantPrevPageButton:SetShown(show) end
	if MerchantNextPageButton then MerchantNextPageButton:SetShown(show) end
	if MerchantPageText then MerchantPageText:SetShown(show) end
end

local function updateScrollbar()
	if not scrollTrack or not scrollThumb then
		return
	end

	local total = #filteredItems
	local maxOffset = math.max(0, total - NUM_ROWS)

	if maxOffset <= 0 then
		scrollTrack:Hide()
		return
	end

	scrollTrack:Show()
	local trackHeight = scrollTrack:GetHeight()
	local thumbHeight = math.max(20, math.floor(trackHeight * (NUM_ROWS / total)))
	scrollThumb:SetHeight(thumbHeight)

	local ratio = scrollOffset / maxOffset
	local yOffset = -math.floor(ratio * (trackHeight - thumbHeight))
	scrollThumb:ClearAllPoints()
	scrollThumb:SetPoint('TOP', scrollTrack, 'TOP', 0, yOffset)
end

local function renderRows()
	local total = #filteredItems
	local maxOffset = math.max(0, total - NUM_ROWS)
	if scrollOffset > maxOffset then
		scrollOffset = maxOffset
	end
	if scrollOffset < 0 then
		scrollOffset = 0
	end

	local hasScroll = maxOffset > 0
	local rightInset = hasScroll and -14 or -2

	for i = 1, NUM_ROWS do
		local row = rows[i]
		local entry = filteredItems[scrollOffset + i]

		if entry then
			local index = entry.index
			local info = entry.info
			local link = entry.link

			row.merchantIndex = index
			row.itemLink = link
			row.itemInfo = info

			row:ClearAllPoints()
			row:SetPoint('TOPLEFT', container.listArea, 'TOPLEFT', 0, -(i - 1) * ROW_HEIGHT)
			row:SetPoint('TOPRIGHT', container.listArea, 'TOPRIGHT', rightInset, -(i - 1) * ROW_HEIGHT)

			row.icon:SetTexture(info.texture or 134400)

			local soldOut = (info.numAvailable == 0)
			local unusable = (info.isUsable == false) or (info.isPurchasable == false)

			if soldOut then
				row.icon:SetVertexColor(0.4, 0.4, 0.4)
				row.nameText:SetTextColor(0.5, 0.5, 0.5)
			elseif unusable then
				row.icon:SetVertexColor(1, 0.25, 0.25)
				row.nameText:SetTextColor(1, 0.3, 0.3)
			else
				row.icon:SetVertexColor(1, 1, 1)
				local r, g, b = getItemQualityColor(link)
				row.nameText:SetTextColor(r, g, b)
			end

			local label = info.name or ''
			if info.stackCount and info.stackCount > 1 then
				label = label .. ' |cffaaaaaax' .. info.stackCount .. '|r'
			end
			if info.numAvailable and info.numAvailable > 0 then
				label = label .. ' |cffffd100[' .. info.numAvailable .. ']|r'
			elseif soldOut then
				label = label .. ' |cff888888[Sold Out]|r'
			end

			row.nameText:SetText(label)
			row.priceText:SetText(formatCost(index, info))

			-- Subtle zebra striping
			if (scrollOffset + i) % 2 == 0 then
				row.bg:SetColorTexture(1, 1, 1, 0.04)
			else
				row.bg:SetColorTexture(0, 0, 0, 0.14)
			end

			row:Show()
		else
			row.merchantIndex = nil
			row.itemLink = nil
			row.itemInfo = nil
			row:Hide()
		end
	end

	updateScrollbar()
end

local function rebuildFilteredList()
	wipe(filteredItems)

	local query = searchBox and (searchBox:GetText() or ''):lower():match('^%s*(.-)%s*$') or ''
	local numItems = GetMerchantNumItems and GetMerchantNumItems() or 0

	for index = 1, numItems do
		local info = getMerchantItem(index)
		if info and info.name then
			local link = GetMerchantItemLink and GetMerchantItemLink(index)
			if query == '' or info.name:lower():find(query, 1, true) then
				table.insert(filteredItems, {
					index = index,
					info = info,
					link = link,
				})
			end
		end
	end

	renderRows()
end

local function onRowClick(self, button)
	local index = self.merchantIndex
	if not index then
		return
	end

	local link = self.itemLink
	local info = self.itemInfo

	if IsModifiedClick('DRESSUP') and link and DressUpItemLink then
		DressUpItemLink(link)
		return
	end

	if IsModifiedClick('CHATLINK') and link then
		local activeEdit = (ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow())
			or (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
		if activeEdit then
			HandleModifiedItemClick(link)
			return
		end
	end

	if IsModifiedClick('SPLITSTACK') then
		local maxStack = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(index)) or 1
		local stackCount = (info and info.stackCount) or 1
		if maxStack > 1 then
			local maxQty = maxStack
			if info and info.numAvailable and info.numAvailable > 0 then
				maxQty = math.min(maxQty, info.numAvailable * stackCount)
			end
			if StackSplitFrame and StackSplitFrame.OpenStackSplitFrame then
				StackSplitFrame:OpenStackSplitFrame(maxQty, self, 'BOTTOMLEFT', 'TOPLEFT', stackCount)
			elseif OpenStackSplitFrame then
				OpenStackSplitFrame(maxQty, self, 'BOTTOMLEFT', 'TOPLEFT', stackCount)
			end
			return
		end
	end

	if button == 'RightButton' then
		if IsAltKeyDown() then
			local maxStack = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(index)) or 1
			BuyMerchantItem(index, maxStack)
		else
			BuyMerchantItem(index)
		end
	elseif button == 'LeftButton' and PickupMerchantItem then
		PickupMerchantItem(index)
	end
end

local function createRow(parent, idx)
	local row = CreateFrame('Button', nil, parent)
	row:SetHeight(ROW_HEIGHT)
	row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	row:RegisterForDrag('LeftButton')

	row.bg = row:CreateTexture(nil, 'BACKGROUND')
	row.bg:SetAllPoints()

	row.hl = row:CreateTexture(nil, 'HIGHLIGHT')
	row.hl:SetAllPoints()
	row.hl:SetColorTexture(1, 1, 1, 0.12)

	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(ROW_HEIGHT - 4, ROW_HEIGHT - 4)
	row.icon:SetPoint('LEFT', row, 'LEFT', 2, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	row.priceText = row:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
	row.priceText:SetPoint('RIGHT', row, 'RIGHT', -4, 0)
	row.priceText:SetJustifyH('RIGHT')

	row.nameText = row:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
	row.nameText:SetPoint('LEFT', row.icon, 'RIGHT', 6, 0)
	row.nameText:SetPoint('RIGHT', row.priceText, 'LEFT', -6, 0)
	row.nameText:SetJustifyH('LEFT')
	row.nameText:SetWordWrap(false)

	row.SplitStack = function(self, quantity)
		if self.merchantIndex and quantity and quantity > 0 then
			BuyMerchantItem(self.merchantIndex, quantity)
		end
	end

	row:SetScript('OnClick', onRowClick)
	row:SetScript('OnDragStart', function(self)
		if self.merchantIndex and PickupMerchantItem then
			PickupMerchantItem(self.merchantIndex)
		end
	end)
	row:SetScript('OnEnter', function(self)
		if not self.merchantIndex then
			return
		end
		GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
		GameTooltip:SetMerchantItem(self.merchantIndex)
		GameTooltip:Show()
		if IsModifiedClick('COMPAREITEMS') and GameTooltip_ShowCompareItem then
			GameTooltip_ShowCompareItem(GameTooltip)
		end
	end)
	row:SetScript('OnLeave', function()
		GameTooltip:Hide()
	end)

	rows[idx] = row
	return row
end

local function createVendorUI()
	if container or not MerchantFrame then
		return
	end

	container = CreateFrame('Frame', 'ColugoVendorList', MerchantFrame)
	container:SetPoint('TOPLEFT', MerchantFrame, 'TOPLEFT', 10, -64)
	container:SetPoint('BOTTOMRIGHT', MerchantFrame, 'BOTTOMRIGHT', -10, 112)
	container:EnableMouseWheel(true)
	container:Hide()

	-- Search / filter input at top
	searchBox = CreateFrame('EditBox', 'ColugoVendorSearchBox', container, 'SearchBoxTemplate')
	searchBox:SetHeight(20)
	searchBox:SetPoint('TOPLEFT', container, 'TOPLEFT', 4, 0)
	searchBox:SetPoint('TOPRIGHT', container, 'TOPRIGHT', -2, 0)
	searchBox:SetAutoFocus(false)
	searchBox:HookScript('OnTextChanged', function()
		scrollOffset = 0
		rebuildFilteredList()
	end)
	searchBox:SetScript('OnEscapePressed', function(self)
		if self:GetText() ~= '' then
			self:SetText('')
		end
		self:ClearFocus()
	end)

	local E = _G.ElvUI and _G.ElvUI[1]
	local S = E and E:GetModule('Skins', true)
	if S and S.HandleEditBox then
		S:HandleEditBox(searchBox)
	end

	-- Scrollable list area beneath search box
	local listArea = CreateFrame('Frame', nil, container, 'BackdropTemplate')
	listArea:SetPoint('TOPLEFT', searchBox, 'BOTTOMLEFT', -4, -4)
	listArea:SetPoint('BOTTOMRIGHT', container, 'BOTTOMRIGHT', 0, 0)
	listArea:SetBackdrop({
		bgFile = [[Interface\Buttons\WHITE8x8]],
		edgeFile = [[Interface\Buttons\WHITE8x8]],
		edgeSize = 1,
	})
	listArea:SetBackdropColor(0.05, 0.05, 0.05, 0.6)
	listArea:SetBackdropBorderColor(0.25, 0.25, 0.25, 0.9)
	listArea:SetClipsChildren(true)
	container.listArea = listArea

	-- Minimal custom scrollbar
	scrollTrack = CreateFrame('Frame', nil, listArea)
	scrollTrack:SetWidth(8)
	scrollTrack:SetPoint('TOPRIGHT', listArea, 'TOPRIGHT', -2, -2)
	scrollTrack:SetPoint('BOTTOMRIGHT', listArea, 'BOTTOMRIGHT', -2, 2)
	local trackBg = scrollTrack:CreateTexture(nil, 'BACKGROUND')
	trackBg:SetAllPoints()
	trackBg:SetColorTexture(0, 0, 0, 0.4)

	scrollThumb = CreateFrame('Frame', nil, scrollTrack)
	scrollThumb:SetWidth(6)
	scrollThumb:SetPoint('TOP', scrollTrack, 'TOP', 0, 0)
	scrollThumb:EnableMouse(true)
	local thumbTex = scrollThumb:CreateTexture(nil, 'ARTWORK')
	thumbTex:SetAllPoints()
	thumbTex:SetColorTexture(0.55, 0.75, 0.85, 0.75)

	-- Drag-to-scroll on thumb
	local dragging = false
	scrollThumb:SetScript('OnMouseDown', function(_, btn)
		if btn == 'LeftButton' then
			dragging = true
		end
	end)
	scrollThumb:SetScript('OnMouseUp', function()
		dragging = false
	end)
	scrollThumb:SetScript('OnUpdate', function()
		if not dragging then
			return
		end
		local maxOffset = math.max(0, #filteredItems - NUM_ROWS)
		if maxOffset <= 0 then
			return
		end
		local _, cursorY = GetCursorPosition()
		cursorY = cursorY / scrollTrack:GetEffectiveScale()
		local top = scrollTrack:GetTop()
		local height = scrollTrack:GetHeight()
		if not top or not height or height <= 0 then
			return
		end
		local ratio = math.max(0, math.min(1, (top - cursorY) / height))
		local newOffset = math.floor(ratio * maxOffset + 0.5)
		if newOffset ~= scrollOffset then
			scrollOffset = newOffset
			renderRows()
		end
	end)

	container:SetScript('OnMouseWheel', function(_, delta)
		local step = IsShiftKeyDown() and NUM_ROWS or 3
		scrollOffset = scrollOffset - (delta * step)
		renderRows()
	end)

	for i = 1, NUM_ROWS do
		createRow(listArea, i)
	end
end

local function updateVendorView()
	if not MerchantFrame or not MerchantFrame:IsShown() then
		return
	end

	createVendorUI()

	if isEnabled() and MerchantFrame.selectedTab == 1 then
		setBlizzardMerchantShown(false)
		container:Show()
		rebuildFilteredList()
	else
		if container then
			container:Hide()
		end
		if MerchantFrame.selectedTab == 1 then
			setBlizzardMerchantShown(true)
		end
	end
end

addon:OnLogin(function()
	if MerchantFrame_Update then
		hooksecurefunc('MerchantFrame_Update', updateVendorView)
	end
end)

addon:RegisterEvent('MERCHANT_SHOW', function()
	scrollOffset = 0
	if searchBox then
		searchBox:SetText('')
		searchBox:ClearFocus()
	end
	updateVendorView()
end)

addon:RegisterEvent('MERCHANT_UPDATE', updateVendorView)

-- Toggle compact vendor list (/colugo vendor, alias: gvs)
addon:RegisterCommand('vendor', function()
	ColugoDB = ColugoDB or {}
	ColugoDB.vendorShrinker = not isEnabled()
	addon:Print('Compact vendor list:', ColugoDB.vendorShrinker and '|cff00ff00ON|r' or '|cffff5555OFF|r')
	if MerchantFrame and MerchantFrame:IsShown() and MerchantFrame_Update then
		MerchantFrame_Update()
	end
end, {
	aliases = { 'gvs' },
	description = 'Toggle compact vendor list',
})
