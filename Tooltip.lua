-- StinkieUI: Tooltip. Size, where it shows (at the mouse with offsets, a fixed spot you drag, or
-- Blizzard's), hiding in combat, the health bar, the unit's target ("YOU" in red when it's you),
-- guild ranks, class-colored names, Mythic+ score & season best dungeon runs, PvP ratings (units +
-- Premade Groups), and spell / item IDs.
-- Only touches the default-anchored tooltip (world units and frames that use Blizzard's default
-- spot); tooltips that other frames place themselves stay where they are. Lines are added through
-- Blizzard's tooltip data hooks and post-hooks on LFG tooltip helpers. Anything the game hides from
-- addons (names and classes in rated PvP) is skipped rather than guessed.
local _, ns = ...

local T = {}
ns.Tooltip = T

local issecret = ns.issecret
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
	if c.anchor == "blizzard" or tooltip ~= GameTooltip or tooltip:GetOwner() ~= UIParent then return end
	local kind = tooltip:GetAnchorType()
	if kind ~= "ANCHOR_CURSOR" and kind ~= "ANCHOR_CURSOR_RIGHT" then return end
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
	local bar = _G.GameTooltipStatusBar
	if bar then bar:SetAlpha(c.healthBar and 1 or 0) end
	T.Reanchor(tooltip)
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
	local col = UnitIsPlayer(t) and ClassColor(t)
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
	for i = 2, tooltip:NumLines() do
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
local dungeonNameCache = {}
local function DungeonName(mapID)
	if not mapID then return nil end
	local cached = dungeonNameCache[mapID]
	if cached ~= nil then return cached or nil end
	local name
	if C_ChallengeMode and C_ChallengeMode.GetMapUIInfo then
		local ok, n = pcall(C_ChallengeMode.GetMapUIInfo, mapID)
		if ok and readable(n) and n ~= "" then name = n end
	end
	dungeonNameCache[mapID] = name or false
	return name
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

function T.FormatRunRight(level, timed)
	if not (level and level > 0) then return "|cff666666-|r" end
	local r, g, b = T.KeyColor(level, timed)
	local hex = string.format("%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
	local tag = string.format("|cff%s+%d|r", hex, level)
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
			tooltip:AddDoubleLine("  " .. run.name, T.FormatRunRight(run.level, run.timed, run.score), nr, ng, nb, 1, 1, 1)
		end
	end
end

local function LFGActivityInfo(info)
	local act
	if type(info) == "table" and C_LFGList and C_LFGList.GetActivityInfoTable then
		local actID = (type(info.activityIDs) == "table" and info.activityIDs[1]) or info.activityID
		if actID and readable(actID) then
			local ok, res = pcall(C_LFGList.GetActivityInfoTable, actID)
			if ok and type(res) == "table" then act = res end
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
	if type(act) == "table" and (act.isRatedPvpActivity or act.isArenaActivity or act.isBattlegroundActivity) then return true end
	if cat and C_LFGList and C_LFGList.GetLfgCategoryInfo then
		local ok, ci = pcall(C_LFGList.GetLfgCategoryInfo, cat)
		if ok and type(ci) == "table" and readable(ci.name) and type(ci.name) == "string" then
			if ci.name:find("Arena", 1, true) or ci.name:find("Rated", 1, true) then return true end
		end
	end
	return false
end

local function ExtractLeaderPvPRating(resultID, info)
	local function pickFrom(tbl)
		if type(tbl) ~= "table" then return 0, nil, nil end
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
	if type(info) == "table" then
		local r, t, a = pickFrom(info.leaderPvpRatingInfo or info.leaderPvPRatingInfo)
		if r > 0 then return r, t, a end
		if type(info.leaderPvpRatingInfo) == "table" and info.leaderPvpRatingInfo[1] then
			for _, sub in ipairs(info.leaderPvpRatingInfo) do
				local sr, st, sa = pickFrom(sub)
				if sr > 0 then return sr, st, sa end
			end
		end
	end
	if resultID and C_LFGList and C_LFGList.GetSearchResultLeaderInfo then
		local ok, li = pcall(C_LFGList.GetSearchResultLeaderInfo, resultID)
		if ok and type(li) == "table" then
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
	for i = 1, tooltip:NumLines() do
		local rfs = _G[name .. "TextRight" .. i]
		local rt = rfs and rfs:GetText()
		if readable(rt) and rt and rt:find(needle, 1, true) then return true end
		local lfs = _G[name .. "TextLeft" .. i]
		local lt = lfs and lfs:GetText()
		if readable(lt) and lt and lt:find(needle, 1, true) then return true end
	end
	return false
end

function T.AddLFGSearchLines(tooltip, resultID)
	local c = cfg()
	if ns.IS_FOREVER or not (c.enabled and c.pvpLFG) then return end
	if not (tooltip and resultID and C_LFGList and C_LFGList.GetSearchResultInfo) then return end
	local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
	if not ok or type(info) ~= "table" then return end
	local cat, act = LFGActivityInfo(info)
	-- Dungeons (cat 2) already show Leader M+ Score, Best for Dungeon, and Best Run at the top of
	-- Blizzard's listing tooltip, so never duplicate it at the bottom.
	if IsPvPLFG(cat, act) then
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
		if aOk and type(active) == "table" and type(active.activityIDs) == "table" then
			activityID = active.activityIDs[1]
		end
	end
	local added = false
	if c.mplusLFG then
		local forThis, bestAll
		if activityID and C_LFGList.GetApplicantDungeonScoreForListing then
			local ok, res = pcall(C_LFGList.GetApplicantDungeonScoreForListing, applicantID, memberIdx, activityID)
			if ok and type(res) == "table" then forThis = res end
		end
		if C_LFGList.GetApplicantBestDungeonScore then
			local ok, res = pcall(C_LFGList.GetApplicantBestDungeonScore, applicantID, memberIdx)
			if ok and type(res) == "table" then bestAll = res end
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
	if c.pvpLFG and activityID and C_LFGList.GetApplicantPvpRatingInfoForListing then
		local ok, pinfo = pcall(C_LFGList.GetApplicantPvpRatingInfoForListing, applicantID, memberIdx, activityID)
		local prating = ok and type(pinfo) == "table" and readable(pinfo.rating) and tonumber(pinfo.rating) or 0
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
	if not (resultID and C_LFGList and C_LFGList.GetSearchResultInfo) then
		if badge then badge:Hide() end
		return
	end
	local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
	if not ok or type(info) ~= "table" then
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
local pvpPending = nil
local lastInspectAt = nil

function T.ClearPvPCache()
	pvpCache = {}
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
	if guid and readable(guid) and guid ~= pvpPending.guid then return end
	local targetGuid = pvpPending.guid
	local rows = T.ReadInspectPvPRatings()
	-- INSPECT_READY can fire slightly before INSPECT_HONOR_UPDATE populates PvP data:
	-- keep pending alive on empty INSPECT_READY so INSPECT_HONOR_UPDATE can fill it in.
	if #rows == 0 and not isHonorEvent then return end
	local alreadyDrawn = pvpPending.drawn
	pvpCache[targetGuid] = { t = GetTime(), rows = rows }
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
-- IDs
---------------------------------------------------------------------------
local function AddID(tooltip, label, id)
	if not (cfg().enabled and cfg().ids) or not readable(id) or not id then return end
	tooltip:AddDoubleLine(label, tostring(id), 0.6, 0.6, 0.6, 1, 1, 1)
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
	if not c.enabled then return end
	if GameTooltip_SetDefaultAnchor then hooksecurefunc("GameTooltip_SetDefaultAnchor", OnDefaultAnchor) end
	GameTooltip:HookScript("OnShow", OnShow)
	local P = TooltipDataProcessor
	local TT = Enum and Enum.TooltipDataType
	if P and P.AddTooltipPostCall and TT then
		P.AddTooltipPostCall(TT.Unit, function(tt) local ok, err = pcall(OnUnit, tt); if not ok then T.lastError = err end end)
		if TT.Spell then P.AddTooltipPostCall(TT.Spell, function(tt, data) AddID(tt, "Spell ID", data and data.id) end) end
		if TT.UnitAura then P.AddTooltipPostCall(TT.UnitAura, function(tt, data) AddID(tt, "Spell ID", data and data.id) end) end
		if TT.Item then P.AddTooltipPostCall(TT.Item, function(tt, data) AddID(tt, "Item ID", data and data.id) end) end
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
	if c.pvpRatings and RequestRatedInfo then pcall(RequestRatedInfo) end
	-- combat started with a tooltip up
	ns:On("PLAYER_REGEN_DISABLED", function()
		if GameTooltip:IsShown() then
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
end

ns:RegisterModule("Tooltip", T)
