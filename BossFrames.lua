-- StinkieUI: boss frames (boss1-5). The same flat frames as the other unit frames: health,
-- power, name, health text, raid marker, a castbar under each, and an outline on your target.
-- The game shows and hides each one (unit watch), so they work in combat. Blizzard's boss frames
-- are switched off the same way as its other unit frames.
local _, ns = ...

local BF = {}
ns.BossFrames = BF
BF.MAX = 5
BF.frames = {}

local UF = ns.UF
local issecret = ns.issecret
local function cfg() return ns.db.bossFrames end

local PREVIEW = {
	{ name = "Test Boss 1", hp = 0.82, power = 0.6 },
	{ name = "Test Boss 2", hp = 0.55, power = 0.3 },
	{ name = "Test Boss 3", hp = 0.34, power = 1 },
	{ name = "Test Boss 4", hp = 0.71, power = 0.8 },
	{ name = "Test Boss 5", hp = 0.12, power = 0.2 },
}

-- an outline inside the frame's edge, shown on your current target
local function CreateHighlight(f)
	local hl = CreateFrame("Frame", nil, f)
	hl:SetAllPoints()
	hl:SetFrameLevel(f.TextLayer:GetFrameLevel() + 1)
	hl.edges = {}
	for i = 1, 4 do
		local t = hl:CreateTexture(nil, "OVERLAY")
		t:SetColorTexture(1, 1, 1, 0.9)
		hl.edges[i] = t
	end
	hl:SetAlpha(0)
	f.Highlight = hl
end

local function LayoutHighlight(f)
	local px = ns.Pixel(f) * 2
	local e = f.Highlight.edges
	for i = 1, 4 do e[i]:ClearAllPoints() end
	e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(px)
	e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(px)
	e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(px)
	e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(px)
end

function BF.UpdateHighlight(f)
	if f.preview then
		f.Highlight:SetAlpha((cfg().highlight and f.index == 1) and 1 or 0)
		return
	end
	if not cfg().highlight or not f:IsShown() then
		f.Highlight:SetAlpha(0)
		return
	end
	-- UnitIsUnit can be secret: the setter takes it as it is
	f.Highlight:SetAlphaFromBoolean(UnitIsUnit(f.unit, "target"), 1, 0)
end

function BF.UpdateRaidIcon(f)
	if not f.RaidIcon then return end
	local c = cfg()
	if not c.raidIcon then f.RaidIcon:Hide() return end
	if f.preview then
		local idx = f.index <= 2 and (9 - f.index) or nil -- skull on boss1, cross on boss2
		if idx and SetRaidTargetIconTexture then
			SetRaidTargetIconTexture(f.RaidIcon, idx)
			f.RaidIcon:Show()
		else
			f.RaidIcon:Hide()
		end
		return
	end
	if not f:IsShown() then
		f.RaidIcon:Hide()
		return
	end
	ns.UpdateMarker(f.RaidIcon, f.unit)
end

local function CreateBossFrame(i, holder)
	local unit = "boss" .. i
	local f = UF.CreateFrame(unit, "StinkieUI_Boss" .. i)
	f.index = i
	f:SetParent(holder)
	CreateHighlight(f)
	f.RaidIcon = f.TextLayer:CreateTexture(nil, "OVERLAY")
	f.RaidIcon:SetTexture([[Interface\TargetingFrame\UI-RaidTargetingIcons]])
	f.RaidIcon:Hide()
	local c = cfg()
	local asz = c.auraSize or 18
	local amax = c.maxAuras or 6
	local F = ns.AuraFilters
	f.Debuffs = ns.CreateAuraContainer(f, {
		{ filter = c.debuffsOnlyMine and F.mine or F.anyDebuff, max = amax },
	}, { size = asz, spacing = 3, anchor = "RIGHT", growthX = "LEFT", growthY = "DOWN", maxWidth = (asz + 3) * amax })
	f.Buffs = ns.CreateAuraContainer(f, {
		{ filter = "HELPFUL", max = amax },
	}, { size = asz, spacing = 3, anchor = "RIGHT", growthX = "LEFT", growthY = "DOWN", maxWidth = (asz + 3) * amax })
	f.Castbar = ns.CreateCastbar(f)
	f.Castbar.previewLabel = "Big Boss Spell"
	f.Castbar:SetUnit(unit)
	f:HookScript("OnShow", function(self)
		BF.UpdateHighlight(self)
		BF.UpdateRaidIcon(self)
	end)
	return f
end

local function ShowPreview(f, on)
	f.preview = on or nil
	if not on then
		if f.Castbar then f.Castbar:ForceUpdate() end
		UF.SafeUpdateAll(f)
		BF.UpdateHighlight(f)
		BF.UpdateRaidIcon(f)
		return
	end
	local d = PREVIEW[f.index]
	f.Health:SetMinMaxValues(0, 1)
	f.Health:SetValue(d.hp)
	f.Health:SetStatusBarColor(0.78, 0.25, 0.22)
	f.Power:SetMinMaxValues(0, 1)
	f.Power:SetValue(d.power)
	f.Power:SetStatusBarColor(0.25, 0.45, 0.95)
	f.Name:SetText(d.name)
	f.HealthText:SetText(math.floor(d.hp * 100) .. "%")
	UF.PreviewLevel(f)
	if f.Castbar and cfg().castbar.enabled and f.index <= 2 then
		local bar = f.Castbar
		bar.preview = true
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(0.4 + f.index * 0.2)
		bar.Text:SetText(bar.previewLabel)
		bar.Time:SetText("")
		bar:Show()
	end
	BF.UpdateHighlight(f)
	BF.UpdateRaidIcon(f)
end

-- Test mode shows all five with stand-in bosses (the game only shows boss units in encounters)
function BF:SetTestMode(on)
	if not BF.active then return end
	if InCombatLockdown() then
		if not on and BF.testMode then
			ns:RunOOC("bossExitTest", function()
				if not ns.unlocked and BF.testMode then BF:SetTestMode(false) end
			end)
		else
			ns:Print("Can't toggle boss frame test mode in combat.")
		end
		return
	end
	BF.testMode = on or nil
	for _, f in ipairs(BF.frames) do
		if on then
			UnregisterUnitWatch(f)
			f:Show()
		else
			if f.Castbar then f.Castbar.preview = nil end
			RegisterUnitWatch(f)
		end
		ShowPreview(f, on)
	end
end

local function LayoutBossFrame(f)
	local c = cfg()
	local lc = {
		width = c.width, height = c.height, showPower = c.showPower, powerHeight = c.powerHeight,
		healthText = c.healthText, healthPrecision = c.healthPrecision, shields = c.shields, nameStyle = c.nameStyle, healthStyle = c.healthStyle,
		nameFormat = c.nameFormat, showLevel = c.showLevel, showName = c.showName, leaderIcon = false,
	}
	UF.Layout(f, lc)
	LayoutHighlight(f)
	-- Right-click focus / menu (protected attribute, OOC only)
	ns:RunOOC("bossRightClick" .. f.index, function()
		local rc = cfg().rightClick or "focus"
		f:SetAttribute("*type2", rc == "focus" and "focus" or (rc == "menu" and "togglemenu" or nil))
	end)
	-- Raid target marker
	if f.RaidIcon then
		local rsz = c.raidIconSize or 16
		f.RaidIcon:SetSize(rsz, rsz)
		f.RaidIcon:ClearAllPoints()
		f.RaidIcon:SetPoint("CENTER", f, "TOP", 0, 0)
		BF.UpdateRaidIcon(f)
	end
	-- Boss debuffs & buffs via Blizzard's secure aura container
	local asz = c.auraSize or 18
	local amax = c.maxAuras or 6
	local side = c.auraSide or "LEFT"
	local F = ns.AuraFilters
	if f.Debuffs then
		ns.SetAuraGroupFilter(f.Debuffs, 1, c.debuffsOnlyMine and F.mine or F.anyDebuff)
		ns.SetAuraGroupMax(f.Debuffs, 1, amax)
		if f.Debuffs.SetFlowLayoutMaximumLineSize then f.Debuffs:SetFlowLayoutMaximumLineSize((asz + 3) * amax) end
		ns.RestyleAuraButtons(f.Debuffs, nil, asz)
		f.Debuffs:ClearAllPoints()
		if side == "RIGHT" then
			ns.SetAuraGrowth(f.Debuffs, "LEFT", "RIGHT", "DOWN")
			f.Debuffs:SetPoint("LEFT", f, "RIGHT", 4, 0)
		elseif side == "ABOVE" then
			ns.SetAuraGrowth(f.Debuffs, "BOTTOMLEFT", "RIGHT", "UP")
			f.Debuffs:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 4)
		else
			ns.SetAuraGrowth(f.Debuffs, "RIGHT", "LEFT", "DOWN")
			f.Debuffs:SetPoint("RIGHT", f, "LEFT", -4, 0)
		end
		ns.SetAuraUnit(f.Debuffs, c.debuffs and f.unit or nil)
		f.Debuffs:SetShown(c.debuffs and true or false)
	end
	if f.Buffs then
		ns.SetAuraGroupFilter(f.Buffs, 1, "HELPFUL")
		ns.SetAuraGroupMax(f.Buffs, 1, amax)
		if f.Buffs.SetFlowLayoutMaximumLineSize then f.Buffs:SetFlowLayoutMaximumLineSize((asz + 3) * amax) end
		ns.RestyleAuraButtons(f.Buffs, nil, asz)
		f.Buffs:ClearAllPoints()
		if side == "RIGHT" then
			ns.SetAuraGrowth(f.Buffs, "TOPLEFT", "RIGHT", "DOWN")
			f.Buffs:SetPoint("TOPLEFT", f, "TOPRIGHT", 4, c.debuffs and -(asz + 3) or 0)
		elseif side == "ABOVE" then
			ns.SetAuraGrowth(f.Buffs, "BOTTOMRIGHT", "LEFT", "UP")
			f.Buffs:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, 4)
		else
			ns.SetAuraGrowth(f.Buffs, "TOPRIGHT", "LEFT", "DOWN")
			f.Buffs:SetPoint("TOPRIGHT", f, "TOPLEFT", -4, c.debuffs and -(asz + 3) or 0)
		end
		ns.SetAuraUnit(f.Buffs, c.buffs and f.unit or nil)
		f.Buffs:SetShown(c.buffs and true or false)
	end
	local cb = f.Castbar
	local on = c.castbar.enabled
	cb.SUIActive = false
	cb:SetParent(f)
	cb:ClearAllPoints()
	local gap = ns.Pixel(f) * 2
	cb:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -gap)
	cb:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -gap)
	cb:SetHeight(c.castbar.height)
	cb:ApplyConfig({ height = c.castbar.height, showText = true, showTime = true, textStyle = c.castbar.textStyle })
	if (cb.unit ~= nil) ~= on then cb:SetUnit(on and f.unit or nil) end
end

function BF:Init()
	local c = cfg()
	if not c.enabled then return end
	BF.active = true
	for i = 1, BF.MAX do ns.KillBlizzard("Boss" .. i .. "TargetFrame") end

	local holder = CreateFrame("Frame", "StinkieUI_BossHolder", UIParent)
	BF.holder = holder
	ns:RegisterMover("bossFrames", holder, "Boss Frames",
		function() return ns.db.bossFrames.point end,
		function(p) ns.db.bossFrames.point = p end)
	for i = 1, BF.MAX do BF.frames[i] = CreateBossFrame(i, holder) end

	-- boss units can change mob mid-fight; the target outline follows your target
	local driver = CreateFrame("Frame")
	for _, e in ipairs({ "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "UNIT_TARGETABLE_CHANGED", "PLAYER_TARGET_CHANGED", "ENCOUNTER_END", "RAID_TARGET_UPDATE" }) do
		pcall(driver.RegisterEvent, driver, e)
	end
	driver:SetScript("OnEvent", function(_, event)
		for _, f in ipairs(BF.frames) do
			if not f.preview then
				if event == "RAID_TARGET_UPDATE" then
					BF.UpdateRaidIcon(f)
				else
					if event ~= "PLAYER_TARGET_CHANGED" and f:IsShown() then
						UF.SafeUpdateAll(f)
						if f.Castbar.unit then f.Castbar:ForceUpdate() end
					end
					BF.UpdateHighlight(f)
					BF.UpdateRaidIcon(f)
				end
			end
		end
	end)

	table.insert(ns.lockCallbacks, function(unlocked)
		if unlocked then
			if not BF.testMode then BF.testFromUnlock = true end
			BF:SetTestMode(true)
		elseif BF.testFromUnlock then
			BF.testFromUnlock = nil
			BF:SetTestMode(false)
		end
	end)
	BF:Refresh()
end

function BF:Refresh()
	if not BF.active then return end
	local c = cfg()
	local holder = BF.holder
	local px = ns.Pixel(holder)
	local power = (c.showPower and c.powerHeight > 0) and (c.powerHeight + px) or 0
	local castH = c.castbar.enabled and (c.castbar.height + px * 2) or 0
	local h = c.height + power
	local step = h + castH + c.spacing
	holder:SetScale(ns.db.scale)
	holder:SetSize(c.width, BF.MAX * step - c.spacing)
	ns:ApplyPoint(holder, c.point)
	for i, f in ipairs(BF.frames) do
		LayoutBossFrame(f)
		f:ClearAllPoints()
		if c.growth == "UP" then
			f:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, (i - 1) * step + castH)
		else
			f:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * step)
		end
		if f.preview then ShowPreview(f, true) else UF.SafeUpdateAll(f) end
		BF.UpdateHighlight(f)
	end
end

ns:RegisterModule("BossFrames", BF)
