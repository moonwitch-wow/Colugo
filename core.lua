local addonName, addon = ...

addon.name = addonName
addon.PLAYER_CLASS = UnitClassBase and UnitClassBase('player') or select(2, UnitClass('player'))

local PREFIX = '|cff88c0d0Colugo:|r'

function addon:Print(...)
	print(PREFIX, ...)
end

-- Event handling
local eventFrame = CreateFrame('Frame')
local eventHandlers = {}

eventFrame:SetScript('OnEvent', function(_, event, ...)
	local handlers = eventHandlers[event]
	if not handlers then
		return
	end

	for _, handler in ipairs(handlers) do
		handler(addon, event, ...)
	end
end)

function addon:RegisterEvent(event, handler)
	if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(event) then
		return
	end

	if not eventHandlers[event] then
		eventHandlers[event] = {}
		eventFrame:RegisterEvent(event)
	end

	table.insert(eventHandlers[event], handler)
end

function addon:UnregisterEvent(event, handler)
	local handlers = eventHandlers[event]
	if not handlers then
		return
	end

	for index = #handlers, 1, -1 do
		if handlers[index] == handler then
			table.remove(handlers, index)
		end
	end

	if #handlers == 0 then
		eventHandlers[event] = nil
		eventFrame:UnregisterEvent(event)
	end
end

function addon:OnLogin(handler)
	if IsLoggedIn() then
		handler(addon)
	else
		self:RegisterEvent('PLAYER_LOGIN', handler)
	end
end

-- Combat-safe deferred execution
local deferred = {}

addon:RegisterEvent('PLAYER_REGEN_ENABLED', function()
	while #deferred > 0 do
		local task = table.remove(deferred, 1)
		task.func(unpack(task.args, 1, task.n))
	end
end)

function addon:Defer(func, ...)
	if InCombatLockdown() then
		table.insert(deferred, {
			func = func,
			args = { ... },
			n = select('#', ...),
		})
	else
		func(...)
	end
end

-- Slash command helper: addon:RegisterSlash('/cmd1', '/cmd2', handler)
local slashCount = 0
function addon:RegisterSlash(...)
	local count = select('#', ...)
	local handler = select(count, ...)
	assert(type(handler) == 'function', 'RegisterSlash expects a handler function as the last argument')

	slashCount = slashCount + 1
	local id = addonName:upper() .. '_' .. slashCount

	for index = 1, count - 1 do
		local cmd = select(index, ...)
		_G['SLASH_' .. id .. index] = cmd
	end

	SlashCmdList[id] = handler
end

-- Initialize SavedVariables
addon:RegisterEvent('ADDON_LOADED', function(_, _, loadedName)
	if loadedName ~= addonName then
		return
	end

	ColugoDB = ColugoDB or {}
	ColugoCharDB = ColugoCharDB or {}
end)
