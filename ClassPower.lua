-- StinkieUI: class resource bar (soul shards, combo points, holy power, chi, arcane charges, essence, bear rage, DK runes + runic power).
-- One flat bar with 1px separators between segments. Destruction shows partial shards; Death Knights get 6 live rune bars plus Runic Power underneath.
-- Primary power (like Bear Rage) can be secret in combat on Midnight, so secret values go straight
-- to StatusBar:SetMinMaxValues / SetValue and FontString:SetText without math or comparisons.
local _, ns = ...
local issecret = ns.issecret

local CP = {}
ns.ClassPower = CP

local PT = Enum.PowerType
local SPEC_MAGE_ARCANE, SPEC_MONK_WINDWALKER, SPEC_WARLOCK_DESTRUCTION = 1, 3, 3
local SPEC_SHAMAN_ELEMENTAL, SPEC_SHAMAN_ENHANCEMENT = 1, 2
local MAELSTROM_WEAPON_SPELL, MAELSTROM_WEAPON_MAX = 344179, 10
local NUM_RUNES = 6
local RUNE_SPEC_COLORS = {
	[1] = { 0.88, 0.20, 0.25 }, -- Blood
	[2] = { 0.28, 0.72, 1.00 }, -- Frost
	[3] = { 0.42, 0.88, 0.28 }, -- Unholy
}

-- default colors per resource (used unless a custom color is set)
local resourceColors = {
	[PT.SoulShards] = { 0.64, 0.36, 0.98 },
	[PT.ComboPoints] = { 1.00, 0.82, 0.15 },
	[PT.HolyPower] = { 0.95, 0.88, 0.45 },
	[PT.Chi] = { 0.35, 0.95, 0.75 },
	[PT.ArcaneCharges] = { 0.35, 0.60, 1.00 },
	[PT.Essence] = { 0.30, 0.80, 0.90 },
	[PT.Rage] = { 0.85, 0.18, 0.18 },
	[PT.Energy] = { 1.00, 0.90, 0.20 },
	[PT.Maelstrom] = { 0.00, 0.50, 1.00 },
	[PT.RunicPower] = { 0.00, 0.82, 1.00 },
	MAELSTROM_WEAPON = { 0.00, 0.50, 1.00 },
	RUNES = { 0.77, 0.12, 0.23 },
}
CP.resourceColors = resourceColors

-- Returns powerType, fractional (bool) for the current class/spec/form, or nil.
local function GetResource()
	local _, class = UnitClass("player")
	if not ns.IsUsable(class) then return end
	local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or GetSpecialization
	local spec = getSpec and getSpec()
	if class == "WARLOCK" then
		return PT.SoulShards, spec == SPEC_WARLOCK_DESTRUCTION
	elseif class == "ROGUE" then
		return PT.ComboPoints
	elseif class == "DRUID" then
		local pt = UnitPowerType("player")
		if issecret(pt) then return end
		if pt == PT.Energy then
			return (ns.db and ns.db.classPower and ns.db.classPower.catResource == "energy") and PT.Energy or PT.ComboPoints
		end
		if pt == PT.Rage then return PT.Rage end
	elseif class == "PALADIN" then
		return PT.HolyPower
	elseif class == "MONK" then
		if spec == SPEC_MONK_WINDWALKER then return PT.Chi end
	elseif class == "MAGE" then
		if spec == SPEC_MAGE_ARCANE then return PT.ArcaneCharges end
	elseif class == "EVOKER" then
		return PT.Essence
	elseif class == "DEATHKNIGHT" then
		return "RUNES"
	elseif class == "SHAMAN" then
		local pt = UnitPowerType("player")
		if spec == SPEC_SHAMAN_ELEMENTAL or (not issecret(pt) and PT.Maelstrom and pt == PT.Maelstrom) then
			return PT.Maelstrom
		elseif spec == SPEC_SHAMAN_ENHANCEMENT then
			return "MAELSTROM_WEAPON"
		end
	end
end
CP.GetResource = GetResource

local function LayoutSeparators(bar, max)
	local cfg = ns.db.classPower
	local px = ns.Pixel(bar)
	for _, sep in ipairs(bar.separators) do sep:Hide() end
	if not cfg.separators or max < 2 or max > 10 then return end
	local w = bar:GetWidth()
	for i = 1, max - 1 do
		local sep = bar.separators[i]
		if not sep then
			sep = bar.sepLayer:CreateTexture(nil, "OVERLAY")
			sep:SetColorTexture(0, 0, 0, 1)
			bar.separators[i] = sep
		end
		sep:ClearAllPoints()
		sep:SetPoint("TOP", bar, "TOPLEFT", w * i / max, 0)
		sep:SetPoint("BOTTOM", bar, "BOTTOMLEFT", w * i / max, 0)
		sep:SetWidth(px * (cfg.separatorSize or 1))
		sep:Show()
	end
end

local runeData = {}
for i = 1, NUM_RUNES do runeData[i] = { frac = 1, ready = true, rem = 0 } end

local function RuneColor()
	local cfg = ns.db.classPower
	if cfg.useCustomColor then return cfg.color end
	local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or GetSpecialization
	local spec = getSpec and getSpec()
	return RUNE_SPEC_COLORS[spec] or resourceColors.RUNES
end

local function LayoutRunes(bar)
	bar.runes = bar.runes or {}
	for i = 1, NUM_RUNES do
		local r = bar.runes[i]
		if not r then
			r = CreateFrame("StatusBar", nil, bar)
			r:SetStatusBarTexture(ns.TEXTURE)
			r:SetMinMaxValues(0, 1)
			r:SetFrameLevel(bar:GetFrameLevel() + 1)
			bar.runes[i] = r
		end
	end
	local w, h = bar:GetWidth() or 0, bar:GetHeight() or 0
	if w <= 0 or h <= 0 then return end
	local segW = w / NUM_RUNES
	for i = 1, NUM_RUNES do
		local r = bar.runes[i]
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", bar, "TOPLEFT", segW * (i - 1), 0)
		r:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", segW * i, 0)
	end
end

local function HideRunes(bar)
	if bar.runes then
		for i = 1, #bar.runes do bar.runes[i]:Hide() end
	end
	if CP.runeDriver then CP.runeDriver:Hide() end
	if CP.rpBar then CP.rpBar:Hide() end
end

local function WantsRunicPower()
	local cfg = ns.db.classPower
	return cfg.enabled and CP.powerType == "RUNES" and cfg.dkShowRunicPower ~= false
end

local function UpdateRunicPower()
	local rpBar = CP.rpBar
	if not rpBar then return end
	if not WantsRunicPower() then
		rpBar:Hide()
		return
	end
	local cfg = ns.db.classPower
	local pt = PT.RunicPower or 6
	local max = UnitPowerMax("player", pt)
	local secretMax = issecret(max)
	if not secretMax and (not max or max <= 0) then
		rpBar:Hide()
		return
	end
	local cur = UnitPower("player", pt)
	local col = resourceColors[PT.RunicPower] or { 0.00, 0.82, 1.00 }
	rpBar:SetStatusBarColor(col[1], col[2], col[3], 1)
	rpBar:SetMinMaxValues(0, max)
	rpBar:SetValue(cur)
	if issecret(cur) then
		rpBar.Text:SetText(cur)
	else
		rpBar.Text:SetText(cur and math.floor(cur + 0.001) or 0)
	end
	rpBar.Text:SetShown(cfg.showText)
	rpBar:Show()
end

local function SortRunes(a, b)
	if a.ready ~= b.ready then return a.ready end
	return a.rem < b.rem
end

local function UpdateRunes(bar)
	local cfg = ns.db.classPower
	if bar.max ~= NUM_RUNES or bar.lastWidth ~= bar:GetWidth() then
		bar.max = NUM_RUNES
		bar.lastWidth = bar:GetWidth()
		LayoutRunes(bar)
		LayoutSeparators(bar, NUM_RUNES)
	end
	local now = GetTime()
	local readyCount, anyRecharging = 0, false
	for i = 1, NUM_RUNES do
		local d = runeData[i]
		local start, dur, ready
		if GetRuneCooldown then start, dur, ready = GetRuneCooldown(i) end
		local readyKnown = not issecret(ready)
		if (readyKnown and ready) or (not readyKnown and (issecret(start) or issecret(dur))) then
			d.ready, d.frac, d.rem = true, 1, 0
			readyCount = readyCount + 1
		elseif issecret(start) or issecret(dur) or type(start) ~= "number" or start <= 0 or type(dur) ~= "number" or dur <= 0 then
			-- Spent rune waiting in the 3-rune recharge queue (ready == false, start == 0 or dur == 0)
			if readyKnown and ready == false then
				d.ready, d.frac, d.rem = false, 0, math.huge
			else
				d.ready, d.frac, d.rem = true, 1, 0
				readyCount = readyCount + 1
			end
		else
			local elapsed = now - start
			if elapsed >= dur then
				d.ready, d.frac, d.rem = true, 1, 0
				readyCount = readyCount + 1
			else
				d.ready = false
				d.frac = math.max(0, math.min(1, elapsed / dur))
				d.rem = dur - elapsed
				anyRecharging = true
			end
		end
	end
	table.sort(runeData, SortRunes)
	local col = RuneColor()
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	for i = 1, NUM_RUNES do
		local r = bar.runes[i]
		local d = runeData[i]
		if d.ready then
			r:SetStatusBarColor(col[1], col[2], col[3], 1)
		else
			r:SetStatusBarColor(col[1] * 0.45, col[2] * 0.45, col[3] * 0.45, 0.85)
		end
		r:SetValue(d.frac)
		r:Show()
	end
	bar.Text:SetText(readyCount)
	bar.Text:SetShown(cfg.showText)
	bar:Show()
	if CP.runeDriver then CP.runeDriver:SetShown(anyRecharging) end
end

function CP:Update()
	local bar = CP.bar
	if not bar then return end
	local cfg = ns.db.classPower
	if not cfg.enabled or not CP.powerType then
		HideRunes(bar)
		bar:Hide()
		return
	end
	local pt = CP.powerType
	if pt == "RUNES" then
		UpdateRunes(bar)
		UpdateRunicPower()
		return
	end
	HideRunes(bar)
	local max, secretMax, cur
	if pt == "MAELSTROM_WEAPON" then
		max, secretMax, cur = MAELSTROM_WEAPON_MAX, false, 0
		if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
			local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, MAELSTROM_WEAPON_SPELL)
			if ok and ns.istable(aura) and (issecret(aura.applications) or aura.applications ~= nil) then
				cur = aura.applications
			end
		end
	else
		max = UnitPowerMax("player", pt)
		secretMax = issecret(max)
		if not secretMax and (not max or max <= 0) then
			bar:Hide()
			return
		end
		if CP.fractional then
			local raw = UnitPower("player", pt, true)
			if issecret(raw) then
				cur = UnitPower("player", pt)
			else
				local mod = UnitPowerDisplayMod(pt)
				cur = (mod and mod > 0) and (raw / mod) or raw
			end
		else
			cur = UnitPower("player", pt)
			-- Classic / WoW Forever stores combo points on the target rather than player power
			if pt == PT.ComboPoints and not issecret(cur) and (not cur or cur == 0) and GetComboPoints then
				local cp = GetComboPoints("player", "target")
				if issecret(cp) or (cp and cp > 0) then cur = cp end
			end
		end
	end

	if secretMax then
		if bar.max ~= nil then
			bar.max = nil
			for _, sep in ipairs(bar.separators) do sep:Hide() end
		end
	elseif max ~= bar.max or bar.lastWidth ~= bar:GetWidth() then
		bar.max = max
		bar.lastWidth = bar:GetWidth()
		LayoutSeparators(bar, max)
	end
	bar:SetMinMaxValues(0, max)
	bar:SetValue(cur)
	if issecret(cur) then
		bar.Text:SetText(cur)
	else
		bar.Text:SetText(cur and math.floor(cur + 0.001) or 0)
	end
	bar.Text:SetShown(cfg.showText)
	bar:Show()
end

function CP:UpdateResource()
	CP.powerType, CP.fractional = GetResource()
	local cfg = ns.db.classPower
	local c
	if CP.powerType == "RUNES" then
		c = RuneColor()
	else
		c = (cfg.useCustomColor or not resourceColors[CP.powerType]) and cfg.color or resourceColors[CP.powerType]
	end
	if CP.bar then
		CP.bar:SetStatusBarColor(c[1], c[2], c[3])
		if cfg.enabled and CP.powerType == "MAELSTROM_WEAPON" then
			CP.bar:RegisterUnitEvent("UNIT_AURA", "player")
		else
			CP.bar:UnregisterEvent("UNIT_AURA")
		end
		if cfg.enabled and CP.powerType == "RUNES" then
			CP.bar:RegisterEvent("RUNE_POWER_UPDATE")
		else
			CP.bar:UnregisterEvent("RUNE_POWER_UPDATE")
		end
		if CP.LayoutBars then CP.LayoutBars() end
	end
	CP:Update()
end

function CP:Init()
	local cfg = ns.db.classPower
	local bar = CreateFrame("StatusBar", "StinkieUI_ClassPower", UIParent)
	bar:SetStatusBarTexture(ns.TEXTURE)
	bar:SetFrameStrata("MEDIUM")
	ns.CreateBackdrop(bar)
	bar.separators = {}
	bar.sepLayer = CreateFrame("Frame", nil, bar)
	bar.sepLayer:SetAllPoints()
	bar.sepLayer:SetFrameLevel(bar:GetFrameLevel() + 2)
	bar.Text = ns.CreateText(bar.sepLayer, 12, "CENTER")
	bar.Text:SetPoint("CENTER")
	bar:SetScript("OnSizeChanged", function(self)
		self.lastWidth = nil
		if CP.powerType == "RUNES" then
			LayoutRunes(self)
			if self:IsShown() then UpdateRunes(self) end
		end
		if self.max then LayoutSeparators(self, self.max) end
	end)
	bar:Hide()
	CP.bar = bar

	-- Death Knight Runic Power bar stacked directly under the Runes bar (moves with it)
	local rpBar = CreateFrame("StatusBar", "StinkieUI_ClassRunicPower", bar)
	rpBar:SetStatusBarTexture(ns.TEXTURE)
	rpBar:SetFrameStrata("MEDIUM")
	ns.CreateBackdrop(rpBar)
	rpBar.textLayer = CreateFrame("Frame", nil, rpBar)
	rpBar.textLayer:SetAllPoints()
	rpBar.textLayer:SetFrameLevel(rpBar:GetFrameLevel() + 2)
	rpBar.Text = ns.CreateText(rpBar.textLayer, 12, "CENTER")
	rpBar.Text:SetPoint("CENTER")
	rpBar:Hide()
	CP.rpBar = rpBar

	-- Animates recharging DK runes smoothly (~25 Hz); sleeps (hidden, 0 CPU) whenever all 6 runes are ready.
	local runeDriver = CreateFrame("Frame")
	runeDriver:Hide()
	local runeAcc = 0
	runeDriver:SetScript("OnUpdate", ns.Timed("Class runes", function(_, dt)
		runeAcc = runeAcc + dt
		if runeAcc < 0.04 then return end
		runeAcc = 0
		if CP.powerType == "RUNES" and bar:IsShown() then UpdateRunes(bar) else runeDriver:Hide() end
	end))
	CP.runeDriver = runeDriver

	ns:RegisterMover("classPower", bar, "Class Resource",
		function() return ns.db.classPower.point end,
		function(p) ns.db.classPower.point = p end)

	function CP.SyncEvents(on)
		if on and not bar.eventsOn then
			bar.eventsOn = true
			bar:RegisterUnitEvent("UNIT_POWER_FREQUENT", "player")
			bar:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
			bar:RegisterUnitEvent("UNIT_MAXPOWER", "player")
			bar:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
			bar:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
			bar:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
			bar:RegisterEvent("PLAYER_TARGET_CHANGED")
			bar:RegisterEvent("COMBO_TARGET_CHANGED")
			bar:RegisterEvent("PLAYER_ENTERING_WORLD")
			bar:RegisterEvent("SPELLS_CHANGED")
		elseif not on and bar.eventsOn then
			bar.eventsOn = nil
			bar:UnregisterAllEvents()
		end
	end
	CP.SyncEvents(cfg.enabled)
	bar:SetScript("OnEvent", function(_, event)
		if ns.unlocked then return end
		if event == "UNIT_POWER_FREQUENT" or event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER"
			or event == "PLAYER_TARGET_CHANGED" or event == "COMBO_TARGET_CHANGED" or event == "UNIT_AURA"
			or event == "RUNE_POWER_UPDATE" then
			CP:Update()
		else
			CP:UpdateResource()
		end
	end)
	-- a preview so it can be positioned on any character
	table.insert(ns.lockCallbacks, function(unlocked)
		if unlocked and ns.db.classPower.enabled then
			HideRunes(bar)
			bar:SetMinMaxValues(0, 5)
			bar:SetValue(2.4)
			LayoutSeparators(bar, 5)
			bar.max = nil
			bar.Text:SetText(2)
			bar:Show()
			if CP.rpBar and WantsRunicPower() then
				local col = resourceColors[PT.RunicPower] or { 0.00, 0.82, 1.00 }
				CP.rpBar:SetStatusBarColor(col[1], col[2], col[3], 1)
				CP.rpBar:SetMinMaxValues(0, 100)
				CP.rpBar:SetValue(65)
				CP.rpBar.Text:SetText(65)
				CP.rpBar.Text:SetShown(ns.db.classPower.showText)
				CP.rpBar:Show()
			end
		else
			CP:Update()
		end
	end)
	CP:Refresh()
	if not cfg.enabled then bar:Hide() end
end

function CP.LayoutBars()
	local bar = CP.bar
	if not bar then return end
	local cfg = ns.db.classPower
	local playerFrame = ns.UF and ns.UF.frames.player
	local rpH = cfg.dkRunicPowerHeight or cfg.height or 12
	local showRP = WantsRunicPower()
	bar:ClearAllPoints()
	if cfg.attached and playerFrame then
		local px = ns.Pixel(playerFrame)
		local lift = showRP and (rpH + px * 3) or 0
		bar:SetScale(1)
		bar:SetParent(playerFrame)
		bar:SetPoint("BOTTOMLEFT", playerFrame, "TOPLEFT", 0, px * 3 + lift)
		bar:SetPoint("BOTTOMRIGHT", playerFrame, "TOPRIGHT", 0, px * 3 + lift)
		bar:SetHeight(cfg.height)
		bar.SUIActive = false
	else
		bar:SetParent(UIParent)
		bar:SetScale(ns.db.scale)
		bar:SetSize(cfg.width, cfg.height)
		ns:ApplyPoint(bar, cfg.point)
		bar.SUIActive = cfg.enabled
	end
	if CP.rpBar then
		local px = ns.Pixel(bar)
		CP.rpBar:ClearAllPoints()
		CP.rpBar:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -px * 3)
		CP.rpBar:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -px * 3)
		CP.rpBar:SetHeight(rpH)
	end
end

function CP:Refresh()
	local bar = CP.bar
	if not bar then return end
	local cfg = ns.db.classPower
	CP.LayoutBars()
	ns.UpdateBackdrop(bar)
	ns.ApplyText(bar.Text, cfg.textStyle)
	if CP.rpBar then
		ns.UpdateBackdrop(CP.rpBar)
		ns.ApplyText(CP.rpBar.Text, cfg.textStyle)
	end
	bar.lastWidth = nil
	if CP.SyncEvents then CP.SyncEvents(cfg.enabled) end
	CP:UpdateResource()
end

ns:RegisterModule("ClassPower", CP)
