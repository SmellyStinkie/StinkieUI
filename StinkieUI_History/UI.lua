-- StinkieUI History: the window (/mh) with PvP, Mythic+ and Raid modes.
-- Each mode has a browsable list + full scoreboard, breakdown stats, and interactive charts + Hall of Fame.
local _, H = ...

local SUI = StinkieUI_Shared
local D = H.Data
local W = SUI.Options.W
local ACCENT, BRAND = SUI.ACCENT, SUI.BRAND
local Label, FlatButton, Flat = W.Label, W.FlatButton, W.Flat

local WIN_W, WIN_H, HEAD_H = 1010, 684, 58
local ROW_H, LIST_ROWS = 24, 22 -- fills the window: 22 rows + header = the body height

---------------------------------------------------------------------------
-- Formatting helpers
---------------------------------------------------------------------------
local BRACKET_LABEL = SUI.MatchRecorder.BRACKET_LABEL
local WEEKDAYS = { [0] = "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }

local specCache = {}
local function SpecInfo(id)
	if not id or id == 0 then return nil end
	local c = specCache[id]
	if c == nil then
		local ok, _, name, _, icon, role, classFile = pcall(GetSpecializationInfoByID, id)
		c = (ok and name) and { name = name, icon = icon, role = role, class = classFile } or false
		specCache[id] = c
	end
	return c or nil
end

local function SpecIcon(id, size)
	local s = SpecInfo(id)
	if not s then return "" end
	size = size or 16
	return string.format("|T%s:%d:%d:0:0:64:64:5:59:5:59|t", tostring(s.icon), size, size)
end

local function SpecName(id)
	local s = SpecInfo(id)
	return s and s.name or (id and id ~= 0 and ("spec " .. id) or "?")
end

local function ClassColored(text, classFile)
	local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
	if not c then return text end
	return string.format("|cff%02x%02x%02x%s|r", c.r * 255, c.g * 255, c.b * 255, text)
end

local heroCache = {}
local function HeroName(id)
	if not id then return "?" end
	local saved = D.Archive().heroNames
	if saved and saved[id] then return saved[id] end
	if heroCache[id] == nil then
		local name
		pcall(function()
			local info = C_Traits.GetSubTreeInfo(C_ClassTalents.GetActiveConfigID(), id)
			name = info and info.name
		end)
		if name and name ~= "" then
			heroCache[id] = name
			if saved then saved[id] = name end
		else
			heroCache[id] = "Hero tree " .. id
		end
	end
	return heroCache[id]
end

local ROLE_FROM_FLAG = { [1] = "TANK", [2] = "DAMAGER", [4] = "HEALER", [8] = "DAMAGER" }
local ROLE_MEDIA = { HEALER = "roleHealer", TANK = "roleTank", DAMAGER = "roleDamage" }
local function RoleOfPlayer(pl)
	local info = SpecInfo(pl.spec)
	if info and info.role then return info.role end
	return pl.role and ROLE_FROM_FLAG[pl.role] or nil
end
local function RoleIcon(role, size)
	local key = role and ROLE_MEDIA[role]
	local tex = key and SUI.MEDIA and SUI.MEDIA[key]
	if not tex then return "" end
	size = size or 12
	return string.format("|T%s:%d:%d:0:0:64:64:4:60:4:60|t ", tostring(tex), size, size)
end
local function StarIcon(size)
	local tex = SUI.MEDIA and SUI.MEDIA.star
	if not tex then return "|cffffd233*|r " end
	size = size or 12
	return string.format("|T%s:%d:%d:0:0:64:64:4:60:4:60:255:210:50|t ", tostring(tex), size, size)
end

local CLASS_INFO = {
	[1] = { "Warrior", "WARRIOR" }, [2] = { "Paladin", "PALADIN" }, [3] = { "Hunter", "HUNTER" },
	[4] = { "Rogue", "ROGUE" }, [5] = { "Priest", "PRIEST" }, [6] = { "Death Knight", "DEATHKNIGHT" },
	[7] = { "Shaman", "SHAMAN" }, [8] = { "Mage", "MAGE" }, [9] = { "Warlock", "WARLOCK" },
	[10] = { "Monk", "MONK" }, [11] = { "Druid", "DRUID" }, [12] = { "Demon Hunter", "DEMONHUNTER" },
	[13] = { "Evoker", "EVOKER" },
}
local function ClassLabel(classID)
	local info = CLASS_INFO[tonumber(classID) or 0]
	if not info then return "Class " .. tostring(classID) end
	local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[info[2]]
	if col and col.r then
		return string.format("|cff%02x%02x%02x%s|r", col.r * 255, col.g * 255, col.b * 255, info[1])
	end
	return info[1]
end
local function ClassIcon(classID, size)
	local info = CLASS_INFO[tonumber(classID) or 0]
	if not info then return "" end
	size = size or 16
	local atlas = "classicon-" .. info[2]:lower()
	if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
		return string.format("|A:%s:%d:%d|a", atlas, size, size)
	end
	local tc = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[info[2]]
	if tc then
		return string.format("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CharacterCreate-Classes:%d:%d:0:0:256:256:%d:%d:%d:%d|t",
			size, size, math.floor(tc[1] * 256), math.floor(tc[2] * 256), math.floor(tc[3] * 256), math.floor(tc[4] * 256))
	end
	return string.format("|TInterface\\Icons\\ClassIcon_%s:%d:%d:0:0:64:64:5:59:5:59|t", info[2], size, size)
end
local function SpecOrClassCell(specID, classID, size)
	if SpecInfo(specID) then return SpecIcon(specID, size) .. " " .. SpecName(specID) end
	if classID and CLASS_INFO[tonumber(classID) or 0] then
		return ClassIcon(classID, size) .. " " .. ClassLabel(classID)
	end
	return SpecName(specID)
end
local function SpecOrClassName(specID, classID)
	if SpecInfo(specID) then return SpecName(specID) end
	local info = classID and CLASS_INFO[tonumber(classID) or 0]
	return info and info[1] or SpecName(specID)
end

local function CompIcons(key, size)
	if not key or key == "" then return "" end
	local out = {}
	for tok in tostring(key):gmatch("%-?%d+") do
		local n = tonumber(tok)
		if n and n > 0 then
			out[#out + 1] = SpecIcon(n, size)
		elseif n and n < 0 then
			out[#out + 1] = ClassIcon(-n, size)
		end
	end
	return table.concat(out, "")
end

local function Clock(s)
	if not s then return "" end
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function Short(n)
	if not n then return "" end
	if n >= 1e6 then return string.format("%.1fM", n / 1e6) end
	if n >= 1e3 then return string.format("%.0fk", n / 1e3) end
	return tostring(n)
end

local function Pct(v) return v and string.format("%.0f%%", v * 100) or "-" end

local function Signed(n)
	if not n then return "" end
	n = math.floor(n + 0.5)
	if n > 0 then return "|cff55ff55+" .. n .. "|r" end
	if n < 0 then return "|cffff5555" .. n .. "|r" end
	return "0"
end

-- MMR the way the lists show it: 0 or missing means the game gave none
local function MMRText(v)
	if v == nil or v == 0 then return "N/A" end
	return tostring(v)
end

local function ResultText(s)
	local mode = s and (s.mode or D.ModeOf(s.bracket))
	if mode == "mplus" then
		if s.result == "W" then
			local u = s.upgrade and s.upgrade > 0 and ("+" .. s.upgrade .. " ") or ""
			return "|cff55ff55" .. u .. "Timed|r"
		end
		if s.result == "L" then return "|cffff5555Depleted|r" end
		if s.result == "A" then return "|cffffaa44Abandoned|r" end
		return "-"
	elseif mode == "raid" then
		if s.result == "W" then return "|cff55ff55Kill|r" end
		if s.result == "L" then return "|cffff5555Wipe|r" end
		return "-"
	elseif mode == "delves" then
		if s.bracket == "delve-q" or s.bracket == "delve-qq" then
			if s.result == "W" then return "|cff55ff55Kill|r" end
			if s.result == "L" then return "|cffff5555Wipe|r" end
			return "-"
		end
		if s.result == "W" then return "|cff55ff55Cleared|r" end
		if s.result == "L" then return "|cffff5555Failed|r" end
		return "-"
	end
	if s.rounds and (s.bracket == "shuffle" or s.bracket == "shuffle-u") then
		local col = s.rounds > 3 and "55ff55" or s.rounds == 3 and "dddddd" or "ff5555"
		return string.format("|cff%s%d-%d|r", col, s.rounds, 6 - s.rounds)
	end
	if s.result == "W" then return "|cff55ff55Win|r" end
	if s.result == "L" then return "|cffff5555Loss|r" end
	if s.result == "D" then return "Draw" end
	return "-"
end

local RAID_DIFF_COLOR = {
	["raid-mythic"] = "c77dff", ["raid-heroic"] = "55aaff",
	["raid-normal"] = "55ff77", ["raid-lfr"] = "aaaaaa",
	["delve-qq"] = "ffd233", ["delve-q"] = "ff9944", delve = "66d9ff",
}
local function DiffText(bracket)
	local lbl = BRACKET_LABEL[bracket] or bracket or "Raid"
	local col = RAID_DIFF_COLOR[bracket]
	return col and ("|cff" .. col .. lbl .. "|r") or lbl
end

local CurrentMode
local GroupLabel
function GroupLabel(by, key)
	if by == "comp" or by == "allyComp" then return CompIcons(key, 18) end
	if by == "enemySpec" or by == "mySpec" then return SpecIcon(key, 16) .. " " .. SpecName(key) end
	if by == "enemyClass" then return ClassLabel(key) end
	if by == "hero" then
		local sp, hr = tostring(key):match("^(%d+):(%d+)$")
		if sp and hr then
			return SpecIcon(tonumber(sp), 16) .. " " .. HeroName(tonumber(hr)) .. " (" .. SpecName(tonumber(sp)) .. ")"
		end
		return HeroName(tonumber(key) or key)
	end
	if by == "hour" then return string.format("%02d:00", key) end
	if by == "weekday" then return WEEKDAYS[key] or tostring(key) end
	if by == "bracket" then return BRACKET_LABEL[key] or key end
	if by == "mmrBand" then return key .. "-" .. (key + 99) end
	if by == "season" then return D.SeasonName(key, CurrentMode()) end
	if by == "keyLevel" then return CurrentMode() == "delves" and ("Tier " .. tostring(key)) or ("+" .. tostring(key)) end
	if by == "affix" then return D.AffixName(key) end
	if by == "upgrade" then
		if key == "Abandoned" then return "|cffffaa44Abandoned|r" end
		if key == "Depleted" then return "|cffff5555Depleted|r" end
		local u = tonumber(key) or 0
		return u > 0 and ("|cff55ff55+" .. u .. " Timed|r") or "|cffff5555Depleted|r"
	end
	if by == "faction" then
		if key == "Horde" then return "|cffe04040" .. (FACTION_HORDE or "Horde") .. "|r" end
		if key == "Alliance" then return "|cff4080ff" .. (FACTION_ALLIANCE or "Alliance") .. "|r" end
	end
	if by == "mapFaction" then
		local map, side = tostring(key):match("^(.*) %- (%a+)$")
		if map then return map .. "  " .. GroupLabel("faction", side) end
	end
	return tostring(key)
end

---------------------------------------------------------------------------
-- Small widgets
---------------------------------------------------------------------------
local function Text(parent, size, justify, color)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	SUI.SetFont(fs, size or 12, "OUTLINE")
	fs:SetJustifyH(justify or "LEFT")
	fs:SetWordWrap(false)
	if color then fs:SetTextColor(color[1], color[2], color[3]) end
	return fs
end

local function Dropdown(parent, width, items, get, set)
	local btn
	btn = FlatButton(parent, "", width, function()
		W.ShowPopup(btn, type(items) == "function" and items() or items, get(), function(v)
			set(v)
			btn:Sync()
		end)
	end)
	btn.text:ClearAllPoints()
	btn.text:SetPoint("LEFT", 8, 0)
	btn.text:SetPoint("RIGHT", -16, 0)
	btn.text:SetJustifyH("LEFT")
	btn.text:SetWordWrap(false)
	local arrow = Label(btn, "v", 11, { 0.6, 0.6, 0.65 })
	arrow:SetPoint("RIGHT", -6, 0)
	function btn:Sync()
		local cur = get()
		for _, it in ipairs(type(items) == "function" and items() or items) do
			if it[1] == cur then self.text:SetText(it[2]) return end
		end
		self.text:SetText(tostring(cur))
	end
	btn.set = set
	btn:Sync()
	return btn
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local win
local filters = { period = "all", season = "current" }
local view = { mode = "pvp", tab = "matches", offset = 0, groupBy = "map", minGames = 1, sortCol = 2, sortDesc = true, statOffset = 0, chartMode = "rating", distMode = "auto" }
local filtered = {}

CurrentMode = function() return view.mode or "pvp" end

local function ModeSummaries()
	local m = CurrentMode()
	local out = {}
	for _, s in ipairs(D.summaries or {}) do
		if (s.mode or D.ModeOf(s.bracket)) == m then out[#out + 1] = s end
	end
	return out
end

local function LatestSeason()
	local best
	for _, s in ipairs(ModeSummaries()) do
		if s.season and (not best or s.season > best) then best = s.season end
	end
	return best
end

local function CurrentFilter()
	local season = filters.season
	local seasonIsCurrent = (season == "current")
	if seasonIsCurrent then season = LatestSeason() end
	local currentSeasonMinT
	if seasonIsCurrent and season and CurrentMode() == "mplus" then
		for _, s in ipairs(ModeSummaries()) do
			if s.season == season and s.t and (not currentSeasonMinT or s.t < currentSeasonMinT) then
				currentSeasonMinT = s.t
			end
		end
		if currentSeasonMinT then currentSeasonMinT = currentSeasonMinT - 14 * 86400 end
	end
	local f = {
		mode = CurrentMode(),
		bracket = filters.bracket, map = filters.map, char = filters.char, role = filters.role,
		season = season, seasonIsCurrent = seasonIsCurrent, currentSeasonMinT = currentSeasonMinT,
		result = filters.result, spec = filters.spec, starred = filters.starred,
		keyMin = filters.keyMin, affix = filters.affix, boss = filters.boss,
		drillBy = filters.drillBy, drillKey = filters.drillKey, tMin = filters.tMin, tMax = filters.tMax,
	}
	local now = time()
	if filters.period == "today" then f.since = now - 86400
	elseif filters.period == "7" then f.since = now - 7 * 86400
	elseif filters.period == "30" then f.since = now - 30 * 86400 end
	if filters.search and filters.search ~= "" then f.search = filters.search:lower() end
	return f
end

local Refresh -- forward

local BRACKETS = {
	{ nil, "All brackets" }, { "arena", "Arena (2v2 + 3v3)" }, { "2v2", "2v2" }, { "3v3", "3v3" },
	{ "shuffleAll", "Solo Shuffle (all)" }, { "shuffle", "Solo Shuffle (rated)" },
	{ "blitzAll", "Blitz (all)" }, { "blitz", "Blitz (rated)" }, { "rbg", "Rated BG" },
	{ "skirmish", "Skirmish" }, { "bg", "Battleground" }, { "brawl", "Brawl" },
	{ "shuffle-round", "Shuffle rounds (imported)" },
}
local KEY_LEVEL_FILTERS = {
	{ nil, "All keys" }, { 2, "+2 and up" }, { 7, "+7 and up" }, { 10, "+10 and up" },
	{ 12, "+12 and up" }, { 14, "+14 and up" }, { 16, "+16 and up" },
}
local RAID_DIFFS = {
	{ nil, "All diffs" }, { "raid-mythic", "Mythic" }, { "raid-heroic", "Heroic" },
	{ "raid-normal", "Normal" }, { "raid-lfr", "LFR" },
}
local DELVE_DIFFS = {
	{ nil, "All delves" }, { "delveBoss", "Nemesis (? / ??)" }, { "delve-qq", "?? Boss" },
	{ "delve-q", "? Boss" }, { "delve", "Delves (T1-11)" },
}

local function PrimaryFilterItems()
	local m = CurrentMode()
	if m == "mplus" then return KEY_LEVEL_FILTERS end
	if m == "raid" then return RAID_DIFFS end
	if m == "delves" then return DELVE_DIFFS end
	return BRACKETS
end

local function ResultFilterItems()
	local m = CurrentMode()
	if m == "mplus" then return { { nil, "All" }, { "NO_A", "Completed" }, { "W", "Timed" }, { "L", "Depleted" }, { "A", "Abandoned" } } end
	if m == "raid" then return { { nil, "All" }, { "W", "Kills" }, { "L", "Wipes" } } end
	if m == "delves" then return { { nil, "All" }, { "W", "Clears / Kills" }, { "L", "Wipes / Fails" } } end
	return { { nil, "All" }, { "W", "Wins" }, { "L", "Losses" } }
end

-- Cached per-(mode, summarySeq) filter dropdown lists so opening dropdowns and typing
-- in Search never rescans thousands of matches.
local ddCache = { key = nil }
local function DropdownCache()
	local k = CurrentMode() .. ":" .. tostring(D.summarySeq or 0) .. ":" .. tostring(D.summaries and #D.summaries or 0)
	if ddCache.key ~= k then
		ddCache = { key = k }
	end
	return ddCache
end

local function CharItems()
	local c = DropdownCache()
	if c.chars then return c.chars end
	local seen, items = {}, { { nil, "All characters" } }
	for _, s in ipairs(ModeSummaries()) do
		if s.char and not seen[s.char] then seen[s.char] = true; items[#items + 1] = { s.char, s.char } end
	end
	c.chars = items
	return items
end

local function SpecItems()
	local c = DropdownCache()
	if c.specs then return c.specs end
	local seen, list = {}, {}
	for _, s in ipairs(ModeSummaries()) do
		if s.spec and not seen[s.spec] then seen[s.spec] = true; list[#list + 1] = s.spec end
	end
	table.sort(list, function(a, b) return SpecName(a) < SpecName(b) end)
	local items = { { nil, "All my specs" } }
	for _, id in ipairs(list) do items[#items + 1] = { id, SpecIcon(id, 14) .. " " .. SpecName(id) } end
	c.specs = items
	return items
end

local function MapItems()
	local c = DropdownCache()
	if c.maps then return c.maps end
	local seen, list = {}, {}
	for _, s in ipairs(ModeSummaries()) do
		if s.map and s.map ~= "" and not seen[s.map] then seen[s.map] = true; list[#list + 1] = s.map end
	end
	table.sort(list)
	local m = CurrentMode()
	local allLbl = m == "mplus" and "All dungeons" or (m == "raid" and "All raids" or (m == "delves" and "All delves" or "All maps"))
	local items = { { nil, allLbl } }
	for _, name in ipairs(list) do items[#items + 1] = { name, name } end
	c.maps = items
	return items
end

local function AffixItems()
	local c = DropdownCache()
	if c.affixes then return c.affixes end
	local items = { { nil, "All affixes" } }
	for _, a in ipairs(D.Affixes(ModeSummaries())) do
		items[#items + 1] = { a.id, a.name }
	end
	c.affixes = items
	return items
end

local function SeasonItems()
	local c = DropdownCache()
	if c.seasons then return c.seasons end
	local seen, items = {}, { { nil, "All seasons" } }
	local list = {}
	for _, s in ipairs(ModeSummaries()) do
		if s.season and not seen[s.season] then seen[s.season] = true; list[#list + 1] = s.season end
	end
	table.sort(list, function(a, b) return a > b end)
	local mode = CurrentMode()
	if list[1] then
		items[#items + 1] = { "current", "Current: " .. D.SeasonName(list[1], mode) }
	else
		items[#items + 1] = { "current", "Current season" }
	end
	for _, v in ipairs(list) do items[#items + 1] = { v, D.SeasonName(v, mode) } end
	c.seasons = items
	return items
end

function H.SetMode(mode, skipSave)
	if mode ~= "pvp" and mode ~= "mplus" and mode ~= "raid" and mode ~= "delves" then mode = "pvp" end
	if not skipSave then
		local a = D.Archive()
		a.window = a.window or {}
		a.window.lastMode = mode
	end
	if view.mode == mode then
		if win and win:IsShown() then Refresh() end
		return
	end
	view.mode = mode
	filters.bracket, filters.keyMin, filters.affix, filters.map, filters.boss = nil, nil, nil, nil, nil
	if type(filters.season) == "number" then filters.season = "current" end
	if mode ~= "mplus" and (filters.result == "A" or filters.result == "NO_A") then filters.result = nil end
	filters.drillBy, filters.drillKey, filters.drillLabel = nil, nil, nil
	filters.tMin, filters.tMax, filters.sessionLabel = nil, nil, nil
	view.offset, view.statOffset = 0, 0
	view.distMode = "records"
	view.hofBracket = "all"
	if mode == "mplus" then
		view.groupBy = "map"
		view.chartMode = "score"
	elseif mode == "raid" then
		view.groupBy = "boss"
		view.chartMode = "dps"
	elseif mode == "delves" then
		view.groupBy = "boss"
		view.chartMode = "dps"
	else
		view.groupBy = "map"
		view.chartMode = "rating"
	end
	if win and win.detail then win.detail:Hide() end
	if win and win:IsShown() then Refresh() end
end

---------------------------------------------------------------------------
-- Matches / Runs / Bosses tab
---------------------------------------------------------------------------
local COLUMNS_BY_MODE = {
	pvp = {
		{ "Date", 92 }, { "Bracket", 98 }, { "Map", 140 }, { "Result", 52 }, { "Rating", 92 }, { "MMR", 52 },
		{ "Length", 48 }, { "Queue", 48 }, { "Me", 30 }, { "Opponents", 150 }, { "Damage", 56 }, { "Healing", 56 },
	},
	mplus = {
		{ "Date", 92 }, { "Key", 44 }, { "Dungeon", 184 }, { "Result", 74 }, { "Score", 86 }, { "Deaths", 50 },
		{ "Time", 88 }, { "Me", 30 }, { "Party", 118 }, { "Damage", 56 }, { "DPS", 48 }, { "Healing", 44 },
	},
	raid = {
		{ "Date", 92 }, { "Diff", 60 }, { "Boss", 168 }, { "Result", 54 }, { "Raid", 136 }, { "Size", 42 },
		{ "Length", 52 }, { "Deaths", 50 }, { "Me", 30 }, { "Damage", 76 }, { "DPS", 76 }, { "Healing", 78 },
	},
	delves = {
		{ "Date", 92 }, { "Tier / Diff", 66 }, { "Delve / Boss", 184 }, { "Result", 60 }, { "Location", 126 }, { "Deaths", 46 },
		{ "Length", 52 }, { "Me", 30 }, { "Group", 56 }, { "Damage", 68 }, { "DPS", 66 }, { "Healing", 68 },
	},
}

local function ApplyMatchColumns(p, mode)
	if p.appliedMode == mode then return end
	p.appliedMode = mode
	local cols = COLUMNS_BY_MODE[mode] or COLUMNS_BY_MODE.pvp
	local x = 6
	for ci, col in ipairs(cols) do
		local h = p.colHeaders[ci]
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", x, -4)
		h:SetText(col[1])
		x = x + col[2]
	end
	for _, r in ipairs(p.rows) do
		local cx = 6
		for ci, col in ipairs(cols) do
			local fs = r.cells[ci]
			fs:ClearAllPoints()
			fs:SetPoint("LEFT", cx, 0)
			fs:SetWidth(col[2] - 6)
			cx = cx + col[2]
		end
	end
end

local function BuildMatches(parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetAllPoints()
	p.colHeaders = {}
	local x = 6
	for ci, col in ipairs(COLUMNS_BY_MODE.pvp) do
		local h = Text(p, 12, "LEFT", ACCENT)
		h:SetPoint("TOPLEFT", x, -4)
		h:SetText(col[1])
		p.colHeaders[ci] = h
		x = x + col[2]
	end
	p.rows = {}
	for i = 1, LIST_ROWS do
		local r = CreateFrame("Button", nil, p)
		r:SetSize(WIN_W - 54, ROW_H - 2)
		r:SetPoint("TOPLEFT", 0, -22 - (i - 1) * ROW_H)
		r.bg = Flat(r, 1, 1, 1, i % 2 == 0 and 0.03 or 0.0)
		r.hl = r:CreateTexture(nil, "ARTWORK")
		r.hl:SetAllPoints()
		r.hl:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 0.45)
		r.hl:Hide()
		r:SetScript("OnEnter", function(self)
			self.hl:Show()
			local note = self.summary and D.GetNote(self.summary)
			if note and note ~= "" then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText("Note", ACCENT[1], ACCENT[2], ACCENT[3])
				GameTooltip:AddLine(note, 1, 1, 1, true)
				GameTooltip:Show()
			end
		end)
		r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
		r:SetScript("OnClick", function(self) if self.summary then H.ShowDetail(self.summary) end end)
		r.cells = {}
		local cx = 6
		for c, col in ipairs(COLUMNS_BY_MODE.pvp) do
			local fs = Text(r, 12, "LEFT")
			fs:SetPoint("LEFT", cx, 0)
			fs:SetWidth(col[2] - 6)
			r.cells[c] = fs
			cx = cx + col[2]
		end
		p.rows[i] = r
	end
	p.appliedMode = "pvp"
	p.empty = Text(p, 14, "CENTER", { 0.7, 0.68, 0.6 })
	p.empty:SetPoint("CENTER")
	p:EnableMouseWheel(true)
	p:SetScript("OnMouseWheel", function(_, delta)
		view.offset = math.max(0, math.min(math.max(0, #filtered - LIST_ROWS), view.offset - delta * 3))
		H.RenderMatches()
	end)
	-- scroll bar: click anywhere on it to jump there, or drag the thumb
	local bar = CreateFrame("Button", nil, p)
	bar:SetWidth(12)
	bar:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -22)
	bar:SetHeight(LIST_ROWS * ROW_H)
	bar:SetFrameLevel(p:GetFrameLevel() + 10)
	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetAllPoints()
	bar.bg:SetColorTexture(1, 1, 1, 0.05)
	p.track = bar:CreateTexture(nil, "ARTWORK")
	p.track:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.7)
	p.track:SetWidth(6)
	local function SeekTo()
		local _, cy = GetCursorPosition()
		local scale = bar:GetEffectiveScale()
		local top, h = bar:GetTop(), bar:GetHeight()
		if not (top and h and h > 0 and scale > 0) then return end
		local frac = math.max(0, math.min(1, (top - cy / scale) / h))
		local maxOff = math.max(0, #filtered - LIST_ROWS)
		view.offset = math.floor(frac * maxOff + 0.5)
		H.RenderMatches()
	end
	bar:SetScript("OnMouseDown", function(self)
		SeekTo()
		self:SetScript("OnUpdate", SeekTo)
	end)
	bar:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
	bar:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
	p.scrollBar = bar
	return p
end

function H.RenderMatches()
	local p = win.matches
	local mode = CurrentMode()
	ApplyMatchColumns(p, mode)
	for i, r in ipairs(p.rows) do
		local s = filtered[view.offset + i]
		r.summary = s
		if s then
			local c = r.cells
			local prefix = D.IsStarred(s) and StarIcon(11) or ""
			local noteMark = D.GetNote(s) and (" |cff" .. SUI.ACCENT_HEX .. "*|r") or ""
			c[1]:SetText(prefix .. date("%m/%d %H:%M", s.t))
			if mode == "mplus" then
				c[2]:SetText(s.keyLevel and ("|cff" .. SUI.ACCENT_HEX .. "+" .. s.keyLevel .. "|r") or "-")
				c[3]:SetText((s.map or "Dungeon") .. noteMark)
				c[4]:SetText(ResultText(s))
				if s.ratingAfter and s.rating and s.ratingAfter ~= s.rating then
					c[5]:SetText(s.ratingAfter .. " " .. Signed(s.ratingAfter - s.rating))
				elseif s.ratingAfter then
					c[5]:SetText(tostring(s.ratingAfter))
				else
					c[5]:SetText("")
				end
				c[6]:SetText(s.pveDeaths ~= nil and tostring(s.pveDeaths) or (s.deaths ~= nil and tostring(s.deaths) or "-"))
				c[7]:SetText(Clock(s.dur) .. (s.par and (" / " .. Clock(s.par)) or ""))
				c[8]:SetText(SpecIcon(s.spec, 16))
				c[9]:SetText(CompIcons(s.allyComp, 16))
				c[10]:SetText(Short(s.dmg))
				c[11]:SetText((s.dmg and s.dur and s.dur > 0) and Short(math.floor(s.dmg / s.dur)) or "")
				c[12]:SetText(Short(s.heal))
			elseif mode == "raid" then
				c[2]:SetText(DiffText(s.bracket))
				c[3]:SetText((s.boss or "Boss") .. noteMark)
				c[4]:SetText(ResultText(s))
				c[5]:SetText(s.map or "")
				c[6]:SetText(s.groupSize and s.groupSize > 0 and (s.groupSize .. "p") or "")
				c[7]:SetText(Clock(s.dur))
				c[8]:SetText(s.pveDeaths ~= nil and tostring(s.pveDeaths) or (s.deaths ~= nil and tostring(s.deaths) or "-"))
				c[9]:SetText(SpecIcon(s.spec, 16))
				c[10]:SetText(Short(s.dmg))
				c[11]:SetText((s.dmg and s.dur and s.dur > 0) and Short(math.floor(s.dmg / s.dur)) or "")
				c[12]:SetText(Short(s.heal))
			elseif mode == "delves" then
				local isBoss = s.bracket == "delve-q" or s.bracket == "delve-qq"
				local diffStr = isBoss and DiffText(s.bracket) or (s.keyLevel and ("|cff66d9ffTier " .. s.keyLevel .. "|r") or DiffText("delve"))
				c[2]:SetText(diffStr)
				c[3]:SetText(((isBoss and (s.boss or s.map)) or s.map or "Delve") .. noteMark)
				c[4]:SetText(ResultText(s))
				c[5]:SetText(isBoss and (s.map or "") or (s.boss or ""))
				c[6]:SetText(s.pveDeaths ~= nil and tostring(s.pveDeaths) or (s.deaths ~= nil and tostring(s.deaths) or "-"))
				c[7]:SetText(Clock(s.dur))
				c[8]:SetText(SpecIcon(s.spec, 16))
				c[9]:SetText(s.groupSize and s.groupSize > 1 and (s.groupSize .. "p") or "Solo")
				c[10]:SetText(Short(s.dmg))
				c[11]:SetText((s.dmg and s.dur and s.dur > 0) and Short(math.floor(s.dmg / s.dur)) or "")
				c[12]:SetText(Short(s.heal))
			else
				c[2]:SetText(BRACKET_LABEL[s.bracket] or s.bracket or "")
				c[3]:SetText((s.map or "") .. noteMark)
				c[4]:SetText(ResultText(s))
				if s.ratingAfter and s.rating then
					c[5]:SetText(s.ratingAfter .. "  " .. Signed(s.ratingAfter - s.rating))
				else
					c[5]:SetText("")
				end
				c[6]:SetText(MMRText(s.mmrAfter or s.mmr))
				c[7]:SetText(Clock(s.dur))
				c[8]:SetText(Clock(s.queue))
				c[9]:SetText(SpecIcon(s.spec, 16))
				if #s.enemySpecs <= 6 then
					c[10]:SetText(CompIcons(s.enemyComp, 16))
				else
					c[10]:SetText(#s.enemySpecs .. " players")
				end
				c[11]:SetText(Short(s.dmg))
				c[12]:SetText(Short(s.heal))
			end
			r:Show()
		else
			r:Hide()
		end
	end
	local total = #filtered
	local modeTotal = #ModeSummaries()
	local emptyMsg
	if modeTotal == 0 then
		if mode == "mplus" then emptyMsg = "No Mythic+ runs saved yet. Finish a keystone and it's recorded automatically."
		elseif mode == "raid" then emptyMsg = "No raid pulls saved yet. Boss kills and wipes are recorded automatically."
		elseif mode == "delves" then emptyMsg = "No Delve runs or ? / ?? boss attempts saved yet. Clears and Nemesis boss pulls are recorded automatically."
		else emptyMsg = "No PvP matches saved yet. They're saved automatically when a match ends." end
	else
		emptyMsg = mode == "mplus" and "No Mythic+ runs match these filters."
			or (mode == "raid" and "No raid pulls match these filters."
				or (mode == "delves" and "No Delve runs match these filters." or "No matches match these filters."))
	end
	p.empty:SetText(total == 0 and emptyMsg or "")
	if total > LIST_ROWS then
		local viewH = LIST_ROWS * ROW_H
		local h = math.max(20, viewH * LIST_ROWS / total)
		local y = (viewH - h) * (view.offset / (total - LIST_ROWS))
		p.track:ClearAllPoints()
		p.track:SetPoint("TOP", p.scrollBar, "TOP", 0, -y)
		p.track:SetHeight(h)
		p.track:Show()
		p.scrollBar:Show()
	else
		p.track:Hide()
		p.scrollBar:Hide()
	end
	H.UpdateCount()
end

---------------------------------------------------------------------------
-- Match detail
---------------------------------------------------------------------------
local DETAIL_COLS = {
	{ "Player", 166 }, { "Spec", 110 }, { "Damage", 68 }, { "Healing", 68 }, { "KB", 28 }, { "Deaths", 36 },
	{ "DPS", 52 }, { "Int", 28 }, { "Disp", 32 }, { "Rating", 50 }, { "Change", 46 }, { "MMR", 48 },
}
local PVE_DETAIL_COLS = {
	{ "Player", 214, key = 1 }, { "Spec", 136, key = 2 }, { "Damage", 94, key = 3 }, { "Healing", 94, key = 4 },
	{ "DPS", 72, key = 7 }, { "HPS", 72, key = 13 }, { "Dmg Taken", 84, key = 14 }, { "Deaths", 56, key = 6 },
	{ "Int", 48, key = 8 }, { "Disp", 52, key = 9 },
}

local function CreateTeamTotalRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(WIN_W - 40, 18)
	r.bg = Flat(r, ACCENT[1], ACCENT[2], ACCENT[3], 0.08)
	r.cells = {}
	r:Hide()
	return r
end

local function BuildDetail(parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetAllPoints()
	p:Hide()
	local back = FlatButton(p, "< Back", 72, function()
		p:Hide()
		if p.returnTab == "charts" or p.returnTab == "stats" then
			view.tab = p.returnTab
			Refresh()
		else
			win.matches:Show()
		end
	end)
	back:SetPoint("TOPLEFT", 0, 0)
	p.prevBtn = FlatButton(p, "< Prev", 56, function()
		if p.navPrev then H.ShowDetail(p.navPrev, p.returnTab) end
	end)
	p.prevBtn:SetPoint("LEFT", back, "RIGHT", 4, 0)
	p.nextBtn = FlatButton(p, "Next >", 56, function()
		if p.navNext then H.ShowDetail(p.navNext, p.returnTab) end
	end)
	p.nextBtn:SetPoint("LEFT", p.prevBtn, "RIGHT", 4, 0)
	p.title = Text(p, 15, "LEFT", BRAND.cream)
	p.title:SetPoint("LEFT", p.nextBtn, "RIGHT", 10, 0)
	p.title:SetWidth(420)

	p.loadout = FlatButton(p, "Copy loadout", 108, function()
		if p.match and p.match.loadout then W.ShowTextPopup("Talent loadout", p.match.loadout) end
	end)
	p.loadout:SetPoint("TOPRIGHT", 0, 0)
	p.copySummary = FlatButton(p, "Copy summary", 108, function()
		if p.match then W.ShowTextPopup("Match summary", D.MatchSummaryText(p.match, SpecName, HeroName)) end
	end)
	p.copySummary:SetPoint("RIGHT", p.loadout, "LEFT", -4, 0)
	p.starBtn = FlatButton(p, "Star", 54, function()
		if not p.summary then return end
		local on = D.ToggleStar(p.summary)
		p.starBtn:SetSelected(on)
		p.starBtn.text:SetText(on and "Starred" or "Star")
		if win.matches:IsShown() then H.RenderMatches() end
	end)
	p.starBtn:SetPoint("RIGHT", p.copySummary, "LEFT", -4, 0)
	p.recapBtn = FlatButton(p, "Top Abilities", 92, function()
		if not p.recapPanel then return end
		p.recapOverlayOn = not p.recapOverlayOn
		p.recapPanel:SetShown(p.recapOverlayOn)
		p.recapBtn:SetSelected(p.recapOverlayOn)
	end)
	p.recapBtn:SetPoint("RIGHT", p.starBtn, "LEFT", -4, 0)
	p.recapBtn:Hide()

	p.line1 = Text(p, 13, "LEFT")
	p.line1:SetPoint("TOPLEFT", 0, -28)
	p.line2 = Text(p, 12, "LEFT", { 0.8, 0.78, 0.7 })
	p.line2:SetPoint("TOPLEFT", 0, -46)

	-- inline personal match note (saved on Enter or focus lost)
	local noteLabel = Text(p, 11, "LEFT", { 0.65, 0.63, 0.56 })
	noteLabel:SetPoint("TOPLEFT", 0, -65)
	noteLabel:SetText("Note:")
	local noteBox = W.EditBox(p, 560)
	noteBox:SetHeight(18)
	noteBox:SetPoint("LEFT", noteLabel, "RIGHT", 6, 0)
	noteBox:SetJustifyH("LEFT")
	local noteHint = Text(noteBox, 11, "LEFT", { 0.45, 0.43, 0.40 })
	noteHint:SetPoint("LEFT", 6, 0)
	noteHint:SetText("Add a note for this match (press Enter to save)...")
	local function saveNote(self)
		if p.summary and not p.loadingNote then
			D.SetNote(p.summary, self:GetText())
		end
	end
	noteBox:SetScript("OnMouseDown", function(self) self:SetFocus() end)
	noteBox:SetScript("OnEnterPressed", function(self) saveNote(self); self:ClearFocus() end)
	noteBox:SetScript("OnEditFocusLost", saveNote)
	noteBox:SetScript("OnTextChanged", function(self) noteHint:SetShown(self:GetText() == "") end)
	p.noteBox, p.noteHint = noteBox, noteHint

	p.line3 = Text(p, 12, "LEFT", { 0.70, 0.68, 0.60 })
	p.line3:SetPoint("TOPLEFT", 0, -86)
	p.cells = {}
	p.statHeaders = {}
	p.roundButtons = {}
	-- Clickable player head-to-head popup card (Rivals & Duos)
	local card = CreateFrame("Frame", nil, p)
	card:SetSize(330, 128)
	card:SetFrameStrata("DIALOG")
	card:SetFrameLevel(p:GetFrameLevel() + 30)
	card:EnableMouse(true)
	Flat(card, 0.08, 0.07, 0.05, 0.98)
	SUI.CreateBackdrop(card, 0)
	card.title = Text(card, 14, "LEFT", BRAND.cream)
	card.title:SetPoint("TOPLEFT", 10, -8)
	card.title:SetWidth(280)
	card.close = FlatButton(card, "x", 20, function() card:Hide() end)
	card.close:SetHeight(18)
	card.close:SetPoint("TOPRIGHT", -6, -6)
	card.body = Text(card, 12, "LEFT", { 0.9, 0.88, 0.82 })
	card.body:SetPoint("TOPLEFT", 10, -30)
	card.body:SetWidth(310)
	card.body:SetWordWrap(true)
	card.body:SetJustifyV("TOP")
	card.body:SetHeight(64)
	card.body:SetSpacing(3)
	card.viewBtn = FlatButton(card, "View shared matches", 156, function()
		if not card.playerName then return end
		local short = card.playerName:match("^([^-]+)") or card.playerName
		card:Hide()
		p:Hide()
		filters = { period = "all", search = short }
		if win and win.search then win.search:SetText(short) end
		view.tab = "matches"
		view.offset = 0
		Refresh()
	end)
	card.viewBtn:SetHeight(20)
	card.viewBtn:SetPoint("BOTTOMLEFT", 10, 8)
	card:Hide()
	p.playerCard = card

	p.rows = {}
	for i = 1, 24 do -- 15v15 fits; 40-player battlegrounds show the top 24
		local r = CreateFrame("Button", nil, p)
		r:SetSize(WIN_W - 40, 18)
		r:EnableMouse(true)
		r.bg = Flat(r, 1, 1, 1, i % 2 == 0 and 0.03 or 0)
		r.hl = r:CreateTexture(nil, "BORDER")
		r.hl:SetAllPoints()
		r.hl:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 0.35)
		r.hl:Hide()
		r.dmgBar = r:CreateTexture(nil, "BORDER")
		r.dmgBar:SetHeight(14)
		r.dmgBar:Hide()
		r.healBar = r:CreateTexture(nil, "BORDER")
		r.healBar:SetHeight(14)
		r.healBar:Hide()
		r:SetScript("OnEnter", function(self)
			self.hl:Show()
			if not self.tipData then return end
			local td = self.tipData
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(td.title, 1, 1, 1)
			for _, ln in ipairs(td.lines) do GameTooltip:AddLine(ln, 0.9, 0.88, 0.82) end
			if self.playerName and not self.isMe then
				GameTooltip:AddLine("Click for head-to-head history with/against this player", ACCENT[1], ACCENT[2], ACCENT[3])
			end
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
		r:SetScript("OnClick", function(self)
			if not self.playerName or self.isMe then return end
			H.ShowPlayerCard(self, self.playerName, self.classFile, self.specId)
		end)
		r.cells = {}
		p.rows[i] = r
	end
	p.teamTotals = { CreateTeamTotalRow(p), CreateTeamTotalRow(p) }

	-- Post-run personal spell recap panel (top Damage & Healing abilities from C_DamageMeter)
	local rp = CreateFrame("Frame", nil, p)
	rp:SetPoint("BOTTOMLEFT", 0, 0)
	rp:SetPoint("BOTTOMRIGHT", 0, 0)
	rp:SetHeight(114)
	Flat(rp, 0.08, 0.07, 0.05, 0.96)
	SUI.CreateBackdrop(rp, 0)
	local colW = math.floor((WIN_W - 52) / 2)
	local function makeRecapCol(xOff, titleText, barR, barG, barB)
		local hdr = Text(rp, 11, "LEFT", ACCENT)
		hdr:SetPoint("TOPLEFT", xOff, -6)
		hdr:SetText(titleText)
		local rows = {}
		for i = 1, 5 do
			local row = CreateFrame("Frame", nil, rp)
			row:SetSize(colW - 6, 17)
			row:SetPoint("TOPLEFT", xOff, -22 - (i - 1) * 18)
			row.bar = row:CreateTexture(nil, "BORDER")
			row.bar:SetPoint("TOPLEFT", 0, -1)
			row.bar:SetPoint("BOTTOMLEFT", 0, 1)
			row.bar:SetColorTexture(barR, barG, barB, 0.28)
			row.name = Text(row, 11, "LEFT", BRAND.cream)
			row.name:SetPoint("LEFT", 4, 0)
			row.name:SetWidth(colW - 118)
			row.val = Text(row, 11, "RIGHT", { 0.88, 0.86, 0.80 })
			row.val:SetPoint("RIGHT", -4, 0)
			row.val:SetWidth(106)
			row:Hide()
			rows[i] = row
		end
		return hdr, rows
	end
	rp.dmgHdr, rp.dmgRows = makeRecapCol(8, "My Top Damage Abilities", 0.88, 0.56, 0.22)
	rp.healHdr, rp.healRows = makeRecapCol(colW + 18, "My Top Healing Abilities", 0.25, 0.78, 0.42)
	rp.colW = colW - 6
	rp:Hide()
	p.recapPanel = rp
	return p
end

function H.ShowPlayerCard(anchor, playerName, classFile, specId)
	local p = win and win.detail
	local card = p and p.playerCard
	if not (card and playerName) then return end
	local m = CurrentMode()
	local h2h = D.PlayerHeadToHead(ModeSummaries(), playerName)
	if not h2h then return end
	card.playerName = playerName
	local specTag = specId and specId > 0 and ("  |cffaaaaaa" .. SpecName(specId) .. "|r") or ""
	card.title:SetText(ClassColored(playerName, classFile) .. specTag)
	local wStr = h2h.withG > 0 and string.format("%d-%d (%s)", h2h.withW, h2h.withL, Pct(h2h.winRateWith)) or "none"
	local aStr = h2h.againstG > 0 and string.format("%d-%d (%s)", h2h.againstW, h2h.againstL, Pct(h2h.winRateAgainst)) or "none"
	local lastStr = h2h.lastT and date("%b %d, %H:%M", h2h.lastT) or "-"
	if m == "mplus" then
		card.body:SetText(string.format(
			"Timed together: |cff55ff55%s|r\nShared Mythic+ runs: %d   ·   Last run: %s",
			wStr, h2h.matches, lastStr))
		card.viewBtn.text:SetText("View shared runs")
	elseif m == "raid" then
		card.body:SetText(string.format(
			"Kills / wipes together: |cff55ff55%s|r\nShared raid pulls: %d   ·   Last pull: %s",
			wStr, h2h.matches, lastStr))
		card.viewBtn.text:SetText("View shared pulls")
	elseif m == "delves" then
		card.body:SetText(string.format(
			"Clears / kills together: |cff55ff55%s|r\nShared delves: %d   ·   Last run: %s",
			wStr, h2h.matches, lastStr))
		card.viewBtn.text:SetText("View shared delves")
	else
		card.body:SetText(string.format(
			"With on your team: |cff55ff55%s|r\nAgainst you: |cffff8888%s|r\nShared matches: %d   ·   Last met: %s",
			wStr, aStr, h2h.matches, lastStr))
		card.viewBtn.text:SetText("View shared matches")
	end
	card:ClearAllPoints()
	card:SetPoint("CENTER", p, "CENTER", 0, 20)
	card:Show()
end

-- What a detail column sorts by. Stat columns (flag captures and so on) are keyed "s<id>" because
-- which ones show differs per match.
local DETAIL_SORT = {
	function(pl) return tostring(pl.name or ""):lower() end,
	function(pl) return tostring(SpecName(pl.spec) or ""):lower() end,
	function(pl) return pl.dmg or 0 end,
	function(pl) return pl.heal or 0 end,
	function(pl) return pl.kb or 0 end,
	function(pl) return pl.deaths or 0 end,
	function(pl) return pl._dps or 0 end,
	function(pl) return pl.int or 0 end,
	function(pl) return pl.disp or 0 end,
	function(pl) return pl.rating or 0 end,
	function(pl) return pl.rchg or 0 end,
	function(pl) return pl.mmr or 0 end,
	function(pl) return pl._hps or 0 end,
	function(pl) return pl.dtak or 0 end,
}

function H.DetailHeader(ci) return win and win.detail.statHeaders[ci] end
function H.DetailRoundButton(i) return win and win.detail.roundButtons[i] end

-- Sorts by the clicked column; when teamOf is given, teams stay separated and each team sorts
-- within itself. Ties keep the previous order.
function H.SortDetail(list, key, desc, teamOf)
	local value = DETAIL_SORT[key]
	local statID = type(key) == "string" and tonumber(key:match("^s(%d+)$"))
	for i, pl in ipairs(list) do
		pl._at = i
		pl._team = teamOf and teamOf(pl) or 0
		if statID then
			pl._sort = tonumber(SUI.MatchRecorder.Codec.ParseStats(pl.stats)[statID]) or 0
		else
			pl._sort = value(pl)
		end
	end
	table.sort(list, function(a, b)
		if a._team ~= b._team then return a._team < b._team end
		if a._sort ~= b._sort then
			if desc then return a._sort > b._sort end
			return a._sort < b._sort
		end
		return a._at < b._at
	end)
end

function H.ShowDetail(summary, returnTab)
	local m = D.Get(summary.i)
	if not m then return end
	local p = win.detail
	if p.summary ~= summary then view.detailRound = nil end
	p.summary, p.match = summary, m
	if p.playerCard then p.playerCard:Hide() end
	if returnTab ~= nil then p.returnTab = returnTab elseif not p:IsShown() then p.returnTab = view.tab end
	win.matches:Hide()
	if win.stats then win.stats:Hide() end
	if win.charts then win.charts:Hide() end
	p:Show()

	-- Prev / Next within the current filtered list
	p.navPrev, p.navNext = nil, nil
	for idx, s in ipairs(filtered) do
		if s.i == summary.i then
			p.navPrev = filtered[idx - 1]
			p.navNext = filtered[idx + 1]
			break
		end
	end
	p.prevBtn:SetAlpha(p.navPrev and 1 or 0.35)
	p.nextBtn:SetAlpha(p.navNext and 1 or 0.35)
	local starred = D.IsStarred(summary)
	p.starBtn:SetSelected(starred)
	p.starBtn.text:SetText(starred and "Starred" or "Star")
	p.loadingNote = true
	p.noteBox:SetText(D.GetNote(summary) or "")
	p.loadingNote = nil

	local mode = summary.mode or D.ModeOf(m.bracket)
	local pve = mode == "mplus" or mode == "raid" or mode == "delves"
	if mode == "mplus" then
		p.title:SetText(string.format("%s  ·  %s  ·  %s", m.keyLevel and ("+" .. m.keyLevel) or "Mythic+", D.NormalizeMap(m.map) or "?", date("%a %b %d, %H:%M", m.t)))
	elseif mode == "raid" then
		p.title:SetText(string.format("%s  ·  %s (%s)  ·  %s", BRACKET_LABEL[m.bracket] or "Raid", m.boss or "Boss", D.NormalizeMap(m.map) or "?", date("%a %b %d, %H:%M", m.t)))
	elseif mode == "delves" then
		if m.bracket == "delve-q" or m.bracket == "delve-qq" then
			p.title:SetText(string.format("%s  ·  %s  ·  %s", BRACKET_LABEL[m.bracket] or "? Boss", m.boss or m.map or "Nemesis Boss", date("%a %b %d, %H:%M", m.t)))
		else
			p.title:SetText(string.format("%s  ·  %s  ·  %s", m.keyLevel and ("Tier " .. m.keyLevel) or "Delve", D.NormalizeMap(m.map) or "?", date("%a %b %d, %H:%M", m.t)))
		end
	else
		p.title:SetText(string.format("%s  ·  %s  ·  %s", BRACKET_LABEL[m.bracket] or m.bracket, D.NormalizeMap(m.map) or "?", date("%a %b %d, %H:%M", m.t)))
	end
	local parts = { ResultText(summary) }
	if mode == "mplus" then
		parts[#parts + 1] = "Time " .. Clock(m.dur) .. (m.par and (" / " .. Clock(m.par)) or "")
		if m.rating and m.ratingAfter and m.ratingAfter ~= m.rating then
			parts[#parts + 1] = string.format("Score %d > %d (%s)", m.rating, m.ratingAfter, Signed(m.ratingAfter - m.rating))
		elseif m.ratingAfter then
			parts[#parts + 1] = "Score " .. m.ratingAfter
		end
		if m.pveDeaths ~= nil then parts[#parts + 1] = "Party deaths: " .. m.pveDeaths end
		if m.affixes and m.affixes ~= "" then
			local anames = {}
			for id in tostring(m.affixes):gmatch("%d+") do
				local ok, name = pcall(function()
					return C_ChallengeMode and C_ChallengeMode.GetAffixInfo and C_ChallengeMode.GetAffixInfo(tonumber(id))
				end)
				if ok and name and name ~= "" then anames[#anames + 1] = name end
			end
			if #anames > 0 then parts[#parts + 1] = table.concat(anames, ", ") end
		end
	elseif mode == "raid" then
		parts[#parts + 1] = "Length " .. Clock(m.dur)
		parts[#parts + 1] = "Raid size: " .. #(m.players or {})
		if m.pveDeaths ~= nil then parts[#parts + 1] = "Raid deaths: " .. m.pveDeaths end
	elseif mode == "delves" then
		parts[#parts + 1] = "Length " .. Clock(m.dur)
		if m.bracket == "delve-q" or m.bracket == "delve-qq" then
			local attIdx, attTot = D.DelveAttemptInfo(ModeSummaries(), summary)
			if attIdx and attTot then
				parts[#parts + 1] = string.format("Attempt #%d of %d", attIdx, attTot)
			end
			if m.map and m.map ~= "" and m.map ~= m.boss then parts[#parts + 1] = m.map end
		elseif m.boss and m.boss ~= "" then
			parts[#parts + 1] = "Boss: " .. m.boss
		end
		if m.pveDeaths ~= nil then parts[#parts + 1] = "Deaths: " .. m.pveDeaths end
	else
		parts[#parts + 1] = "Length " .. Clock(m.dur)
		if m.rating and m.ratingAfter then parts[#parts + 1] = string.format("Rating %d > %d (%s)", m.rating, m.ratingAfter, Signed(m.ratingAfter - m.rating)) end
		if m.scoreA and m.scoreH then
			parts[#parts + 1] = string.format("Final score |cff4a9eff Alliance %d|r - |cffe0443a%d Horde|r", m.scoreA, m.scoreH)
		end
		if m.mmr and m.mmr ~= 0 then parts[#parts + 1] = "MMR " .. m.mmr .. ((m.mmrAfter and m.mmrAfter ~= 0) and (" > " .. m.mmrAfter) or "")
		elseif m.mmr == 0 then parts[#parts + 1] = "MMR N/A" end
		if m.teamMMR or m.enemyMMR then parts[#parts + 1] = string.format("Team MMR %s vs %s", MMRText(m.teamMMR), MMRText(m.enemyMMR)) end
	end
	p.line1:SetText(table.concat(parts, "    "))
	local NR = "|cff888888not recorded|r"
	local build = { SpecIcon(m.spec, 16) .. " " .. SpecName(m.spec) }
	build[#build + 1] = "Hero: " .. (m.hero and HeroName(m.hero) or NR)
	if not pve then
		if not (m.pvpTalents and m.pvpTalents ~= "") then build[#build + 1] = "PvP talents: " .. NR end
		if m.pvpTalents and m.pvpTalents ~= "" then
			local names = {}
			for id in m.pvpTalents:gmatch("%d+") do
				local ok, _, name = pcall(GetPvpTalentInfoByID, tonumber(id))
				names[#names + 1] = (ok and name) or id
			end
			build[#build + 1] = "PvP talents: " .. table.concat(names, ", ")
		end
		if m.queue then build[#build + 1] = "Queue " .. Clock(m.queue) end
	end
	build[#build + 1] = m.char or ""
	p.line2:SetText(table.concat(build, "    "))

	-- Solo Shuffle rounds: clickable All + R1..R6 tabs showing each round's 3v3 teams and stats
	local rounds = SUI.MatchRecorder.Codec.ParseRounds(m.srounds, m.rstats, m.players, m.me)
	local hasRounds = #rounds > 0
	if view.detailRound and not rounds[view.detailRound] then view.detailRound = nil end
	local activeRound = view.detailRound and rounds[view.detailRound] or nil

	for _, b in ipairs(p.roundButtons) do b:Hide() end
	if hasRounds then
		local rx = 0
		for bi = 0, #rounds do
			local btn = p.roundButtons[bi + 1]
			if not btn then
				btn = FlatButton(p, "", 62, function(self)
					view.detailRound = self.roundIndex
					H.ShowDetail(p.summary, p.returnTab)
				end)
				btn:SetHeight(20)
				p.roundButtons[bi + 1] = btn
			end
			btn.roundIndex = bi == 0 and nil or bi
			local bw
			if bi == 0 then
				bw = 54
				btn.text:SetText("All")
			else
				local r = rounds[bi]
				local mark = r.won == true and "|cff55ff55W|r" or r.won == false and "|cffff5555L|r" or "?"
				bw = 62
				btn.text:SetText(string.format("R%d %s", bi, mark))
			end
			btn:SetWidth(bw)
			btn:ClearAllPoints()
			btn:SetPoint("TOPLEFT", rx, -88)
			btn:SetSelected(view.detailRound == btn.roundIndex)
			btn:Show()
			rx = rx + bw + 4
		end
	end

	p.line3:ClearAllPoints()
	p.line3:SetPoint("TOPLEFT", 0, hasRounds and -112 or -88)
	local extra = {}
	if activeRound then
		local res = activeRound.won == true and "|cff55ff55Win|r" or activeRound.won == false and "|cffff5555Loss|r" or "Round"
		extra[#extra + 1] = string.format("Round %d: %s", activeRound.n, res)
		if activeRound.dur then extra[#extra + 1] = "Length " .. Clock(activeRound.dur) end
		local fdp = activeRound.firstDeath and m.players[activeRound.firstDeath]
		if fdp and fdp.name then extra[#extra + 1] = "First death: " .. fdp.name:match("^([^-]+)") end
		if not activeRound.hasStats then
			extra[#extra + 1] = "|cff888888Per-round damage/healing wasn't recorded for this match|r"
		end
	elseif hasRounds then
		extra[#extra + 1] = string.format("%d rounds  ·  Select a round above for 3v3 teams and stats", #rounds)
	end
	if m.src == "RT" then extra[#extra + 1] = "|cff888888Imported from Rated Tracker|r" end
	p.line3:SetText(table.concat(extra, "    "))
	p.loadout:SetShown(m.loadout ~= nil)
	p.copySummary:ClearAllPoints()
	if m.loadout then
		p.copySummary:SetPoint("RIGHT", p.loadout, "LEFT", -4, 0)
	else
		p.copySummary:SetPoint("TOPRIGHT", 0, 0)
	end

	-- map stat columns (flag caps, bases...) in the order the game gave them (full PvP match view only)
	local statIDs, seen = {}, {}
	if not activeRound and not pve then
		for _, pl in ipairs(m.players) do
			for id in tostring(pl.stats or ""):gmatch("(%d+):") do
				id = tonumber(id)
				if not seen[id] then seen[id] = true; statIDs[#statIDs + 1] = id end
			end
		end
	end
	local names = D.Archive().statNames
	local cols = {}
	if pve then
		for _, c in ipairs(PVE_DETAIL_COLS) do cols[#cols + 1] = c end
	else
		for i, c in ipairs(DETAIL_COLS) do cols[#cols + 1] = { c[1], c[2], key = i } end
		for i = 1, math.min(4, #statIDs) do
			cols[#cols + 1] = { names[statIDs[i]] or ("Stat " .. statIDs[i]), 62, stat = statIDs[i], key = "s" .. statIDs[i] }
		end
	end
	local sortKey
	for _, col in ipairs(cols) do
		if col.key == view.detailSort then sortKey = col.key end
	end

	-- header
	local headerY = hasRounds and -130 or -106
	for _, h in ipairs(p.statHeaders) do h:Hide() end
	local x = 6
	local colX = {}
	for ci, col in ipairs(cols) do
		colX[ci] = x
		local h = p.statHeaders[ci]
		if not h then
			h = CreateFrame("Button", nil, p)
			h.text = Text(h, 11, "LEFT", ACCENT)
			h.text:SetPoint("LEFT")
			h:SetScript("OnClick", function(self)
				if view.detailSort == self.key then
					view.detailDesc = not view.detailDesc
				else
					view.detailSort, view.detailDesc = self.key, self.key ~= 1 and self.key ~= 2
				end
				H.ShowDetail(p.summary, p.returnTab)
			end)
			p.statHeaders[ci] = h
		end
		h.key = col.key
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", x, headerY)
		h:SetSize(col[2] - 4, 16)
		h.text:SetWidth(col[2] - 4)
		local active = sortKey == col.key
		h.text:SetText(col[1] .. (active and (view.detailDesc and " v" or " ^") or ""))
		local tint = active and BRAND.cream or ACCENT
		h.text:SetTextColor(tint[1], tint[2], tint[3])
		h:Show()
		x = x + col[2]
	end

	-- players: my team first, then enemy team; teams stay separated when sorting
	local me = m.players[m.me or 0]
	local durSec = (activeRound and activeRound.dur and activeRound.dur > 0) and activeRound.dur
		or (m.dur and m.dur > 0 and m.dur) or nil
	local list = {}
	if activeRound then
		for i, pl in ipairs(m.players) do
			local st = activeRound.stats[i]
			local dmg = (st and st.dmg ~= nil) and st.dmg or (activeRound.hasStats and 0 or nil)
			local heal = (st and st.heal ~= nil) and st.heal or (activeRound.hasStats and 0 or nil)
			list[#list + 1] = {
				_i = i, _side = st and st.side or nil,
				name = pl.name, class = pl.class, spec = pl.spec, race = pl.race, role = pl.role,
				rating = pl.rating, rchg = pl.rchg, mmr = pl.mmr,
				dmg = dmg, heal = heal, _dps = (dmg and durSec) and (dmg / durSec) or nil,
				_hps = (heal and durSec) and (heal / durSec) or nil,
				kb = st and st.kb or nil,
				deaths = (st and st.deaths ~= nil) and st.deaths or (activeRound.firstDeath == i and 1 or (activeRound.hasStats and 0 or nil)),
			}
		end
	else
		for i, pl in ipairs(m.players) do
			pl._i = i
			if pve and (not pl.spec or pl.spec == 0) and D.UniqueSpecForClassRole then
				pl.spec = D.UniqueSpecForClassRole(pl.class, pl.role) or pl.spec
			end
			pl._dps = (pl.dmg and durSec) and (pl.dmg / durSec) or nil
			pl._hps = (pl.heal and durSec) and (pl.heal / durSec) or nil
			list[#list + 1] = pl
		end
	end
	local shuffle = m.bracket == "shuffle" or m.bracket == "shuffle-u"
	local lobby = (shuffle and not activeRound) and D.ShuffleLobby(m) or nil
	local teamOf
	if activeRound then
		local hasSides = false
		for _, pl in ipairs(list) do if pl._side ~= nil then hasSides = true break end end
		if hasSides then teamOf = function(pl) return pl._side == 0 and 0 or 1 end end
	elseif not shuffle and not pve and me then
		teamOf = function(pl) return pl.team == me.team and 0 or 1 end
	end
	table.sort(list, function(a, b)
		local ta = teamOf and teamOf(a) or 0
		local tb = teamOf and teamOf(b) or 0
		if ta ~= tb then return ta < tb end
		return (a.dmg or 0) + (a.heal or 0) > (b.dmg or 0) + (b.heal or 0)
	end)
	if sortKey then H.SortDetail(list, sortKey, view.detailDesc, teamOf) end

	-- max dmg/heal for proportional bar visuals + team totals for % shares and summary rows
	local maxDmg, maxHeal = 1, 1
	local totals = { [0] = { n = 0, dmg = 0, heal = 0, dtak = 0, kb = 0, deaths = 0, int = 0, disp = 0, anyInt = false, anyDisp = false, anyDtak = false },
		[1] = { n = 0, dmg = 0, heal = 0, dtak = 0, kb = 0, deaths = 0, int = 0, disp = 0, anyInt = false, anyDisp = false, anyDtak = false } }
	for _, pl in ipairs(list) do
		if pl.dmg and pl.dmg > maxDmg then maxDmg = pl.dmg end
		if pl.heal and pl.heal > maxHeal then maxHeal = pl.heal end
		local t = totals[teamOf and teamOf(pl) or 0]
		t.n = t.n + 1
		t.dmg = t.dmg + (pl.dmg or 0)
		t.heal = t.heal + (pl.heal or 0)
		if pl.dtak then t.dtak = t.dtak + pl.dtak; t.anyDtak = true end
		t.kb = t.kb + (pl.kb or 0)
		t.deaths = t.deaths + (pl.deaths or 0)
		if pl.int then t.int = t.int + pl.int; t.anyInt = true end
		if pl.disp then t.disp = t.disp + pl.disp; t.anyDisp = true end
	end

	local function PaintTotalRow(tr, label, t, yPos, isEnemy)
		if not (tr and t and t.n > 0) then if tr then tr:Hide() end return yPos end
		tr.bg:SetColorTexture(isEnemy and 0.9 or ACCENT[1], isEnemy and 0.25 or ACCENT[2], isEnemy and 0.25 or ACCENT[3], 0.12)
		tr:ClearAllPoints()
		tr:SetPoint("TOPLEFT", 0, yPos)
		local vals
		if pve then
			vals = {
				"|cff" .. SUI.ACCENT_HEX .. label .. "|r",
				t.n .. " players",
				Short(t.dmg), Short(t.heal),
				durSec and Short(math.floor(t.dmg / durSec)) or "",
				durSec and Short(math.floor(t.heal / durSec)) or "",
				t.anyDtak and Short(t.dtak) or "",
				t.deaths, t.anyInt and t.int or "", t.anyDisp and t.disp or "",
			}
		else
			vals = {
				"|cff" .. (isEnemy and "ff8888" or SUI.ACCENT_HEX) .. label .. "|r",
				t.n .. " players",
				(activeRound and not activeRound.hasStats) and "" or Short(t.dmg),
				(activeRound and not activeRound.hasStats) and "" or Short(t.heal),
				t.kb, t.deaths,
				(durSec and not (activeRound and not activeRound.hasStats)) and Short(math.floor(t.dmg / durSec)) or "",
				t.anyInt and t.int or "", t.anyDisp and t.disp or "",
				"", "", "",
			}
		end
		for ci, col in ipairs(cols) do
			local fs = tr.cells[ci] or Text(tr, 11, "LEFT", BRAND.cream)
			tr.cells[ci] = fs
			fs:ClearAllPoints()
			fs:SetPoint("LEFT", colX[ci], 0)
			fs:SetWidth(col[2] - 4)
			fs:SetText(tostring(vals[ci] or ""))
			fs:Show()
		end
		for ci = #cols + 1, #tr.cells do tr.cells[ci]:Hide() end
		tr:Show()
		return yPos - 20
	end

	for _, tr in ipairs(p.teamTotals) do tr:Hide() end
	local recap = D.GetRecap(m)
	local hasRecap = recap and ((recap.d and #recap.d > 0) or (recap.h and #recap.h > 0))
	-- On tall scoreboards (e.g. 16-player Blitz or 20-player Raid), keep all player rows visible
	-- and show a Top Abilities toggle button instead of cutting off the bottom rows.
	local tallScoreboard = #list > 12
	local inlineRecap = hasRecap and not tallScoreboard
	local bottomLimit = inlineRecap and -434 or -550
	p.recapOverlayOn = false
	if p.recapBtn then
		p.recapBtn:SetShown(hasRecap and tallScoreboard)
		p.recapBtn:SetSelected(false)
	end
	local y = hasRounds and -148 or -124
	local lastTeam
	local showTotals = (teamOf ~= nil and #list <= 18) or (pve and #list > 0 and #list <= 22)
	for ri, r in ipairs(p.rows) do
		local pl = list[ri]
		local team = pl and (teamOf and teamOf(pl) or 0) or nil
		local switched = pl and (lastTeam ~= nil and team ~= lastTeam) or false
		local needH = 18 + (switched and ((showTotals and 20 or 0) + 6) or 0)
		if pl and (y - needH) >= bottomLimit then
			if switched then
				if showTotals then y = PaintTotalRow(p.teamTotals[1], "My Team Total", totals[0], y, false) end
				y = y - 6
			end
			local enemy = teamOf ~= nil and team == 1
			r.bg:SetColorTexture(1, enemy and 0.2 or 1, enemy and 0.2 or 1, enemy and (ri % 2 == 0 and 0.09 or 0.05) or (ri % 2 == 0 and 0.03 or 0))
			lastTeam = team
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, y)
			y = y - 18
			local info = SpecInfo(pl.spec)
			local classFile = info and info.class
			if not classFile and pl.class then local _, file = GetClassInfo(pl.class); classFile = file end
			local rc = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
			local role = RoleOfPlayer(pl)
			local nameText = RoleIcon(role, 12) .. ClassColored(pl.name or "?", classFile)
			if pl._i == m.me then nameText = "|cff" .. SUI.ACCENT_HEX .. ">|r " .. nameText end
			if activeRound and activeRound.firstDeath == pl._i then nameText = nameText .. " |cffff5555(1st)|r" end
			local lob = lobby and lobby[pl._i]
			if lob and (lob.w + lob.l) > 0 then
				local lcol = lob.w > lob.l and "55ff55" or (lob.w == lob.l and "cccc66" or "ff6666")
				nameText = nameText .. string.format(" |cff%s(%d-%d)|r", lcol, lob.w, lob.l)
			end
			r.playerName, r.classFile, r.specId, r.isMe = pl.name, classFile, pl.spec, (pl._i == m.me)
			local parsed = SUI.MatchRecorder.Codec.ParseStats(pl.stats)
			local noRoundStats = activeRound and not activeRound.hasStats
			local dmgText = noRoundStats and "|cff777777-|r" or Short(pl.dmg)
			local healText = noRoundStats and "|cff777777-|r" or Short(pl.heal)
			local dpsText = (noRoundStats or not pl._dps) and "" or Short(math.floor(pl._dps))
			local hpsText = (noRoundStats or not pl._hps) and "" or Short(math.floor(pl._hps))
			local kbText = pl.kb ~= nil and pl.kb or (noRoundStats and "|cff777777-|r" or "")
			local deathText = pl.deaths ~= nil and pl.deaths or (noRoundStats and "|cff777777-|r" or "")
			local specCell = SpecOrClassCell(pl.spec, pl.class, 14)
			local values
			if pve then
				values = { nameText, specCell, dmgText, healText,
					dpsText, hpsText, pl.dtak and Short(pl.dtak) or "", deathText, pl.int or "", pl.disp or "" }
			else
				values = { nameText, specCell, dmgText, healText, kbText, deathText,
					dpsText, pl.int or "", pl.disp or "",
					(pl.rating and pl.rating > 0) and pl.rating or "", (pl.rchg and pl.rchg ~= 0) and Signed(pl.rchg) or "", (pl.mmr == 0) and "N/A" or pl.mmr or "" }
				for ci = #DETAIL_COLS + 1, #cols do values[ci] = parsed[cols[ci].stat] or "" end
			end

			-- proportional class-colored bars behind Damage & Healing cells
			local dmgColW = (cols[3] and cols[3][2] or 68) - 8
			local healColW = (cols[4] and cols[4][2] or 68) - 8
			if not noRoundStats and pl.dmg and pl.dmg > 0 and colX[3] then
				r.dmgBar:ClearAllPoints()
				r.dmgBar:SetPoint("LEFT", r, "LEFT", colX[3] - 2, 0)
				r.dmgBar:SetWidth(math.max(2, dmgColW * (pl.dmg / maxDmg)))
				r.dmgBar:SetColorTexture(rc and rc.r or 0.75, rc and rc.g or 0.65, rc and rc.b or 0.35, 0.32)
				r.dmgBar:Show()
			else
				r.dmgBar:Hide()
			end
			if not noRoundStats and pl.heal and pl.heal > 0 and colX[4] then
				r.healBar:ClearAllPoints()
				r.healBar:SetPoint("LEFT", r, "LEFT", colX[4] - 2, 0)
				r.healBar:SetWidth(math.max(2, healColW * (pl.heal / maxHeal)))
				r.healBar:SetColorTexture(0.25, 0.75, 0.38, 0.32)
				r.healBar:Show()
			else
				r.healBar:Hide()
			end

			-- rich player hover tooltip (DPS, HPS, % of team/group, damage taken, race, role, interrupts, dispels)
			local tTot = totals[team]
			local shareWord = pve and "of group" or "of team"
			local tipLines = { SpecOrClassName(pl.spec, pl.class) .. (role and ("  ·  " .. role:sub(1, 1) .. role:sub(2):lower()) or "") .. (pl.race and ("  ·  " .. pl.race) or "") }
			if not noRoundStats then
				local dPct = (tTot.dmg > 0 and pl.dmg) and string.format(" (%.0f%% %s)", pl.dmg / tTot.dmg * 100, shareWord) or ""
				local hPct = (tTot.heal > 0 and pl.heal) and string.format(" (%.0f%% %s)", pl.heal / tTot.heal * 100, shareWord) or ""
				tipLines[#tipLines + 1] = "Damage: " .. Short(pl.dmg or 0) .. (pl._dps and ("  (" .. Short(math.floor(pl._dps)) .. "/s)") or "") .. dPct
				tipLines[#tipLines + 1] = "Healing: " .. Short(pl.heal or 0) .. (pl._hps and ("  (" .. Short(math.floor(pl._hps)) .. "/s)") or "") .. hPct
				if pl.dtak and pl.dtak > 0 then tipLines[#tipLines + 1] = "Damage taken: " .. Short(pl.dtak) end
				if pl.int or pl.disp then
					tipLines[#tipLines + 1] = string.format("Interrupts: %d    Dispels: %d", pl.int or 0, pl.disp or 0)
				end
			end
			if lob and (lob.w + lob.l) > 0 then
				local extraL = (pl._i ~= m.me)
					and string.format("   ·   With you: %d-%d   ·   Against you: %d-%d", lob.withW, lob.withL, lob.vsW, lob.vsL)
					or ""
				tipLines[#tipLines + 1] = string.format("Lobby score: %d-%d%s", lob.w, lob.l, extraL)
			end
			r.tipData = { title = ClassColored(pl.name or "?", classFile), lines = tipLines }

			for ci, col in ipairs(cols) do
				local fs = r.cells[ci] or Text(r, 11, "LEFT")
				r.cells[ci] = fs
				fs:ClearAllPoints()
				fs:SetPoint("LEFT", colX[ci], 0)
				fs:SetWidth(col[2] - 4)
				fs:SetText(tostring(values[ci] or ""))
				fs:Show()
			end
			for ci = #cols + 1, #r.cells do r.cells[ci]:Hide() end
			r:Show()
		else
			r:Hide()
		end
	end
	if showTotals and pve and (y - 20) >= bottomLimit then
		local totLabel = mode == "mplus" and "Party Total" or (mode == "delves" and "Delve Total" or "Raid Total")
		PaintTotalRow(p.teamTotals[1], totLabel, totals[0], y, false)
	elseif showTotals and lastTeam == 1 and (y - 20) >= bottomLimit then
		PaintTotalRow(p.teamTotals[2], "Enemy Team Total", totals[1], y, true)
	elseif showTotals and lastTeam == 0 and (y - 20) >= bottomLimit then
		PaintTotalRow(p.teamTotals[1], "My Team Total", totals[0], y, false)
	end

	-- Post-run personal spell breakdown (Damage & Healing top abilities)
	local rp = p.recapPanel
	if rp then
		if hasRecap then
			local function spellIconPrefix(id)
				if id and C_Spell and C_Spell.GetSpellTexture then
					local ok, tex = pcall(C_Spell.GetSpellTexture, id)
					if ok and tex then return string.format("|T%s:13:13:0:0:64:64:5:59:5:59|t ", tostring(tex)) end
				end
				return ""
			end
			local function paintCol(hdr, rows, arr, emptyTitle, fullTitle)
				local maxAmt = (arr and arr[1] and arr[1].a) or 0
				hdr:SetText((arr and #arr > 0) and fullTitle or emptyTitle)
				for i, row in ipairs(rows) do
					local sp = arr and arr[i]
					if sp and maxAmt > 0 then
						row.name:SetText(spellIconPrefix(sp.id) .. tostring(sp.n or ("Spell " .. tostring(sp.id))))
						row.val:SetText(string.format("%s  |cffaaaaaa(%.1f%%)|r", Short(sp.a), sp.p or 0))
						row.bar:SetWidth(math.max(2, rp.colW * (sp.a / maxAmt)))
						row:Show()
					else
						row:Hide()
					end
				end
			end
			paintCol(rp.dmgHdr, rp.dmgRows, recap.d, "My Top Damage Abilities  |cff777777(none)|r", "My Top Damage Abilities")
			paintCol(rp.healHdr, rp.healRows, recap.h, "My Top Healing Abilities  |cff777777(none)|r", "My Top Healing Abilities")
			rp:SetFrameLevel(p:GetFrameLevel() + (tallScoreboard and 18 or 6))
			rp:SetShown(inlineRecap)
		else
			rp:Hide()
		end
	end
end

---------------------------------------------------------------------------
-- Stats tab (PvP, Mythic+, Raid)
---------------------------------------------------------------------------
local GROUP_ITEMS_BY_MODE = {
	pvp = {
		{ "map", "Map" }, { "comp", "Enemy comp" }, { "enemySpec", "Enemy spec" }, { "enemyClass", "Enemy class" }, { "allyComp", "My team comp" },
		{ "teammate", "Teammate" }, { "opponent", "Opponent" }, { "faction", "Faction (battlegrounds)" }, { "mapFaction", "Map + faction (battlegrounds)" }, { "mySpec", "My spec" }, { "hero", "My hero talents" }, { "mmrBand", "MMR range (enemy)" },
		{ "length", "Match length" }, { "hour", "Time of day" }, { "weekday", "Day of week" },
		{ "bracket", "Bracket" }, { "char", "Character" }, { "season", "Season" },
	},
	mplus = {
		{ "map", "Dungeon" }, { "keyLevel", "Key level" }, { "affix", "Affix" }, { "upgrade", "Key upgrade" }, { "teammate", "Party member" },
		{ "allyComp", "Party comp" }, { "mySpec", "My spec" }, { "hero", "My hero talents" },
		{ "length", "Run length" }, { "hour", "Time of day" }, { "weekday", "Day of week" },
		{ "char", "Character" }, { "season", "Season" },
	},
	raid = {
		{ "boss", "Boss" }, { "map", "Raid" }, { "bracket", "Difficulty" }, { "teammate", "Raid member" },
		{ "mySpec", "My spec" }, { "hero", "My hero talents" },
		{ "length", "Pull length" }, { "hour", "Time of day" }, { "weekday", "Day of week" },
		{ "char", "Character" }, { "season", "Season" },
	},
	delves = {
		{ "boss", "Nemesis / Boss" }, { "map", "Delve" }, { "bracket", "Difficulty / Type" }, { "keyLevel", "Tier" },
		{ "mySpec", "My spec" }, { "hero", "My hero talents" },
		{ "length", "Run length" }, { "hour", "Time of day" }, { "weekday", "Day of week" },
		{ "char", "Character" }, { "season", "Season" },
	},
}
local GROUP_HEADER = {
	map = "Map", comp = "Against (comp)", enemySpec = "Against (spec)", enemyClass = "Against (class)", allyComp = "My team comp",
	teammate = "With", opponent = "Against", faction = "Faction", mapFaction = "Map + faction",
	mySpec = "My spec", hero = "Hero talent (spec)", mmrBand = "MMR range",
	length = "Match length", hour = "Time of day", weekday = "Day of week",
	bracket = "Bracket", char = "Character", season = "Season",
	boss = "Boss", keyLevel = "Key level", upgrade = "Upgrade", affix = "Affix",
}
local ORDERED_GROUP = { weekday = true, hour = true, length = true, mmrBand = true, season = true, keyLevel = true, upgrade = true }
local LENGTH_ORDER = { ["0-2 min"] = 1, ["3-5 min"] = 2, ["6-9 min"] = 3, ["10-14 min"] = 4, ["15+ min"] = 5 }
local STAT_COLS = { { "Group", 250 }, { "Games", 52 }, { "Win %", 56 }, { "95% range", 90 }, { "W-L", 70 }, { "Rating/game", 76 },
	{ "Avg damage", 78 }, { "Avg healing", 78 }, { "Avg length", 70 }, { "Avg queue", 70 } }
local STAT_ROWS = 15

function H.SetGroupBy(v)
	view.groupBy = v
	view.statOffset = 0
	if ORDERED_GROUP[v] then
		view.sortCol, view.sortDesc = 1, false
	elseif view.sortCol == 1 then
		view.sortCol, view.sortDesc = 2, true
	end
	if win and win.stats then H.RenderStats() end
end

-- Jumps to the list tab filtered to a clicked group row (e.g. a map, dungeon, boss, teammate, or weekday).
function H.DrillDown(by, key, label)
	if by == "map" then
		filters.map = key
	elseif by == "boss" then
		filters.boss = key
	elseif by == "char" then
		filters.char = key
	elseif by == "mySpec" then
		filters.spec = key
	elseif by == "season" then
		filters.season = key
	elseif by == "bracket" then
		filters.bracket = key
	elseif by == "affix" then
		filters.affix = tonumber(key) or key
	else
		local plain = tostring(label or key):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		plain = plain:match("^%s*(.-)%s*$") or plain
		filters.drillBy, filters.drillKey = by, key
		local hdr = (by == "keyLevel" and CurrentMode() == "delves") and "Tier" or (GROUP_HEADER[by] or by)
		filters.drillLabel = hdr .. ": " .. plain
	end
	filters.tMin, filters.tMax, filters.sessionLabel = nil, nil, nil
	view.tab = "matches"
	view.offset = 0
	if win and win.detail then win.detail:Hide() end
	Refresh()
end

local function BuildStats(parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetAllPoints()
	p:Hide()
	-- Compact empty-state / fallback text (hidden when the 3 KPI stat cards are shown)
	p.summary = Text(p, 13, "LEFT", { 0.72, 0.70, 0.62 })
	p.summary:SetPoint("TOPLEFT", 4, -8)
	p.summary:SetWidth(516)
	p.summary:SetWordWrap(true)
	p.summary:SetJustifyV("TOP")
	p.summary:SetHeight(104)

	-- 3 clean KPI stat cards (Matches, Win Rate, Streaks) matching the chart's 104px height
	p.statCards = {}
	local cardW, cardH, cardGap = 168, 104, 6
	for i = 1, 3 do
		local c = CreateFrame("Frame", nil, p)
		c:SetSize(cardW, cardH)
		c:SetPoint("TOPLEFT", (i - 1) * (cardW + cardGap), -2)
		Flat(c, 0.08, 0.07, 0.05, 1)
		SUI.CreateBackdrop(c, 0)
		local topLine = c:CreateTexture(nil, "ARTWORK")
		topLine:SetPoint("TOPLEFT", 0, 0)
		topLine:SetPoint("TOPRIGHT", 0, 0)
		topLine:SetHeight(2)
		topLine:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], i == 1 and 0.85 or 0.35)
		c.topLine = topLine
		c.label = Text(c, 11, "CENTER", { 0.70, 0.68, 0.60 })
		c.label:SetPoint("TOP", 0, -12)
		c.label:SetWidth(cardW - 12)
		c.value = Text(c, 24, "CENTER", BRAND.cream)
		c.value:SetPoint("CENTER", 0, 2)
		c.value:SetWidth(cardW - 12)
		c.sub = Text(c, 11, "CENTER", { 0.68, 0.66, 0.58 })
		c.sub:SetPoint("BOTTOM", 0, 12)
		c.sub:SetWidth(cardW - 10)
		p.statCards[i] = c
	end

	-- rating trend (hover any point for match details; click to open that match)
	local chart = CreateFrame("Frame", nil, p)
	chart:SetSize(400, 104)
	chart:SetPoint("TOPRIGHT", -6, -2)
	Flat(chart, 0.08, 0.07, 0.05, 1)
	SUI.CreateBackdrop(chart, 0)
	chart.title = Text(chart, 11, "LEFT", { 0.7, 0.68, 0.6 })
	chart.title:SetPoint("TOPLEFT", 4, -3)
	chart.hiText = Text(chart, 10, "RIGHT", { 0.7, 0.68, 0.6 })
	chart.hiText:SetPoint("TOPRIGHT", -4, -3)
	chart.loText = Text(chart, 10, "RIGHT", { 0.7, 0.68, 0.6 })
	chart.loText:SetPoint("BOTTOMRIGHT", -4, 3)
	chart.lines = {}
	chart.dots = {}
	p.chart = chart

	local gb = Label(p, "Group by", 13)
	gb:SetPoint("TOPLEFT", 0, -122)
	p.groupBy = Dropdown(p, 180, function() return GROUP_ITEMS_BY_MODE[CurrentMode()] or GROUP_ITEMS_BY_MODE.pvp end,
		function() return view.groupBy end, H.SetGroupBy)
	p.groupBy:SetPoint("LEFT", gb, "RIGHT", 8, 0)
	local mg = Label(p, "At least", 13)
	mg:SetPoint("LEFT", p.groupBy, "RIGHT", 16, 0)
	p.minGames = Dropdown(p, 100, { { 1, "1 game" }, { 3, "3 games" }, { 5, "5 games" }, { 10, "10 games" }, { 20, "20 games" } },
		function() return view.minGames end, function(v) view.minGames = v; view.statOffset = 0; H.RenderStats() end)
	p.minGames:SetPoint("LEFT", mg, "RIGHT", 8, 0)
	local sb = Label(p, "Click any row to view those matches; click a heading to sort.", 12, { 0.65, 0.63, 0.56 })
	sb:SetPoint("LEFT", p.minGames, "RIGHT", 16, 0)
	local csv = FlatButton(p, "Export CSV", 110, function()
		W.ShowTextPopup("Match History CSV (filtered)", D.CSV(filtered, SpecName))
	end)
	csv:SetPoint("TOPRIGHT", -6, -118)

	local x = 6
	p.headers = {}
	for ci, col in ipairs(STAT_COLS) do
		local b = CreateFrame("Button", nil, p)
		b:SetSize(col[2] - 4, 18)
		b:SetPoint("TOPLEFT", x - 2, -147)
		b.text = Text(b, 12, "LEFT", ACCENT)
		b.text:SetPoint("LEFT", 2, 0)
		b.label = (ci == 1) and "Group" or col[1]
		b:SetScript("OnClick", function()
			if view.sortCol == ci then
				view.sortDesc = not view.sortDesc
			else
				view.sortCol, view.sortDesc = ci, ci ~= 1 -- names A-Z first, numbers high-low first
			end
			view.statOffset = 0
			H.RenderStats()
		end)
		b:SetScript("OnEnter", function(self) self.text:SetTextColor(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3]) end)
		b:SetScript("OnLeave", function(self) H.PaintHeaders() end)
		p.headers[ci] = b
		x = x + col[2]
	end
	p.rows = {}
	for i = 1, STAT_ROWS do
		local r = CreateFrame("Button", nil, p)
		r:SetSize(WIN_W - 40, 22)
		r:SetPoint("TOPLEFT", 0, -168 - (i - 1) * 24)
		r.bg = Flat(r, 1, 1, 1, i % 2 == 0 and 0.03 or 0)
		r.hl = r:CreateTexture(nil, "ARTWORK")
		r.hl:SetAllPoints()
		r.hl:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 0.45)
		r.hl:Hide()
		r:SetScript("OnEnter", function(self)
			self.hl:Show()
			if self.groupKey ~= nil then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText("Click to view these matches", ACCENT[1], ACCENT[2], ACCENT[3])
				GameTooltip:Show()
			end
		end)
		r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
		r:SetScript("OnClick", function(self)
			if self.groupKey ~= nil then H.DrillDown(view.groupBy, self.groupKey, self.groupLabel) end
		end)
		r.cells = {}
		local cx = 6
		for c, col in ipairs(STAT_COLS) do
			local fs = Text(r, 12, "LEFT")
			fs:SetPoint("LEFT", cx, 0)
			fs:SetWidth(col[2] - 6)
			r.cells[c] = fs
			cx = cx + col[2]
		end
		-- win-rate bar behind the win % cell
		r.bar = r:CreateTexture(nil, "BORDER")
		r.bar:SetPoint("LEFT", r.cells[3], "LEFT", -2, 0)
		r.bar:SetHeight(16)
		p.rows[i] = r
	end
	p:EnableMouseWheel(true)
	p:SetScript("OnMouseWheel", function(_, delta)
		local n = p.rowCount or 0
		view.statOffset = math.max(0, math.min(math.max(0, n - STAT_ROWS), view.statOffset - delta * 3))
		H.RenderStats()
	end)
	p.note = Text(p, 11, "LEFT", { 0.65, 0.63, 0.56 })
	p.note:SetPoint("BOTTOMLEFT", 0, 0)
	p.note:SetText("95% range: where your true win rate likely is, given the games played. Ranges that overlap aren't a real difference yet. Solo Shuffle counts rounds.")
	return p
end

-- value each stats column sorts by (95% range sorts by its low end, which rewards sample size)
local function GroupAvgDPS(r)
	return (r.avgDmg and r.avgDur and r.avgDur > 0) and (r.avgDmg / r.avgDur) or -1
end
local function GroupAvgHPS(r)
	return (r.avgHeal and r.avgDur and r.avgDur > 0) and (r.avgHeal / r.avgDur) or -1
end
local SORT_VALUE = {
	function(r) return r.label or "" end,
	function(r) return r.games end,
	function(r) return r.winRate or -1 end,
	function(r) return r.lo or -1 end,
	function(r) return r.w - r.l end,
	function(r) return (CurrentMode() == "raid" or CurrentMode() == "delves") and GroupAvgDPS(r) or (r.avgNet or -math.huge) end,
	function(r) return r.avgDmg or -1 end,
	function(r) return r.avgHeal or -1 end,
	function(r) return r.avgDur or -1 end,
	function(r)
		local m = CurrentMode()
		if m == "mplus" then return GroupAvgDPS(r) end
		if m == "raid" or m == "delves" then return GroupAvgHPS(r) end
		return r.avgQueue or -1
	end,
}

function H.SortRows(rows)
	local col = view.sortCol or 2
	local desc = view.sortDesc
	if desc == nil then desc = true end
	local f = SORT_VALUE[col] or SORT_VALUE[2]
	local by = view.groupBy
	for _, r in ipairs(rows) do
		if col == 1 then
			if by == "upgrade" then
				r.label = r.key == "Abandoned" and -1 or (r.key == "Depleted" and 0 or (tonumber(r.key) or 0))
			elseif by == "weekday" or by == "hour" or by == "mmrBand" or by == "season" or by == "keyLevel" then
				r.label = tonumber(r.key) or 0
			elseif by == "length" then
				r.label = LENGTH_ORDER[r.key] or 99
			else
				-- strip color and texture codes so names sort by their text
				r.label = tostring(GroupLabel(by, r.key)):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
			end
		end
	end
	table.sort(rows, function(a, b)
		local va, vb = f(a), f(b)
		if va == vb then return a.games > b.games end
		if desc then return va > vb end
		return va < vb
	end)
end

function H.PaintHeaders()
	local p = win and win.stats
	if not (p and p.headers) then return end
	local m = CurrentMode()
	local firstLbl = GROUP_HEADER[view.groupBy] or "Group"
	if view.groupBy == "map" then
		firstLbl = m == "mplus" and "Dungeon" or (m == "raid" and "Raid" or (m == "delves" and "Delve" or "Map"))
	elseif view.groupBy == "bracket" and (m == "raid" or m == "delves") then
		firstLbl = m == "delves" and "Difficulty / Type" or "Difficulty"
	elseif view.groupBy == "keyLevel" and m == "delves" then
		firstLbl = "Tier"
	elseif view.groupBy == "allyComp" and m == "mplus" then
		firstLbl = "Party comp"
	end
	local labels = m == "mplus"
		and { firstLbl, "Runs", "Timed %", "95% range", "T-D", "Score/run", "Avg damage", "Avg healing", "Avg time", "Avg DPS" }
		or (m == "raid"
			and { firstLbl, "Pulls", "Kill %", "95% range", "K-W", "Avg DPS", "Avg damage", "Avg healing", "Avg length", "Avg HPS" }
			or (m == "delves"
				and { firstLbl, "Runs", "Clear %", "95% range", "W-L", "Avg DPS", "Avg damage", "Avg healing", "Avg length", "Avg HPS" }
				or { firstLbl, "Games", "Win %", "95% range", "W-L", "Rating/game", "Avg damage", "Avg healing", "Avg length", "Avg queue" }))
	for ci, b in ipairs(p.headers) do
		b.label = labels[ci] or b.label
		local active = (view.sortCol or 2) == ci
		local desc = view.sortDesc
		if desc == nil then desc = true end
		b.text:SetText(b.label .. (active and (desc and " v" or " ^") or ""))
		if active then b.text:SetTextColor(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3])
		else b.text:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3]) end
	end
end

local function TopSeriesLabel(meta)
	if not meta then return nil end
	local parts = {}
	if meta.spec then parts[#parts + 1] = SpecName(meta.spec) end
	if meta.char and meta.char ~= "" then
		local short = meta.char:match("^([^%-]+)") or meta.char
		short = short:gsub("%s+$", "")
		if short ~= "" then parts[#parts + 1] = short end
	end
	if meta.bracket and meta.bracket ~= "" then
		parts[#parts + 1] = BRACKET_LABEL[meta.bracket] or meta.bracket
	end
	return #parts > 0 and table.concat(parts, " · ") or nil
end

local function DrawChart(chart, points, mode)
	for _, l in ipairs(chart.lines) do l:Hide() end
	for _, d in ipairs(chart.dots or {}) do d:Hide() end
	local vals = {}
	local kind = "rating"
	local seriesMeta
	if mode == "mplus" then
		local pts = D.PvETrendPoints(points)
		local topScore, meta = D.TopRatingSeries(pts, { field = "score", byBracket = false })
		if #topScore >= 2 then
			for _, pt in ipairs(topScore) do vals[#vals + 1] = { v = pt.score, pt = pt } end
			kind = "score"
			seriesMeta = meta
		else
			vals = {}
			for _, pt in ipairs(pts) do if pt.keyLevel and pt.keyLevel > 0 then vals[#vals + 1] = { v = pt.keyLevel, pt = pt } end end
			kind = "keyLevel"
		end
	elseif mode == "raid" or mode == "delves" then
		local pts = D.PvETrendPoints(points)
		for _, pt in ipairs(pts) do if pt.dps and pt.dps > 0 then vals[#vals + 1] = { v = pt.dps, pt = pt } end end
		kind = "dps"
	else
		local topPts, meta = D.TopRatingSeries(points, { field = "rating", byBracket = true })
		seriesMeta = meta
		for _, pt in ipairs(topPts) do
			if pt.rating then vals[#vals + 1] = { v = pt.rating, pt = pt } end
		end
	end
	local n = #vals
	if n < 2 then
		local emptyTitle = kind == "score" and "M+ Score trend (needs 2+ runs)"
			or kind == "keyLevel" and "Key level trend (needs 2+ runs)"
			or kind == "dps" and "Boss DPS trend (needs 2+ pulls)"
			or "Rating trend (needs 2+ rated matches)"
		chart.title:SetText(emptyTitle)
		chart.hiText:SetText("")
		chart.loText:SetText("")
		return
	end
	local step = math.max(1, math.ceil(n / 90))
	local pts = {}
	for i = 1, n, step do pts[#pts + 1] = vals[i] end
	if pts[#pts] ~= vals[n] then pts[#pts + 1] = vals[n] end
	local lo, hi = math.huge, -math.huge
	for _, p in ipairs(pts) do lo, hi = math.min(lo, p.v), math.max(hi, p.v) end
	if hi == lo then hi = lo + 1 end
	local w, h = chart:GetWidth() - 44, chart:GetHeight() - 26
	local function fmtVal(v)
		if kind == "keyLevel" then return "+" .. math.floor(v + 0.5) end
		if kind == "dps" then return Short(math.floor(v)) .. "/s" end
		return tostring(math.floor(v + 0.5))
	end
	local who = TopSeriesLabel(seriesMeta)
	local whoTag = who and (" · " .. who) or ""
	local titlePrefix = kind == "score" and string.format("M+ Score trend%s (%d runs)", whoTag, n)
		or kind == "keyLevel" and string.format("Key level trend, %d runs", n)
		or kind == "dps" and string.format("Boss DPS trend, %d pulls", n)
		or string.format("Rating trend%s (%d matches)", whoTag, n)
	chart.title:SetText(titlePrefix .. " · click a point")
	chart.hiText:SetText(fmtVal(hi))
	chart.loText:SetText(fmtVal(lo))
	for i = 1, #pts do
		local x = 6 + (i - 1) / (#pts - 1) * w
		local y = 8 + (pts[i].v - lo) / (hi - lo) * h
		if i >= 2 then
			local l = chart.lines[i - 1]
			if not l then
				l = chart:CreateLine(nil, "ARTWORK")
				l:SetThickness(2)
				chart.lines[i - 1] = l
			end
			local x1 = 6 + (i - 2) / (#pts - 1) * w
			local y1 = 8 + (pts[i - 1].v - lo) / (hi - lo) * h
			l:SetStartPoint("BOTTOMLEFT", chart, x1, y1)
			l:SetEndPoint("BOTTOMLEFT", chart, x, y)
			local up = pts[i].v >= pts[i - 1].v
			l:SetColorTexture(up and ACCENT[1] or 0.85, up and ACCENT[2] or 0.3, up and ACCENT[3] or 0.3, 1)
			l:Show()
		end
		if chart.dots then
			local d = chart.dots[i]
			if not d then
				d = CreateFrame("Button", nil, chart)
				d:SetSize(8, 8)
				d.tex = d:CreateTexture(nil, "OVERLAY")
				d.tex:SetSize(4, 4)
				d.tex:SetPoint("CENTER")
				d.tex:SetColorTexture(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3], 0)
				d:SetScript("OnEnter", function(self)
					self.tex:SetColorTexture(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3], 1)
					local pt = self.pt
					if not pt then return end
					GameTooltip:SetOwner(self, "ANCHOR_TOP")
					local place = pt.boss or pt.map or "?"
					GameTooltip:SetText(string.format("%s  ·  %s", place, date("%m/%d %H:%M", pt.t)), 1, 1, 1)
					if self.kind == "score" then
						GameTooltip:AddLine(string.format("+%d  ·  Score: %d   %s", pt.keyLevel or 0, pt.score or 0, ResultText(pt.summary)), 0.9, 0.88, 0.82)
					elseif self.kind == "keyLevel" then
						GameTooltip:AddLine(string.format("Key: +%d   %s", pt.keyLevel or 0, ResultText(pt.summary)), 0.9, 0.88, 0.82)
					elseif self.kind == "dps" then
						GameTooltip:AddLine(string.format("DPS: %s/s   %s", Short(math.floor(pt.dps or 0)), ResultText(pt.summary)), 0.9, 0.88, 0.82)
					else
						GameTooltip:AddLine(string.format("Rating: %d%s   %s", pt.rating, pt.delta and (" (" .. Signed(pt.delta) .. ")") or "", ResultText(pt.summary)), 0.9, 0.88, 0.82)
						if pt.mmr then GameTooltip:AddLine("MMR: " .. pt.mmr, 0.6, 0.8, 1) end
					end
					GameTooltip:AddLine("Click to open scoreboard", ACCENT[1], ACCENT[2], ACCENT[3])
					GameTooltip:Show()
				end)
				d:SetScript("OnLeave", function(self) self.tex:SetColorTexture(1, 1, 1, 0); GameTooltip:Hide() end)
				d:SetScript("OnClick", function(self) if self.pt and self.pt.summary then H.ShowDetail(self.pt.summary, "stats") end end)
				chart.dots[i] = d
			end
			d.pt, d.kind = pts[i].pt, kind
			d:ClearAllPoints()
			d:SetPoint("CENTER", chart, "BOTTOMLEFT", x, y)
			d:Show()
		end
	end
end

function H.RenderStats()
	local p = win.stats
	local mode = CurrentMode()
	if p.groupBy then p.groupBy:Sync() end
	local all = D.Aggregate(filtered)
	local bestW, bestL, cur, curType = D.Streaks(filtered)
	local cards = p.statCards
	if all.games == 0 then
		local emptyText = mode == "mplus" and "No Mythic+ runs with these filters."
			or (mode == "raid" and "No raid pulls with these filters."
				or (mode == "delves" and "No Delve runs with these filters." or "No matches with these filters."))
		p.summary:SetText(emptyText)
		p.summary:Show()
		if cards then for i = 1, 3 do cards[i]:Hide() end end
	else
		local shuffleOnly = mode == "pvp" and (filters.bracket == "shuffle" or filters.bracket == "shuffleAll")
		local countLabel = mode == "mplus" and "RUNS" or (mode == "raid" and "PULLS" or (mode == "delves" and "DELVES / PULLS" or "MATCHES"))
		local rateLabel = mode == "mplus" and "TIMED RATE" or (mode == "raid" and "KILL RATE" or (mode == "delves" and "CLEAR / KILL %" or (shuffleOnly and "ROUND WIN RATE" or "WIN RATE")))
		local recordSub
		if mode == "mplus" then
			recordSub = string.format("%d timed · %d depleted%s", all.w, all.l, all.a > 0 and (" · " .. all.a .. " abnd") or "")
		elseif mode == "raid" then
			recordSub = string.format("%d kills · %d wipes", all.w, all.l)
		elseif mode == "delves" then
			recordSub = string.format("%d clears/kills · %d wipes/fails", all.w, all.l)
		else
			recordSub = string.format("%dW · %dL%s", all.w, all.l, all.d > 0 and (" · " .. all.d .. "D") or "")
		end
		local rateStr = Pct(all.winRate)
		local rangeSub = string.format("95%% range: %s - %s", Pct(all.lo), Pct(all.hi))
		local wTag = mode == "mplus" and "T" or (mode == "raid" and "K" or "W")
		local lTag = mode == "mplus" and "D" or (mode == "raid" and "W" or "L")
		local curStr = cur > 0 and (cur .. (curType == "W" and wTag or lTag)) or "-"
		local streakSub = string.format("Best %d%s · Worst %d%s", bestW, wTag, bestL, lTag)

		p.summary:SetText(string.format("%d %s · %s · %s %s (%s)",
			all.games, countLabel:lower(), recordSub, rateLabel:lower(), rateStr, rangeSub))
		p.summary:Hide()

		if cards then
			cards[1].label:SetText(countLabel)
			cards[1].value:SetText(tostring(all.games))
			cards[1].value:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
			cards[1].sub:SetText(recordSub)

			cards[2].label:SetText(rateLabel)
			cards[2].value:SetText(rateStr)
			if all.winRate and all.winRate >= 0.5 then
				cards[2].value:SetTextColor(0.35, 0.90, 0.42)
			elseif all.winRate then
				cards[2].value:SetTextColor(0.95, 0.36, 0.36)
			else
				cards[2].value:SetTextColor(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3])
			end
			cards[2].sub:SetText(rangeSub)

			cards[3].label:SetText("CURRENT STREAK")
			cards[3].value:SetText(curStr)
			if cur > 0 and curType == "W" then
				cards[3].value:SetTextColor(0.35, 0.90, 0.42)
			elseif cur > 0 and curType == "L" then
				cards[3].value:SetTextColor(0.95, 0.36, 0.36)
			else
				cards[3].value:SetTextColor(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3])
			end
			cards[3].sub:SetText(streakSub)

			for i = 1, 3 do cards[i]:Show() end
		end
	end
	DrawChart(p.chart, mode == "pvp" and D.RatingPoints(filtered) or filtered, mode)
	if p.note then
		if mode == "mplus" then
			p.note:SetText("95% range: statistical timed-rate confidence band based on runs played. Click any row to filter Runs.")
		elseif mode == "raid" then
			p.note:SetText("95% range: statistical kill-rate confidence band based on pulls recorded. Click any row to filter Bosses.")
		elseif mode == "delves" then
			p.note:SetText("95% range: clear/kill rate confidence band based on recorded Delves and ? / ?? boss attempts. Click any row to filter.")
		else
			p.note:SetText("95% range: where your true win rate likely is, given the games played. Ranges that overlap aren't a real difference yet. Solo Shuffle counts rounds.")
		end
	end

	local rows = {}
	for _, r in ipairs(D.Group(filtered, view.groupBy)) do if r.games >= view.minGames then rows[#rows + 1] = r end end
	-- the search box also narrows the groups: searching a player while grouped by teammate or
	-- opponent shows that player's row, not everyone who shared a match with them
	local q = filters.search and filters.search ~= "" and filters.search:lower()
	if q then
		local hits = {}
		for _, r in ipairs(rows) do
			local label = tostring(GroupLabel(view.groupBy, r.key)):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
			if label:find(q, 1, true) or tostring(r.key):lower():find(q, 1, true) then hits[#hits + 1] = r end
		end
		if #hits > 0 then rows = hits end
	end
	H.SortRows(rows)
	H.PaintHeaders()
	p.rowCount = #rows
	for i, r in ipairs(p.rows) do
		local g = rows[view.statOffset + i]
		if g then
			local c = r.cells
			local lbl = GroupLabel(view.groupBy, g.key)
			r.groupKey, r.groupLabel = g.key, lbl
			c[1]:SetText(lbl)
			c[2]:SetText(g.games)
			c[3]:SetText(Pct(g.winRate))
			c[4]:SetText(g.lo and (Pct(g.lo) .. " - " .. Pct(g.hi)) or "")
			c[5]:SetText((mode == "mplus" and g.a and g.a > 0) and (g.w .. "-" .. g.l .. "-" .. g.a) or (g.w .. "-" .. g.l))
			if mode == "raid" or mode == "delves" then
				local dps = GroupAvgDPS(g)
				c[6]:SetText(dps > 0 and (Short(math.floor(dps)) .. "/s") or "")
			else
				c[6]:SetText(g.avgNet and Signed(g.avgNet) or "")
			end
			c[7]:SetText(Short(g.avgDmg and math.floor(g.avgDmg)))
			c[8]:SetText(Short(g.avgHeal and math.floor(g.avgHeal)))
			c[9]:SetText(Clock(g.avgDur and math.floor(g.avgDur)))
			if mode == "mplus" then
				local dps = GroupAvgDPS(g)
				c[10]:SetText(dps > 0 and (Short(math.floor(dps)) .. "/s") or "")
			elseif mode == "raid" or mode == "delves" then
				local hps = GroupAvgHPS(g)
				c[10]:SetText(hps > 0 and (Short(math.floor(hps)) .. "/s") or "")
			else
				c[10]:SetText(Clock(g.avgQueue and math.floor(g.avgQueue)))
			end
			local wr = g.winRate or 0
			r.bar:SetWidth(math.max(1, 52 * wr))
			local good = wr >= 0.5
			r.bar:SetColorTexture(good and 0.25 or 0.6, good and 0.55 or 0.2, good and 0.2 or 0.2, 0.55)
			r:Show()
		else
			r.groupKey, r.groupLabel = nil, nil
			r:Hide()
		end
	end
	H.UpdateCount()
end

---------------------------------------------------------------------------
-- Charts & Sessions tab (native WoW vector charts, heatmap, tilt detector, histograms)
---------------------------------------------------------------------------
local SHORT_DAYS = { [0] = "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
local TIME_BLOCKS = { "12a-4a", "4a-8a", "8a-12p", "12p-4p", "4p-8p", "8p-12a" }
local MILESTONES = { 1400, 1600, 1800, 1950, 2100, 2400 }

local function HeatColor(wr, games)
	if not wr or games == 0 then return 0.11, 0.10, 0.09, 0.85 end
	local alpha = math.min(0.90, 0.38 + math.min(games, 12) * 0.043)
	if wr >= 0.55 then return 0.18, 0.62, 0.28, alpha
	elseif wr >= 0.45 then return 0.68, 0.56, 0.18, alpha
	else return 0.72, 0.20, 0.18, alpha end
end

local function ChartPanel(parent, w, h, titleText)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(w, h)
	Flat(f, 0.08, 0.07, 0.05, 1)
	SUI.CreateBackdrop(f, 0)
	f.title = Text(f, 12, "LEFT", BRAND.cream)
	f.title:SetPoint("TOPLEFT", 8, -6)
	f.title:SetText(titleText)
	return f
end

local function BuildCharts(parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetAllPoints()
	p:Hide()

	-- 1. Top-left: Interactive Performance Chart (adapts per mode: PvP / M+ / Raid)
	local perf = ChartPanel(p, 560, 246, "Performance trend")
	perf:SetPoint("TOPLEFT", 0, 0)
	perf.modeSlots = {}
	perf.modeBtns = {}
	for i = 1, 4 do
		local b = FlatButton(perf, "", 60, function(self)
			if self.modeKey then
				view.chartMode = self.modeKey
				H.RenderCharts()
			end
		end)
		b:SetHeight(18)
		perf.modeSlots[i] = b
	end
	perf.hiText = Text(perf, 10, "RIGHT", { 0.72, 0.70, 0.64 })
	perf.hiText:SetPoint("TOPRIGHT", -6, -28)
	perf.midText = Text(perf, 10, "RIGHT", { 0.55, 0.53, 0.48 })
	perf.midText:SetPoint("RIGHT", perf, "RIGHT", -6, -8)
	perf.loText = Text(perf, 10, "RIGHT", { 0.72, 0.70, 0.64 })
	perf.loText:SetPoint("BOTTOMRIGHT", -6, 18)
	perf.legend = Text(perf, 10, "LEFT", { 0.65, 0.63, 0.56 })
	perf.legend:SetPoint("BOTTOMLEFT", 8, 4)
	perf.lines, perf.lines2, perf.guides, perf.guideLabels, perf.dots = {}, {}, {}, {}, {}
	p.perf = perf

	-- 2. Top-right: Play Sessions & Tilt Detector (Momentum)
	local sess = ChartPanel(p, 414, 246, "Sessions & momentum")
	sess:SetPoint("TOPRIGHT", 0, 0)
	sess.momBoxes = {}
	local momDefs = {
		{ "first", "1st game" }, { "afterWin", "After win" }, { "afterLoss", "After loss" }, { "after2Losses", "2+ losses" },
	}
	for i, md in ipairs(momDefs) do
		local box = CreateFrame("Frame", nil, sess)
		box:SetSize(96, 42)
		box:SetPoint("TOPLEFT", 8 + (i - 1) * 100, -26)
		box.bg = Flat(box, 0.13, 0.11, 0.09, 1)
		SUI.CreateBackdrop(box, 0)
		box.lbl = Text(box, 10, "CENTER", { 0.72, 0.70, 0.64 })
		box.lbl:SetPoint("TOP", 0, -4)
		box.lbl:SetText(md[2])
		box.val = Text(box, 14, "CENTER", BRAND.cream)
		box.val:SetPoint("BOTTOM", 0, 5)
		box.key = md[1]
		sess.momBoxes[i] = box
	end
	sess.subTitle = Text(sess, 11, "LEFT", ACCENT)
	sess.subTitle:SetPoint("TOPLEFT", 8, -76)
	sess.subTitle:SetText("Recent sessions (45m+ gap  ·  click to view matches)")
	sess.rows = {}
	for i = 1, 7 do
		local r = CreateFrame("Button", nil, sess)
		r:SetSize(398, 20)
		r:SetPoint("TOPLEFT", 8, -94 - (i - 1) * 21)
		r.bg = Flat(r, 1, 1, 1, i % 2 == 0 and 0.04 or 0.01)
		r.hl = r:CreateTexture(nil, "ARTWORK")
		r.hl:SetAllPoints()
		r.hl:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 0.45)
		r.hl:Hide()
		r:SetScript("OnEnter", function(self) self.hl:Show() end)
		r:SetScript("OnLeave", function(self) self.hl:Hide() end)
		r:SetScript("OnClick", function(self)
			if not self.sessData then return end
			filters.drillBy, filters.drillKey, filters.drillLabel = nil, nil, nil
			filters.tMin, filters.tMax = self.sessData.startT, self.sessData.endT
			filters.sessionLabel = "Session " .. date("%m/%d %H:%M", self.sessData.startT)
			view.tab = "matches"
			view.offset = 0
			if win.detail then win.detail:Hide() end
			Refresh()
		end)
		r.when = Text(r, 11, "LEFT", BRAND.cream); r.when:SetPoint("LEFT", 4, 0); r.when:SetWidth(94)
		r.wl = Text(r, 11, "LEFT"); r.wl:SetPoint("LEFT", 100, 0); r.wl:SetWidth(76)
		r.net = Text(r, 11, "LEFT"); r.net:SetPoint("LEFT", 178, 0); r.net:SetWidth(58)
		r.span = Text(r, 11, "LEFT", { 0.72, 0.70, 0.64 }); r.span:SetPoint("LEFT", 240, 0); r.span:SetWidth(68)
		r.q = Text(r, 11, "RIGHT", { 0.65, 0.63, 0.56 }); r.q:SetPoint("RIGHT", -4, 0); r.q:SetWidth(86)
		sess.rows[i] = r
	end
	p.sess = sess

	-- 3. Full-width bottom showcase: Hall of Fame (default) / Day & Time Heatmap / Shuffle 0-6 / Blitz Maps
	local dist = ChartPanel(p, WIN_W - 24, 286, "Hall of Fame")
	dist:SetPoint("BOTTOMLEFT", 0, 0)
	dist.btnMaps = FlatButton(dist, "Blitz Maps", 80, function() view.distMode = "maps"; H.RenderCharts() end)
	dist.btnMaps:SetHeight(18)
	dist.btnMaps:SetPoint("TOPRIGHT", -6, -4)
	dist.btnShuffle = FlatButton(dist, "Shuffle Stats", 92, function() view.distMode = "shuffle"; H.RenderCharts() end)
	dist.btnShuffle:SetHeight(18)
	dist.btnShuffle:SetPoint("RIGHT", dist.btnMaps, "LEFT", -4, 0)
	dist.btnHeat = FlatButton(dist, "Day & Time", 82, function() view.distMode = "heat"; H.RenderCharts() end)
	dist.btnHeat:SetHeight(18)
	dist.btnHeat:SetPoint("RIGHT", dist.btnShuffle, "LEFT", -4, 0)
	dist.btnRecords = FlatButton(dist, "Hall of Fame", 90, function() view.distMode = "records"; H.RenderCharts() end)
	dist.btnRecords:SetHeight(18)
	dist.btnRecords:SetPoint("RIGHT", dist.btnHeat, "LEFT", -4, 0)

	-- 3a. Hall of Fame: quick sub-filter switcher (PvP brackets or Raid diffs) + 4x4 trophy cards
	local HOF_COLORS = {
		gold = { 1.00, 0.82, 0.25 },
		accent = { ACCENT[1], ACCENT[2], ACCENT[3] },
		orange = { BRAND.orange[1], BRAND.orange[2], BRAND.orange[3] },
		green = { 0.25, 0.88, 0.42 },
		blue = { 0.40, 0.72, 1.00 },
		red = { 0.92, 0.30, 0.30 },
		plum = { 0.78, 0.48, 0.62 },
	}
	local recs = CreateFrame("Frame", nil, dist)
	recs:SetAllPoints()
	recs.bracketSlots = {}
	recs.bracketBtns = {}
	for i = 1, 4 do
		local b = FlatButton(recs, "", 60, function(self)
			if self.bracketKey then
				view.hofBracket = self.bracketKey
				H.RenderCharts()
			end
		end)
		b:SetHeight(18)
		recs.bracketSlots[i] = b
	end
	recs.cards = {}
	for i = 1, 16 do
		local col = (i - 1) % 4
		local row = math.floor((i - 1) / 4)
		local c = CreateFrame("Button", nil, recs)
		c:SetSize(235, 58)
		c:SetPoint("TOPLEFT", 10 + col * 243, -30 - row * 62)
		c.bg = Flat(c, 0.11, 0.10, 0.08, 1)
		SUI.CreateBackdrop(c, 0)
		-- signature 3px flat accent stripe on left edge
		c.stripe = c:CreateTexture(nil, "ARTWORK")
		c.stripe:SetPoint("TOPLEFT", 0, 0)
		c.stripe:SetPoint("BOTTOMLEFT", 0, 0)
		c.stripe:SetWidth(3)
		c.stripe:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
		-- subtle top sheen strip on crown-jewel (gold) cards
		c.glow = c:CreateTexture(nil, "BORDER")
		c.glow:SetPoint("TOPLEFT", 3, 0)
		c.glow:SetPoint("TOPRIGHT", 0, 0)
		c.glow:SetHeight(16)
		c.glow:SetColorTexture(1, 0.82, 0.25, 0.08)
		c.glow:Hide()
		c.hl = c:CreateTexture(nil, "BORDER")
		c.hl:SetAllPoints()
		c.hl:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 0.35)
		c.hl:Hide()
		-- zoomed 20x20 spec icon in top-right corner with 1px border
		local iconBox = CreateFrame("Frame", nil, c)
		iconBox:SetSize(20, 20)
		iconBox:SetPoint("TOPRIGHT", -5, -5)
		SUI.CreateBackdrop(iconBox, 0)
		iconBox.tex = iconBox:CreateTexture(nil, "ARTWORK")
		iconBox.tex:SetAllPoints()
		iconBox.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		c.iconBox = iconBox
		c.lbl = Text(c, 10, "LEFT", ACCENT); c.lbl:SetPoint("TOPLEFT", 9, -5); c.lbl:SetWidth(196)
		c.val = Text(c, 17, "LEFT", BRAND.cream); c.val:SetPoint("LEFT", 9, 0); c.val:SetWidth(196)
		c.sub = Text(c, 10, "LEFT", { 0.76, 0.74, 0.68 }); c.sub:SetPoint("BOTTOMLEFT", 9, 4); c.sub:SetWidth(218)
		c:SetScript("OnEnter", function(self)
			self.hl:Show()
			local tc = self.tierCol or ACCENT
			SUI.SetBorderColor(self, tc[1], tc[2], tc[3], 1)
			if self.summary then
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:SetText(self.recLabel or "Record", tc[1], tc[2], tc[3])
				GameTooltip:AddLine(self.sub:GetText() or "", 1, 1, 1)
				GameTooltip:AddLine("Click to open this match's scoreboard", 0.85, 0.83, 0.76)
				GameTooltip:Show()
			end
		end)
		c:SetScript("OnLeave", function(self)
			self.hl:Hide()
			if self.isGold then
				SUI.SetBorderColor(self, 0.85, 0.68, 0.20, 0.85)
			else
				SUI.SetBorderColor(self, 0, 0, 0, 1)
			end
			GameTooltip:Hide()
		end)
		c:SetScript("OnClick", function(self) if self.summary then H.ShowDetail(self.summary, "charts") end end)
		recs.cards[i] = c
	end
	recs.HOF_COLORS = HOF_COLORS
	recs.empty = Text(recs, 13, "CENTER", { 0.6, 0.58, 0.52 })
	recs.empty:SetPoint("CENTER", 0, -10)
	dist.records = recs

	-- 3b. Expandable Day x Time-of-Day Win-Rate Heatmap (full width)
	local heat = CreateFrame("Frame", nil, dist)
	heat:SetAllPoints()
	local cw, ch = 144, 32
	for b = 1, 6 do
		local hdr = Text(heat, 11, "CENTER", ACCENT)
		hdr:SetPoint("TOPLEFT", 96 + (b - 1) * (cw + 3), -26)
		hdr:SetWidth(cw)
		hdr:SetText(TIME_BLOCKS[b])
	end
	heat.cells = {}
	for d = 0, 6 do
		local dl = Text(heat, 11, "RIGHT", BRAND.cream)
		dl:SetPoint("TOPLEFT", 10, -44 - d * (ch + 2) - 9)
		dl:SetWidth(76)
		dl:SetText(WEEKDAYS[d])
		heat.cells[d] = {}
		for b = 1, 6 do
			local c = CreateFrame("Button", nil, heat)
			c:SetSize(cw, ch)
			c:SetPoint("TOPLEFT", 96 + (b - 1) * (cw + 3), -44 - d * (ch + 2))
			c.bg = Flat(c, 0.11, 0.10, 0.09, 0.85)
			c.txt = Text(c, 12, "CENTER", { 1, 1, 1 })
			c.txt:SetPoint("CENTER", 0, 4)
			c.cnt = Text(c, 10, "CENTER", { 0.84, 0.82, 0.76 })
			c.cnt:SetPoint("BOTTOM", 0, 2)
			c.day, c.block = d, b
			c:SetScript("OnEnter", function(self)
				local data = self.data
				if not data or data.games == 0 then return end
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:SetText(string.format("%s  %s", WEEKDAYS[self.day], TIME_BLOCKS[self.block]), 1, 1, 1)
				GameTooltip:AddLine(string.format("Win rate: %s  (%dW-%dL, %d games)", Pct(data.winRate), data.w, data.l, data.games), 0.9, 0.88, 0.82)
				GameTooltip:AddLine("Click to filter Matches to " .. WEEKDAYS[self.day], ACCENT[1], ACCENT[2], ACCENT[3])
				GameTooltip:Show()
			end)
			c:SetScript("OnLeave", function() GameTooltip:Hide() end)
			c:SetScript("OnClick", function(self)
				if self.data and self.data.games > 0 then H.DrillDown("weekday", self.day, WEEKDAYS[self.day]) end
			end)
			heat.cells[d][b] = c
		end
	end
	dist.heat = heat
	p.heat = heat

	-- 3c. Shuffle Stats: 0-6..6-0 finish histogram + reliable lobby summary strip
	local shuf = CreateFrame("Frame", nil, dist)
	shuf:SetAllPoints()
	shuf.bars = {}
	for i = 0, 6 do
		local bw = 96
		local x = 72 + i * 124
		local bar = shuf:CreateTexture(nil, "ARTWORK")
		bar:SetWidth(bw)
		bar:SetPoint("BOTTOMLEFT", x, 86)
		local col = i > 3 and { 0.25, 0.72, 0.35 } or i == 3 and { 0.72, 0.68, 0.35 } or { 0.80, 0.28, 0.25 }
		bar:SetColorTexture(col[1], col[2], col[3], 0.88)
		local cnt = Text(shuf, 11, "CENTER", BRAND.cream)
		cnt:SetWidth(bw + 16)
		local lbl = Text(shuf, 12, "CENTER", { 0.85, 0.83, 0.76 })
		lbl:SetPoint("BOTTOMLEFT", x, 66)
		lbl:SetWidth(bw)
		lbl:SetText(i .. "-" .. (6 - i))
		shuf.bars[i] = { bar = bar, cnt = cnt, lbl = lbl, x = x }
	end
	shuf.statBoxes = {}
	local shufStatDefs = {
		{ "pos", "Positive (4-2+)", { 0.40, 0.95, 0.45 } },
		{ "even", "Even (3-3)", { 0.85, 0.80, 0.45 } },
		{ "neg", "Negative (0-6..2-4)", { 1.00, 0.45, 0.42 } },
		{ "avgR", "Avg rounds won", BRAND.cream },
		{ "avgQ", "Avg queue time", { 0.78, 0.82, 0.92 } },
		{ "avgD", "Avg lobby length", { 0.78, 0.76, 0.70 } },
	}
	for i, sd in ipairs(shufStatDefs) do
		local box = CreateFrame("Frame", nil, shuf)
		box:SetSize(154, 46)
		box:SetPoint("BOTTOMLEFT", 12 + (i - 1) * 161, 10)
		box.bg = Flat(box, 0.12, 0.11, 0.09, 1)
		SUI.CreateBackdrop(box, 0)
		box.lbl = Text(box, 10, "CENTER", { 0.72, 0.70, 0.64 })
		box.lbl:SetPoint("TOP", 0, -5)
		box.lbl:SetText(sd[2])
		box.val = Text(box, 15, "CENTER", sd[3])
		box.val:SetPoint("BOTTOM", 0, 6)
		box.key = sd[1]
		shuf.statBoxes[i] = box
	end
	shuf.empty = Text(shuf, 13, "CENTER", { 0.6, 0.58, 0.52 })
	shuf.empty:SetPoint("CENTER", 0, 14)
	dist.shuf = shuf

	-- 3c2. M+ Key Levels distribution: up to 10 stacked Timed (green) + Depleted (red) vertical bars + 6 summary cards
	local keys = CreateFrame("Frame", nil, dist)
	keys:SetAllPoints()
	keys.bars = {}
	for i = 1, 10 do
		local bw = 72
		local x = 42 + (i - 1) * 90
		local barTimed = keys:CreateTexture(nil, "ARTWORK")
		barTimed:SetWidth(bw)
		barTimed:SetPoint("BOTTOMLEFT", x, 86)
		barTimed:SetColorTexture(0.25, 0.74, 0.36, 0.90)
		local barDep = keys:CreateTexture(nil, "ARTWORK")
		barDep:SetWidth(bw)
		barDep:SetColorTexture(0.82, 0.28, 0.24, 0.86)
		local barAbnd = keys:CreateTexture(nil, "ARTWORK")
		barAbnd:SetWidth(bw)
		barAbnd:SetColorTexture(0.88, 0.62, 0.24, 0.86)
		local cnt = Text(keys, 11, "CENTER", BRAND.cream)
		cnt:SetWidth(bw + 16)
		local lbl = Text(keys, 12, "CENTER", ACCENT)
		lbl:SetPoint("BOTTOMLEFT", x, 66)
		lbl:SetWidth(bw)
		keys.bars[i] = { timed = barTimed, dep = barDep, abnd = barAbnd, cnt = cnt, lbl = lbl, x = x }
	end
	keys.statBoxes = {}
	local keyStatDefs = {
		{ "timedRate", "Timed Rate", { 0.40, 0.95, 0.45 } },
		{ "bestKey", "Highest Timed", { 1.00, 0.85, 0.30 } },
		{ "avgKey", "Avg Key Level", ACCENT },
		{ "avgDeaths", "Avg Party Deaths", { 1.00, 0.52, 0.46 } },
		{ "zeroDeath", "Deathless Runs", { 0.55, 0.88, 1.00 } },
		{ "avgDur", "Avg Run Length", BRAND.cream },
	}
	for i, sd in ipairs(keyStatDefs) do
		local box = CreateFrame("Frame", nil, keys)
		box:SetSize(154, 46)
		box:SetPoint("BOTTOMLEFT", 12 + (i - 1) * 161, 10)
		box.bg = Flat(box, 0.12, 0.11, 0.09, 1)
		SUI.CreateBackdrop(box, 0)
		box.lbl = Text(box, 10, "CENTER", { 0.72, 0.70, 0.64 })
		box.lbl:SetPoint("TOP", 0, -5)
		box.lbl:SetText(sd[2])
		box.val = Text(box, 15, "CENTER", sd[3])
		box.val:SetPoint("BOTTOM", 0, 6)
		box.key = sd[1]
		keys.statBoxes[i] = box
	end
	keys.empty = Text(keys, 13, "CENTER", { 0.6, 0.58, 0.52 })
	keys.empty:SetPoint("CENTER", 0, 14)
	dist.keys = keys

	-- 3d. Blitz Maps horizontal win-rate bars (full width, up to 10 maps in 2 clean columns)
	local maps = CreateFrame("Frame", nil, dist)
	maps:SetAllPoints()
	maps.midLines = {}
	for col = 0, 1 do
		local ml = maps:CreateTexture(nil, "OVERLAY")
		ml:SetColorTexture(1, 1, 1, 0.22)
		ml:SetSize(1, 224)
		ml:SetPoint("TOPLEFT", 16 + col * 484 + 172 + 88, -36)
		maps.midLines[col + 1] = ml
	end
	maps.rows = {}
	for i = 1, 10 do
		local col = i <= 5 and 0 or 1
		local row = (i - 1) % 5
		local r = CreateFrame("Button", nil, maps)
		r:SetSize(468, 36)
		r:SetPoint("TOPLEFT", 16 + col * 484, -38 - row * 44)
		r.hl = r:CreateTexture(nil, "BACKGROUND")
		r.hl:SetAllPoints()
		r.hl:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 0.4)
		r.hl:Hide()
		r:SetScript("OnEnter", function(self)
			self.hl:Show()
			if not self.tipData then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.tipData.title, 1, 1, 1)
			for _, ln in ipairs(self.tipData.lines) do GameTooltip:AddLine(ln, 0.9, 0.88, 0.82) end
			GameTooltip:AddLine(self.drillTip or "Click to filter Matches to this map", ACCENT[1], ACCENT[2], ACCENT[3])
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
		r:SetScript("OnClick", function(self)
			if self.drillBracket then filters.bracket = self.drillBracket end
			if self.drillBy and self.drillKey then H.DrillDown(self.drillBy, self.drillKey, self.drillKey)
			elseif self.mapName then H.DrillDown("map", self.mapName, self.mapName) end
		end)
		r.name = Text(r, 12, "LEFT", BRAND.cream); r.name:SetPoint("LEFT", 4, 0); r.name:SetWidth(164)
		r.track = r:CreateTexture(nil, "BORDER"); r.track:SetSize(176, 16); r.track:SetPoint("LEFT", 172, 0); r.track:SetColorTexture(0.14, 0.13, 0.11, 1)
		r.bar = r:CreateTexture(nil, "ARTWORK"); r.bar:SetHeight(16); r.bar:SetPoint("LEFT", 172, 0)
		r.pct = Text(r, 12, "RIGHT"); r.pct:SetPoint("LEFT", 352, 0); r.pct:SetWidth(42)
		r.meta = Text(r, 11, "RIGHT", { 0.72, 0.70, 0.64 }); r.meta:SetPoint("RIGHT", -4, 0); r.meta:SetWidth(68)
		maps.rows[i] = r
	end
	maps.empty = Text(maps, 13, "CENTER", { 0.6, 0.58, 0.52 })
	maps.empty:SetPoint("CENTER")
	dist.maps = maps

	-- 3e. Mythic+ 8-Dungeon Season Matrix (2 columns x 4 rows of compact dungeon cards)
	local matrix = CreateFrame("Frame", nil, dist)
	matrix:SetAllPoints()
	matrix.cards = {}
	for i = 1, 8 do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local c = CreateFrame("Button", nil, matrix)
		c:SetSize(474, 54)
		c:SetPoint("TOPLEFT", 14 + col * 484, -34 - row * 60)
		c.bg = Flat(c, 0.11, 0.10, 0.08, 1)
		SUI.CreateBackdrop(c, 0)
		c.stripe = c:CreateTexture(nil, "ARTWORK")
		c.stripe:SetPoint("TOPLEFT", 0, 0)
		c.stripe:SetPoint("BOTTOMLEFT", 0, 0)
		c.stripe:SetWidth(3)
		c.hl = c:CreateTexture(nil, "BORDER")
		c.hl:SetAllPoints()
		c.hl:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 0.40)
		c.hl:Hide()
		c:SetScript("OnEnter", function(self)
			self.hl:Show()
			if not self.tipData then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.tipData.title, 1, 1, 1)
			for _, ln in ipairs(self.tipData.lines) do GameTooltip:AddLine(ln, 0.9, 0.88, 0.82) end
			if self.mapName then GameTooltip:AddLine("Click to filter Runs to this dungeon", ACCENT[1], ACCENT[2], ACCENT[3]) end
			GameTooltip:Show()
		end)
		c:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
		c:SetScript("OnClick", function(self)
			if self.mapName then H.DrillDown("map", self.mapName, self.mapName) end
		end)
		c.name = Text(c, 13, "LEFT", BRAND.cream)
		c.name:SetPoint("TOPLEFT", 10, -7)
		c.name:SetWidth(238)
		c.pushTag = Text(c, 10, "CENTER", { 1.0, 0.80, 0.25 })
		c.pushTag:SetPoint("LEFT", c.name, "RIGHT", 2, 0)
		c.pushTag:SetWidth(54)
		c.best = Text(c, 14, "RIGHT", ACCENT)
		c.best:SetPoint("TOPRIGHT", -10, -6)
		c.best:SetWidth(154)
		c.sub = Text(c, 11, "LEFT", { 0.72, 0.70, 0.64 })
		c.sub:SetPoint("BOTTOMLEFT", 10, 7)
		c.sub:SetWidth(304)
		c.rate = Text(c, 11, "RIGHT", { 0.82, 0.80, 0.74 })
		c.rate:SetPoint("BOTTOMRIGHT", -10, 7)
		c.rate:SetWidth(144)
		matrix.cards[i] = c
	end
	matrix.empty = Text(matrix, 13, "CENTER", { 0.6, 0.58, 0.52 })
	matrix.empty:SetPoint("CENTER")
	matrix:Hide()
	dist.matrix = matrix

	p.dist = dist
	return p
end

local PERF_MODES = {
	pvp = { { "rating", "Rating", 50 }, { "mmr", "MMR", 48 }, { "both", "Both", 48 }, { "winrate", "Win % (10g)", 78 } },
	mplus = { { "score", "M+ Score", 64 }, { "keyLevel", "Key Lvl", 56 }, { "dps", "DPS", 46 }, { "winrate", "Timed %", 64 } },
	raid = { { "dps", "DPS", 48 }, { "hps", "HPS", 48 }, { "winrate", "Kill % (10p)", 78 }, { "dur", "Length", 54 } },
	delves = { { "dps", "DPS", 48 }, { "hps", "HPS", 48 }, { "winrate", "Clear %", 64 }, { "dur", "Length", 54 } },
}
local MPLUS_MILESTONES = { 1500, 2000, 2500, 3000, 3500 }

local function DrawPerfChart(perf, list)
	local appMode = CurrentMode()
	local defs = PERF_MODES[appMode] or PERF_MODES.pvp
	local mode = view.chartMode
	local valid = false
	for _, d in ipairs(defs) do if d[1] == mode then valid = true break end end
	if not valid then mode = defs[1][1]; view.chartMode = mode end

	local mx = -6
	perf.modeBtns = {}
	for i = #defs, 1, -1 do
		local d = defs[i]
		local b = perf.modeSlots[i]
		b.modeKey = d[1]
		perf.modeBtns[d[1]] = b
		b:SetWidth(d[3])
		b.text:SetText(d[2])
		b:ClearAllPoints()
		b:SetPoint("TOPRIGHT", mx, -4)
		b:SetSelected(d[1] == mode)
		b:Show()
		mx = mx - d[3] - 4
	end
	for i = #defs + 1, #perf.modeSlots do perf.modeSlots[i]:Hide() end

	for _, l in ipairs(perf.lines) do l:Hide() end
	for _, l in ipairs(perf.lines2) do l:Hide() end
	for _, g in ipairs(perf.guides) do g:Hide() end
	for _, gl in ipairs(perf.guideLabels) do gl:Hide() end
	for _, d in ipairs(perf.dots) do d:Hide() end

	local w, h = perf:GetWidth() - 56, perf:GetHeight() - 56
	local x0, y0 = 10, 22
	local function addGuide(idx, yVal, lo, hi, label, color)
		local y = y0 + (yVal - lo) / (hi - lo) * h
		local g = perf.guides[idx]
		if not g then
			g = perf:CreateLine(nil, "BACKGROUND")
			g:SetThickness(1)
			perf.guides[idx] = g
		end
		g:SetStartPoint("BOTTOMLEFT", perf, x0, y)
		g:SetEndPoint("BOTTOMLEFT", perf, x0 + w, y)
		g:SetColorTexture(color[1], color[2], color[3], color[4] or 0.25)
		g:Show()
		local gl = perf.guideLabels[idx]
		if not gl then
			gl = Text(perf, 9, "LEFT", { color[1], color[2], color[3] })
			perf.guideLabels[idx] = gl
		end
		gl:ClearAllPoints()
		gl:SetPoint("BOTTOMLEFT", perf, "BOTTOMLEFT", x0 + w + 4, y - 4)
		gl:SetText(label)
		gl:Show()
	end

	local function getDot(i)
		local d = perf.dots[i]
		if not d then
			d = CreateFrame("Button", nil, perf)
			d:SetSize(8, 8)
			d.tex = d:CreateTexture(nil, "OVERLAY")
			d.tex:SetSize(5, 5); d.tex:SetPoint("CENTER"); d.tex:SetColorTexture(1, 1, 1, 0)
			d:SetScript("OnEnter", function(self)
				self.tex:SetColorTexture(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3], 1)
				if not self.tip then return end
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:SetText(self.tip.head, 1, 1, 1)
				for _, ln in ipairs(self.tip.lines) do GameTooltip:AddLine(ln, 0.9, 0.88, 0.82) end
				GameTooltip:Show()
			end)
			d:SetScript("OnLeave", function(self) self.tex:SetColorTexture(1, 1, 1, 0); GameTooltip:Hide() end)
			d:SetScript("OnClick", function(self) if self.summary then H.ShowDetail(self.summary, "charts") end end)
			perf.dots[i] = d
		end
		return d
	end

	if mode == "winrate" then
		local pts = D.RollingWinRate(list, 10)
		local noun = (appMode == "mplus" or appMode == "delves") and "runs" or (appMode == "raid" and "pulls" or "matches")
		local rateWord = appMode == "mplus" and "timed rate" or (appMode == "raid" and "kill rate" or (appMode == "delves" and "clear rate" or "win rate"))
		if #pts < 2 then
			perf.title:SetText("Rolling " .. rateWord .. " (needs 2+ " .. noun .. ")")
			perf.hiText:SetText(""); perf.midText:SetText(""); perf.loText:SetText(""); perf.legend:SetText("")
			return
		end
		local step = math.max(1, math.ceil(#pts / 100))
		local sampled = {}
		for i = 1, #pts, step do sampled[#sampled + 1] = pts[i] end
		if sampled[#sampled] ~= pts[#pts] then sampled[#sampled + 1] = pts[#pts] end
		local unitWord = appMode == "pvp" and "game" or ((appMode == "mplus" or appMode == "delves") and "run" or "pull")
		perf.title:SetText(string.format("Rolling 10-%s %s (%d %s)", unitWord, rateWord, #pts, noun))
		perf.hiText:SetText("100%"); perf.midText:SetText("50%"); perf.loText:SetText("0%")
		perf.legend:SetText("Green >= 50%   ·   Red < 50%   ·   Click any point to open scoreboard")
		addGuide(1, 0.5, 0, 1, "50%", { 1, 1, 1, 0.28 })
		for i = 1, #sampled do
			local x = x0 + (i - 1) / (#sampled - 1) * w
			local y = y0 + sampled[i].rate * h
			if i >= 2 then
				local l = perf.lines[i - 1] or perf:CreateLine(nil, "ARTWORK")
				l:SetThickness(2)
				perf.lines[i - 1] = l
				local x1 = x0 + (i - 2) / (#sampled - 1) * w
				local y1 = y0 + sampled[i - 1].rate * h
				l:SetStartPoint("BOTTOMLEFT", perf, x1, y1)
				l:SetEndPoint("BOTTOMLEFT", perf, x, y)
				local up = sampled[i].rate >= 0.5
				l:SetColorTexture(up and ACCENT[1] or 0.85, up and ACCENT[2] or 0.3, up and ACCENT[3] or 0.3, 1)
				l:Show()
			end
			local d = getDot(i)
			local p0 = sampled[i]
			d.summary = p0.summary
			d.tip = {
				head = string.format("%s  ·  %s", p0.summary.boss or p0.summary.map or "?", date("%m/%d %H:%M", p0.summary.t)),
				lines = { string.format("Rolling %s: %s (%d/%d)", rateWord, Pct(p0.rate), p0.wins, p0.total), "Result: " .. ResultText(p0.summary), "Click to open scoreboard" },
			}
			d:ClearAllPoints()
			d:SetPoint("CENTER", perf, "BOTTOMLEFT", x, y)
			d:Show()
		end
		return
	end

	-- PvE numeric series (M+ Score / Key Level / DPS / HPS / Pull Length)
	if appMode ~= "pvp" then
		local raw = D.PvETrendPoints(list)
		local pts = {}
		local scoreMeta
		if mode == "score" then
			local topScore, meta = D.TopRatingSeries(raw, { field = "score", byBracket = false })
			scoreMeta = meta
			for _, pt in ipairs(topScore) do
				pts[#pts + 1] = { v = pt.score, pt = pt }
			end
		else
			for _, pt in ipairs(raw) do
				local v
				if mode == "keyLevel" then v = (pt.keyLevel and pt.keyLevel > 0) and pt.keyLevel or nil
				elseif mode == "dps" then v = (pt.dps and pt.dps > 0) and pt.dps or nil
				elseif mode == "hps" then v = (pt.hps and pt.hps > 0) and pt.hps or nil
				elseif mode == "dur" then v = (pt.summary.dur and pt.summary.dur > 0) and pt.summary.dur or nil end
				if v then pts[#pts + 1] = { v = v, pt = pt } end
			end
		end
		local label = mode == "score" and "M+ Score" or mode == "keyLevel" and (appMode == "delves" and "Delve tier" or "Key level")
			or mode == "dps" and "DPS" or mode == "hps" and "HPS" or (appMode == "raid" and "Pull length" or "Run length")
		local noun = (appMode == "mplus" or appMode == "delves") and "runs" or "pulls"
		if #pts < 2 then
			perf.title:SetText(label .. " trend (needs 2+ " .. noun .. ")")
			perf.hiText:SetText(""); perf.midText:SetText(""); perf.loText:SetText(""); perf.legend:SetText("")
			return
		end
		local step = math.max(1, math.ceil(#pts / 100))
		local sampled = {}
		for i = 1, #pts, step do sampled[#sampled + 1] = pts[i] end
		if sampled[#sampled] ~= pts[#pts] then sampled[#sampled + 1] = pts[#pts] end
		local lo, hi, peak = math.huge, -math.huge, nil
		for _, item in ipairs(sampled) do
			lo, hi = math.min(lo, item.v), math.max(hi, item.v)
			if not peak or item.v > peak then peak = item.v end
		end
		if hi == lo then hi = lo + 1 end
		local pad = mode == "keyLevel" and 1 or math.max(1, (hi - lo) * 0.08)
		lo, hi = math.max(0, lo - pad), hi + pad
		local function fmt(v)
			if mode == "keyLevel" then return "+" .. math.floor(v + 0.5) end
			if mode == "dps" or mode == "hps" then return Short(math.floor(v)) .. "/s" end
			if mode == "dur" then return Clock(math.floor(v)) end
			return tostring(math.floor(v + 0.5))
		end
		perf.title:SetText(string.format("%s trend (%d %s, peak %s)", label, #pts, noun, fmt(peak)))
		perf.hiText:SetText(fmt(hi)); perf.midText:SetText(fmt((lo + hi) / 2)); perf.loText:SetText(fmt(lo))
		local who = mode == "score" and TopSeriesLabel(scoreMeta) or nil
		perf.legend:SetText(who
			and (who .. "   ·   Hover for details · Click to open")
			or "Hover any point for details   ·   Click to open scoreboard")
		local gi = 0
		if mode == "score" then
			for _, ms in ipairs(MPLUS_MILESTONES) do
				if ms > lo and ms < hi then gi = gi + 1; addGuide(gi, ms, lo, hi, tostring(ms), { 1, 1, 1, 0.16 }) end
			end
		end
		if peak and peak > lo and peak < hi then
			gi = gi + 1
			addGuide(gi, peak, lo, hi, "Peak " .. fmt(peak), { ACCENT[1], ACCENT[2], ACCENT[3], 0.35 })
		end
		local prevX, prevY
		for i, item in ipairs(sampled) do
			local x = x0 + (i - 1) / (#sampled - 1) * w
			local y = y0 + (item.v - lo) / (hi - lo) * h
			if prevX then
				local l = perf.lines[i - 1] or perf:CreateLine(nil, "ARTWORK")
				l:SetThickness(2)
				perf.lines[i - 1] = l
				l:SetStartPoint("BOTTOMLEFT", perf, prevX, prevY)
				l:SetEndPoint("BOTTOMLEFT", perf, x, y)
				if mode == "hps" then
					l:SetColorTexture(0.28, 0.85, 0.45, 1)
				else
					local up = y >= prevY
					l:SetColorTexture(up and ACCENT[1] or 0.85, up and ACCENT[2] or 0.35, up and ACCENT[3] or 0.30, 1)
				end
				l:Show()
			end
			prevX, prevY = x, y
			local d = getDot(i)
			local pt = item.pt
			local head = string.format("%s  ·  %s", pt.boss or pt.map or "?", date("%m/%d %H:%M", pt.t))
			local tLines = { ResultText(pt.summary) .. "  ·  " .. Clock(pt.summary.dur) }
			if pt.keyLevel then
				if appMode == "delves" then
					tLines[#tLines + 1] = string.format("Tier %d", pt.keyLevel)
				else
					tLines[#tLines + 1] = string.format("Key: +%d%s", pt.keyLevel, pt.score and ("   Score: " .. pt.score) or "")
				end
			end
			if pt.dps then tLines[#tLines + 1] = "DPS: " .. Short(math.floor(pt.dps)) .. "/s" .. (pt.hps and ("   HPS: " .. Short(math.floor(pt.hps)) .. "/s") or "") end
			tLines[#tLines + 1] = "Click to open scoreboard"
			d.summary = pt.summary
			d.tip = { head = head, lines = tLines }
			d:ClearAllPoints()
			d:SetPoint("CENTER", perf, "BOTTOMLEFT", x, y)
			d:Show()
		end
		return
	end

	local raw = D.RatingPoints(list)
	local pts, topMeta = D.TopRatingSeries(raw, { field = mode, byBracket = true })
	if #pts < 2 then
		perf.title:SetText((mode == "mmr" and "MMR" or "Rating") .. " trend (needs 2+ rated matches)")
		perf.hiText:SetText(""); perf.midText:SetText(""); perf.loText:SetText(""); perf.legend:SetText("")
		return
	end
	local step = math.max(1, math.ceil(#pts / 100))
	local sampled = {}
	for i = 1, #pts, step do sampled[#sampled + 1] = pts[i] end
	if sampled[#sampled] ~= pts[#pts] then sampled[#sampled + 1] = pts[#pts] end

	local lo, hi, peak = math.huge, -math.huge, nil
	for _, pt in ipairs(sampled) do
		if (mode == "rating" or mode == "both") and pt.rating then
			lo, hi = math.min(lo, pt.rating), math.max(hi, pt.rating)
			if not peak or pt.rating > peak then peak = pt.rating end
		end
		if (mode == "mmr" or mode == "both") and pt.mmr then
			lo, hi = math.min(lo, pt.mmr), math.max(hi, pt.mmr)
			if mode == "mmr" and (not peak or pt.mmr > peak) then peak = pt.mmr end
		end
	end
	if hi == lo then hi = lo + 10 end
	local pad = math.max(10, math.floor((hi - lo) * 0.08))
	lo, hi = lo - pad, hi + pad

	perf.title:SetText(string.format("%s trend (%d matches%s)",
		mode == "both" and "Rating & MMR" or (mode == "mmr" and "MMR" or "Rating"), #pts, peak and (", peak " .. peak) or ""))
	perf.hiText:SetText(math.floor(hi))
	perf.midText:SetText(math.floor((lo + hi) / 2))
	perf.loText:SetText(math.floor(lo))
	local who = TopSeriesLabel(topMeta)
	if mode == "both" then
		perf.legend:SetText("|cff" .. SUI.ACCENT_HEX .. "Rating|r · |cff5aaaffMMR|r"
			.. (who and ("  ·  " .. who) or "  ·  Click any point to open match"))
	else
		perf.legend:SetText(who
			and (who .. "   ·   Hover for details · Click to open")
			or "Hover any point for details   ·   Click to open match")
	end

	local gi = 0
	for _, ms in ipairs(MILESTONES) do
		if ms > lo and ms < hi then
			gi = gi + 1
			addGuide(gi, ms, lo, hi, tostring(ms), { 1, 1, 1, 0.16 })
		end
	end
	if peak and peak > lo and peak < hi then
		gi = gi + 1
		addGuide(gi, peak, lo, hi, "Peak " .. peak, { ACCENT[1], ACCENT[2], ACCENT[3], 0.35 })
	end

	local prevRx, prevRy, prevMx, prevMy
	local l1i, l2i = 0, 0
	for i, pt in ipairs(sampled) do
		local x = x0 + (i - 1) / (#sampled - 1) * w
		local yDot
		if (mode == "rating" or mode == "both") and pt.rating then
			local y = y0 + (pt.rating - lo) / (hi - lo) * h
			yDot = y
			if prevRx then
				l1i = l1i + 1
				local l = perf.lines[l1i] or perf:CreateLine(nil, "ARTWORK")
				l:SetThickness(2)
				perf.lines[l1i] = l
				l:SetStartPoint("BOTTOMLEFT", perf, prevRx, prevRy)
				l:SetEndPoint("BOTTOMLEFT", perf, x, y)
				if mode == "both" then
					l:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
				else
					local up = y >= prevRy
					l:SetColorTexture(up and ACCENT[1] or 0.85, up and ACCENT[2] or 0.3, up and ACCENT[3] or 0.3, 1)
				end
				l:Show()
			end
			prevRx, prevRy = x, y
		end
		if (mode == "mmr" or mode == "both") and pt.mmr then
			local y = y0 + (pt.mmr - lo) / (hi - lo) * h
			if not yDot then yDot = y end
			if prevMx then
				l2i = l2i + 1
				local l = perf.lines2[l2i] or perf:CreateLine(nil, "ARTWORK")
				l:SetThickness(mode == "both" and 1.5 or 2)
				perf.lines2[l2i] = l
				l:SetStartPoint("BOTTOMLEFT", perf, prevMx, prevMy)
				l:SetEndPoint("BOTTOMLEFT", perf, x, y)
				l:SetColorTexture(0.35, 0.67, 1.0, mode == "both" and 0.85 or 1)
				l:Show()
			end
			prevMx, prevMy = x, y
		end
		if yDot then
			local d = getDot(i)
			local tLines = { ResultText(pt.summary) }
			if pt.rating then tLines[#tLines + 1] = "Rating: " .. pt.rating .. (pt.delta and (" (" .. Signed(pt.delta) .. ")") or "") end
			if pt.mmr then tLines[#tLines + 1] = "MMR: " .. pt.mmr end
			tLines[#tLines + 1] = "Click to open match"
			d.summary = pt.summary
			d.tip = { head = string.format("%s  ·  %s", pt.map or "?", date("%m/%d %H:%M", pt.t)), lines = tLines }
			d:ClearAllPoints()
			d:SetPoint("CENTER", perf, "BOTTOMLEFT", x, yDot)
			d:Show()
		end
	end
end

local MOM_LABELS = {
	pvp = { "1st game", "After win", "After loss", "2+ losses" },
	mplus = { "1st key", "After timed", "After deplete", "2+ depletes" },
	raid = { "1st pull", "After kill", "After wipe", "2+ wipes" },
	delves = { "1st run", "After clear", "After wipe", "2+ wipes" },
}
local HOF_FILTERS = {
	pvp = { { "all", "All", 44 }, { "blitzAll", "Blitz", 60 }, { "shuffleAll", "Shuffle", 60 }, { "arena", "Arena", 60 } },
	raid = { { "all", "All", 44 }, { "raid-mythic", "Mythic", 58 }, { "raid-heroic", "Heroic", 58 }, { "raid-normal", "Normal", 58 } },
	delves = { { "all", "All", 44 }, { "delve-qq", "?? Boss", 62 }, { "delve-q", "? Boss", 56 }, { "delve", "Delves", 58 } },
	mplus = {},
}

function H.RenderCharts()
	local p = win and win.charts
	if not p then return end
	local appMode = CurrentMode()
	DrawPerfChart(p.perf, filtered)

	-- Momentum & Sessions
	local mLbls = MOM_LABELS[appMode] or MOM_LABELS.pvp
	p.sess.subTitle:SetText(appMode == "mplus" and "Recent M+ sessions (45m+ gap  ·  click to view runs)"
		or appMode == "raid" and "Recent raid nights (45m+ gap  ·  click to view pulls)"
		or appMode == "delves" and "Recent Delve sessions (45m+ gap  ·  click to view runs)"
		or "Recent sessions (45m+ gap  ·  click to view matches)")
	local mom = D.Momentum(filtered)
	for i, box in ipairs(p.sess.momBoxes) do
		box.lbl:SetText(mLbls[i] or "")
		local b = mom[box.key]
		if b and b.winRate then
			box.val:SetText(Pct(b.winRate))
			local good = b.winRate >= 0.5
			box.val:SetTextColor(good and 0.40 or 1.0, good and 0.95 or 0.42, good and 0.45 or 0.38)
		else
			box.val:SetText("-")
			box.val:SetTextColor(0.55, 0.53, 0.48)
		end
	end
	local sessions = D.Sessions(filtered)
	for i, r in ipairs(p.sess.rows) do
		local s = sessions[i]
		if s then
			r.sessData = s
			r.when:SetText(date("%m/%d %H:%M", s.startT))
			r.wl:SetText(string.format("%d-%d (%s)", s.w, s.l, Pct(s.winRate)))
			r.net:SetText((appMode ~= "raid" and appMode ~= "delves" and s.rated > 0 and s.net ~= 0) and Signed(s.net) or "")
			local mins = math.max(1, math.floor((s.span or 0) / 60 + 0.5))
			r.span:SetText(mins >= 60 and string.format("%dh %dm", math.floor(mins / 60), mins % 60) or (mins .. "m"))
			local unit = (appMode == "mplus" or appMode == "delves") and " runs" or (appMode == "raid" and " pulls" or "g")
			r.q:SetText((appMode == "pvp" and s.avgQueue) and ("Q " .. Clock(math.floor(s.avgQueue))) or (s.games .. unit))
			r:Show()
		else
			r.sessData = nil
			r:Hide()
		end
	end

	-- Full-width bottom showcase: adapts buttons and panels per mode (PvP / Mythic+ / Raid / Delves)
	local dmode = view.distMode or "auto"
	if dmode == "auto" then dmode = "records" end
	if (appMode == "raid" or appMode == "delves") and dmode == "shuffle" then dmode = "maps" end

	-- Re-label & position the showcase switcher buttons cleanly for the active mode
	local bMaps, bShuf, bHeat, bRecs = p.dist.btnMaps, p.dist.btnShuffle, p.dist.btnHeat, p.dist.btnRecords
	if appMode == "mplus" then
		bMaps.text:SetText("Dungeon Matrix"); bMaps:SetWidth(112); bMaps:Show()
		bShuf.text:SetText("Key Levels"); bShuf:SetWidth(84); bShuf:Show()
		bShuf:ClearAllPoints(); bShuf:SetPoint("RIGHT", bMaps, "LEFT", -4, 0)
		bHeat:ClearAllPoints(); bHeat:SetPoint("RIGHT", bShuf, "LEFT", -4, 0)
		bRecs:ClearAllPoints(); bRecs:SetPoint("RIGHT", bHeat, "LEFT", -4, 0)
	elseif appMode == "raid" then
		bMaps.text:SetText("Boss Progress"); bMaps:SetWidth(104); bMaps:Show()
		bShuf:Hide()
		bHeat:ClearAllPoints(); bHeat:SetPoint("RIGHT", bMaps, "LEFT", -4, 0)
		bRecs:ClearAllPoints(); bRecs:SetPoint("RIGHT", bHeat, "LEFT", -4, 0)
	elseif appMode == "delves" then
		bMaps.text:SetText("Nemesis Bosses"); bMaps:SetWidth(114); bMaps:Show()
		bShuf:Hide()
		bHeat:ClearAllPoints(); bHeat:SetPoint("RIGHT", bMaps, "LEFT", -4, 0)
		bRecs:ClearAllPoints(); bRecs:SetPoint("RIGHT", bHeat, "LEFT", -4, 0)
	else
		bMaps.text:SetText("Blitz Maps"); bMaps:SetWidth(80); bMaps:Show()
		bShuf.text:SetText("Shuffle Stats"); bShuf:SetWidth(92); bShuf:Show()
		bShuf:ClearAllPoints(); bShuf:SetPoint("RIGHT", bMaps, "LEFT", -4, 0)
		bHeat:ClearAllPoints(); bHeat:SetPoint("RIGHT", bShuf, "LEFT", -4, 0)
		bRecs:ClearAllPoints(); bRecs:SetPoint("RIGHT", bHeat, "LEFT", -4, 0)
	end
	bRecs:SetSelected(dmode == "records")
	bHeat:SetSelected(dmode == "heat")
	bShuf:SetSelected(dmode == "shuffle")
	bMaps:SetSelected(dmode == "maps")

	local function ListForBracket(bracketKey)
		if not bracketKey or bracketKey == "all" then return filtered end
		local base = CurrentFilter()
		base.bracket = bracketKey
		return D.Filter(D.summaries, base)
	end

	p.dist.records:SetShown(dmode == "records")
	p.dist.heat:SetShown(dmode == "heat")
	p.dist.shuf:SetShown(dmode == "shuffle" and appMode == "pvp")
	p.dist.keys:SetShown(dmode == "shuffle" and appMode == "mplus")
	p.dist.maps:SetShown(dmode == "maps" and appMode ~= "mplus")
	if p.dist.matrix then p.dist.matrix:SetShown(dmode == "maps" and appMode == "mplus") end

	if dmode == "records" then
		local hofDefs = HOF_FILTERS[appMode] or {}
		local hofB = view.hofBracket or "all"
		local hofValid = hofB == "all"
		for _, d in ipairs(hofDefs) do if d[1] == hofB then hofValid = true break end end
		if not hofValid then hofB = "all"; view.hofBracket = "all" end
		local titleLbl = appMode == "mplus" and "Mythic+ Hall of Fame (click any card)"
			or appMode == "raid" and "Raid Hall of Fame (click any card)"
			or appMode == "delves" and "Delves Hall of Fame (click any card)"
			or "Hall of Fame (click any card)"
		p.dist.title:SetText(titleLbl)
		local rc = p.dist.records
		local bx = (appMode == "raid" or appMode == "delves") and 248 or 226
		rc.bracketBtns = {}
		for i, slot in ipairs(rc.bracketSlots) do
			local def = hofDefs[i]
			if def then
				slot.bracketKey = def[1]
				rc.bracketBtns[def[1]] = slot
				slot.text:SetText(def[2])
				slot:SetWidth(def[3])
				slot:ClearAllPoints()
				slot:SetPoint("TOPLEFT", bx, -4)
				slot:SetSelected(def[1] == hofB)
				slot:Show()
				bx = bx + def[3] + 4
			else
				slot:Hide()
			end
		end
		local srcList = #hofDefs > 0 and ListForBracket(hofB) or filtered
		local list = D.PersonalRecords(srcList, SpecName, appMode)
		rc.empty:SetText(#list == 0 and ("No personal records in this " .. (appMode == "mplus" and "Mythic+" or appMode == "raid" and "Raid" or appMode == "delves" and "Delves" or "bracket/") .. " filter.") or "")
		for i, c in ipairs(rc.cards) do
			local rec = list[i]
			if rec then
				local tc = (rc.HOF_COLORS and rc.HOF_COLORS[rec.tier]) or ACCENT
				local isGold = rec.tier == "gold"
				c.summary, c.recLabel, c.tierCol, c.isGold = rec.summary, rec.label, tc, isGold
				c.stripe:SetColorTexture(tc[1], tc[2], tc[3], 1)
				c.glow:SetShown(isGold)
				if isGold then
					c.bg:SetColorTexture(0.15, 0.13, 0.08, 1)
					SUI.SetBorderColor(c, 0.85, 0.68, 0.20, 0.85)
					c.val:SetTextColor(1.00, 0.90, 0.45)
				else
					c.bg:SetColorTexture(0.11, 0.10, 0.08, 1)
					SUI.SetBorderColor(c, 0, 0, 0, 1)
					c.val:SetTextColor(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3])
				end
				c.lbl:SetTextColor(tc[1], tc[2], tc[3])
				c.lbl:SetText((isGold and StarIcon(11) or "") .. rec.label)
				c.val:SetText(rec.value)
				c.sub:SetText(rec.sub)
				local sinfo = rec.spec and SpecInfo(rec.spec)
				if sinfo and sinfo.icon then
					c.iconBox.tex:SetTexture(sinfo.icon)
					c.iconBox:Show()
				else
					c.iconBox:Hide()
				end
				c:Show()
			else
				c.summary = nil
				c:Hide()
			end
		end
	elseif dmode == "heat" then
		local rateName = appMode == "mplus" and "Timed rate" or (appMode == "raid" and "Kill rate" or (appMode == "delves" and "Clear rate" or "Win rate"))
		p.dist.title:SetText(rateName .. " by day & time of day (click a cell to filter by day)")
		local grid = D.Heatmap(filtered)
		for d = 0, 6 do
			for b = 1, 6 do
				local cell = p.dist.heat.cells[d][b]
				local data = grid[d][b]
				cell.data = data
				local r, g, bl, a = HeatColor(data.winRate, data.games)
				cell.bg:SetColorTexture(r, g, bl, a)
				if data.games > 0 then
					cell.txt:SetText(Pct(data.winRate))
					cell.cnt:SetText(data.games .. ((appMode == "mplus" or appMode == "delves") and "r" or appMode == "raid" and "p" or "g"))
				else
					cell.txt:SetText("")
					cell.cnt:SetText("")
				end
			end
		end
	elseif dmode == "shuffle" and appMode == "mplus" then
		local kd = D.KeyLevelDist(filtered)
		local agg = D.Aggregate(filtered)
		local abndTitle = kd.abandoned > 0 and " vs |cffffaa44Abandoned|r" or ""
		p.dist.title:SetText(string.format("Mythic+ Key Levels (%d runs  ·  |cff55ff55Timed|r vs |cffff5555Depleted|r%s)", kd.total, abndTitle))
		local ks = p.dist.keys
		-- show up to the highest 10 key levels played
		local lvls = kd.levels
		local startIdx = math.max(1, #lvls - 9)
		local maxT = 0
		for idx = startIdx, #lvls do if lvls[idx].total > maxT then maxT = lvls[idx].total end end
		ks.empty:SetText(kd.total == 0 and "No Mythic+ runs in current filter." or "")
		for i = 1, 10 do
			local slot = ks.bars[i]
			local entry = lvls[startIdx + i - 1]
			if entry and maxT > 0 then
				local totalH = math.max(10, math.floor(144 * (entry.total / maxT)))
				local tH = entry.timed > 0 and math.max(4, math.floor(totalH * (entry.timed / entry.total) + 0.5)) or 0
				local dH = entry.depleted > 0 and math.max(4, math.floor(totalH * (entry.depleted / entry.total) + 0.5)) or 0
				local aH = (entry.abandoned or 0) > 0 and math.max(4, totalH - tH - dH) or 0
				if aH == 0 and dH > 0 then dH = math.max(4, totalH - tH) end
				if tH > 0 then
					slot.timed:SetHeight(tH)
					slot.timed:Show()
				else
					slot.timed:Hide()
				end
				if dH > 0 then
					slot.dep:ClearAllPoints()
					slot.dep:SetPoint("BOTTOMLEFT", slot.x, 86 + tH)
					slot.dep:SetHeight(dH)
					slot.dep:Show()
				else
					slot.dep:Hide()
				end
				if aH > 0 then
					slot.abnd:ClearAllPoints()
					slot.abnd:SetPoint("BOTTOMLEFT", slot.x, 86 + tH + dH)
					slot.abnd:SetHeight(aH)
					slot.abnd:Show()
				else
					slot.abnd:Hide()
				end
				slot.cnt:ClearAllPoints()
				slot.cnt:SetPoint("BOTTOMLEFT", slot.x - 8, 88 + tH + dH + aH)
				slot.cnt:SetText(string.format("%d/%d", entry.timed, entry.total))
				slot.lbl:SetText("+" .. entry.level)
			else
				slot.timed:Hide()
				slot.dep:Hide()
				slot.abnd:Hide()
				slot.cnt:SetText("")
				slot.lbl:SetText("")
			end
		end
		local vals = {
			timedRate = kd.timedRate and string.format("%.0f%% (%d/%d)", kd.timedRate * 100, kd.timed, kd.total) or "-",
			bestKey = kd.bestKey and ("+" .. kd.bestKey) or "-",
			avgKey = kd.avgKey and string.format("+%.1f", kd.avgKey) or "-",
			avgDeaths = kd.avgDeaths and string.format("%.1f", kd.avgDeaths) or "-",
			zeroDeath = kd.total > 0 and tostring(kd.zeroDeath) or "-",
			avgDur = agg.avgDur and Clock(math.floor(agg.avgDur)) or "-",
		}
		for _, box in ipairs(ks.statBoxes) do box.val:SetText(vals[box.key] or "-") end
	elseif dmode == "shuffle" then
		local shufList = ListForBracket("shuffleAll")
		local distData = D.ShuffleDist(shufList)
		local agg = D.Aggregate(shufList)
		p.dist.title:SetText("Solo Shuffle Stats (" .. distData.total .. " lobbies)")
		local sh = p.dist.shuf
		local maxC = 0
		for i = 0, 6 do if distData.counts[i] > maxC then maxC = distData.counts[i] end end
		sh.empty:SetText(distData.total == 0 and "No Solo Shuffle matches in current filter." or "")
		for i = 0, 6 do
			local slot = sh.bars[i]
			local c = distData.counts[i]
			if maxC > 0 and c > 0 then
				local bh = math.max(8, math.floor(144 * (c / maxC)))
				slot.bar:SetHeight(bh)
				slot.bar:Show()
				slot.cnt:ClearAllPoints()
				slot.cnt:SetPoint("BOTTOMLEFT", slot.x - 8, 88 + bh)
				slot.cnt:SetText(string.format("%d (%.0f%%)", c, c / distData.total * 100))
			else
				slot.bar:Hide()
				slot.cnt:SetText("")
			end
		end
		local pos = distData.counts[4] + distData.counts[5] + distData.counts[6]
		local even = distData.counts[3]
		local neg = distData.counts[0] + distData.counts[1] + distData.counts[2]
		local sumR = 0
		for i = 1, 6 do sumR = sumR + i * distData.counts[i] end
		local vals = {
			pos = distData.total > 0 and string.format("%.0f%% (%d)", pos / distData.total * 100, pos) or "-",
			even = distData.total > 0 and string.format("%.0f%% (%d)", even / distData.total * 100, even) or "-",
			neg = distData.total > 0 and string.format("%.0f%% (%d)", neg / distData.total * 100, neg) or "-",
			avgR = distData.total > 0 and string.format("%.2f / 6", sumR / distData.total) or "-",
			avgQ = agg.avgQueue and Clock(math.floor(agg.avgQueue)) or "-",
			avgD = agg.avgDur and Clock(math.floor(agg.avgDur)) or "-",
		}
		for _, box in ipairs(sh.statBoxes) do box.val:SetText(vals[box.key] or "-") end
	elseif appMode == "mplus" then
		p.dist.title:SetText("8-Dungeon Season Matrix (lowest key flagged PUSH  ·  click to view runs)")
		local includeRot = (filters.season == "current" or filters.season == nil or filters.season == LatestSeason()) and not filters.map
		local mrows = D.MPlusDungeonMatrix(filtered, includeRot)
		local mx = p.dist.matrix
		mx.empty:SetText(#mrows == 0 and "No Mythic+ dungeons in current filter." or "")
		for i, c in ipairs(mx.cards) do
			local row = mrows[i]
			if row then
				c.mapName = row.runs > 0 and row.map or nil
				c.name:SetText(row.map)
				c.pushTag:SetText(row.isLowest and "|cffffcc33PUSH|r" or "")
				if row.bestTimed then
					local u = row.bestTimed.upgrade and row.bestTimed.upgrade > 0 and (" (+" .. row.bestTimed.upgrade .. ")") or ""
					c.best:SetText(string.format("|cff55ff55+%d%s|r", row.bestTimed.level, u))
					c.stripe:SetColorTexture(row.isLowest and 1.0 or 0.25, row.isLowest and 0.78 or 0.75, row.isLowest and 0.22 or 0.35, 1)
				elseif row.bestDepleted then
					c.best:SetText(string.format("|cffff6666+%d Depleted|r", row.bestDepleted.level))
					c.stripe:SetColorTexture(0.85, 0.28, 0.25, 1)
				else
					c.best:SetText("|cff777777Not run|r")
					c.stripe:SetColorTexture(0.35, 0.33, 0.30, 1)
				end
				if row.runs > 0 then
					local fastStr = row.fastestTimed and ("  ·  Fast " .. Clock(row.fastestTimed)) or ""
					local deathStr = row.avgDeaths and string.format("  ·  Avg %.1f deaths", row.avgDeaths) or ""
					c.sub:SetText(string.format("%dT-%dD%s%s%s", row.timed, row.depleted,
						row.abandoned > 0 and ("-" .. row.abandoned .. "A") or "", fastStr, deathStr))
					local wr = row.timedRate or 0
					local col = wr >= 0.5 and "55ff55" or "ff6666"
					c.rate:SetText(string.format("|cff%s%s|r (%d runs)", col, Pct(row.timedRate), row.runs))
				else
					c.sub:SetText("No runs recorded yet")
					c.rate:SetText("")
				end
				local tLines = {
					row.runs > 0 and string.format("Runs: %d  (%d timed, %d depleted%s)", row.runs, row.timed, row.depleted,
						row.abandoned > 0 and (", " .. row.abandoned .. " abandoned") or "") or "No runs recorded in current filter.",
				}
				if row.bestTimed then
					tLines[#tLines + 1] = string.format("Best timed: +%d (+%d) in %s", row.bestTimed.level, math.max(1, row.bestTimed.upgrade or 1), Clock(row.bestTimed.dur))
				end
				if row.bestDepleted then
					tLines[#tLines + 1] = string.format("Highest depleted: +%d in %s", row.bestDepleted.level, Clock(row.bestDepleted.dur))
				end
				if row.avgDeaths then tLines[#tLines + 1] = string.format("Average party deaths: %.1f", row.avgDeaths) end
				if row.isLowest then tLines[#tLines + 1] = "|cffffcc33Lowest key in rotation — best score push target!|r" end
				c.tipData = { title = row.map, lines = tLines }
				c:Show()
			else
				c.mapName, c.tipData = nil, nil
				c:Hide()
			end
		end
	elseif appMode == "delves" then
		p.dist.title:SetText("Nemesis Boss Attempts (? & ??  ·  hover for breakdown · click to view pulls)")
		local brows = D.DelveBossProgress(filtered)
		p.dist.maps.empty:SetText(#brows == 0 and "No ? or ?? Nemesis boss attempts in current filter." or "")
		p.dist.maps.midLines[1]:SetShown(#brows > 0)
		p.dist.maps.midLines[2]:SetShown(#brows > 5)
		for i, r in ipairs(p.dist.maps.rows) do
			local b = brows[i]
			if b then
				r.mapName, r.drillBy, r.drillKey, r.drillBracket = nil, "boss", b.boss, b.bracket
				r.drillTip = "Click to filter Delves to this Nemesis boss"
				local colHex = b.bracket == "delve-qq" and "ffd233" or "ff9944"
				r.name:SetText(string.format("|cff%s%s|r %s (%d)", colHex, b.diffLabel, tostring(b.boss), b.attempts))
				local kr = b.killRate or 0
				r.bar:SetWidth(math.max(2, 176 * (b.kills > 0 and math.max(0.15, kr) or math.min(1, b.attempts / 25))))
				local good = b.kills > 0
				r.bar:SetColorTexture(good and 0.25 or 0.85, good and 0.68 or 0.30, good and 0.32 or 0.22, 0.85)
				r.pct:SetText(b.kills > 0 and ("|cff55ff55SLAIN|r") or (b.wipes .. "W"))
				r.pct:SetTextColor(good and 0.45 or 1.0, good and 0.95 or 0.45, good and 0.50 or 0.42)
				r.meta:SetText(b.pullsToFirstKill and ("Pull #" .. b.pullsToFirstKill) or (b.attempts .. " pulls"))
				local tLines = {
					string.format("%s Boss  ·  %d attempts (%d kills, %d wipes)", b.diffLabel, b.attempts, b.kills, b.wipes),
				}
				if b.pullsToFirstKill then tLines[#tLines + 1] = "First kill on attempt #" .. b.pullsToFirstKill end
				if b.fastestKill then tLines[#tLines + 1] = "Fastest kill: " .. Clock(b.fastestKill) end
				if b.longestWipe then tLines[#tLines + 1] = "Longest wipe: " .. Clock(b.longestWipe) end
				if b.bestDPS or b.bestHPS then
					local p1 = b.bestDPS and ("Best DPS: " .. Short(math.floor(b.bestDPS)) .. "/s") or ""
					local p2 = b.bestHPS and ("Best HPS: " .. Short(math.floor(b.bestHPS)) .. "/s") or ""
					tLines[#tLines + 1] = (p1 ~= "" and p2 ~= "") and (p1 .. "   ·   " .. p2) or (p1 ~= "" and p1 or p2)
				end
				r.tipData = { title = b.diffLabel .. " " .. tostring(b.boss), lines = tLines }
				r:Show()
			else
				r.mapName, r.drillBy, r.drillKey, r.drillBracket, r.drillTip, r.tipData = nil, nil, nil, nil, nil, nil
				r:Hide()
			end
		end
	elseif appMode == "raid" then
		p.dist.title:SetText("Raid Boss Progress (hover for fastest kill & best DPS/HPS · click to view pulls)")
		local brows = D.BossProgress(filtered)
		p.dist.maps.empty:SetText(#brows == 0 and "No raid pulls in current filter." or "")
		p.dist.maps.midLines[1]:SetShown(#brows > 0)
		p.dist.maps.midLines[2]:SetShown(#brows > 5)
		for i, r in ipairs(p.dist.maps.rows) do
			local b = brows[i]
			if b then
				r.mapName, r.drillBy, r.drillKey, r.drillBracket = nil, "boss", b.boss, nil
				r.drillTip = "Click to filter Raid pulls to this boss"
				r.name:SetText(string.format("%s (%d)", tostring(b.boss), b.pulls))
				local kr = b.killRate or 0
				r.bar:SetWidth(math.max(2, 176 * kr))
				local good = b.kills > 0
				r.bar:SetColorTexture(good and 0.25 or 0.78, good and 0.68 or 0.25, good and 0.32 or 0.22, 0.85)
				r.pct:SetText(Pct(b.killRate))
				r.pct:SetTextColor(good and 0.45 or 1.0, good and 0.95 or 0.45, good and 0.50 or 0.42)
				r.meta:SetText(string.format("%dK-%dW", b.kills, b.wipes))
				local tLines = {
					string.format("%s  ·  %d kills, %d wipes (%s)", b.raid or "Raid", b.kills, b.wipes, Pct(b.killRate)),
				}
				if b.fastestKill then tLines[#tLines + 1] = "Fastest kill: " .. Clock(b.fastestKill) end
				if b.avgDur then tLines[#tLines + 1] = "Avg pull length: " .. Clock(math.floor(b.avgDur)) end
				if b.bestDPS or b.bestHPS then
					local p1 = b.bestDPS and ("Best DPS: " .. Short(math.floor(b.bestDPS)) .. "/s") or ""
					local p2 = b.bestHPS and ("Best HPS: " .. Short(math.floor(b.bestHPS)) .. "/s") or ""
					tLines[#tLines + 1] = (p1 ~= "" and p2 ~= "") and (p1 .. "   ·   " .. p2) or (p1 ~= "" and p1 or p2)
				end
				r.tipData = { title = tostring(b.boss), lines = tLines }
				r:Show()
			else
				r.mapName, r.drillBy, r.drillKey, r.tipData = nil, nil, nil, nil
				r:Hide()
			end
		end
	else
		p.dist.title:SetText("Blitz Maps (hover for Horde/Alliance split · click to view matches)")
		local blitzList = ListForBracket("blitzAll")
		local mrows = D.Group(blitzList, "map")
		-- Horde vs Alliance breakdown per map for rich tooltips
		local sideMap = {}
		for _, g in ipairs(D.Group(blitzList, "mapFaction")) do sideMap[g.key] = g end
		p.dist.maps.empty:SetText(#mrows == 0 and "No Blitz matches in current filter." or "")
		p.dist.maps.midLines[1]:SetShown(#mrows > 0)
		p.dist.maps.midLines[2]:SetShown(#mrows > 5)
		for i, r in ipairs(p.dist.maps.rows) do
			local g = mrows[i]
			if g then
				r.mapName, r.drillBy, r.drillKey, r.drillBracket = g.key, "map", g.key, nil
				r.drillTip = "Click to filter Matches to this map"
				r.name:SetText(string.format("%s (%d)", tostring(g.key), g.games))
				local wr = g.winRate or 0
				r.bar:SetWidth(math.max(2, 176 * wr))
				local good = wr >= 0.5
				r.bar:SetColorTexture(good and 0.25 or 0.75, good and 0.68 or 0.25, good and 0.32 or 0.22, 0.85)
				r.pct:SetText(Pct(g.winRate))
				r.pct:SetTextColor(good and 0.45 or 1.0, good and 0.95 or 0.45, good and 0.50 or 0.42)
				local netStr = g.avgNet and (" " .. Signed(math.floor(g.avgNet + 0.5))) or ""
				r.meta:SetText(string.format("%d-%d%s", g.w, g.l, netStr))
				local tLines = {
					string.format("Record: %dW-%dL (%s)  ·  Avg CR: %s", g.w, g.l, Pct(g.winRate), g.avgNet and Signed(math.floor(g.avgNet + 0.5)) or "-"),
				}
				local hSide = sideMap[tostring(g.key) .. " - Horde"]
				local aSide = sideMap[tostring(g.key) .. " - Alliance"]
				if hSide or aSide then
					local hStr = hSide and string.format("|cffff5555Horde|r %s (%d-%d)", Pct(hSide.winRate), hSide.w, hSide.l) or "|cffff5555Horde|r -"
					local aStr = aSide and string.format("|cff5599ffAlliance|r %s (%d-%d)", Pct(aSide.winRate), aSide.w, aSide.l) or "|cff5599ffAlliance|r -"
					tLines[#tLines + 1] = hStr .. "   ·   " .. aStr
				end
				if g.avgDur then tLines[#tLines + 1] = "Avg length: " .. Clock(math.floor(g.avgDur)) end
				if g.avgDmg or g.avgHeal then
					tLines[#tLines + 1] = string.format("Avg damage: %s   ·   Avg healing: %s", Short(g.avgDmg and math.floor(g.avgDmg)), Short(g.avgHeal and math.floor(g.avgHeal)))
				end
				r.tipData = { title = tostring(g.key), lines = tLines }
				r:Show()
			else
				r.mapName, r.drillBy, r.drillKey, r.tipData = nil, nil, nil, nil
				r:Hide()
			end
		end
	end
	H.UpdateCount()
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local PERIOD_LABEL = { ["30"] = "Last 30d", ["7"] = "Last 7d", today = "Last 24h" }
local RESULT_LABEL_BY_MODE = {
	pvp = { W = "Wins", L = "Losses" },
	mplus = { NO_A = "No abandoned", W = "Timed", L = "Depleted", A = "Abandoned" },
	raid = { W = "Kills", L = "Wipes" },
	delves = { W = "Clears / Kills", L = "Wipes / Fails" },
}

local function ActiveFilterList()
	local m = CurrentMode()
	local list = {}
	if m == "mplus" and filters.keyMin then
		list[#list + 1] = { label = "Key: +" .. filters.keyMin .. "+", clear = function() filters.keyMin = nil end }
	elseif filters.bracket then
		local lbl = filters.bracket
		for _, b in ipairs(PrimaryFilterItems()) do if b[1] == filters.bracket then lbl = b[2] break end end
		list[#list + 1] = { label = ((m == "raid" or m == "delves") and "Diff: " or "Bracket: ") .. lbl, clear = function() filters.bracket = nil end }
	end
	if m == "mplus" and filters.affix then
		list[#list + 1] = { label = "Affix: " .. D.AffixName(filters.affix), clear = function() filters.affix = nil end }
	end
	if filters.map then
		local mapWord = m == "mplus" and "Dungeon: " or (m == "raid" and "Raid: " or (m == "delves" and "Delve: " or "Map: "))
		list[#list + 1] = { label = mapWord .. filters.map, clear = function() filters.map = nil end }
	end
	if filters.boss then
		list[#list + 1] = { label = "Boss: " .. filters.boss, clear = function() filters.boss = nil end }
	end
	if filters.char then
		local short = filters.char:match("^([^-]+)") or filters.char
		list[#list + 1] = { label = "Char: " .. short, clear = function() filters.char = nil end }
	end
	if filters.role then
		local rlbl = filters.role == "TANK" and "Tank" or filters.role == "HEALER" and "Healer" or "DPS"
		list[#list + 1] = { label = "Role: " .. rlbl, clear = function() filters.role = nil end }
	end
	if filters.spec then
		list[#list + 1] = { label = "Spec: " .. SpecName(filters.spec), clear = function() filters.spec = nil end }
	end
	if filters.season then
		local sl
		if filters.season == "current" then
			local latest = LatestSeason()
			sl = latest and ("Current: " .. D.SeasonName(latest, m)) or "This season"
		else
			sl = D.SeasonName(filters.season, m)
		end
		list[#list + 1] = { label = sl, clear = function() filters.season = nil end }
	end
	if filters.period and filters.period ~= "all" then
		list[#list + 1] = { label = PERIOD_LABEL[filters.period] or filters.period, clear = function() filters.period = "all" end }
	end
	if filters.result then
		local rmap = RESULT_LABEL_BY_MODE[m] or RESULT_LABEL_BY_MODE.pvp
		list[#list + 1] = { label = rmap[filters.result] or filters.result, clear = function() filters.result = nil end }
	end
	if filters.starred then
		list[#list + 1] = { label = "Starred", clear = function() filters.starred = nil end }
	end
	if filters.search and filters.search ~= "" then
		list[#list + 1] = { label = 'Search: "' .. filters.search .. '"', clear = function()
			filters.search = ""
			if win and win.search then win.search:SetText("") end
		end }
	end
	if filters.drillLabel then
		list[#list + 1] = { label = filters.drillLabel, clear = function()
			filters.drillBy, filters.drillKey, filters.drillLabel = nil, nil, nil
		end }
	end
	if filters.sessionLabel then
		list[#list + 1] = { label = filters.sessionLabel, clear = function()
			filters.tMin, filters.tMax, filters.sessionLabel = nil, nil, nil
		end }
	end
	return list
end

local function RenderActiveFilters()
	local ab = win and win.activeBar
	if not ab then return end
	local active = ActiveFilterList()
	local hasAny = #active > 0
	if win.clearFilters then win.clearFilters:SetSelected(hasAny) end
	ab.empty:SetShown(not hasAny)
	ab.prefix:SetShown(hasAny)
	for _, chip in ipairs(ab.chips) do chip:Hide() end
	if not hasAny then return end
	local x = 76
	local maxX = CurrentMode() == "mplus" and (WIN_W - 284) or (WIN_W - 28)
	for i, item in ipairs(active) do
		local chip = ab.chips[i]
		if not chip then
			chip = FlatButton(ab, "", 120, function(self)
				if self.clearFn then
					self.clearFn()
					view.offset = 0
					Refresh()
				end
			end)
			chip:SetHeight(18)
			chip:SetSelected(true)
			chip:HookScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
				GameTooltip:SetText("Click to remove this filter", ACCENT[1], ACCENT[2], ACCENT[3])
				GameTooltip:Show()
			end)
			chip:HookScript("OnLeave", function() GameTooltip:Hide() end)
			ab.chips[i] = chip
		end
		local txt = item.label .. "  x"
		local w = math.min(240, math.max(66, #txt * 6.5 + 16))
		if x + w > maxX then break end
		chip.clearFn = item.clear
		chip.text:SetText(txt)
		chip:SetSize(w, 18)
		chip:ClearAllPoints()
		chip:SetPoint("LEFT", ab, "LEFT", x, 0)
		chip:Show()
		x = x + w + 6
	end
end

function Refresh()
	if not (win and win:IsShown()) then return end
	local m = CurrentMode()
	filtered = D.Filter(D.summaries, CurrentFilter())
	view.offset = math.min(view.offset, math.max(0, #filtered - LIST_ROWS))
	if win.modeBtns then
		for k, b in pairs(win.modeBtns) do
			local active = (k == m)
			b:SetSelected(active)
			if active then
				b.bg:SetColorTexture(ACCENT[1] * 0.34, ACCENT[2] * 0.38, ACCENT[3] * 0.12, 1)
				SUI.SetBorderColor(b, ACCENT[1], ACCENT[2], ACCENT[3], 1)
				b.text:SetTextColor(1, 0.98, 0.90)
			else
				b.bg:SetColorTexture(0.09, 0.08, 0.06, 0.95)
				SUI.SetBorderColor(b, 0.22, 0.19, 0.16, 0.8)
				b.text:SetTextColor(0.76, 0.74, 0.68)
			end
		end
	end
	if win.tabMatches then
		win.tabMatches.text:SetText(m == "mplus" and "Runs" or (m == "raid" and "Bosses" or (m == "delves" and "Delves" or "Matches")))
	end
	if win.tabStats then
		win.tabStats.text:SetText(m == "mplus" and "M+ Stats" or (m == "raid" and "Raid Stats" or (m == "delves" and "Delve Stats" or "PvP Stats")))
	end
	if win.activeBar and win.activeBar.empty then
		local what = m == "mplus" and "Mythic+ runs  ·  Filters apply to Runs, M+ Stats and Charts"
			or m == "raid" and "raid pulls  ·  Filters apply to Bosses, Raid Stats and Charts"
			or m == "delves" and "Delve runs & boss pulls  ·  Filters apply to Delves, Delve Stats and Charts"
			or "PvP matches  ·  Filters apply to Matches, PvP Stats and Charts"
		win.activeBar.empty:SetText("Showing all loaded " .. what)
	end
	for _, dd in ipairs(win.dropdowns) do dd:Sync() end
	if win.starFilter then win.starFilter:SetSelected(filters.starred and true or false) end
	if win.affixDropdown then
		win.affixDropdown:SetShown(m == "mplus")
		win.affixDropdown:Sync()
	end
	if win.hideAbandonedBtn then
		win.hideAbandonedBtn:SetShown(m == "mplus")
		win.hideAbandonedBtn:SetSelected(filters.result == "NO_A")
	end
	if win.todayPill then
		local tf = CurrentFilter()
		tf.since, tf.tMin, tf.tMax = nil, nil, nil
		local td = D.TodaySummary(D.Filter(D.summaries or {}, tf))
		local txt
		if td.games == 0 then
			txt = "|cff9e9a8eLast 24h: 0|r"
		elseif m == "mplus" then
			txt = string.format("Last 24h: |cff55ff55%dT|r-|cffff5555%dD|r%s", td.w, td.l, td.a > 0 and ("-|cffffaa44" .. td.a .. "A|r") or "")
		elseif m == "raid" then
			txt = string.format("Last 24h: |cff55ff55%dK|r-|cffff5555%dW|r", td.w, td.l)
		elseif m == "delves" then
			txt = string.format("Last 24h: |cff55ff55%dW|r-|cffff5555%dL|r", td.w, td.l)
		else
			local netStr = td.rated > 0 and (" (" .. Signed(td.net) .. ")") or ""
			txt = string.format("Last 24h: |cff55ff55%dW|r-|cffff5555%dL|r%s", td.w, td.l, netStr)
		end
		win.todayPill.text:SetText(txt)
		win.todayPill:SetSelected(filters.period == "today")
	end
	RenderActiveFilters()
	if view.tab == "matches" then
		win.stats:Hide()
		if win.charts then win.charts:Hide() end
		if not win.detail:IsShown() then win.matches:Show() end
		H.RenderMatches()
	elseif view.tab == "charts" then
		win.matches:Hide()
		win.detail:Hide()
		win.stats:Hide()
		win.charts:Show()
		H.RenderCharts()
	else
		win.matches:Hide()
		win.detail:Hide()
		if win.charts then win.charts:Hide() end
		win.stats:Show()
		H.RenderStats()
	end
	win.tabMatches:SetSelected(view.tab == "matches")
	win.tabStats:SetSelected(view.tab == "stats")
	if win.tabCharts then win.tabCharts:SetSelected(view.tab == "charts") end
end
H.Refresh = Refresh

local function CreateWindow()
	local w = CreateFrame("Frame", "StinkieUI_MatchHistory", UIParent)
	w:SetSize(WIN_W, WIN_H)
	w:SetPoint("CENTER")
	w:SetFrameStrata("HIGH")
	w:SetClampedToScreen(true)
	w:EnableMouse(true)
	w:SetMovable(true)
	w:RegisterForDrag("LeftButton")
	-- size and place are remembered (StinkieUIMatchHistory.window)
	local saved = D.Archive().window or {}
	D.Archive().window = saved
	w:SetScale(saved.scale or 1)
	if saved.point then
		w:ClearAllPoints()
		w:SetPoint(saved.point[1], UIParent, saved.point[1], saved.point[2], saved.point[3])
	end
	w:SetScript("OnDragStart", w.StartMoving)
	w:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		saved.point = SUI.CalculatePoint(self)
		if saved.point then
			self:ClearAllPoints()
			self:SetPoint(saved.point[1], UIParent, saved.point[1], saved.point[2], saved.point[3])
		end
	end)
	-- drag the bottom-right corner to resize
	local grip = CreateFrame("Button", nil, w)
	grip:SetSize(18, 18)
	grip:SetPoint("BOTTOMRIGHT", -2, 2)
	grip:SetFrameLevel(w:GetFrameLevel() + 20)
	for i = 1, 3 do
		local t = grip:CreateTexture(nil, "OVERLAY")
		t:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.8)
		t:SetSize(i * 5, 1)
		t:SetPoint("BOTTOMRIGHT", 0, (i - 1) * 5)
	end
	grip:SetScript("OnMouseDown", function(self)
		local x = GetCursorPosition()
		self.startX, self.startScale = x, w:GetScale()
		self.startW = w:GetWidth() * w:GetEffectiveScale()
		self:SetScript("OnUpdate", function()
			local cx = GetCursorPosition()
			local scale = self.startScale * (self.startW + (cx - self.startX)) / self.startW
			scale = math.max(0.6, math.min(1.8, scale))
			w:SetScale(scale)
		end)
	end)
	grip:SetScript("OnMouseUp", function(self)
		self:SetScript("OnUpdate", nil)
		saved.scale = math.floor(w:GetScale() * 100 + 0.5) / 100
		saved.point = SUI.CalculatePoint(w)
	end)
	grip:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
	grip:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Drag to resize")
		GameTooltip:Show()
	end)
	grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
	Flat(w, BRAND.bg[1], BRAND.bg[2], BRAND.bg[3], 0.97)
	SUI.CreateBackdrop(w, 0)
	table.insert(UISpecialFrames, "StinkieUI_MatchHistory")

	local band = CreateFrame("Frame", nil, w)
	band:SetPoint("TOPLEFT"); band:SetPoint("TOPRIGHT"); band:SetHeight(HEAD_H)
	Flat(band, BRAND.plumDark[1], BRAND.plumDark[2], BRAND.plumDark[3], 1)
	local logo = band:CreateTexture(nil, "ARTWORK")
	logo:SetSize(HEAD_H - 10, HEAD_H - 10)
	logo:SetPoint("LEFT", 8, 0)
	logo:SetTexture(SUI.MEDIA.logo, "CLAMP", "CLAMP", "TRILINEAR")
	local title = Label(band, "HISTORY", 22, BRAND.cream)
	title:SetPoint("LEFT", logo, "RIGHT", 10, 0)

	-- Boxed main mode selector: PvP | Mythic+ | Raid | Delves
	local modeBox = CreateFrame("Frame", nil, band)
	modeBox:SetSize(240, 34)
	modeBox:SetPoint("LEFT", title, "RIGHT", 10, 0)
	Flat(modeBox, 0.05, 0.04, 0.03, 0.96)
	SUI.CreateBackdrop(modeBox, 0)
	SUI.SetBorderColor(modeBox, ACCENT[1], ACCENT[2], ACCENT[3], 0.70)
	w.modeBox = modeBox

	w.modeBtns = {}
	local function makeModeBtn(key, text, bw, prev)
		local b = FlatButton(modeBox, text, bw, function() H.SetMode(key) end)
		b:SetHeight(26)
		SUI.SetFont(b.text, 13, "OUTLINE")
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
		else b:SetPoint("LEFT", modeBox, "LEFT", 5, 0) end
		b:SetScript("OnLeave", function(self)
			local active = (CurrentMode() == key)
			if active then
				self.bg:SetColorTexture(ACCENT[1] * 0.34, ACCENT[2] * 0.38, ACCENT[3] * 0.12, 1)
				SUI.SetBorderColor(self, ACCENT[1], ACCENT[2], ACCENT[3], 1)
			else
				self.bg:SetColorTexture(0.09, 0.08, 0.06, 0.95)
				SUI.SetBorderColor(self, 0.22, 0.19, 0.16, 0.8)
			end
		end)
		w.modeBtns[key] = b
		return b
	end
	local modePvP = makeModeBtn("pvp", "PvP", 44)
	local modeMPlus = makeModeBtn("mplus", "Mythic+", 66, modePvP)
	local modeRaid = makeModeBtn("raid", "Raid", 46, modeMPlus)
	makeModeBtn("delves", "Delves", 62, modeRaid)

	w.tabMatches = FlatButton(band, "Matches", 70, function() view.tab = "matches"; w.detail:Hide(); Refresh() end)
	w.tabMatches:SetPoint("LEFT", modeBox, "RIGHT", 10, 0)
	w.tabStats = FlatButton(band, "PvP Stats", 82, function() view.tab = "stats"; Refresh() end)
	w.tabStats:SetPoint("LEFT", w.tabMatches, "RIGHT", 4, 0)
	w.tabCharts = FlatButton(band, "Charts", 58, function() view.tab = "charts"; Refresh() end)
	w.tabCharts:SetPoint("LEFT", w.tabStats, "RIGHT", 4, 0)

	-- Clickable Last 24h summary pill (one click toggles Last 24h vs All time)
	local todayPill = FlatButton(band, "Last 24h: 0", 138, function()
		filters.period = (filters.period == "today") and "all" or "today"
		view.offset = 0
		Refresh()
	end)
	todayPill:SetPoint("LEFT", w.tabCharts, "RIGHT", 8, 0)
	todayPill:SetHeight(24)
	todayPill:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Last 24 Hours", ACCENT[1], ACCENT[2], ACCENT[3])
		GameTooltip:AddLine("Click to filter to games from the last 24 hours (or click again to show all time).", 0.85, 0.83, 0.76)
		GameTooltip:Show()
	end)
	todayPill:HookScript("OnLeave", function() GameTooltip:Hide() end)
	w.todayPill = todayPill

	local close = FlatButton(band, "x", 22, function() w:Hide() end)
	close:SetPoint("RIGHT", band, "RIGHT", -10, 0)
	w.close = close

	local function ShowArchiveTip(owner)
		local skipped = D.skipped or 0
		local m = CurrentMode()
		local unit = (m == "mplus" or m == "delves") and "runs" or (m == "raid" and "pulls" or "matches")
		GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText("History archive", ACCENT[1], ACCENT[2], ACCENT[3])
		GameTooltip:AddLine(string.format("Showing: %d %s", #filtered, unit), 1, 1, 1)
		GameTooltip:AddLine(string.format("Total saved: %d records  ·  %.0f KB", #D.Archive().records, D.SizeBytes() / 1024), 0.85, 0.83, 0.76)
		if skipped > 0 then
			GameTooltip:AddLine(string.format("%d older records not loaded", skipped), 1.0, 0.78, 0.35)
			GameTooltip:AddLine("Click Load all to load everything for this session.", 0.72, 0.70, 0.64)
		end
		GameTooltip:Show()
	end

	-- no delete buttons (an accidental click can't lose history); importing Rated Tracker data is
	-- on the Stinkie UI options page (PvP > Match History)
	w.loadAll = FlatButton(band, "Load all", 68, function()
		D.loadAll = true
		D.summaries = nil
		D.BuildSummaries()
		Refresh()
	end)
	w.loadAll:SetPoint("RIGHT", close, "LEFT", -8, 0)
	w.loadAll:HookScript("OnEnter", ShowArchiveTip)
	w.loadAll:HookScript("OnLeave", function() GameTooltip:Hide() end)
	w.loadAll:Hide()

	local countBtn = CreateFrame("Frame", nil, band)
	countBtn:SetSize(84, 22)
	countBtn:SetPoint("RIGHT", close, "LEFT", -10, 0)
	countBtn:EnableMouse(true)
	countBtn:SetScript("OnEnter", ShowArchiveTip)
	countBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	w.countBtn = countBtn
	w.count = Text(countBtn, 12, "RIGHT", { 0.82, 0.72, 0.76 })
	w.count:SetPoint("RIGHT", countBtn, "RIGHT", 0, 0)

	-- filters
	local bar = CreateFrame("Frame", nil, w)
	bar:SetPoint("TOPLEFT", 12, -(HEAD_H + 8))
	bar:SetPoint("TOPRIGHT", -12, -(HEAD_H + 8))
	bar:SetHeight(24)
	w.dropdowns = {}
	local function add(dd, x)
		dd:SetPoint("LEFT", bar, "LEFT", x, 0)
		table.insert(w.dropdowns, dd)
	end
	add(Dropdown(bar, 96, PrimaryFilterItems,
		function() return CurrentMode() == "mplus" and filters.keyMin or filters.bracket end,
		function(v)
			if CurrentMode() == "mplus" then filters.keyMin = v else filters.bracket = v end
			view.offset = 0; Refresh()
		end), 0)
	add(Dropdown(bar, 102, MapItems, function() return filters.map end, function(v) filters.map = v; view.offset = 0; Refresh() end), 100)
	add(Dropdown(bar, 94, CharItems, function() return filters.char end, function(v) filters.char = v; view.offset = 0; Refresh() end), 206)
	add(Dropdown(bar, 70, { { nil, "All roles" }, { "TANK", "Tank" }, { "HEALER", "Healer" }, { "DAMAGER", "DPS" } },
		function() return filters.role end, function(v) filters.role = v; view.offset = 0; Refresh() end), 304)
	add(Dropdown(bar, 90, SpecItems, function() return filters.spec end, function(v) filters.spec = v; view.offset = 0; Refresh() end), 378)
	add(Dropdown(bar, 122, SeasonItems, function() return filters.season end, function(v) filters.season = v; view.offset = 0; Refresh() end), 472)
	add(Dropdown(bar, 68, { { "all", "All time" }, { "30", "Last 30d" }, { "7", "Last 7d" }, { "today", "Last 24h" } },
		function() return filters.period end, function(v) filters.period = v; view.offset = 0; Refresh() end), 598)
	add(Dropdown(bar, 76, ResultFilterItems,
		function() return filters.result end, function(v) filters.result = v; view.offset = 0; Refresh() end), 670)
	local starFilter = FlatButton(bar, "Star", 40, function()
		filters.starred = not filters.starred or nil
		view.offset = 0
		Refresh()
	end)
	starFilter:SetPoint("LEFT", bar, "LEFT", 750, 0)
	w.starFilter = starFilter
	local search = W.EditBox(bar, 104)
	w.search = search
	search:SetPoint("LEFT", bar, "LEFT", 794, 0)
	search:SetJustifyH("LEFT")
	local hint = Text(search, 12, "LEFT", { 0.5, 0.5, 0.5 })
	hint:SetPoint("LEFT", 6, 0)
	hint:SetText("Search...")
	local searchSeq = 0
	search:SetScript("OnMouseDown", function(self) self:SetFocus() end)
	search:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
		filters.search = self:GetText()
		view.offset = 0
		Refresh()
	end)
	search:SetScript("OnTextChanged", function(self, isUser)
		local txt = self:GetText()
		filters.search = txt
		hint:SetShown(txt == "")
		view.offset = 0
		-- Debounce typing on large archives (500+ matches) so every keystroke stays instant
		if isUser and txt ~= "" and D.summaries and #D.summaries >= 500 then
			searchSeq = searchSeq + 1
			local seq = searchSeq
			C_Timer.After(0.15, function()
				if seq == searchSeq then Refresh() end
			end)
		else
			searchSeq = searchSeq + 1
			Refresh()
		end
	end)
	local clearFilters = FlatButton(bar, "Clear filters", 84, function()
		filters = { period = "all" }
		search:SetText("")
		view.offset = 0
		Refresh()
	end)
	clearFilters:SetPoint("LEFT", bar, "LEFT", 902, 0)
	clearFilters:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Clear all active filters", ACCENT[1], ACCENT[2], ACCENT[3])
		GameTooltip:AddLine("Resets the filter bar only. Never deletes any saved matches.", 0.9, 0.88, 0.82)
		GameTooltip:Show()
	end)
	clearFilters:HookScript("OnLeave", function() GameTooltip:Hide() end)
	w.clearFilters = clearFilters

	-- Active filter chips: always visible across Matches, Match Stats and Charts so you can see
	-- and remove any active filter without switching tabs
	local activeBar = CreateFrame("Frame", nil, w)
	activeBar:SetPoint("TOPLEFT", 12, -(HEAD_H + 36))
	activeBar:SetPoint("TOPRIGHT", -12, -(HEAD_H + 36))
	activeBar:SetHeight(20)
	activeBar.prefix = Text(activeBar, 11, "LEFT", ACCENT)
	activeBar.prefix:SetPoint("LEFT", 2, 0)
	activeBar.prefix:SetText("Active filters:")
	activeBar.prefix:Hide()
	activeBar.empty = Text(activeBar, 11, "LEFT", { 0.55, 0.53, 0.48 })
	activeBar.empty:SetPoint("LEFT", 2, 0)
	activeBar.empty:SetText("Showing all loaded matches  ·  Filters apply to Matches, Match Stats and Charts")
	activeBar.chips = {}
	local hideAbnd = FlatButton(activeBar, "Hide abandoned", 108, function()
		filters.result = (filters.result == "NO_A") and nil or "NO_A"
		view.offset = 0
		Refresh()
	end)
	hideAbnd:SetHeight(18)
	hideAbnd:SetPoint("RIGHT", activeBar, "RIGHT", 0, 0)
	hideAbnd:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText("Hide abandoned keys", ACCENT[1], ACCENT[2], ACCENT[3])
		GameTooltip:AddLine("Excludes abandoned Mythic+ runs from Runs, M+ Stats, and Charts.", 0.9, 0.88, 0.82, true)
		GameTooltip:Show()
	end)
	hideAbnd:HookScript("OnLeave", function() GameTooltip:Hide() end)
	hideAbnd:Hide()
	w.hideAbandonedBtn = hideAbnd
	local affixDD = Dropdown(activeBar, 136, AffixItems,
		function() return filters.affix end,
		function(v) filters.affix = v; view.offset = 0; Refresh() end)
	affixDD:SetHeight(18)
	affixDD:SetPoint("RIGHT", hideAbnd, "LEFT", -6, 0)
	affixDD:Hide()
	w.affixDropdown = affixDD
	w.activeBar = activeBar

	local body = CreateFrame("Frame", nil, w)
	body:SetPoint("TOPLEFT", 12, -(HEAD_H + 62))
	body:SetPoint("BOTTOMRIGHT", -12, 12)
	w.matches = BuildMatches(body)
	w.detail = BuildDetail(body)
	w.stats = BuildStats(body)
	w.charts = BuildCharts(body)
	w:SetScript("OnHide", function()
		-- drop the decoded summaries so the history costs nothing while closed; the next
		-- opening is back to recent matches only (and never shows a stale detail view)
		D.loadAll = nil
		filtered = {}
		if w.detail then
			w.detail:Hide()
			w.detail.summary = nil
			w.detail.navPrev = nil
			w.detail.navNext = nil
		end
		D.Release()
	end)
	w:SetScript("OnShow", function()
		if not D.summaries then D.BuildSummaries() end
		Refresh()
	end)
	w:Hide()
	return w
end

function H.Toggle(tab, mode)
	D.Archive()
	D.MergeInbox()
	local firstCreate = (win == nil)
	win = win or CreateWindow()
	if mode then
		H.SetMode(mode, true)
	elseif firstCreate then
		local last = D.Archive().window and D.Archive().window.lastMode
		if last == "pvp" or last == "mplus" or last == "raid" or last == "delves" then H.SetMode(last, true) end
	end
	if tab then view.tab = tab end
	if win:IsShown() and not tab and not mode then win:Hide() return end
	if not D.summaries then D.BuildSummaries() end
	if win:IsShown() then
		Refresh()
	else
		win:Show() -- OnShow runs Refresh() once
	end
end

function H.OpenMatch(timestamp)
	D.Archive()
	D.MergeInbox()
	win = win or CreateWindow()
	if not D.summaries then D.BuildSummaries() end
	local target
	if timestamp and timestamp > 0 then
		for _, s in ipairs(D.summaries or {}) do
			if s.t == timestamp then target = s break end
		end
	end
	target = target or (D.summaries and D.summaries[1])
	if target then
		H.SetMode(target.mode or D.ModeOf(target.bracket), true)
	end
	view.tab = "matches"
	if win:IsShown() then
		Refresh()
	else
		win:Show() -- OnShow runs Refresh() once
	end
	if target then H.ShowDetail(target, "matches") end
end

function H.UpdateCount()
	if not win then return end
	local skipped = D.skipped or 0
	local m = CurrentMode()
	local unit = (m == "mplus" or m == "delves") and "runs" or (m == "raid" and "pulls" or "matches")
	win.count:SetText(string.format("%d %s", #filtered, unit))
	win.loadAll:SetShown(skipped > 0)
	if win.countBtn and win.close then
		win.countBtn:ClearAllPoints()
		if skipped > 0 then
			win.countBtn:SetPoint("RIGHT", win.loadAll, "LEFT", -10, 0)
		else
			win.countBtn:SetPoint("RIGHT", win.close, "LEFT", -10, 0)
		end
	end
end

-- Rated Tracker import with progress in chat; refreshes the window when done
function H.StartImport()
	local lastPct = -1
	local ok, err = H.Import.Run(function(done, total)
		local pct = math.floor(done / total * 4) * 25
		if pct ~= lastPct and pct < 100 then
			lastPct = pct
			SUI:Print(string.format("Importing Rated Tracker history: %d / %d", done, total))
		end
	end, function(report)
		SUI:Print(H.Import.ReportText(report))
		D.BuildSummaries()
		if win and win:IsShown() then Refresh() end
	end)
	if not ok then SUI:Print(err) end
	return ok
end

-- new matches while loaded go straight into the archive
SUI.MatchRecorder.receiver = function(line, statNames, heroNames, recapKey, recap)
	if D.Add(line, statNames, heroNames, recapKey, recap) and D.summaries then
		local index = #D.Archive().records
		local m = D.Get(index)
		if m then table.insert(D.summaries, 1, D.Summarize(m, index)) end
		Refresh()
	end
end
