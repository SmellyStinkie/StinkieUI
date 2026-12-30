-- StinkieUI: PvP Assist (saved settings keep the old key, arenaAssist). Extras for arena and battlegrounds:
--   * "Healer in CC!" warning with the crowd-control icon, movable and sized
--   * Precognition (or any buff you list) on you, big and glowing
--   * enemy interrupt tracker: who kicked you or a teammate, and roughly when it's back
--   * Big Debuffs: crowd control, defensives and offensive cooldowns, big, right of enemy nameplates
--     (built on each nameplate in Nameplates.lua; settings live here)
-- Party trinkets and the party crowd-control glow live on the party frames (Party.lua).
--
-- Midnight rules this follows: aura matching is done by Blizzard's AuraContainer, and the
-- interrupter (name, class) arrives as hidden values that are only ever handed back to the game
-- for display, never read.
local _, ns = ...

local AA = {}
ns.ArenaAssist = AA

local issecret = ns.issecret
local function cfg() return ns.db.arenaAssist end
local function readable(v) return not issecret(v) and v ~= nil end

local function InstanceType()
	local _, t = IsInInstance()
	return t
end

local function Allowed(where)
	local t = InstanceType()
	if where == "always" then return true end
	if where == "arena" then return t == "arena" end
	return t == "arena" or t == "pvp"
end
AA.Allowed = Allowed

local function GlowCfg(prefix)
	local c = cfg()
	return { glow = c[prefix .. "Glow"], glowColor = c[prefix .. "GlowColor"], glowThickness = c[prefix .. "GlowThickness"] }
end

local function IconFrame(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.tex = f:CreateTexture(nil, "ARTWORK")
	f.tex:SetAllPoints()
	f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
	f.cd:SetAllPoints()
	f.cd:SetDrawEdge(false)
	f.cd:SetReverse(true)
	ns.IconBorder(f)
	return f
end

---------------------------------------------------------------------------
-- Healer in CC
---------------------------------------------------------------------------
local MAX_HEALERS = 8
local healerWatch = {} -- [i] = { container, unit }
AA.healerWatch = healerWatch
local lastSound = 0

local function HealerLabelStyle(fs)
	local c = cfg()
	ns.ApplyText(fs, c.healerTextStyle)
	fs:SetText(c.healerText or "")
end

local function StyleHealerButton(b)
	local c = cfg()
	local size = c.healerIconSize
	b:SetSize(size, size)
	local show = c.healerIcons and 1 or 0
	b.Icon:SetAlpha(show)
	if b.Cooldown then
		b.Cooldown:SetAlpha(show)
		b.Cooldown:SetCountdownFont(ns.AssistCountdownFont(size))
	end
	if b.SUIBorder and b.SUIBorder.SetAlpha then b.SUIBorder:SetAlpha(show) end
	ns.ApplyGlow(b, c.healerIcons and GlowCfg("healer") or { glow = "none" })
	if b.SUIWarning then HealerLabelStyle(b.SUIWarning) end
end

local function DecorateHealerButton(button, textParent)
	-- the warning text belongs to the icon, so it shows exactly while a CC icon does
	local fs = textParent:CreateFontString(nil, "OVERLAY")
	fs:SetPoint("BOTTOM", button, "TOP", 0, 6)
	button.SUIWarning = fs
	-- full style now: once created, the button can't be touched again during a match
	StyleHealerButton(button)
end

local function OnHealerIconShown()
	local c = cfg()
	if not c.healerSound or AA.testMode then return end
	local now = GetTime()
	if now - lastSound < 3 then return end
	lastSound = now
	PlaySound(SOUNDKIT.RAID_WARNING, "Master")
end

-- Restyles existing icons; waits until auras aren't secret (Auras.lua, ns.WhenAurasOpen).
local function StyleHealerButtons(container)
	if not container or not container.SUIButtons then return end
	ns.WhenAurasOpen(container, function()
		for _, b in ipairs(container.SUIButtons) do
			local ok, err = pcall(StyleHealerButton, b)
			if not ok then ns.Error(err); return end
		end
	end)
end

local function HealerContainer(i)
	local w = healerWatch[i]
	if w then return w end
	local c = cfg()
	local container = ns.CreateAuraContainer(AA.healerHolder, { { filter = ns.AuraFilters.cc, max = 1 } }, {
		size = c.healerIconSize, spacing = 4, anchor = "TOPLEFT", growthX = "RIGHT", growthY = "DOWN",
		disableMouse = true, assistCountdown = true,
		glow = function() return GlowCfg("healer") end,
		onShow = OnHealerIconShown,
		decorate = DecorateHealerButton,
		magicGlow = function() return cfg().magicGlow end,
	})
	w = { container = container }
	healerWatch[i] = w
	return w
end

local function LayoutHealer()
	local c = cfg()
	local holder = AA.healerHolder
	local size = c.healerIconSize
	local textH = (c.healerTextStyle.size or 40) + 6
	holder:SetSize(math.max(size, 320), size + textH)
	ns:ApplyPoint(holder, c.healerPoint)
	for _, w in ipairs(healerWatch) do
		w.container:ClearAllPoints()
		-- one icon, centered under the text
		w.container:SetPoint("TOPLEFT", holder, "TOP", -size / 2, -textH)
		StyleHealerButtons(w.container)
	end
	local p = AA.healerPreview
	p:SetSize(size, size)
	p:ClearAllPoints()
	p:SetPoint("TOP", holder, "TOP", 0, -textH)
	p.tex:SetAlpha(c.healerIcons and 1 or 0)
	p.cd:SetCountdownFont(ns.AssistCountdownFont(size))
	ns.ApplyGlow(p, c.healerIcons and GlowCfg("healer") or { glow = "none" })
	HealerLabelStyle(AA.healerLabel)
	AA.healerLabel:ClearAllPoints()
	AA.healerLabel:SetPoint("BOTTOM", p, "TOP", 0, 6)
end

-- Healers to watch: your party's healer(s) in arena, every healer in a battleground raid.
local function FindHealers()
	local list = {}
	if UnitGroupRolesAssigned("player") == "HEALER" then return list end
	local prefix, n = "party", 4
	if IsInRaid() and InstanceType() ~= "arena" then prefix, n = "raid", 40 end
	for i = 1, n do
		local u = prefix .. i
		local isMe = UnitIsUnit(u, "player")
		if issecret(isMe) then isMe = false end
		if UnitExists(u) and not isMe then
			local role = UnitGroupRolesAssigned(u)
			if readable(role) and role == "HEALER" then
				table.insert(list, u)
				if #list >= MAX_HEALERS then break end
			end
		end
	end
	return list
end

function AA:UpdateHealers()
	local c = cfg()
	local on = c.healerCC and Allowed(c.healerWhere) and not AA.testMode
	local units = on and FindHealers() or {}
	for i = 1, math.max(#units, #healerWatch) do
		local u = units[i]
		if u then
			local w = HealerContainer(i)
			w.unit = u
			ns.SetAuraUnit(w.container, u)
			StyleHealerButtons(w.container)
		elseif healerWatch[i] then
			healerWatch[i].unit = nil
			ns.SetAuraUnit(healerWatch[i].container, nil)
		end
	end
	LayoutHealer()
end

-- Far-away raid members: Blizzard stops evaluating their auras, so don't watch them then.
local function GateFarHealers()
	for _, w in ipairs(healerWatch) do
		if w.unit then
			local visible = UnitIsVisible(w.unit)
			if issecret(visible) then visible = true end
			ns.SetAuraUnit(w.container, visible and w.unit or nil)
		end
	end
end

---------------------------------------------------------------------------
-- Precognition (and any other buffs on you)
---------------------------------------------------------------------------
function AA:UpdatePrecog()
	local c = cfg()
	local holder = AA.precogHolder
	local size = c.precogSize
	holder:SetSize(size, size)
	ns:ApplyPoint(holder, c.precogPoint)
	if not AA.precog then
		AA.precog = ns.CreateAuraContainer(holder, { { filter = "HELPFUL", max = 3 } }, {
			size = size, spacing = 4, anchor = "TOPLEFT", growthX = "RIGHT", growthY = "DOWN",
			disableMouse = true, assistCountdown = true,
			glow = function() return GlowCfg("precog") end,
		})
		AA.precog:SetPoint("TOPLEFT", holder, "TOPLEFT")
	end
	ns.SetAuraGroupCandidates(AA.precog, 1, { includeSpellIDs = ns.SpellSet(c.precogSpells) or { [377362] = true } })
	ns.RestyleAuraButtons(AA.precog, GlowCfg("precog"), size, true)
	local on = c.precog and Allowed(c.precogWhere) and not AA.testMode
	ns.SetAuraUnit(AA.precog, on and "player" or nil)
	local p = AA.precogPreview
	p:SetSize(size, size)
	p.cd:SetCountdownFont(ns.AssistCountdownFont(size))
	ns.ApplyGlow(p, GlowCfg("precog"))
end

---------------------------------------------------------------------------
-- Enemy interrupts
---------------------------------------------------------------------------
-- Each class's main interrupt, used only when the kicker's class is readable (a kick on you).
-- The class alone can't tell specs apart, so where specs differ this is the spec most often seen
-- in arena. Cooldowns from warcraft.wiki.gg and Blizzard's 12.0 patch notes (checked Nov 2026):
--   melee interrupts are 15 s; Counter Shot, Counterspell and Spell Lock 24 s; Wind Shear 12 s
--   (30 s for Restoration); Quell 40 s, or 20 s with the usual talent; Shadow's Silence is 30 s
--   since 12.0.0; Balance's Solar Beam is 60 s.
local INTERRUPTS = {
	--  class          spell id   seconds   which spec this covers
	{ "ROGUE",        1766,      15 },   -- Kick
	{ "WARRIOR",      6552,      15 },   -- Pummel
	{ "DEATHKNIGHT",  47528,     15 },   -- Mind Freeze
	{ "DEMONHUNTER",  183752,    15 },   -- Disrupt
	{ "MONK",         116705,    15 },   -- Spear Hand Strike (Windwalker / Brewmaster)
	{ "PALADIN",      96231,     15 },   -- Rebuke (Retribution / Protection)
	{ "DRUID",        106839,    15 },   -- Skull Bash (Feral; Balance's Solar Beam is 60)
	{ "HUNTER",       147362,    24 },   -- Counter Shot (BM / MM; Survival's Muzzle is 15)
	{ "MAGE",         2139,      24 },   -- Counterspell
	{ "WARLOCK",      132409,    24 },   -- Spell Lock (Felhunter)
	{ "SHAMAN",       57994,     12 },   -- Wind Shear (Elemental / Enhancement; Restoration 30)
	{ "EVOKER",       351338,    20 },   -- Quell, with its cooldown talent
	{ "PRIEST",       15487,     30 },   -- Silence (Shadow)
}
local KICK_BY_CLASS = {}
for _, row in ipairs(INTERRUPTS) do
	KICK_BY_CLASS[row[1]] = { spell = row[2], seconds = row[3] }
end
local UNKNOWN_KICK = { spell = 1766, seconds = 15 } -- kicker's class hidden: Kick icon, 15 s estimate
local WATCH = { "player", "party1", "party2" }

AA.kicks = {}
local claimed = {}
local kickPool = {}

local function NewKickFrame()
	local f = table.remove(kickPool)
	if f then return f end
	f = IconFrame(AA.kickHolder)
	f.name = ns.CreateText(f, 10, "CENTER")
	f.name:SetPoint("TOP", f, "BOTTOM", 0, -2)
	f.name:SetWordWrap(false)
	return f
end

function AA:LayoutKicks()
	local c = cfg()
	local size = c.kickSize
	local holder = AA.kickHolder
	holder:SetSize(size * c.kickMax + 4 * (c.kickMax - 1), size + (c.kickNames and (c.kickNameStyle.size + 4) or 0))
	ns:ApplyPoint(holder, c.kickPoint)
	local dir = c.kickGrowth == "LEFT" and -1 or 1
	local anchor = dir == 1 and "TOPLEFT" or "TOPRIGHT"
	for i, f in ipairs(AA.kicks) do
		f:SetSize(size, size)
		f:ClearAllPoints()
		f:SetPoint(anchor, holder, anchor, dir * (i - 1) * (size + 4), 0)
		f.cd:SetCountdownFont(ns.AssistCountdownFont(size))
		ns.ApplyText(f.name, c.kickNameStyle)
		f.name:SetWidth(size + 16)
		f.name:SetShown(c.kickNames)
		ns.ApplyGlow(f, GlowCfg("kick"))
	end
end

local function RemoveKick(f)
	for i, k in ipairs(AA.kicks) do
		if k == f then
			table.remove(AA.kicks, i)
			f:Hide()
			f.cd:Clear()
			f.expires = nil
			table.insert(kickPool, f)
			break
		end
	end
	AA:LayoutKicks()
	if AA.SyncTicker then AA.SyncTicker() end
end

-- name / class may be hidden values: they go straight to SetText / SetAtlas, never compared.
function AA:AddKick(name, class, test)
	local c = cfg()
	local spell, duration
	local known = readable(class) and KICK_BY_CLASS[class]
	if known then
		spell, duration = known.spell, known.seconds
	end
	while #AA.kicks >= c.kickMax do RemoveKick(AA.kicks[1]) end
	local f = NewKickFrame()
	if spell then
		f.tex:SetTexture(C_Spell.GetSpellTexture(spell))
		ns.ZoomIcon(f.tex)
	else
		-- class icon from the hidden class token, or the generic Kick icon
		local ok = false
		if issecret(class) or class ~= nil then -- issecret first: a hidden value is never compared
			ok = pcall(f.tex.SetAtlas, f.tex, string.format("classicon-%s", class))
		end
		if not ok then
			f.tex:SetTexture(C_Spell.GetSpellTexture(UNKNOWN_KICK.spell))
			ns.ZoomIcon(f.tex)
		end
	end
	duration = duration or UNKNOWN_KICK.seconds
	if issecret(name) or name ~= nil then f.name:SetText(name) else f.name:SetText("") end
	f.cd:SetCooldown(GetTime(), duration)
	f.expires = (not test) and (GetTime() + duration) or nil
	table.insert(AA.kicks, f)
	f:Show()
	AA:LayoutKicks()
	if AA.SyncTicker then AA.SyncTicker() end
end

-- drop kicks whose cooldown has run out
local function ExpireKicks()
	local now = GetTime()
	for i = #AA.kicks, 1, -1 do
		local f = AA.kicks[i]
		if f.expires and f.expires <= now then RemoveKick(f) end
	end
end

local START = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true, UNIT_SPELLCAST_EMPOWER_START = true }

local function OnCastEvent(unit, event, ...)
	local target = ...
	if not issecret(target) and target ~= nil and target ~= unit then return end
	if START[event] then
		claimed[unit] = nil
		return
	end
	if claimed[unit] then return end
	local interruptedBy
	if event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		interruptedBy = select(4, ...)
	elseif event == "UNIT_SPELLCAST_EMPOWER_STOP" then
		interruptedBy = select(5, ...)
	end
	-- nil / empty = the cast just ended. A hidden value means someone interrupted it.
	if not issecret(interruptedBy) and (interruptedBy == nil or interruptedBy == "") then return end
	claimed[unit] = true
	local name = UnitNameFromGUID and UnitNameFromGUID(interruptedBy)
	local class = UnitClassFromGUID and select(2, UnitClassFromGUID(interruptedBy))
	AA:AddKick(name, class)
end

local kickFrames = {}
function AA:UpdateKickEvents()
	local c = cfg()
	local on = c.kicks and InstanceType() == "arena" and not AA.testMode
	for _, unit in ipairs(WATCH) do
		local f = kickFrames[unit]
		if not f then
			f = CreateFrame("Frame")
			f:SetScript("OnEvent", function(_, event, ...) OnCastEvent(unit, event, ...) end)
			kickFrames[unit] = f
		end
		f:UnregisterAllEvents()
		if on then
			for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_EMPOWER_START",
				"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_EMPOWER_STOP" }) do
				f:RegisterUnitEvent(e, unit)
			end
		end
		claimed[unit] = nil
	end
	if not on and not AA.testMode then
		while #AA.kicks > 0 do RemoveKick(AA.kicks[1]) end
	end
end

---------------------------------------------------------------------------
-- Arena Kill Alert (flat Stinkie-styled banner + optional sound; off by default).
-- Arena only (2v2, 3v3, Solo Shuffle, Skirmish — disabled in Blitz and BGs).
-- Fires when an enemy player on arena1-3 dies (ignoring Feign Death and stealth).
---------------------------------------------------------------------------
local kbLastAt = 0
local kbFadeUntil = 0
local kbVolToken = 0
local kbArenaDead = {}
local KB_MASTER = "Sound_MasterVolume"
local KB_SOUND_SECS = 2

function AA.ResetKBState()
	kbLastAt = 0
	kbFadeUntil = 0
	wipe(kbArenaDead)
end

function AA.RestoreKBVolume()
	local was = StinkieUIDB and StinkieUIDB.popVolumeWas
	if not was then return end
	StinkieUIDB.popVolumeWas = nil
	if C_CVar and C_CVar.SetCVar then pcall(C_CVar.SetCVar, KB_MASTER, was) end
end

local function AdjustKBVolume()
	local pct = tonumber(cfg().killingBlowVolume) or 100
	if pct == 100 or type(StinkieUIDB) ~= "table" or StinkieUIDB.popVolumeWas then return false end
	if not (C_CVar and C_CVar.GetCVar and C_CVar.SetCVar) then return false end
	local cur = tonumber(C_CVar.GetCVar(KB_MASTER))
	if not cur then return false end
	local target = math.max(0, math.min(1, cur * math.max(pct, 0) / 100))
	StinkieUIDB.popVolumeWas = tostring(cur)
	if not pcall(C_CVar.SetCVar, KB_MASTER, tostring(target)) then AA.RestoreKBVolume(); return false end
	kbVolToken = kbVolToken + 1
	local token = kbVolToken
	C_Timer.After(KB_SOUND_SECS, function()
		if token == kbVolToken then AA.RestoreKBVolume() end
	end)
	return true
end

function AA.PlayKBSound()
	if not PlaySound then return false end
	local kit = ns.SoundKit and ns.SoundKit(cfg().killingBlowSoundName or "readyCheck")
	if not kit then return false end
	pcall(AdjustKBVolume)
	pcall(PlaySound, kit, "Master")
	return true
end

local function LayoutKB()
	local f = AA.kbHolder
	if not f then return end
	local c = cfg()
	local style = c.killingBlowTextStyle or { size = 34, outline = "THICKOUTLINE", color = { 0.75, 0.80, 0.16 } }
	ns.ApplyText(f.text, style)
	local sz = style.size or 34
	local label = (c.killingBlowText and c.killingBlowText ~= "") and c.killingBlowText or "ENEMY DOWN!"
	if not f.text:GetText() or f.text:GetText() == "" then f.text:SetText(label) end
	local tw = f.text.GetStringWidth and f.text:GetStringWidth() or 0
	if issecret(tw) or type(tw) ~= "number" or tw <= 0 then
		tw = sz * math.max(6, #label) * 0.58
	end
	local w = math.max(240, math.ceil(tw + 28))
	local subH = (c.killingBlowShowVictim and 22) or 4
	f:SetSize(w, math.ceil(sz + subH + 14))
	if f.line then
		local col = style.color or ns.ACCENT
		f.line:SetWidth(math.max(140, math.min(w - 20, math.ceil(tw))))
		f.line:SetColorTexture(col[1], col[2], col[3], 0.85)
	end
	ns:ApplyPoint(f, c.killingBlowPoint)
	f.SUIActive = c.killingBlow and true or false
end

function AA.ShowKillingBlow(victim, isTest, playSound)
	local f = AA.kbHolder
	if not f then return false end
	local c = cfg()
	if not isTest then
		if not c.killingBlow or InstanceType() ~= "arena" then return false end
		local now = GetTime()
		if now - kbLastAt < 0.25 then return false end
		kbLastAt = now
	end
	local label = (c.killingBlowText and c.killingBlowText ~= "") and c.killingBlowText or "ENEMY DOWN!"
	if c.killingBlowShowVictim and type(victim) == "string" and not issecret(victim) and victim ~= "" then
		f.text:SetText(label)
		f.sub:SetText(victim)
		f.sub:Show()
	else
		f.text:SetText(label)
		f.sub:Hide()
	end
	LayoutKB()
	if c.killingBlowSound and (not isTest or playSound) then
		AA.PlayKBSound()
	end
	f:SetAlpha(1)
	f:Show()
	if isTest and AA.testMode then
		kbFadeUntil = 0
		f:SetScript("OnUpdate", nil)
	else
		local dur = math.max(0.6, tonumber(c.killingBlowDuration) or 2.0)
		local born = GetTime()
		kbFadeUntil = born + dur
		f:SetScript("OnUpdate", function(self)
			if AA.testMode then self:SetScript("OnUpdate", nil); self:SetAlpha(1); return end
			local left = kbFadeUntil - GetTime()
			if left <= 0 then
				self:SetScript("OnUpdate", nil)
				self:Hide()
			elseif left < 0.5 then
				self:SetAlpha(left / 0.5)
			else
				self:SetAlpha(1)
			end
		end)
	end
	return true
end

local function ArenaVictimLabel(slot, unit)
	if UnitName then
		local ok, name = pcall(UnitName, unit)
		if ok and readable(name) and type(name) == "string" and name ~= "" then return name end
	end
	if slot and GetArenaOpponentSpec and GetSpecializationInfoByID then
		local ok, specID = pcall(GetArenaOpponentSpec, slot)
		if ok and readable(specID) and type(specID) == "number" and specID > 0 then
			local ok2, _, specName = pcall(GetSpecializationInfoByID, specID)
			if ok2 and readable(specName) and type(specName) == "string" and specName ~= "" then
				return specName
			end
		end
	end
	return nil
end

function AA.CheckArenaKill(unit)
	if not cfg().killingBlow or InstanceType() ~= "arena" then return false end
	if type(unit) ~= "string" then return false end
	local slot = tonumber(unit:match("^arena([123])$"))
	if not slot then return false end
	if not UnitExists(unit) then return false end
	if UnitIsFeignDeath then
		local okF, feign = pcall(UnitIsFeignDeath, unit)
		if okF and not issecret(feign) and feign then return false end
	end
	if not UnitIsDeadOrGhost then return false end
	local okD, dead = pcall(UnitIsDeadOrGhost, unit)
	if not (okD and not issecret(dead)) then return false end
	if not dead then
		kbArenaDead[unit] = nil
		return false
	end
	if kbArenaDead[unit] then return false end
	kbArenaDead[unit] = true
	return AA.ShowKillingBlow(ArenaVictimLabel(slot, unit))
end

function AA.UpdateKB()
	local f = AA.kbHolder
	if not f then return end
	LayoutKB()
	if AA.testMode and cfg().killingBlow then
		AA.ShowKillingBlow("Discipline", true)
	elseif kbFadeUntil <= GetTime() then
		f:SetScript("OnUpdate", nil)
		f:Hide()
	end
end

---------------------------------------------------------------------------
-- Test mode (also while frames are unlocked)
---------------------------------------------------------------------------
local TEST_KICKS = { { "Emberfall", "MAGE" }, { "Longshot", "HUNTER" }, { "Nightblade", "ROGUE" } }

function AA:SetTestMode(on)
	AA.testMode = on or nil
	local c = cfg()
	AA.healerPreview:SetShown(on and c.healerCC and true or false)
	AA.healerLabel:SetShown(on and c.healerCC and true or false)
	if on then AA.healerPreview.cd:SetCooldown(GetTime(), 6) end
	AA.precogPreview:SetShown(on and c.precog and true or false)
	if on then AA.precogPreview.cd:SetCooldown(GetTime(), 4) end
	while #AA.kicks > 0 do RemoveKick(AA.kicks[1]) end
	if on and c.kicks then
		for i = 1, math.min(c.kickMax, #TEST_KICKS) do
			AA:AddKick(TEST_KICKS[i][1], TEST_KICKS[i][2], true)
		end
	end
	AA:Refresh()
end

---------------------------------------------------------------------------
-- Module
---------------------------------------------------------------------------
local function Holder(name, key, label, pointKey)
	local f = CreateFrame("Frame", name, UIParent)
	f:SetFrameStrata("HIGH")
	f:SetSize(40, 40)
	ns:RegisterMover(key, f, label,
		function() return cfg()[pointKey] end,
		function(p) cfg()[pointKey] = p end)
	return f
end

function AA:Init()
	AA.healerHolder = Holder("StinkieUI_HealerCC", "healerCC", "Healer in CC", "healerPoint")
	AA.precogHolder = Holder("StinkieUI_Precog", "precog", "Precognition", "precogPoint")
	AA.kickHolder = Holder("StinkieUI_EnemyKicks", "enemyKicks", "Enemy Kicks", "kickPoint")
	local kb = Holder("StinkieUI_KillingBlow", "killingBlow", "Arena Kill", "killingBlowPoint")
	kb.text = kb:CreateFontString(nil, "OVERLAY")
	kb.text:SetPoint("TOP", 0, -2)
	kb.text:SetJustifyH("CENTER")
	kb.line = kb:CreateTexture(nil, "ARTWORK")
	kb.line:SetHeight(2)
	kb.line:SetPoint("TOP", kb.text, "BOTTOM", 0, -3)
	kb.line:SetWidth(180)
	kb.sub = ns.CreateText(kb, 14, "CENTER")
	kb.sub:SetPoint("TOP", kb.line, "BOTTOM", 0, -3)
	kb.sub:SetTextColor(ns.BRAND.cream[1], ns.BRAND.cream[2], ns.BRAND.cream[3])
	kb:Hide()
	AA.kbHolder = kb

	-- test-mode stand-ins
	local hp = IconFrame(AA.healerHolder)
	hp.tex:SetTexture(C_Spell.GetSpellTexture(118)) -- Polymorph
	ns.ZoomIcon(hp.tex)
	hp:Hide()
	AA.healerPreview = hp
	AA.healerLabel = AA.healerHolder:CreateFontString(nil, "OVERLAY")
	AA.healerLabel:Hide()
	local pp = IconFrame(AA.precogHolder)
	pp:SetAllPoints()
	pp.tex:SetTexture(C_Spell.GetSpellTexture(377362) or [[Interface\Icons\Spell_Holy_HolyGuidance]])
	ns.ZoomIcon(pp.tex)
	pp:Hide()
	AA.precogPreview = pp

	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED",
		"PVP_MATCH_STATE_CHANGED", "ARENA_PREP_OPPONENT_SPECIALIZATIONS" }) do
		ev:RegisterEvent(e)
	end
	ev:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" or event == "ARENA_PREP_OPPONENT_SPECIALIZATIONS" then
			wipe(kbArenaDead)
		elseif event == "PVP_MATCH_STATE_CHANGED" then
			local st = C_PvP and C_PvP.GetActiveMatchState and C_PvP.GetActiveMatchState()
			local MS = Enum and Enum.PvPMatchState
			if st and MS and (st == MS.Inactive or st == MS.StartUp or st == MS.Waiting) then
				wipe(kbArenaDead)
			end
		end
		AA:Refresh()
	end)
	ns:On("PVP_MATCH_ACTIVE", function() wipe(kbArenaDead) end)
	-- Only listen to UNIT_HEALTH / UNIT_FLAGS while in an arena with Arena Kill enabled,
	-- avoiding hundreds of wasted event calls/sec in raids and Mythic+.
	local kbEv = CreateFrame("Frame")
	kbEv:SetScript("OnEvent", function(_, _, u)
		if u then AA.CheckArenaKill(u) end
	end)
	AA.kbEv = kbEv
	function AA.SyncKBEvents()
		local want = cfg().killingBlow and InstanceType() == "arena"
		if want and not kbEv.listening then
			kbEv.listening = true
			kbEv:RegisterEvent("UNIT_HEALTH")
			kbEv:RegisterEvent("UNIT_FLAGS")
			kbEv:RegisterEvent("ARENA_OPPONENT_UPDATE")
		elseif not want and kbEv.listening then
			kbEv.listening = nil
			kbEv:UnregisterAllEvents()
		end
	end
	ns:On("PLAYER_LOGOUT", AA.RestoreKBVolume)
	AA.RestoreKBVolume()
	-- Dedicated 0.5s ticker frame sleeps whenever neither raid healer gating nor kick expiry is needed.
	local ticker = CreateFrame("Frame")
	ticker:Hide()
	AA.ticker = ticker
	function AA.SyncTicker()
		local want = (IsInRaid() and not AA.testMode and cfg().healerCC) or (#AA.kicks > 0)
		ticker:SetShown(want and true or false)
	end
	local elapsed = 0
	ticker:SetScript("OnUpdate", ns.Timed("PvP Assist", function(_, dt)
		elapsed = elapsed + dt
		if elapsed < 0.5 then return end
		elapsed = 0
		if IsInRaid() and not AA.testMode then GateFarHealers() end
		if #AA.kicks > 0 then ExpireKicks() end
	end))

	table.insert(ns.lockCallbacks, function(unlocked)
		if unlocked then
			AA.testFromUnlock = not AA.testMode
			AA:SetTestMode(true)
		elseif AA.testFromUnlock then
			AA.testFromUnlock = nil
			AA:SetTestMode(false)
		end
	end)
	AA.InitConquestProgress()
	AA:Refresh()
end

---------------------------------------------------------------------------
-- Seasonal PvP Title Progress on the PvP Rated tab (ConquestFrame)
-- Shows Legend (x/100), Strategist (x/25), and Gladiator (x/50) next to the
-- Solo Shuffle, BG Blitz, and 3v3 ratings. Uses weak-keyed tables only (zero taint).
---------------------------------------------------------------------------
local conquestLabels = setmetatable({}, { __mode = "k" })
AA.conquestLabels = conquestLabels

local TITLE_DEFS = {
	{ key = "legend", label = "Legend", prefix = "^Legend:", defaultReq = 100, field = "RatedSoloShuffle", bracket = 7 },
	{ key = "strategist", label = "Strategist", prefix = "^Strategist:", defaultReq = 25, field = "RatedBGBlitz", bracket = 9 },
	{ key = "gladiator", label = "Gladiator", prefix = "^Gladiator:", defaultReq = 50, field = "Arena3v3", bracket = 2 },
}
local seasonAchCache = nil

function AA.ClearConquestCache()
	seasonAchCache = nil
end

local function CurrentSeasonPhrase()
	-- Try the PvP window title first ("Player vs. Player (Midnight Season 2)" -> "Midnight Season 2")
	local titleText = _G.PVEFrameTitleText and _G.PVEFrameTitleText.GetText and _G.PVEFrameTitleText:GetText()
	if type(titleText) == "string" and not ns.issecret(titleText) then
		local inside = titleText:match("%(([^%)]+Season%s+%d+[^%)]*)%)")
		if inside and inside ~= "" then return inside end
	end
	-- Fallback to the active season reward achievement name
	if C_PvP and C_PvP.GetPVPSeasonRewardAchievementID and GetAchievementInfo then
		local ok, rewID = pcall(C_PvP.GetPVPSeasonRewardAchievementID)
		if ok and rewID and rewID > 0 then
			local okA, _, name = pcall(GetAchievementInfo, rewID)
			if okA and type(name) == "string" then
				local phrase = name:match(":%s*(.+)$")
				if phrase and phrase:find("Season", 1, true) then return phrase end
			end
		end
	end
	return nil
end

local function ScanSeasonTitleIDs()
	if seasonAchCache then return seasonAchCache end
	if not (GetCategoryNumAchievements and GetAchievementInfo) then
		return {}
	end
	local phrase = CurrentSeasonPhrase()
	local dispSeason
	if C_PvP and C_PvP.GetUIDisplaySeason then
		local ok, s = pcall(C_PvP.GetUIDisplaySeason)
		if ok and type(s) == "number" and s > 0 then dispSeason = s end
	end
	local seasonNeedle = dispSeason and ("Season " .. dispSeason) or nil
	local best = {} -- key -> { id, tier } (tier 3 = exact phrase, 2 = Season N, 1 = any highest ID)
	local tier3Count, scanned = 0, 0
	local MAX_SCAN = 1200

	local function ScanCat(catID)
		if tier3Count >= #TITLE_DEFS or scanned >= MAX_SCAN then return end
		local okN, num = pcall(GetCategoryNumAchievements, catID)
		if not (okN and type(num) == "number" and num > 0) then return end
		for idx = 1, num do
			scanned = scanned + 1
			if scanned > MAX_SCAN then return end
			local achID, name = GetAchievementInfo(catID, idx)
			if type(achID) == "number" and type(name) == "string" then
				for i = 1, #TITLE_DEFS do
					local def = TITLE_DEFS[i]
					if name:find(def.prefix) then
						local tier = 1
						if phrase and name:find(phrase, 1, true) then
							tier = 3
						elseif seasonNeedle and name:find(seasonNeedle, 1, true) then
							tier = 2
						end
						local cur = best[def.key]
						if not cur or tier > cur.tier or (tier == cur.tier and achID > cur.id) then
							if tier == 3 and (not cur or cur.tier < 3) then tier3Count = tier3Count + 1 end
							best[def.key] = { id = achID, tier = tier }
							if tier3Count >= #TITLE_DEFS then return end
						end
					end
				end
			end
		end
	end

	-- Fast path: Feats of Strength -> Player vs. Player (15270) holds Legend / Strategist / Gladiator.
	ScanCat(15270)
	-- Fallback only if all 3 weren't found at exact season match in 15270: check PvP (95) and its subcategories.
	-- Never scan all of Feats of Strength (81), which contains thousands of unrelated achievements.
	if tier3Count < #TITLE_DEFS and scanned < MAX_SCAN and GetCategoryList and GetCategoryInfo then
		local okC, list = pcall(GetCategoryList)
		if okC and type(list) == "table" then
			for _, catID in ipairs(list) do
				if catID ~= 15270 then
					local okI, cname, parentID = pcall(GetCategoryInfo, catID)
					if okI and (catID == 95 or parentID == 95
						or (parentID == 81 and type(cname) == "string" and cname:find("Player vs. Player", 1, true))) then
						ScanCat(catID)
						if tier3Count >= #TITLE_DEFS or scanned >= MAX_SCAN then break end
					end
				end
			end
		end
	end

	local ids = {}
	for k, v in pairs(best) do ids[k] = v.id end
	seasonAchCache = ids
	return ids
end

local function ReadAchievementProgress(achID, defaultReq)
	if not (achID and GetAchievementInfo) then return nil end
	local ok, _, _, _, completed = pcall(GetAchievementInfo, achID)
	if not ok then return nil end
	local bestCur, bestReq = 0, defaultReq
	if GetAchievementNumCriteria and GetAchievementCriteriaInfo then
		local okN, n = pcall(GetAchievementNumCriteria, achID)
		if okN and type(n) == "number" and n > 0 then
			local pickedReq = 0
			for ci = 1, n do
				local okC, _, _, _, qty, req = pcall(GetAchievementCriteriaInfo, achID, ci)
				if okC and type(req) == "number" and req > pickedReq then
					pickedReq = req
					bestCur = tonumber(qty) or 0
					bestReq = req
				end
			end
		end
	end
	if completed then bestCur = bestReq end
	return { cur = math.min(bestCur, bestReq), req = bestReq, done = completed and true or (bestCur >= bestReq) }
end

function AA.FindSeasonPvPTitleProgress()
	local ids = ScanSeasonTitleIDs()
	local out = {}
	for _, def in ipairs(TITLE_DEFS) do
		local prog = ReadAchievementProgress(ids[def.key], def.defaultReq)
		if prog then out[def.key] = prog end
	end
	return out
end

local function FindConquestButton(cf, def)
	if cf[def.field] then return cf[def.field] end
	if cf.GetChildren then
		for _, child in ipairs({ cf:GetChildren() }) do
			if child and child.bracketIndex == def.bracket then return child end
		end
	end
	return nil
end

function AA.UpdateConquestProgress()
	local cf = _G.ConquestFrame
	if ns.IS_FOREVER or not cf then return end
	local on = ns.db and ns.db.arenaAssist and ns.db.arenaAssist.conquestProgress ~= false
	-- Never scan achievements while the PvP Rated tab isn't open (avoids freezes on zone/roster events)
	if on and cf.IsShown and not cf:IsShown() then return end
	local prog = on and AA.FindSeasonPvPTitleProgress() or nil
	for _, def in ipairs(TITLE_DEFS) do
		local btn = FindConquestButton(cf, def)
		if btn then
			local fs = conquestLabels[btn]
			local p = prog and prog[def.key]
			if on and p and btn.CurrentRating then
				if not fs then
					fs = btn:CreateFontString(nil, "OVERLAY")
					ns.SetFont(fs, 9, "OUTLINE")
					fs:SetJustifyH("LEFT")
					fs:SetPoint("LEFT", btn.CurrentRating, "RIGHT", 8, 0)
					conquestLabels[btn] = fs
				end
				if p.done then
					fs:SetText(string.format("|cffffd233%d/%d|r", p.cur, p.req))
				elseif p.cur > 0 then
					fs:SetText(string.format("|cffffffff%d/%d|r", p.cur, p.req))
				else
					fs:SetText(string.format("|cff888888%d/%d|r", p.cur, p.req))
				end
				fs:Show()
			elseif fs then
				fs:Hide()
			end
		end
	end
end

function AA.InitConquestProgress()
	if ns.IS_FOREVER then return end
	local function TryHook()
		if _G.ConquestFrame_Update and not AA.hookedConquest then
			AA.hookedConquest = true
			hooksecurefunc("ConquestFrame_Update", function()
				pcall(AA.UpdateConquestProgress)
			end)
			if _G.ConquestFrame and _G.ConquestFrame.HookScript then
				_G.ConquestFrame:HookScript("OnShow", function()
					pcall(AA.UpdateConquestProgress)
				end)
			end
			if _G.ConquestFrame and _G.ConquestFrame:IsShown() then
				pcall(AA.UpdateConquestProgress)
			end
		end
	end
	TryHook()
	ns:On("ADDON_LOADED", TryHook)
	ns:On("ACHIEVEMENT_EARNED", function()
		seasonAchCache = nil
		if _G.ConquestFrame and _G.ConquestFrame:IsShown() then pcall(AA.UpdateConquestProgress) end
	end)
	ns:On("CRITERIA_UPDATE", function()
		if _G.ConquestFrame and _G.ConquestFrame:IsShown() then pcall(AA.UpdateConquestProgress) end
	end)
end

function AA:Refresh()
	if not AA.healerHolder then return end
	for _, h in ipairs({ AA.healerHolder, AA.precogHolder, AA.kickHolder, AA.kbHolder }) do
		if h then h:SetScale(ns.db.scale) end
	end
	-- each part on its own, so a failure in one can't switch off the others
	for _, fn in ipairs({ AA.UpdateHealers, AA.UpdatePrecog, AA.UpdateKickEvents, AA.LayoutKicks, AA.UpdateKB, AA.UpdateConquestProgress, AA.SyncKBEvents, AA.SyncTicker }) do
		if fn then
			local ok, err = pcall(fn, AA)
			if not ok then ns.Error(err) end
		end
	end
end

ns:RegisterModule("ArenaAssist", AA)
