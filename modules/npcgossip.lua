local _, addon = ...

-- Skip the preliminary gossip page for taxi, vendor, and trainer interactions.
local selectingAction = false
local gossipFrameAlpha

local ACTIONS = {
	taxi = {
		icon = 'GOSSIP_ICON_TAXI',
		globals = { 'GOSSIP_OPTION_TAXI', 'TAXI_REQUEST', 'TAXI_REQUEST_TEXT', 'TAXI_OPTION' },
		phrases = {
			'show me where i can fly',
			'i would like to take a flight',
			'i want to take a flight',
		},
	},
	vendor = {
		icon = 'GOSSIP_ICON_VENDOR',
		globals = { 'GOSSIP_OPTION_VENDOR' },
		phrases = { "i'd like to browse your goods", 'i would like to browse your goods' },
	},
	trainer = {
		icon = 'GOSSIP_ICON_TRAINER',
		globals = { 'GOSSIP_OPTION_TRAINER', 'TRAINER_GREETING' },
		phrases = { 'train me' },
	},
}

local function normalizeOptionName(name)
	if type(name) ~= 'string' then
		return ''
	end
	return name:lower()
		:gsub('|c%x%x%x%x%x%x%x%x', '')
		:gsub('|r', '')
		:gsub('[%p%c]', ' ')
		:gsub('%s+', ' ')
		:match('^%s*(.-)%s*$')
end

local function classifyOption(name, optionType, icon)
	local normalizedName = normalizeOptionName(name)
	for action, definition in pairs(ACTIONS) do
		if optionType == action or (action == 'taxi' and optionType == 'flight') then
			return action
		end
		if _G[definition.icon] and icon == _G[definition.icon] then
			return action
		end
		for _, phrase in ipairs(definition.phrases) do
			if normalizedName == phrase then
				return action
			end
		end
		for _, globalName in ipairs(definition.globals) do
			local localizedPrompt = _G[globalName]
			if localizedPrompt and normalizedName == normalizeOptionName(localizedPrompt) then
				return action
			end
		end
	end
end

local function getUniqueAction(options, isModern)
	local foundAction, foundID
	for index, option in ipairs(options) do
		local name, optionType, icon, optionID
		if isModern then
			name = option.name
			optionType = option.type or option.optionType or option.gossipOptionType
			icon = option.icon
			optionID = option.gossipOptionID
		else
			name = option.name
			optionType = option.type
			optionID = index
		end

		local action = classifyOption(name, optionType, icon)
		if action then
			if foundID then
				return nil
			end
			foundAction = action
			foundID = optionID
		end
	end
	return foundAction, foundID
end

local function getGossipAction()
	local hasOptions = false
	if C_GossipInfo and C_GossipInfo.GetOptions then
		local options = C_GossipInfo.GetOptions() or {}
		hasOptions = #options > 0
		local action, optionID = getUniqueAction(options, true)
		if optionID then
			return 'modern', action, optionID, true
		end
	end
	if GetGossipOptions then
		local values = { GetGossipOptions() }
		hasOptions = hasOptions or #values > 0
		local options = {}
		for index = 1, #values, 2 do
			options[#options + 1] = {
				name = values[index],
				type = values[index + 1],
			}
		end
		local action, optionID = getUniqueAction(options, false)
		if optionID then
			return 'legacy', action, optionID, true
		end
	end
	return nil, nil, nil, hasOptions
end

local function performSelection(api, optionID)
	if optionID then
		if api == 'modern' and C_GossipInfo and C_GossipInfo.SelectOption then
			C_GossipInfo.SelectOption(optionID)
		elseif api == 'legacy' and SelectGossipOption then
			SelectGossipOption(optionID)
		end
	end
end

local function restoreGossipFrame()
	if gossipFrameAlpha ~= nil and GossipFrame then
		GossipFrame:SetAlpha(gossipFrameAlpha)
	end
	gossipFrameAlpha = nil
end

local function selectAction()
	if not selectingAction or (IsShiftKeyDown and IsShiftKeyDown()) then
		selectingAction = false
		restoreGossipFrame()
		return
	end

	local api, _, optionID = getGossipAction()
	performSelection(api, optionID)
	selectingAction = false
	restoreGossipFrame()
end

addon:RegisterEvent('GOSSIP_SHOW', function()
	if IsShiftKeyDown and IsShiftKeyDown() then
		return
	end

	local api, _, optionID = getGossipAction()
	if optionID then
		performSelection(api, optionID)
		return
	end

	selectingAction = true
	if GossipFrame then
		gossipFrameAlpha = GossipFrame:GetAlpha()
		GossipFrame:SetAlpha(0)
	end

	if C_Timer and C_Timer.After then
		C_Timer.After(0, selectAction)
	else
		selectAction()
	end
end)

