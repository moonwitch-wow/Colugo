local addonName, addon = ...

-- Compact Blizzard Interface Options panel for Colugo (Escape -> Options -> AddOns -> Colugo).

local ICON_PATH = [[Interface\AddOns\Colugo\Media\icon.tga]]

local panel
local category
local refreshCallbacks = {}

local function getMeta(field)
	if C_AddOns and C_AddOns.GetAddOnMetadata then
		return C_AddOns.GetAddOnMetadata(addonName, field)
	elseif GetAddOnMetadata then
		return GetAddOnMetadata(addonName, field)
	end
end

local function ensureTables()
	ColugoDB = ColugoDB or {}
	if type(ColugoDB.sparkles) ~= 'table' then
		ColugoDB.sparkles = { enabled = true, herbs = true, ore = true, quests = true, showUnable = true, difficultyColors = true }
	end
	if type(ColugoDB.maplevels) ~= 'table' then
		ColugoDB.maplevels = { enabled = true, labels = true, header = true, fishing = true, faction = true }
	end
	if type(ColugoDB.spellRanks) ~= 'table' then
		ColugoDB.spellRanks = { auto = true, clickCast = true }
	end
	if ColugoDB.vendorShrinker == nil then
		ColugoDB.vendorShrinker = true
	end
end

local function skinCheckBox(cb)
	local E = _G.ElvUI and _G.ElvUI[1]
	local S = E and E:GetModule('Skins', true)
	if S and S.HandleCheckBox then
		pcall(S.HandleCheckBox, S, cb)
	end
end

local function skinButton(btn)
	local E = _G.ElvUI and _G.ElvUI[1]
	local S = E and E:GetModule('Skins', true)
	if S and S.HandleButton then
		pcall(S.HandleButton, S, btn)
	end
end

local function createHeader(parent, text, x, y)
	local label = parent:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
	label:SetPoint('TOPLEFT', parent, 'TOPLEFT', x, y)
	label:SetText(text)

	local line = parent:CreateTexture(nil, 'ARTWORK')
	line:SetHeight(1)
	line:SetPoint('TOPLEFT', label, 'BOTTOMLEFT', 0, -3)
	line:SetWidth(255)
	line:SetColorTexture(0.35, 0.42, 0.50, 0.55)

	return label
end

local function createCheckbox(parent, text, tooltip, x, y, getValue, setValue)
	local cb = CreateFrame('CheckButton', nil, parent, 'UICheckButtonTemplate')
	cb:SetSize(24, 24)
	cb:SetPoint('TOPLEFT', parent, 'TOPLEFT', x, y)
	skinCheckBox(cb)

	local label = cb:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
	label:SetPoint('LEFT', cb, 'RIGHT', 5, 0)
	label:SetText(text)
	cb.label = label

	local textWidth = label:GetStringWidth() or 120
	cb:SetHitRectInsets(0, -(textWidth + 8), 0, 0)

	cb:SetScript('OnClick', function(self)
		setValue(self:GetChecked() and true or false)
	end)

	if tooltip then
		cb:SetScript('OnEnter', function(self)
			GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
			GameTooltip:SetText(text, 1, 1, 1)
			GameTooltip:AddLine(tooltip, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		cb:SetScript('OnLeave', function()
			GameTooltip:Hide()
		end)
	end

	table.insert(refreshCallbacks, function()
		cb:SetChecked(getValue() and true or false)
	end)

	return cb
end

local function createActionButton(parent, text, tooltip, x, y, width, onClick)
	local btn = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
	btn:SetSize(width or 165, 22)
	btn:SetPoint('TOPLEFT', parent, 'TOPLEFT', x, y)
	btn:SetText(text)
	skinButton(btn)

	btn:SetScript('OnClick', onClick)

	if tooltip then
		btn:SetScript('OnEnter', function(self)
			GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
			GameTooltip:SetText(text, 1, 1, 1)
			GameTooltip:AddLine(tooltip, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		btn:SetScript('OnLeave', function()
			GameTooltip:Hide()
		end)
	end

	return btn
end

local function syncPanel()
	ensureTables()
	for _, refresh in ipairs(refreshCallbacks) do
		refresh()
	end
end

local function buildPanel()
	if panel then
		return panel
	end

	ensureTables()

	panel = CreateFrame('Frame', 'ColugoOptionsPanel')
	panel.name = 'Colugo'
	panel:Hide()

	-- Header: Logo + Title + Version + Subtitle
	local icon = panel:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(36, 36)
	icon:SetPoint('TOPLEFT', panel, 'TOPLEFT', 16, -16)
	icon:SetTexture(ICON_PATH)

	local version = getMeta('Version') or '1.0.0'
	local title = panel:CreateFontString(nil, 'ARTWORK', 'GameFontNormalLarge')
	title:SetPoint('TOPLEFT', icon, 'TOPRIGHT', 12, -1)
	title:SetText('|cff88c0d0Colugo|r  |cff888888v' .. version .. '|r')

	local subtitle = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
	subtitle:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -4)
	subtitle:SetText('|cffaaaaaaPersonal QoL utilities, sparkles, map levels, click-casting, and chat setup.|r')

	local divider = panel:CreateTexture(nil, 'ARTWORK')
	divider:SetHeight(1)
	divider:SetPoint('TOPLEFT', icon, 'BOTTOMLEFT', 0, -12)
	divider:SetPoint('RIGHT', panel, 'RIGHT', -16, 0)
	divider:SetColorTexture(0.35, 0.42, 0.50, 0.45)

	-- Left Column: Gathering & Quest Sparkles + World Map Levels
	local leftX = 18
	local y = -76

	createHeader(panel, 'Gathering & Quest Sparkles', leftX, y)
	y = y - 28

	createCheckbox(
		panel,
		'Enable gathering & quest sparkles',
		'Shows a golden halo, rising motes, and twinkling stars on the nearby soft-interact herb, ore, or quest object.',
		leftX,
		y,
		function()
			return ColugoDB.sparkles.enabled ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.sparkles.enabled = checked
			if addon.RefreshSparkles then
				addon.RefreshSparkles()
			end
		end
	)
	y = y - 24

	createCheckbox(
		panel,
		'Herb sparkles',
		'Highlight nearby herbs identified by their gathering cursor.',
		leftX + 16,
		y,
		function()
			return ColugoDB.sparkles.herbs ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.sparkles.herbs = checked
			if addon.RefreshSparkles then
				addon.RefreshSparkles()
			end
		end
	)
	y = y - 24

	createCheckbox(
		panel,
		'Ore sparkles',
		'Highlight nearby ore veins identified by their mining cursor.',
		leftX + 16,
		y,
		function()
			return ColugoDB.sparkles.ore ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.sparkles.ore = checked
			if addon.RefreshSparkles then
				addon.RefreshSparkles()
			end
		end
	)
	y = y - 24

	createCheckbox(
		panel,
		'Quest object sparkles',
		'Highlight world objects related to an active quest.',
		leftX + 16,
		y,
		function()
			return ColugoDB.sparkles.quests ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.sparkles.quests = checked
			if addon.RefreshSparkles then
				addon.RefreshSparkles()
			end
		end
	)
	y = y - 24

	createCheckbox(
		panel,
		'Show unavailable nodes',
		'Keep showing sparkles on nodes you cannot gather (red when difficulty colors are enabled, or dimmed gold when off).',
		leftX + 16,
		y,
		function()
			return ColugoDB.sparkles.showUnable ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.sparkles.showUnable = checked
			if addon.RefreshSparkles then
				addon.RefreshSparkles()
			end
		end
	)
	y = y - 24

	createCheckbox(
		panel,
		'Color by gathering difficulty',
		'Color herb and ore sparkles by skill difficulty: red (cannot gather), orange, yellow, green, or gray. Off uses gold.',
		leftX + 16,
		y,
		function()
			return ColugoDB.sparkles.difficultyColors ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.sparkles.difficultyColors = checked
			if addon.RefreshSparkles then
				addon.RefreshSparkles()
			end
		end
	)
	y = y - 30

	createActionButton(
		panel,
		'Test Sparkles (5s)',
		'Previews the Twilighter-style halo and sparkle glow in the center of your screen.',
		leftX + 16,
		y,
		150,
		function()
			addon:RunCommand('sparkles', 'test')
		end
	)
	y = y - 38

	createHeader(panel, 'World Map Levels', leftX, y)
	y = y - 28

	createCheckbox(
		panel,
		'Enable World Map zone & fishing levels',
		'Displays zone combat levels, faction tags, and fishing skill tiers on the World Map.',
		leftX,
		y,
		function()
			return ColugoDB.maplevels.enabled ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.maplevels.enabled = checked
			if addon.RefreshMapLevels then
				addon.RefreshMapLevels()
			end
		end
	)
	y = y - 24

	createCheckbox(
		panel,
		'Continent zone labels',
		'Show combat level and fishing badges directly on continent maps.',
		leftX + 16,
		y,
		function()
			return ColugoDB.maplevels.labels ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.maplevels.labels = checked
			if addon.RefreshMapLevels then
				addon.RefreshMapLevels()
			end
		end
	)
	y = y - 24

	createCheckbox(
		panel,
		'Top summary bar',
		'Show hovered or active zone details in a compact bar at the top of the World Map.',
		leftX + 16,
		y,
		function()
			return ColugoDB.maplevels.header ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.maplevels.header = checked
			if addon.RefreshMapLevels then
				addon.RefreshMapLevels()
			end
		end
	)
	y = y - 24

	createCheckbox(
		panel,
		'Fishing skill levels',
		'Include minimum & zero-escape fishing skill levels for each zone.',
		leftX + 16,
		y,
		function()
			return ColugoDB.maplevels.fishing ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.maplevels.fishing = checked
			if addon.RefreshMapLevels then
				addon.RefreshMapLevels()
			end
		end
	)
	y = y - 24

	createCheckbox(
		panel,
		'Faction tags (A / H / C)',
		'Show Alliance, Horde, or Contested zone tags alongside level ranges.',
		leftX + 16,
		y,
		function()
			return ColugoDB.maplevels.faction ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.maplevels.faction = checked
			if addon.RefreshMapLevels then
				addon.RefreshMapLevels()
			end
		end
	)

	-- Right Column: Quality of Life & Quick Actions
	local rightX = 320
	local ry = -76

	createHeader(panel, 'Quality of Life', rightX, ry)
	ry = ry - 28

	createCheckbox(
		panel,
		'Compact scrollable vendor list',
		'Replaces the multi-page merchant grid with a searchable scrollable list (/colugo gvs).',
		rightX,
		ry,
		function()
			return ColugoDB.vendorShrinker ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.vendorShrinker = checked
			if MerchantFrame and MerchantFrame:IsShown() and MerchantFrame_Update then
				MerchantFrame_Update()
			end
		end
	)
	ry = ry - 24

	createCheckbox(
		panel,
		'Auto-upgrade trained spell ranks',
		'Automatically updates action bar spells when you train higher ranks.',
		rightX,
		ry,
		function()
			return ColugoDB.spellRanks.auto ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.spellRanks.auto = checked
		end
	)
	ry = ry - 24

	createCheckbox(
		panel,
		'Include Click Casting in rank upgrades',
		'Also upgrades spell ranks inside your native Click Casting profile.',
		rightX + 16,
		ry,
		function()
			return ColugoDB.spellRanks.clickCast ~= false
		end,
		function(checked)
			ensureTables()
			ColugoDB.spellRanks.clickCast = checked
		end
	)
	ry = ry - 44

	createHeader(panel, 'Quick Actions', rightX, ry)
	ry = ry - 30

	createActionButton(
		panel,
		'Open Click Casting',
		'Opens Blizzard\'s native Click Casting window (/cb or /clickcast).',
		rightX,
		ry,
		170,
		function()
			addon:RunCommand('clickcast', '')
		end
	)
	ry = ry - 28

	createActionButton(
		panel,
		'Apply Click Presets',
		'Applies Colugo\'s class click-cast preset using your highest known ranks (/cb apply).',
		rightX,
		ry,
		170,
		function()
			addon:RunCommand('clickcast', 'apply')
		end
	)
	ry = ry - 28

	createActionButton(
		panel,
		'Apply CVar Defaults',
		'Re-applies Colugo\'s recommended QoL CVars (/cvars).',
		rightX,
		ry,
		170,
		function()
			addon:RunCommand('cvars', '')
		end
	)
	ry = ry - 28

	createActionButton(
		panel,
		'Reset Chat Tabs',
		'Configures Gen, Log, Gld, Grp, Tell, and Loot chat tabs (/chatreset).',
		rightX,
		ry,
		170,
		function()
			addon:RunCommand('chat', '')
		end
	)
	ry = ry - 28

	createActionButton(
		panel,
		'Upgrade Spell Ranks Now',
		'Scans your action bars and click-cast bindings for outdated spell ranks (/colugo ranks).',
		rightX,
		ry,
		170,
		function()
			addon:RunCommand('ranks', '')
		end
	)
	ry = ry - 28

	createActionButton(
		panel,
		'List Alt Professions',
		'Prints your saved same-faction alts, professions, and gold to chat (/colugo alts).',
		rightX,
		ry,
		170,
		function()
			addon:RunCommand('alts', 'all')
		end
	)

	-- Footer
	local footer = panel:CreateFontString(nil, 'ARTWORK', 'GameFontDisableSmall')
	footer:SetPoint('BOTTOMLEFT', panel, 'BOTTOMLEFT', 16, 16)
	footer:SetText('Direct slash: /cb  /clickcast  /chatreset  /cvars   |   All commands: /colugo')

	panel:SetScript('OnShow', syncPanel)

	if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
		category = Settings.RegisterCanvasLayoutCategory(panel, 'Colugo')
		category.ID = 'Colugo'
		Settings.RegisterAddOnCategory(category)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(panel)
	end

	return panel
end

addon:OnLogin(buildPanel)

addon:RegisterCommand('options', function()
	if InCombatLockdown() then
		addon:Print('Cannot open options in combat.')
		return
	end

	buildPanel()
	if Settings and Settings.OpenToCategory and category then
		Settings.OpenToCategory(category:GetID())
	elseif InterfaceOptionsFrame_OpenToCategory and panel then
		InterfaceOptionsFrame_OpenToCategory(panel)
		InterfaceOptionsFrame_OpenToCategory(panel)
	end
end, {
	aliases = { 'opt', 'config' },
	description = 'Open Colugo options in Blizzard Settings',
})
