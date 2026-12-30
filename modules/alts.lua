local _, addon = ...

-- Tracks your characters per realm & faction (class, level, professions, gold)
-- into ColugoDB.alts so you can view same-faction alts via /colugo alts (profs)
-- and pick recipients with professions right from the Send Mail window.

local function getClassColorHex(classFile)
	if C_ClassColor and C_ClassColor.GetClassColor and classFile then
		local color = C_ClassColor.GetClassColor(classFile)
		if color then
			return color:GenerateHexColor()
		end
	end

	local fallback = RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile]
	if fallback then
		if fallback.colorStr then
			return fallback.colorStr
		elseif fallback.r and fallback.g and fallback.b then
			return string.format('ff%02x%02x%02x', math.floor(fallback.r * 255 + 0.5), math.floor(fallback.g * 255 + 0.5), math.floor(fallback.b * 255 + 0.5))
		end
	end

	return 'ffffffff'
end

local function formatGold(copper)
	copper = tonumber(copper) or 0
	local gold = math.floor(copper / 10000)
	local silver = math.floor((copper % 10000) / 100)
	local cop = copper % 100

	if gold > 0 then
		return string.format('%dg %ds', gold, silver)
	elseif silver > 0 then
		return string.format('%ds %dc', silver, cop)
	end
	return string.format('%dc', cop)
end

local function addProfessionSlot(list, slot)
	if not slot then
		return
	end

	local name, icon, skill, maxSkill = GetProfessionInfo(slot)
	if name then
		table.insert(list, {
			name = name,
			icon = icon,
			skill = skill or 0,
			max = maxSkill or 0,
		})
	end
end

local function scanProfessions()
	local primary = {}
	local secondary = {}

	if GetProfessions and GetProfessionInfo then
		local prof1, prof2, arch, fish, cook, firstAid = GetProfessions()
		addProfessionSlot(primary, prof1)
		addProfessionSlot(primary, prof2)
		addProfessionSlot(secondary, cook)
		addProfessionSlot(secondary, fish)
		addProfessionSlot(secondary, arch)
		addProfessionSlot(secondary, firstAid)
	elseif GetNumSkillLines and GetSkillLineInfo then
		local section
		local primaryHeader = TRADE_SKILLS or 'Professions'
		local secondaryHeader = SECONDARY_SKILLS or 'Secondary Skills'

		for index = 1, GetNumSkillLines() do
			local name, isHeader, _, skillRank, _, _, skillMaxRank = GetSkillLineInfo(index)
			if isHeader then
				if name == primaryHeader then
					section = 'primary'
				elseif name == secondaryHeader then
					section = 'secondary'
				else
					section = nil
				end
			elseif section and name then
				local target = (section == 'primary') and primary or secondary
				table.insert(target, {
					name = name,
					skill = skillRank or 0,
					max = skillMaxRank or 0,
				})
			end
		end
	end

	return primary, secondary
end

local function getCharacterFullName(unit, fallbackName)
	if NameUtil and NameUtil.GetUnmodifiedUnitFullName then
		local fullName = NameUtil.GetUnmodifiedUnitFullName(unit)
		if type(fullName) == 'string' and fullName ~= '' then
			return fullName
		end
	end
	return fallbackName
end

local function saveCurrentCharacter()
	local name = UnitName('player')
	local realm = GetRealmName()
	local fullName = getCharacterFullName('player', name)
	local faction = UnitFactionGroup('player')
	if not name or not realm or not faction or faction == 'Neutral' then
		return
	end

	ColugoDB = ColugoDB or {}
	ColugoDB.alts = ColugoDB.alts or {}
	ColugoDB.alts[realm] = ColugoDB.alts[realm] or {}

	local primary, secondary = scanProfessions()
	local existing = ColugoDB.alts[realm][name] or {}
	if (not fullName or fullName == name) and existing.fullName then
		fullName = existing.fullName
	end

	-- Don't wipe previously recorded professions if skill lines haven't populated yet during early login
	if #primary == 0 and existing.professions and #existing.professions > 0 then
		primary = existing.professions
	end
	if #secondary == 0 and existing.secondary and #existing.secondary > 0 then
		secondary = existing.secondary
	end

	ColugoDB.alts[realm][name] = {
		name = name,
		fullName = fullName,
		realm = realm,
		class = addon.PLAYER_CLASS,
		faction = faction,
		level = UnitLevel('player') or existing.level or 1,
		money = GetMoney() or existing.money or 0,
		professions = primary,
		secondary = secondary,
		lastSeen = time(),
	}
end

-- Returns sorted list of alts on the current realm matching the player's faction
function addon:GetFactionAlts(includeSelf)
	local realm = GetRealmName()
	local faction = UnitFactionGroup('player')
	local myName = UnitName('player')

	local results = {}
	local realmAlts = ColugoDB and ColugoDB.alts and ColugoDB.alts[realm]
	if not realmAlts then
		return results
	end

	for altName, info in pairs(realmAlts) do
		if info.faction == faction and (includeSelf or altName ~= myName) then
			table.insert(results, info)
		end
	end

	table.sort(results, function(a, b)
		if (a.level or 0) ~= (b.level or 0) then
			return (a.level or 0) > (b.level or 0)
		end
		return (a.name or '') < (b.name or '')
	end)

	return results
end

function addon:FormatProfessions(profList)
	if not profList or #profList == 0 then
		return nil
	end

	local parts = {}
	for _, prof in ipairs(profList) do
		if prof.skill and prof.skill > 0 then
			table.insert(parts, string.format('%s %d', prof.name, prof.skill))
		else
			table.insert(parts, prof.name)
		end
	end
	return table.concat(parts, ', ')
end

function addon:FormatAltLabel(alt, includeSecondary, includeMoney)
	local hex = getClassColorHex(alt.class)
	local nameText = string.format('|c%s%s|r', hex, alt.name)
	local levelText = string.format('|cffaaaaaa(%d)|r', alt.level or 1)
	local profText = self:FormatProfessions(alt.professions) or '|cff777777No professions|r'

	local line = string.format('%s %s — |cff99ccff%s|r', nameText, levelText, profText)

	if includeSecondary then
		local secText = self:FormatProfessions(alt.secondary)
		if secText then
			line = line .. string.format(' |cff888888[%s]|r', secText)
		end
	end

	if includeMoney and alt.money then
		line = line .. string.format(' |cffffd100(%s)|r', formatGold(alt.money))
	end

	return line
end

function addon:FormatAltFullName(alt)
	return (alt.fullName and alt.fullName ~= '' and alt.fullName) or alt.name
end

function addon:FormatAltMailLabel(alt)
	local hex = getClassColorHex(alt.class)
	local nameText = string.format('|c%s%s|r', hex, self:FormatAltFullName(alt))
	local professions = self:FormatProfessions(alt.professions)
	if not professions or professions == '' then
		professions = '|cff777777No professions|r'
	else
		professions = '|cff99ccff' .. professions .. '|r'
	end
	local secondary = self:FormatProfessions(alt.secondary)
	if secondary then
		professions = professions .. ' |cff888888[' .. secondary .. ']|r'
	end
	return nameText .. ' — ' .. professions
end

addon:OnLogin(saveCurrentCharacter)
addon:RegisterEvent('PLAYER_ENTERING_WORLD', saveCurrentCharacter)
addon:RegisterEvent('PLAYER_LEVEL_UP', function(_, _, newLevel)
	saveCurrentCharacter()
	local realm = GetRealmName()
	local name = UnitName('player')
	if newLevel and ColugoDB and ColugoDB.alts and ColugoDB.alts[realm] and ColugoDB.alts[realm][name] then
		ColugoDB.alts[realm][name].level = newLevel
	end
end)
addon:RegisterEvent('SKILL_LINES_CHANGED', saveCurrentCharacter)
addon:RegisterEvent('TRADE_SKILL_LIST_UPDATE', saveCurrentCharacter)
addon:RegisterEvent('TRADE_SKILL_SHOW', saveCurrentCharacter)
addon:RegisterEvent('PLAYER_MONEY', saveCurrentCharacter)

-- Command: /colugo alts [all | remove <Name>]  (alias: profs)
addon:RegisterCommand('alts', function(msg)
	local arg1, arg2 = (msg or ''):match('^%s*(%S*)%s*(%S*)')
	arg1 = arg1 and arg1:lower() or ''

	if arg1 == 'remove' or arg1 == 'delete' then
		if not arg2 or arg2 == '' then
			addon:Print('Usage: /colugo alts remove <CharacterName>')
			return
		end

		local realm = GetRealmName()
		local realmAlts = ColugoDB and ColugoDB.alts and ColugoDB.alts[realm]
		if realmAlts then
			for key in pairs(realmAlts) do
				if key:lower() == arg2:lower() then
					realmAlts[key] = nil
					addon:Print('Removed ' .. key .. ' from Colugo alt list.')
					return
				end
			end
		end
		addon:Print('No saved alt named "' .. arg2 .. '" on ' .. realm .. '.')
		return
	end

	saveCurrentCharacter()
	local faction = UnitFactionGroup('player') or ''
	local realm = GetRealmName() or ''
	local myName = UnitName('player')
	local alts = addon:GetFactionAlts(true)
	local showSecondary = (arg1 == 'all')

	addon:Print(string.format('%s alts on %s (%d):', faction, realm, #alts))
	for _, alt in ipairs(alts) do
		local marker = (alt.name == myName) and '|cff88c0d0*|r ' or '  '
		print(marker .. addon:FormatAltLabel(alt, showSecondary, true))
	end
	if #alts <= 1 then
		print('  |cff888888Log into your other ' .. faction .. ' alts once so Colugo can record their professions.|r')
	end
end, {
	aliases = { 'profs' },
	usage = '[all|remove <Name>]',
	description = 'Same-faction alts & professions',
})
