local _, addon = ...

-- Auto-updates spell ranks on Action Bars (Blizzard + ElvUI) and Click Casting
-- when you train higher ranks at a trainer (smartly preserves intentional downranks).

local MAX_ACTION_SLOTS = 180

local function getSettings()
	ColugoDB = ColugoDB or {}
	if type(ColugoDB.spellRanks) ~= 'table' then
		ColugoDB.spellRanks = {
			auto = true,
			clickCast = true,
		}
	end
	return ColugoDB.spellRanks
end

local function parseRank(subtext)
	if type(subtext) ~= 'string' or subtext == '' then
		return nil
	end
	local rankPrefix = (RANK or 'Rank'):gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])', '%%%1')
	local rankNum = subtext:match('^' .. rankPrefix .. '%s+(%d+)$')
		or subtext:match('^Rank%s+(%d+)$')
	return rankNum and tonumber(rankNum) or nil
end

local function getSpellNameAndSubtext(spellID)
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
	if not name and C_Spell and C_Spell.GetSpellInfo then
		local info = C_Spell.GetSpellInfo(spellID)
		name = info and info.name
	end
	if not name and GetSpellInfo then
		name = GetSpellInfo(spellID)
	end

	local subtext = (C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(spellID))
		or (GetSpellSubtext and GetSpellSubtext(spellID))
	return name, subtext
end

-- Scan player spellbook for the highest learned numeric rank of every spell
local function scanHighestRanks()
	local highestByName = {}
	local rankBySpellID = {}

	local playerBank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
	local spellItemType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell

	local function recordSpell(spellID, name, subtext, slot)
		if not spellID or not name then
			return
		end
		if (not subtext or subtext == '') then
			subtext = (C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(spellID))
				or (GetSpellSubtext and GetSpellSubtext(spellID))
		end

		local rank = parseRank(subtext)
		if rank and rank > 0 then
			rankBySpellID[spellID] = {
				name = name,
				rank = rank,
				subtext = subtext,
			}

			local existing = highestByName[name]
			if not existing or rank > existing.rank then
				highestByName[name] = {
					spellID = spellID,
					name = name,
					rank = rank,
					subtext = subtext,
					bookSlot = slot,
				}
			end
		end
	end

	if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
		for lineIndex = 1, C_SpellBook.GetNumSpellBookSkillLines() do
			local skillLine = C_SpellBook.GetSpellBookSkillLineInfo(lineIndex)
			if skillLine and not skillLine.shouldHide then
				for slot = skillLine.itemIndexOffset + 1, skillLine.itemIndexOffset + skillLine.numSpellBookItems do
					local itemInfo = C_SpellBook.GetSpellBookItemInfo(slot, playerBank)
					if itemInfo
						and itemInfo.itemType == spellItemType
						and not itemInfo.isOffSpec
						and itemInfo.spellID
						and itemInfo.name
					then
						recordSpell(itemInfo.spellID, itemInfo.name, itemInfo.subName, slot)
					end
				end
			end
		end
	elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
		local bookType = BOOKTYPE_SPELL or 'spell'
		for tabIndex = 1, GetNumSpellTabs() do
			local _, _, offset, numSlots, isGuild, offSpecID = GetSpellTabInfo(tabIndex)
			if not isGuild and (not offSpecID or offSpecID == 0) then
				for slot = offset + 1, offset + numSlots do
					local itemType, spellID = GetSpellBookItemInfo(slot, bookType)
					if itemType == 'SPELL' and spellID then
						local name, subtext
						if GetSpellBookItemName then
							name, subtext = GetSpellBookItemName(slot, bookType)
						end
						if not name then
							name, subtext = getSpellNameAndSubtext(spellID)
						end
						recordSpell(spellID, name, subtext, slot)
					end
				end
			end
		end
	end

	return highestByName, rankBySpellID
end

local function pickupHighestSpell(entry)
	local playerBank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0

	if entry.bookSlot then
		if C_SpellBook and C_SpellBook.PickupSpellBookItem then
			C_SpellBook.PickupSpellBookItem(entry.bookSlot, playerBank)
			if GetCursorInfo() == 'spell' then
				return true
			end
			ClearCursor()
		elseif PickupSpellBookItem then
			PickupSpellBookItem(entry.bookSlot, BOOKTYPE_SPELL or 'spell')
			if GetCursorInfo() == 'spell' then
				return true
			end
			ClearCursor()
		end
	end

	if C_Spell and C_Spell.PickupSpell then
		C_Spell.PickupSpell(entry.spellID)
		if GetCursorInfo() == 'spell' then
			return true
		end
		ClearCursor()
	elseif PickupSpell then
		PickupSpell(entry.spellID)
		if GetCursorInfo() == 'spell' then
			return true
		end
		ClearCursor()
	end

	return false
end

-- Remember the highest known rank per spell during this session so auto-upgrade
-- only upgrades spells that were previously max rank (preserving intentional downranks).
local knownMaxRank = {}

local function seedKnownRanks()
	local highestByName = scanHighestRanks()
	for name, entry in pairs(highestByName) do
		knownMaxRank[name] = entry.rank
	end
end

-- mode: 'auto' (respect intentional downranks), 'force' (upgrade all lower ranks), 'check' (dry run)
local function runRankUpgrade(mode)
	if mode ~= 'check' then
		if InCombatLockdown() then
			addon:Defer(runRankUpgrade, mode)
			return
		end
		if GetCursorInfo() then
			return
		end
	end

	local settings = getSettings()
	local highestByName, rankBySpellID = scanHighestRanks()
	local upgrades = {} -- upgrades[spellName] = { fromRank, toRank, barSlots = N, clickCast = bool }

	local function shouldUpgrade(name, currentRank, highestRank)
		if not currentRank or not highestRank or highestRank <= currentRank then
			return false
		end
		if mode == 'force' or mode == 'check' then
			return true
		end
		-- Auto mode: upgrade if the slot held the previous max rank (or we just saw a new max rank)
		local prevMax = knownMaxRank[name]
		return (not prevMax) or (currentRank >= prevMax)
	end

	local function resolveCurrentInfo(spellID)
		local cached = rankBySpellID[spellID]
		if cached then
			return cached.name, cached.rank
		end
		local name, subtext = getSpellNameAndSubtext(spellID)
		return name, parseRank(subtext)
	end

	-- 1. Scan Action Bar slots (shared underneath both Blizzard and ElvUI bars)
	for slot = 1, MAX_ACTION_SLOTS do
		local actionType, actionID = GetActionInfo(slot)
		if actionType == 'spell' and type(actionID) == 'number' then
			local name, currentRank = resolveCurrentInfo(actionID)
			local highest = name and highestByName[name]
			if highest and highest.spellID ~= actionID and shouldUpgrade(name, currentRank, highest.rank) then
				local ok = (mode == 'check')
				if mode ~= 'check' then
					if pickupHighestSpell(highest) then
						PlaceAction(slot)
						ClearCursor()
						ok = true
					end
				end

				if ok then
					local rec = upgrades[name] or { fromRank = currentRank, toRank = highest.rank, barSlots = 0, clickCast = false }
					if currentRank < rec.fromRank then
						rec.fromRank = currentRank
					end
					rec.barSlots = rec.barSlots + 1
					upgrades[name] = rec
				end
			end
		end
	end

	-- 2. Scan native Click Casting bindings (C_ClickBindings)
	local spellBindType = Enum and Enum.ClickBindingType and Enum.ClickBindingType.Spell
	if settings.clickCast and spellBindType and C_ClickBindings and C_ClickBindings.GetProfileInfo then
		local profile = C_ClickBindings.GetProfileInfo()
		local changed = false

		for _, info in ipairs(profile) do
			if info.type == spellBindType and type(info.actionID) == 'number' then
				local name, currentRank = resolveCurrentInfo(info.actionID)
				local highest = name and highestByName[name]
				if highest
					and highest.spellID ~= info.actionID
					and shouldUpgrade(name, currentRank, highest.rank)
					and C_ClickBindings.CanSpellBeClickBound(highest.spellID)
				then
					if mode ~= 'check' then
						info.actionID = highest.spellID
						changed = true
					end

					local rec = upgrades[name] or { fromRank = currentRank, toRank = highest.rank, barSlots = 0, clickCast = false }
					if currentRank < rec.fromRank then
						rec.fromRank = currentRank
					end
					rec.clickCast = true
					upgrades[name] = rec
				end
			end
		end

		if changed then
			C_ClickBindings.SetProfileByInfo(profile)
			if ClickBindingFrame and ClickBindingFrame:IsShown() and ClickBindingFrame.Refresh then
				ClickBindingFrame:Refresh()
			end
		end
	end

	-- Update known max ranks after checking
	for name, entry in pairs(highestByName) do
		knownMaxRank[name] = entry.rank
	end

	-- Report summary
	local count = 0
	for _ in pairs(upgrades) do
		count = count + 1
	end

	if count == 0 then
		if mode == 'force' then
			addon:Print('All action bar and click-cast spells are already at max rank.')
		elseif mode == 'check' then
			addon:Print('No lower-rank spells found on your action bars or click-cast profile.')
		end
		return
	end

	local verb = (mode == 'check') and 'Outdated spell ranks found:' or 'Upgraded spell ranks:'
	addon:Print(verb)
	for name, rec in pairs(upgrades) do
		local where = {}
		if rec.barSlots > 0 then
			table.insert(where, rec.barSlots == 1 and '1 bar slot' or (rec.barSlots .. ' bar slots'))
		end
		if rec.clickCast then
			table.insert(where, 'Click Casting')
		end
		print(string.format('  |cff99ccff%s|r: Rank %d -> Rank %d (%s)', name, rec.fromRank, rec.toRank, table.concat(where, ' + ')))
	end
end

local pendingTimer
local function scheduleAutoUpgrade()
	local settings = getSettings()
	if not settings.auto then
		seedKnownRanks()
		return
	end

	if pendingTimer then
		pendingTimer:Cancel()
	end

	pendingTimer = C_Timer.NewTimer(0.25, function()
		pendingTimer = nil
		runRankUpgrade('auto')
	end)
end

addon:OnLogin(seedKnownRanks)
addon:RegisterEvent('LEARNED_SPELL_IN_TAB', scheduleAutoUpgrade)
addon:RegisterEvent('SPELLS_CHANGED', scheduleAutoUpgrade)

-- Command: /colugo ranks [check | auto] (alias: updateranks)
addon:RegisterCommand('ranks', function(msg)
	local cmd = (msg or ''):match('^%s*(%S*)')
	cmd = cmd and cmd:lower() or ''
	local settings = getSettings()

	if cmd == 'check' then
		runRankUpgrade('check')
	elseif cmd == 'auto' then
		settings.auto = not settings.auto
		addon:Print('Auto spell-rank upgrades:', settings.auto and '|cff00ff00ON|r' or '|cffff5555OFF|r')
	else
		runRankUpgrade('force')
	end
end, {
	aliases = { 'updateranks' },
	usage = '[check|auto]',
	description = 'Upgrade action bar & click-cast spell ranks',
})
