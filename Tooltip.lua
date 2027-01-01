-- StinkieUI: Tooltip. Flat Stinkie styling (1px border without Blizzard's thick NineSlice border,
-- flat health bar keeping original proportions), size, where it shows (at the mouse with offsets,
-- a fixed spot you drag, or Blizzard's), hiding in combat, the health bar, the unit's target
-- ("YOU" in red when it's you), guild ranks, class-colored names, Mythic+ score & season best
-- dungeon runs, PvP ratings (units + Premade Groups), passive Auction House item prices, and
-- spell / item IDs.
-- Only touches the default-anchored tooltip (world units and frames that use Blizzard's default
-- spot); tooltips that other frames place themselves stay where they are. Tooltip skins live in
-- weak-keyed tables (zero fields written onto Blizzard tooltip frames). Lines are added through
-- Blizzard's tooltip data hooks and post-hooks on LFG tooltip helpers. Anything the game hides from
-- addons (names and classes in rated PvP) is skipped rather than guessed.
local _, ns = ...

local T = {}
ns.Tooltip = T

local issecret = ns.issecret
local istable = ns.istable
local function readable(v) return v ~= nil and not issecret(v) end
local function cfg() return ns.db.tooltip end

---------------------------------------------------------------------------
-- Anchoring
---------------------------------------------------------------------------
local function PlaceFixed(tooltip)
	local c = cfg()
	tooltip:ClearAllPoints()
	tooltip:SetPoint(c.fixedPoint or "BOTTOMRIGHT", T.anchor, c.fixedPoint or "BOTTOMRIGHT", 0, 0)
end

-- called by Blizzard each time a tooltip goes to its default spot
local function OnDefaultAnchor(tooltip, parent)
	local c = cfg()
	if not c.enabled or tooltip ~= GameTooltip then return end
	if c.anchor == "mouse" then
		tooltip:SetOwner(parent, "ANCHOR_CURSOR_RIGHT", c.offsetX, c.offsetY)
	elseif c.anchor == "fixed" and T.anchor then
		PlaceFixed(tooltip)
	end
end

-- World objects such as signs skip the default spot: the game pins them to the cursor itself. By
-- the time it shows, the text is in, so this moves it without SetOwner, which would clear it.
-- Only the game's own world tooltips: owned by UIParent and following the cursor.
function T.Reanchor(tooltip)
	local c = cfg()
	if c.anchor == "blizzard" or tooltip ~= GameTooltip then return end
	local owner = tooltip:GetOwner()
	if issecret(owner) or owner ~= UIParent then return end
	local kind = tooltip:GetAnchorType()
	if issecret(kind) or (kind ~= "ANCHOR_CURSOR" and kind ~= "ANCHOR_CURSOR_RIGHT") then return end
	if c.anchor == "mouse" then
		tooltip:SetAnchorType("ANCHOR_CURSOR_RIGHT", c.offsetX, c.offsetY)
	elseif T.anchor then
		tooltip:SetAnchorType("ANCHOR_NONE")
		PlaceFixed(tooltip)
	end
end

-- /stinkie tooltip: what the game reports for the tooltip under the mouse, a few seconds from now
-- so there's time to hover over something.
local DEBUG_DELAY = 4
function T.Debug()
	ns:Print("Hover over something: reading the tooltip in " .. DEBUG_DELAY .. " seconds.")
	C_Timer.After(DEBUG_DELAY, function()
		local owner = GameTooltip:GetOwner()
		local name = owner and owner.GetName and owner:GetName()
		ns:Print("Tooltip shown: " .. tostring(GameTooltip:IsShown()))
		ns:Print("Owner: " .. tostring(name or owner))
		ns:Print("Anchor: " .. tostring(GameTooltip:GetAnchorType()))
		ns:Print("First line: " .. tostring(_G.GameTooltipTextLeft1 and _G.GameTooltipTextLeft1:GetText()))
	end)
end

function T.ApplyScale()
	local c = cfg()
	local scale = c.enabled and c.scale or 1
	for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "EmbeddedItemTooltip" }) do
		local tt = _G[name]
		-- the game can lock a tooltip away from addons ("forbidden"); touching one is an error
		if tt and tt.SetScale and not (tt.IsForbidden and tt:IsForbidden()) then pcall(tt.SetScale, tt, scale) end
	end
end

---------------------------------------------------------------------------
-- Flat Stinkie skin (matches StinkieUI_LFGSelfMPlusTip: dark flat fill + 1px border,
-- no thick Blizzard NineSlice border, flat health bar with original proportions)
---------------------------------------------------------------------------
local tipSkins = setmetatable({}, { __mode = "k" })
local tipHooked = setmetatable({}, { __mode = "k" })
local barSkins = setmetatable({}, { __mode = "k" })
local TIP_INSET = 4
local BAR_HEIGHT = 5

local function TipBgAlpha()
	local a = cfg().bgAlpha
	if type(a) ~= "number" then return 0.96 end
	return math.max(0, math.min(1, a))
end

local SKIN_TOOLTIPS = {
	"GameTooltip",
	"ItemRefTooltip",
	"ItemRefShoppingTooltip1",
	"ItemRefShoppingTooltip2",
	"ShoppingTooltip1",
	"ShoppingTooltip2",
	"EmbeddedItemTooltip",
	"WorldMapTooltip",
	"FriendsTooltip",
	"BattlePetTooltip",
	"FloatingBattlePetTooltip",
	"NamePlateTooltip",
	"QuickKeybindTooltip",
	"ReputationParagonTooltip",
}

local function IsEmbeddedTooltip(tt, embedded)
	if embedded == true then return true end
	if readable(tt.IsEmbedded) and tt.IsEmbedded then return true end
	local p = tt.GetParent and tt:GetParent()
	if p and (p.ItemTooltip == tt or p.Tooltip == tt) then return true end
	return false
end

function T.GetTipSkin(tt)
	return tt and tipSkins[tt] or nil
end

function T.GetBarSkin(bar)
	local b = bar or _G.GameTooltipStatusBar
	local entry = b and barSkins[b]
	return entry and entry.frame or nil
end

function T.SkinTooltip(tt, embedded, forceLayout)
	if not tt or type(tt) ~= "table" or issecret(tt) then return end
	if tt.IsForbidden and tt:IsForbidden() then return end
	local c = cfg()
	local nsFrame = tt.NineSlice
	local isEmb = IsEmbeddedTooltip(tt, embedded)
	local want = c.enabled and c.skin and not isEmb
	if not want then
		local existing = tipSkins[tt]
		if existing then existing:Hide() end
		if nsFrame and nsFrame.SetAlpha and not isEmb then nsFrame:SetAlpha(1) end
		return
	end
	if not nsFrame then return end
	if nsFrame.SetAlpha then nsFrame:SetAlpha(0) end
	local skin = tipSkins[tt]
	local wantLevel = math.max(0, (tt:GetFrameLevel() or 1) - 1)
	local alpha = TipBgAlpha()
	if not skin then
		skin = CreateFrame("Frame", nil, tt)
		skin:SetPoint("TOPLEFT", tt, "TOPLEFT", TIP_INSET, -TIP_INSET)
		skin:SetPoint("BOTTOMRIGHT", tt, "BOTTOMRIGHT", -TIP_INSET, TIP_INSET)
		skin:SetFrameLevel(wantLevel)
		skin.bg = skin:CreateTexture(nil, "BACKGROUND", nil, -8)
		skin.bg:SetAllPoints()
		ns.CreateBackdrop(skin, 0)
		skin._level = wantLevel
		skin._alpha = alpha
		skin.bg:SetColorTexture(0.05, 0.05, 0.06, alpha)
		tipSkins[tt] = skin
	else
		if skin._level ~= wantLevel then
			skin:SetFrameLevel(wantLevel)
			skin._level = wantLevel
		end
		if forceLayout then
			ns.UpdateBackdrop(skin)
		end
		if skin._alpha ~= alpha then
			skin._alpha = alpha
			skin.bg:SetColorTexture(0.05, 0.05, 0.06, alpha)
		end
	end
	skin:Show()
end

local function LayoutStatusBar(bar)
	if not bar then return end
	local tipSkin = GameTooltip and tipSkins[GameTooltip]
	local px = ns.Pixel and ns.Pixel(bar) or 1
	bar:ClearAllPoints()
	if tipSkin then
		bar:SetPoint("TOPLEFT", tipSkin, "BOTTOMLEFT", 0, -px)
		bar:SetPoint("TOPRIGHT", tipSkin, "BOTTOMRIGHT", 0, -px)
	elseif GameTooltip then
		bar:SetPoint("TOPLEFT", GameTooltip, "BOTTOMLEFT", TIP_INSET, TIP_INSET - px)
		bar:SetPoint("TOPRIGHT", GameTooltip, "BOTTOMRIGHT", -TIP_INSET, TIP_INSET - px)
	end
	bar:SetHeight(BAR_HEIGHT)
end

function T.SkinStatusBar()
	local bar = _G.GameTooltipStatusBar
	if not bar or (bar.IsForbidden and bar:IsForbidden()) then return end
	local c = cfg()
	local entry = barSkins[bar]
	if c.enabled and c.skin then
		if not entry then
			entry = {}
			barSkins[bar] = entry
		end
		if not entry.skinned then
			local tex = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
			if tex and tex.GetTexture then
				local orig = tex:GetTexture()
				if readable(orig) then entry.origTex = orig end
			end
			if bar.GetHeight then
				local h = bar:GetHeight()
				if readable(h) and type(h) == "number" and h > 0 then entry.origHeight = h end
			end
			if bar.GetNumPoints and bar.GetPoint then
				local pts = {}
				local n = bar:GetNumPoints() or 0
				for i = 1, n do
					pts[i] = { bar:GetPoint(i) }
				end
				if #pts > 0 then entry.origPoints = pts end
			end
			if bar.SetStatusBarTexture then bar:SetStatusBarTexture(ns.TEXTURE) end
			entry.skinned = true
		end
		LayoutStatusBar(bar)
		local f = entry.frame
		if not f then
			f = CreateFrame("Frame", nil, bar)
			f:SetAllPoints(bar)
			f:SetFrameLevel(math.max(0, (bar:GetFrameLevel() or 1) - 1))
			f.bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
			f.bg:SetAllPoints()
			ns.CreateBackdrop(f, 0)
			entry.frame = f
		else
			f:SetFrameLevel(math.max(0, (bar:GetFrameLevel() or 1) - 1))
			ns.UpdateBackdrop(f)
		end
		local hbg = ns.db.colors and ns.db.colors.healthBackground
		if hbg then
			f.bg:SetColorTexture(hbg[1], hbg[2], hbg[3], hbg[4] or 1)
		else
			f.bg:SetColorTexture(0.17, 0.17, 0.18, 1)
		end
		f:Show()
	elseif entry then
		if entry.frame then entry.frame:Hide() end
		if entry.skinned then
			if entry.origTex and bar.SetStatusBarTexture then bar:SetStatusBarTexture(entry.origTex) end
			if entry.origHeight and bar.SetHeight then bar:SetHeight(entry.origHeight) end
			if entry.origPoints and bar.ClearAllPoints and bar.SetPoint then
				bar:ClearAllPoints()
				for _, pt in ipairs(entry.origPoints) do
					bar:SetPoint(unpack(pt))
				end
			end
			entry.skinned = false
		end
	end
end

function T.ApplySkin()
	for _, name in ipairs(SKIN_TOOLTIPS) do
		local tt = _G[name]
		if tt then
			pcall(T.SkinTooltip, tt, nil, true)
			if tt ~= GameTooltip and not tipHooked[tt] and tt.HookScript and not (tt.IsForbidden and tt:IsForbidden()) then
				tipHooked[tt] = true
				tt:HookScript("OnShow", function(self) pcall(T.SkinTooltip, self) end)
			end
		end
	end
	for tt in pairs(tipSkins) do
		pcall(T.SkinTooltip, tt, nil, true)
	end
	pcall(T.SkinStatusBar)
end

---------------------------------------------------------------------------
-- Combat hiding and the health bar
---------------------------------------------------------------------------
function T.ShouldHide(isUnit)
	local c = cfg()
	if not c.enabled or c.combat == "show" then return false end
	if not (InCombatLockdown() or UnitAffectingCombat("player")) then return false end
	if c.combatShift and IsShiftKeyDown() then return false end
	if c.combat == "units" then return isUnit and true or false end
	return true -- "all"
end

local function OnShow(tooltip)
	local c = cfg()
	if not c.enabled or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
	local _, unit = tooltip:GetUnit()
	if T.ShouldHide(issecret(unit) or unit ~= nil) then
		tooltip:Hide()
		return
	end
	if c.skin then pcall(T.SkinTooltip, tooltip) end
	local bar = _G.GameTooltipStatusBar
	if bar then
		bar:SetAlpha(c.healthBar and 1 or 0)
		local barShown = bar:IsShown()
		if c.skin and c.healthBar and not issecret(barShown) and barShown then
			pcall(LayoutStatusBar, bar)
			local entry = barSkins[bar]
			if entry and entry.frame then
				local lvl = math.max(0, (bar:GetFrameLevel() or 1) - 1)
				if entry.frame:GetFrameLevel() ~= lvl then entry.frame:SetFrameLevel(lvl) end
			end
		end
	end
	pcall(T.Reanchor, tooltip)
end

---------------------------------------------------------------------------
-- Unit lines: class-colored name, guild rank, target
---------------------------------------------------------------------------
local function ClassColor(unit)
	local ok, _, token = pcall(UnitClass, unit)
	if not ok or not readable(token) then return nil end
	return RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
end

function T.TargetText(unit)
	local t = unit .. "target"
	local ok, exists = pcall(UnitExists, t)
	if not ok or not readable(exists) or not exists then return nil end
	local okMe, isMe = pcall(UnitIsUnit, t, "player")
	if okMe and readable(isMe) and isMe then return "|cffff3030YOU|r" end
	local name = UnitName(t)
	if not readable(name) then return nil end
	local isP = UnitIsPlayer(t)
	local col = readable(isP) and isP and ClassColor(t)
	if col then return string.format("|cff%02x%02x%02x%s|r", col.r * 255, col.g * 255, col.b * 255, name) end
	return name
end

local function GuildLine(tooltip, unit)
	local c = cfg()
	local guild, rank = GetGuildInfo(unit)
	if not (readable(guild) and guild and readable(rank) and rank) then return end
	local mine = IsInGuild() and GetGuildInfo("player")
	local same = readable(mine) and mine == guild
	if (same and not c.rankOwn) or (not same and not c.rankOther) then return end
	local nLines = tooltip:NumLines()
	if issecret(nLines) or type(nLines) ~= "number" then return end
	for i = 2, nLines do
		local fs = _G[tooltip:GetName() .. "TextLeft" .. i]
		local text = fs and fs:GetText()
		if readable(text) and text and text:find(guild, 1, true) and not text:find("(", 1, true) then
			fs:SetText(text .. " |cffaaaaaa(" .. rank .. ")|r")
			if same then fs:SetTextColor(0.40, 1.00, 0.40) end
			return
		end
	end
end

local function OnUnit(tooltip)
	local c = cfg()
	if not c.enabled or tooltip ~= GameTooltip then return end
	local _, unit = tooltip:GetUnit()
	if not readable(unit) or not unit then return end
	local isPlayer = UnitIsPlayer(unit)
	if not readable(isPlayer) then return end
	if isPlayer and c.classNames then
		local col = ClassColor(unit)
		local fs = _G.GameTooltipTextLeft1
		if col and fs then fs:SetTextColor(col.r, col.g, col.b) end
	end
	if isPlayer then pcall(GuildLine, tooltip, unit) end
	if c.target then
		local ok, text = pcall(T.TargetText, unit)
		if ok and text then tooltip:AddLine("Target: " .. text, 1, 0.82, 0) end
	end
	if isPlayer then
		pcall(T.AddPlayerMPlusLines, tooltip, unit)
		pcall(T.AddPlayerPvPLines, tooltip, unit)
	end
	if T.ShouldHide(true) then tooltip:Hide() end
end

---------------------------------------------------------------------------
-- Mythic+ score & current-season best runs (player units + Premade Groups)
---------------------------------------------------------------------------
local dungeonInfoCache = {}
local function DungeonInfo(mapID)
	if not mapID then return nil, nil end
	local cached = dungeonInfoCache[mapID]
	if cached ~= nil then
		if cached == false then return nil, nil end
		return cached.name, cached.timeLimit
	end
	local name, limit
	if C_ChallengeMode and C_ChallengeMode.GetMapUIInfo then
		local ok, n, _, tl = pcall(C_ChallengeMode.GetMapUIInfo, mapID)
		if ok then
			if readable(n) and n ~= "" then name = n end
			if readable(tl) and type(tl) == "number" and tl > 0 then limit = tl end
		end
	end
	if name or limit then
		dungeonInfoCache[mapID] = { name = name, timeLimit = limit }
	else
		dungeonInfoCache[mapID] = false
	end
	return name, limit
end

local function DungeonName(mapID)
	local name = DungeonInfo(mapID)
	return name
end

-- Standard M+ upgrade thresholds: +3 at <=60% of timer (40%+ left), +2 at <=80% (20%+ left), +1 at <=100%.
function T.KeystoneUpgrades(durationSec, timeLimit)
	if not (type(durationSec) == "number" and type(timeLimit) == "number" and durationSec > 0 and timeLimit > 0) then
		return nil
	end
	if durationSec <= timeLimit * 0.6 then return 3 end
	if durationSec <= timeLimit * 0.8 then return 2 end
	if durationSec <= timeLimit then return 1 end
	return 0
end

function T.ScoreColor(score)
	if C_ChallengeMode and C_ChallengeMode.GetDungeonScoreRarityColor then
		local ok, col = pcall(C_ChallengeMode.GetDungeonScoreRarityColor, score)
		if ok and type(col) == "table" and readable(col.r) and col.r then
			return col.r, col.g, col.b
		end
	end
	if score >= 3000 then return 1.00, 0.50, 0.00 end
	if score >= 2500 then return 0.64, 0.21, 0.93 end
	if score >= 2000 then return 0.00, 0.44, 0.87 end
	if score >= 1500 then return 0.12, 1.00, 0.00 end
	return 1, 1, 1
end

function T.KeyColor(level, timed)
	if not timed then return 0.88, 0.36, 0.34 end
	if C_ChallengeMode and C_ChallengeMode.GetKeystoneLevelRarityColor then
		local ok, col = pcall(C_ChallengeMode.GetKeystoneLevelRarityColor, level)
		if ok and type(col) == "table" and readable(col.r) and col.r then
			return col.r, col.g, col.b
		end
	end
	if level >= 12 then return 1.00, 0.50, 0.00 end
	if level >= 10 then return 0.64, 0.21, 0.93 end
	if level >= 7 then return 0.25, 0.65, 1.00 end
	return 0.30, 0.92, 0.42
end

function T.FormatRunRight(level, timed, upgrades)
	if not (level and level > 0) then return "|cff666666-|r" end
	local r, g, b = T.KeyColor(level, timed)
	local hex = string.format("%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
	local plus = "+"
	if timed then
		if upgrades == 3 then plus = "+++"
		elseif upgrades == 2 then plus = "++" end
	end
	local tag = string.format("|cff%s%s%d|r", hex, plus, level)
	if not timed then tag = tag .. " |cff999999(dep)|r" end
	return tag
end

function T.BuildPlayerMPlus(unit)
	if ns.IS_FOREVER then return nil end
	if not (C_PlayerInfo and C_PlayerInfo.GetPlayerMythicPlusRatingSummary) then return nil end
	local ok, summary = pcall(C_PlayerInfo.GetPlayerMythicPlusRatingSummary, unit)
	if not ok or type(summary) ~= "table" then return nil end
	local score = readable(summary.currentSeasonScore) and tonumber(summary.currentSeasonScore) or 0
	local byMap = {}
	local anyRun = false
	if type(summary.runs) == "table" then
		for _, r in ipairs(summary.runs) do
			if type(r) == "table" and readable(r.challengeModeID) and r.challengeModeID then
				local lvl = readable(r.bestRunLevel) and tonumber(r.bestRunLevel) or 0
				local timed = readable(r.finishedSuccess) and (r.finishedSuccess and true or false) or false
				local msc = readable(r.mapScore) and tonumber(r.mapScore) or 0
				if lvl > 0 then anyRun = true end
				byMap[r.challengeModeID] = {
					id = r.challengeModeID,
					name = DungeonName(r.challengeModeID) or ("Dungeon " .. tostring(r.challengeModeID)),
					level = lvl, timed = timed, score = msc,
				}
			end
		end
	end
	if score <= 0 and not anyRun then return nil end
	-- include every dungeon in the current season pool so unrun dungeons are visible too
	if C_ChallengeMode and C_ChallengeMode.GetMapTable then
		local mOk, mapIDs = pcall(C_ChallengeMode.GetMapTable)
		if mOk and type(mapIDs) == "table" then
			for _, id in ipairs(mapIDs) do
				if readable(id) and id and not byMap[id] then
					local name = DungeonName(id)
					if name then
						byMap[id] = { id = id, name = name, level = 0, timed = false, score = 0 }
					end
				end
			end
		end
	end
	-- For your own runs, look up season-best duration vs map time limit for ++ / +++ indicators
	if unit == "player" and C_MythicPlus and C_MythicPlus.GetSeasonBestForMap then
		for mapID, entry in pairs(byMap) do
			if entry.timed and entry.level > 0 then
				local _, timeLimit = DungeonInfo(mapID)
				if timeLimit and timeLimit > 0 then
					local bOk, intime = pcall(C_MythicPlus.GetSeasonBestForMap, mapID)
					if bOk and type(intime) == "table" and readable(intime.level) and readable(intime.durationSec)
						and tonumber(intime.level) == entry.level then
						entry.upgrades = T.KeystoneUpgrades(tonumber(intime.durationSec), timeLimit)
					end
				end
			end
		end
	end
	local runs = {}
	for _, entry in pairs(byMap) do runs[#runs + 1] = entry end
	table.sort(runs, function(a, b)
		if a.level ~= b.level then return a.level > b.level end
		if a.timed ~= b.timed then return a.timed end
		if a.score ~= b.score then return a.score > b.score end
		return a.name < b.name
	end)
	return { score = math.floor(score + 0.5), runs = runs }
end

function T.AddPlayerMPlusLines(tooltip, unit)
	local c = cfg()
	if not (c.enabled and (c.mplusScore or c.mplusRuns)) then return end
	local data = T.BuildPlayerMPlus(unit)
	if not data then return end
	if c.mplusScore and data.score > 0 then
		local sr, sg, sb = T.ScoreColor(data.score)
		tooltip:AddDoubleLine("Mythic+ Score", tostring(data.score), 1, 0.82, 0, sr, sg, sb)
	end
	if c.mplusRuns and #data.runs > 0 and (not c.mplusShift or (IsShiftKeyDown and IsShiftKeyDown())) then
		for _, run in ipairs(data.runs) do
			local nr, ng, nb = 0.88, 0.86, 0.80
			if run.level == 0 then nr, ng, nb = 0.50, 0.50, 0.50 end
			tooltip:AddDoubleLine("  " .. run.name, T.FormatRunRight(run.level, run.timed, run.upgrades), nr, ng, nb, 1, 1, 1)
		end
	end
end

local function LFGActivityInfo(info)
	local act
	if istable(info) and C_LFGList and C_LFGList.GetActivityInfoTable then
		local ids = info.activityIDs
		local actID = (istable(ids) and ids[1]) or info.activityID
		if actID and readable(actID) then
			local ok, res = pcall(C_LFGList.GetActivityInfoTable, actID)
			if ok and istable(res) then act = res end
		end
	end
	local cat = act and readable(act.categoryID) and act.categoryID or nil
	if not cat then
		local sp = _G.LFGListFrame and _G.LFGListFrame.SearchPanel
		if sp and readable(sp.categoryID) then cat = sp.categoryID end
	end
	return cat, act
end

local function IsPvPLFG(cat, act)
	if cat == 4 or cat == 9 then return true end
	if istable(act) and (act.isRatedPvpActivity or act.isArenaActivity or act.isBattlegroundActivity) then return true end
	if cat and C_LFGList and C_LFGList.GetLfgCategoryInfo then
		local ok, ci = pcall(C_LFGList.GetLfgCategoryInfo, cat)
		if ok and istable(ci) and readable(ci.name) and type(ci.name) == "string" then
			if ci.name:find("Arena", 1, true) or ci.name:find("Rated", 1, true) then return true end
		end
	end
	return false
end

local function ExtractLeaderPvPRating(resultID, info)
	local function pickFrom(tbl)
		if not istable(tbl) then return 0, nil, nil end
		local r = readable(tbl.rating) and tonumber(tbl.rating)
			or (readable(tbl.pvpRating) and tonumber(tbl.pvpRating))
			or (readable(tbl.currentRating) and tonumber(tbl.currentRating)) or 0
		if r > 0 then
			local tier = readable(tbl.tier) and tonumber(tbl.tier) or nil
			local actName = readable(tbl.activityName) and tbl.activityName or nil
			return r, tier, actName
		end
		return 0, nil, nil
	end
	if istable(info) then
		local pvpInfo = info.leaderPvpRatingInfo or info.leaderPvPRatingInfo
		local r, t, a = pickFrom(pvpInfo)
		if r > 0 then return r, t, a end
		if istable(pvpInfo) and pvpInfo[1] then
			for _, sub in ipairs(pvpInfo) do
				local sr, st, sa = pickFrom(sub)
				if sr > 0 then return sr, st, sa end
			end
		end
	end
	if readable(resultID) and C_LFGList and C_LFGList.GetSearchResultLeaderInfo then
		local ok, li = pcall(C_LFGList.GetSearchResultLeaderInfo, resultID)
		if ok and istable(li) then
			local r, t, a = pickFrom(li)
			if r > 0 then return r, t, a end
			r, t, a = pickFrom(li.pvpRatingInfo)
			if r > 0 then return r, t, a end
		end
	end
	return 0, nil, nil
end

local function TooltipAlreadyHas(tooltip, needle)
	if not (tooltip and tooltip.NumLines and tooltip.GetName) then return false end
	local name = tooltip:GetName()
	if not name then return false end
	local nLines = tooltip:NumLines()
	if issecret(nLines) or type(nLines) ~= "number" then return false end
	for i = 1, nLines do
		local rfs = _G[name .. "TextRight" .. i]
		local rt = rfs and rfs:GetText()
		if readable(rt) and rt and rt:find(needle, 1, true) then return true end
		local lfs = _G[name .. "TextLeft" .. i]
		local lt = lfs and lfs:GetText()
		if readable(lt) and lt and lt:find(needle, 1, true) then return true end
	end
	return false
end

-- Side tooltip shown to the right of GameTooltip ONLY when hovering listings in
-- Premade Groups > Dungeons: displays your own M+ score and each current-season
-- dungeon's best key (+18, etc., without per-dungeon scores), highlighting the
-- dungeon you're currently hovering.
local function EnsureSelfMPlusSide()
	if T.selfMPlusTip then return T.selfMPlusTip end
	local f = CreateFrame("Frame", "StinkieUI_LFGSelfMPlusTip", UIParent)
	f:SetFrameStrata("TOOLTIP")
	f:SetClampedToScreen(true)
	f:EnableMouse(false)
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	f.bg:SetColorTexture(0.05, 0.05, 0.06, 0.96)
	ns.CreateBackdrop(f, 0)
	f.title = ns.CreateText(f, 13, "LEFT")
	f.title:SetPoint("TOPLEFT", 10, -8)
	f.title:SetTextColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])
	f.title:SetText("Your Mythic+")
	f.score = ns.CreateText(f, 13, "RIGHT")
	f.score:SetPoint("TOPRIGHT", -10, -8)
	f.sep = f:CreateTexture(nil, "ARTWORK")
	f.sep:SetPoint("TOPLEFT", 8, -26)
	f.sep:SetPoint("TOPRIGHT", -8, -26)
	f.sep:SetHeight(1)
	f.sep:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.55)
	f.rows = {}
	f:Hide()
	T.selfMPlusTip = f
	return f
end

function T.HideSelfMPlusSide()
	T.selfMPlusCache = nil
	if T.selfMPlusTip then T.selfMPlusTip:Hide() end
end

local function MatchesActivityDungeon(runName, act)
	if not (runName and runName ~= "" and istable(act)) then return false end
	local rn = runName:lower()
	for _, field in ipairs({ "fullName", "shortName" }) do
		local v = act[field]
		if readable(v) and type(v) == "string" and v ~= "" then
			local lv = v:lower()
			if lv:find(rn, 1, true) or rn:find(lv, 1, true) then return true end
		end
	end
	return false
end

function T.ShowSelfMPlusSide(tooltip, act)
	local c = cfg()
	if ns.IS_FOREVER or not (c.enabled and c.mplusLFGSelf and tooltip) then
		T.HideSelfMPlusSide()
		return false
	end
	local now = GetTime and GetTime() or 0
	local data
	if T.selfMPlusCache and T.selfMPlusCacheT and now > T.selfMPlusCacheT and (now - T.selfMPlusCacheT) < 5 then
		data = T.selfMPlusCache
	else
		data = T.BuildPlayerMPlus("player")
		T.selfMPlusCache, T.selfMPlusCacheT = data, now
	end
	if not (data and (data.score > 0 or #data.runs > 0)) then
		T.HideSelfMPlusSide()
		return false
	end
	local f = EnsureSelfMPlusSide()
	f.bg:SetColorTexture(0.05, 0.05, 0.06, TipBgAlpha())
	f:SetScale((c.scale or 1) * ns.db.scale)
	local sr, sg, sb = T.ScoreColor(data.score)
	f.score:SetText(data.score > 0 and tostring(data.score) or "-")
	f.score:SetTextColor(sr, sg, sb)

	local rowH = 18
	local maxNameW = 110
	local y = -32
	for i, run in ipairs(data.runs) do
		local r = f.rows[i]
		if not r then
			r = CreateFrame("Frame", nil, f)
			r:SetHeight(rowH)
			r.hl = r:CreateTexture(nil, "BACKGROUND")
			r.hl:SetAllPoints()
			r.hl:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.16)
			r.hl:Hide()
			r.name = ns.CreateText(r, 12, "LEFT")
			r.name:SetPoint("LEFT", 10, 0)
			r.name:SetWordWrap(false)
			r.val = ns.CreateText(r, 12, "RIGHT")
			r.val:SetPoint("RIGHT", -10, 0)
			r.val:SetWordWrap(false)
			f.rows[i] = r
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", f, "TOPLEFT", 0, y)
		r:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, y)
		local isHovered = MatchesActivityDungeon(run.name, act)
		r.hl:SetShown(isHovered)
		r.name:SetText(run.name)
		if isHovered then
			r.name:SetTextColor(ns.BRAND.cream[1], ns.BRAND.cream[2], ns.BRAND.cream[3])
		elseif run.level == 0 then
			r.name:SetTextColor(0.50, 0.50, 0.50)
		else
			r.name:SetTextColor(0.88, 0.86, 0.80)
		end
		r.val:SetText(T.FormatRunRight(run.level, run.timed, run.upgrades))
		local nw = r.name.GetStringWidth and r.name:GetStringWidth() or 0
		if not issecret(nw) and type(nw) == "number" and nw > maxNameW then maxNameW = nw end
		r:Show()
		y = y - rowH
	end
	for i = #data.runs + 1, #f.rows do f.rows[i]:Hide() end

	local w = math.max(210, math.min(350, math.ceil(maxNameW + 96)))
	local h = math.max(36, 32 + #data.runs * rowH + 8)
	f:SetSize(w, h)
	f:ClearAllPoints()
	local ttRight = tooltip.GetRight and tooltip:GetRight()
	local uiW = UIParent and UIParent.GetWidth and UIParent:GetWidth()
	local fScale = f:GetEffectiveScale() or 1
	local ttScale = tooltip.GetEffectiveScale and tooltip:GetEffectiveScale() or fScale
	local fitsRight = true
	if readable(ttRight) and readable(uiW) and type(ttRight) == "number" and type(uiW) == "number" and uiW > 0 and fScale > 0 and ttScale > 0 then
		fitsRight = (ttRight * ttScale + (w + 10) * fScale) <= (uiW * (UIParent:GetEffectiveScale() or 1))
	end
	local anchorTip = (c.skin and tipSkins[tooltip]) or tooltip
	if fitsRight then
		f:SetPoint("TOPLEFT", anchorTip, "TOPRIGHT", 6, 0)
	else
		f:SetPoint("TOPRIGHT", anchorTip, "TOPLEFT", -6, 0)
	end
	f:Show()
	return true
end

function T.AddLFGSearchLines(tooltip, resultID)
	local c = cfg()
	T.HideSelfMPlusSide()
	if ns.IS_FOREVER or not (c.enabled and (c.pvpLFG or c.mplusLFGSelf)) then return end
	if not (tooltip and readable(resultID) and C_LFGList and C_LFGList.GetSearchResultInfo) then return end
	local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
	if not ok or not istable(info) then return end
	local cat, act = LFGActivityInfo(info)
	-- Premade Groups > Dungeons (cat 2) ONLY: show your own M+ score & best keys to the right.
	if cat == 2 then
		if c.mplusLFGSelf then T.ShowSelfMPlusSide(tooltip, act) end
		return
	end
	if c.pvpLFG and IsPvPLFG(cat, act) then
		local prating, ptier, pact = ExtractLeaderPvPRating(resultID, info)
		if prating <= 0 then return end
		local numStr = tostring(math.floor(prating + 0.5))
		if TooltipAlreadyHas(tooltip, numStr) then return end
		local r, g, b = T.PvPRatingColor(prating)
		local rank = T.PvPRankLabel(prating, ptier)
		local right = numStr .. (rank and (" (" .. rank .. ")") or "")
		tooltip:AddLine(" ")
		tooltip:AddLine("PvP (Current Season)", ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])
		tooltip:AddDoubleLine("Leader Rating" .. (pact and (" (" .. pact .. ")") or ""), right, 0.85, 0.83, 0.76, r, g, b)
		tooltip:Show()
	end
end

function T.AddLFGApplicantLines(tooltip, applicantID, memberIdx)
	local c = cfg()
	if ns.IS_FOREVER or not (c.enabled and (c.mplusLFG or c.pvpLFG)) then return end
	if not (tooltip and applicantID and memberIdx and C_LFGList) then return end
	local activityID
	if C_LFGList.GetActiveEntryInfo then
		local aOk, active = pcall(C_LFGList.GetActiveEntryInfo)
		if aOk and istable(active) and istable(active.activityIDs) then
			activityID = active.activityIDs[1]
		end
	end
	local added = false
	if c.mplusLFG then
		local forThis, bestAll
		if activityID and C_LFGList.GetApplicantDungeonScoreForListing then
			local ok, res = pcall(C_LFGList.GetApplicantDungeonScoreForListing, applicantID, memberIdx, activityID)
			if ok and istable(res) then forThis = res end
		end
		if C_LFGList.GetApplicantBestDungeonScore then
			local ok, res = pcall(C_LFGList.GetApplicantBestDungeonScore, applicantID, memberIdx)
			if ok and istable(res) then bestAll = res end
		end
		local thisLvl = forThis and readable(forThis.bestRunLevel) and tonumber(forThis.bestRunLevel) or 0
		local thisTimed = forThis and readable(forThis.finishedSuccess) and (forThis.finishedSuccess and true or false) or false
		local thisName = forThis and readable(forThis.mapName) and forThis.mapName or nil
		local bestLvl = bestAll and readable(bestAll.bestRunLevel) and tonumber(bestAll.bestRunLevel) or 0
		local bestTimed = bestAll and readable(bestAll.finishedSuccess) and (bestAll.finishedSuccess and true or false) or false
		local bestName = bestAll and readable(bestAll.mapName) and bestAll.mapName or nil
		if thisLvl > 0 or bestLvl > 0 or thisName then
			tooltip:AddLine(" ")
			tooltip:AddLine("Mythic+ (Current Season)", ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])
			if forThis then
				local right = thisLvl > 0 and T.FormatRunRight(thisLvl, thisTimed) or "|cff888888No run yet|r"
				tooltip:AddDoubleLine("Best (" .. (thisName or "This dungeon") .. ")", right, 0.85, 0.83, 0.76, 1, 1, 1)
			end
			if bestLvl > 0 then
				tooltip:AddDoubleLine("Highest Key (" .. (bestName or "Season") .. ")", T.FormatRunRight(bestLvl, bestTimed), 0.85, 0.83, 0.76, 1, 1, 1)
			end
			added = true
		end
	end
	if c.pvpLFG and readable(activityID) and C_LFGList.GetApplicantPvpRatingInfoForListing then
		local ok, pinfo = pcall(C_LFGList.GetApplicantPvpRatingInfoForListing, applicantID, memberIdx, activityID)
		local prating = ok and istable(pinfo) and readable(pinfo.rating) and tonumber(pinfo.rating) or 0
		if prating > 0 then
			local ptier = readable(pinfo.tier) and tonumber(pinfo.tier) or nil
			local pact = readable(pinfo.activityName) and pinfo.activityName or nil
			local r, g, b = T.PvPRatingColor(prating)
			local rank = T.PvPRankLabel(prating, ptier)
			local right = tostring(math.floor(prating + 0.5)) .. (rank and (" (" .. rank .. ")") or "")
			tooltip:AddLine(" ")
			tooltip:AddLine("PvP (Current Season)", ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])
			tooltip:AddDoubleLine("PvP Rating" .. (pact and (" (" .. pact .. ")") or ""), right, 0.85, 0.83, 0.76, r, g, b)
			added = true
		end
	end
	if added then tooltip:Show() end
end

-- Inline M+ / Arena rating badge on Premade Group rows (Dungeons = M+ score; Arenas/RBG = listed
-- bracket rating; hidden on Raids, Questing, Custom, etc.). Weak-keyed so we never taint Blizzard frames.
local lfgBadges = setmetatable({}, { __mode = "k" })

function T.UpdateLFGSearchEntry(entry)
	if ns.IS_FOREVER or not entry then return end
	local badge = lfgBadges[entry]
	local c = cfg()
	if not (c.enabled and c.lfgBadges) then
		if badge then badge:Hide() end
		return
	end
	local resultID = entry.resultID
	if not (readable(resultID) and C_LFGList and C_LFGList.GetSearchResultInfo) then
		if badge then badge:Hide() end
		return
	end
	local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
	if not ok or not istable(info) then
		if badge then badge:Hide() end
		return
	end
	local cat, act = LFGActivityInfo(info)
	local text, r, g, b
	if cat == 2 then
		-- Dungeons tab only: leader M+ score
		local score = readable(info.leaderOverallDungeonScore) and tonumber(info.leaderOverallDungeonScore) or 0
		if score > 0 then
			r, g, b = T.ScoreColor(score)
			text = tostring(math.floor(score + 0.5))
		end
	elseif IsPvPLFG(cat, act) then
		-- Arenas & Rated BGs: leader's rating in the listed bracket
		local prating = ExtractLeaderPvPRating(resultID, info)
		if prating > 0 then
			r, g, b = T.PvPRatingColor(prating)
			text = tostring(math.floor(prating + 0.5))
		end
	end
	if not text then
		if badge then badge:Hide() end
		return
	end
	if not badge then
		badge = entry:CreateFontString(nil, "OVERLAY")
		ns.SetFont(badge, 12, "OUTLINE")
		badge:SetJustifyH("RIGHT")
		-- Sit cleanly at bottom-right underneath the role circles so long dungeon names never overlap it
		badge:SetPoint("BOTTOMRIGHT", entry, "BOTTOMRIGHT", -10, 4)
		lfgBadges[entry] = badge
	end
	badge:SetTextColor(r, g, b)
	badge:SetText(text)
	badge:Show()
end
T.lfgBadges = lfgBadges

-- /st lfg: prints what Blizzard's LFG search result API returns for the first visible listing
function T.DebugLFG()
	if not (C_LFGList and C_LFGList.GetSearchResults and C_LFGList.GetSearchResultInfo) then
		ns:Print("C_LFGList not available.")
		return
	end
	local sp = _G.LFGListFrame and _G.LFGListFrame.SearchPanel
	ns:Print("LFG panel categoryID: " .. tostring(sp and sp.categoryID))
	local _, ids = C_LFGList.GetSearchResults()
	if not (ids and ids[1]) then ns:Print("No LFG search results loaded."); return end
	local info = C_LFGList.GetSearchResultInfo(ids[1])
	local cat, act = LFGActivityInfo(info)
	ns:Print("First result #" .. tostring(ids[1]) .. " cat=" .. tostring(cat) .. " actName=" .. tostring(act and act.fullName))
	if type(info) == "table" then
		local p = info.leaderPvpRatingInfo
		ns:Print("  score=" .. tostring(info.leaderOverallDungeonScore) .. " leaderPvpRatingInfo=" .. tostring(p and (tostring(p.rating) .. "/" .. tostring(p.activityName)) or "nil"))
	end
	if C_LFGList.GetSearchResultLeaderInfo then
		local li = C_LFGList.GetSearchResultLeaderInfo(ids[1])
		if type(li) == "table" then
			local parts = {}
			for k, v in pairs(li) do parts[#parts + 1] = tostring(k) .. "=" .. tostring(v) end
			table.sort(parts)
			ns:Print("  leaderInfo: " .. table.concat(parts, ", "))
		end
	end
end

---------------------------------------------------------------------------
-- PvP ratings on player tooltips (self direct; other players cached via inspect)
---------------------------------------------------------------------------
local PVP_CACHE_TTL = 300
local PVP_INSPECT_CD = 1.2
local pvpCache = {}
local pvpCacheCount = 0
local pvpPending = nil
local lastInspectAt = nil

function T.ClearPvPCache()
	pvpCache = {}
	pvpCacheCount = 0
	pvpPending = nil
	lastInspectAt = nil
end

function T.PvPRatingColor(rating)
	if rating >= 2400 then return 1.00, 0.50, 0.00 end
	if rating >= 2100 then return 0.72, 0.35, 1.00 end
	if rating >= 1800 then return 0.25, 0.65, 1.00 end
	if rating >= 1400 then return 0.25, 0.90, 0.42 end
	return 0.90, 0.88, 0.82
end

function T.PvPRankLabel(rating, tierID)
	if tierID and C_PvP and C_PvP.GetPvpTierInfo then
		local ok, info = pcall(C_PvP.GetPvpTierInfo, tierID)
		if ok and type(info) == "table" and readable(info.name) and info.name ~= "" then
			return info.name
		end
	end
	if rating >= 2400 then return "Elite" end
	if rating >= 2100 then return "Duelist" end
	if rating >= 1800 then return "Rival" end
	if rating >= 1400 then return "Challenger" end
	if rating >= 1000 then return "Combatant" end
	return nil
end

local SELF_PVP_BRACKETS = {
	{ 7, "Solo Shuffle" },
	{ 9, "BG Blitz" },
	{ 2, "3v3" },
	{ 1, "2v2" },
	{ 4, "RBG" },
}

function T.ReadSelfPvPRatings()
	if not GetPersonalRatedInfo then return {} end
	local rows = {}
	for _, def in ipairs(SELF_PVP_BRACKETS) do
		local ok, rating, seasonBest, _, seasonPlayed, seasonWon = pcall(GetPersonalRatedInfo, def[1])
		if ok and readable(rating) and tonumber(rating) and tonumber(rating) > 0 then
			local r = math.floor(tonumber(rating) + 0.5)
			local played = readable(seasonPlayed) and tonumber(seasonPlayed) or 0
			local won = readable(seasonWon) and tonumber(seasonWon) or 0
			local best = readable(seasonBest) and tonumber(seasonBest) or 0
			rows[#rows + 1] = {
				label = def[2], rating = r,
				best = best > r and math.floor(best + 0.5) or nil,
				w = won, l = math.max(0, played - won), played = played,
			}
		end
	end
	table.sort(rows, function(a, b) return a.rating > b.rating end)
	return rows
end

function T.ReadInspectPvPRatings()
	local rows = {}
	local function add(label, rating, won, played)
		if readable(rating) and tonumber(rating) and tonumber(rating) > 0 then
			local p = readable(played) and tonumber(played) or 0
			local w = readable(won) and tonumber(won) or 0
			rows[#rows + 1] = { label = label, rating = math.floor(tonumber(rating) + 0.5), w = w, l = math.max(0, p - w), played = p }
		end
	end
	if C_PaperDollInfo and C_PaperDollInfo.GetInspectRatedSoloShuffleData then
		local ok, d = pcall(C_PaperDollInfo.GetInspectRatedSoloShuffleData)
		if ok and type(d) == "table" then add("Solo Shuffle", d.rating, d.roundsWon, d.roundsPlayed) end
	end
	if C_PaperDollInfo and C_PaperDollInfo.GetInspectRatedBGBlitzData then
		local ok, d = pcall(C_PaperDollInfo.GetInspectRatedBGBlitzData)
		if ok and type(d) == "table" then add("BG Blitz", d.rating, d.gamesWon or d.won, d.gamesPlayed or d.played) end
	end
	if GetInspectArenaData then
		local ok3, r3, p3, w3 = pcall(GetInspectArenaData, 2)
		if ok3 then add("3v3", r3, w3, p3) end
		local ok2, r2, p2, w2 = pcall(GetInspectArenaData, 1)
		if ok2 then add("2v2", r2, w2, p2) end
	end
	if C_PaperDollInfo and C_PaperDollInfo.GetInspectRatedBGData then
		local ok, d = pcall(C_PaperDollInfo.GetInspectRatedBGData)
		if ok and type(d) == "table" then add("RBG", d.rating, d.won, d.played) end
	end
	table.sort(rows, function(a, b) return a.rating > b.rating end)
	return rows
end

local function FormatPvPRowRight(row)
	local r, g, b = T.PvPRatingColor(row.rating)
	local hex = string.format("%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
	local out = string.format("|cff%s%d|r", hex, row.rating)
	local showWL = (not cfg().pvpWLShift) or (IsShiftKeyDown and IsShiftKeyDown())
	if showWL and row.played and row.played > 0 then
		out = out .. string.format(" |cffaaaaaa(%d-%d)|r", row.w, row.l)
	end
	return out
end

local function AppendPvPRows(tooltip, rows)
	if not (rows and #rows > 0) then return end
	tooltip:AddLine("PvP Ratings", 1, 0.82, 0)
	for _, row in ipairs(rows) do
		tooltip:AddDoubleLine("  " .. row.label, FormatPvPRowRight(row), 0.88, 0.86, 0.80, 1, 1, 1)
	end
end

function T.OnInspectPvP(guid, isHonorEvent)
	if not pvpPending then return end
	local now = GetTime()
	if (now - (pvpPending.at or 0)) > 5 or (InspectFrame and InspectFrame:IsShown()) then
		pvpPending = nil
		return
	end
	if not isHonorEvent then
		if not readable(guid) or guid ~= pvpPending.guid then return end
	elseif guid ~= nil and (not readable(guid) or guid ~= pvpPending.guid) then
		return
	end
	local targetGuid = pvpPending.guid
	local rows = T.ReadInspectPvPRatings()
	-- INSPECT_READY can fire slightly before INSPECT_HONOR_UPDATE populates PvP data:
	-- keep pending alive on empty INSPECT_READY so INSPECT_HONOR_UPDATE can fill it in.
	if #rows == 0 and not isHonorEvent then return end
	local alreadyDrawn = pvpPending.drawn
	pvpCache[targetGuid] = { t = now, rows = rows }
	pvpCacheCount = (pvpCacheCount or 0) + 1
	if pvpCacheCount > 200 then
		pvpCacheCount = 0
		for g, entry in pairs(pvpCache) do
			if (now - entry.t) >= PVP_CACHE_TTL then pvpCache[g] = nil
			else pvpCacheCount = pvpCacheCount + 1 end
		end
	end
	if isHonorEvent then pvpPending = nil else pvpPending.drawn = true end
	if #rows > 0 and not alreadyDrawn and GameTooltip and GameTooltip:IsShown() and cfg().enabled and cfg().pvpRatings then
		local _, ttUnit = GameTooltip:GetUnit()
		if readable(ttUnit) and ttUnit then
			local ttGuid = UnitGUID(ttUnit)
			if readable(ttGuid) and ttGuid == targetGuid then
				AppendPvPRows(GameTooltip, rows)
				GameTooltip:Show()
			end
		end
	end
end

function T.AddPlayerPvPLines(tooltip, unit)
	local c = cfg()
	if not (c.enabled and c.pvpRatings) then return end
	local okMe, isMe = pcall(UnitIsUnit, unit, "player")
	if okMe and readable(isMe) and isMe then
		AppendPvPRows(tooltip, T.ReadSelfPvPRatings())
		return
	end
	local guid = UnitGUID(unit)
	if not (readable(guid) and guid) then return end
	local now = GetTime()
	local hit = pvpCache[guid]
	if hit and (now - hit.t) < PVP_CACHE_TTL then
		AppendPvPRows(tooltip, hit.rows)
		return
	end
	-- only inspect out of combat when Blizzard's inspect window isn't open
	if InCombatLockdown() or (InspectFrame and InspectFrame:IsShown()) then return end
	if not (CanInspect and NotifyInspect) then return end
	local okCan, can = pcall(CanInspect, unit)
	if not (okCan and readable(can) and can) then return end
	if lastInspectAt and (now - lastInspectAt) < PVP_INSPECT_CD then return end
	lastInspectAt = now
	pvpPending = { guid = guid, at = now }
	pcall(NotifyInspect, unit)
end

---------------------------------------------------------------------------
-- Passive Auction House item prices
---------------------------------------------------------------------------
-- Stored compactly at StinkieUIDB.ahPrices (shared across profiles, never exported):
--   c[itemID]        = packed integer (copper * 16384 + dayOffset * 2 + detailed)
--   r[realm][itemID] = packed integer (realm-specific non-commodities)
-- Packing into a single IEEE 754 integer avoids allocating strings in RAM or SavedVariables.
-- Entries older than AH_MAX_AGE days are pruned on login, and the cache is capped
-- at AH_MAX_ENTRIES.
local AH_MAX_AGE = 60
local AH_MAX_ENTRIES = 100000
local AH_PRUNE_TARGET = 90000
local AH_SAMPLE_TIERS = 25
local AH_SCAN_MAX_PAGES = 400
local AH_SCAN_TIMEOUT = 15
local AH_EPOCH_DAY = 19723 -- 2024-01-01 (Unix days)
local AH_META_MUL = 16384  -- 2^14: 13-bit day offset (to 2046) + 1-bit detailed flag

local function Today() return math.floor((time and time() or 0) / 86400) end

local cachedRealm
local function CurrentRealm()
	if cachedRealm then return cachedRealm end
	local r = GetRealmName and GetRealmName()
	if type(r) == "string" and not issecret(r) and r ~= "" then
		cachedRealm = r
		return r
	end
	return "Default"
end

local function AHStore(create)
	if type(StinkieUIDB) ~= "table" then return nil end
	local s = StinkieUIDB.ahPrices
	if type(s) ~= "table" then
		if not create then return nil end
		s = { c = {}, r = {} }
		StinkieUIDB.ahPrices = s
	else
		if type(s.c) ~= "table" then s.c = {} end
		if type(s.r) ~= "table" then s.r = {} end
	end
	return s
end

local function PackAHEntry(copper, day, detailed)
	local c = math.floor(copper + 0.5)
	local off = math.max(0, math.min(8191, day - AH_EPOCH_DAY))
	return c * AH_META_MUL + off * 2 + (detailed and 1 or 0)
end

local function ParseAHEntry(v)
	if type(v) == "number" and v >= AH_META_MUL then
		local meta = v % AH_META_MUL
		local copper = (v - meta) / AH_META_MUL
		if copper <= 0 then return nil end
		local det = (meta % 2) == 1
		local day = AH_EPOCH_DAY + (meta - (det and 1 or 0)) / 2
		return copper, day, det
	elseif type(v) == "string" then
		-- legacy string format ("copper:day:det"), migrated to packed integer on prune/save
		local p, d, det = v:match("^(%d+):(%d+):?(%d*)$")
		p, d = tonumber(p), tonumber(d)
		if not (p and p > 0 and d) then return nil end
		return p, d, det == "1"
	end
	return nil
end
T.PackAHEntry = PackAHEntry
T.ParseAHEntry = ParseAHEntry

-- Anti-bait price filter. Given sorted or unsorted listing tiers { { price, qty }, ... },
-- skips thin leading tiers that sit far below the real volume wall (classic AH sniper bait)
-- and rejects tiny-supply cliff drops against a recent saved price.
function T.CleanAHPrice(tiers, prevPrice, prevAgeDays)
	if type(tiers) ~= "table" or #tiers == 0 then return nil end
	local list = {}
	local totalQty = 0
	for i = 1, #tiers do
		local t = tiers[i]
		local p = type(t) == "table" and tonumber(t.price) or nil
		local q = type(t) == "table" and tonumber(t.qty) or 1
		if p and p > 0 and q and q >= 1 then
			list[#list + 1] = { price = math.floor(p + 0.5), qty = math.floor(q) }
			totalQty = totalQty + math.floor(q)
		end
	end
	if #list == 0 then return nil end
	table.sort(list, function(a, b) return a.price < b.price end)

	local hasRecent = type(prevPrice) == "number" and prevPrice > 0 and (prevAgeDays == nil or prevAgeDays <= 14)

	if #list == 1 then
		if hasRecent and list[1].qty <= 3 and list[1].price < prevPrice * 0.50 then
			return nil
		end
		return list[1].price
	end

	-- Anchor at 15% of sampled volume (at least the 2nd unit so a single bait post can't anchor itself).
	local anchorUnit = math.max(2, math.ceil(totalQty * 0.15))
	local anchorPrice = list[#list].price
	local cum = 0
	for i = 1, #list do
		cum = cum + list[i].qty
		if cum >= anchorUnit then
			anchorPrice = list[i].price
			break
		end
	end

	-- Skip thin leading tiers that are >30% below the market wall, never skipping >=50% of supply.
	local picked = list[#list].price
	cum = 0
	for i = 1, #list do
		local tier = list[i]
		cum = cum + tier.qty
		local isOutlierLow = tier.price < anchorPrice * 0.70
		local isThin = cum < (totalQty * 0.50) and (cum <= 3 or (cum / totalQty) < 0.10)
		if not (isOutlierLow and isThin) then
			picked = tier.price
			break
		end
	end

	-- Extra guard for very thin markets (<=3 total units) against a recent known price.
	if hasRecent and totalQty <= 3 and picked < prevPrice * 0.45 then
		return nil
	end
	return picked
end

function T.CountAHPrices()
	local s = AHStore(false)
	if not s then return 0 end
	local n = 0
	for _ in pairs(s.c) do n = n + 1 end
	for _, rt in pairs(s.r) do
		if type(rt) == "table" then
			for _ in pairs(rt) do n = n + 1 end
		end
	end
	return n
end

function T.PruneAHPrices(nowDay)
	local s = AHStore(false)
	if not s then return 0 end
	local today = nowDay or Today()
	local all = {}
	local removed = 0
	local function sweep(tbl)
		for id, raw in pairs(tbl) do
			local p, d, det = ParseAHEntry(raw)
			if not p or (today - d) > AH_MAX_AGE then
				tbl[id] = nil
				removed = removed + 1
			else
				if type(raw) == "string" then tbl[id] = PackAHEntry(p, d, det) end
				all[#all + 1] = { tbl = tbl, id = id, day = d }
			end
		end
	end
	sweep(s.c)
	for realm, rt in pairs(s.r) do
		if type(rt) == "table" then
			sweep(rt)
			if next(rt) == nil then s.r[realm] = nil end
		else
			s.r[realm] = nil
		end
	end
	if #all > AH_MAX_ENTRIES then
		table.sort(all, function(a, b) return a.day < b.day end)
		local drop = #all - AH_PRUNE_TARGET
		for i = 1, drop do
			local e = all[i]
			e.tbl[e.id] = nil
			removed = removed + 1
		end
	end
	return removed
end

function T.ClearAHPrices()
	local n = T.CountAHPrices()
	if type(StinkieUIDB) == "table" then StinkieUIDB.ahPrices = nil end
	return n
end

local function SaveAHPrice(itemID, copper, isCommodity, detailed, nowDay)
	if type(itemID) ~= "number" or itemID <= 0 or type(copper) ~= "number" or copper <= 0 then return false end
	local s = AHStore(true)
	if not s then return false end
	local bucket
	if isCommodity then
		bucket = s.c
	else
		local realm = CurrentRealm()
		if type(s.r[realm]) ~= "table" then s.r[realm] = {} end
		bucket = s.r[realm]
	end
	local today = nowDay or Today()
	local prevP, prevD, prevDet = ParseAHEntry(bucket[itemID])
	if not detailed then
		-- Browse results only expose minPrice (no tier depth): never overwrite a fresh detailed
		-- search, and ignore sudden >35% drops against a recent saved price (likely bot bait).
		if prevDet and (today - prevD) <= 3 then return false end
		if prevP and (today - prevD) <= 14 and copper < prevP * 0.65 then return false end
	end
	bucket[itemID] = PackAHEntry(copper, today, detailed)
	return true
end

function T.GetAHPrice(itemID)
	if type(itemID) ~= "number" or itemID <= 0 then return nil end
	local s = AHStore(false)
	if not s then return nil end
	local cp, cd, cdet = ParseAHEntry(s.c[itemID])
	local rt = s.r[CurrentRealm()]
	local rp, rd, rdet
	if rt then rp, rd, rdet = ParseAHEntry(rt[itemID]) end
	if cp and rp then
		if (cd or 0) >= (rd or 0) then return cp, cd, cdet end
		return rp, rd, rdet
	elseif cp then
		return cp, cd, cdet
	elseif rp then
		return rp, rd, rdet
	end
	return nil
end

function T.OnCommoditySearch(itemID)
	if not (cfg().enabled and cfg().ahPrice) then return end
	if type(itemID) ~= "number" or issecret(itemID) or itemID <= 0 then return end
	local AH = C_AuctionHouse
	if not (AH and AH.GetNumCommoditySearchResults and AH.GetCommoditySearchResultInfo) then return end
	local okN, count = pcall(AH.GetNumCommoditySearchResults, itemID)
	if not (okN and type(count) == "number" and not issecret(count) and count > 0) then return end
	local tiers = {}
	local lim = math.min(count, AH_SAMPLE_TIERS)
	for i = 1, lim do
		local okI, info = pcall(AH.GetCommoditySearchResultInfo, itemID, i)
		if okI and istable(info) then
			local p, q = info.unitPrice, info.quantity
			if readable(p) and readable(q) and type(p) == "number" and p > 0 and type(q) == "number" and q > 0 then
				tiers[#tiers + 1] = { price = p, qty = q }
			end
		end
	end
	local today = Today()
	local prevP, prevD = T.GetAHPrice(itemID)
	local clean = T.CleanAHPrice(tiers, prevP, prevD and (today - prevD) or nil)
	if clean then SaveAHPrice(itemID, clean, true, true, today) end
end

function T.OnItemSearch(itemKey)
	if not (cfg().enabled and cfg().ahPrice) then return end
	if not istable(itemKey) then return end
	local itemID = itemKey.itemID
	if not (readable(itemID) and type(itemID) == "number" and itemID > 0) then return end
	local AH = C_AuctionHouse
	if not (AH and AH.GetNumItemSearchResults and AH.GetItemSearchResultInfo) then return end
	local okN, count = pcall(AH.GetNumItemSearchResults, itemKey)
	if not (okN and type(count) == "number" and not issecret(count) and count > 0) then return end
	local tiers = {}
	local lim = math.min(count, AH_SAMPLE_TIERS)
	for i = 1, lim do
		local okI, info = pcall(AH.GetItemSearchResultInfo, itemKey, i)
		if okI and istable(info) then
			local p = info.buyoutAmount
			local q = info.quantity
			if readable(p) and type(p) == "number" and p > 0 then
				local qty = (readable(q) and type(q) == "number" and q >= 1) and q or 1
				tiers[#tiers + 1] = { price = p, qty = qty }
			end
		end
	end
	local today = Today()
	local prevP, prevD = T.GetAHPrice(itemID)
	local clean = T.CleanAHPrice(tiers, prevP, prevD and (today - prevD) or nil)
	if clean then SaveAHPrice(itemID, clean, false, true, today) end
end

local ahScan = { active = false, needInitial = false, waitingMore = false, seen = 0, saved = 0, pages = 0, startedAt = 0, query = nil, token = 0 }
local ahScanBtn

local function UpdateAHScanButton()
	if not ahScanBtn then return end
	local show = cfg().enabled and cfg().ahPrice and true or false
	ahScanBtn:SetShown(show)
	if not show then return end
	if ahScan.active then
		ahScanBtn.text:SetText(ahScan.seen > 0 and ("Scan: " .. ahScan.seen) or "Scanning...")
		ns.SetBorderColor(ahScanBtn, ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 1)
	else
		ahScanBtn.text:SetText("Scan AH")
		ns.SetBorderColor(ahScanBtn, 0.28, 0.26, 0.22, 1)
	end
end

local function SyncOptionsIfOpen()
	if ns.Options and ns.Options.SyncCurrentPage then ns.Options.SyncCurrentPage() end
end

local function IsAHOpen()
	local f = rawget(_G, "AuctionHouseFrame")
	if type(f) ~= "table" or not f.IsShown then return false end
	local ok, shown = pcall(f.IsShown, f)
	return ok and readable(shown) and shown and true or false
end

local function ArmScanWatchdog()
	ahScan.token = ahScan.token + 1
	local tok = ahScan.token
	if C_Timer and C_Timer.After then
		C_Timer.After(AH_SCAN_TIMEOUT, function()
			if ahScan.active and ahScan.token == tok then T.StopAHScan("timed out") end
		end)
	end
end

local function RequestNextAHPage()
	if not ahScan.active then return end
	local AH = C_AuctionHouse
	if not AH then return end
	local ready = true
	if AH.IsThrottledMessageSystemReady then
		local okR, r = pcall(AH.IsThrottledMessageSystemReady)
		if okR and readable(r) then ready = r and true or false end
	end
	if not ready then
		ahScan.waitingMore = true
		return
	end
	if ahScan.needInitial and AH.SendBrowseQuery and ahScan.query then
		ahScan.needInitial = false
		ahScan.waitingMore = false
		pcall(AH.SendBrowseQuery, ahScan.query)
	elseif AH.RequestMoreBrowseResults then
		ahScan.waitingMore = false
		pcall(AH.RequestMoreBrowseResults)
	end
end

function T.StopAHScan(reason, completed)
	if not ahScan.active then return end
	local saved, seen = ahScan.saved, ahScan.seen
	local elapsed = ahScan.startedAt > 0 and (GetTime() - ahScan.startedAt) or 0
	ahScan.active = false
	ahScan.needInitial = false
	ahScan.waitingMore = false
	ahScan.query = nil
	ahScan.token = ahScan.token + 1
	UpdateAHScanButton()
	if completed then
		T.PruneAHPrices()
		ns:Print(string.format("AH scan done in %.1fs: updated %d of %d items (%d remembered).", elapsed, saved, seen, T.CountAHPrices()))
	elseif reason then
		ns:Print("AH scan stopped (" .. reason .. "): updated " .. saved .. " items.")
	end
	SyncOptionsIfOpen()
end

function T.StartAHScan()
	if not (ns.Modules and ns.Modules.Loaded("tooltip")) then
		ns:Print("Tooltip module is off. Turn it on in /stinkie modules.")
		return false
	end
	if ahScan.active then
		T.StopAHScan("cancelled")
		return false
	end
	if not (cfg().enabled and cfg().ahPrice) then
		ns:Print("Turn on Last seen Auction House price in Tooltip options first.")
		return false
	end
	if not IsAHOpen() then
		ns:Print("Open the Auction House first to scan prices.")
		return false
	end
	local AH = C_AuctionHouse
	if not (AH and AH.SendBrowseQuery) then
		ns:Print("Auction House scanning is not available here.")
		return false
	end
	local filters = {}
	local F = Enum and Enum.AuctionHouseFilter
	if F then
		for _, name in ipairs({
			"PoorQuality", "CommonQuality", "UncommonQuality",
			"RareQuality", "EpicQuality", "LegendaryQuality", "ArtifactQuality",
		}) do
			if F[name] ~= nil then filters[#filters + 1] = F[name] end
		end
	end
	local sorts = {}
	local SO = Enum and Enum.AuctionHouseSortOrder
	if SO and SO.Price ~= nil then
		sorts[1] = { sortOrder = SO.Price, reverseSort = false }
	end
	ahScan.active = true
	ahScan.needInitial = true
	ahScan.waitingMore = false
	ahScan.seen = 0
	ahScan.saved = 0
	ahScan.pages = 0
	ahScan.startedAt = GetTime()
	ahScan.query = {
		searchString = "",
		sorts = sorts,
		filters = filters,
	}
	UpdateAHScanButton()
	ns:Print("Scanning Auction House prices...")
	ArmScanWatchdog()
	RequestNextAHPage()
	return true
end

function T.OnAHThrottledReady()
	if ahScan.active and (ahScan.needInitial or ahScan.waitingMore) then
		RequestNextAHPage()
	end
end

function T.OnAHThrottledDropped()
	if ahScan.active then ahScan.waitingMore = true end
end

function T.AttachAHScanButton()
	local f = rawget(_G, "AuctionHouseFrame")
	if type(f) ~= "table" then return end
	if not ahScanBtn then
		local b = CreateFrame("Button", "StinkieUI_AHScanButton", f)
		b:SetSize(88, 20)
		local close = f.CloseButton
		if type(close) == "table" and close.GetPoint then
			b:SetPoint("RIGHT", close, "LEFT", -6, 0)
		else
			b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -30, -3)
		end
		b:SetFrameLevel((f.GetFrameLevel and f:GetFrameLevel() or 1) + 12)
		b.bg = b:CreateTexture(nil, "BACKGROUND")
		b.bg:SetAllPoints()
		b.bg:SetColorTexture(0.11, 0.10, 0.08, 0.95)
		ns.CreateBackdrop(b, 0)
		b.text = b:CreateFontString(nil, "OVERLAY")
		ns.SetFont(b.text, 11, "OUTLINE")
		b.text:SetPoint("CENTER")
		b.text:SetTextColor(1, 1, 1)
		b:SetScript("OnClick", function() T.StartAHScan() end)
		b:SetScript("OnEnter", function(self)
			self.bg:SetColorTexture(0.18, 0.16, 0.13, 0.98)
			if GameTooltip then
				GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
				GameTooltip:AddLine("Scan Auction House", 1, 0.82, 0)
				GameTooltip:AddLine("Updates tooltip prices for all Auction House items. Click again to stop.", 0.85, 0.85, 0.85, true)
				GameTooltip:Show()
			end
		end)
		b:SetScript("OnLeave", function(self)
			self.bg:SetColorTexture(0.11, 0.10, 0.08, 0.95)
			if GameTooltip then GameTooltip:Hide() end
		end)
		ahScanBtn = b
		T.ahScanButton = b
	end
	UpdateAHScanButton()
end

function T.OnBrowseResults(results)
	if not (cfg().enabled and cfg().ahPrice) then return end
	local list = results
	if not istable(list) then
		local AH = C_AuctionHouse
		if not (AH and AH.GetBrowseResults) then return end
		local ok, r = pcall(AH.GetBrowseResults)
		if not (ok and istable(r)) then return end
		list = r
	end
	local today = Today()
	local getInfo = C_Item and C_Item.GetItemInfo
	local s = AHStore(true)
	local realm = CurrentRealm()
	local realmTbl = s and s.r[realm]
	local savedThisBatch = 0
	for i = 1, #list do
		local entry = list[i]
		if istable(entry) and istable(entry.itemKey) then
			local itemID = entry.itemKey.itemID
			local minPrice = entry.minPrice
			local totalQty = entry.totalQuantity
			if readable(itemID) and type(itemID) == "number" and itemID > 0
				and readable(minPrice) and type(minPrice) == "number" and minPrice > 0
				and (not readable(totalQty) or type(totalQty) ~= "number" or totalQty >= 1) then
				local isCommodity
				if s and s.c[itemID] ~= nil then
					isCommodity = true
				elseif realmTbl and realmTbl[itemID] ~= nil then
					isCommodity = false
				else
					isCommodity = false
					if getInfo then
						local okI, _, _, _, _, _, _, _, maxStack = pcall(getInfo, itemID)
						if okI and readable(maxStack) and type(maxStack) == "number" and maxStack > 1 then
							isCommodity = true
						end
					end
				end
				if SaveAHPrice(itemID, minPrice, isCommodity, false, today) then
					savedThisBatch = savedThisBatch + 1
				end
			end
		end
	end
	if ahScan.active then
		ahScan.pages = ahScan.pages + 1
		ahScan.seen = ahScan.seen + #list
		ahScan.saved = ahScan.saved + savedThisBatch
		UpdateAHScanButton()
		local AH = C_AuctionHouse
		local done = true
		if AH and AH.HasFullBrowseResults then
			local okF, full = pcall(AH.HasFullBrowseResults)
			done = (not okF) or (readable(full) and full and true or false)
		end
		if done or ahScan.pages >= AH_SCAN_MAX_PAGES then
			T.StopAHScan(nil, true)
		else
			ArmScanWatchdog()
			RequestNextAHPage()
		end
	end
end

function T.FormatMoney(copper)
	if type(copper) ~= "number" or copper <= 0 then return "0c" end
	copper = math.floor(copper + 0.5)
	if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
		local ok, s = pcall(C_CurrencyInfo.GetCoinTextureString, copper)
		if ok and type(s) == "string" and s ~= "" then return s end
	end
	local g = math.floor(copper / 10000)
	local s = math.floor((copper % 10000) / 100)
	local c = copper % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = g .. "g" end
	if s > 0 then parts[#parts + 1] = s .. "s" end
	if c > 0 or #parts == 0 then parts[#parts + 1] = c .. "c" end
	return table.concat(parts, " ")
end

local function ItemStackCount(tooltip)
	local owner = tooltip and tooltip.GetOwner and tooltip:GetOwner()
	if not (type(owner) == "table" and not issecret(owner)) then return 1 end
	if owner.GetBagID and owner.GetID and C_Container and C_Container.GetContainerItemInfo then
		local okB, bag = pcall(owner.GetBagID, owner)
		local okS, slot = pcall(owner.GetID, owner)
		if okB and okS and readable(bag) and readable(slot) and type(bag) == "number" and type(slot) == "number" then
			local okI, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
			if okI and istable(info) and readable(info.stackCount) and type(info.stackCount) == "number" and info.stackCount > 1 then
				return math.floor(info.stackCount)
			end
		end
	end
	local cnt = owner.count
	if readable(cnt) and type(cnt) == "number" and cnt > 1 then return math.floor(cnt) end
	return 1
end

function T.AddItemPriceLines(tooltip, itemID)
	local c = cfg()
	if not (c.enabled and c.ahPrice) then return end
	if not (readable(itemID) and type(itemID) == "number" and itemID > 0) then return end
	local price, day = T.GetAHPrice(itemID)
	if not (price and price > 0) then return end
	local count = ItemStackCount(tooltip)
	local age = math.max(0, Today() - (day or Today()))
	local ageText = age == 0 and "today" or (age .. "d ago")
	local label = "AH (" .. ageText .. ")"
	if count > 1 then
		local right = T.FormatMoney(price * count) .. " |cff999999(" .. T.FormatMoney(price) .. " ea)|r"
		tooltip:AddDoubleLine(label, right, 1, 0.82, 0, 1, 1, 1)
	else
		tooltip:AddDoubleLine(label, T.FormatMoney(price), 1, 0.82, 0, 1, 1, 1)
	end
end

---------------------------------------------------------------------------
-- IDs
---------------------------------------------------------------------------
local function AddID(tooltip, label, id)
	if not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
	if not (cfg().enabled and cfg().ids) or not readable(id) or not id then return end
	tooltip:AddDoubleLine(label, tostring(id), 0.6, 0.6, 0.6, 1, 1, 1)
end

local function OnItem(tooltip, data)
	if not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
	local id = istable(data) and data.id or nil
	if not (readable(id) and id) then return end
	T.AddItemPriceLines(tooltip, id)
	AddID(tooltip, "Item ID", id)
end

---------------------------------------------------------------------------
-- Module
---------------------------------------------------------------------------
function T:Init()
	local c = cfg()
	T.anchor = CreateFrame("Frame", "StinkieUI_TooltipAnchor", UIParent)
	T.anchor:SetSize(200, 80)
	ns:RegisterMover("tooltip", T.anchor, "Tooltip (fixed spot)",
		function() return cfg().point end,
		function(p) cfg().point = p end)
	if not c.enabled then
		T.anchor.SUIActive = false
		return
	end
	if GameTooltip_SetDefaultAnchor then hooksecurefunc("GameTooltip_SetDefaultAnchor", OnDefaultAnchor) end
	if _G.SharedTooltip_SetBackdropStyle then
		hooksecurefunc("SharedTooltip_SetBackdropStyle", function(tt, _, embedded)
			pcall(T.SkinTooltip, tt, embedded)
		end)
	end
	GameTooltip:HookScript("OnShow", OnShow)
	GameTooltip:HookScript("OnHide", T.HideSelfMPlusSide)
	local P = TooltipDataProcessor
	local TT = Enum and Enum.TooltipDataType
	if P and P.AddTooltipPostCall and TT then
		P.AddTooltipPostCall(TT.Unit, function(tt) local ok, err = pcall(OnUnit, tt); if not ok then T.lastError = err end end)
		if TT.Spell then
			P.AddTooltipPostCall(TT.Spell, function(tt, data)
				local ok, err = pcall(AddID, tt, "Spell ID", istable(data) and data.id or nil)
				if not ok then T.lastError = err end
			end)
		end
		if TT.UnitAura then
			P.AddTooltipPostCall(TT.UnitAura, function(tt, data)
				local ok, err = pcall(AddID, tt, "Spell ID", istable(data) and data.id or nil)
				if not ok then T.lastError = err end
			end)
		end
		if TT.Item then P.AddTooltipPostCall(TT.Item, function(tt, data) local ok, err = pcall(OnItem, tt, data); if not ok then T.lastError = err end end) end
	end
	local function HookLFGTooltips()
		if _G.LFGListUtil_SetSearchEntryTooltip and not T.hookedLFGSearch then
			T.hookedLFGSearch = true
			hooksecurefunc("LFGListUtil_SetSearchEntryTooltip", function(tt, resultID)
				local ok, err = pcall(T.AddLFGSearchLines, tt, resultID)
				if not ok then ns.Error(err) end
			end)
		end
		if _G.LFGListApplicantMember_OnEnter and not T.hookedLFGApplicant then
			T.hookedLFGApplicant = true
			hooksecurefunc("LFGListApplicantMember_OnEnter", function(self)
				if not self then return end
				local parent = self.GetParent and self:GetParent()
				local ok, err = pcall(T.AddLFGApplicantLines, GameTooltip, parent and parent.applicantID, self.memberIdx)
				if not ok then ns.Error(err) end
			end)
		end
		if _G.LFGListSearchEntry_Update and not T.hookedLFGEntry then
			T.hookedLFGEntry = true
			hooksecurefunc("LFGListSearchEntry_Update", function(entry)
				local ok, err = pcall(T.UpdateLFGSearchEntry, entry)
				if not ok then ns.Error(err) end
			end)
		end
	end
	HookLFGTooltips()
	ns:On("ADDON_LOADED", HookLFGTooltips)
	ns:On("INSPECT_HONOR_UPDATE", function() pcall(T.OnInspectPvP, nil, true) end)
	ns:On("INSPECT_READY", function(_, guid) pcall(T.OnInspectPvP, guid, false) end)
	ns:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(_, itemID) pcall(T.OnCommoditySearch, itemID) end)
	ns:On("COMMODITY_SEARCH_RESULTS_ADDED", function(_, itemID) pcall(T.OnCommoditySearch, itemID) end)
	ns:On("ITEM_SEARCH_RESULTS_UPDATED", function(_, itemKey) pcall(T.OnItemSearch, itemKey) end)
	ns:On("ITEM_SEARCH_RESULTS_ADDED", function(_, itemKey) pcall(T.OnItemSearch, itemKey) end)
	ns:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function() pcall(T.OnBrowseResults) end)
	ns:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function(_, added) pcall(T.OnBrowseResults, added) end)
	ns:On("AUCTION_HOUSE_SHOW", function() pcall(T.AttachAHScanButton) end)
	ns:On("AUCTION_HOUSE_CLOSED", function() pcall(T.StopAHScan, "AH closed") end)
	ns:On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function() pcall(T.OnAHThrottledReady) end)
	ns:On("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function() pcall(T.OnAHThrottledDropped) end)
	T.AttachAHScanButton()
	T.PruneAHPrices()
	if c.pvpRatings and RequestRatedInfo then pcall(RequestRatedInfo) end
	-- combat started with a tooltip up
	ns:On("PLAYER_REGEN_DISABLED", function()
		local shown = GameTooltip and GameTooltip:IsShown()
		if not issecret(shown) and shown then
			local _, unit = GameTooltip:GetUnit()
			if T.ShouldHide(issecret(unit) or unit ~= nil) then GameTooltip:Hide() end
		end
	end)
	T:Refresh()
end

function T:Refresh()
	if not T.anchor then return end
	local c = cfg()
	ns:ApplyPoint(T.anchor, c.point)
	T.anchor:SetScale(ns.db.scale)
	T.anchor.SUIActive = (c.enabled and c.anchor == "fixed") and true or false
	T.ApplyScale()
	T.ApplySkin()
	UpdateAHScanButton()
end

ns:RegisterModule("Tooltip", T)
