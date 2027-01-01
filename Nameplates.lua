-- StinkieUI: nameplates. Enemies: health, name, level, castbar, my debuffs + CC + big defensives.
-- Friendlies: small class-colored name, thin health line, healer cross.
local _, ns = ...

local NP = {}
ns.Nameplates = NP
local issecret = ns.issecret
local function readable(v) return v ~= nil and not issecret(v) end

local SMOOTH = Enum.StatusBarInterpolation.ExponentialEaseOut

-- Auras a flag / orb carrier has: WSG / Twin Peaks flags (old and current IDs), Eye of the Storm
-- flag, Temple of Kotmogu orbs. A flag shows as our own flag icon, the same one the game's carrier
-- classification gives; an orb keeps its game icon.
NP.CARRY_GROUPS = {
	{ style = "FlagCarrierHorde", ids = { [23333] = true, [156618] = true } },
	{ style = "FlagCarrierAlliance", ids = { [23335] = true, [156621] = true } },
	{ style = "FlagCarrierNeutral", ids = { [34976] = true } },
	{ ids = { [121164] = true, [121175] = true, [121176] = true, [121177] = true } },
}

-- Runs at the button's creation, the only time a locked aura button can be touched (Auras.lua)
function NP.DecorateCarry(style, button, textParent)
	button.Icon:SetAlpha(0)
	button.Cooldown:SetAlpha(0)
	local border = button.SUIBorder
	border.bg:SetAlpha(0)
	for _, edge in ipairs(border.edges) do edge:SetAlpha(0) end
	local flag = textParent:CreateTexture(nil, "OVERLAY")
	flag:SetAllPoints()
	ns.ApplyCarrierStyle(flag, ns.CARRIER_STYLE[style])
	button.SUIFlag = flag
end

-- spell IDs of auras that important units carry on themselves (for when their name is hidden)
function NP.ApplyImportantAuras(f)
	if not f.ImpAura then return end
	local ids = {}
	for _, v in ipairs(ns.db.nameplates.important.auraIDs or {}) do
		local n = tonumber(v)
		if n then ids[n] = true end
	end
	ns.SetAuraGroupCandidates(f.ImpAura, 1, { includeSpellIDs = ids })
end

-- Important enemy units (totems, Psyfiend, ...), matched by NPC ID or English name.
-- Both are hidden from addons when Blizzard restricts unit identity, so matching can miss there.
local importantIDs, importantNames = {}, {}
local customIDs, customNames = {}, {}
local function BuildUnitLookup(list, ids, names)
	wipe(ids)
	wipe(names)
	for _, v in ipairs(list or {}) do
		local n = tonumber(v)
		if n then
			ids[n] = true
		elseif type(v) == "string" and strtrim(v) ~= "" then
			names[strlower(strtrim(v))] = true
		end
	end
end
function NP.BuildImportant()
	BuildUnitLookup(ns.db.nameplates.important.units, importantIDs, importantNames)
	local cc = ns.db.nameplates.customColors
	BuildUnitLookup(cc and cc.units, customIDs, customNames)
end

-- Custom priority color match by NPC ID or name (non-player enemy units).
function NP.IsCustomColor(unit)
	local cc = ns.db.nameplates.customColors
	if not (cc and cc.enabled and unit) then return false end
	local isPlayer = UnitIsPlayer(unit)
	if issecret(isPlayer) or isPlayer then return false end
	local id = UnitCreatureID and UnitCreatureID(unit) or nil
	if not issecret(id) and id ~= nil and customIDs[id] then return true end
	local name = UnitName(unit)
	if not issecret(name) and name ~= nil and customNames[strlower(name)] then return true end
	return false
end

-- Boss priority color: Blizzard's native UnitIsBossMob (100% secret-safe in Midnight M+ & Raids)
-- with worldboss / skull-level fallback.
function NP.IsBoss(unit)
	local mp = ns.db.nameplates.mplusPriority
	if not (mp and mp.boss and unit) then return false end
	local isPlayer = UnitIsPlayer(unit)
	if issecret(isPlayer) or isPlayer then return false end
	if UnitIsBossMob then
		local ok, b = pcall(UnitIsBossMob, unit)
		if ok and not issecret(b) and b == true then return true end
	end
	local cls = UnitClassification and UnitClassification(unit)
	if not issecret(cls) and cls == "worldboss" then return true end
	local lvl = UnitLevel and UnitLevel(unit)
	if not issecret(lvl) and type(lvl) == "number" and lvl == -1 then return true end
	return false
end

-- Lieutenant / miniboss priority color: Blizzard's native UnitIsLieutenant (high-priority M+ elites /
-- minibosses, 100% secret-safe in Midnight combat) with rareelite fallback.
function NP.IsLieutenant(unit)
	local mp = ns.db.nameplates.mplusPriority
	if not (mp and mp.lieutenant and unit) then return false end
	local isPlayer = UnitIsPlayer(unit)
	if issecret(isPlayer) or isPlayer then return false end
	if UnitIsLieutenant then
		local ok, l = pcall(UnitIsLieutenant, unit)
		if ok and not issecret(l) and l == true then return true end
	end
	local cls = UnitClassification and UnitClassification(unit)
	if not issecret(cls) and cls == "rareelite" then return true end
	return false
end

-- Caster priority color: enemy units whose active power bar is Mana (with max mana > 0).
-- NPCs only by default so PvP enemy players keep their class colors unless opted in.
function NP.IsCaster(unit)
	local cc = ns.db.nameplates.casterColor
	if not (cc and cc.enabled and unit) then return false end
	local isPlayer = UnitIsPlayer(unit)
	if issecret(isPlayer) then return false end
	if isPlayer and not cc.players then return false end
	local manaType = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
	local pType = UnitPowerType(unit)
	if issecret(pType) or pType ~= manaType then return false end
	local maxMana = UnitPowerMax(unit, manaType)
	if not issecret(maxMana) and type(maxMana) == "number" and maxMana <= 0 then return false end
	return true
end

local function IsMinion(unit)
	if not UnitIsMinion then return false end
	local m = UnitIsMinion(unit)
	return not issecret(m) and m == true
end

local function IsOtherPet(unit)
	if not UnitIsOtherPlayersPet then return false end
	local p = UnitIsOtherPlayersPet(unit)
	return issecret(p) or p == true
end

local function IsImportant(unit)
	local imp = ns.db.nameplates.important
	if not imp.enabled then return false end
	local isPlayer = UnitIsPlayer(unit)
	if issecret(isPlayer) or isPlayer then return false end
	local id = UnitCreatureID and UnitCreatureID(unit) or nil
	local idSecret = issecret(id)
	if not idSecret and id ~= nil and importantIDs[id] then return true end
	local name = UnitName(unit)
	local nameSecret = issecret(name)
	if not nameSecret and name ~= nil and importantNames[strlower(name)] then return true end
	-- When rated PvP hides both name and NPC ID, totems can't be matched by name.
	-- While Guardians are off, any non-pet enemy minion plate is a totem, so highlight it
	-- instead of missing Grounding / Tremor / Psyfiend.
	local hidden = (idSecret or nameSecret) and (idSecret or id == nil) and (nameSecret or name == nil)
	if hidden and imp.secretTotems and not ns.db.nameplates.unitTypes.guardians
		and IsMinion(unit) and not IsOtherPet(unit) then
		return true
	end
	return false
end
NP.IsImportant = IsImportant

local plateEvents = {
	"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_ABSORB_AMOUNT_CHANGED",
	"UNIT_NAME_UPDATE", "UNIT_FACTION", "UNIT_LEVEL", "UNIT_FLAGS", "UNIT_CLASSIFICATION_CHANGED",
	"UNIT_THREAT_LIST_UPDATE",
}

local function UpdateHealth(f, immediate)
	local u = f.unit
	ns.UpdateHealthBar(f, u, immediate)
	if f.HealthText:IsShown() then
		local cfg = ns.db.nameplates
		local mode = f.friendly and (cfg.friendlyHealthTextMode or "percent") or (cfg.healthTextMode or "percent")
		local prec = f.friendly and (cfg.friendlyHealthPrecision or "short") or (cfg.healthPrecision or "short")
		f.HealthText:SetText(ns.FormatHealth(u, mode, prec))
	end
end

local function UpdateColor(f)
	local cfg = ns.db.nameplates
	if f.important then
		local c = cfg.important.color
		f.Health:SetStatusBarColor(c[1], c[2], c[3])
	elseif not f.friendly and NP.IsCustomColor(f.unit) then
		local c = cfg.customColors.color
		f.Health:SetStatusBarColor(c[1], c[2], c[3])
	elseif not f.friendly and NP.IsBoss(f.unit) then
		local c = cfg.mplusPriority.bossColor
		f.Health:SetStatusBarColor(c[1], c[2], c[3])
	elseif not f.friendly and NP.IsLieutenant(f.unit) then
		local c = cfg.mplusPriority.lieutenantColor
		f.Health:SetStatusBarColor(c[1], c[2], c[3])
	elseif not f.friendly and NP.IsCaster(f.unit) then
		local c = cfg.casterColor.color
		f.Health:SetStatusBarColor(c[1], c[2], c[3])
	else
		local color = ns.GetHealthColor(f.unit, true)
		f.Health:SetStatusBarColor(color:GetRGB())
	end
	local style = f.friendly and cfg.friendlyNameStyle or cfg.nameStyle
	if style.classColor then
		f.Name:SetTextColor(ns.GetHealthColor(f.unit, true):GetRGB())
	else
		local c = style.color
		f.Name:SetTextColor(c[1], c[2], c[3])
	end
end

-- First n characters of a UTF-8 string (accented and non-Latin names count one per letter).
local Utf8Head = ns.Utf8Head
NP.Utf8Head = Utf8Head

function NP.ShouldShowLevel(f, unit)
	local cfg = ns.db.nameplates
	if f.friendly then return cfg.friendlyShowLevel and true or false end
	if not cfg.showLevel then return false end
	if not cfg.showLevelNPCOnly then return true end
	local u = unit or f.unit
	if not u then return true end
	local isPlayer = UnitIsPlayer(u)
	if issecret(isPlayer) then
		local _, itype = IsInInstance()
		return not (itype == "arena" or itype == "pvp")
	end
	return not isPlayer
end

local function UpdateName(f)
	local u = f.unit
	local cfg = ns.db.nameplates
	if NP.ShouldShowLevel(f, u) then
		local level = UnitLevel(u)
		if issecret(level) then
			f.Level:SetText(level)
		elseif level and level > 0 then
			local c = GetCreatureDifficultyColor and GetCreatureDifficultyColor(level)
			if type(c) == "table" and c.r then
				f.Level:SetText(string.format("|cff%02x%02x%02x%d|r ", c.r * 255, c.g * 255, c.b * 255, level))
			else
				f.Level:SetText(string.format("|cffffd100%d|r ", level))
			end
		else
			f.Level:SetText("|cffff3333??|r ")
		end
		f.Level:Show()
	else
		f.Level:SetText("")
		f.Level:Hide()
	end
	local name = ns.UnitDisplayName(u, f.friendly and cfg.friendlyNameFormat or cfg.nameFormat)
	local limit = (f.friendly and cfg.friendlyNameMaxChars or cfg.nameMaxChars) or 0
	-- hidden (secret) names can't be shortened; they're clipped to the plate width instead
	if limit > 0 and not ns.issecret(name) and type(name) == "string" then
		local head, cut = Utf8Head(name, limit)
		if cut then name = head .. (cfg.nameEllipsis ~= false and "…" or "") end
	end
	f.Name:SetText(name)
end

local function PlaceMarker(f)
	if not (f and f.Marker and f.slotRel) then return end
	local hasHealer = (f.Healer and f.Healer:IsShown()) or (f.SecretRoles and f.SecretRoles:IsShown())
	local hasSpec = f.SpecIcon and f.SpecIcon:IsShown()
	local hasArenaNum = f.ArenaNum and f.ArenaNum:IsShown()
	local rel, dy
	if hasArenaNum then
		rel, dy = f.ArenaNum, 2
	elseif hasHealer and (not f.specCentered or f.crossAbove) then
		rel, dy = f.Healer, 2
	elseif hasSpec and f.specCentered then
		rel, dy = f.SpecIcon, 2
	elseif hasHealer then
		rel, dy = f.Healer, 2
	else
		rel = f.slotRel
		if f.markerFriendly then
			dy = 2
		else
			dy = (f.markerNameInBar and 3 or ((f.markerFontSize or 10) + 5)) + NP.BorderReach(f)
		end
	end
	if f.markerRel == rel and f.markerY == dy then return end
	f.markerRel, f.markerY = rel, dy
	f.Marker:ClearAllPoints()
	f.Marker:SetPoint("BOTTOM", rel, "TOP", 0, dy)
end
NP.PlaceMarker = PlaceMarker

local function UpdateMarker(f)
	local cfg = ns.db.nameplates
	local wanted = f.friendly and cfg.friendlyMarker or (not f.friendly and cfg.marker)
	if wanted then ns.UpdateMarker(f.Marker, f.unit) else f.Marker:Hide() end
	PlaceMarker(f)
end
NP.UpdateMarker = UpdateMarker

-- A quest mark beside enemy plates the game says belong to one of your quests (something to
-- kill, or that drops what you need). The game decides that, and may hide the answer.
function NP.IsQuestUnit(unit)
	local fn = C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest
	if not (fn and unit) then return false end
	local ok, related = pcall(fn, unit)
	if not ok or ns.issecret(related) then return false end
	return related and true or false
end

local function UpdateQuestIcon(f)
	local icon = f.QuestIcon
	if not icon then return end
	icon:SetShown(ns.db.nameplates.questIcon and not f.friendly and f.unit ~= nil and NP.IsQuestUnit(f.unit) or false)
end
NP.UpdateQuestIcon = UpdateQuestIcon

-- where the quest mark goes, as SetPoint arguments without the frame: a side of the health
-- bar, moved by the X / Y offsets
function NP.QuestIconPoint(cfg)
	local dx, dy = cfg.questIconX or 0, cfg.questIconY or 0
	local side = cfg.questIconAnchor
	if side == "RIGHT" then return "LEFT", "RIGHT", 3 + dx, dy end
	if side == "TOP" then return "BOTTOM", "TOP", dx, 3 + dy end
	if side == "BOTTOM" then return "TOP", "BOTTOM", dx, -3 + dy end
	return "RIGHT", "LEFT", -3 + dx, dy
end

function NP.UpdateQuestIcons()
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		if plate.SUIFrame and plate.SUIFrame.unit then UpdateQuestIcon(plate.SUIFrame) end
	end
end

local function UpdateOOCIcon(f)
	local icon = f.OOCIcon
	if not icon then return end
	local cfg = ns.db.nameplates
	if not (cfg.oocIcon and not f.friendly and f.unit) then
		icon:Hide()
		return
	end
	ns.UpdateOOCIcon(icon, f.unit, true, true, cfg.oocIconPlayersOnly and true or false)
end
NP.UpdateOOCIcon = UpdateOOCIcon

function NP.OOCIconPoint(cfg)
	local dx, dy = cfg.oocIconX or 0, cfg.oocIconY or 0
	local side = cfg.oocIconAnchor
	if side == "LEFT" then return "RIGHT", "LEFT", -3 + dx, dy end
	if side == "TOP" then return "BOTTOM", "TOP", dx, 3 + dy end
	if side == "BOTTOM" then return "TOP", "BOTTOM", dx, -3 + dy end
	return "LEFT", "RIGHT", 3 + dx, dy
end

local ARENA_ROLE_MAP = { HEALER = ns.MEDIA.cross, TANK = ns.MEDIA.blank, DAMAGER = ns.MEDIA.blank }
local UNIT_ROLE_OPTIONS = { displayRoleIcon = true, textureMap = { HEALER = ns.MEDIA.cross, TANK = ns.MEDIA.blank, DAMAGER = ns.MEDIA.blank } }

local function InArena()
	local _, t = IsInInstance()
	return t == "arena"
end

-- Fallbacks for when the role isn't readable. Returns true if one of them is in charge.
local function UpdateSecretRole(f, color)
	local roles = f.SecretRoles
	local U = UnitFrameUtil
	local unit = f.unit
	local used = false
	for i = 1, 5 do roles.arena[i]:SetAlpha(0) end
	roles.unit:SetAlpha(0)
	roles.text:SetText("")

	if not f.friendly and InArena() then
		-- Prefer direct spec inspection via GetArenaOpponentSpec when readable: 100% exact,
		-- zero chance of Blizzard's role map ever showing a healer cross on a DPS/Warrior.
		local getArenaSpec = (C_PvP and C_PvP.GetArenaOpponentSpec) or _G.GetArenaOpponentSpec
		local numSpecs = (GetNumArenaOpponentSpecs and GetNumArenaOpponentSpecs()) or 0
		if issecret(numSpecs) or type(numSpecs) ~= "number" or numSpecs <= 0 then numSpecs = 3 end
		numSpecs = math.min(5, numSpecs)
		for i = 1, numSpecs do
			local tex = roles.arena[i]
			tex:SetTexture(nil)
			tex:SetAlpha(0)
			tex:SetVertexColor(color[1], color[2], color[3], 1)
			local handled = false
			if getArenaSpec and GetSpecializationInfoByID then
				local okS, specID = pcall(getArenaSpec, i)
				if okS and readable(specID) and type(specID) == "number" and specID > 0 then
					local okI, _, _, _, _, role = pcall(GetSpecializationInfoByID, specID)
					if okI and readable(role) then
						handled = true
						if role == "HEALER" then
							tex:SetTexture(ns.MEDIA.cross)
							local okU, same = pcall(UnitIsUnit, unit, "arena" .. i)
							if okU then pcall(tex.SetAlphaFromBoolean, tex, same, 1, 0) end
						end
					end
				end
			end
			if not handled and U and U.UpdateArenaOpponentSpecDisplay then
				if pcall(U.UpdateArenaOpponentSpecDisplay, { roleIcon = tex }, i, ARENA_ROLE_MAP) then
					local okU, same = pcall(UnitIsUnit, unit, "arena" .. i)
					if okU then pcall(tex.SetAlphaFromBoolean, tex, same, 1, 0) end
				end
			end
		end
		roles:Show()
		return true
	end
	-- Blizzard's role helper: works for group members, and for enemies wherever the game
	-- assigns them a role (Blitz queues by role). Only show our healer cross texture (never a DPS/Tank icon).
	if U and U.GetUnitRoleIconDisplayInfo then
		local ok, info = pcall(U.GetUnitRoleIconDisplayInfo, unit, UNIT_ROLE_OPTIONS)
		if ok and ns.istable(info) then
			local texVal = info.roleIconTexture
			if issecret(texVal) or (texVal ~= nil and texVal == ns.MEDIA.cross) then
				roles.unit:SetVertexColor(color[1], color[2], color[3], 1)
				if pcall(roles.unit.SetTexture, roles.unit, texVal)
					and pcall(roles.unit.SetAlphaFromBoolean, roles.unit, info.showRoleIcon, 1, 0) then
					used = true
				end
			end
		end
	end
	-- battlegrounds: the scoreboard role, written in the role font (on top of the above; both
	-- only ever draw a cross for a healer)
	if ns.BGEnemies and ns.BGEnemies.RawRoleForUnit then
		local raw = ns.BGEnemies.RawRoleForUnit(unit)
		if issecret(raw) or raw ~= nil then
			roles.text:SetTextColor(color[1], color[2], color[3])
			ns.SetRoleText(roles.text, raw)
			used = true
		end
	end
	roles:SetShown(used)
	return used
end

-- only these classes have a healing spec: anyone else never gets a cross, whatever a role source
-- claims (a scoreboard row matched to the wrong player, a stale inspect, Blizzard's role helper)
local HEALER_CLASSES = { PRIEST = true, PALADIN = true, DRUID = true, SHAMAN = true, MONK = true, EVOKER = true }
ns.HEALER_CLASSES = HEALER_CLASSES

function ns.CanHeal(unit)
	local okP, isPlayer = pcall(UnitIsPlayer, unit)
	if okP and readable(isPlayer) and not isPlayer then return false end
	local ok, _, token = pcall(UnitClass, unit)
	if ok and readable(token) and type(token) == "string" and token ~= "" then
		return HEALER_CLASSES[token] and true or false
	end
	if UnitClassBase then
		local okB, base = pcall(UnitClassBase, unit)
		if okB and readable(base) and type(base) == "string" and base ~= "" then
			return HEALER_CLASSES[base] and true or false
		end
	end
	-- Unknown / secret / not-yet-loaded class (e.g. stealthed Druid or out-of-range teammate):
	-- let authoritative role sources decide rather than wiping valid healers.
	return true
end

local function UpdateRole(f)
	local cfg = ns.db.nameplates
	local wanted = f.friendly and cfg.healerIcon or (not f.friendly and cfg.enemyHealerIcon)
	f.SecretRoles:Hide()
	if not wanted or not f.unit or not ns.CanHeal(f.unit) then
		f.Healer:Hide()
		PlaceMarker(f)
		return
	end
	local c = f.friendly and ns.HEALER_GREEN or ns.HEALER_RED
	local role = ns.Roles.GetRole(f.unit)
	if role == nil then
		ns.Roles.Request(f.unit)
		f.Healer:Hide()
		UpdateSecretRole(f, c)
		PlaceMarker(f)
		return
	end
	f.Healer.tex:SetVertexColor(c[1], c[2], c[3], 1)
	f.Healer:SetShown(role == "HEALER")
	PlaceMarker(f)
end

local GOLD, SILVER = { 1.00, 0.82, 0.20 }, { 0.80, 0.84, 0.90 }
local SPEC_ROLE_MAP = { HEALER = ns.MEDIA.blank, TANK = ns.MEDIA.blank, DAMAGER = ns.MEDIA.blank }

local function UpdateSpecIcon(f)
	local cfg = ns.db.nameplates
	local spec = f.SpecIcon
	local unit = f.unit
	local wanted = unit and (f.friendly and cfg.specIconsFriendly or (not f.friendly and cfg.specIcons))
	local isPlayer = unit and UnitIsPlayer(unit)
	if not wanted or issecret(isPlayer) or not isPlayer then
		spec:Hide()
		PlaceMarker(f)
		return
	end
	for i = 1, 5 do spec.arena[i]:SetAlpha(0) end
	spec.tex:SetAlpha(1)
	local U = UnitFrameUtil
	if not f.friendly and InArena() and U and U.UpdateArenaOpponentSpecDisplay then
		-- arena: Blizzard's secure helper fills one icon per slot; only this plate's slot shows
		spec.tex:SetAlpha(0)
		for i = 1, 5 do
			local t = spec.arena[i]
			t:SetTexture(nil)
			if pcall(U.UpdateArenaOpponentSpecDisplay, { specPortrait = t }, i, SPEC_ROLE_MAP) then
				ns.ZoomIcon(t)
				local ok, same = pcall(UnitIsUnit, unit, "arena" .. i)
				if ok then pcall(t.SetAlphaFromBoolean, t, same, 1, 0) end
			end
		end
		spec:Show()
		PlaceMarker(f)
		return
	end
	local icon = ns.Roles.GetSpecIcon(unit)
	if not icon and ns.BGEnemies and ns.BGEnemies.SpecIconForUnit then icon = ns.BGEnemies.SpecIconForUnit(unit) end
	if icon then
		spec.tex:SetTexture(icon)
		ns.ZoomIcon(spec.tex)
		spec:Show()
	else
		ns.Roles.Request(unit, true)
		spec:Hide()
	end
	PlaceMarker(f)
end
NP.UpdateSpecIcon = UpdateSpecIcon

local function UpdateCarrier(f)
	local style
	if ns.db.nameplates.carrierIcon and f.unit and ns.BGEnemies and ns.BGEnemies.ClassificationStyle then
		style = ns.BGEnemies.ClassificationStyle(f.unit)
	end
	if style then
		ns.ApplyCarrierStyle(f.Carrier, style)
		f.Carrier:Show()
	else
		f.Carrier:Hide()
	end
	-- one icon: the aura only stands in when the game gives this teammate no classification
	if f.FlagAura then f.FlagAura:SetAlpha(style and 0 or 1) end
end
NP.UpdateCarrier = UpdateCarrier

local function UpdateClassification(f)
	UpdateCarrier(f)
	if not (ns.db.nameplates.eliteIcon and not f.friendly and f.unit) then
		f.Elite:Hide()
		return
	end
	local c = UnitClassification(f.unit)
	if issecret(c) or c == nil then f.Elite:Hide() return end
	local color
	if c == "elite" or c == "worldboss" then
		color = GOLD
	elseif c == "rareelite" or c == "rare" then
		color = SILVER
	end
	if color then
		f.Elite:SetVertexColor(color[1], color[2], color[3], 1)
		f.Elite:Show()
	else
		f.Elite:Hide()
	end
end

-- Which plate is the target's. In Blitz and rated PvP "is this unit my target" comes back
-- secret, so friendlies never got the target look. The target's nameplate frame itself is a
-- plain object: comparing frames needs no secret.
function NP.TargetPlate()
	if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
	if ok and plate and not issecret(plate) then return plate end
	return nil
end

function NP.IsTargetPlate(f, knownTargetPlate)
	local plate
	if knownTargetPlate ~= nil then plate = knownTargetPlate else plate = NP.TargetPlate() end
	if plate then return plate == f.nameplate end
	local ok, is = pcall(UnitIsUnit, f.unit, "target")
	if ok and not issecret(is) then return is and true or false end
	return nil -- unknown
end

-- How far the target border reaches past the bar. Only the target has it, so only that plate moves
-- what sits around the bar. If the game won't say which plate is the target, nothing moves.
function NP.BorderReach(f, knownIsTarget)
	local isT = knownIsTarget
	if isT == nil then isT = NP.IsTargetPlate(f) end
	if not (f.Highlight:IsShown() and isT) then return 0 end
	return (ns.db.nameplates.highlight.outset or 0) * ns.Pixel(f)
end

-- Height of the spec / healer slot above a full-size bar. Enemy plates leave room for their aura
-- row. Friendly plates have no auras, so a friendly target's icons sit just over its name and border.
function NP.SlotHeight(f, nameInBar, fontSize)
	if f.friendTarget then return (nameInBar and 2 or fontSize + 5) + NP.BorderReach(f) end
	return (nameInBar and 4 or fontSize + 6) + ns.db.nameplates.auraSize + 4
end

local THREAT_SPOTS = { LEFT = { "BOTTOMLEFT", "TOPLEFT" }, CENTER = { "BOTTOM", "TOP" }, RIGHT = { "BOTTOMRIGHT", "TOPRIGHT" } }

-- Everything just above and below the bar, kept clear of the target border.
function NP.PlaceAroundBar(f, knownIsTarget, force)
	local reach = NP.BorderReach(f, knownIsTarget)
	if not force and f.lastReach == reach then return end
	f.lastReach = reach
	local gap = ns.Pixel(f) * 2
	f.Castbar:ClearAllPoints()
	f.Castbar:SetPoint("TOPLEFT", f.Health, "BOTTOMLEFT", 0, -gap - reach)
	f.Castbar:SetPoint("TOPRIGHT", f.Health, "BOTTOMRIGHT", 0, -gap - reach)
	f.Auras:ClearAllPoints()
	f.Auras:SetPoint("BOTTOMLEFT", f.Health, "TOPLEFT", 0, (f.auraY or 4) + reach)
	local spot = THREAT_SPOTS[ns.db.nameplates.threatSide] or THREAT_SPOTS.RIGHT
	f.Threat:ClearAllPoints()
	f.Threat:SetPoint(spot[1], f.HealthFrame, spot[2], 0, 2 + reach)
	-- the name, when it sits above the bar
	if f.aboveBar then f.aboveBar:SetPoint("BOTTOMLEFT", f.Health, "TOPLEFT", 0, 3 + reach) end
	PlaceMarker(f)
end

local function UpdateTarget(f, knownTargetPlate)
	if not f.unit then return end
	local is = NP.IsTargetPlate(f, knownTargetPlate)
	NP.PlaceAroundBar(f, is)
	if is ~= nil then
		f.Highlight:SetAlpha(is and 1 or 0)
		return
	end
	f.Highlight:SetAlphaFromBoolean(UnitIsUnit(f.unit, "target"), 1, 0)
end

-- Green while you're safe, red when you hold aggro for good. Steps 0 to 3, the same scale as the
-- game's own threat level.
local THREAT_COLORS = {
	[0] = { 0.25, 1.00, 0.25 }, -- green
	[1] = { 1.00, 1.00, 0.00 }, -- yellow
	[2] = { 1.00, 0.55, 0.00 }, -- orange
	[3] = { 1.00, 0.15, 0.15 }, -- red
}
local THREAT_NEUTRAL = { 1, 1, 1 }

-- Threat tends to jump rather than climb, so the percent alone skips the middle colors. The game's
-- level knows what it can't: at 100% you have aggro, and level 2 means someone is about to take it.
-- A hidden percent can't be compared (the game's color curves refuse it from addons too), but the
-- level is restricted separately and can still be readable.
function NP.ThreatColor(percent, status)
	local c = ns.db.nameplates
	local level = (status ~= nil and not ns.issecret(status)) and status or nil
	if percent == nil or ns.issecret(percent) then
		return level and THREAT_COLORS[level] or THREAT_NEUTRAL
	end
	if percent >= 100 then return THREAT_COLORS[level or 3] or THREAT_NEUTRAL end
	local step = percent >= c.threatOrange and 2 or percent >= c.threatYellow and 1 or 0
	return THREAT_COLORS[math.max(step, math.min(level or 0, 2))]
end

-- Threat % on your target's plate. It can be hidden from addons: a hidden number can't be
-- compared, so it goes straight to the text, and the plate stays clean if the game refuses it.
function NP.UpdateThreat(f)
	local cfg = ns.db.nameplates
	if not (cfg.threatText and f.unit and not f.friendly and NP.IsTargetPlate(f)) then
		f.Threat:Hide()
		return
	end
	local _, _, percent = UnitDetailedThreatSituation("player", f.unit)
	if issecret(percent) then
		f.Threat:SetShown(pcall(f.Threat.SetFormattedText, f.Threat, "%.0f%%", percent))
	elseif percent == nil then
		f.Threat:Hide()
	else
		f.Threat:SetFormattedText("%.0f%%", percent)
		f.Threat:Show()
	end
	local c = NP.ThreatColor(percent, UnitThreatSituation("player", f.unit))
	f.Threat:SetTextColor(c[1], c[2], c[3])
end

-- Clickable area: our health bar plus padding (more for important units). Blizzard decides
-- which plate wins where two overlap; a bigger area only helps where nothing else is.
local function ApplyHitTest(f)
	local np = f:GetParent()
	if not (np and np.SetHitTestPoints) or f.friendly or not f.unit then return end
	if np.CanChangeHitTestPoints and not np:CanChangeHitTestPoints() then return end
	local cfg = ns.db.nameplates
	local extra = f.important and cfg.important.clickPad or 0
	local px, py = cfg.clickPadX + extra, cfg.clickPadY + extra
	local top = py
	if not cfg.nameInBar then top = top + cfg.nameStyle.size + 3 end
	pcall(np.SetHitTestPoints, np, {
		{ point = "TOPLEFT", relativeTo = f.HealthFrame, relativePoint = "TOPLEFT", offsetX = -px, offsetY = top },
		{ point = "BOTTOMRIGHT", relativeTo = f.HealthFrame, relativePoint = "BOTTOMRIGHT", offsetX = px, offsetY = -py },
	})
end
NP.ApplyHitTest = ApplyHitTest

local function OnEvent(f, event, unit)
	if unit ~= f.unit then return end
	if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_ABSORB_AMOUNT_CHANGED" then
		UpdateHealth(f)
		if event == "UNIT_HEALTH" and ns.db.nameplates.oocIcon and not f.friendly and f.OOCIcon and f.OOCIcon:IsShown() then
			local dead = UnitIsDeadOrGhost(f.unit)
			if not issecret(dead) and dead then f.OOCIcon:Hide() end
		end
	elseif event == "UNIT_NAME_UPDATE" or event == "UNIT_LEVEL" then
		if event == "UNIT_NAME_UPDATE" and NP.RecheckImportant then NP.RecheckImportant(f) end
		UpdateName(f)
		UpdateColor(f)
	elseif event == "UNIT_FACTION" or event == "UNIT_FLAGS" then
		-- hostility can change while a plate stays up (Solo Shuffle reshuffles teams each round,
		-- arena gates opening). Friendly plates get no auras or castbar, so set the plate up again.
		local hostile = UnitCanAttack("player", unit)
		if not issecret(hostile) and (not hostile) ~= f.friendly and NP.SetupPlate then
			NP.SetupPlate(unit)
		else
			UpdateColor(f)
			UpdateOOCIcon(f)
		end
	elseif event == "UNIT_CLASSIFICATION_CHANGED" then
		UpdateClassification(f)
		UpdateColor(f)
	elseif event == "UNIT_THREAT_LIST_UPDATE" then
		NP.UpdateThreat(f)
	end
end

-- Big Debuffs groups. IMPORTANT = buffs Blizzard flags to show on enemy nameplates (mostly
-- offensive cooldowns); defensives are excluded from it so nothing shows twice.
local BIG = {
	cc = "HARMFUL|CROWD_CONTROL",
	def = "HELPFUL|BIG_DEFENSIVE",
	ext = "HELPFUL|EXTERNAL_DEFENSIVE|!BIG_DEFENSIVE",
	off = "HELPFUL|IMPORTANT|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE",
}
local function BigGlow()
	local A = ns.db.arenaAssist
	return { glow = A.bigGlow, glowColor = A.bigGlowColor, glowThickness = A.bigGlowThickness }
end

local function BigWanted(f)
	local A = ns.db.arenaAssist
	local AA = ns.ArenaAssist
	return not f.friendly and A.bigAuras and (not AA or not AA.Allowed or AA.Allowed(A.bigWhere)) and true or false
end

local function CreatePlateFrame(nameplate)
	local f = CreateFrame("Frame", nil, nameplate)
	f.nameplate = nameplate
	f:SetAllPoints()
	f:SetFrameLevel(nameplate:GetFrameLevel() + 1)

	-- border lives on a container so the clipping health bar can't clip it
	local container = CreateFrame("Frame", nil, f)
	ns.CreateBackdrop(container, nil, true)
	f.HealthFrame = container
	local health = ns.CreateBar(container)
	health:SetAllPoints()
	health:SetClipsChildren(true)
	f.Health = health

	ns.CreateHealthLayers(f, health)

	-- on the container, not the health bar: the bar clips children and the highlight can sit outside it
	local hl = CreateFrame("Frame", nil, container)
	hl:SetFrameLevel(health:GetFrameLevel() + 3)
	hl.edges = {}
	for i = 1, 4 do
		local t = hl:CreateTexture(nil, "OVERLAY")
		t:SetColorTexture(1, 1, 1, 1)
		hl.edges[i] = t
	end
	hl.Left = ns.CreateText(hl, 16, "RIGHT")
	hl.Left:SetText(">")
	hl.Right = ns.CreateText(hl, 16, "LEFT")
	hl.Right:SetText("<")
	f.Highlight = hl

	-- text sits above the health bar so "name inside the bar" isn't covered
	local textLayer = CreateFrame("Frame", nil, f)
	textLayer:SetAllPoints()
	textLayer:SetFrameLevel(health:GetFrameLevel() + 4)
	f.Name = ns.CreateText(textLayer, 11, "LEFT")
	f.Level = ns.CreateText(textLayer, 11, "LEFT")
	f.HealthText = ns.CreateText(textLayer, 9, "RIGHT")
	f.Threat = ns.CreateText(textLayer, 14, "LEFT")
	f.Threat:Hide()
	f.Marker = textLayer:CreateTexture(nil, "OVERLAY")
	f.Marker:SetTexture(ns.MARKER_TEXTURE)
	f.Marker:Hide()
	-- the game's yellow "!" for a mob one of your quests wants
	f.QuestIcon = textLayer:CreateTexture(nil, "OVERLAY")
	local atlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("QuestNormal")
	if atlas and f.QuestIcon.SetAtlas then
		f.QuestIcon:SetAtlas("QuestNormal")
	else
		f.QuestIcon:SetTexture([[Interface\GossipFrame\AvailableQuestIcon]])
	end
	f.QuestIcon:Hide()

	-- out-of-combat (Sap) icon on enemy plates (off by default)
	f.OOCIcon = ns.CreateOOCIcon(textLayer, ns.db.nameplates.oocIconSize or 20)

	-- healer cross: white plus with a thin black outline, tinted green (friendly) or red (enemy)
	local healer = CreateFrame("Frame", nil, f)
	healer:SetFrameLevel(textLayer:GetFrameLevel() + 1)
	healer.tex = healer:CreateTexture(nil, "OVERLAY")
	healer.tex:SetAllPoints()
	healer.tex:SetTexture(ns.MEDIA.cross, "CLAMP", "CLAMP", "TRILINEAR")
	healer:Hide()
	f.Healer = healer

	-- Secret-safe role markers, used when the game won't tell addons a role directly:
	--  * Arena: one 12x12 icon per arena slot filled by Blizzard's secure spec helper; only the
	--    slot this plate belongs to is visible (UnitIsUnit -> SetAlphaFromBoolean).
	--  * Groups: Blizzard's role-icon helper for this unit (healers only).
	--  * Battlegrounds: the scoreboard role number written in the role font.
	local roles = CreateFrame("Frame", nil, f)
	roles:SetFrameLevel(textLayer:GetFrameLevel() + 1)
	roles:SetSize(12, 12)
	roles.arena = {}
	for i = 1, 5 do
		local tex = roles:CreateTexture(nil, "OVERLAY")
		tex:SetPoint("CENTER")
		tex:SetSize(12, 12)
		roles.arena[i] = tex
	end
	roles.unit = roles:CreateTexture(nil, "OVERLAY")
	roles.unit:SetPoint("CENTER")
	roles.unit:SetSize(12, 12)
	roles.text = roles:CreateFontString(nil, "OVERLAY")
	roles.text:SetPoint("CENTER")
	pcall(roles.text.SetFont, roles.text, ns.MEDIA.healerFont, 12, "OUTLINE") -- text needs a font from the start
	roles:Hide()
	f.SecretRoles = roles

	-- secret-safe Arena 1 / 2 / 3 numbers above enemy plates (off by default)
	local anum = CreateFrame("Frame", nil, textLayer)
	anum:SetSize(24, 24)
	anum.slots = {}
	for i = 1, 3 do
		local t = ns.CreateText(anum, 18, "CENTER")
		t:SetPoint("CENTER")
		t:SetText(tostring(i))
		t:SetTextColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])
		t:SetAlpha(0)
		anum.slots[i] = t
	end
	anum:Hide()
	f.ArenaNum = anum

	-- own texture (star with a black outline) so it doesn't depend on Blizzard atlas names
	-- spec icon above the plate (left of the healer cross)
	local spec = CreateFrame("Frame", nil, textLayer)
	spec.tex = spec:CreateTexture(nil, "ARTWORK")
	spec.tex:SetAllPoints()
	spec.arena = {}
	for i = 1, 5 do
		local t = spec:CreateTexture(nil, "ARTWORK")
		t:SetAllPoints()
		t:SetAlpha(0)
		spec.arena[i] = t
	end
	-- no border: in arena the slot can be up before Blizzard fills the icon, which left an empty box
	spec:Hide()
	f.SpecIcon = spec

	-- flag / orb / cart carrier, above the plate
	f.Carrier = textLayer:CreateTexture(nil, "OVERLAY", nil, 7)
	f.Carrier:Hide()

	f.Elite = textLayer:CreateTexture(nil, "OVERLAY", nil, 7)
	f.Elite:SetTexture(ns.MEDIA.star, "CLAMP", "CLAMP", "TRILINEAR")
	f.Elite:Hide()

	f.Castbar = ns.CreateCastbar(f)

	local F = ns.AuraFilters
	local cfg = ns.db.nameplates
	f.Auras = ns.CreateAuraContainer(f, {
		{ filter = F.cc, max = 2 },
		{ filter = F.bigDefensive, max = 2 },
		{ filter = F.externalDefensive, max = 1 },
		{ filter = F.mine, max = cfg.maxAuras },
	}, {
		size = cfg.auraSize, spacing = 2, anchor = "BOTTOMLEFT", growthX = "RIGHT", growthY = "UP",
		maxWidth = cfg.width, disableMouse = true,
	})

	-- PvP Assist Big Debuffs: two rows beside the plate, each on its own side (bigCCSide /
	-- bigBuffSide): crowd control, and defensives + offensive cooldowns.
	-- Sizes and glow are set here because aura icons are locked during matches (Auras.lua).
	local A = ns.db.arenaAssist
	local bigOpts = function()
		return {
			size = A.bigSize or 36, spacing = 3, anchor = "TOPLEFT", growthX = "RIGHT", growthY = "DOWN",
			maxWidth = ((A.bigSize or 36) + 3) * 8, disableMouse = true, assistCountdown = true,
			glow = BigGlow,
		}
	end
	f.BigCC = ns.CreateAuraContainer(f, {
		{ filter = BIG.cc, max = A.bigCCMax or 2 },
	}, bigOpts())
	f.BigBuffs = ns.CreateAuraContainer(f, {
		{ filter = BIG.def, max = A.bigDefMax or 1 },
		{ filter = BIG.ext, max = A.bigDefMax or 1 },
		{ filter = BIG.off, max = A.bigOffMax or 1 },
	}, bigOpts())

	-- important units where rated PvP hides their name and NPC ID: their own aura (Grounding
	-- Totem has one) still shows through Blizzard's container, which matches spell IDs for us
	f.ImpAura = ns.CreateAuraContainer(f, {
		{ filter = "HELPFUL", max = 1 },
	}, { size = ns.db.nameplates.important.auraSize or 34, spacing = 0, anchor = "CENTER", growthX = "RIGHT", growthY = "DOWN", disableMouse = true })
	f.ImpAura:SetFrameLevel(textLayer:GetFrameLevel() + 1)
	NP.ApplyImportantAuras(f)
	ns.SetAuraUnit(f.ImpAura, nil)

	-- friendly flag / orb carriers: the game doesn't always give teammates a carrier classification,
	-- so their carry aura stands in (Blizzard's aura container matches the spell IDs)
	local carryGroups = {}
	for _, carry in ipairs(NP.CARRY_GROUPS) do
		local decorate = carry.style and GenerateClosure(NP.DecorateCarry, carry.style) or nil
		carryGroups[#carryGroups + 1] = { filter = "HELPFUL", max = 1, decorate = decorate }
		carryGroups[#carryGroups + 1] = { filter = "HARMFUL", max = 1, decorate = decorate }
	end
	f.FlagAura = ns.CreateAuraContainer(f, carryGroups,
		{ size = ns.db.nameplates.carrierSize or 40, spacing = 0, anchor = "CENTER", growthX = "RIGHT", growthY = "DOWN", disableMouse = true })
	f.FlagAura:SetFrameLevel(textLayer:GetFrameLevel() + 1)
	for i, carry in ipairs(NP.CARRY_GROUPS) do
		ns.SetAuraGroupCandidates(f.FlagAura, i * 2 - 1, { includeSpellIDs = carry.ids })
		ns.SetAuraGroupCandidates(f.FlagAura, i * 2, { includeSpellIDs = carry.ids })
	end
	ns.SetAuraUnit(f.FlagAura, nil)

	f:SetScript("OnEvent", ns.Timed("Nameplates (plate updates)", OnEvent))
	nameplate.SUIFrame = f
	return f
end

local function LayoutHighlight(f, px)
	local hc = ns.db.nameplates.highlight
	local hl = f.Highlight
	local o = (hc.outset or 0) * px
	local t = math.max(1, hc.thickness or 1) * px
	hl:ClearAllPoints()
	hl:SetPoint("TOPLEFT", f.HealthFrame, "TOPLEFT", -o, o)
	hl:SetPoint("BOTTOMRIGHT", f.HealthFrame, "BOTTOMRIGHT", o, -o)
	local e = hl.edges
	local c = hc.color
	for i = 1, 4 do e[i]:SetColorTexture(c[1], c[2], c[3], 1) end
	e[1]:ClearAllPoints(); e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(t)
	e[2]:ClearAllPoints(); e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(t)
	e[3]:ClearAllPoints(); e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(t)
	e[4]:ClearAllPoints(); e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(t)
	local style = { size = hc.arrowSize or 16, outline = "OUTLINE", color = c }
	ns.ApplyText(hl.Left, style)
	ns.ApplyText(hl.Right, style)
	hl.Left:ClearAllPoints()
	hl.Left:SetPoint("RIGHT", hl, "LEFT", -3, 0)
	hl.Right:ClearAllPoints()
	hl.Right:SetPoint("LEFT", hl, "RIGHT", 3, 0)
	hl.Left:SetShown(hc.arrows)
	hl.Right:SetShown(hc.arrows)
	hl:SetShown(not f.friendly or f.friendTarget and true or false)
end

-- a friendly player you target gets the full (enemy-size) plate and the target border
local function FriendTarget(f)
	if not (f.friendly and f.unit and ns.db.nameplates.friendlyTargetFull) then return false end
	return NP.IsTargetPlate(f) and true or false
end

local layoutVersion = 1
local function LayoutPlate(f, force)
	local cfg = ns.db.nameplates
	local px = ns.Pixel(f)
	f.friendTarget = FriendTarget(f)
	local friendly = f.friendly and not f.friendTarget
	local showLevel = NP.ShouldShowLevel(f, f.unit)
	local sig = layoutVersion .. ":" .. (friendly and 1 or 0) .. ":" .. (f.friendTarget and 1 or 0)
		.. ":" .. (f.important and 1 or 0) .. ":" .. (f.minion and 1 or 0) .. ":" .. (showLevel and 1 or 0)
	if not force and f._layoutSig == sig then return end
	f._layoutSig = sig
	local w = friendly and cfg.friendlyWidth or cfg.width
	local h = friendly and cfg.friendlyHeight or cfg.height
	if not friendly and f.minion and not f.important then
		w = math.floor(w * (cfg.minionScale or 1) + 0.5)
	end
	-- important units (Grounding, Psyfiend, ...): bigger than a normal plate
	if not friendly and f.important then
		w = math.floor(w * (cfg.important.widthScale or 1.45) + 0.5)
		h = math.floor(h * (cfg.important.heightScale or 1.65) + 0.5)
	end

	f.HealthFrame:ClearAllPoints()
	-- friendly plates can sit lower, leaving room above them for quest / interact icons
	f.HealthFrame:SetPoint("CENTER", f, "CENTER", 0, friendly and (-4 - (cfg.friendlyLower or 0)) or 0)
	f.HealthFrame:SetSize(w, h)
	ns.LayoutHealthLayers(f, w, h)
	ns.UpdateBackdrop(f.HealthFrame)
	-- pink 1px edge on important units so they stand out even when the bar is nearly empty
	if not friendly and f.important and cfg.important.border then
		local c = cfg.important.color
		ns.SetBorderColor(f.HealthFrame, c[1], c[2], c[3], 1)
	else
		ns.SetBorderColor(f.HealthFrame, 0, 0, 0, 1)
	end
	LayoutHighlight(f, px)

	local nameStyle = friendly and cfg.friendlyNameStyle or cfg.nameStyle
	local fontSize = nameStyle.size
	ns.ApplyText(f.Name, nameStyle)
	ns.ApplyText(f.Level, nameStyle)
	ns.ApplyText(f.HealthText, friendly and cfg.friendlyHealthStyle or cfg.healthStyle)
	f.HealthText:ClearAllPoints()
	f.HealthText:SetPoint("RIGHT", f.Health, "RIGHT", -2, 0)
	ns.ApplyText(f.Threat, cfg.threatStyle)
	f.aboveBar = nil -- placed with the rest in NP.PlaceAroundBar; threat goes above the bar there too,
	-- where it can't be mistaken for health percent inside it
	local showHP = cfg.showHealthText
	if friendly then showHP = cfg.friendlyHealthText end
	f.HealthText:SetShown(showHP)

	f.Name:ClearAllPoints()
	f.Level:ClearAllPoints()
	local nameInBar = not friendly and cfg.nameInBar
	if friendly then
		f.Name:SetJustifyH("CENTER")
		if cfg.friendlyNameInBar then
			-- centered on the bar and allowed to run past its ends
			f.Name:SetPoint("CENTER", f.Health, "CENTER", 0, 0)
			f.Name:SetWidth(0)
		else
			f.Name:SetPoint("BOTTOM", f.Health, "TOP", 0, 2)
			-- a level beside the name needs the name to be only as wide as its text
			f.Name:SetWidth(showLevel and 0 or cfg.width)
		end
		if showLevel then f.Level:SetPoint("RIGHT", f.Name, "LEFT", -2, 0) end
	else
		f.Name:SetWidth(0)
		f.Name:SetJustifyH("LEFT")
		local right = showHP and f.HealthText or nil
		if nameInBar then
			if showLevel then
				f.Level:SetPoint("LEFT", f.Health, "LEFT", 3, 0)
				f.Name:SetPoint("LEFT", f.Level, "RIGHT", 0, 0)
			else
				f.Name:SetPoint("LEFT", f.Health, "LEFT", 3, 0)
			end
			if right then
				f.Name:SetPoint("RIGHT", right, "LEFT", -2, 0)
			else
				f.Name:SetPoint("RIGHT", f.Health, "RIGHT", -2, 0)
			end
		else
			if showLevel then
				f.aboveBar = f.Level
				f.Name:SetPoint("LEFT", f.Level, "RIGHT", 0, 0)
			else
				f.aboveBar = f.Name
			end
			f.Name:SetPoint("RIGHT", f.Health, "RIGHT", 0, 0)
		end
		f.Name:SetWordWrap(false)
	end

	local hs = (friendly and cfg.friendlyHealerSize or cfg.healerSize) or 20
	local ss = cfg.specIconSize or 20
	-- the slot above the plate: the healer cross sits here, or the spec icon when it's centered
	local slotRel, slotBaseY
	if friendly then
		slotRel = cfg.friendlyNameInBar and f.HealthFrame or f.Name
		slotBaseY = 2
	else
		slotRel = f.HealthFrame
		slotBaseY = NP.SlotHeight(f, nameInBar, fontSize)
	end
	local function Slot(frame, dx, dy)
		frame:SetPoint("BOTTOM", slotRel, "TOP", dx, slotBaseY + dy)
	end
	local specOn = (friendly and cfg.specIconsFriendly) or (not friendly and cfg.specIcons)
	local centered = specOn and (cfg.specAnchor == "CENTER" or cfg.specAnchor == "ABOVE")
	local crossAbove = specOn and cfg.specAnchor == "ABOVE"
	f.slotRel, f.slotBaseY = slotRel, slotBaseY
	f.markerFriendly, f.markerNameInBar, f.markerFontSize = friendly, nameInBar, fontSize
	f.specCentered, f.crossAbove = centered, crossAbove
	local sx, sy = cfg.specX or 0, cfg.specY or 0
	f.Healer:SetSize(hs, hs)
	f.Healer:ClearAllPoints()
	f.SpecIcon:SetSize(ss, ss)
	f.SpecIcon:ClearAllPoints()
	if centered then
		-- spec icon centered over the plate; the cross moves to its right
		Slot(f.SpecIcon, sx, sy)
		if crossAbove then
			f.Healer:SetPoint("BOTTOM", f.SpecIcon, "TOP", 0, 2)
		else
			f.Healer:SetPoint("LEFT", f.SpecIcon, "RIGHT", 3, 0)
		end
	else
		Slot(f.Healer, 0, 0)
		if cfg.specAnchor == "RIGHT" then
			f.SpecIcon:SetPoint("LEFT", f.Healer, "RIGHT", 3 + sx, sy)
		else
			f.SpecIcon:SetPoint("RIGHT", f.Healer, "LEFT", -3 + sx, sy)
		end
	end
	-- carrier and quest icons stack above whatever is centered
	f.TopSlot = (centered and not crossAbove) and f.SpecIcon or f.Healer
	-- the target marker stacks above whichever icons are actually visible (drops down on mobs without healer/spec icons)
	local markerSize = friendly and cfg.friendlyMarkerSize or cfg.markerSize
	f.Marker:SetSize(markerSize, markerSize)
	f.markerRel, f.markerY = nil, nil
	UpdateMarker(f)
	-- the quest mark: left of the health bar unless moved
	local qs = cfg.questIconSize or 20
	f.QuestIcon:SetSize(qs, qs)
	f.QuestIcon:ClearAllPoints()
	local qp, qrp, qx, qy = NP.QuestIconPoint(cfg)
	f.QuestIcon:SetPoint(qp, f.Health, qrp, qx, qy)
	UpdateQuestIcon(f)
	-- out-of-combat (Sap) icon: right of the health bar unless moved
	local osz = cfg.oocIconSize or 20
	f.OOCIcon:SetSize(osz, osz)
	f.OOCIcon:ClearAllPoints()
	local op, orp, ox, oy = NP.OOCIconPoint(cfg)
	f.OOCIcon:SetPoint(op, f.Health, orp, ox, oy)
	ns.UpdateBackdrop(f.OOCIcon)
	UpdateOOCIcon(f)
	-- Blizzard's helpers fix their icons at 12x12, so the holder is scaled to the chosen size
	local roles = f.SecretRoles
	roles:SetScale(hs / 12)
	roles:ClearAllPoints()
	roles:SetPoint("CENTER", f.Healer, "CENTER", 0, 0)
	pcall(roles.text.SetFont, roles.text, ns.MEDIA.healerFont, 12, "OUTLINE")


	local cs = cfg.carrierSize or 40
	f.Carrier:SetSize(cs, cs)
	f.Carrier:ClearAllPoints()
	local cx, cy = cfg.carrierX or 0, cfg.carrierY or 0
	if cfg.carrierAnchor == "LEFT" then
		f.Carrier:SetPoint("RIGHT", f.HealthFrame, "LEFT", -4 + cx, cy)
	elseif cfg.carrierAnchor == "TOP" then
		-- the old spot: above the healer / spec icon slot
		f.Carrier:SetPoint("BOTTOM", f.TopSlot, "TOP", cx, 2 + cy)
	else
		-- just above the name, centered on the bar
		f.Carrier:SetPoint("BOTTOM", f.HealthFrame, "TOP", cx, (nameInBar and 2 or (fontSize + 4)) + cy)
	end

	if f.ImpAura then
		f.ImpAura:ClearAllPoints()
		f.ImpAura:SetPoint("BOTTOM", f.HealthFrame, "TOP", 0, (nameInBar and 2 or (fontSize + 4)))
		ns.RestyleAuraButtons(f.ImpAura, { glow = "static", glowColor = cfg.important.color, glowThickness = 2 }, cfg.important.auraSize or 34)
	end
	if f.FlagAura then
		f.FlagAura:ClearAllPoints()
		f.FlagAura:SetPoint("CENTER", f.Carrier, "CENTER", 0, 0)
		ns.RestyleAuraButtons(f.FlagAura, nil, cs)
	end

	local es = cfg.eliteSize or 14
	f.Elite:SetSize(es, es)
	f.Elite:ClearAllPoints()
	f.Elite:SetPoint("CENTER", f.HealthFrame, "TOPLEFT", 0, 0)

	f.Castbar:SetHeight(cfg.castHeight)
	f.Castbar:ApplyConfig({ height = cfg.castHeight, showText = true, showTime = true, textStyle = cfg.castStyle })

	f.auraY = nameInBar and 4 or (fontSize + 6)
	NP.PlaceAroundBar(f, nil, true)
	NP.UpdateThreat(f) -- the style above painted the text plain, and threat may not change again soon

	-- Big Debuffs beside the bar, clear of the target > < arrows. Each row grows away from the bar.
	-- Our code can't anchor to an aura container, so when both rows share a side the outer one
	-- leaves room for the inner (crowd control) row at its full icon count.
	local A = ns.db.arenaAssist
	local hc = cfg.highlight
	local arrowW = (hc and hc.arrows) and math.floor((hc.arrowSize or 16) * 0.55 + 3) or 0
	local bs = A.bigSize or 36
	local gap = (A.bigX or 4) + arrowW
	local function PlaceBig(container, side, reserve)
		container:ClearAllPoints()
		if side == "LEFT" then
			container:SetPoint("RIGHT", f.HealthFrame, "LEFT", -(gap + reserve), A.bigY or 0)
			ns.SetAuraGrowth(container, "TOPRIGHT", "LEFT", "DOWN")
		else
			container:SetPoint("LEFT", f.HealthFrame, "RIGHT", gap + reserve, A.bigY or 0)
			ns.SetAuraGrowth(container, "TOPLEFT", "RIGHT", "DOWN")
		end
	end
	local ccSide = A.bigCCSide == "LEFT" and "LEFT" or "RIGHT"
	local buffSide = A.bigBuffSide == "RIGHT" and "RIGHT" or "LEFT"
	PlaceBig(f.BigCC, ccSide, 0)
	local reserve = (ccSide == buffSide and A.bigCC) and (A.bigCCMax or 2) * (bs + 3) or 0
	PlaceBig(f.BigBuffs, buffSide, reserve)

	-- important units draw above other plates
	f:SetFrameLevel(f:GetParent():GetFrameLevel() + (f.important and 20 or 1))

	-- Blizzard's soft-target icon (quest / talk / loot when you soft-target a unit): bigger and above our plate
	local soft = f:GetParent().SUISoftTarget
	if soft then
		soft:ClearAllPoints()
		soft:SetPoint("BOTTOM", f.TopSlot or f.Healer, "TOP", 0, cfg.softIconY or 4)
		soft:SetScale(cfg.softIconScale or 1)
		soft:SetFrameLevel(f:GetFrameLevel() + 30)
	end
end

-- Which of my debuffs show: all, only the ones Blizzard flags for nameplates, or a whitelist.
-- Blacklist applies in all modes. Spell IDs can only be matched for debuffs on enemies.
NP.auraVersion = 1
local function ApplyAuraConfig(f)
	if f.auraVersion == NP.auraVersion then return end
	f.auraVersion = NP.auraVersion
	local cfg = ns.db.nameplates
	local c = f.Auras
	local A = ns.db.arenaAssist
	local dup = A.bigAuras and A.bigHideSmall
	ns.SetAuraGroupEnabled(c, 1, cfg.showCC and not (dup and A.bigCC))
	ns.SetAuraGroupEnabled(c, 2, cfg.showDefensives and not (dup and A.bigDef))
	ns.SetAuraGroupEnabled(c, 3, cfg.showDefensives and not (dup and A.bigDef))

	local bcc, bb = f.BigCC, f.BigBuffs
	ns.SetAuraGroupEnabled(bcc, 1, A.bigCC)
	ns.SetAuraGroupMax(bcc, 1, A.bigCCMax or 2)
	ns.SetAuraGroupEnabled(bb, 1, A.bigDef)
	ns.SetAuraGroupEnabled(bb, 2, A.bigDef)
	ns.SetAuraGroupEnabled(bb, 3, A.bigOff)
	ns.SetAuraGroupMax(bb, 1, A.bigDefMax or 1)
	ns.SetAuraGroupMax(bb, 2, A.bigDefMax or 1)
	ns.SetAuraGroupMax(bb, 3, A.bigOffMax or 1)
	for _, b in ipairs({ bcc, bb }) do
		b:SetFlowLayoutMaximumLineSize(((A.bigSize or 36) + 3) * 8)
		-- size / glow changes reach existing icons now, or after the match if auras are secret
		ns.RestyleAuraButtons(b, BigGlow(), A.bigSize or 36, true)
	end
	ns.SetAuraGroupMax(c, 4, cfg.maxAuras)
	ns.SetAuraGroupFilter(c, 4, cfg.auraOnlyMine and ns.AuraFilters.mine or ns.AuraFilters.anyDebuff)
	local filters
	if cfg.auraMode == "whitelist" then
		filters = { includeSpellIDs = ns.SpellSet(cfg.auraWhitelist) or {} }
	elseif cfg.auraMode == "important" then
		filters = { nameplateShowPersonal = true, excludeSpellIDs = ns.SpellSet(cfg.auraBlacklist) }
	else
		local bl = ns.SpellSet(cfg.auraBlacklist)
		filters = bl and { excludeSpellIDs = bl } or nil
	end
	ns.SetAuraGroupCandidates(c, 4, filters)
end

local function HideBlizzardPlate(nameplate)
	local uf = nameplate.UnitFrame
	if not uf then return end
	ns.KillBlizzard(uf)
	if uf.WidgetContainer then
		uf.WidgetContainer:SetParent(nameplate)
		uf.WidgetContainer:ClearAllPoints()
		uf.WidgetContainer:SetPoint("TOP", nameplate, "BOTTOM")
	end
	if uf.SoftTargetFrame then
		uf.SoftTargetFrame:SetParent(nameplate)
		nameplate.SUISoftTarget = uf.SoftTargetFrame
	end
end

NP.RECHECK_AFTER = { 0.1, 0.3, 1 }

local function UpdateArenaNumber(f)
	local anum = f.ArenaNum
	if not anum then return end
	local cfg = ns.db.nameplates
	if f.friendly or not cfg.arenaNumbers or not InArena() or not f.unit then
		anum:Hide()
		PlaceMarker(f)
		return
	end
	local sz = cfg.arenaNumberSize or 18
	anum:SetSize(sz + 8, sz + 4)
	anum:ClearAllPoints()
	-- Place cleanly above auras and any shown spec/healer icon so it never collides.
	local hasHealer = (f.Healer and f.Healer:IsShown()) or (f.SecretRoles and f.SecretRoles:IsShown())
	local hasSpec = f.SpecIcon and f.SpecIcon:IsShown()
	if hasHealer and (not f.specCentered or f.crossAbove) then
		anum:SetPoint("BOTTOM", f.Healer, "TOP", 0, 2)
	elseif hasSpec then
		anum:SetPoint("BOTTOM", f.SpecIcon, "TOP", 0, 2)
	elseif hasHealer then
		anum:SetPoint("BOTTOM", f.Healer, "TOP", 0, 2)
	else
		local baseY = NP.SlotHeight(f, cfg.nameInBar, cfg.nameStyle and cfg.nameStyle.size or 12) + NP.BorderReach(f)
		anum:SetPoint("BOTTOM", f.HealthFrame, "TOP", 0, baseY)
	end
	for i = 1, 3 do
		local t = anum.slots[i]
		ns.SetFont(t, sz, "THICKOUTLINE")
		local ok, same = pcall(UnitIsUnit, f.unit, "arena" .. i)
		if not (ok and pcall(t.SetAlphaFromBoolean, t, same, 1, 0)) then
			t:SetAlpha(0)
		end
	end
	anum:Show()
	PlaceMarker(f)
end
NP.UpdateArenaNumber = UpdateArenaNumber

local plateUpdates = {
	UpdateColor, UpdateHealth, UpdateName, UpdateClassification, UpdateRole, UpdateSpecIcon, UpdateArenaNumber,
	function(f) UpdateTarget(f) end, UpdateOOCIcon, UpdateMarker, UpdateQuestIcon,
	function(f) NP.UpdateThreat(f) end,
}

-- re-test "important" (the name or NPC ID may only now be readable) and re-lay the plate if it changed
function NP.RecheckImportant(f)
	if not f.unit or f.friendly then return end
	local imp = IsImportant(f.unit) and true or false
	if imp == (f.important and true or false) then return end
	f.important = imp
	LayoutPlate(f, true)
	UpdateColor(f)
	ApplyHitTest(f)
end

-- Is this unit on our side? The second value is false when the game won't say (a hidden answer).
function NP.Side(unit)
	local hostile = UnitCanAttack("player", unit)
	if issecret(hostile) then return false, false end
	return not hostile, true
end

-- A unit that has only just appeared (a totem as it drops) can come up as "can't be attacked" for
-- a moment, and no event follows when that changes. Its plate would stay a thin friendly one, with
-- no color, castbar or auras. So the side is asked again shortly after.
function NP.RecheckSide(f)
	if not f.unit then return end
	local friendly, known = NP.Side(f.unit)
	if known and friendly ~= (f.friendly and true or false) then
		NP.SetupPlate(f.unit, true)
		return true
	end
end

local function OnPlateAdded(unit, isRecheck, fromEvent)
	local nameplate = C_NamePlate.GetNamePlateForUnit(unit)
	if not nameplate then return end -- forbidden plates are left to Blizzard
	HideBlizzardPlate(nameplate)

	local f = nameplate.SUIFrame or CreatePlateFrame(nameplate)
	f.unit = unit
	if UnitNameplateShowsWidgetsOnly(unit) or UnitIsGameObject(unit) then
		f.unit = nil -- not one of our plates: nothing later should update it
		f:UnregisterAllEvents()
		f:Hide()
		f.Castbar:SetUnit(nil)
		ns.SetAuraUnit(f.Auras, nil)
		ns.SetAuraUnit(f.BigCC, nil)
		ns.SetAuraUnit(f.BigBuffs, nil)
		ns.SetAuraUnit(f.FlagAura, nil)
		ns.SetAuraUnit(f.ImpAura, nil)
		return
	end

	-- no answer: an enemy plate, which is the one that shows everything
	local sideKnown
	f.friendly, sideKnown = NP.Side(unit)
	f.important = not f.friendly and IsImportant(unit)
	f.minion = not f.friendly and IsMinion(unit)
	LayoutPlate(f, not fromEvent)
	if not f.friendly then ApplyAuraConfig(f) end

	f:UnregisterAllEvents()
	for _, e in ipairs(plateEvents) do f:RegisterUnitEvent(e, unit) end

	f.Castbar:SetUnit(not f.friendly and unit or nil)
	local _, itype = IsInInstance()
	local rawPlayer = UnitIsPlayer(unit)
	local knownPlayer = not issecret(rawPlayer) and rawPlayer == true
	local maybePlayer = issecret(rawPlayer) or rawPlayer == true
	local flagWatch = f.friendly and itype == "pvp" and ns.db.nameplates.carrierIcon and maybePlayer
	ns.SetAuraUnit(f.FlagAura, flagWatch and unit or nil)
	f.FlagAura:SetShown(flagWatch and true or false)
	local impWatch = not f.friendly and not knownPlayer and ns.db.nameplates.important.enabled and ns.db.nameplates.important.auraMarker
	ns.SetAuraUnit(f.ImpAura, impWatch and unit or nil)
	f.ImpAura:SetShown(impWatch and true or false)
	ns.SetAuraUnit(f.Auras, not f.friendly and unit or nil)
	f.Auras:SetShown(not f.friendly)
	local big = BigWanted(f)
	for _, b in ipairs({ f.BigCC, f.BigBuffs }) do
		ns.SetAuraUnit(b, big and unit or nil)
		b:SetShown(big)
	end

	-- each piece on its own, so an error in one can't skip the others
	for _, fn in ipairs(plateUpdates) do
		local ok, err = pcall(fn, f, true)
		if not ok then ns.Error(err) end
	end
	f:Show()

	f.plateToken = (f.plateToken or 0) + 1
	local token = f.plateToken
	ApplyHitTest(f)
	-- Blizzard sets its own hit area while the plate is being set up; ours goes on after it
	if not f.friendly then
		C_Timer.After(0, function() if f.unit == unit and f.plateToken == token then ApplyHitTest(f) end end)
	end
	-- a fresh totem's side and name often arrive a moment after its plate: check again
	-- (skip for already-known player units whose side is known: players never morph into totems)
	if not isRecheck and not (knownPlayer and sideKnown) then
		for _, delay in ipairs(NP.RECHECK_AFTER) do
			C_Timer.After(delay, function()
				if f.unit ~= unit or f.plateToken ~= token then return end
				if not NP.RecheckSide(f) then
					NP.RecheckImportant(f)
					UpdateRole(f)
					UpdateSpecIcon(f)
					UpdateArenaNumber(f)
				end
			end)
		end
	end
	local uf = nameplate.UnitFrame
	if uf and uf.UpdateHitTestArea and not f.hitHooked then
		f.hitHooked = true
		hooksecurefunc(uf, "UpdateHitTestArea", function() ApplyHitTest(f) end)
	end
end

NP.SetupPlate = OnPlateAdded

-- /stinkie auras: what the target's nameplate aura icons are set to (for bug reports)
function NP.DebugTarget()
	local function show(label, v)
		if issecret(v) then v = "<secret>" end
		ns:Print(label .. ": " .. tostring(v))
	end
	show("auras secret now", ns.AurasLocked and ns.AurasLocked())
	local plate = C_NamePlate.GetNamePlateForUnit("target")
	local f = plate and plate.SUIFrame
	if not f then ns:Print("No Stinkie nameplate for your target.") return end
	show("plate unit", f.unit)
	show("treated as friendly", f.friendly)
	show("found as target plate", NP.IsTargetPlate(f))
	show("full friendly target plate", f.friendTarget)
	show("name (secret = hidden by the game)", UnitName("target"))
	show("NPC ID (secret = hidden by the game)", UnitCreatureID and UnitCreatureID("target"))
	show("minion (pet / totem / guardian)", UnitIsMinion and UnitIsMinion("target"))
	show("other player's pet", UnitIsOtherPlayersPet and UnitIsOtherPlayersPet("target"))
	show("plate scale (below 1 = shrunk by the game)", plate.GetScale and plate:GetScale())
	show("game shrinks pet / totem plates", Enum.NamePlateSimplifiedType and GetCVarBitfield
		and GetCVarBitfield("nameplateSimplifiedTypes", Enum.NamePlateSimplifiedType.Minion))
	show("target marker (secret = hidden by the game)", GetRaidTargetIndex("target"))
	local _, detailedStatus, threatPercent = UnitDetailedThreatSituation("player", "target")
	show("threat % (secret = hidden by the game)", threatPercent)
	show("threat level from the same call", detailedStatus)
	show("threat level on its own", UnitThreatSituation("player", "target"))
	show("important unit", f.important)
	show("UnitCanAttack now", UnitCanAttack("player", "target"))
	local c = f.Auras
	local ok, u = pcall(c.GetUnit, c)
	show("aura icons watching", ok and u or ("error: " .. tostring(u)))
	show("aura icons shown", c:IsShown())
	for label, b in pairs({ ["big CC"] = f.BigCC, ["big defensives/offensives"] = f.BigBuffs }) do
		local okb, ub = pcall(b.GetUnit, b)
		show(label .. " watching", okb and ub or ("error: " .. tostring(ub)))
		show(label .. " shown", b:IsShown())
	end
	local cfg = ns.db.nameplates
	show("show CC", cfg.showCC)
	show("aura mode", cfg.auraMode)
	show("only mine", cfg.auraOnlyMine)
	show("is player", UnitIsPlayer(f.unit))
	show("class", select(2, UnitClass(f.unit)))
	show("CanHeal", ns.CanHeal(f.unit))
	show("in arena", InArena())
	show("healer cross shown", f.Healer and f.Healer:IsShown())
	show("secret role layer shown", f.SecretRoles and f.SecretRoles:IsShown())
	if f.SecretRoles then
		show("secret role unit alpha", f.SecretRoles.unit and f.SecretRoles.unit:GetAlpha())
		show("secret role text", f.SecretRoles.text and f.SecretRoles.text:GetText())
		local a = {}
		for i = 1, 5 do
			local t = f.SecretRoles.arena and f.SecretRoles.arena[i]
			a[i] = t and tostring(t:GetAlpha()) or "nil"
		end
		show("secret role arena alphas", table.concat(a, ", "))
	end
	show("Roles.GetRole", ns.Roles and ns.Roles.GetRole(f.unit))
	show("UnitGroupRolesAssigned", UnitGroupRolesAssigned(f.unit))
	if ns.BGEnemies then
		show("BGEnemies.RoleForUnit", ns.BGEnemies.RoleForUnit and ns.BGEnemies.RoleForUnit(f.unit))
		show("BGEnemies.RawRoleForUnit", ns.BGEnemies.RawRoleForUnit and ns.BGEnemies.RawRoleForUnit(f.unit))
	end
end

local function OnPlateRemoved(unit)
	local nameplate = C_NamePlate.GetNamePlateForUnit(unit)
	local f = nameplate and nameplate.SUIFrame
	if not f then return end
	f:UnregisterAllEvents()
	f.Castbar:SetUnit(nil)
	ns.SetAuraUnit(f.Auras, nil)
	ns.SetAuraUnit(f.BigCC, nil)
	ns.SetAuraUnit(f.BigBuffs, nil)
	ns.SetAuraUnit(f.FlagAura, nil)
	ns.SetAuraUnit(f.ImpAura, nil)
	f.unit = nil
	f:Hide()
end

local hitInset = 10000
local function SetCV(name, on)
	pcall(C_CVar.SetCVar, name, on and "1" or "0")
end

-- Enemy unit types are Blizzard's own settings: the options read and write them directly, so
-- what the checkboxes show is always what the game is doing. Pets, guardians and totems also
-- need the parent "minions" setting on.
NP.UNIT_TYPE_CVARS = {
	pets = "nameplateShowEnemyPets",
	guardians = "nameplateShowEnemyGuardians",
	totems = "nameplateShowEnemyTotems",
	minor = "nameplateShowEnemyMinus",
}
local MINION_TYPES = { pets = true, guardians = true, totems = true }

-- The checkboxes are the source of truth: every change writes ALL of Blizzard's settings
-- together (parent "minions" + each type), so one box never switches others on or off.
-- Defaults: pets and totems on, guardians and trivial units off.
function NP.WriteUnitTypes()
	local ut = ns.db.nameplates.unitTypes
	ns:RunOOC("npUnitTypes", function()
		SetCV("nameplateShowEnemyMinions", ut.pets or ut.guardians or ut.totems)
		for key, cvar in pairs(NP.UNIT_TYPE_CVARS) do SetCV(cvar, ut[key]) end
	end)
end

function NP.GetUnitType(key)
	return ns.db.nameplates.unitTypes[key] and true or false
end

function NP.SetUnitType(key, on)
	ns.db.nameplates.unitTypes[key] = on and true or false
	NP.WriteUnitTypes()
	if key == "guardians" then
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
			if plate.SUIFrame and plate.SUIFrame.unit then NP.RecheckImportant(plate.SUIFrame) end
		end
	end
end

-- Stacking: the game moves overlapping plates apart until their boxes (SetNamePlateSize) stop
-- overlapping, so a shorter box means plates climb less. 12.1.5's own settings only use
-- nameplateStackingTypes; the older spacing CVars are applied only if the game still has them.
local STACK_CVARS = {
	spacing = { "nameplateOverlapV" },
	speed = { "nameplateMotionSpeed" },
	topInset = { "nameplateOtherTopInset", "nameplateLargeTopInset" },
}
NP.STACK_CVARS = STACK_CVARS

local function HasCVar(name)
	local ok, v = pcall(C_CVar.GetCVar, name)
	return ok and v ~= nil
end

local function ApplyStacking(cfg)
	local st = cfg.stacking
	local E = Enum.NamePlateStackType
	if E and SetCVarBitfield and HasCVar("nameplateStackingTypes") then
		if st.enemies ~= nil then
			ns.Modules.Remember("nameplates", "nameplateStackingTypes", E.Enemy)
			pcall(SetCVarBitfield, "nameplateStackingTypes", E.Enemy, st.enemies and true or false)
		end
		if st.friendly ~= nil then
			ns.Modules.Remember("nameplates", "nameplateStackingTypes", E.Friendly)
			pcall(SetCVarBitfield, "nameplateStackingTypes", E.Friendly, st.friendly and true or false)
		end
	end
	st.touched = st.touched or {}
	for key, names in pairs(STACK_CVARS) do
		local v = st[key]
		for _, name in ipairs(names) do
			if HasCVar(name) then
				if v and v > 0 then
					ns.Modules.Remember("nameplates", name)
					pcall(C_CVar.SetCVar, name, tostring(v))
					st.touched[name] = true
				elseif st.touched[name] then
					-- back to 0: hand the setting back to the game's default
					local okd, def = pcall(C_CVar.GetCVarDefault, name)
					if okd and def then pcall(C_CVar.SetCVar, name, def) end
					st.touched[name] = nil
				end
			end
		end
	end
end

-- /stinkie plates: which stacking settings this game version has, and their values
function NP.PrintStacking()
	local function line(name)
		local ok, v = pcall(C_CVar.GetCVar, name)
		ns:Print(name .. ": " .. ((ok and v ~= nil) and tostring(v) or "not in this game version"))
	end
	local E = Enum.NamePlateStackType
	if E and GetCVarBitfield and HasCVar("nameplateStackingTypes") then
		ns:Print("stacking enemies: " .. tostring(GetCVarBitfield("nameplateStackingTypes", E.Enemy)) ..
			", friendlies: " .. tostring(GetCVarBitfield("nameplateStackingTypes", E.Friendly)))
	else
		line("nameplateStackingTypes")
	end
	for _, names in pairs(STACK_CVARS) do
		for _, name in ipairs(names) do line(name) end
	end
	local cfg = ns.db.nameplates
	local bh = cfg.stacking.boxHeight
	ns:Print("stacking box height: " .. ((bh and bh > 0) and bh or (cfg.height + cfg.castHeight + 24) .. " (auto)"))
end

-- The game "simplifies" the plates of pets, guardians and totems (its own Nameplates setting, on
-- by default): it scales the whole plate down, and our plate rides on Blizzard's, so it shrinks
-- with it: a thin bar and tiny text, whatever sizes are set here. That game setting is switched
-- off for those units unless the player wants the shrinking.
function NP.ApplySimplified(cfg)
	local E = Enum.NamePlateSimplifiedType
	if not (E and E.Minion and SetCVarBitfield and HasCVar("nameplateSimplifiedTypes")) then return false end
	ns.Modules.Remember("nameplates", "nameplateSimplifiedTypes", E.Minion)
	pcall(SetCVarBitfield, "nameplateSimplifiedTypes", E.Minion, cfg.shrinkMinions and true or false)
	return true
end

function NP:ApplyCVars()
	ns:RunOOC("npCVars", function()
		local cfg = ns.db.nameplates
		local bh = cfg.stacking.boxHeight
		C_NamePlate.SetNamePlateSize(cfg.width + 10, (bh and bh > 0) and bh or (cfg.height + cfg.castHeight + 24))
		pcall(ApplyStacking, cfg)
		pcall(NP.ApplySimplified, cfg)
		if cfg.highlight.scale then
			ns.Modules.Remember("nameplates", "nameplateSelectedScale")
			pcall(C_CVar.SetCVar, "nameplateSelectedScale", tostring(cfg.highlight.scale))
		end
		if C_NamePlateManager and C_NamePlateManager.SetNamePlateHitTestInsets then
			local inset = cfg.friendlyClickThrough and hitInset or -hitInset
			C_NamePlateManager.SetNamePlateHitTestInsets(Enum.NamePlateType.Friendly, inset, inset, inset, inset)
		end
	end)
end

function NP:Init()
	if not ns.db.nameplates.enabled then return end
	NP.BuildImportant()
	local hc = ns.db.nameplates.highlight
	if hc.scale == nil then
		hc.scale = tonumber(C_CVar.GetCVar("nameplateSelectedScale")) or 1
	end
	-- start from whatever stacking the game is set to, so nothing changes until it's edited here
	local st = ns.db.nameplates.stacking
	local E = Enum.NamePlateStackType
	if E and GetCVarBitfield and HasCVar("nameplateStackingTypes") then
		if st.enemies == nil then st.enemies = GetCVarBitfield("nameplateStackingTypes", E.Enemy) and true or false end
		if st.friendly == nil then st.friendly = GetCVarBitfield("nameplateStackingTypes", E.Friendly) and true or false end
	end
	local driver = CreateFrame("Frame")
	driver:RegisterEvent("NAME_PLATE_UNIT_ADDED")
	driver:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
	driver:RegisterEvent("PLAYER_TARGET_CHANGED")
	driver:RegisterEvent("PLAYER_ROLES_ASSIGNED")
	driver:RegisterEvent("GROUP_ROSTER_UPDATE")
	driver:RegisterEvent("ARENA_OPPONENT_UPDATE")
	driver:RegisterEvent("ARENA_PREP_OPPONENT_SPECIALIZATIONS")
	driver:RegisterEvent("PVP_MATCH_STATE_CHANGED")
	driver:RegisterEvent("PLAYER_ENTERING_WORLD")
	driver:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
	driver:RegisterEvent("RAID_TARGET_UPDATE")
	driver:RegisterEvent("QUEST_LOG_UPDATE")
	driver:SetScript("OnEvent", ns.Timed("Nameplates (add / remove / target)", function(_, event, unit)
		if event == "NAME_PLATE_UNIT_ADDED" then
			OnPlateAdded(unit, false, true)
		elseif event == "NAME_PLATE_UNIT_REMOVED" then
			OnPlateRemoved(unit)
		elseif event == "PLAYER_TARGET_CHANGED" then
			local targetPlate = NP.TargetPlate() or false
			for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
				local f = plate.SUIFrame
				if f and f.unit then
					if f.friendly and FriendTarget(f) ~= (f.friendTarget and true or false) then
						f.lastReach = nil
						LayoutPlate(f, true)
						UpdateName(f)
						UpdateColor(f)
						UpdateHealth(f)
					end
					UpdateTarget(f, targetPlate)
					NP.UpdateThreat(f)
				end
			end
		elseif event == "RAID_TARGET_UPDATE" then
			for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
				if plate.SUIFrame and plate.SUIFrame.unit then UpdateMarker(plate.SUIFrame) end
			end
		elseif event == "QUEST_LOG_UPDATE" then
			if ns.db.nameplates.questIcon then NP.UpdateQuestIcons() end
		else
			for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
				if plate.SUIFrame and plate.SUIFrame.unit then
					UpdateRole(plate.SUIFrame)
					UpdateSpecIcon(plate.SUIFrame)
					UpdateArenaNumber(plate.SUIFrame)
				end
			end
		end
	end))
	NP.driver = driver
	-- 0.12 and older kept a "manage" switch and had guardians on; move to the new defaults once
	local ut = ns.db.nameplates.unitTypes
	if ut.manage ~= nil then
		ut.manage = nil
		ut.pets, ut.totems, ut.guardians, ut.minor = true, true, false, false
	end
	NP.WriteUnitTypes()
	ns.Roles:OnChange(function()
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
			if plate.SUIFrame and plate.SUIFrame.unit then UpdateRole(plate.SUIFrame); UpdateSpecIcon(plate.SUIFrame) end
		end
	end)
	NP:ApplyCVars()
end

function NP:Refresh()
	if not NP.driver then return end
	NP:ApplyCVars()
	NP.BuildImportant()
	NP.auraVersion = NP.auraVersion + 1
	layoutVersion = layoutVersion + 1
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local f = plate.SUIFrame
		if f then NP.ApplyImportantAuras(f) end
		if f and f.unit then
			OnPlateAdded(f.unit)
		end
	end
end

function NP.RefreshImportantAuras()
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		if plate.SUIFrame then NP.ApplyImportantAuras(plate.SUIFrame) end
	end
end

ns:RegisterModule("Nameplates", NP)
