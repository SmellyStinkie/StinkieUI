-- StinkieUI: player, target, target of target, focus and pet frames.
local _, ns = ...

local UF = {}
ns.UF = UF
UF.frames = {}

local SMOOTH = Enum.StatusBarInterpolation.ExponentialEaseOut
local IMMEDIATE = Enum.StatusBarInterpolation.Immediate

local unitLabels = {
	player = "Player", target = "Target", targettarget = "Target of Target",
	focus = "Focus", pet = "Pet",
}
UF.unitLabels = unitLabels
UF.unitOrder = { "player", "target", "targettarget", "focus", "pet" }

---------------------------------------------------------------------------
-- Element updates (shared with party frames)
---------------------------------------------------------------------------
local HEAL_COLOR, HEAL_ABSORB_COLOR = { 0.35, 0.95, 0.45, 0.45 }, { 0.55, 0.08, 0.08, 0.75 }

-- Incoming heals sit right after health (before shields); heal absorbs eat backwards into the
-- health's right edge. Numbers can be hidden values, so they only ever go straight to the bars.
function UF.UpdatePrediction(f)
	local heal, eaten = f.HealPredict, f.HealAbsorb
	if not (heal and f.SUIHealPredict) then return end
	local cfg = ns.db.units and ns.db.units[f.unit]
	local calc = f.calc
	local connected = f.unit and UnitIsConnected(f.unit)
	if not (calc and calc.GetIncomingHeals and cfg and cfg.healPrediction and (ns.issecret(connected) or connected)) then
		heal:SetValue(0)
		eaten:SetValue(0)
		return
	end
	local max = UnitHealthMax(f.unit)
	heal:SetMinMaxValues(0, max)
	eaten:SetMinMaxValues(0, max)
	heal:SetValue((calc:GetIncomingHeals()))
	eaten:SetValue((calc:GetHealAbsorbs()))
end

function UF.UpdateHealth(f, immediate)
	local u = f.unit
	ns.UpdateHealthBar(f, u, immediate)
	if f.SUIHealPredict then UF.UpdatePrediction(f) end
	if f.HealthText:IsShown() then
		f.HealthText:SetText(ns.FormatHealth(u, f.healthTextMode, f.healthPrecision))
	end
end

function UF.UpdateHealthColor(f)
	local u = f.unit
	local dead = UnitIsDeadOrGhost(u)
	f.wasDead = not ns.issecret(dead) and (dead and true or false) or nil
	if not ns.issecret(dead) and dead then
		f.Health:SetStatusBarColor(0.35, 0.35, 0.35)
		return
	end
	local color = ns.GetHealthColor(u, f.forceClassColor)
	f.Health:SetStatusBarColor(color:GetRGB())
end

function UF.ShouldShowPower(f, cfg)
	if not (cfg and cfg.showPower and cfg.powerHeight and cfg.powerHeight > 0) then return false end
	if f.unit == "player" and cfg.powerOnlyMana then
		local pt = UnitPowerType("player")
		if not ns.issecret(pt) and pt ~= nil then
			local manaType = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
			return pt == manaType
		end
	end
	return true
end

-- Switches the player power bar on/off when powerOnlyMana is enabled (e.g. Shadow <-> Holy spec
-- or Druid shapeshift). Bar visibility updates immediately; frame height resizes out of combat.
function UF.SyncPowerBar(f)
	if f.unit ~= "player" then return end
	local cfg = ns.db.units and ns.db.units.player
	if not cfg then return end
	local want = UF.ShouldShowPower(f, cfg)
	if want == (f.Power:IsShown() and true or false) then return end
	local px = ns.Pixel(f)
	local ph = want and cfg.powerHeight or 0
	f.Power:SetShown(want)
	f.PowerSeparator:SetShown(want)
	if want then
		f.Health:SetHeight(cfg.height)
		f.PowerSeparator:ClearAllPoints()
		f.PowerSeparator:SetPoint("TOPLEFT", f.Health, "BOTTOMLEFT")
		f.PowerSeparator:SetPoint("TOPRIGHT", f.Health, "BOTTOMRIGHT")
		f.PowerSeparator:SetHeight(px)
		f.Power:ClearAllPoints()
		f.Power:SetPoint("BOTTOMLEFT")
		f.Power:SetPoint("BOTTOMRIGHT")
		f.Power:SetHeight(ph)
	elseif InCombatLockdown() then
		-- Frame can't shrink until combat ends; stretch health bar to avoid an empty gap underneath.
		f.Health:SetHeight(f:GetHeight())
	end
	ns:RunOOC("ufPower_" .. tostring(f.unit), function()
		local c = ns.db.units and ns.db.units.player
		if not c then return end
		local show = UF.ShouldShowPower(f, c)
		local p = ns.Pixel(f)
		local totalH = c.height + (show and (c.powerHeight + p) or 0)
		f:SetSize(c.width, totalH)
		f.Health:SetHeight(c.height)
		ns.UpdateBackdrop(f)
		if f.PortraitFrame and f.portraitCfg and f.portraitCfg.portraitShape ~= "round" and UF.PortraitEnabled(f.unit, f.portraitCfg) then
			f.PortraitFrame:SetWidth(totalH)
		end
		if f.DispelBorder then ns.ResizeDispelTint(f.DispelBorder, c.width, totalH) end
	end)
end

function UF.UpdatePower(f, immediate)
	if not f.Power:IsShown() then return end
	local u = f.unit
	local pt = UnitPowerType(u)
	if not ns.issecret(pt) and pt ~= nil then
		f.Power:SetMinMaxValues(0, UnitPowerMax(u, pt))
		f.Power:SetValue(UnitPower(u, pt), (f.smooth and not immediate) and SMOOTH or IMMEDIATE)
	else
		f.Power:SetMinMaxValues(0, UnitPowerMax(u))
		f.Power:SetValue(UnitPower(u), (f.smooth and not immediate) and SMOOTH or IMMEDIATE)
	end
	if immediate and f.Power.SetToTargetValue then f.Power:SetToTargetValue() end
	local r, g, b = ns.GetPowerColor(u)
	f.Power:SetStatusBarColor(r, g, b)
	if f.PowerBG then f.PowerBG:SetColorTexture(r, g, b, 0.18) end
end

-- Druids: optional mana bar docked under the player frame so mana stays visible in Bear / Cat /
-- Travel form (hides in Caster form when the main power bar is already showing mana).
function UF.UpdateDruidMana(f, immediate)
	local dm = f.DruidMana
	if not dm then return end
	local cfg = ns.db.units.player
	local _, class = UnitClass("player")
	if not (cfg and cfg.druidMana and not ns.issecret(class) and class == "DRUID") then
		dm:Hide()
		return
	end
	local manaType = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
	local pt = UnitPowerType("player")
	if cfg.showPower and cfg.powerHeight > 0 and not ns.issecret(pt) and pt == manaType then
		dm:Hide()
		return
	end
	local max = UnitPowerMax("player", manaType)
	if ns.IsUsable(max) and (not max or max <= 0) then
		dm:Hide()
		return
	end
	local cur = UnitPower("player", manaType)
	local c = PowerBarColor and PowerBarColor.MANA or { r = 0, g = 0.45, b = 1 }
	dm:SetStatusBarColor(c.r, c.g, c.b)
	dm:SetMinMaxValues(0, max)
	dm:SetValue(cur, (f.smooth and not immediate) and SMOOTH or IMMEDIATE)
	if immediate and dm.SetToTargetValue then dm:SetToTargetValue() end
	dm:Show()
end

function UF.UpdateName(f)
	if f.Name:IsShown() then
		local name = ns.UnitDisplayName(f.unit, f.nameFormat)
		local limit = f.nameMaxChars or 0
		-- a hidden (secret) name can't be cut: it's clipped to the frame's width instead
		if limit > 0 and not ns.issecret(name) and type(name) == "string" then name = ns.Utf8Head(name, limit) end
		f.Name:SetText(name)
		local style = f.nameStyle
		if style and style.classColor then
			f.Name:SetTextColor(ns.GetHealthColor(f.unit, true):GetRGB())
		elseif style then
			local c = style.color
			f.Name:SetTextColor(c[1], c[2], c[3])
		end
	end
end

-- Level, in the name's color. Bosses report -1 and show as ??.
function UF.ShouldShowLevel(f)
	if not f.showLevel then return false end
	if not f.showLevelNPCOnly then return true end
	local u = f.unit
	if not u then return true end
	local isPlayer = UnitIsPlayer(u)
	if ns.issecret(isPlayer) then
		local _, itype = IsInInstance()
		return not (itype == "arena" or itype == "pvp")
	end
	return not isPlayer
end

local function SyncLevelAnchor(f, show)
	f.levelActive = show and true or false
	f.Level:SetShown(f.levelActive)
	if not f.levelActive then f.Level:SetText("") end
	if not f.nameAbove then
		f.Name:ClearAllPoints()
		if f.levelActive then
			f.Name:SetPoint("LEFT", f.Level, "RIGHT", 4, 0)
		else
			f.Name:SetPoint("LEFT", f.Health, "LEFT", 4, 0)
		end
		f.Name:SetPoint("RIGHT", f.Health, "RIGHT", -44, 0)
	end
end

function UF.UpdateLevel(f)
	local level = f.Level
	local show = UF.ShouldShowLevel(f)
	if show ~= f.levelActive then SyncLevelAnchor(f, show) end
	if not show then return end
	local value = UnitLevel(f.unit)
	if ns.issecret(value) then
		level:SetText(value)
		local style = f.nameStyle
		if style and style.color then
			level:SetTextColor(style.color[1], style.color[2], style.color[3])
		else
			level:SetTextColor(1, 1, 1)
		end
	elseif value and value > 0 then
		level:SetText(value)
		local c = GetCreatureDifficultyColor and GetCreatureDifficultyColor(value)
		if type(c) == "table" and c.r then
			level:SetTextColor(c.r, c.g, c.b)
		else
			level:SetTextColor(1, 0.82, 0)
		end
	else
		level:SetText("??")
		level:SetTextColor(1, 0.2, 0.2)
	end
end

-- Test mode and unlocked frames have no real unit to ask.
function UF.PreviewLevel(f)
	if f.Level:IsShown() then
		local lv = UnitLevel("player")
		f.Level:SetText(lv)
		if lv and not ns.issecret(lv) and lv > 0 then
			local c = GetCreatureDifficultyColor and GetCreatureDifficultyColor(lv)
			if type(c) == "table" and c.r then
				f.Level:SetTextColor(c.r, c.g, c.b)
			else
				f.Level:SetTextColor(1, 0.82, 0)
			end
		end
	end
end

-- Group leader crown. The answer can be secret, so it's never tested then: the game shows or hides
-- the icon from it directly.
function UF.UpdateLeader(f)
	local icon = f.Leader
	if not f.leaderShown then
		icon:Hide()
		return
	end
	local isLeader = UnitIsGroupLeader(f.unit)
	if ns.issecret(isLeader) then
		icon:Show()
		icon:SetAlphaFromBoolean(isLeader, 1, 0)
	else
		icon:SetAlpha(1)
		icon:SetShown(isLeader and true or false)
	end
end

local MARKER_POINTS = { TOP = true, BOTTOM = true, LEFT = true, RIGHT = true, CENTER = true }
function UF.MarkerPoint(cfg)
	local where = cfg and MARKER_POINTS[cfg.markerAnchor] and cfg.markerAnchor or "TOP"
	return where, tonumber(cfg and cfg.markerX) or 0, tonumber(cfg and cfg.markerY) or 0
end

-- Raid target marker (only frames that build one, and only when switched on).
function UF.UpdateMarker(f)
	if not f.Marker then return end
	if f.markerShown then ns.UpdateMarker(f.Marker, f.unit) else f.Marker:Hide() end
end

local OOC_POINTS = {
	TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true,
	TOP = true, BOTTOM = true, LEFT = true, RIGHT = true, CENTER = true,
}
function UF.OOCIconPoint(cfg)
	local where = cfg and OOC_POINTS[cfg.oocIconAnchor] and cfg.oocIconAnchor or "TOPRIGHT"
	return where, tonumber(cfg and cfg.oocIconX) or 0, tonumber(cfg and cfg.oocIconY) or 0
end

-- Out-of-combat (Sap) indicator: enemy-only on target/focus/targettarget, own combat state on player/pet, always enemy on arena1-3.
function UF.UpdateOOC(f)
	if not f.OOCIcon then return end
	if not f.oocShown then f.OOCIcon:Hide() return end
	local enemyOnly = f.unit ~= "player" and f.unit ~= "pet" and not (f.unit and f.unit:match("^arena"))
	ns.UpdateOOCIcon(f.OOCIcon, f.unit, true, enemyOnly, false)
end

-- Unit portraits (player, target, focus, pet, party):
-- supports round/square shape, optional border, and 2D flat or 3D animated PlayerModel.
local PORTRAIT_GOLD   = { 0.84, 0.68, 0.30 }
local PORTRAIT_FLAT   = { 0.28, 0.26, 0.24 }
local PORTRAIT_ELITE  = { 1.00, 0.84, 0.24 }
local PORTRAIT_RARE   = { 0.82, 0.88, 0.96 }
local PORTRAIT_DEAD   = { 0.45, 0.45, 0.48 }

local function PortraitSupported(unit)
	if not unit then return false end
	return unit == "player" or unit == "target" or unit == "focus" or unit == "pet" or unit:match("^party%d+$") ~= nil
end

function UF.PortraitEnabled(unit, cfg)
	if not (cfg and PortraitSupported(unit)) then return false end
	return cfg.portrait == true
end

function UF.PortraitSide(unit, cfg)
	if cfg and (cfg.portraitSide == "LEFT" or cfg.portraitSide == "RIGHT") then
		return cfg.portraitSide
	end
	return unit == "target" and "RIGHT" or "LEFT"
end

function UF.PortraitWidth(f, cfg)
	if not (f and cfg and UF.PortraitEnabled(f.unit, cfg)) then return 0 end
	local h = (f.GetHeight and f:GetHeight()) or cfg.height or 30
	if ns.issecret(h) or type(h) ~= "number" or h <= 0 then h = cfg.height or 30 end
	local px = ns.Pixel and ns.Pixel(f) or 1
	if cfg.portraitShape ~= "round" then
		return h + px * 2
	end
	local psz = math.max(32, math.min(54, math.floor(h + 12)))
	return math.max(0, psz - 6)
end

local function EnsurePortrait(f)
	if f.PortraitFrame then return f.PortraitFrame end
	local pf = CreateFrame("Frame", nil, f)
	pf:SetFrameLevel((f.TextLayer and f.TextLayer:GetFrameLevel() or (f:GetFrameLevel() or 1)) + 2)
	local roundBg = pf:CreateTexture(nil, "BACKGROUND", nil, -6)
	roundBg:SetAllPoints()
	roundBg:SetTexture(ns.MEDIA.dot, "CLAMP", "CLAMP", "TRILINEAR")
	roundBg:SetVertexColor(0.08, 0.07, 0.10, 0.96)
	local sqBg = pf:CreateTexture(nil, "BACKGROUND", nil, -6)
	sqBg:SetAllPoints()
	sqBg:SetColorTexture(0.08, 0.07, 0.10, 0.96)
	sqBg:Hide()
	local tex = pf:CreateTexture(nil, "ARTWORK", nil, 1)
	tex:SetPoint("TOPLEFT", 3, -3)
	tex:SetPoint("BOTTOMRIGHT", -3, 3)
	local mask = pf:CreateMaskTexture()
	mask:SetTexture([[Interface\CharacterFrame\TempPortraitAlphaMask]], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(tex)
	tex:AddMaskTexture(mask)
	local gloss = pf:CreateTexture(nil, "ARTWORK", nil, 2)
	gloss:SetPoint("TOPLEFT", tex, "TOPLEFT")
	gloss:SetPoint("TOPRIGHT", tex, "TOPRIGHT")
	gloss:SetPoint("BOTTOMLEFT", tex, "LEFT")
	gloss:SetPoint("BOTTOMRIGHT", tex, "RIGHT")
	gloss:SetBlendMode("ADD")
	if gloss.SetGradient and CreateColor then
		gloss:SetColorTexture(1, 1, 1, 1)
		gloss:SetGradient("VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.16))
	else
		gloss:SetColorTexture(1, 1, 1, 0.08)
	end
	gloss:AddMaskTexture(mask)
	local ring = pf:CreateTexture(nil, "OVERLAY", nil, 4)
	ring:SetAllPoints()
	ring:SetTexture(ns.MEDIA.ringThin, "CLAMP", "CLAMP", "TRILINEAR")
	ring:SetVertexColor(PORTRAIT_GOLD[1], PORTRAIT_GOLD[2], PORTRAIT_GOLD[3], 1)
	local sqEdges = {}
	for i = 1, 4 do
		local e = pf:CreateTexture(nil, "OVERLAY", nil, 4)
		e:SetColorTexture(0, 0, 0, 1)
		e:Hide()
		sqEdges[i] = e
	end
	pf.roundBg, pf.sqBg, pf.tex, pf.mask, pf.gloss, pf.ring, pf.sqEdges = roundBg, sqBg, tex, mask, gloss, ring, sqEdges
	pf.masked = true
	f.PortraitFrame = pf
	return pf
end

local function ModelHas3D(m)
	if not m then return false end
	if m.GetModelFileID then
		local ok, fid = pcall(m.GetModelFileID, m)
		if ok and not ns.issecret(fid) and type(fid) == "number" and fid > 0 then return true end
	end
	if m.GetDisplayInfo then
		local ok, did = pcall(m.GetDisplayInfo, m)
		if ok and not ns.issecret(did) and type(did) == "number" and did > 0 then return true end
	end
	return false
end

local function FramePortraitModel(m)
	if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 1) end
	if m.SetPosition then pcall(m.SetPosition, m, 0, 0, 0) end
	if m.SetRotation then pcall(m.SetRotation, m, 0) end
	-- SetPortraitZoom(1) without SetCamera(0): SetCamera(0) points props/dummies without a portrait camera off-frame
	if m.SetPortraitZoom then pcall(m.SetPortraitZoom, m, 1) end
end

local function EnsurePortraitModel(pf)
	if pf.model then return pf.model end
	local ok, m = pcall(CreateFrame, "PlayerModel", nil, pf)
	if not (ok and m) then return nil end
	m:SetFrameLevel((pf:GetFrameLevel() or 1) + 1)
	-- Ring/square border stays on a tiny child overlay above the 3D viewport
	local ov = CreateFrame("Frame", nil, pf)
	ov:SetAllPoints()
	ov:SetFrameLevel((m:GetFrameLevel() or 1) + 1)
	pf.ring:SetParent(ov)
	for i = 1, 4 do pf.sqEdges[i]:SetParent(ov) end
	m:SetScript("OnModelLoaded", function(self)
		if pf.want3D and self:IsShown() and ModelHas3D(self) then
			FramePortraitModel(self)
			self:SetAlpha(1)
			pf.tex:Hide()
			pf.gloss:Hide()
		end
	end)
	pf.borderOverlay = ov
	pf.model = m
	return m
end

function UF.UpdatePortrait(f, force)
	local pf = f and f.PortraitFrame
	if not pf then return end
	local cfg = f.portraitCfg or (ns.db and ns.db.units and ns.db.units[f.unit])
	if not UF.PortraitEnabled(f.unit, cfg) then
		pf.want3D = false
		pf.lastModelUnit = nil
		pf.lastModelGUID = nil
		pf:Hide()
		if pf.model then pf.model:Hide() end
		return
	end
	pf:Show()
	local isRound = (cfg.portraitShape == "round")
	local showBorder = (cfg.portraitBorder ~= false)
	local want3D = (cfg.portraitStyle == "animated")
	pf.want3D = want3D
	local th = ns.Theme and ns.Theme() or nil
	local isCurvedTheme = th and th.borderStyle == "curved"
	local px = ns.Pixel and ns.Pixel(pf) or 1

	-- Only re-anchor texture & border edges when shape, border, or pixel scale actually changed
	if pf.lastRound ~= isRound or pf.lastBorder ~= showBorder or pf.lastPx ~= px then
		pf.lastRound, pf.lastBorder, pf.lastPx = isRound, showBorder, px
		local ins = (isRound and showBorder) and 3 or 0
		pf.tex:ClearAllPoints()
		pf.tex:SetPoint("TOPLEFT", ins, -ins)
		pf.tex:SetPoint("BOTTOMRIGHT", -ins, ins)
		pf.roundBg:SetShown(isRound)
		pf.sqBg:SetShown(not isRound)
		if isRound then
			if not pf.masked and pf.tex.AddMaskTexture then
				pf.tex:AddMaskTexture(pf.mask)
				pf.gloss:AddMaskTexture(pf.mask)
				pf.masked = true
			end
			pf.tex:SetTexCoord(0, 1, 0, 1)
		else
			if pf.masked and pf.tex.RemoveMaskTexture then
				pf.tex:RemoveMaskTexture(pf.mask)
				pf.gloss:RemoveMaskTexture(pf.mask)
				pf.masked = false
			end
			pf.tex:SetTexCoord(0.14, 0.86, 0.14, 0.86)
		end
		local e = pf.sqEdges
		local showSq = showBorder and not isRound
		for i = 1, 4 do e[i]:SetShown(showSq) end
		if showSq then
			e[1]:ClearAllPoints(); e[1]:SetPoint("BOTTOMLEFT", pf, "TOPLEFT", -px, 0); e[1]:SetPoint("BOTTOMRIGHT", pf, "TOPRIGHT", px, 0); e[1]:SetHeight(px)
			e[2]:ClearAllPoints(); e[2]:SetPoint("TOPLEFT", pf, "BOTTOMLEFT", -px, 0); e[2]:SetPoint("TOPRIGHT", pf, "BOTTOMRIGHT", px, 0); e[2]:SetHeight(px)
			e[3]:ClearAllPoints(); e[3]:SetPoint("TOPRIGHT", pf, "TOPLEFT", 0, 0); e[3]:SetPoint("BOTTOMRIGHT", pf, "BOTTOMLEFT", 0, 0); e[3]:SetWidth(px)
			e[4]:ClearAllPoints(); e[4]:SetPoint("TOPLEFT", pf, "TOPRIGHT", 0, 0); e[4]:SetPoint("BOTTOMLEFT", pf, "BOTTOMRIGHT", 0, 0); e[4]:SetWidth(px)
		end
	end

	-- Resolve border color (theme gold/black, elite/rare/dead overrides)
	local col = isCurvedTheme and PORTRAIT_GOLD or { 0, 0, 0 }
	local dead = UnitIsDeadOrGhost(f.unit)
	local isDead = (not ns.issecret(dead) and dead) and true or false
	if isDead then
		col = PORTRAIT_DEAD
	elseif f.unit == "target" or f.unit == "focus" then
		local c = UnitClassification(f.unit)
		if not ns.issecret(c) and c ~= nil then
			if c == "elite" or c == "worldboss" then col = PORTRAIT_ELITE
			elseif c == "rareelite" or c == "rare" then col = PORTRAIT_RARE end
		end
	end
	pf.ring:SetShown(showBorder and isRound)
	if showBorder and isRound then
		local rc = (not isCurvedTheme and not isDead and col[1] == 0) and PORTRAIT_FLAT or col
		pf.ring:SetVertexColor(rc[1], rc[2], rc[3], 1)
	elseif showBorder and not isRound then
		local e = pf.sqEdges
		for i = 1, 4 do e[i]:SetColorTexture(col[1], col[2], col[3], 1) end
	end

	local unit = f.preview and "player" or f.unit
	local connected = not UnitIsConnected or UnitIsConnected(unit)
	local vis = unit and UnitExists(unit) and (ns.issecret(connected) or connected) and (not UnitIsVisible or UnitIsVisible(unit))
	local ready3D = false
	if want3D and not ns.issecret(vis) and vis then
		local m = EnsurePortraitModel(pf)
		if m and m.SetUnit then
			local mIns = isRound and (showBorder and 5 or 3) or 0
			if pf.lastModelIns ~= mIns then
				pf.lastModelIns = mIns
				m:ClearAllPoints()
				m:SetPoint("TOPLEFT", mIns, -mIns)
				m:SetPoint("BOTTOMRIGHT", -mIns, mIns)
			end
			local guid = UnitGUID and UnitGUID(unit)
			local guidSecret = ns.issecret(guid)
			if guidSecret then guid = nil end
			-- When GUID is secret (Midnight PvP/combat), keep the loaded model on stable tokens (player/pet/party) instead of reloading GPU meshes on every event.
			local stableUnit = unit == "player" or unit == "pet" or (type(unit) == "string" and unit:find("^party%d+$") ~= nil)
			local sameUnit = (not force) and pf.lastModelUnit == unit and m:IsShown()
				and ((guid ~= nil and pf.lastModelGUID == guid) or (guidSecret and stableUnit))
			if sameUnit and ModelHas3D(m) then
				m:SetAlpha(1)
				ready3D = true
			else
				pf.lastModelUnit = unit
				pf.lastModelGUID = guid
				if m.ClearModel then pcall(m.ClearModel, m) end
				local ok = pcall(m.SetUnit, m, unit)
				if ok then
					FramePortraitModel(m)
					if ModelHas3D(m) then
						m:SetAlpha(1)
						m:Show()
						ready3D = true
					else
						-- Keep 2D visible unless/until OnModelLoaded confirms a real 3D model exists
						m:SetAlpha(0)
						m:Show()
					end
				else
					m:Hide()
				end
			end
		end
	elseif pf.model then
		pf.lastModelUnit = nil
		pf.lastModelGUID = nil
		pf.model:Hide()
	end
	if ready3D then
		pf.tex:Hide()
		pf.gloss:Hide()
	else
		if SetPortraitTexture and unit then
			pcall(SetPortraitTexture, pf.tex, unit)
		end
		if pf.tex.SetDesaturated then pf.tex:SetDesaturated(isDead) end
		pf.tex:Show()
		pf.gloss:SetShown(isCurvedTheme and true or false)
	end
end

-- Elite / boss star (target and focus): gold for elite and bosses, silver for rares.
local STAR_GOLD, STAR_SILVER = { 1.00, 0.82, 0.20 }, { 0.80, 0.84, 0.90 }
function UF.UpdateElite(f)
	local star = f.Elite
	if not star then return end
	local cfg = ns.db.units[f.unit]
	if not (cfg and cfg.eliteIcon) then star:Hide() return end
	local c = UnitClassification(f.unit)
	if ns.issecret(c) or c == nil then star:Hide() return end
	local color = (c == "elite" or c == "worldboss") and STAR_GOLD
		or (c == "rareelite" or c == "rare") and STAR_SILVER or nil
	if color then
		star:SetVertexColor(color[1], color[2], color[3], 1)
		star:Show()
	else
		star:Hide()
	end
end

-- Syncs a dispel tint / border container for a unit frame. On target/focus (dual = true),
-- friendly units only watch harmful dispellable debuffs (group 1) and attackable enemies only
-- watch helpful purgeable/stealable buffs (group 2), so friendly buffs or enemy debuffs never
-- trigger a false highlight.
function UF.UpdateDispel(f)
	local ucfg = ns.db.units and ns.db.units[f.unit]
	if not ucfg then return end
	local dual = (f.unit == "target" or f.unit == "focus")
	local enemy = false
	if dual and f.unit and UnitExists(f.unit) then
		local atk = UnitCanAttack("player", f.unit)
		if not ns.issecret(atk) then enemy = atk and true or false end
	end
	local function sync(container, on)
		if not container then return end
		if not on then
			ns.SetAuraUnit(container, nil)
			container:SetShown(false)
			return
		end
		if dual then
			ns.SetAuraGroupEnabled(container, 1, not enemy)
			ns.SetAuraGroupEnabled(container, 2, enemy)
		end
		ns.SetAuraUnit(container, f.unit)
		container:SetShown(true)
	end
	sync(f.DispelTint, ucfg.dispelColor and true or false)
	sync(f.DispelBorder, ucfg.dispelBorder and true or false)
	if f.DispelTint or f.DispelBorder then
		ns.SetDispelPreview(f, f.Health, ns.unlocked and "Magic" or nil, ucfg.dispelColor, ucfg.dispelBorder,
			ucfg.dispelAlpha, ucfg.dispelBorderThickness, ucfg.dispelGlow)
	end
end

function UF.UpdateAll(f)
	-- a raid button has no unit while its slot in the group is empty
	if f.preview or not f.unit or not UnitExists(f.unit) then return end
	UF.UpdateElite(f)
	UF.UpdateHealthColor(f)
	UF.UpdateHealth(f, true) -- full refresh (new target, focus, roster): snap, don't animate
	UF.UpdatePower(f, true)
	if f.DruidMana then UF.UpdateDruidMana(f, true) end
	UF.UpdateName(f)
	UF.UpdateLevel(f)
	UF.UpdateLeader(f)
	UF.UpdateMarker(f)
	UF.UpdateOOC(f)
	UF.UpdatePortrait(f)
	if f.PostUpdate then f:PostUpdate() end
	local uc = ns.db and ns.db.units and ns.db.units[f.unit]
	if uc then
		local a = uc.auras
		local on = (not a) or a.enabled ~= false
		if f.Auras then ns.SetAuraUnit(f.Auras, (on and (not a or a.showSmall ~= false)) and f.unit or nil) end
		if f.CCIcon then ns.SetAuraUnit(f.CCIcon, (on and (not a or a.ccIcon ~= false)) and f.unit or nil) end
		if f.Buffs then ns.SetAuraUnit(f.Buffs, (on and a and a.buffs) and f.unit or nil) end
	end
	UF.UpdateDispel(f)
	if f.Castbar and f.Castbar.unit then f.Castbar:ForceUpdate() end
end

local function SafeUpdateAll(f)
	-- target-of-target uses a compound unit token, which PvP matches refuse for addons
	if f.compound then
		local ok = pcall(UF.UpdateAll, f)
		if not ok then
			f.Name:SetText("")
			f.Level:SetText("")
			f.HealthText:SetText("")
		end
	else
		UF.UpdateAll(f)
	end
end
UF.SafeUpdateAll = SafeUpdateAll

local function OnEvent(f, event, unit)
	if f.preview then return end -- test mode: keep the stand-in values
	if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_ABSORB_AMOUNT_CHANGED"
		or event == "UNIT_HEAL_PREDICTION" or event == "UNIT_HEAL_ABSORB_AMOUNT_CHANGED" then -- (raid frames ask for these two)
		UF.UpdateHealth(f)
		if event == "UNIT_HEALTH" then
			local dead = UnitIsDeadOrGhost(f.unit)
			if ns.issecret(dead) or (dead and true or false) ~= f.wasDead then
				UF.UpdateHealthColor(f)
				UF.UpdateOOC(f)
				if not ns.issecret(dead) then UF.UpdatePortrait(f) end
			end
		end
	elseif event == "UNIT_POWER_FREQUENT" or event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" or event == "UPDATE_SHAPESHIFT_FORM" or event == "PLAYER_SPECIALIZATION_CHANGED" then
		local snap = event == "UNIT_DISPLAYPOWER" or event == "UPDATE_SHAPESHIFT_FORM" or event == "PLAYER_SPECIALIZATION_CHANGED"
		if snap and f.unit == "player" then UF.SyncPowerBar(f) end
		UF.UpdatePower(f, snap)
		if f.DruidMana then UF.UpdateDruidMana(f, snap) end
	elseif event == "UNIT_NAME_UPDATE" then
		UF.UpdateName(f)
	elseif event == "UNIT_LEVEL" then
		UF.UpdateLevel(f)
	elseif event == "RAID_TARGET_UPDATE" then
		UF.UpdateMarker(f)
	elseif event == "PARTY_LEADER_CHANGED" then
		UF.UpdateLeader(f)
	elseif event == "UNIT_CLASSIFICATION_CHANGED" then
		UF.UpdateElite(f)
		UF.UpdatePortrait(f)
	elseif event == "UNIT_PORTRAIT_UPDATE" then
		UF.UpdatePortrait(f, true)
	elseif event == "UNIT_CONNECTION" or event == "UNIT_FACTION" or event == "UNIT_FLAGS" then
		UF.UpdateHealthColor(f)
		UF.UpdateHealth(f)
		UF.UpdateOOC(f)
		if event == "UNIT_FACTION" then UF.UpdateDispel(f) end
	elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
		UF.UpdateOOC(f)
	else
		-- PLAYER_TARGET_CHANGED, PLAYER_FOCUS_CHANGED, UNIT_PET, GROUP_ROSTER_UPDATE, ...
		SafeUpdateAll(f)
	end
	if f.OnEventExtra then f:OnEventExtra(event, unit) end
end

local unitEvents = {
	"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_ABSORB_AMOUNT_CHANGED",
	"UNIT_POWER_FREQUENT", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
	"UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_CONNECTION", "UNIT_FACTION", "UNIT_FLAGS",
}

function UF.RegisterUnitEvents(f)
	local u = f.unit
	if f.compound then return end -- polled instead
	for _, e in ipairs(unitEvents) do
		f:RegisterUnitEvent(e, u)
	end
	f:RegisterEvent("PARTY_LEADER_CHANGED")
	f:RegisterEvent("RAID_TARGET_UPDATE")
	if u == "player" then
		f:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
		f:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
		f:RegisterEvent("PLAYER_REGEN_DISABLED")
		f:RegisterEvent("PLAYER_REGEN_ENABLED")
		f:RegisterUnitEvent("UNIT_HEAL_PREDICTION", u)
		f:RegisterUnitEvent("UNIT_HEAL_ABSORB_AMOUNT_CHANGED", u)
	end
	if u == "target" then f:RegisterEvent("PLAYER_TARGET_CHANGED") end
	if u == "focus" then f:RegisterEvent("PLAYER_FOCUS_CHANGED") end
	if u == "target" or u == "focus" then f:RegisterUnitEvent("UNIT_CLASSIFICATION_CHANGED", u) end
	if PortraitSupported(u) then f:RegisterUnitEvent("UNIT_PORTRAIT_UPDATE", u) end
	if u == "pet" then f:RegisterUnitEvent("UNIT_PET", "player") end
end

---------------------------------------------------------------------------
-- Frame construction
---------------------------------------------------------------------------
local function OnEnter(self)
	if not self.unit then return end
	GameTooltip_SetDefaultAnchor(GameTooltip, self)
	GameTooltip:SetUnit(self.unit)
	GameTooltip:Show()
end

local function OnLeave()
	GameTooltip:Hide()
end

-- Pinging a unit frame: Blizzard's ping code copies the unit's GUID and errors if it's a hidden
-- value, which leaves the ping cursor stuck until the next press. Asked from our (addon) frames
-- the GUID can be hidden, so a frame only offers itself as a ping target while it's readable;
-- otherwise the ping fails with Blizzard's normal "can't ping that" message.
local function PingGUID(self)
	local u = self.unit or self:GetAttribute("unit")
	if not u then return nil end
	local guid = UnitGUID(u)
	if issecretvalue and issecretvalue(guid) then return nil end
	return guid
end
local function PingIsPingable(self) return PingGUID(self) ~= nil end
local function PingTargetInfo(self) return { guid = PingGUID(self) } end

local LEADER_ATLAS = "UI-HUD-UnitFrame-Player-Group-LeaderIcon"
local LEADER_FILE = [[Interface\GroupFrame\UI-Group-LeaderIcon]]

UF.BUTTON_TEMPLATE = "SecureUnitButtonTemplate, PingableUnitFrameTemplate"

function UF.CreateFrame(unit, name, noUnitWatch)
	local f = CreateFrame("Button", name, UIParent, UF.BUTTON_TEMPLATE)
	UF.Dress(f, unit)
	if not noUnitWatch then RegisterUnitWatch(f) end
	return f
end

-- Everything a unit button has, on a button that already exists. The raid frames' buttons are made
-- by the game's group header, which also gives each one its unit (so unit is nil here for those).
function UF.Dress(f, unit)
	f.GetIsPingable = PingIsPingable
	f.GetTargetInfo = PingTargetInfo
	f.unit = unit
	f.compound = unit ~= nil and unit:match("%wtarget$") ~= nil
	if unit then f:SetAttribute("unit", unit) end
	f:SetAttribute("*type1", "target")
	f:SetAttribute("*type2", "togglemenu")
	f:RegisterForClicks("AnyUp")
	f:SetFrameStrata("LOW")
	if f.SetRolesets then f:SetRolesets("unitFrames") end
	ns.CreateBackdrop(f)

	local health = ns.CreateBar(f)
	health:SetClipsChildren(true)
	f.Health = health

	ns.CreateHealthLayers(f, health)

	local power = ns.CreateBar(f)
	local pbg = power:CreateTexture(nil, "BACKGROUND")
	pbg:SetAllPoints()
	pbg:SetColorTexture(0.1, 0.1, 0.1, 0.25)
	f.Power = power
	f.PowerBG = pbg
	local sep = f:CreateTexture(nil, "BORDER")
	sep:SetColorTexture(0, 0, 0, 1)
	f.PowerSeparator = sep

	-- text sits on its own layer above the bars
	local textLayer = CreateFrame("Frame", nil, f)
	textLayer:SetAllPoints()
	textLayer:SetFrameLevel(health:GetFrameLevel() + 3)
	f.TextLayer = textLayer
	f.Name = ns.CreateText(textLayer, 12, "LEFT")
	f.HealthText = ns.CreateText(textLayer, 12, "RIGHT")
	f.Level = ns.CreateText(textLayer, 12, "LEFT")
	f.Leader = textLayer:CreateTexture(nil, "OVERLAY", nil, 7)
	if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(LEADER_ATLAS) then
		f.Leader:SetAtlas(LEADER_ATLAS)
	else
		f.Leader:SetTexture(LEADER_FILE)
	end
	f.Leader:SetSize(14, 14)
	f.Leader:Hide()

	f:SetScript("OnEnter", OnEnter)
	f:SetScript("OnLeave", OnLeave)
	f:SetScript("OnEvent", ns.Timed("Unit frames", OnEvent))
	f:HookScript("OnShow", SafeUpdateAll)

	if f.compound then
		f.elapsed = 0
		f:SetScript("OnUpdate", function(self, elapsed)
			self.elapsed = self.elapsed + elapsed
			if self.elapsed > 0.2 then
				self.elapsed = 0
				SafeUpdateAll(self)
			end
		end)
	end

	if unit then UF.RegisterUnitEvents(f) end
	return f
end

-- Applies size, bar layout and text placement. cfg fields: width, height, showPower,
-- powerHeight, showName, nameAbove, healthText.
function UF.Layout(f, cfg)
	local px = ns.Pixel(f)
	local w, h = cfg.width, cfg.height
	local showPower = UF.ShouldShowPower(f, cfg)
	local ph = showPower and cfg.powerHeight or 0
	f:SetSize(w, h + (showPower and (ph + px) or 0))
	f.smooth = true
	f.healthTextMode = cfg.healthText or "none"
	f.healthPrecision = cfg.healthPrecision or "short"
	ns.UpdateBackdrop(f)

	f.Health:ClearAllPoints()
	f.Health:SetPoint("TOPLEFT")
	f.Health:SetPoint("TOPRIGHT")
	f.Health:SetHeight(h)
	ns.LayoutHealthLayers(f, w, h)
	-- shields can be turned off per frame (hiding the bars keeps Blizzard's values flowing harmlessly)
	local shields = cfg.shields ~= false
	f.Absorb:SetShown(shields)
	f.OverAbsorb:SetShown(shields)
	if f.SUIHealPredict then
		f.HealPredict:SetSize(w, h)
		f.HealPredict:SetStatusBarColor(HEAL_COLOR[1], HEAL_COLOR[2], HEAL_COLOR[3], HEAL_COLOR[4])
		f.HealAbsorb:SetSize(w, h)
		f.HealAbsorb:SetStatusBarColor(HEAL_ABSORB_COLOR[1], HEAL_ABSORB_COLOR[2], HEAL_ABSORB_COLOR[3], HEAL_ABSORB_COLOR[4])
	end

	f.Power:SetShown(showPower)
	f.PowerSeparator:SetShown(showPower)
	if showPower then
		f.PowerSeparator:ClearAllPoints()
		f.PowerSeparator:SetPoint("TOPLEFT", f.Health, "BOTTOMLEFT")
		f.PowerSeparator:SetPoint("TOPRIGHT", f.Health, "BOTTOMRIGHT")
		f.PowerSeparator:SetHeight(px)
		f.Power:ClearAllPoints()
		f.Power:SetPoint("BOTTOMLEFT")
		f.Power:SetPoint("BOTTOMRIGHT")
		f.Power:SetHeight(ph)
	end

	f.nameStyle = cfg.nameStyle
	f.nameFormat = cfg.nameFormat
	f.nameMaxChars = cfg.nameMaxChars
	f.leaderShown = cfg.leaderIcon
	f.Leader:ClearAllPoints()
	f.Leader:SetPoint("CENTER", f, "TOPRIGHT", -8, 0)
	ns.ApplyText(f.Name, cfg.nameStyle)
	ns.ApplyText(f.HealthText, cfg.healthStyle)

	-- the level sits at the left of the bar; a name on the bar starts after it
	f.showLevel = cfg.showLevel == true
	f.showLevelNPCOnly = cfg.showLevelNPCOnly == true
	f.nameAbove = cfg.nameAbove == true
	local showLevel = UF.ShouldShowLevel(f)
	f.levelActive = showLevel
	ns.ApplyText(f.Level, cfg.nameStyle)
	f.Level:SetShown(showLevel)
	if not showLevel then f.Level:SetText("") end
	f.Level:ClearAllPoints()
	f.Level:SetPoint("LEFT", f.Health, "LEFT", 4, 0)

	f.Name:SetShown(cfg.showName ~= false)
	f.Name:ClearAllPoints()
	if cfg.nameAbove then
		f.Name:SetJustifyH("CENTER")
		f.Name:SetPoint("BOTTOM", f, "TOP", 0, 3)
		f.Name:SetWidth(w + 40)
	else
		f.Name:SetJustifyH("LEFT")
		if showLevel then
			f.Name:SetPoint("LEFT", f.Level, "RIGHT", 4, 0)
		else
			f.Name:SetPoint("LEFT", f.Health, "LEFT", 4, 0)
		end
		f.Name:SetPoint("RIGHT", f.Health, "RIGHT", -44, 0)
	end

	f.HealthText:SetShown(f.healthTextMode ~= "none")
	f.HealthText:ClearAllPoints()
	f.HealthText:SetPoint("RIGHT", f.Health, "RIGHT", -4, 0)

	if f.Elite then
		local es = cfg.eliteSize or 16
		f.Elite:SetSize(es, es)
		f.Elite:ClearAllPoints()
		f.Elite:SetPoint("CENTER", f, cfg.eliteCorner or "TOPLEFT", 0, 0) -- centered on the chosen corner
		if f.preview == nil and UnitExists(f.unit) then UF.UpdateElite(f) end
	end
	f.portraitCfg = cfg
	if UF.PortraitEnabled(f.unit, cfg) then
		local pf = EnsurePortrait(f)
		local totalH = h + (showPower and (ph + px) or 0)
		local isRound = (cfg.portraitShape == "round")
		local side = UF.PortraitSide(f.unit, cfg)
		pf:ClearAllPoints()
		if isRound then
			local psz = math.max(32, math.min(54, math.floor(totalH + 12)))
			pf:SetSize(psz, psz)
			if side == "RIGHT" then
				pf:SetPoint("LEFT", f, "RIGHT", -6, 0)
			else
				pf:SetPoint("RIGHT", f, "LEFT", 6, 0)
			end
		else
			-- Square portrait matches exact unit frame bar height (TOP to BOTTOM flush, outer border matches frame border)
			local gap = (cfg.portraitBorder ~= false) and (px * 2) or px
			pf:SetWidth(totalH)
			if side == "RIGHT" then
				pf:SetPoint("TOPLEFT", f, "TOPRIGHT", gap, 0)
				pf:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", gap, 0)
			else
				pf:SetPoint("TOPRIGHT", f, "TOPLEFT", -gap, 0)
				pf:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", -gap, 0)
			end
		end
		UF.UpdatePortrait(f)
	elseif f.PortraitFrame then
		f.PortraitFrame.want3D = false
		f.PortraitFrame:Hide()
		if f.PortraitFrame.model then f.PortraitFrame.model:Hide() end
	end
end

-- Party and arena frames keep their name in the top left corner, above the power split.
function UF.PlaceNameTopLeft(f)
	f.Name:ClearAllPoints()
	if f.Level:IsShown() then
		f.Level:ClearAllPoints()
		f.Level:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -3)
		f.Name:SetPoint("LEFT", f.Level, "RIGHT", 4, 0)
	else
		f.Name:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -3)
	end
	f.Name:SetPoint("RIGHT", f, "RIGHT", -40, 0)
end

---------------------------------------------------------------------------
-- Castbars attached to or floating near unit frames
---------------------------------------------------------------------------
function UF.LayoutCastbar(f, ccfg, key, label, forceDetached)
	local bar = f.Castbar
	if not bar then
		bar = ns.CreateCastbar(UIParent, nil)
		f.Castbar = bar
		bar.previewLabel = label
		ns:RegisterMover(key, bar, label,
			function() return ccfg.point end,
			function(p) ccfg.point = p end)
	end
	local m = ns.movers[key]
	m.getPoint = function() return ccfg.point end
	m.setPoint = function(p) ccfg.point = p end

	bar:SetScale(ns.db.scale)
	if ccfg.attached and not forceDetached then
		bar:SetParent(f)
		bar:ClearAllPoints()
		local gap = ns.Pixel(f) * 2
		bar:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -gap)
		bar:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -gap)
		bar:SetHeight(ccfg.height)
		bar:SetScale(1)
		bar.SUIActive = false -- not separately movable
	else
		bar:SetParent(UIParent)
		bar:SetSize(ccfg.width, ccfg.height)
		ns:ApplyPoint(bar, ccfg.point)
		bar.SUIActive = true
	end
	bar:SetFrameStrata("MEDIUM")
	bar:ApplyConfig(ccfg)
end

---------------------------------------------------------------------------
-- Module
---------------------------------------------------------------------------
local blizzardFrames = {
	player = "PlayerFrame", target = "TargetFrame", focus = "FocusFrame",
	pet = "PetFrame", targettarget = "TargetFrameToT",
}

local function BuildAuras(f, acfg, ucfg)
	if f.Auras then return end
	local F = ns.AuraFilters
	f.Auras = ns.CreateAuraContainer(f, {
		{ filter = F.cc, max = 2 },
		{ filter = F.bigDefensive, max = 2 },
		{ filter = F.externalDefensive, max = 2 },
		{ filter = UF.DebuffFilter(acfg), max = acfg.max },
	}, { size = acfg.size, spacing = 3, anchor = "BOTTOMLEFT", growthX = "RIGHT", growthY = "UP", maxWidth = (acfg.size + 3) * 10 })
	f.Auras:SetFrameLevel(f.TextLayer:GetFrameLevel() + 2)
	-- one big crowd-control icon beside the frame (fear, stun, poly...), with its timer
	-- (size is fixed when the icon is built, so changing it needs a reload)
	local frameH = ucfg.height + (ucfg.showPower and ucfg.powerHeight or 0)
	local size = (acfg.ccIconSize and acfg.ccIconSize > 0) and acfg.ccIconSize or frameH
	f.CCIcon = ns.CreateAuraContainer(f, { { filter = F.cc, max = 1 } }, {
		size = size, spacing = 0, anchor = "TOPLEFT", growthX = "RIGHT", growthY = "DOWN", maxWidth = size,
	})
	f.CCIcon:SetFrameLevel(f.TextLayer:GetFrameLevel() + 2)
	-- buffs on the unit (an option), in a row of their own
	local bs = acfg.buffSize or 20
	f.Buffs = ns.CreateAuraContainer(f, { { filter = UF.BuffFilter(acfg), max = acfg.buffMax or 8 } }, {
		size = bs, spacing = 3, anchor = "BOTTOMLEFT", growthX = "RIGHT", growthY = "UP", maxWidth = (bs + 3) * 10,
	})
	f.Buffs:SetFrameLevel(f.TextLayer:GetFrameLevel() + 2)
end

function UF.DebuffFilter(a)
	return (a and a.debuffFilter == "all") and ns.AuraFilters.anyDebuff or ns.AuraFilters.mine
end

-- Which buffs the buff row shows: the ones you cast on the unit, or everyone's. Big defensives
-- already have an icon in the small aura row, so they're left out while that row is shown.
function UF.BuffFilter(a)
	local filter = a.buffFilter == "mine" and "HELPFUL|PLAYER" or "HELPFUL"
	if a.showSmall ~= false then filter = filter .. "|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE" end
	return filter
end

-- Is the buff row below the frame? Your choice, or (AUTO) the other side of the frame from the
-- small aura row.
function UF.BuffsBelow(a)
	if a.buffPosition == "BELOW" then return true end
	if a.buffPosition == "ABOVE" then return false end
	return a.position == "ABOVE"
end

local function LayoutBuffs(f, cfg)
	local buffs = f.Buffs
	if not buffs then return end
	local a = cfg.auras
	local dx, dy = tonumber(a.buffX) or 0, tonumber(a.buffY) or 0
	buffs:ClearAllPoints()
	if UF.BuffsBelow(a) then
		local cb = cfg.castbar
		local under = (cb and cb.enabled and cb.attached and f.Castbar) or f
		ns.SetAuraGrowth(buffs, "TOPLEFT", "RIGHT", "DOWN")
		buffs:SetPoint("TOPLEFT", under, "BOTTOMLEFT", dx, -4 + dy)
	else
		local y = (cfg.showName ~= false and cfg.nameAbove) and (cfg.nameStyle.size + 6) or 4
		ns.SetAuraGrowth(buffs, "BOTTOMLEFT", "RIGHT", "UP")
		buffs:SetPoint("BOTTOMLEFT", f, "TOPLEFT", dx, y + dy)
	end
	ns.SetAuraGroupFilter(buffs, 1, UF.BuffFilter(a))
	ns.SetAuraGroupMax(buffs, 1, a.buffMax or 8)
	buffs:SetShown(a.enabled and a.buffs and true or false)
end

local function LayoutCCIcon(f, cfg)
	local icon = f.CCIcon
	if not icon then return end
	local a = cfg.auras
	local ccSide = a.ccIconSide == "LEFT" and "LEFT" or "RIGHT"
	local pad = (UF.PortraitSide(f.unit, cfg) == ccSide) and UF.PortraitWidth(f, cfg) or 0
	icon:ClearAllPoints()
	if ccSide == "LEFT" then
		ns.SetAuraGrowth(icon, "TOPRIGHT", "LEFT", "DOWN")
		icon:SetPoint("TOPRIGHT", f, "TOPLEFT", -(3 + pad), 0)
	else
		ns.SetAuraGrowth(icon, "TOPLEFT", "RIGHT", "DOWN")
		icon:SetPoint("TOPLEFT", f, "TOPRIGHT", 3 + pad, 0)
	end
	icon:SetShown(a.enabled and a.ccIcon)
end

function UF:Init()
	for _, unit in ipairs(UF.unitOrder) do
		local cfg = ns.db.units[unit]
		if cfg.enabled then
			ns.KillBlizzard(blizzardFrames[unit])
			local f = UF.CreateFrame(unit, "StinkieUI_" .. unit)
			local mk = f.TextLayer:CreateTexture(nil, "OVERLAY", nil, 7)
			mk:SetTexture(ns.MARKER_TEXTURE)
			mk:Hide()
			f.Marker = mk
			f.OOCIcon = ns.CreateOOCIcon(f.TextLayer, cfg.oocIconSize or 20)
			if unit == "target" or unit == "focus" then
				f.Elite = f.TextLayer:CreateTexture(nil, "OVERLAY", nil, 7)
				f.Elite:SetTexture(ns.MEDIA.star, "CLAMP", "CLAMP", "TRILINEAR")
				f.Elite:Hide()
			end
			UF.frames[unit] = f
			ns:RegisterMover(unit, f, unitLabels[unit],
				function() return ns.db.units[unit].point end,
				function(p) ns.db.units[unit].point = p end)

			if cfg.auras and cfg.auras.enabled then
				BuildAuras(f, cfg.auras, cfg)
			end
			if unit == "player" or unit == "target" or unit == "focus" then
				local helpful = (unit == "target" or unit == "focus")
				local totalH = cfg.height + ((cfg.showPower and cfg.powerHeight > 0) and (cfg.powerHeight + ns.Pixel(f)) or 0)
				f.DispelTint = ns.CreateDispelTint(f, f.Health, cfg.width, cfg.height, cfg.dispelAlpha, helpful)
				f.DispelBorder = ns.CreateDispelBorder(f, f, cfg.width, totalH, helpful, cfg.dispelBorderThickness, cfg.dispelGlow)
			end
			if unit == "player" then
				local health = f.Health
				local heal = ns.CreateBar(health)
				heal:SetPoint("TOPLEFT", health:GetStatusBarTexture(), "TOPRIGHT")
				heal:SetPoint("BOTTOMLEFT", health:GetStatusBarTexture(), "BOTTOMRIGHT")
				f.HealPredict = heal
				f.Absorb:ClearAllPoints()
				f.Absorb:SetPoint("TOPLEFT", heal:GetStatusBarTexture(), "TOPRIGHT")
				f.Absorb:SetPoint("BOTTOMLEFT", heal:GetStatusBarTexture(), "BOTTOMRIGHT")
				local eaten = ns.CreateBar(health)
				eaten:SetReverseFill(true)
				eaten:SetPoint("TOPRIGHT", health:GetStatusBarTexture(), "TOPRIGHT")
				eaten:SetPoint("BOTTOMRIGHT", health:GetStatusBarTexture(), "BOTTOMRIGHT")
				eaten:SetFrameLevel(health:GetFrameLevel() + 1)
				f.HealAbsorb = eaten
				f.SUIHealPredict = true

				local dm = ns.CreateBar(f)
				ns.CreateBackdrop(dm)
				dm:Hide()
				f.DruidMana = dm
			end

			if cfg.castbar and cfg.castbar.enabled then
				ns:HideBlizzardCastbar(unit)
				UF.LayoutCastbar(f, cfg.castbar, unit .. "Castbar", unitLabels[unit] .. " Castbar")
				f.Castbar:SetUnit(unit)
			end
		end
	end
	-- player castbar can be used without the custom player frame
	local pc = ns.db.units.player
	if not pc.enabled and pc.castbar.enabled then
		ns:HideBlizzardCastbar("player")
		local holder = CreateFrame("Frame", nil, UIParent)
		holder:SetSize(1, 1)
		holder:SetPoint("CENTER")
		holder.unit = "player"
		UF.LayoutCastbar(holder, pc.castbar, "playerCastbar", "Player Castbar", true)
		holder.Castbar:SetUnit("player")
		UF.frames.playerCastbarOnly = holder
	end
	UF:Refresh()
	table.insert(ns.lockCallbacks, UF.Preview)
end

local PREVIEW_MARKERS = { player = 1, target = 8, targettarget = 2, focus = 6, pet = 4 }

function UF:Refresh()
	for _, unit in ipairs(UF.unitOrder) do
		local f = UF.frames[unit]
		local cfg = ns.db.units[unit]
		if f then
			f:SetScale(ns.db.scale)
			UF.Layout(f, cfg)
			ns:ApplyPoint(f, cfg.point)
			if f.Marker then
				f.markerShown = cfg.marker and true or false
				local ms = tonumber(cfg.markerSize) or 18
				f.Marker:SetSize(ms, ms)
				local mp, mx, my = UF.MarkerPoint(cfg)
				f.Marker:ClearAllPoints()
				f.Marker:SetPoint("CENTER", f, mp, mx, my)
				if ns.unlocked then
					if f.markerShown then
						SetRaidTargetIconTexture(f.Marker, PREVIEW_MARKERS[unit] or 8)
						f.Marker:Show()
					else
						f.Marker:Hide()
					end
				elseif not f.markerShown then
					f.Marker:Hide()
				end
			end
			if f.OOCIcon then
				f.oocShown = cfg.oocIcon and true or false
				local osz = tonumber(cfg.oocIconSize) or 20
				f.OOCIcon:SetSize(osz, osz)
				local op, ox, oy = UF.OOCIconPoint(cfg)
				f.OOCIcon:ClearAllPoints()
				f.OOCIcon:SetPoint("CENTER", f, op, ox, oy)
				ns.UpdateBackdrop(f.OOCIcon)
				if ns.unlocked then
					f.OOCIcon:SetAlpha(1)
					f.OOCIcon:SetShown(f.oocShown)
				elseif not f.oocShown then
					f.OOCIcon:Hide()
				end
			end
			if f.DispelTint or f.DispelBorder then
				local totalH = cfg.height + (UF.ShouldShowPower(f, cfg) and (cfg.powerHeight + ns.Pixel(f)) or 0)
				ns.StyleDispel(f.DispelTint, nil, cfg.width, cfg.height, cfg.dispelAlpha, cfg.dispelBorderThickness, cfg.dispelGlow)
				ns.StyleDispel(nil, f.DispelBorder, cfg.width, totalH, cfg.dispelAlpha, cfg.dispelBorderThickness, cfg.dispelGlow)
			end
			UF.UpdateDispel(f)
			if f.DruidMana then
				local px = ns.Pixel(f)
				local dm = f.DruidMana
				dm:ClearAllPoints()
				dm:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -px * 2)
				dm:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -px * 2)
				dm:SetHeight(cfg.druidManaHeight or 5)
				ns.UpdateBackdrop(dm)
				UF.UpdateDruidMana(f, true)
			end
			if cfg.auras and cfg.auras.enabled and not f.Auras then
				BuildAuras(f, cfg.auras, cfg)
			end
			if f.Auras then
				local a = cfg.auras
				local dx, dy = tonumber(a.debuffX) or 0, tonumber(a.debuffY) or 0
				f.Auras:ClearAllPoints()
				if a.position == "ABOVE" then
					local y = (cfg.showName ~= false and cfg.nameAbove) and (cfg.nameStyle.size + 6) or 4
					ns.SetAuraGrowth(f.Auras, "BOTTOMLEFT", "RIGHT", "UP")
					f.Auras:SetPoint("BOTTOMLEFT", f, "TOPLEFT", dx, y + dy)
				else
					-- below the attached castbar when there is one, otherwise below the frame
					local cb = cfg.castbar
					local under = (cb and cb.enabled and cb.attached and f.Castbar) or f
					ns.SetAuraGrowth(f.Auras, "TOPLEFT", "RIGHT", "DOWN")
					f.Auras:SetPoint("TOPLEFT", under, "BOTTOMLEFT", dx, -4 + dy)
				end
				f.Auras:SetShown(a.enabled and a.showSmall ~= false)
				ns.SetAuraGroupFilter(f.Auras, 4, UF.DebuffFilter(a))
				ns.SetAuraGroupEnabled(f.Auras, 4, a.debuffs ~= false)
				ns.SetAuraGroupMax(f.Auras, 4, a.max)
				LayoutCCIcon(f, cfg)
				LayoutBuffs(f, cfg)
			end
			if f.Castbar then
				UF.LayoutCastbar(f, cfg.castbar, unit .. "Castbar", unitLabels[unit] .. " Castbar")
			end
			SafeUpdateAll(f)
		end
	end
	local holder = UF.frames.playerCastbarOnly
	if holder then
		UF.LayoutCastbar(holder, ns.db.units.player.castbar, "playerCastbar", "Player Castbar", true)
	end
end

-- Show placeholder castbars and raid icons while unlocked so they can be positioned.
function UF.Preview(unlocked)
	local function each(bar)
		if not bar then return end
		if unlocked then
			bar.preview = true
			bar:SetMinMaxValues(0, 1)
			bar:SetValue(0.6)
			bar.Text:SetText(bar.previewLabel or "")
			bar.Time:SetText("")
			bar:Show()
		elseif bar.preview then
			bar.preview = nil
			bar:Hide()
			bar:ForceUpdate()
		end
	end
	for unit, f in pairs(UF.frames) do
		each(f.Castbar)
		UF.UpdateDispel(f)
		if f.Marker then
			if unlocked and f.markerShown then
				SetRaidTargetIconTexture(f.Marker, PREVIEW_MARKERS[unit] or 8)
				f.Marker:Show()
			else
				UF.UpdateMarker(f)
			end
		end
		if f.OOCIcon then
			if unlocked and f.oocShown then
				f.OOCIcon:SetAlpha(1)
				f.OOCIcon:Show()
			else
				UF.UpdateOOC(f)
			end
		end
	end
end

ns:RegisterModule("UnitFrames", UF)
