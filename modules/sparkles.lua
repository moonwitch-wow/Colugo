local addonName, addon = ...

-- Gathering & Quest Object Sparkles (implemented after Twilighter's WorldGlow + soft-target anchor):
-- Shows a pulsing golden halo, rising motes, and twinkling stars on the `softinteract` nameplate
-- for herbs, ore veins, and active-quest world objects while keeping the SoftTarget interact icon visible.

local MEDIA = 'Interface\\AddOns\\' .. addonName .. '\\Media\\'
local DEFAULT_OFFSET_Y = -40
local SETTINGS_VERSION = 4

local sin, cos, pi = math.sin, math.cos, math.pi

local DEFAULTS = {
	enabled = true,
	herbs = true,
	ore = true,
	quests = true,
	showUnable = true,
	offsetY = DEFAULT_OFFSET_Y,
}

local HERB_CURSOR_IDS = {
	[131018] = true,  -- Interface\Cursor\GatherHerbs.blp
	[131045] = false, -- Interface\Cursor\UnableGatherHerbs.blp
}

local ORE_CURSOR_IDS = {
	[131025] = true,  -- Interface\Cursor\Mine.blp
	[131052] = false, -- Interface\Cursor\UnableMine.blp
}

if GetFileIDFromPath then
	local id
	id = GetFileIDFromPath('Interface\\Cursor\\GatherHerbs')
	if id then HERB_CURSOR_IDS[id] = true end
	id = GetFileIDFromPath('Interface\\Cursor\\UnableGatherHerbs')
	if id then HERB_CURSOR_IDS[id] = false end
	id = GetFileIDFromPath('Interface\\Cursor\\Mine')
	if id then ORE_CURSOR_IDS[id] = true end
	id = GetFileIDFromPath('Interface\\Cursor\\UnableMine')
	if id then ORE_CURSOR_IDS[id] = false end
end

local SOFT_TARGET_CVARS = {
	SoftTargetInteract = '3',
	SoftTargetInteractRange = '60',
	SoftTargetInteractArc = '2',
	SoftTargetInteractOnlyInRange = '0',
	SoftTargetNameplateInteract = '1',
	SoftTargetIconGameObject = '1',
	SoftTargetLowPriorityIcons = '1',
}

local MIN_DISTANCE_CVARS = {
	nameplateGameObjectMaxDistance = 60,
}

local cvarApplied = false
local pendingCVarAction
local nodeHost
local activePlate
local currentNodeState
local previewTimer

local nodeEvents = CreateFrame('Frame')
local probeTexture = nodeEvents:CreateTexture()
probeTexture:Hide()

local function isSecret(value)
	return issecretvalue and issecretvalue(value)
end

local function safeCall(fn, ...)
	if not fn then
		return nil
	end
	local ok, res = pcall(fn, ...)
	if not ok or isSecret(res) then
		return nil
	end
	return res
end

local function getSettings()
	ColugoDB = ColugoDB or {}
	if type(ColugoDB.sparkles) ~= 'table' then
		ColugoDB.sparkles = {}
	end
	local s = ColugoDB.sparkles
	if (s.version or 0) < SETTINGS_VERSION then
		s.offsetY = DEFAULT_OFFSET_Y
		s.version = SETTINGS_VERSION
	end
	for key, default in pairs(DEFAULTS) do
		if s[key] == nil then
			s[key] = default
		end
	end
	if type(s.savedCVars) ~= 'table' then
		s.savedCVars = {}
	end
	return s
end

local function safeGetCVar(name)
	if C_CVar and C_CVar.GetCVar then
		return C_CVar.GetCVar(name)
	elseif GetCVar then
		return GetCVar(name)
	end
end

local function safeSetCVar(name, value)
	if InCombatLockdown() then
		return false
	end
	local current = safeGetCVar(name)
	if current == nil then
		return false
	end
	local strVal = tostring(value)
	if current == strVal then
		return true
	end
	if C_CVar and C_CVar.SetCVar then
		return pcall(C_CVar.SetCVar, name, strVal)
	elseif SetCVar then
		return pcall(SetCVar, name, strVal)
	end
	return false
end

local function applySoftTargetCVars()
	if InCombatLockdown() then
		pendingCVarAction = 'apply'
		return
	end
	local settings = getSettings()
	for name, value in pairs(SOFT_TARGET_CVARS) do
		if settings.savedCVars[name] == nil then
			local cur = safeGetCVar(name)
			settings.savedCVars[name] = cur ~= nil and cur or false
		end
		safeSetCVar(name, value)
	end
	for name, minValue in pairs(MIN_DISTANCE_CVARS) do
		local cur = safeGetCVar(name)
		if cur ~= nil then
			local num = tonumber(cur)
			if not num or num < minValue then
				if settings.savedCVars[name] == nil then
					settings.savedCVars[name] = cur
				end
				safeSetCVar(name, minValue)
			end
		end
	end
	cvarApplied = true
end

local function restoreSoftTargetCVars()
	local settings = getSettings()
	if not cvarApplied and not next(settings.savedCVars) then
		return
	end
	if InCombatLockdown() then
		pendingCVarAction = 'restore'
		return
	end
	for name, original in pairs(settings.savedCVars) do
		if original ~= false and original ~= nil then
			safeSetCVar(name, original)
		end
	end
	wipe(settings.savedCVars)
	cvarApplied = false
end

-- Twilighter WorldGlow (pulsing golden halo, rising motes, twinkling stars)
local function createWorldGlow(parent)
	local glow = CreateFrame('Frame', nil, parent)
	glow:SetAllPoints(parent)
	glow:EnableMouse(false)
	glow:SetFrameLevel(parent:GetFrameLevel() + 1)
	glow.elapsed = 0

	local function makeTexture(file, layer, r, g, b)
		local texture = glow:CreateTexture(nil, layer)
		texture:SetTexture(MEDIA .. file)
		texture:SetBlendMode('ADD')
		texture:SetVertexColor(r, g, b)
		return texture
	end

	local halo = makeTexture('halo.tga', 'BACKGROUND', 1, 0.68, 0.16)
	halo:SetPoint('CENTER')

	local motes, stars = {}, {}
	for i = 1, 4 do
		motes[i] = makeTexture('halo.tga', 'ARTWORK', 1, 0.86, 0.45)
		motes[i]:SetSize(12, 12)
	end
	for i = 1, 7 do
		stars[i] = {
			texture = makeTexture('star.tga', 'OVERLAY', 1, 0.92, 0.68),
			cycle = -1,
			duration = 1.1 + i * 0.13,
		}
	end

	glow:SetScript('OnShow', function(self)
		self.elapsed = 0
		halo:SetAlpha(0)
		for _, texture in ipairs(motes) do
			texture:SetAlpha(0)
		end
		for _, star in ipairs(stars) do
			star.cycle = -1
			star.texture:SetAlpha(0)
		end
	end)

	glow:SetScript('OnUpdate', function(self, elapsed)
		self.elapsed = self.elapsed + math.min(elapsed, 0.1)
		local t = self.elapsed
		local fade = math.min(t / 0.35, 1)
		local pulse = sin(t * 2.2)
		local diameter = 155 + pulse * 9
		halo:SetSize(diameter, diameter)
		halo:SetAlpha(fade * (0.4 + pulse * 0.06))

		for i, texture in ipairs(motes) do
			local rise = (t * 0.2 + i * 0.25) % 1
			texture:ClearAllPoints()
			texture:SetPoint('CENTER', self, 'CENTER',
				(i - 2.5) * 21 + sin(t + i) * 7, rise * 90 - 42)
			texture:SetAlpha(fade * sin(rise * pi) * 0.85)
		end

		for i, star in ipairs(stars) do
			local age = t / star.duration + i / 7
			local cycle = math.floor(age)
			if star.cycle ~= cycle then
				star.cycle = cycle
				local angle = math.random() * 2 * pi
				local radius = math.sqrt(math.random()) * 45
				star.texture:ClearAllPoints()
				star.texture:SetPoint('CENTER', self, 'CENTER',
					cos(angle) * radius, sin(angle) * radius)
				star.size = 19 + math.random() * 19
			end
			local brightness = sin((age - cycle) * pi) ^ 2
			local size = star.size * (0.65 + brightness * 0.35)
			star.texture:SetSize(size, size)
			star.texture:SetAlpha(fade * brightness)
		end
	end)

	return glow
end

-- Veil underlying nameplate bars/text while keeping SoftTargetFrame icon visible
local veiled = {}
local veiledPlate
local reveiling = false
local veilHooked = {}
local shownIcon

local function getSoftTargetHolder(plate)
	local uf = plate.UnitFrame
	local euf = plate.unitFrame
	local holder = (type(uf) == 'table' and uf.SoftTargetFrame)
		or (type(euf) == 'table' and euf.softTargetFrame)
		or plate.SoftTargetFrame
	return type(holder) == 'table' and holder or nil
end

local function keepVeiled(frame, alpha)
	if reveiling or veiled[frame] == nil then
		return
	end
	if type(alpha) == 'number' and not isSecret(alpha) then
		veiled[frame] = alpha
	end
	if alpha ~= 0 then
		reveiling = true
		pcall(frame.SetAlpha, frame, 0)
		reveiling = false
	end
end

local function veilFrame(frame)
	if type(frame) ~= 'table' or veiled[frame] ~= nil or frame == nodeHost or not frame.SetAlpha then
		return
	end
	if frame.IsForbidden and frame:IsForbidden() then
		return
	end
	local ok, alpha = pcall(frame.GetAlpha, frame)
	veiled[frame] = (ok and type(alpha) == 'number' and not isSecret(alpha)) and alpha or 1
	if not veilHooked[frame] and hooksecurefunc then
		veilHooked[frame] = true
		pcall(hooksecurefunc, frame, 'SetAlpha', keepVeiled)
	end
	reveiling = true
	pcall(frame.SetAlpha, frame, 0)
	reveiling = false
end

local function getChildren(frame)
	local ok, children = pcall(function() return { frame:GetChildren() } end)
	return ok and children or {}
end

local function showIconThrough(holder)
	if shownIcon or not holder.SetIgnoreParentAlpha then
		return
	end
	local ok, ignores = pcall(holder.IsIgnoringParentAlpha, holder)
	shownIcon = { frame = holder, ignored = ok and ignores == true }
	pcall(holder.SetIgnoreParentAlpha, holder, true)
end

local function veilUnitFrame(uf, holder)
	if type(uf) ~= 'table' then
		return
	end
	veilFrame(uf)
	if uf.GetChildren then
		for _, child in ipairs(getChildren(uf)) do
			local ok, ignores = pcall(function() return child:IsIgnoringParentAlpha() end)
			if ok and ignores == true and child ~= holder then
				veilFrame(child)
			end
		end
	end
end

local function veilContent(plate)
	local holder = getSoftTargetHolder(plate)
	veilUnitFrame(plate.UnitFrame, holder)
	veilUnitFrame(plate.unitFrame, holder)
	for _, child in ipairs(getChildren(plate)) do
		if child ~= holder and child ~= nodeHost then
			veilFrame(child)
		end
	end
	if holder then
		showIconThrough(holder)
	end
end

local function unveil()
	veiledPlate = nil
	reveiling = true
	for frame, alpha in pairs(veiled) do
		pcall(frame.SetAlpha, frame, alpha)
	end
	reveiling = false
	wipe(veiled)
	if shownIcon then
		pcall(shownIcon.frame.SetIgnoreParentAlpha, shownIcon.frame, shownIcon.ignored)
		shownIcon = nil
	end
end

local function veil(plate)
	if veiledPlate == plate then
		veilContent(plate)
		return
	end
	unveil()
	if type(plate) ~= 'table' then
		return
	end
	veiledPlate = plate
	veilContent(plate)
end

-- Classification
local function classifyQuestInteract(usable)
	if C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest then
		local ok, related = pcall(C_QuestLog.UnitIsRelatedToActiveQuest, 'softinteract')
		if ok and not isSecret(related) and related == true then
			return 'quest', usable ~= false
		end
	end
	return nil, false
end

local function classifySoftInteract()
	if not UnitIsGameObject then
		return nil, false
	end
	local ok, isObject = pcall(UnitIsGameObject, 'softinteract')
	if not ok or isSecret(isObject) or isObject ~= true then
		return nil, false
	end
	if not SetUnitCursorTexture then
		return classifyQuestInteract()
	end

	probeTexture:SetTexture(nil)
	local okCursor, hasCursor = pcall(SetUnitCursorTexture, probeTexture, 'softinteract', nil, true)
	if not okCursor or not hasCursor then
		return classifyQuestInteract()
	end

	local fileID = safeCall(probeTexture.GetTextureFileID, probeTexture)
	local tex = safeCall(probeTexture.GetTexture, probeTexture)
	local id = tonumber(fileID) or tonumber(tex)

	if id ~= nil then
		if HERB_CURSOR_IDS[id] ~= nil then
			return 'herb', HERB_CURSOR_IDS[id]
		end
		if ORE_CURSOR_IDS[id] ~= nil then
			return 'ore', ORE_CURSOR_IDS[id]
		end
	end

	local atlas = safeCall(probeTexture.GetAtlas, probeTexture)
	local pathOrAtlas = tostring(tex or '') .. ' ' .. tostring(atlas or '')
	local lower = pathOrAtlas:lower()
	if lower:find('gatherherbs', 1, true) then
		return 'herb', not lower:find('unable', 1, true)
	elseif lower:find('mine', 1, true) then
		return 'ore', not lower:find('unable', 1, true)
	end

	return classifyQuestInteract(not lower:find('unable', 1, true))
end

local function getSoftInteractNameplate()
	if not C_NamePlate then
		return nil
	end
	if C_NamePlate.GetNamePlateForUnit then
		local plate = safeCall(C_NamePlate.GetNamePlateForUnit, 'softinteract')
		if plate and not (plate.IsForbidden and plate:IsForbidden()) then
			return plate
		end
	end
	if C_NamePlate.GetNamePlates then
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
			if plate.namePlateUnitToken and safeCall(UnitIsUnit, plate.namePlateUnitToken, 'softinteract') == true then
				return plate
			end
		end
	end
	return nil
end

local function ensureNodeHost()
	if nodeHost then
		return nodeHost
	end
	nodeHost = CreateFrame('Frame', 'ColugoNodeSparkles', UIParent)
	nodeHost:SetSize(140, 140)
	nodeHost:EnableMouse(false)
	if nodeHost.SetIgnoreParentAlpha then
		nodeHost:SetIgnoreParentAlpha(true)
	end
	nodeHost:Hide()
	nodeHost.Glow = createWorldGlow(nodeHost)
	return nodeHost
end

local function hideNodeSparkles()
	if previewTimer then
		return
	end
	unveil()
	currentNodeState = nil
	activePlate = nil
	if nodeHost then
		nodeHost:Hide()
		nodeHost:ClearAllPoints()
		nodeHost:SetParent(UIParent)
	end
end

local function updateSoftTargetNode()
	if previewTimer then
		return
	end

	local settings = getSettings()
	if not settings.enabled or InCombatLockdown() then
		hideNodeSparkles()
		return
	end

	local nodeType, gatherable = classifySoftInteract()
	local allowed = (nodeType == 'herb' and settings.herbs)
		or (nodeType == 'ore' and settings.ore)
		or (nodeType == 'quest' and settings.quests)
	if not allowed or (not gatherable and not settings.showUnable) then
		hideNodeSparkles()
		return
	end

	local plate = getSoftInteractNameplate()
	if not plate or not plate:IsShown() then
		hideNodeSparkles()
		return
	end

	local host = ensureNodeHost()
	veil(plate)

	local stateKey = nodeType .. ':' .. (gatherable and '1' or '0')
	if currentNodeState ~= stateKey then
		currentNodeState = stateKey
		host.Glow:SetAlpha(gatherable and 1 or 0.65)
	end

	activePlate = plate
	host:SetParent(plate)
	local okStrata, strata = pcall(plate.GetFrameStrata, plate)
	if okStrata and type(strata) == 'string' and not isSecret(strata) then
		host:SetFrameStrata(strata)
	end
	local okLevel, level = pcall(plate.GetFrameLevel, plate)
	if okLevel and type(level) == 'number' and not isSecret(level) then
		host:SetFrameLevel(math.max(level - 1, 0))
	end
	host:ClearAllPoints()
	host:SetPoint('CENTER', plate, 'CENTER', 0, settings.offsetY or DEFAULT_OFFSET_Y)
	host:Show()
	host.Glow:Show()
end

local function scheduleNodeUpdate()
	updateSoftTargetNode()
	if C_Timer and C_Timer.After and getSettings().enabled then
		C_Timer.After(0, updateSoftTargetNode)
	end
end

local function refreshSparkles()
	local settings = getSettings()
	pendingCVarAction = nil
	if settings.enabled then
		applySoftTargetCVars()
		scheduleNodeUpdate()
	else
		hideNodeSparkles()
		restoreSoftTargetCVars()
	end
end

addon.RefreshSparkles = refreshSparkles

-- Events
addon:OnLogin(function()
	if getSettings().enabled then
		applySoftTargetCVars()
		scheduleNodeUpdate()
	end
end)

addon:RegisterEvent('VARIABLES_LOADED', function()
	if getSettings().enabled then
		applySoftTargetCVars()
		scheduleNodeUpdate()
	end
end)

addon:RegisterEvent('PLAYER_ENTERING_WORLD', function()
	if getSettings().enabled then
		applySoftTargetCVars()
		scheduleNodeUpdate()
	end
end)

addon:RegisterEvent('PLAYER_LOGOUT', function()
	hideNodeSparkles()
	restoreSoftTargetCVars()
end)

addon:RegisterEvent('PLAYER_REGEN_DISABLED', function()
	hideNodeSparkles()
end)

addon:RegisterEvent('PLAYER_REGEN_ENABLED', function()
	if pendingCVarAction == 'restore' then
		pendingCVarAction = nil
		restoreSoftTargetCVars()
	elseif getSettings().enabled then
		pendingCVarAction = nil
		applySoftTargetCVars()
		scheduleNodeUpdate()
	end
end)

addon:RegisterEvent('PLAYER_SOFT_INTERACT_CHANGED', scheduleNodeUpdate)
addon:RegisterEvent('QUEST_LOG_UPDATE', scheduleNodeUpdate)

addon:RegisterEvent('NAME_PLATE_UNIT_ADDED', function(_, _, unit)
	if unit and safeCall(UnitIsUnit, unit, 'softinteract') == true then
		updateSoftTargetNode()
	end
end)

addon:RegisterEvent('NAME_PLATE_UNIT_REMOVED', function(_, _, unit)
	local removedPlate = unit and C_NamePlate and C_NamePlate.GetNamePlateForUnit
		and safeCall(C_NamePlate.GetNamePlateForUnit, unit)
	if (removedPlate and removedPlate == activePlate)
		or (unit and safeCall(UnitIsUnit, unit, 'softinteract') == true)
	then
		hideNodeSparkles()
	end
end)

-- Command: /colugo sparkles [test|herbs|ore|quests|unable|offset <y>|status|on|off] (alias: sparkle)
addon:RegisterCommand('sparkles', function(msg)
	local cmd, arg = (msg or ''):match('^%s*(%S*)%s*(.-)%s*$')
	cmd = cmd and cmd:lower() or ''
	local settings = getSettings()

	if cmd == 'test' then
		if previewTimer then
			previewTimer:Cancel()
			previewTimer = nil
		end
		unveil()
		local host = ensureNodeHost()
		activePlate = nil
		currentNodeState = nil
		host.Glow:SetAlpha(1)
		host:SetParent(UIParent)
		host:SetFrameStrata('DIALOG')
		host:ClearAllPoints()
		host:SetPoint('CENTER', UIParent, 'CENTER', 0, 40)
		host:Show()
		host.Glow:Show()
		addon:Print('Previewing Twilighter-style sparkles for 5 seconds...')
		previewTimer = C_Timer.NewTimer(5, function()
			previewTimer = nil
			hideNodeSparkles()
			scheduleNodeUpdate()
		end)
	elseif cmd == 'on' then
		settings.enabled = true
		addon:Print('Sparkles: |cff00ff00ON|r')
		refreshSparkles()
	elseif cmd == 'off' then
		settings.enabled = false
		addon:Print('Sparkles: |cffff5555OFF|r')
		refreshSparkles()
	elseif cmd == 'herbs' or cmd == 'herb' then
		settings.herbs = not settings.herbs
		addon:Print('Herb sparkles:', settings.herbs and '|cff00ff00ON|r' or '|cffff5555OFF|r')
		scheduleNodeUpdate()
	elseif cmd == 'ore' or cmd == 'ores' or cmd == 'minerals' then
		settings.ore = not settings.ore
		addon:Print('Ore sparkles:', settings.ore and '|cff00ff00ON|r' or '|cffff5555OFF|r')
		scheduleNodeUpdate()
	elseif cmd == 'quest' or cmd == 'quests' then
		settings.quests = not settings.quests
		addon:Print('Quest object sparkles:', settings.quests and '|cff00ff00ON|r' or '|cffff5555OFF|r')
		scheduleNodeUpdate()
	elseif cmd == 'unable' or cmd == 'showunable' then
		settings.showUnable = not settings.showUnable
		addon:Print('Unavailable node sparkles:', settings.showUnable and '|cff00ff00ON|r' or '|cffff5555OFF|r')
		scheduleNodeUpdate()
	elseif cmd == 'offset' or cmd == 'y' then
		local value = tonumber(arg)
		if not value then
			addon:Print('Sparkle Y offset:', settings.offsetY, '(usage: /colugo sparkles offset <number>, default ' .. DEFAULT_OFFSET_Y .. ')')
		else
			settings.offsetY = value
			addon:Print('Sparkle Y offset set to:', settings.offsetY)
			if activePlate and nodeHost then
				nodeHost:ClearAllPoints()
				nodeHost:SetPoint('CENTER', activePlate, 'CENTER', 0, settings.offsetY)
			end
		end
	elseif cmd == 'status' then
		local function read(cb)
			local ok, val = pcall(cb)
			if not ok then return 'error' end
			if isSecret(val) then return 'restricted' end
			return tostring(val)
		end
		addon:Print(string.format(
			'Sparkles: %s | Herbs: %s | Ore: %s | Quests: %s | Unable: %s | OffsetY: %d',
			settings.enabled and 'ON' or 'OFF',
			settings.herbs and 'ON' or 'OFF',
			settings.ore and 'ON' or 'OFF',
			settings.quests and 'ON' or 'OFF',
			settings.showUnable and 'ON' or 'OFF',
			settings.offsetY
		))
		addon:Print(string.format(
			'Object: %s | Detected: %s | Plate: %s | Glow: %s | Range CVar: %s | PlateDist CVar: %s | Nameplate CVar: %s',
			read(function() return UnitIsGameObject and UnitIsGameObject('softinteract') end),
			read(function() return classifySoftInteract() end),
			read(function()
				local p = getSoftInteractNameplate()
				return p and p:IsShown() or false
			end),
			read(function() return nodeHost and nodeHost:IsVisible() or false end),
			read(function() return safeGetCVar('SoftTargetInteractRange') end),
			read(function() return safeGetCVar('nameplateGameObjectMaxDistance') end),
			read(function() return safeGetCVar('SoftTargetNameplateInteract') end)
		))
	else
		settings.enabled = not settings.enabled
		addon:Print('Sparkles:', settings.enabled and '|cff00ff00ON|r' or '|cffff5555OFF|r')
		refreshSparkles()
	end
end, {
	aliases = { 'sparkle' },
	usage = '[test|herbs|ore|quests|unable|offset <y>|status|on|off]',
	description = 'Toggle Twilighter-style gathering & quest sparkles',
})
