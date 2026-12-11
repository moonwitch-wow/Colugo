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

-- Subcommand registry: /colugo <action> [args] (with optional direct /<cmd> shortcuts)
local commands = {}
local commandList = {}

local function normalizeSlash(cmd)
	local lower = cmd:lower()
	if lower:sub(1, 1) == '/' then
		return lower
	end
	return '/' .. lower
end

function addon:RegisterCommand(name, handler, options)
	assert(type(name) == 'string' and name ~= '', 'RegisterCommand expects a non-empty command name')
	assert(type(handler) == 'function', 'RegisterCommand expects a handler function')

	local key = name:lower()
	local slashOption = options and options.slash
	local slashCmds

	if slashOption then
		slashCmds = {}
		if type(slashOption) == 'table' then
			for _, cmd in ipairs(slashOption) do
				table.insert(slashCmds, normalizeSlash(cmd))
			end
		elseif type(slashOption) == 'string' then
			table.insert(slashCmds, normalizeSlash(slashOption))
		elseif slashOption == true then
			table.insert(slashCmds, '/' .. key)
			if options and options.aliases then
				for _, alias in ipairs(options.aliases) do
					table.insert(slashCmds, '/' .. alias:lower())
				end
			end
		end

		if #slashCmds > 0 then
			local args = {}
			for _, cmd in ipairs(slashCmds) do
				table.insert(args, cmd)
			end
			table.insert(args, function(msg)
				handler(msg or '')
			end)
			self:RegisterSlash(unpack(args))
		end
	end

	local entry = {
		name = key,
		handler = handler,
		usage = options and options.usage or nil,
		description = options and options.description or nil,
		aliases = options and options.aliases or nil,
		slashCmds = slashCmds,
	}

	commands[key] = entry
	table.insert(commandList, entry)

	if entry.aliases then
		for _, alias in ipairs(entry.aliases) do
			commands[alias:lower()] = entry
		end
	end
end

function addon:RunCommand(name, arg)
	local entry = name and commands[name:lower()]
	if entry then
		entry.handler(arg or '')
		return true
	end
	return false
end

function addon:PrintCommands()
	local sorted = {}
	for _, entry in ipairs(commandList) do
		table.insert(sorted, entry)
	end
	table.sort(sorted, function(a, b)
		return a.name < b.name
	end)

	self:Print('Commands:')
	for _, entry in ipairs(sorted) do
		local line = '  |cff88c0d0/colugo ' .. entry.name .. '|r'
		if entry.aliases and #entry.aliases > 0 then
			local aliasText = {}
			for _, alias in ipairs(entry.aliases) do
				table.insert(aliasText, '|cff88c0d0' .. alias .. '|r')
			end
			line = line .. ' (' .. table.concat(aliasText, ', ') .. ')'
		end
		if entry.usage then
			line = line .. ' ' .. entry.usage
		end
		if entry.description then
			line = line .. ' - ' .. entry.description
		end
		if entry.slashCmds and #entry.slashCmds > 0 then
			line = line .. ' |cff666c7a[|r|cff88c0d0' .. table.concat(entry.slashCmds, '|r, |cff88c0d0') .. '|r|cff666c7a]|r'
		end
		print(line)
	end
	print('  |cff88c0d0Shortcuts:|r /tt <msg> | /cd | /complete <id> | /npcid | /mapid | /paste | /clear | /rl | /gm')
end

addon:RegisterSlash('/colugo', function(msg)
	local action, rest = (msg or ''):match('^%s*(%S+)%s*(.-)%s*$')
	if not action or action == '' or action:lower() == 'help' or action == '?' then
		addon:PrintCommands()
		return
	end

	local entry = commands[action:lower()]
	if entry then
		entry.handler(rest or '')
	else
		addon:Print('Unknown command "' .. action .. '". Type |cff88c0d0/colugo|r for available commands.')
	end
end)

-- Initialize SavedVariables
addon:RegisterEvent('ADDON_LOADED', function(_, _, loadedName)
	if loadedName ~= addonName then
		return
	end

	ColugoDB = ColugoDB or {}
	ColugoCharDB = ColugoCharDB or {}
end)
