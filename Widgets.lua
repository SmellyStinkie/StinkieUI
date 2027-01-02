-- StinkieUI: shared flat widgets (bars, 1px borders, text) and color helpers.
local _, ns = ...

local issecret = ns.issecret

-- One physical pixel in a region's coordinate space.
function ns.Pixel(region)
	return PixelUtil.ConvertPixelsToUIForRegion(1, region)
end

-- Theme-aware backdrop: 1px flat edges in Stinkie Flat, or curved metallic borders in WoW Plus.
-- flatOnly = true forces crisp 1px edges (used for small icons and secret-sized rows like Damage Meter entries).
function ns.CreateBackdrop(frame, alpha, flatOnly)
	if frame.SUIBorder then return frame.SUIBorder end
	local th = ns.Theme and ns.Theme() or nil
	local holder = { flatOnly = flatOnly and true or false }
	local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
	bg:SetAllPoints()
	local c = ns.db.colors.background
	bg:SetColorTexture(c[1], c[2], c[3], alpha or c[4])
	holder.bg = bg
	holder.hasBg = (alpha or c[4] or 0) > 0

	local edges = {}
	for i = 1, 4 do
		local t = frame:CreateTexture(nil, "BORDER", nil, 7)
		if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
		if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
		t:SetColorTexture(0, 0, 0, 1)
		edges[i] = t
	end
	holder.edges = edges

	local fw = frame.GetWidth and frame:GetWidth() or 0
	local fh = frame.GetHeight and frame:GetHeight() or 0
	local secretSize = issecret(fw) or issecret(fh)
	if not flatOnly and not secretSize and th and th.edgeFile and th.borderStyle == "curved" then
		local ok, bd = pcall(CreateFrame, "Frame", nil, frame, "BackdropTemplate")
		if ok and bd and bd.SetBackdrop then
			bd:SetFrameLevel((frame:GetFrameLevel() or 1) + 1)
			-- Guard Blizzard's BackdropTemplate OnSizeChanged against Midnight secret dimensions
			local origOnSize = bd.GetScript and bd:GetScript("OnSizeChanged")
			if origOnSize then
				bd:SetScript("OnSizeChanged", function(self, w, h)
					if issecret(w) or issecret(h) then return end
					local okSz = pcall(origOnSize, self, w, h)
					if not okSz then self:Hide() end
				end)
			end
			holder.backdrop = bd
		end
	end
	if not flatOnly and th and th.borderStyle == "curved" and holder.hasBg then
		local gloss = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
		gloss:SetPoint("TOPLEFT"); gloss:SetPoint("TOPRIGHT")
		gloss:SetPoint("BOTTOMLEFT", frame, "LEFT", 0, 0)
		gloss:SetPoint("BOTTOMRIGHT", frame, "RIGHT", 0, 0)
		if gloss.SetGradient and CreateColor then
			gloss:SetColorTexture(1, 1, 1, 1)
			gloss:SetGradient("VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 0.96, 0.85, 0.08))
		else
			gloss:SetColorTexture(1, 0.96, 0.85, 0.04)
		end
		holder.gloss = gloss
	end

	frame.SUIBorder = holder
	ns.UpdateBackdrop(frame)
	return holder
end

function ns.UpdateBackdrop(frame, thickness)
	local holder = frame.SUIBorder
	if not holder then return end
	local t = (thickness == nil) and 1 or thickness
	local px = ns.Pixel(frame) * t
	local e = holder.edges
	if t <= 0 then
		for i = 1, 4 do e[i]:Hide() end
		if holder.backdrop then holder.backdrop:Hide() end
		return
	end
	local th = ns.Theme and ns.Theme() or nil
	local fw = frame.GetWidth and frame:GetWidth() or 0
	local fh = frame.GetHeight and frame:GetHeight() or 0
	local secretSize = issecret(fw) or issecret(fh)
	local useEdgeFile = (not holder.flatOnly) and (not secretSize) and holder.backdrop and th and th.edgeFile and th.borderStyle == "curved"
	if useEdgeFile and not ((fw > 0 and fw < 28) or (fh > 0 and fh < 24)) then
		for i = 1, 4 do e[i]:Hide() end
		local minDim = math.min((fw > 0) and fw or 120, (fh > 0) and fh or 40)
		local es = math.min(th.edgeSize or 14, math.max(8, math.floor(minDim * 0.45)))
		local pad = math.max(2, math.floor(es * 0.25))
		local bd = holder.backdrop
		bd:ClearAllPoints()
		bd:SetPoint("TOPLEFT", frame, "TOPLEFT", -pad, pad)
		bd:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", pad, -pad)
		local okBd = true
		if holder.edgeSize ~= es or holder.edgeFile ~= th.edgeFile then
			holder.edgeSize = es
			holder.edgeFile = th.edgeFile
			okBd = pcall(bd.SetBackdrop, bd, { edgeFile = th.edgeFile, edgeSize = es })
		end
		if okBd then
			local bc = holder.customColor or th.borderColor or { 0.82, 0.66, 0.30, 0.98 }
			if bd.SetBackdropBorderColor then
				pcall(bd.SetBackdropBorderColor, bd, bc[1], bc[2], bc[3], bc[4] or 1)
			end
			bd:Show()
			return
		end
	end
	if holder.backdrop then holder.backdrop:Hide() end
	for i = 1, 4 do e[i]:Show() end
	e[1]:ClearAllPoints() -- top
	e[1]:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", -px, 0)
	e[1]:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", px, 0)
	e[1]:SetHeight(px)
	e[2]:ClearAllPoints() -- bottom
	e[2]:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", -px, 0)
	e[2]:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", px, 0)
	e[2]:SetHeight(px)
	e[3]:ClearAllPoints() -- left
	e[3]:SetPoint("TOPRIGHT", frame, "TOPLEFT", 0, 0)
	e[3]:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 0, 0)
	e[3]:SetWidth(px)
	e[4]:ClearAllPoints() -- right
	e[4]:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, 0)
	e[4]:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 0, 0)
	e[4]:SetWidth(px)
	if th and th.borderStyle ~= "flat" and not holder.customColor then
		local bc = th.borderColor or { 0.82, 0.66, 0.30, 0.98 }
		for i = 1, 4 do e[i]:SetColorTexture(bc[1], bc[2], bc[3], bc[4] or 1) end
	end
end

function ns.SetBorderColor(frame, r, g, b, a)
	local holder = frame.SUIBorder
	if not holder then return end
	local th = ns.Theme and ns.Theme() or nil
	local isDefaultReset = (not issecret(r) and not issecret(g) and not issecret(b) and r == 0 and g == 0 and b == 0)
	local alpha = a or 1
	if th and th.borderStyle ~= "flat" and isDefaultReset then
		holder.customColor = nil
		local bc = th.borderColor or { 0.82, 0.66, 0.30, 0.98 }
		r, g, b, alpha = bc[1], bc[2], bc[3], bc[4] or 1
	else
		local cc = holder.customColor
		if cc then
			cc[1], cc[2], cc[3], cc[4] = r, g, b, alpha
		else
			holder.customColor = { r, g, b, alpha }
		end
	end
	if not (issecret(r) or issecret(g) or issecret(b) or issecret(alpha)) then
		if holder._cr == r and holder._cg == g and holder._cb == b and holder._ca == alpha then return end
		holder._cr, holder._cg, holder._cb, holder._ca = r, g, b, alpha
	else
		holder._cr = nil
	end
	for i = 1, 4 do holder.edges[i]:SetColorTexture(r, g, b, alpha) end
	if holder.backdrop and holder.backdrop.SetBackdropBorderColor then
		pcall(holder.backdrop.SetBackdropBorderColor, holder.backdrop, r, g, b, alpha)
	end
end

function ns.CreateBar(parent)
	local bar = CreateFrame("StatusBar", nil, parent)
	local tex = (ns.GetBarTexture and ns.GetBarTexture()) or ns.TEXTURE
	bar:SetStatusBarTexture(tex)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	local th = ns.Theme and ns.Theme() or nil
	if th and th.barGloss then
		local gloss = bar:CreateTexture(nil, "ARTWORK", nil, 2)
		gloss:SetPoint("TOPLEFT"); gloss:SetPoint("TOPRIGHT")
		gloss:SetPoint("BOTTOMLEFT", bar, "LEFT", 0, 0)
		gloss:SetPoint("BOTTOMRIGHT", bar, "RIGHT", 0, 0)
		if gloss.SetGradient and CreateColor then
			gloss:SetColorTexture(1, 1, 1, 1)
			gloss:SetGradient("VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.18))
		else
			gloss:SetColorTexture(1, 1, 1, 0.09)
		end
		local shade = bar:CreateTexture(nil, "ARTWORK", nil, 2)
		shade:SetPoint("BOTTOMLEFT"); shade:SetPoint("BOTTOMRIGHT")
		shade:SetPoint("TOPLEFT", bar, "LEFT", 0, 0)
		shade:SetPoint("TOPRIGHT", bar, "RIGHT", 0, 0)
		if shade.SetGradient and CreateColor then
			shade:SetColorTexture(1, 1, 1, 1)
			shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.22), CreateColor(0, 0, 0, 0))
		else
			shade:SetColorTexture(0, 0, 0, 0.10)
		end
		bar.SUIGloss = gloss
		bar.SUIShade = shade
	end
	return bar
end

function ns.CreateText(parent, size, justify, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	ns.SetFont(fs, size or 12, "OUTLINE")
	fs:SetJustifyH(justify or "LEFT")
	fs:SetWordWrap(false)
	return fs
end

-- A raid target marker on a texture. In Midnight the index can be secret: it can't be tested, so
-- it goes straight to Blizzard's setter, and if that refuses it the marker stays hidden.
ns.MARKER_TEXTURE = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
function ns.UpdateMarker(tex, unit)
	local index = unit and GetRaidTargetIndex(unit)
	if not issecret(index) and index == nil then
		tex:Hide()
		return
	end
	tex:SetShown(pcall(SetRaidTargetIconTexture, tex, index))
end

-- Out-of-combat (Sap) indicator: flat square Sap icon with 1px border, shown when a living unit
-- is not in combat (mainly for Rogues). Secret-safe: uses SetAlphaFromBoolean(inCombat, 0, 1)
-- if UnitAffectingCombat returns a secret boolean.
ns.OOC_ICON = [[Interface\Icons\Ability_Sap]]

function ns.CreateOOCIcon(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size or 20, size or 20)
	local tex = f:CreateTexture(nil, "ARTWORK")
	tex:SetAllPoints()
	tex:SetTexture(ns.OOC_ICON)
	ns.ZoomIcon(tex)
	f.tex = tex
	ns.CreateBackdrop(f, 0, true)
	f:Hide()
	return f
end

function ns.UpdateOOCIcon(icon, unit, wanted, enemyOnly, playersOnly)
	if not icon then return end
	if not (wanted and unit) then
		icon:Hide()
		return
	end
	local exists = UnitExists(unit)
	if not issecret(exists) and not exists then
		icon:Hide()
		return
	end
	local dead = UnitIsDeadOrGhost(unit)
	if not issecret(dead) and dead then
		icon:Hide()
		return
	end
	if enemyOnly then
		local canAttack = UnitCanAttack("player", unit)
		if not issecret(canAttack) and not canAttack then
			icon:Hide()
			return
		end
	end
	if playersOnly then
		local isP = UnitIsPlayer(unit)
		if not issecret(isP) and not isP then
			icon:Hide()
			return
		end
	end
	local inCombat = UnitAffectingCombat(unit)
	if issecret(inCombat) then
		icon:Show()
		icon:SetAlphaFromBoolean(inCombat, 0, 1)
	else
		icon:SetAlpha(1)
		icon:SetShown(not inCombat)
	end
end

---------------------------------------------------------------------------
-- Colors
---------------------------------------------------------------------------
local reactionColors = {
	[1] = CreateColor(0.78, 0.20, 0.20), [2] = CreateColor(0.78, 0.20, 0.20),
	[3] = CreateColor(0.80, 0.40, 0.20), [4] = CreateColor(0.90, 0.80, 0.20),
	[5] = CreateColor(0.25, 0.70, 0.30), [6] = CreateColor(0.25, 0.70, 0.30),
	[7] = CreateColor(0.25, 0.70, 0.30), [8] = CreateColor(0.25, 0.70, 0.30),
}
local grey = CreateColor(0.5, 0.5, 0.5)
local customHealthColor = CreateColor(1, 1, 1)

-- Returns a ColorMixin. Works when the unit's class is a secret value.
function ns.GetUnitClassColor(unit)
	local _, class = UnitClass(unit)
	if issecret(class) then
		return C_ClassColor.GetClassColor(class) or grey
	elseif class then
		return C_ClassColor.GetClassColor(class) or grey
	end
	return grey
end

function ns.GetHealthColor(unit, forceClass)
	local conn = UnitIsConnected(unit)
	if not issecret(conn) and not conn then return grey end
	local isPlayer = UnitIsPlayer(unit)
	local isAI = UnitInPartyIsAI and UnitInPartyIsAI(unit)
	if (not issecret(isPlayer) and isPlayer) or (not issecret(isAI) and isAI) then
		local useClass
		if forceClass ~= nil then useClass = forceClass else useClass = ns.db.classColorHealth end
		if useClass then
			return ns.GetUnitClassColor(unit)
		end
		local c = ns.db.colors.health
		customHealthColor:SetRGB(c[1], c[2], c[3])
		return customHealthColor
	end
	local pc = UnitPlayerControlled(unit)
	local tap = UnitIsTapDenied(unit)
	if (not issecret(pc) and not pc) and (not issecret(tap) and tap) then return grey end
	local reaction = UnitReaction(unit, "player")
	return (not issecret(reaction) and reaction) and reactionColors[reaction] or grey
end

function ns.GetPowerColor(unit)
	local pType, pToken = UnitPowerType(unit)
	-- either can be secret on enemy units: check before using them as table keys
	local c
	if not issecret(pToken) and pToken ~= nil then c = PowerBarColor[pToken] end
	if not c and not issecret(pType) and pType ~= nil then c = PowerBarColor[pType] end
	c = c or PowerBarColor.MANA
	return c.r, c.g, c.b
end

---------------------------------------------------------------------------
-- Health text (secret-safe: only format/abbreviate via C APIs, never compare)
---------------------------------------------------------------------------
local abbrevOpts = {}
local ABBREV_SPECS = {
	-- Consistent 1 decimal on every abbreviated tier (1.2B, 15.4M, 1.2M, 993.4K, 42.5K, 850)
	decimal = {
		{ breakpoint = 1e9, abbreviation = "B", significandDivisor = 1e8, fractionDivisor = 10, abbreviationIsGlobal = false },
		{ breakpoint = 1e6, abbreviation = "M", significandDivisor = 1e5, fractionDivisor = 10, abbreviationIsGlobal = false },
		{ breakpoint = 1e3, abbreviation = "K", significandDivisor = 1e2, fractionDivisor = 10, abbreviationIsGlobal = false },
		{ breakpoint = 1,   abbreviation = "",  significandDivisor = 1,   fractionDivisor = 1,  abbreviationIsGlobal = false },
	},
}

local function GetAbbrevOptions(precision)
	if abbrevOpts[precision] ~= nil then return abbrevOpts[precision] or nil end
	local spec = ABBREV_SPECS[precision]
	if spec and type(CreateAbbreviateConfig) == "function" then
		local okC, cfg = pcall(CreateAbbreviateConfig, spec)
		if okC and cfg then
			-- Midnight 12.x AbbreviateNumbers expects an options table { config = cfg }.
			-- Probe once on a sample value so we only use the shape this client actually honors.
			local wrapped = { config = cfg }
			local okW, resW = pcall(AbbreviateNumbers, 1245678, wrapped)
			if okW and type(resW) == "string" and resW:find("^%d+[.,]%d[^%d]") then
				abbrevOpts[precision] = wrapped
				return wrapped
			end
			local okD, resD = pcall(AbbreviateNumbers, 1245678, cfg)
			if okD and type(resD) == "string" and resD:find("^%d+[.,]%d[^%d]") then
				abbrevOpts[precision] = cfg
				return cfg
			end
		end
	end
	abbrevOpts[precision] = false
	return nil
end

function ns.ResetHealthAbbrevCache()
	abbrevOpts = {}
end

local function FormatCommas(n)
	local s = tostring(math.floor(n + 0.5))
	while true do
		local nextS, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		s = nextS
		if k == 0 then break end
	end
	return s
end

local function EnsureOneDecimal(s)
	if type(s) ~= "string" or issecret(s) then return s end
	if s:find("[.,]") then return s end
	return (s:gsub("^(%-?%d+)(%s*[KMB])$", "%1.0%2"))
end

-- Formats a health number (including Midnight secret numbers) consistently:
--   "short"   -> whole units via Blizzard default (1M, 993K, 42K, 850)
--   "decimal" -> 1 decimal on K, M, B (1.2M, 993.4K, 850). Blizzard's AbbreviateNumbers strips
--                trailing .0 on even values (1M instead of 1.0M), which EnsureOneDecimal restores
--                for readable numbers; Midnight secret strings cannot be inspected or rewritten.
--   "exact"   -> full exact number with commas (1,245,678, 993,400, 850)
function ns.FormatHealthNumber(hp, precision)
	if precision == "thousands" then precision = "decimal" end
	if precision == "exact" then
		if type(BreakUpLargeNumbers) == "function" then
			local ok, s = pcall(BreakUpLargeNumbers, hp)
			if ok and s ~= nil then return s end
		end
		if type(hp) == "number" and not issecret(hp) then return FormatCommas(hp) end
		return AbbreviateNumbers(hp)
	end
	if precision == "decimal" then
		local opts = GetAbbrevOptions("decimal")
		if opts then
			local ok, s = pcall(AbbreviateNumbers, hp, opts)
			if ok and s ~= nil then return EnsureOneDecimal(s) end
		end
		-- Pure-Lua fallback when CreateAbbreviateConfig isn't present (e.g. mock)
		if type(hp) == "number" and not issecret(hp) then
			for _, b in ipairs(ABBREV_SPECS.decimal) do
				if hp >= b.breakpoint then
					local v = math.floor(hp / b.significandDivisor + 0.5) / b.fractionDivisor
					if b.fractionDivisor > 1 then
						return string.format("%.1f%s", v, b.abbreviation)
					end
					return tostring(math.floor(v + 0.5)) .. b.abbreviation
				end
			end
			return tostring(math.floor(hp + 0.5))
		end
	end
	return AbbreviateNumbers(hp)
end

function ns.FormatHealth(unit, mode, precision)
	if mode == "none" then return "" end
	local dead = UnitIsDeadOrGhost(unit)
	if not issecret(dead) and dead then return DEAD end
	local conn = UnitIsConnected(unit)
	if not issecret(conn) and not conn then return PLAYER_OFFLINE end
	if mode == "percent" then
		return string.format("%d%%", UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
	elseif mode == "current" then
		return ns.FormatHealthNumber(UnitHealth(unit), precision)
	elseif mode == "both" then
		return string.format("%s  %d%%", ns.FormatHealthNumber(UnitHealth(unit), precision), UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
	end
	return ""
end

---------------------------------------------------------------------------
-- Health bar layers: dark empty area, shield after current health, and an
-- "overshield" drawn backwards over the top half when the shield is bigger
-- than the missing health. Secret-safe: the overflow test comes from Blizzard's
-- heal prediction calculator and is applied with SetAlphaFromBoolean.
---------------------------------------------------------------------------
local SMOOTH = Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
local IMMEDIATE = Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate

function ns.CreateHealthLayers(owner, health)
	local bg = health:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	owner.HealthBg = bg

	local absorb = ns.CreateBar(health)
	absorb:SetPoint("TOPLEFT", health:GetStatusBarTexture(), "TOPRIGHT")
	absorb:SetPoint("BOTTOMLEFT", health:GetStatusBarTexture(), "BOTTOMRIGHT")
	owner.Absorb = absorb

	local over = ns.CreateBar(health)
	over:SetReverseFill(true)
	over:SetPoint("TOPLEFT")
	over:SetPoint("TOPRIGHT")
	over:SetFrameLevel(health:GetFrameLevel() + 2)
	over:SetAlpha(0)
	owner.OverAbsorb = over

	if CreateUnitHealPredictionCalculator then
		local calc = CreateUnitHealPredictionCalculator()
		if calc.SetDamageAbsorbClampMode and Enum.UnitDamageAbsorbClampMode then
			calc:SetDamageAbsorbClampMode(Enum.UnitDamageAbsorbClampMode.MissingHealthWithoutIncomingHeals)
		end
		owner.calc = calc
	end
	ns.ColorHealthLayers(owner)
end

function ns.ColorHealthLayers(owner)
	local c = ns.db.colors
	local bg, a, o = c.healthBackground, c.absorb, c.overAbsorb
	owner.HealthBg:SetColorTexture(bg[1], bg[2], bg[3], bg[4] or 1)
	owner.Absorb:SetStatusBarColor(a[1], a[2], a[3], a[4] or 0.55)
	owner.OverAbsorb:SetStatusBarColor(o[1], o[2], o[3], o[4] or 0.85)
end

function ns.LayoutHealthLayers(owner, w, h)
	owner.Absorb:SetSize(w, h)
	owner.OverAbsorb:SetHeight(math.max(1, math.floor(h / 2 + 0.5)))
	ns.ColorHealthLayers(owner)
end

-- immediate: snap instead of animating (new target/focus/unit), so bars never "fill up".
function ns.UpdateHealthBar(owner, unit, immediate)
	local health = owner.Health
	-- disconnected: a full grey bar. The game can report 0 max health for an offline player,
	-- which would leave the bar empty, so it's drawn on its own 0..1 scale.
	local connected = UnitIsConnected(unit)
	if not issecret(connected) and not connected then
		health:SetMinMaxValues(0, 1)
		health:SetValue(1, IMMEDIATE)
		if health.SetToTargetValue then health:SetToTargetValue() end
		owner.Absorb:SetValue(0)
		owner.OverAbsorb:SetAlpha(0)
		return
	end
	local max = UnitHealthMax(unit)
	health:SetMinMaxValues(0, max)
	health:SetValue(UnitHealth(unit), immediate and IMMEDIATE or SMOOTH)
	if immediate and health.SetToTargetValue then health:SetToTargetValue() end

	local total = UnitGetTotalAbsorbs(unit)
	owner.Absorb:SetMinMaxValues(0, max)
	owner.OverAbsorb:SetMinMaxValues(0, max)
	local calc = owner.calc
	if calc then
		UnitGetDetailedHealPrediction(unit, "player", calc)
		local amount, clamped = calc:GetDamageAbsorbs()
		owner.Absorb:SetValue(amount)
		owner.OverAbsorb:SetValue(total)
		owner.OverAbsorb:SetAlphaFromBoolean(clamped, 1, 0)
	else
		owner.Absorb:SetValue(total)
		owner.OverAbsorb:SetAlpha(0)
	end
end

---------------------------------------------------------------------------
-- Shared square icon style (custom cooldown bars and skinned Blizzard icons).
-- Borders live on a child frame we own, so nothing is written into Blizzard's tables.
---------------------------------------------------------------------------
local iconBorders = setmetatable({}, { __mode = "k" })

function ns.IconBorder(frame, thickness)
	local b = iconBorders[frame]
	if not b then
		b = CreateFrame("Frame", nil, frame)
		b:SetAllPoints()
		ns.CreateBackdrop(b, 0, true) -- crisp 1px edges outside the icon, never BackdropTemplate
		iconBorders[frame] = b
	end
	ns.UpdateBackdrop(b, thickness)
	return b
end

function ns.ZoomIcon(texture)
	if not (texture and texture.SetTexCoord) then return end
	-- WoW throws "Cannot set tex coords when texture has mask" on masked icons (e.g. NewRecipeLearnedAlertFrame.Icon)
	if texture.GetNumMaskTextures then
		local ok, n = pcall(texture.GetNumMaskTextures, texture)
		if ok and not issecret(n) and type(n) == "number" and n > 0 then return end
	end
	local th = ns.Theme and ns.Theme() or nil
	if th and th.zoomIcons == false then
		pcall(texture.SetTexCoord, texture, 0, 1, 0, 1)
		return
	end
	local z = (ns.db and ns.db.cooldowns.iconZoom) or 0.08
	pcall(texture.SetTexCoord, texture, z, 1 - z, z, 1 - z)
end

---------------------------------------------------------------------------
-- Glow: a colored ring just outside a frame, optionally pulsing. It's a child of the frame,
-- so it only shows while the frame does (aura icons included).
---------------------------------------------------------------------------
local glows = setmetatable({}, { __mode = "k" })

function ns.ApplyGlow(frame, cfg)
	local g = glows[frame]
	if not g then
		g = CreateFrame("Frame", nil, frame)
		g:SetFrameLevel(frame:GetFrameLevel() + 8)
		g.edges = {}
		for i = 1, 4 do g.edges[i] = g:CreateTexture(nil, "OVERLAY") end
		-- soft halo fading out from the ring
		g.soft = {}
		for i = 1, 4 do
			local t = g:CreateTexture(nil, "ARTWORK")
			t:SetTexture([[Interface\Buttons\WHITE8X8]])
			t:SetBlendMode("ADD")
			g.soft[i] = t
		end
		local anim = g:CreateAnimationGroup()
		anim:SetLooping("BOUNCE")
		local a = anim:CreateAnimation("Alpha")
		a:SetFromAlpha(1)
		a:SetToAlpha(0.35)
		a:SetDuration(0.6)
		a:SetSmoothing("IN_OUT")
		g.anim = anim
		glows[frame] = g
	end
	local style = cfg and cfg.glow or "none"
	if style == "none" then
		g:Hide()
		g.anim:Stop()
		return g
	end
	local c = cfg.glowColor or { 1, 0.85, 0.2 }
	local px = ns.Pixel(frame)
	local t = math.max(1, cfg.glowThickness or 2) * px
	local o = px + t -- outside the 1px black border
	g:ClearAllPoints()
	g:SetPoint("TOPLEFT", frame, "TOPLEFT", -o, o)
	g:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", o, -o)
	local e = g.edges
	for i = 1, 4 do e[i]:SetColorTexture(c[1], c[2], c[3], 1) end
	e[1]:ClearAllPoints(); e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(t)
	e[2]:ClearAllPoints(); e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(t)
	e[3]:ClearAllPoints(); e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(t)
	e[4]:ClearAllPoints(); e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(t)
	local h = 2 * t + 3 * px -- halo width
	local near = CreateColor(c[1], c[2], c[3], 0.6)
	local far = CreateColor(c[1], c[2], c[3], 0)
	local sft = g.soft
	sft[1]:ClearAllPoints(); sft[1]:SetPoint("BOTTOMLEFT", g, "TOPLEFT", 0, 0); sft[1]:SetPoint("BOTTOMRIGHT", g, "TOPRIGHT", 0, 0); sft[1]:SetHeight(h)
	sft[1]:SetGradient("VERTICAL", near, far)
	sft[2]:ClearAllPoints(); sft[2]:SetPoint("TOPLEFT", g, "BOTTOMLEFT", 0, 0); sft[2]:SetPoint("TOPRIGHT", g, "BOTTOMRIGHT", 0, 0); sft[2]:SetHeight(h)
	sft[2]:SetGradient("VERTICAL", far, near)
	sft[3]:ClearAllPoints(); sft[3]:SetPoint("TOPRIGHT", g, "TOPLEFT", 0, h); sft[3]:SetPoint("BOTTOMRIGHT", g, "BOTTOMLEFT", 0, -h); sft[3]:SetWidth(h)
	sft[3]:SetGradient("HORIZONTAL", far, near)
	sft[4]:ClearAllPoints(); sft[4]:SetPoint("TOPLEFT", g, "TOPRIGHT", 0, h); sft[4]:SetPoint("BOTTOMLEFT", g, "BOTTOMRIGHT", 0, -h); sft[4]:SetWidth(h)
	sft[4]:SetGradient("HORIZONTAL", near, far)
	g:Show()
	if style == "pulse" then g.anim:Play() else g.anim:Stop(); g:SetAlpha(1) end
	return g
end

-- Countdown numbers for PvP Assist and party CC / trinket icons, scaled by the user's setting.
function ns.AssistCountdownFont(size)
	local scale = (ns.db and ns.db.arenaAssist and ns.db.arenaAssist.countdownScale) or 1
	return ns.GetCountdownFont(size * 0.42 * scale)
end

---------------------------------------------------------------------------
-- Flat Stinkie close button (replaces Blizzard's ornate red X on skinned
-- windows: Character, Options, Bags, Achievements, Talents, etc.).
-- Weak-keyed storage only — zero fields written onto Blizzard buttons, and
-- button size/anchors are left untouched so adjacent Blizzard buttons stay
-- aligned and protected frames stay untainted.
---------------------------------------------------------------------------
local closeBtns = setmetatable({}, { __mode = "k" })
local hiddenCloseTex = setmetatable({}, { __mode = "k" })

local function HideCloseTex(tex)
	if not (tex and tex.SetAlpha) then return end
	tex:SetAlpha(0)
	if not hiddenCloseTex[tex] then
		hiddenCloseTex[tex] = true
		hooksecurefunc(tex, "SetAlpha", function(self, a)
			if not ns.issecret(a) and type(a) == "number" and a > 0 then self:SetAlpha(0) end
		end)
	end
end

local function CloseButtonPixel(region)
	local eff = region and region.GetEffectiveScale and region:GetEffectiveScale()
	local ph
	if GetPhysicalScreenSize then
		local _, h = GetPhysicalScreenSize()
		ph = h
	end
	if type(eff) == "number" and eff > 0 and type(ph) == "number" and ph > 0 then
		return (768 / ph / eff) * 1.08
	end
	return (ns.Pixel and region and ns.Pixel(region) or 1) * 1.08
end

local function SizeCloseEdges(st, btn)
	local eff = (btn.GetEffectiveScale and btn:GetEffectiveScale()) or 1
	if st.lastScale == eff then return end
	st.lastScale = eff
	local px = CloseButtonPixel(btn)
	local e = st.edges
	e[1]:SetHeight(px)
	e[2]:SetHeight(px)
	e[3]:SetWidth(px)
	e[4]:SetWidth(px)
end

local function PaintCloseButton(btn)
	local st = closeBtns[btn]
	if not st then return end
	local enabled = not btn.IsEnabled or btn:IsEnabled()
	local th = ns.Theme and ns.Theme() or nil
	local curved = th and th.closeButtons == "curved"
	local e = st.edges
	if not enabled then
		st.bg:SetColorTexture(0.09, 0.08, 0.08, 0.70)
		for i = 1, 4 do e[i]:SetColorTexture(0.24, 0.22, 0.20, 0.75) end
		st.text:SetTextColor(0.45, 0.45, 0.45)
	elseif st.down then
		if curved then
			st.bg:SetColorTexture(0.22, 0.16, 0.10, 1)
			for i = 1, 4 do e[i]:SetColorTexture(0.95, 0.80, 0.34, 0.98) end
		else
			local pd = ns.BRAND.plumDark
			st.bg:SetColorTexture(pd[1], pd[2], pd[3], 1)
			for i = 1, 4 do e[i]:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.95) end
		end
		local cr = ns.BRAND.cream
		st.text:SetTextColor(cr[1], cr[2], cr[3])
	elseif st.over then
		if curved then
			st.bg:SetColorTexture(0.32, 0.24, 0.14, 0.98)
			for i = 1, 4 do e[i]:SetColorTexture(1.00, 0.86, 0.40, 1) end
		else
			local p = ns.BRAND.plum
			st.bg:SetColorTexture(p[1], p[2], p[3], 0.98)
			for i = 1, 4 do e[i]:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.95) end
		end
		st.text:SetTextColor(1, 1, 1)
	else
		if curved then
			st.bg:SetColorTexture(0.11, 0.10, 0.13, 0.95)
			for i = 1, 4 do e[i]:SetColorTexture(0.76, 0.62, 0.28, 0.95) end
		else
			st.bg:SetColorTexture(0.13, 0.11, 0.10, 0.94)
			for i = 1, 4 do e[i]:SetColorTexture(0.34, 0.31, 0.28, 0.92) end
		end
		local cr = ns.BRAND.cream
		st.text:SetTextColor(cr[1], cr[2], cr[3])
	end
end

function ns.SkinCloseButton(btn)
	if not btn or type(btn) ~= "table" or issecret(btn) then return nil end
	if btn.IsForbidden and btn:IsForbidden() then return nil end
	if btn.GetNormalTexture then HideCloseTex(btn:GetNormalTexture()) end
	if btn.GetPushedTexture then HideCloseTex(btn:GetPushedTexture()) end
	if btn.GetHighlightTexture then HideCloseTex(btn:GetHighlightTexture()) end
	if btn.GetDisabledTexture then HideCloseTex(btn:GetDisabledTexture()) end
	if btn.GetRegions then
		for _, r in ipairs({ btn:GetRegions() }) do
			if r.IsObjectType and r:IsObjectType("Texture") then HideCloseTex(r) end
		end
	end
	local st = closeBtns[btn]
	if not st then
		local box = CreateFrame("Frame", nil, btn)
		box:SetSize(20, 20)
		box:SetPoint("CENTER", btn, "CENTER", 0, 0)
		box:SetFrameLevel((btn:GetFrameLevel() or 1) + 1)
		local bg = box:CreateTexture(nil, "BACKGROUND", nil, -6)
		bg:SetAllPoints()
		local edges = {}
		for i = 1, 4 do
			local t = box:CreateTexture(nil, "BORDER", nil, 1)
			if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
			if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
			edges[i] = t
		end
		edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT")
		edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT")
		edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT")
		edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT")
		local text = box:CreateFontString(nil, "OVERLAY")
		ns.SetFont(text, 13, "OUTLINE")
		text:SetShadowOffset(0, 0)
		text:SetPoint("CENTER", box, "CENTER", 0, 1)
		text:SetText("x")
		st = { box = box, bg = bg, edges = edges, text = text, over = false, down = false }
		closeBtns[btn] = st
		pcall(btn.HookScript, btn, "OnEnter", function(self) st.over = true; PaintCloseButton(self) end)
		pcall(btn.HookScript, btn, "OnLeave", function(self) st.over = false; st.down = false; PaintCloseButton(self) end)
		pcall(btn.HookScript, btn, "OnMouseDown", function(self) st.down = true; PaintCloseButton(self) end)
		pcall(btn.HookScript, btn, "OnMouseUp", function(self) st.down = false; PaintCloseButton(self) end)
		pcall(btn.HookScript, btn, "OnEnable", function(self) PaintCloseButton(self) end)
		pcall(btn.HookScript, btn, "OnDisable", function(self) st.over = false; st.down = false; PaintCloseButton(self) end)
		pcall(btn.HookScript, btn, "OnHide", function(self) st.over = false; st.down = false; PaintCloseButton(self) end)
		pcall(btn.HookScript, btn, "OnShow", function(self) SizeCloseEdges(st, self) end)
	else
		ns.SetFont(st.text, 13, "OUTLINE")
		st.text:SetShadowOffset(0, 0)
	end
	SizeCloseEdges(st, btn)
	PaintCloseButton(btn)
	return st.box
end

function ns.GetCloseButtonSkin(btn)
	local st = btn and closeBtns[btn]
	return st and st.box or nil
end

function ns.RefreshCloseButtons()
	for btn, st in pairs(closeBtns) do
		ns.SetFont(st.text, 13, "OUTLINE")
		st.text:SetShadowOffset(0, 0)
		st.lastScale = nil
		SizeCloseEdges(st, btn)
		PaintCloseButton(btn)
	end
end

-- Flat Stinkie arrow button (e.g. WorldMapFrame Maximize/Minimize button next to the X button).
-- Weak-keyed storage only — matches SkinCloseButton's 20x20 box, hover plum, and fel-green accent.
local arrowBtns = setmetatable({}, { __mode = "k" })
local ARROW_ROT = {
	up = 0,
	upright = -math.pi / 4,
	right = -math.pi / 2,
	downright = -3 * math.pi / 4,
	down = math.pi,
	downleft = 3 * math.pi / 4,
	left = math.pi / 2,
	upleft = math.pi / 4,
}

local function PaintArrowButton(btn)
	local st = arrowBtns[btn]
	if not st then return end
	local enabled = not btn.IsEnabled or btn:IsEnabled()
	local th = ns.Theme and ns.Theme() or nil
	local curved = th and th.closeButtons == "curved"
	local e = st.edges
	if not enabled then
		st.bg:SetColorTexture(0.09, 0.08, 0.08, 0.70)
		for i = 1, 4 do e[i]:SetColorTexture(0.24, 0.22, 0.20, 0.75) end
		st.icon:SetVertexColor(0.45, 0.45, 0.45, 1)
	elseif st.down then
		if curved then
			st.bg:SetColorTexture(0.22, 0.16, 0.10, 1)
			for i = 1, 4 do e[i]:SetColorTexture(0.95, 0.80, 0.34, 0.98) end
		else
			local pd = ns.BRAND.plumDark
			st.bg:SetColorTexture(pd[1], pd[2], pd[3], 1)
			for i = 1, 4 do e[i]:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.95) end
		end
		local cr = ns.BRAND.cream
		st.icon:SetVertexColor(cr[1], cr[2], cr[3], 1)
	elseif st.over then
		if curved then
			st.bg:SetColorTexture(0.32, 0.24, 0.14, 0.98)
			for i = 1, 4 do e[i]:SetColorTexture(1.00, 0.86, 0.40, 1) end
		else
			local p = ns.BRAND.plum
			st.bg:SetColorTexture(p[1], p[2], p[3], 0.98)
			for i = 1, 4 do e[i]:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.95) end
		end
		st.icon:SetVertexColor(1, 1, 1, 1)
	else
		if curved then
			st.bg:SetColorTexture(0.11, 0.10, 0.13, 0.95)
			for i = 1, 4 do e[i]:SetColorTexture(0.76, 0.62, 0.28, 0.95) end
		else
			st.bg:SetColorTexture(0.13, 0.11, 0.10, 0.94)
			for i = 1, 4 do e[i]:SetColorTexture(0.34, 0.31, 0.28, 0.92) end
		end
		local cr = ns.BRAND.cream
		st.icon:SetVertexColor(cr[1], cr[2], cr[3], 1)
	end
end

function ns.SkinArrowButton(btn, direction)
	if not btn or type(btn) ~= "table" or issecret(btn) then return nil end
	if btn.IsForbidden and btn:IsForbidden() then return nil end
	if btn.GetNormalTexture then HideCloseTex(btn:GetNormalTexture()) end
	if btn.GetPushedTexture then HideCloseTex(btn:GetPushedTexture()) end
	if btn.GetHighlightTexture then HideCloseTex(btn:GetHighlightTexture()) end
	if btn.GetDisabledTexture then HideCloseTex(btn:GetDisabledTexture()) end
	if btn.GetRegions then
		for _, r in ipairs({ btn:GetRegions() }) do
			if r.IsObjectType and r:IsObjectType("Texture") then HideCloseTex(r) end
		end
	end
	local st = arrowBtns[btn]
	if not st then
		local box = CreateFrame("Frame", nil, btn)
		box:SetSize(20, 20)
		box:SetPoint("CENTER", btn, "CENTER", 0, 0)
		box:SetFrameLevel((btn:GetFrameLevel() or 1) + 1)
		local bg = box:CreateTexture(nil, "BACKGROUND", nil, -6)
		bg:SetAllPoints()
		local edges = {}
		for i = 1, 4 do
			local t = box:CreateTexture(nil, "BORDER", nil, 1)
			if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
			if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
			edges[i] = t
		end
		edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT")
		edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT")
		edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT")
		edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT")
		local icon = box:CreateTexture(nil, "OVERLAY")
		icon:SetSize(11, 11)
		icon:SetPoint("CENTER", box, "CENTER", 0, 0)
		icon:SetTexture(ns.MEDIA.arrow, "CLAMP", "CLAMP", "TRILINEAR")
		st = { box = box, bg = bg, edges = edges, icon = icon, over = false, down = false }
		arrowBtns[btn] = st
		pcall(btn.HookScript, btn, "OnEnter", function(self) st.over = true; PaintArrowButton(self) end)
		pcall(btn.HookScript, btn, "OnLeave", function(self) st.over = false; st.down = false; PaintArrowButton(self) end)
		pcall(btn.HookScript, btn, "OnMouseDown", function(self) st.down = true; PaintArrowButton(self) end)
		pcall(btn.HookScript, btn, "OnMouseUp", function(self) st.down = false; PaintArrowButton(self) end)
		pcall(btn.HookScript, btn, "OnEnable", function(self) PaintArrowButton(self) end)
		pcall(btn.HookScript, btn, "OnDisable", function(self) st.over = false; st.down = false; PaintArrowButton(self) end)
		pcall(btn.HookScript, btn, "OnHide", function(self) st.over = false; st.down = false; PaintArrowButton(self) end)
		pcall(btn.HookScript, btn, "OnShow", function(self) SizeCloseEdges(st, self) end)
	end
	if st.icon.SetRotation then st.icon:SetRotation(ARROW_ROT[direction] or 0) end
	SizeCloseEdges(st, btn)
	PaintArrowButton(btn)
	return st.box
end

function ns.GetArrowButtonSkin(btn)
	local st = btn and arrowBtns[btn]
	return st and st.box or nil
end
