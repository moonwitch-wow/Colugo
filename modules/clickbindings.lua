local _, addon = ...

-- Click-cast defaults and class profiles using Blizzard's native C_ClickBindings API.
-- Spells are resolved dynamically by name so Classic/Forever always binds your highest learned rank.

local function getModifierMask(modName)
	if not modName or modName == '' then
		return 0
	end

	modName = modName:upper()

	-- Use Blizzard's string helper if present
	local fromString = (C_ClickBindings and C_ClickBindings.GetModifiersFromString) or _G.GetModifiersFromString
	if fromString then
		local mask = fromString(modName)
		if mask and mask > 0 then
			return mask
		end
	end

	-- Resolve combined Left+Right modifier mask dynamically via GetStringFromModifiers
	local toString = _G.GetStringFromModifiers or (C_ClickBindings and C_ClickBindings.GetStringFromModifiers)
	if toString then
		local localized = _G[modName .. '_KEY']
		for _, mask in ipairs({ 3, 12, 48, 192 }) do
			local str = toString(mask)
			if str then
				local cleaned = str:gsub('[%-%s]+$', '')
				if (localized and cleaned == localized) or cleaned:upper() == modName then
					return mask
				end
			end
		end

		-- Fallback: combine individual left/right bits matching modName
		local combined = 0
		for bitIndex = 0, 7 do
			local bitVal = bit.lshift(1, bitIndex)
			local str = toString(bitVal)
			if str and str:upper():find(modName, 1, true) then
				combined = bit.bor(combined, bitVal)
			end
		end
		if combined > 0 then
			return combined
		end
	end

	return 0
end

local function parseModifiers(modString)
	if not modString or modString == '' then
		return 0
	end

	local mask = 0
	for token in modString:gmatch('[^%-]+') do
		mask = bit.bor(mask, getModifierMask(token))
	end
	return mask
end

local function getSpellInfoCompat(spellIdentifier)
	if C_Spell and C_Spell.GetSpellInfo then
		local info = C_Spell.GetSpellInfo(spellIdentifier)
		if info then
			return info.name, info.spellID
		end
	elseif GetSpellInfo then
		local name, _, _, _, _, _, spellID = GetSpellInfo(spellIdentifier)
		return name, spellID
	end
end

local function isKnownPlayerSpell(spellID, playerBank)
	if C_SpellBook and C_SpellBook.IsSpellInSpellBook then
		return C_SpellBook.IsSpellInSpellBook(spellID, playerBank, false)
	elseif IsPlayerSpell then
		return IsPlayerSpell(spellID)
	elseif IsSpellKnown then
		return IsSpellKnown(spellID)
	end
	return true
end

local function findHighestKnownSpellID(spellNames)
	if type(spellNames) == 'string' then
		spellNames = { spellNames }
	end

	local playerBank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
	local spellItemType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell

	for _, targetName in ipairs(spellNames) do
		-- 1. Try GetSpellInfo(name), which resolves highest known rank
		local name, spellID = getSpellInfoCompat(targetName)
		if spellID and C_ClickBindings.CanSpellBeClickBound(spellID) and isKnownPlayerSpell(spellID, playerBank) then
			return spellID, name
		end

		-- 2. Scan spellbook for the highest learned rank matching targetName
		if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
			local bestSpellID, bestName
			for lineIndex = 1, C_SpellBook.GetNumSpellBookSkillLines() do
				local skillLine = C_SpellBook.GetSpellBookSkillLineInfo(lineIndex)
				if skillLine and not skillLine.shouldHide then
					for slot = skillLine.itemIndexOffset + 1, skillLine.itemIndexOffset + skillLine.numSpellBookItems do
						local itemInfo = C_SpellBook.GetSpellBookItemInfo(slot, playerBank)
						if itemInfo
							and itemInfo.itemType == spellItemType
							and not itemInfo.isOffSpec
							and itemInfo.name == targetName
							and itemInfo.spellID
							and C_ClickBindings.CanSpellBeClickBound(itemInfo.spellID)
						then
							bestSpellID = itemInfo.spellID
							bestName = itemInfo.name
						end
					end
				end
			end

			if bestSpellID then
				return bestSpellID, bestName
			end
		elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
			local bookType = BOOKTYPE_SPELL or 'spell'
			local bestSpellID, bestName
			for tabIndex = 1, GetNumSpellTabs() do
				local _, _, offset, numSlots, isGuild, offSpecID = GetSpellTabInfo(tabIndex)
				if not isGuild and (not offSpecID or offSpecID == 0) then
					for slot = offset + 1, offset + numSlots do
						local itemType, id = GetSpellBookItemInfo(slot, bookType)
						if itemType == 'SPELL' and id then
							local slotName = GetSpellBookItemName and GetSpellBookItemName(slot, bookType)
							if slotName == targetName and C_ClickBindings.CanSpellBeClickBound(id) then
								bestSpellID = id
								bestName = slotName
							end
						end
					end
				end
			end

			if bestSpellID then
				return bestSpellID, bestName
			end
		end
	end
end

-- Default unit frame interactions (all classes)
local INTERACTION_TARGET = Enum and Enum.ClickBindingInteraction and Enum.ClickBindingInteraction.Target or 1
local INTERACTION_MENU = Enum and Enum.ClickBindingInteraction and Enum.ClickBindingInteraction.OpenContextMenu or 2

local DEFAULT_INTERACTIONS = {
	{
		button = 'LeftButton',
		modifiers = 'SHIFT',
		actionID = INTERACTION_TARGET,
	},
	{
		button = 'RightButton',
		modifiers = 'SHIFT',
		actionID = INTERACTION_MENU,
	},
}

-- Class-specific click-cast presets.
-- Each `spells` list is tried in order so higher/upgrade spells (e.g. Abolish Disease -> Cure Disease) fall back cleanly.
local CLASS_BINDINGS = {
	PRIEST = {
		{ button = 'LeftButton', modifiers = '', spells = { 'Renew' } },
		{ button = 'RightButton', modifiers = '', spells = { 'Lesser Heal', 'Heal', 'Flash Heal' } },
		{ button = 'MiddleButton', modifiers = '', spells = { 'Power Word: Shield' } },
		{ button = 'MiddleButton', modifiers = 'SHIFT', spells = { 'Resurrection' } },
		{ button = 'Button4', modifiers = '', spells = { 'Purify', 'Dispel Magic' } },
		{ button = 'Button4', modifiers = 'SHIFT', spells = { 'Abolish Disease', 'Cure Disease', 'Purify Disease', 'Mass Dispel' } },
	},
	PALADIN = {
		{ button = 'MiddleButton', modifiers = 'SHIFT', spells = { 'Redemption' } },
		{ button = 'Button4', modifiers = '', spells = { 'Cleanse', 'Purify' } },
		{ button = 'Button4', modifiers = 'SHIFT', spells = { 'Hand of Freedom', 'Blessing of Freedom', 'Cleanse Toxins' } },
	},
	DRUID = {
		{ button = 'MiddleButton', modifiers = 'SHIFT', spells = { 'Revive', 'Rebirth' } },
		{ button = 'Button4', modifiers = '', spells = { "Nature's Cure", 'Remove Corruption', 'Remove Curse' } },
		{ button = 'Button4', modifiers = 'SHIFT', spells = { 'Abolish Poison', 'Cure Poison' } },
	},
	SHAMAN = {
		{ button = 'MiddleButton', modifiers = 'SHIFT', spells = { 'Ancestral Spirit' } },
		{ button = 'Button4', modifiers = '', spells = { 'Purify Spirit', 'Cleanse Spirit', 'Cure Poison' } },
		{ button = 'Button4', modifiers = 'SHIFT', spells = { 'Cure Disease', 'Purge' } },
	},
	MONK = {
		{ button = 'MiddleButton', modifiers = 'SHIFT', spells = { 'Resuscitate' } },
		{ button = 'Button4', modifiers = '', spells = { 'Detox' } },
	},
	EVOKER = {
		{ button = 'MiddleButton', modifiers = 'SHIFT', spells = { 'Return' } },
		{ button = 'Button4', modifiers = '', spells = { 'Naturalize', 'Expunge' } },
		{ button = 'Button4', modifiers = 'SHIFT', spells = { 'Cauterizing Flame' } },
	},
}

local function formatBinding(button, modifiers)
	local toString = _G.GetStringFromModifiers or (C_ClickBindings and C_ClickBindings.GetStringFromModifiers)
	local modText = (toString and modifiers and modifiers > 0) and toString(modifiers) or ''
	if modText ~= '' then
		return modText .. ' + ' .. button
	end
	return button
end

local function applyClickBindings()
	if not C_ClickBindings or not C_ClickBindings.SetProfileByInfo or not Enum or not Enum.ClickBindingType then
		addon:Print('C_ClickBindings API is not available on this client.')
		return
	end

	if InCombatLockdown() then
		addon:Print('Cannot modify Click Casting bindings in combat.')
		return
	end

	local profile = {}
	local applied = {}
	local skipped = {}

	-- 1. Default interactions (Shift-Left = Target, Shift-Right = Context Menu)
	for _, entry in ipairs(DEFAULT_INTERACTIONS) do
		local modMask = parseModifiers(entry.modifiers)
		table.insert(profile, {
			type = Enum.ClickBindingType.Interaction,
			actionID = entry.actionID,
			button = entry.button,
			modifiers = modMask,
		})
	end

	-- 2. Class-specific spell bindings
	local classBindings = CLASS_BINDINGS[addon.PLAYER_CLASS]
	if classBindings then
		for _, entry in ipairs(classBindings) do
			local spellID, spellName = findHighestKnownSpellID(entry.spells)
			if spellID then
				local modMask = parseModifiers(entry.modifiers)
				table.insert(profile, {
					type = Enum.ClickBindingType.Spell,
					actionID = spellID,
					button = entry.button,
					modifiers = modMask,
				})
				table.insert(applied, formatBinding(entry.button, modMask) .. ' -> ' .. (spellName or spellID))
			else
				table.insert(skipped, entry.spells[1])
			end
		end
	end

	C_ClickBindings.SetProfileByInfo(profile)

	if ClickBindingFrame and ClickBindingFrame:IsShown() and ClickBindingFrame.Refresh then
		ClickBindingFrame:Refresh()
	end

	addon:Print('Applied click-cast defaults (Shift+Left = Target, Shift+Right = Menu).')
	for _, line in ipairs(applied) do
		print('  ' .. line)
	end
	if #skipped > 0 then
		addon:Print('Skipped unlearned spells: ' .. table.concat(skipped, ', '))
	end
end

local function dumpClickBindings()
	if not C_ClickBindings then
		addon:Print('C_ClickBindings API is not available.')
		return
	end

	local profile = C_ClickBindings.GetProfileInfo()
	addon:Print('Current click-cast bindings (' .. #profile .. '):')
	local bindingType = Enum and Enum.ClickBindingType
	local interactionType = Enum and Enum.ClickBindingInteraction

	for _, info in ipairs(profile) do
		local label
		if bindingType and info.type == bindingType.Interaction then
			label = (interactionType and info.actionID == interactionType.Target) and 'Target Unit'
				or (interactionType and info.actionID == interactionType.OpenContextMenu) and 'Open Menu'
				or ('Interaction #' .. tostring(info.actionID))
		elseif bindingType and info.type == bindingType.Spell then
			local spellName = getSpellInfoCompat(info.actionID)
			label = (spellName or 'Spell') .. ' (' .. info.actionID .. ')'
		elseif bindingType and info.type == bindingType.Macro then
			label = 'Macro: ' .. (GetMacroInfo(info.actionID) or tostring(info.actionID))
		else
			label = 'Type ' .. tostring(info.type) .. ' (' .. tostring(info.actionID) .. ')'
		end

		print('  ' .. formatBinding(info.button or '?', info.modifiers or 0) .. ' -> ' .. label)
	end
end

local function toggleClickBindingUI()
	if not ToggleClickBindingFrame then
		if C_AddOns and C_AddOns.LoadAddOn then
			pcall(C_AddOns.LoadAddOn, 'Blizzard_ClickBindingUI')
		elseif LoadAddOn then
			pcall(LoadAddOn, 'Blizzard_ClickBindingUI')
		end
	end

	if ToggleClickBindingFrame then
		ToggleClickBindingFrame()
	elseif ClickBindingFrame and ShowUIPanel and HideUIPanel then
		if ClickBindingFrame:IsShown() then
			HideUIPanel(ClickBindingFrame)
		else
			ShowUIPanel(ClickBindingFrame)
		end
	else
		addon:Print('Native Click Casting UI is not available on this client.')
	end
end

addon:RegisterCommand('clickcast', function(msg)
	local cmd = (msg or ''):match('^%s*(%S*)')
	cmd = cmd and cmd:lower() or ''

	if cmd == 'apply' then
		applyClickBindings()
	elseif cmd == 'dump' then
		dumpClickBindings()
	elseif cmd == 'reset' then
		if not C_ClickBindings or not C_ClickBindings.ResetCurrentProfile then
			addon:Print('C_ClickBindings API is not available on this client.')
			return
		end
		if InCombatLockdown() then
			addon:Print('Cannot reset Click Casting in combat.')
			return
		end
		C_ClickBindings.ResetCurrentProfile()
		if ClickBindingFrame and ClickBindingFrame:IsShown() and ClickBindingFrame.Refresh then
			ClickBindingFrame:Refresh()
		end
		addon:Print('Click-cast profile reset to Blizzard defaults.')
	else
		if InCombatLockdown() then
			addon:Print('Cannot open Click Casting in combat.')
			return
		end
		toggleClickBindingUI()
	end
end, {
	aliases = { 'cb' },
	slash = true,
	usage = '[apply|dump|reset]',
	description = 'Click Casting UI & presets',
})
