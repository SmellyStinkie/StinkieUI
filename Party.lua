-- StinkieUI: party frames, styled like arena frames (CC / defensive icons on the side).
local _, ns = ...

local UF = ns.UF
local Party = {}
ns.Party = Party
Party.frames = {}

local issecret = ns.issecret

local function InArena()
	local _, t = IsInInstance()
	return t == "arena"
end

function Party.MajorCDAllowed(where, instanceType)
	local w = where or "always"
	if w == "always" then return true end
	local t = instanceType
	if t == nil then _, t = IsInInstance() end
	if w == "pvp" then return t == "arena" or t == "pvp" end
	if w == "pvpMplus" then return t == "arena" or t == "pvp" or t == "party" end
	if w == "mplus" then return t == "party" end
	return true
end

function Party.MajorCDSize(cfg)
	local s = tonumber(cfg and cfg.majorCDSize) or 0
	return s > 0 and s or (cfg and cfg.height or 34)
end

local function MajorCDGlow(kind)
	local AA = ns.db and ns.db.arenaAssist
	if not AA then return { glow = "none" } end
	local p = kind == "off" and "partyOff" or "partyDef"
	return { glow = AA[p .. "Glow"], glowColor = AA[p .. "GlowColor"], glowThickness = AA[p .. "GlowThickness"] }
end

local function ShouldShowPower(f)
	local mode = ns.db.party.power
	if mode == "none" then return false end
	if mode == "all" then return true end
	local role = UnitGroupRolesAssigned(f.unit)
	if issecret(role) then return true end
	return role == "HEALER"
end

-- A summon or a resurrection on its way to this player: one icon in the middle of the health
-- bar, the game's own art for each. A summon comes first. An answer the game hides shows nothing.
local STATUS_ATLAS = {
	summonPending = "RaidFrame-Icon-SummonPending",
	summonAccepted = "RaidFrame-Icon-SummonAccepted",
	summonDeclined = "RaidFrame-Icon-SummonDeclined",
	resurrect = "RaidFrame-Icon-Rez",
}
Party.STATUS_ATLAS = STATUS_ATLAS

function Party.StatusState(unit)
	local summon = C_IncomingSummon
	if summon and summon.HasIncomingSummon and summon.IncomingSummonStatus then
		local has = summon.HasIncomingSummon(unit)
		if not issecret(has) and has then
			local status, E = summon.IncomingSummonStatus(unit), Enum.SummonStatus
			if E and not issecret(status) then
				if status == E.Pending then return "summonPending" end
				if status == E.Accepted then return "summonAccepted" end
				if status == E.Declined then return "summonDeclined" end
			end
		end
	end
	local res = UnitHasIncomingResurrection(unit)
	if not issecret(res) and res then return "resurrect" end
	return nil
end

function Party.ShowStatus(f, state)
	local icon = f.StatusIcon
	if not icon then return end
	if state and STATUS_ATLAS[state] and ns.db.party.statusIcons then
		icon:SetAtlas(STATUS_ATLAS[state])
		icon:Show()
	else
		icon:Hide()
	end
end

local READY_ART = {
	ready = [[Interface\RaidFrame\ReadyCheck-Ready]],
	notready = [[Interface\RaidFrame\ReadyCheck-NotReady]],
	waiting = [[Interface\RaidFrame\ReadyCheck-Waiting]],
}
local READY_SECONDS = 6
Party.READY_ART = READY_ART

function Party.ShowReady(f, status)
	f.readyStatus = status
	local icon = f.Ready
	if not icon then return end
	local art = status and READY_ART[status]
	if art and ns.db.party.readyCheck ~= false then
		icon:SetTexture(art)
		icon:Show()
	else
		icon:Hide()
	end
end

function Party.UpdateReady(f)
	if f.previewData then return end
	local status = f.unit and UnitExists(f.unit) and GetReadyCheckStatus and GetReadyCheckStatus(f.unit) or nil
	if issecret(status) then status = nil end
	Party.ShowReady(f, status)
end

-- When a ready check ends, anyone still waiting counts as not ready, and icons stay up briefly.
function Party.FinishReady()
	Party.readyRun = (Party.readyRun or 0) + 1
	local run = Party.readyRun
	for _, f in ipairs(Party.frames) do
		if f.readyStatus == "waiting" then Party.ShowReady(f, "notready") end
	end
	C_Timer.After(READY_SECONDS, function()
		if Party.readyRun ~= run then return end
		for _, f in ipairs(Party.frames) do Party.ShowReady(f, nil) end
	end)
end

function Party.UpdateStatus(f)
	if f.previewData then return end -- test mode shows its own sample
	Party.ShowStatus(f, f.unit and UnitExists(f.unit) and Party.StatusState(f.unit) or nil)
end

-- Health/power split is done on the non-secure bars, so it can change in combat.
local function PostUpdate(f)
	local cfg = ns.db.party
	local px = ns.Pixel(f)
	local showPower = ShouldShowPower(f)
	local h = cfg.height
	f.Power:SetShown(showPower)
	f.PowerSeparator:SetShown(showPower)
	if showPower then
		f.Health:SetHeight(h - cfg.powerHeight - px)
		UF.UpdatePower(f, true)
	else
		f.Health:SetHeight(h)
	end

	local role = UnitGroupRolesAssigned(f.unit)
	if cfg.healerIcon ~= false and not issecret(role) and role == "HEALER" then
		f.RoleIcon:Show()
	else
		f.RoleIcon:Hide()
	end
	f.TankIcon:SetShown(cfg.tankIcon and not issecret(role) and role == "TANK" or false)
	Party.UpdateStatus(f)
	Party.UpdateTargetHighlight(f)
	-- the aura containers watch this frame's unit (they show nothing until told which one)
	local function watch(container, on)
		if not container then return end
		ns.SetAuraUnit(container, on and f.unit or nil)
		container:SetShown(on and true or false)
	end
	-- a party member far away (another zone, out of sight) only syncs some of their auras and
	-- the filters stop working on them, so odd buffs like Enlisted showed up: no icons then
	local near = Party.Visible(f)
	f.SUINear = near
	watch(f.CCIcons, cfg.ccIcon and near)
	local showMajor = Party.MajorCDAllowed(cfg.majorCDWhere)
	local wantDef = cfg.defensiveIcon and true or false
	local wantOff = cfg.offensiveIcon and true or false
	if f.DefIcons then
		ns.SetAuraGroupEnabled(f.DefIcons, 1, wantDef)
		ns.SetAuraGroupEnabled(f.DefIcons, 2, wantDef)
		ns.SetAuraGroupEnabled(f.DefIcons, 3, wantOff)
	end
	watch(f.DefIcons, showMajor and (wantDef or wantOff) and near)
	watch(f.DispelIcons, cfg.dispelIcons and near)
	watch(f.BuffIcons, cfg.buffs and near)
	watch(f.DispelTint, cfg.dispelColor and near)
	watch(f.DispelBorder, cfg.dispelBorder and near)
end

-- which buffs the buff icons show: your own, or everyone's (big defensives have their own icon)
Party.BUFF_FILTERS = {
	mine = "HELPFUL|PLAYER|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE",
	all = "HELPFUL|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE",
}

-- Where the dispellable debuffs go, as SetPoint arguments without the frame: their usual spot
-- (under the frame, or beside it after the crowd control icons) moved by the X / Y offsets, so
-- they can sit on the health bar. sideOffset: how far out the side spot starts; k: the icon's
-- place in the row (the stand-ins are placed one by one), step: icon size plus spacing.
function Party.DispelPoint(cfg, other, sideOffset, k, step)
	local dx, dy = cfg.dispelX or 0, cfg.dispelY or 0
	local along = ((k or 1) - 1) * (step or 0)
	if cfg.dispelPosition == "SIDE" then
		if other == "LEFT" then return "TOPRIGHT", "TOPLEFT", -sideOffset - along + dx, dy end
		return "TOPLEFT", "TOPRIGHT", sideOffset + along + dx, dy
	elseif cfg.dispelPosition == "HEALTH" then
		return "BOTTOMLEFT", "BOTTOMLEFT", along + dx, dy -- in the health bar's bottom left corner
	end
	return "TOPLEFT", "BOTTOMLEFT", along + dx, -3 + dy
end

-- what the dispellable debuffs are placed against: the health bar, the frame, or the castbar
-- under the frame when they go in the row below
function Party.DispelRelative(f, cfg)
	if cfg.dispelPosition == "HEALTH" then return f.Health or f end
	if cfg.dispelPosition ~= "SIDE" and f.Castbar and cfg.castbar.enabled then return f.Castbar end
	return f
end

-- the size of a dispellable debuff icon: your own, or 60% of the frame's height
-- Where the raid icon's centre sits on the frame: the chosen edge or the middle, moved by X / Y.
local MARKER_POINTS = { TOP = true, BOTTOM = true, LEFT = true, RIGHT = true, CENTER = true }
function Party.MarkerPoint(cfg)
	local where = MARKER_POINTS[cfg.markerAnchor] and cfg.markerAnchor or "TOP"
	return where, tonumber(cfg.markerX) or 0, tonumber(cfg.markerY) or 0
end

function Party.DispelSize(cfg)
	local s = tonumber(cfg.dispelSize) or 0
	return s > 0 and s or math.floor(cfg.height * 0.6)
end

-- the height of the row of icons under a frame (dispellable debuffs and / or buffs), 0 without one
function Party.RowBelow(cfg)
	local h = 0
	if cfg.dispelIcons and (cfg.dispelPosition or "BELOW") == "BELOW" then h = Party.DispelSize(cfg) end
	if cfg.buffs and cfg.buffPosition == "BELOW" then h = math.max(h, cfg.buffSize) end
	return h
end

function Party.Visible(f)
	if f.preview or not f.unit or f.unit == "player" then return true end
	local ok, v = pcall(UnitIsVisible, f.unit)
	if not ok or issecret(v) then return true end
	return v and true or false
end

function Party.UpdateTargetHighlight(f)
	if not f.Highlight then return end
	if f.preview then
		f.Highlight:SetAlpha(0)
		return
	end
	f.Highlight:SetAlphaFromBoolean(UnitIsUnit(f.unit, "target"), 1, 0)
end

local function UpdateRange(f)
	-- came into or went out of sight: switch the aura icons on / off
	if not f.preview and f.unit and f.SUINear ~= nil and Party.Visible(f) ~= f.SUINear then PostUpdate(f) end
	if f.preview or f.unit == "player" or not ns.db.party.rangeFade then
		f:SetAlpha(1)
		return
	end
	local inRange = UnitInRange(f.unit)
	f:SetAlphaFromBoolean(inRange, 1, 0.45)
end

local function OnEventExtra(f, event)
	if event == "PLAYER_TARGET_CHANGED" then
		Party.UpdateTargetHighlight(f)
	elseif event == "INCOMING_SUMMON_CHANGED" or event == "INCOMING_RESURRECT_CHANGED" then
		Party.UpdateStatus(f)
	end
end

local function CreateHighlight(f)
	local hl = CreateFrame("Frame", nil, f)
	hl:SetAllPoints()
	hl:SetFrameLevel(f.TextLayer:GetFrameLevel() + 1)
	local edges = {}
	for i = 1, 4 do
		local t = hl:CreateTexture(nil, "OVERLAY")
		t:SetColorTexture(1, 1, 1, 1)
		edges[i] = t
	end
	hl.edges = edges
	hl:SetAlpha(0)
	f.Highlight = hl
	return hl
end

local function LayoutHighlight(f)
	-- the outline on your target (thickness, color, opacity, glow)
	local cfg = ns.db.party
	ns.ApplyTargetBorder(f.Highlight, f, cfg.targetColor, cfg.targetThickness or 1, cfg.targetAlpha or 1, cfg.targetGlow)
	Party.UpdateTargetHighlight(f)
end

-- party1-4 show while that unit exists; your own frame only while you're in a group
-- (a state driver, since "player" always exists)
function Party.Watch(f)
	if f.unit == "player" then RegisterStateDriver(f, "visibility", "[group] show; hide") else RegisterUnitWatch(f) end
end
function Party.Unwatch(f)
	if f.unit == "player" then UnregisterStateDriver(f, "visibility") else UnregisterUnitWatch(f) end
end

local function CreatePartyFrame(unit, index)
	local f = UF.CreateFrame(unit, "StinkieUI_Party" .. index, true)
	Party.Watch(f)
	f.forceClassColor = true
	f.PostUpdate = PostUpdate
	f.OnEventExtra = OnEventExtra
	f:RegisterEvent("GROUP_ROSTER_UPDATE")
	f:RegisterEvent("PLAYER_TARGET_CHANGED")
	f:RegisterEvent("PLAYER_ROLES_ASSIGNED")
	f:RegisterEvent("RAID_TARGET_UPDATE")
	f:RegisterEvent("INCOMING_SUMMON_CHANGED")
	f:RegisterEvent("INCOMING_RESURRECT_CHANGED")

	f.StatusIcon = f.TextLayer:CreateTexture(nil, "OVERLAY", nil, 5)
	f.StatusIcon:Hide()
	f.Ready = f.TextLayer:CreateTexture(nil, "OVERLAY", nil, 6)
	f.Ready:Hide()

	f.Marker = f.TextLayer:CreateTexture(nil, "OVERLAY")
	f.Marker:SetTexture(ns.MARKER_TEXTURE)
	f.Marker:Hide()

	-- simple green cross, same shape as the nameplate healer cross
	local role = f.TextLayer:CreateTexture(nil, "OVERLAY")
	role:SetTexture(ns.MEDIA.cross)
	role:SetVertexColor(ns.HEALER_GREEN[1], ns.HEALER_GREEN[2], ns.HEALER_GREEN[3], 1)
	role:Hide()
	f.RoleIcon = role
	-- the shield for tanks (an option), in the healer cross's corner: nobody is both
	local tank = f.TextLayer:CreateTexture(nil, "OVERLAY")
	tank:SetTexture(ns.MEDIA.roleTank)
	tank:SetVertexColor(ns.TANK_COLOR[1], ns.TANK_COLOR[2], ns.TANK_COLOR[3], 1)
	tank:Hide()
	f.TankIcon = tank

	CreateHighlight(f)

	local F = ns.AuraFilters
	local cfg = ns.db.party
	local AA = ns.db.arenaAssist
	local iconSize = cfg.height
	local side = cfg.trinketSide == "RIGHT" and "RIGHT" or "LEFT" -- trinket + defensives
	local other = side == "LEFT" and "RIGHT" or "LEFT"           -- crowd control
	local function grow(s) return s == "LEFT" and "LEFT" or "RIGHT" end
	local function anchorFor(s) return s == "LEFT" and "TOPRIGHT" or "TOPLEFT" end

	do
		local cs = (cfg.ccSize and cfg.ccSize > 0) and cfg.ccSize or iconSize
		f.CCIcons = ns.CreateAuraContainer(f, { { filter = F.cc, max = cfg.ccMax or 2 } }, {
			size = cs, spacing = 3, anchor = anchorFor(other), growthX = grow(other), growthY = "DOWN",
			maxWidth = (cs + 3) * 4,
			assistCountdown = true,
			glow = function()
				return { glow = AA.ccGlow, glowColor = AA.ccGlowColor, glowThickness = AA.ccGlowThickness }
			end,
			magicGlow = function() return AA.magicGlow end,
		})
	end
	do
		local ms = Party.MajorCDSize(cfg)
		local perRow = math.max(1, cfg.majorCDPerRow or 4)
		local defGlow = function() return MajorCDGlow("def") end
		local offGlow = function() return MajorCDGlow("off") end
		f.DefIcons = ns.CreateAuraContainer(f, {
			{ filter = F.bigDefensive, max = cfg.majorCDDefMax or 2, glow = defGlow },
			{ filter = F.externalDefensive, max = cfg.majorCDDefMax or 2, glow = defGlow },
			{ filter = F.importantOffensive, max = cfg.majorCDOffMax or 2, glow = offGlow },
		}, {
			size = ms, spacing = 3, anchor = anchorFor(side), growthX = grow(side), growthY = "DOWN",
			maxWidth = (ms + 3) * perRow,
			assistCountdown = true,
		})
		f.DefIcons:SetFrameLevel(f.TextLayer:GetFrameLevel() + 2)
	end
	do
		local s = Party.DispelSize(cfg)
		local below, onBar = cfg.dispelPosition ~= "SIDE", cfg.dispelPosition == "HEALTH"
		local df, dc = ns.DispelFilterSpec(true)
		f.DispelIcons = ns.CreateAuraContainer(f, { { filter = df, max = 3, candidateFilters = dc } }, {
			size = s, spacing = 2, dispelBorder = true,
			anchor = onBar and "BOTTOMLEFT" or below and "TOPLEFT" or anchorFor(other),
			growthX = below and "RIGHT" or grow(other), growthY = onBar and "UP" or "DOWN",
			maxWidth = (s + 2) * 3,
			disableMouse = onBar, -- on the health bar they'd take the clicks meant for the player
		})
		f.DispelIcons:SetFrameLevel(f.TextLayer:GetFrameLevel() + 2)
		ns.RegisterDispelContainer(f.DispelIcons, 1, true)
	end
	do
		-- buffs: on the frame's bottom right corner, or right-aligned in the row under it
		local s, below = cfg.buffSize, cfg.buffPosition == "BELOW"
		f.BuffIcons = ns.CreateAuraContainer(f, { { filter = Party.BUFF_FILTERS[cfg.buffFilter] or Party.BUFF_FILTERS.mine, max = cfg.buffMax } }, {
			size = s, spacing = 1, anchor = below and "TOPRIGHT" or "BOTTOMRIGHT", growthX = "LEFT", growthY = below and "DOWN" or "UP",
			maxWidth = (s + 1) * cfg.buffMax,
			disableMouse = not below, -- on the frame they'd take the clicks meant for the player
		})
		f.BuffIcons:SetFrameLevel(f.TextLayer:GetFrameLevel() + 2)
	end
	f.DispelTint = ns.CreateDispelTint(f, f.Health, cfg.width, cfg.height, cfg.dispelAlpha)
	f.DispelBorder = ns.CreateDispelBorder(f, f, cfg.width, cfg.height, false, cfg.dispelBorderThickness, cfg.dispelGlow)

	-- PvP trinket: Blizzard's arena crowd-control tracker for this party member (arena only).
	local trinket = CreateFrame("Frame", nil, f)
	trinket.tex = trinket:CreateTexture(nil, "ARTWORK")
	trinket.tex:SetAllPoints()
	trinket.tex:SetTexture([[Interface\Icons\INV_Jewelry_TrinketPVP_01]])
	trinket.cd = CreateFrame("Cooldown", nil, trinket, "CooldownFrameTemplate")
	trinket.cd:SetAllPoints()
	trinket.cd:SetSwipeTexture(ns.TEXTURE)
	trinket.cd:SetDrawEdge(false)
	trinket:Hide()
	f.Trinket = trinket

	if cfg.castbar.enabled then
		f.Castbar = ns.CreateCastbar(f)
		f.Castbar.previewLabel = "Party Castbar"
		f.Castbar:SetUnit(unit)
	end

	return f
end

local function LayoutPartyFrame(f, index)
	local cfg = ns.db.party
	UF.Layout(f, {
		width = cfg.width, height = cfg.height,
		showPower = false, -- power is split from health in PostUpdate
		powerHeight = cfg.powerHeight,
		showName = true, nameAbove = false,
		nameFormat = cfg.nameFormat, showLevel = cfg.showLevel, leaderIcon = cfg.leaderIcon,
		healthText = cfg.healthText, healthPrecision = cfg.healthPrecision,
		nameStyle = cfg.nameStyle, healthStyle = cfg.healthStyle,
		portrait = cfg.portrait, portraitShape = cfg.portraitShape,
		portraitBorder = cfg.portraitBorder, portraitStyle = cfg.portraitStyle,
		portraitSide = cfg.portraitSide,
	})
	-- power bar is always laid out at the bottom; PostUpdate decides if it is visible
	local px = ns.Pixel(f)
	f.Power:ClearAllPoints()
	f.Power:SetPoint("BOTTOMLEFT")
	f.Power:SetPoint("BOTTOMRIGHT")
	f.Power:SetHeight(cfg.powerHeight)
	f.PowerSeparator:ClearAllPoints()
	f.PowerSeparator:SetPoint("BOTTOMLEFT", f.Power, "TOPLEFT")
	f.PowerSeparator:SetPoint("BOTTOMRIGHT", f.Power, "TOPRIGHT")
	f.PowerSeparator:SetHeight(px)

	UF.PlaceNameTopLeft(f)
	f.HealthText:ClearAllPoints()
	f.HealthText:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -3)
	f.markerShown = cfg.marker
	f.Marker:SetSize(cfg.markerSize, cfg.markerSize)
	f.Marker:ClearAllPoints()
	f.Marker:SetPoint("CENTER", f, Party.MarkerPoint(cfg))
	local rs = cfg.healerSize or 12
	f.RoleIcon:SetSize(rs, rs)
	f.RoleIcon:ClearAllPoints()
	f.RoleIcon:SetPoint("BOTTOMRIGHT", f.Health, "BOTTOMRIGHT", -3, 3)
	local ts = cfg.tankSize or 14
	f.TankIcon:SetSize(ts, ts)
	f.TankIcon:ClearAllPoints()
	f.TankIcon:SetPoint("BOTTOMRIGHT", f.Health, "BOTTOMRIGHT", -3, 3)
	local ss = cfg.statusIconSize or 24
	f.StatusIcon:SetSize(ss, ss)
	f.StatusIcon:ClearAllPoints()
	f.StatusIcon:SetPoint("CENTER", f.Health, "CENTER", 0, 0)
	local rcs = math.min(ss, math.max(8, cfg.height - 2))
	f.Ready:SetSize(rcs, rcs)
	f.Ready:ClearAllPoints()
	f.Ready:SetPoint("CENTER", f.Health, "CENTER", 0, 0)
	if not f.preview then Party.UpdateReady(f) end
	LayoutHighlight(f)

	local AA = ns.db.arenaAssist
	local side = cfg.trinketSide == "RIGHT" and "RIGHT" or "LEFT"
	local gap = 3
	local portraitPad = UF.PortraitWidth and UF.PortraitWidth(f, cfg) or 0
	local portraitSide = UF.PortraitSide and UF.PortraitSide(f.unit, cfg) or "LEFT"
	local function Beside(frame, s, offset)
		frame:ClearAllPoints()
		local pad = (s == portraitSide) and portraitPad or 0
		if s == "LEFT" then
			frame:SetPoint("TOPRIGHT", f, "TOPLEFT", -(offset + pad), 0)
		else
			frame:SetPoint("TOPLEFT", f, "TOPRIGHT", offset + pad, 0)
		end
	end
	local other = side == "LEFT" and "RIGHT" or "LEFT"
	-- trinket next to the frame, defensives beyond it
	local ts = (cfg.trinketSize and cfg.trinketSize > 0) and cfg.trinketSize or cfg.height
	f.Trinket:SetSize(ts, ts)
	Beside(f.Trinket, side, gap)
	ns.ZoomIcon(f.Trinket.tex)
	ns.IconBorder(f.Trinket)
	ns.ApplyGlow(f.Trinket, { glow = AA.trinketGlow, glowColor = AA.trinketGlowColor, glowThickness = AA.trinketGlowThickness })
	f.Trinket.cd:SetCountdownFont(ns.AssistCountdownFont(ts))
	if not cfg.trinket then f.Trinket:Hide() end
	-- the containers' own growth follows the side too, so the side can change without a reload
	local function anchorFor(s) return s == "LEFT" and "TOPRIGHT" or "TOPLEFT" end
	if f.DefIcons then
		local trinketPad = (cfg.trinket and (InArena() or f.preview)) and (ts + gap) or 0
		local ms = Party.MajorCDSize(cfg)
		local perRow = math.max(1, cfg.majorCDPerRow or 4)
		Beside(f.DefIcons, side, gap + trinketPad)
		ns.SetAuraGrowth(f.DefIcons, anchorFor(side), side, "DOWN")
		f.DefIcons:SetFlowLayoutMaximumLineSize((ms + gap) * perRow)
		ns.SetAuraGroupMax(f.DefIcons, 1, cfg.majorCDDefMax or 2)
		ns.SetAuraGroupMax(f.DefIcons, 2, cfg.majorCDDefMax or 2)
		ns.SetAuraGroupMax(f.DefIcons, 3, cfg.majorCDOffMax or 2)
		ns.RestyleAuraButtons(f.DefIcons, true, ms, true)
	end
	-- crowd control on the other side
	local cs = (cfg.ccSize and cfg.ccSize > 0) and cfg.ccSize or cfg.height
	if f.CCIcons then
		Beside(f.CCIcons, other, gap)
		ns.SetAuraGrowth(f.CCIcons, anchorFor(other), other, "DOWN")
		ns.RestyleAuraButtons(f.CCIcons, { glow = AA.ccGlow, glowColor = AA.ccGlowColor, glowThickness = AA.ccGlowThickness }, nil, true)
	end
	if f.DispelIcons then
		local side = cfg.dispelPosition == "SIDE"
		-- beside the frame, or a row under it (under the castbar when there is one)
		local rel = Party.DispelRelative(f, cfg)
		local otherPad = (other == portraitSide) and portraitPad or 0
		local p, rp, x, y = Party.DispelPoint(cfg, other, gap + otherPad + (cfg.ccIcon and (cs + gap) * (cfg.ccMax or 2) or 0))
		f.DispelIcons:ClearAllPoints()
		f.DispelIcons:SetPoint(p, rel, rp, x, y)
		if side then
			ns.SetAuraGrowth(f.DispelIcons, anchorFor(other), other, "DOWN")
		elseif cfg.dispelPosition == "HEALTH" then
			ns.SetAuraGrowth(f.DispelIcons, "BOTTOMLEFT", "RIGHT", "UP")
		else
			ns.SetAuraGrowth(f.DispelIcons, "TOPLEFT", "RIGHT", "DOWN")
		end
	end
	if f.DispelTint or f.DispelBorder then
		ns.StyleDispel(f.DispelTint, f.DispelBorder, cfg.width, cfg.height, cfg.dispelAlpha, cfg.dispelBorderThickness, cfg.dispelGlow)
	end
	if f.BuffIcons then
		f.BuffIcons:ClearAllPoints()
		if cfg.buffPosition == "BELOW" then
			local under = f.Castbar and cfg.castbar.enabled and f.Castbar or f
			f.BuffIcons:SetPoint("TOPRIGHT", under, "BOTTOMRIGHT", 0, -3)
		else
			f.BuffIcons:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2 + (cfg.power ~= "none" and cfg.powerHeight or 0))
		end
	end
	if f.preview then Party.LayoutPreview(f) end
	if f.Castbar then
		f.Castbar:ClearAllPoints()
		f.Castbar:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -px * 2)
		f.Castbar:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -px * 2)
		f.Castbar:SetHeight(cfg.castbar.height)
		f.Castbar:ApplyConfig({ height = cfg.castbar.height, showText = true, showTime = false, textStyle = cfg.castbar.textStyle })
	end
end

---------------------------------------------------------------------------
-- Trinkets
---------------------------------------------------------------------------
local DEFAULT_TRINKET = 336126 -- Gladiator's Medallion

local function TrinketWanted(f)
	return ns.db.party.trinket and InArena() and not f.preview and UnitExists(f.unit)
end

local function UpdateTrinketCooldown(f)
	if not TrinketWanted(f) then return end
	if not C_PvP.GetArenaCrowdControlDuration then return end
	local ok, duration = pcall(C_PvP.GetArenaCrowdControlDuration, f.unit)
	if ok and duration then
		f.Trinket.cd:SetCooldownFromDurationObject(duration)
	end
end

local function SetTrinketIcon(f, spellID)
	local tex
	if not issecret(spellID) and spellID ~= nil and spellID > 0 then tex = C_Spell.GetSpellTexture(spellID) end
	tex = tex or C_Spell.GetSpellTexture(DEFAULT_TRINKET) or [[Interface\Icons\INV_Jewelry_TrinketPVP_01]]
	f.Trinket.tex:SetTexture(tex)
	ns.ZoomIcon(f.Trinket.tex)
end

local function OnTrinketSpell(f, spellID)
	if not TrinketWanted(f) then return end
	SetTrinketIcon(f, spellID)
	f.Trinket:Show()
	UpdateTrinketCooldown(f)
end

-- In arena every party member shows their trinket; the cooldown fills in from Blizzard's
-- arena cooldown updates.
local function RequestTrinkets()
	for _, f in ipairs(Party.frames) do
		if not f.preview then
			f.Trinket.cd:Clear()
			if TrinketWanted(f) then
				SetTrinketIcon(f, nil)
				f.Trinket:Show()
				if C_PvP.RequestCrowdControlSpell then pcall(C_PvP.RequestCrowdControlSpell, f.unit) end
				UpdateTrinketCooldown(f)
			else
				f.Trinket:Hide()
			end
		end
	end
end

---------------------------------------------------------------------------
-- Hidden in battlegrounds / Blitz (the battleground frames cover your team there)
---------------------------------------------------------------------------
-- Hidden in battlegrounds / Blitz (option) and in raid groups (option). The raid rule is a
-- state driver, so joining or leaving a raid switches it even in combat. Arenas never use it:
-- Solo Shuffle puts you in a raid-type group, and there the party frames are your team.
function Party:UpdateVisibility()
	local holder = Party.holder
	if not holder then return end
	ns:RunOOC("partyVis", function()
		local cfg = ns.db.party
		local _, t = IsInInstance()
		local preview = ns.unlocked or Party.testMode
		local hideBG = cfg.hideInBattlegrounds and t == "pvp" and not preview
		UnregisterStateDriver(holder, "visibility")
		if hideBG then
			holder:Hide()
		elseif cfg.hideInRaid and not preview and t ~= "arena" then
			RegisterStateDriver(holder, "visibility", "[group:raid] hide; show")
		else
			holder:Show()
		end
	end)
end

function Party:Init()
	local cfg = ns.db.party
	if not cfg.enabled then return end

	-- hide Blizzard party frames
	if PartyFrame then
		ns.KillBlizzard(PartyFrame)
		if PartyFrame.PartyMemberFramePool then
			for frame in PartyFrame.PartyMemberFramePool:EnumerateActive() do
				ns.KillBlizzard(frame)
			end
		end
	end
	if CompactPartyFrame then
		ns.KillBlizzard(CompactPartyFrame)
		for i = 1, (MEMBERS_PER_RAID_GROUP or 5) do
			ns.KillBlizzard("CompactPartyFrameMember" .. i)
		end
	end

	local holder = CreateFrame("Frame", "StinkieUI_PartyHolder", UIParent)
	Party.holder = holder
	ns:RegisterMover("party", holder, "Party",
		function() return ns.db.party.point end,
		function(p) ns.db.party.point = p end)

	local units = {}
	if cfg.showPlayer then table.insert(units, "player") end
	for i = 1, 4 do table.insert(units, "party" .. i) end
	for i, unit in ipairs(units) do
		local f = CreatePartyFrame(unit, i)
		f:SetParent(holder)
		Party.frames[i] = f
	end

	local rangeDriver = CreateFrame("Frame")
	rangeDriver:Hide()
	local rangeAcc = 0
	rangeDriver:SetScript("OnUpdate", ns.Timed("Party range", function(_, dt)
		rangeAcc = rangeAcc + dt
		if rangeAcc < 0.25 then return end
		rangeAcc = 0
		if Party.testMode or not (Party.holder and Party.holder:IsShown()) then return end
		for i = 1, #Party.frames do
			local f = Party.frames[i]
			if f:IsShown() then UpdateRange(f) end
		end
	end))
	Party.rangeDriver = rangeDriver
	local function SyncRangeDriver()
		rangeDriver:SetShown(holder:IsShown() and (Party.testMode or (IsInGroup and IsInGroup())) and true or false)
	end
	Party.SyncRangeDriver = SyncRangeDriver
	holder:HookScript("OnShow", SyncRangeDriver)
	holder:HookScript("OnHide", SyncRangeDriver)
	SyncRangeDriver()

	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ARENA_PREP_OPPONENT_SPECIALIZATIONS",
		"GROUP_ROSTER_UPDATE", "PVP_MATCH_STATE_CHANGED", "ARENA_CROWD_CONTROL_SPELL_UPDATE", "ARENA_COOLDOWNS_UPDATE",
		"READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED" }) do
		ev:RegisterEvent(e)
	end
	ev:SetScript("OnEvent", function(_, event, unit, spellID)
		if event == "ARENA_CROWD_CONTROL_SPELL_UPDATE" then
			for _, f in ipairs(Party.frames) do
				if f.unit == unit then OnTrinketSpell(f, spellID) end
			end
		elseif event == "ARENA_COOLDOWNS_UPDATE" then
			for _, f in ipairs(Party.frames) do
				if f.unit == unit or unit == nil then UpdateTrinketCooldown(f) end
			end
		elseif event == "READY_CHECK" or event == "READY_CHECK_CONFIRM" then
			Party.readyRun = (Party.readyRun or 0) + 1
			for _, f in ipairs(Party.frames) do Party.UpdateReady(f) end
		elseif event == "READY_CHECK_FINISHED" then
			Party.FinishReady()
		else
			if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" or event == "GROUP_ROSTER_UPDATE" then
				Party:UpdateVisibility()
				SyncRangeDriver()
				for _, f in ipairs(Party.frames) do
					if not f.preview then PostUpdate(f) end
				end
				ns:RunOOC("partyLayout", function()
					for _, f in ipairs(Party.frames) do
						if not f.preview then pcall(LayoutPartyFrame, f) end
					end
				end)
			end
			RequestTrinkets()
		end
	end)
	table.insert(ns.lockCallbacks, function(unlocked)
		if unlocked then
			if not Party.testMode then Party.testFromUnlock = true end
			Party:SetTestMode(true)
		elseif Party.testFromUnlock then
			Party.testFromUnlock = nil
			Party:SetTestMode(false)
		end
		Party:UpdateVisibility()
	end)
	Party:Refresh()
end

function Party:Refresh()
	local holder = Party.holder
	if not holder then return end
	local cfg = ns.db.party
	local n = #Party.frames
	local castH = (cfg.castbar.enabled and (cfg.castbar.height + 2)) or 0
	local row = Party.RowBelow(cfg)
	if row > 0 then castH = castH + row + 3 end
	local step = cfg.height + castH + cfg.spacing
	holder:SetScale(ns.db.scale)
	holder:SetSize(cfg.width, n * step - cfg.spacing)
	ns:ApplyPoint(holder, cfg.point)
	for i, f in ipairs(Party.frames) do
		-- a layout error must never leave a frame unanchored (that hides it for the whole match)
		local ok, err = pcall(LayoutPartyFrame, f, i)
		if not ok then ns.Error(err) end
		f:ClearAllPoints()
		if cfg.growth == "UP" then
			f:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, (i - 1) * step + castH)
		else
			f:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * step)
		end
		if f.preview then
			local ok, err = pcall(Party.FillPreview, f, i)
			if not ok then ns.Error(err) end
		else
			UF.SafeUpdateAll(f)
		end
	end
	Party:UpdateVisibility()
end

---------------------------------------------------------------------------
-- Test mode: stand-in teammates with trinket, crowd control, defensive and dispel icons
---------------------------------------------------------------------------
-- party: a tank, a healer and two damage dealers; arena: you plus two teammates, both in CC
local PREVIEW = {
	party = {
		{ name = "Tankie", class = "WARRIOR", hp = 0.91, def = 871, off = 107574, dispel = 0, tank = true },
		{ name = "Pinkie", class = "PRIEST", hp = 0.62, healer = true, cc = 118, def = 33206, dispel = 2 },
		{ name = "Minkie", class = "MAGE", hp = 0.34, cc = 853, off = 190319, dispel = 0, trinketCD = 74 },
		{ name = "Winkie", class = "ROGUE", hp = 0.88, def = 31224, off = 121471, dispel = 1 },
		{ name = "Dinkie", class = "SHAMAN", hp = 1.00, off = 114050, dispel = 0 },
	},
	-- a team of three: you, then two teammates
	three = {
		{ name = "Stinkie", class = "WARRIOR", hp = 0.78, def = 871, off = 107574, dispel = 0 },
		{ name = "Pinkie", class = "PRIEST", hp = 0.62, healer = true, cc = 118, def = 33206, dispel = 1 },
		{ name = "Minkie", class = "MAGE", hp = 0.41, cc = 5782, def = 45438, off = 190319, dispel = 0, trinketCD = 74 },
	},
	arena = {
		{ name = "Pinkie", class = "PRIEST", hp = 0.62, healer = true, cc = 118, def = 33206, dispel = 1 },
		{ name = "Minkie", class = "MAGE", hp = 0.41, cc = 5782, def = 45438, off = 190319, dispel = 0, trinketCD = 74 },
	},
}
local DISPEL_PREVIEW = { 589, 172 }
local BUFF_PREVIEW = { 774, 139, 17, 33763 }
-- looping test casts: { spell, cast time, offset, can't be interrupted }
local PREVIEW_CASTS = {
	{ 8690, 3.0, 0.0 },        -- Hearthstone
	{ 2061, 1.5, 0.7 },        -- Flash Heal
	{ 116, 2.0, 1.4, true },   -- Frostbolt (shown as not interruptible)
	{ 1804, 2.5, 0.3 },        -- Pick Lock
	{ 403, 2.0, 1.1 },         -- Lightning Bolt
}

local castTicker
local function SpellName(id)
	return (C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or "Casting"
end

local function UpdatePreviewCasts()
	local now = GetTime()
	local colors = ns.db.colors
	for i, f in ipairs(Party.frames) do
		local bar = f.Castbar
		if bar and f.preview and f:IsShown() and ns.db.party.castbar.enabled then
			local c = PREVIEW_CASTS[((i - 1) % #PREVIEW_CASTS) + 1]
			local total = c[2] + 0.8 -- cast, then a short pause
			local t = (now + c[3]) % total
			if t < c[2] then
				bar:SetMinMaxValues(0, c[2])
				bar:SetValue(t)
				bar.Text:SetText(SpellName(c[1]))
				bar.Time:SetText(string.format("%.1f", c[2] - t))
				local col = c[4] and colors.castNotInterruptible or colors.castInterruptible
				bar:GetStatusBarTexture():SetVertexColor(col[1], col[2], col[3], 1)
				bar:SetAlpha(1)
				bar:Show()
			else
				bar:Hide()
			end
		end
	end
end

local function PreviewIcon(f, key)
	f.SUIPreview = f.SUIPreview or {}
	local p = f.SUIPreview[key]
	if not p then
		p = CreateFrame("Frame", nil, f)
		p:SetFrameLevel(f.TextLayer:GetFrameLevel() + 2)
		p.tex = p:CreateTexture(nil, "ARTWORK")
		p.tex:SetAllPoints()
		p.cd = CreateFrame("Cooldown", nil, p, "CooldownFrameTemplate")
		p.cd:SetAllPoints()
		p.cd:SetDrawEdge(false)
		p.cd:SetReverse(true)
		ns.IconBorder(p)
		f.SUIPreview[key] = p
	end
	return p
end

-- Stand-ins are positioned from the party frame itself, never from Blizzard's aura containers
-- (anchoring to those isn't allowed, and an error there used to stop the whole test mode).
function Party.LayoutPreview(f)
	local cfg, AA = ns.db.party, ns.db.arenaAssist
	local d = f.previewData
	if not d then return end
	local h = cfg.height
	local gap = 3
	local side = cfg.trinketSide == "RIGHT" and "RIGHT" or "LEFT"
	local other = side == "LEFT" and "RIGHT" or "LEFT"
	local cs = (cfg.ccSize and cfg.ccSize > 0) and cfg.ccSize or h
	local ts = (cfg.trinketSize and cfg.trinketSize > 0) and cfg.trinketSize or h
	local portraitPad = UF.PortraitWidth and UF.PortraitWidth(f, cfg) or 0
	local portraitSide = UF.PortraitSide and UF.PortraitSide(f.unit, cfg) or "LEFT"
	local function Beside(p, s, offset, size)
		local pad = (s == portraitSide) and portraitPad or 0
		p:SetSize(size, size)
		p:ClearAllPoints()
		if s == "LEFT" then
			p:SetPoint("TOPRIGHT", f, "TOPLEFT", -(offset + pad), 0)
		else
			p:SetPoint("TOPLEFT", f, "TOPRIGHT", offset + pad, 0)
		end
	end
	-- crowd control, on the side away from the trinket
	local cc = PreviewIcon(f, "cc")
	Beside(cc, other, gap, cs)
	cc.cd:SetCountdownFont(ns.AssistCountdownFont(cs))
	cc:SetShown(cfg.ccIcon and d.cc ~= nil)
	if d.cc then cc.tex:SetTexture(C_Spell.GetSpellTexture(d.cc)); ns.ZoomIcon(cc.tex); cc.cd:SetCooldown(GetTime() - 2, 8) end
	ns.ApplyGlow(cc, { glow = AA.ccGlow, glowColor = AA.ccGlowColor, glowThickness = AA.ccGlowThickness })
	-- major cooldowns (defensives + offensives), beyond the trinket
	local ms = Party.MajorCDSize(cfg)
	local perRow = math.max(1, cfg.majorCDPerRow or 4)
	local baseOff = gap + (cfg.trinket and (ts + gap) or 0)
	local function PlaceMajor(p, idx)
		local col = (idx - 1) % perRow
		local row = math.floor((idx - 1) / perRow)
		local pad = (side == portraitSide) and portraitPad or 0
		local dist = baseOff + pad + col * (ms + gap)
		p:SetSize(ms, ms)
		p:ClearAllPoints()
		if side == "LEFT" then
			p:SetPoint("TOPRIGHT", f, "TOPLEFT", -dist, -row * (ms + gap))
		else
			p:SetPoint("TOPLEFT", f, "TOPRIGHT", dist, -row * (ms + gap))
		end
	end
	local def = PreviewIcon(f, "def")
	local off = PreviewIcon(f, "off")
	local showDef = cfg.defensiveIcon and d.def ~= nil
	local showOff = cfg.offensiveIcon and d.off ~= nil
	local slot = 0
	if showDef then
		slot = slot + 1
		PlaceMajor(def, slot)
		def.cd:SetCountdownFont(ns.AssistCountdownFont(ms))
		def.tex:SetTexture(C_Spell.GetSpellTexture(d.def))
		ns.ZoomIcon(def.tex)
		def.cd:SetCooldown(GetTime() - 1, 8)
		ns.ApplyGlow(def, MajorCDGlow("def"))
	end
	def:SetShown(showDef)
	if showOff then
		slot = slot + 1
		PlaceMajor(off, slot)
		off.cd:SetCountdownFont(ns.AssistCountdownFont(ms))
		off.tex:SetTexture(C_Spell.GetSpellTexture(d.off))
		ns.ZoomIcon(off.tex)
		off.cd:SetCooldown(GetTime() - 2, 12)
		ns.ApplyGlow(off, MajorCDGlow("off"))
	end
	off:SetShown(showOff)
	-- dispellable debuffs
	local ds = Party.DispelSize(cfg)
	local otherPad = (other == portraitSide) and portraitPad or 0
	for k = 1, 2 do
		local p = PreviewIcon(f, "dispel" .. k)
		p:SetSize(ds, ds)
		p:ClearAllPoints()
		local rel = Party.DispelRelative(f, cfg)
		local pt, rp, x, y = Party.DispelPoint(cfg, other, gap + otherPad + (cfg.ccIcon and (cs + gap) * (cfg.ccMax or 2) or 0), k, ds + 2)
		p:SetPoint(pt, rel, rp, x, y)
		p:SetShown(cfg.dispelIcons and k <= (d.dispel or 0))
		p.tex:SetTexture(C_Spell.GetSpellTexture(DISPEL_PREVIEW[k]))
		ns.ZoomIcon(p.tex)
	end
	-- buffs
	for k = 1, #BUFF_PREVIEW do
		local p = PreviewIcon(f, "buff" .. k)
		local bs = cfg.buffSize
		p:SetSize(bs, bs)
		p:ClearAllPoints()
		if cfg.buffPosition == "BELOW" then
			local under = (f.Castbar and cfg.castbar.enabled) and f.Castbar or f
			p:SetPoint("TOPRIGHT", under, "BOTTOMRIGHT", -(k - 1) * (bs + 1), -3)
		else
			p:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2 - (k - 1) * (bs + 1), 2 + (cfg.power ~= "none" and cfg.powerHeight or 0))
		end
		p.cd:Clear()
		p:SetShown(cfg.buffs and k <= math.min(d.buffs or 2, cfg.buffMax))
		p.tex:SetTexture(C_Spell.GetSpellTexture(BUFF_PREVIEW[k]))
		ns.ZoomIcon(p.tex)
	end
	-- trinket
	f.Trinket:SetShown(cfg.trinket and true or false)
	f.Trinket.tex:SetTexture(C_Spell.GetSpellTexture(DEFAULT_TRINKET) or [[Interface\Icons\INV_Jewelry_TrinketPVP_01]])
	ns.ZoomIcon(f.Trinket.tex)
	if d.trinketCD then f.Trinket.cd:SetCooldown(GetTime() - (120 - d.trinketCD), 120) else f.Trinket.cd:Clear() end
end

function Party.FillPreview(f, i)
	local list = PREVIEW[Party.testPreset or "party"] or PREVIEW.party
	-- the team of three starts with you: without "Include me" only the two teammates show
	local d = list[i + ((Party.testPreset == "three" and not ns.db.party.showPlayer) and 1 or 0)]
	if not d then
		f:Hide()
		return
	end
	f:Show()
	f.previewData = d
	f.Health:SetMinMaxValues(0, 1)
	f.Health:SetValue(d.hp)
	local col = C_ClassColor.GetClassColor(d.class)
	if col then f.Health:SetStatusBarColor(col:GetRGB()) end
	f.Name:SetText(d.name)
	UF.PreviewLevel(f)
	f.Leader:SetAlpha(1)
	f.Leader:SetShown(f.leaderShown and i == 1 or false) -- test mode: one leader, so it can be seen
	if f.markerShown then SetRaidTargetIconTexture(f.Marker, i) end
	f.Marker:SetShown(f.markerShown and true or false)
	f.HealthText:SetText(math.floor(d.hp * 100) .. "%")
	f.Absorb:SetValue(0)
	f.OverAbsorb:SetAlpha(0)
	local cfg = ns.db.party
	local showPower = cfg.power == "all" or (cfg.power ~= "none" and d.healer)
	f.Power:SetShown(showPower)
	f.PowerSeparator:SetShown(showPower)
	f.Health:SetHeight(showPower and (cfg.height - cfg.powerHeight - ns.Pixel(f)) or cfg.height)
	f.Power:SetMinMaxValues(0, 1)
	f.Power:SetValue(0.7)
	f.Power:SetStatusBarColor(0, 0.44, 0.87)
	f.RoleIcon:SetShown(cfg.healerIcon ~= false and d.healer and true or false)
	f.TankIcon:SetShown(cfg.tankIcon and d.tank and true or false)
	Party.ShowStatus(f, i == 3 and "summonPending" or nil) -- test mode: one sample, so its size can be seen
	Party.ShowReady(f, i == 1 and "ready" or nil) -- test mode: one ready check sample
	f.Highlight:SetAlpha(i == 2 and 1 or 0)
	f:SetAlpha(1)
	local sampleDispel = i == 1 and "Magic" or (i == 3 and "Poison" or nil)
	ns.SetDispelPreview(f, f.Health, sampleDispel, cfg.dispelColor, cfg.dispelBorder,
		cfg.dispelAlpha, cfg.dispelBorderThickness, cfg.dispelGlow)
	Party.LayoutPreview(f)
end

-- preset: "party" (tank, healer, two damage), "three" (you and two teammates) or "arena" (two teammates)
function Party.PreviewCount()
	if Party.testPreset == "arena" then return #PREVIEW.arena end
	if Party.testPreset == "three" then return ns.db.party.showPlayer and 3 or 2 end
	return nil
end

function Party:SetTestMode(on, preset)
	if not Party.holder then return end
	if InCombatLockdown() then
		if not on and Party.testMode then
			ns:RunOOC("partyExitTest", function()
				if not ns.unlocked and Party.testMode then Party:SetTestMode(false); Party:UpdateVisibility() end
			end)
		else
			ns:Print("Can't toggle party test mode in combat.")
		end
		return
	end
	Party.testMode = on or nil
	Party.testPreset = on and (preset or "party") or nil
	for i, f in ipairs(Party.frames) do
		if on then
			Party.Unwatch(f)
			f.preview = true
			for _, cont in ipairs({ f.CCIcons, f.DefIcons, f.DispelIcons, f.BuffIcons, f.DispelTint, f.DispelBorder }) do
				ns.SetAuraUnit(cont, nil)
				cont:Hide()
			end
			f:Show()
			local ok, err = pcall(Party.FillPreview, f, i)
			if not ok then ns.Error(err) end
		else
			f.preview = nil
			f.previewData = nil
			Party.ShowReady(f, nil)
			ns.SetDispelPreview(f)
			if f.SUIPreview then for _, p in pairs(f.SUIPreview) do p:Hide() end end
			f.Trinket.cd:Clear()
			f.Trinket:Hide()
			Party.Watch(f)
			UF.SafeUpdateAll(f)
		end
	end
	-- cast bars cast on a loop while testing
	if not castTicker then
		castTicker = CreateFrame("Frame")
		castTicker:SetScript("OnUpdate", UpdatePreviewCasts)
	end
	for _, f in ipairs(Party.frames) do
		if f.Castbar then
			if on then f.Castbar:SetUnit(nil) else f.Castbar:SetUnit(f.unit) end
		end
	end
	castTicker:SetShown(on and true or false)
	if not on then RequestTrinkets() end
	Party:UpdateVisibility()
	if ns.PartyTargets and ns.PartyTargets.holder and not ns.unlocked then ns.PartyTargets:SetTestMode(on, Party.PreviewCount()) end
end

-- /stinkie party: prints party major cooldown container status for live troubleshooting.
function Party.Debug()
	local cfg = ns.db.party
	local _, itype = IsInInstance()
	ns:Print(string.format("Party major CDs: def=%s, off=%s, where=%s (allowed=%s, inst=%s)",
		tostring(cfg.defensiveIcon), tostring(cfg.offensiveIcon), tostring(cfg.majorCDWhere),
		tostring(Party.MajorCDAllowed(cfg.majorCDWhere)), tostring(itype)))
	for i, f in ipairs(Party.frames) do
		local d = f.DefIcons
		local unit = d and d.GetUnit and d:GetUnit()
		local btns = d and d.SUIButtons and #d.SUIButtons or 0
		ns:Print(string.format("  Party%d (%s): shown=%s defShown=%s unit=%s buttons=%d",
			i, tostring(f.unit), tostring(f:IsShown()), tostring(d and d:IsShown()), tostring(unit), btns))
	end
end

ns:RegisterModule("Party", Party)
