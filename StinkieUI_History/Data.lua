-- StinkieUI Match History: the archive (compact lines + a shared string table) and the stats.
-- Pure Lua apart from the saved variables, so it can be tested outside the game.
local _, H = ...
StinkieUI_History = H

local SUI = StinkieUI_Shared
local Codec = SUI.MatchRecorder.Codec

local D = {}
H.Data = D

-- Human-readable expansion season names (e.g. PvP S42 -> "Midnight S2", M+ S17 -> "Midnight S2").
local PVP_SEASONS = {
	[30] = "Shadowlands S1", [31] = "Shadowlands S2", [32] = "Shadowlands S3", [33] = "Shadowlands S4",
	[34] = "Dragonflight S1", [35] = "Dragonflight S2", [36] = "Dragonflight S3", [37] = "Dragonflight S4",
	[38] = "War Within S1", [39] = "War Within S2", [40] = "War Within S3",
	[41] = "Midnight S1", [42] = "Midnight S2", [43] = "Midnight S3", [44] = "Midnight S4",
}
local PVE_SEASONS = {
	[9] = "Dragonflight S1", [10] = "Dragonflight S2", [11] = "Dragonflight S3", [12] = "Dragonflight S4",
	[13] = "War Within S1", [14] = "War Within S2", [15] = "War Within S3",
	[16] = "Midnight S1", [17] = "Midnight S2", [18] = "Midnight S3", [19] = "Midnight S4",
}

-- Midnight Season 2 (PvE season 17) Mythic+ dungeon rotation (normalized lowercase names),
-- combined with live C_ChallengeMode.GetMapTable() lookup so Current Season always includes
-- all 8 dungeons in the active rotation even if a run was saved without a season ID.
local MPLUS_S17_ROTATION = {
	["the blinding vale"] = true,
	["temple of sethraliss"] = true,
	["voidscar arena"] = true,
	["kings' rest"] = true,
	["ruby life pools"] = true,
	["murder row"] = true,
	["den of nalorakk"] = true,
	["altar of fangs"] = true,
}
local MPLUS_S17_LIST = {
	"Altar of Fangs",
	"Den of Nalorakk",
	"Kings' Rest",
	"Murder Row",
	"Ruby Life Pools",
	"Temple of Sethraliss",
	"The Blinding Vale",
	"Voidscar Arena",
}
D.MPLUS_S17_ROTATION = MPLUS_S17_ROTATION
D.MPLUS_S17_LIST = MPLUS_S17_LIST

local function NormDungeonName(name)
	if type(name) ~= "string" then return nil end
	return name:gsub("\226\128\153", "'"):gsub("^%s+", ""):gsub("%s+$", ""):lower()
end

local liveMPlusIDs, liveMPlusNames
function D.ResetMPlusRotationCache()
	liveMPlusIDs, liveMPlusNames = nil, nil
end

local function LiveMPlusRotation()
	if liveMPlusIDs then return liveMPlusIDs, liveMPlusNames end
	local ids, names = {}, {}
	if C_ChallengeMode and C_ChallengeMode.GetMapTable then
		local ok, tbl = pcall(C_ChallengeMode.GetMapTable)
		if ok and type(tbl) == "table" and #tbl > 0 then
			for _, id in ipairs(tbl) do
				ids[id] = true
				if C_ChallengeMode.GetMapUIInfo then
					local nOk, nm = pcall(C_ChallengeMode.GetMapUIInfo, id)
					local k = nOk and NormDungeonName(nm) or nil
					if k and k ~= "" then names[k] = true end
				end
			end
			liveMPlusIDs, liveMPlusNames = ids, names
			return ids, names
		end
	end
	return ids, names
end

function D.IsInCurrentMPlusRotation(s)
	if not s then return false end
	local ids, names = LiveMPlusRotation()
	if s.mapID and ids[s.mapID] then return true end
	local k = NormDungeonName(s.map)
	if not k or k == "" then return false end
	if names[k] then return true end
	if MPLUS_S17_ROTATION[k] then return true end
	return false
end

function D.SeasonName(id, mode)
	local n = tonumber(id)
	if not n then return tostring(id or "") end
	local map = (mode == "mplus" or mode == "raid" or mode == "delves") and PVE_SEASONS or PVP_SEASONS
	return map[n] or ("Season " .. tostring(n))
end

---------------------------------------------------------------------------
-- Archive: StinkieUIMatchHistory = { v = 1, dict = { strings }, records = { lines }, statNames = {}, recaps = {} }
-- Strings that repeat (player names, maps, races, loadouts) are stored once in dict and written
-- as "#n" in the lines.
---------------------------------------------------------------------------
local archive, reverse

function D.Archive()
	if archive and archive.meta and archive.heroNames and archive.recaps then return archive end
	if not archive then
		if type(StinkieUIMatchHistory) ~= "table" then StinkieUIMatchHistory = {} end
		archive = StinkieUIMatchHistory
	end
	archive.v = 1
	archive.dict = archive.dict or {}
	archive.records = archive.records or {}
	archive.statNames = archive.statNames or {}
	archive.heroNames = archive.heroNames or {}
	archive.meta = archive.meta or {}
	archive.recaps = archive.recaps or {}
	return archive
end

-- Stable key for match metadata (notes, bookmarks & top-spell recaps) that survives record re-indexing or sorting.
function D.MatchKey(s)
	if not s then return nil end
	return tostring(s.t or 0) .. "|" .. tostring(s.char or "") .. "|" .. tostring(s.bracket or "")
end

function D.GetRecap(s)
	local k = type(s) == "string" and s or D.MatchKey(s)
	return k and D.Archive().recaps[k] or nil
end

function D.SetRecap(key, recap)
	if not (key and type(recap) == "table") then return end
	D.Archive().recaps[key] = recap
end

function D.GetMeta(s)
	local k = D.MatchKey(s)
	return k and D.Archive().meta[k] or nil
end

function D.IsStarred(s)
	local m = D.GetMeta(s)
	return m and m.star == true or false
end

function D.GetNote(s)
	local m = D.GetMeta(s)
	return m and m.note or nil
end

function D.SetNote(s, text)
	local k = D.MatchKey(s)
	if not k then return end
	local clean = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
	local meta = D.Archive().meta
	local cur = meta[k]
	if clean == "" then
		if cur then
			cur.note = nil
			if not cur.star then meta[k] = nil end
		end
	else
		cur = cur or {}
		cur.note = clean
		meta[k] = cur
	end
	if s then s.searchText = nil end
end

function D.ToggleStar(s)
	local k = D.MatchKey(s)
	if not k then return false end
	local meta = D.Archive().meta
	local cur = meta[k]
	if cur and cur.star then
		cur.star = nil
		if not cur.note then meta[k] = nil end
		return false
	end
	cur = cur or {}
	cur.star = true
	meta[k] = cur
	return true
end

function D.SetArchive(t) archive, reverse = t, nil; return D.Archive() end -- tests

local function Reverse()
	if reverse then return reverse end
	reverse = {}
	for i, s in ipairs(D.Archive().dict) do reverse[s] = i end
	return reverse
end

function D.Intern(s)
	local r = Reverse()
	local i = r[s]
	if not i then
		local dict = D.Archive().dict
		dict[#dict + 1] = s
		i = #dict
		r[s] = i
	end
	return "#" .. i
end

function D.Resolve(v)
	if v:sub(1, 1) == "#" then
		local i = tonumber(v:sub(2))
		return i and D.Archive().dict[i] or v
	end
	return v
end

-- inline line (from the recorder) -> archive line
function D.Add(line, statNames, heroNames, recapKey, recap)
	local m = Codec.Decode(line)
	if not m then return false end
	local a = D.Archive()
	a.records[#a.records + 1] = Codec.Encode(m, D.Intern)
	for id, name in pairs(statNames or {}) do a.statNames[id] = name end
	for id, name in pairs(heroNames or {}) do a.heroNames[id] = name end
	if recapKey and type(recap) == "table" then a.recaps[recapKey] = recap end
	D.dirty = true
	return true
end

-- a match table (already decoded) -> archive line
function D.AddMatch(m)
	local a = D.Archive()
	a.records[#a.records + 1] = Codec.Encode(m, D.Intern)
	D.dirty = true
end

-- after a bulk add (import): summaries are rebuilt next time they're needed
function D.SortArchive()
	D.summaries = nil
end

-- moves everything waiting in the recorder's inbox into the archive
function D.MergeInbox()
	local box = StinkieUIMatchInbox
	if type(box) ~= "table" or type(box.records) ~= "table" then return 0 end
	local a = D.Archive()
	local n = 0
	for _, line in ipairs(box.records) do
		if D.Add(line, box.statNames, box.heroNames) then n = n + 1 end
	end
	if type(box.recaps) == "table" then
		for k, rec in pairs(box.recaps) do a.recaps[k] = rec end
		box.recaps = {}
	end
	box.records = {}
	return n
end

function D.Get(index)
	local line = D.Archive().records[index]
	return line and Codec.Decode(line, D.Resolve)
end

function D.Delete(index)
	local a = D.Archive()
	local m = D.Get(index)
	local key = m and D.MatchKey(m)
	table.remove(a.records, index)
	if key and ((a.recaps and a.recaps[key]) or (a.meta and a.meta[key])) then
		local stillUsed = false
		for i = 1, #a.records do
			local om = D.Get(i)
			if om and D.MatchKey(om) == key then stillUsed = true break end
		end
		if not stillUsed then
			if a.recaps then a.recaps[key] = nil end
			if a.meta then a.meta[key] = nil end
		end
	end
	D.dirty = true
end

function D.SizeBytes()
	local n = 0
	local a = D.Archive()
	for _, l in ipairs(a.records) do n = n + #l + 4 end
	for _, s in ipairs(a.dict) do n = n + #s + 4 end
	return n
end

---------------------------------------------------------------------------
-- Summaries: one small table per match for lists and stats. Built on open, dropped on close.
---------------------------------------------------------------------------
D.BG_BRACKETS = { blitz = true, ["blitz-u"] = true, rbg = true, bg = true }

local function SortedKey(list)
	table.sort(list)
	return table.concat(list, "+")
end

local MAP_ALIAS = {
	["Rated Eye of the Storm"] = "Eye of the Storm",
}

function D.NormalizeMap(name)
	if not name then return name end
	return MAP_ALIAS[name] or name
end

function D.ModeOf(bracket)
	if bracket == "mplus" then return "mplus" end
	if type(bracket) == "string" and bracket:find("^raid") then return "raid" end
	if type(bracket) == "string" and bracket:find("^delve") then return "delves" end
	return "pvp"
end

local ROLE_FROM_FLAG = { [1] = "TANK", [2] = "DAMAGER", [4] = "HEALER", [8] = "DAMAGER" }
local uniqueSpecCache = {}
function D.UniqueSpecForClassRole(classID, roleFlag)
	local wantRole = roleFlag and ROLE_FROM_FLAG[roleFlag]
	if not (classID and classID > 0 and wantRole) then return nil end
	local key = classID .. ":" .. wantRole
	if uniqueSpecCache[key] ~= nil then return uniqueSpecCache[key] or nil end
	local found, count = false, 0
	local getNum = C_SpecializationInfo and C_SpecializationInfo.GetNumSpecializationsForClassID
	if getNum and GetSpecializationInfoForClassID then
		local n = getNum(classID) or 0
		for i = 1, n do
			local id, _, _, _, role = GetSpecializationInfoForClassID(classID, i)
			if id and role == wantRole then
				count = count + 1
				found = id
			end
		end
	end
	uniqueSpecCache[key] = (count == 1) and found or false
	return uniqueSpecCache[key] or nil
end

function D.RoleOfSpec(specID, roleFlag)
	if specID and specID ~= 0 and GetSpecializationInfoByID then
		local ok, _, _, _, _, role = pcall(GetSpecializationInfoByID, specID)
		if ok and (role == "TANK" or role == "HEALER" or role == "DAMAGER") then return role end
	end
	return roleFlag and ROLE_FROM_FLAG[roleFlag] or nil
end

function D.Summarize(m, index)
	local me = m.players[m.me or 0]
	local mode = D.ModeOf(m.bracket)
	local s = {
		i = index, t = m.t or 0, char = m.char, bracket = m.bracket, mode = mode,
		map = D.NormalizeMap(m.map), mapID = m.mapID,
		dur = m.dur, result = m.result, rating = m.rating, ratingAfter = m.ratingAfter,
		mmr = m.mmr, mmrAfter = m.mmrAfter, teamMMR = m.teamMMR, enemyMMR = m.enemyMMR,
		spec = m.spec, role = D.RoleOfSpec(m.spec, me and me.role), hero = m.hero, rounds = m.rounds, season = m.season, queue = m.queue, src = m.src,
		keyLevel = m.keyLevel, upgrade = m.upgrade, par = m.par, boss = m.boss,
		pveDeaths = m.pveDeaths, affixes = m.affixes, groupSize = #(m.players or {}),
		dmg = me and me.dmg, heal = me and me.heal, kb = me and me.kb, deaths = me and me.deaths, hk = me and me.hk,
		int = me and me.int, disp = me and me.disp, dtak = me and me.dtak,
		enemySpecs = {}, enemyClasses = {}, enemies = {}, allies = {}, allySpecs = {}, allyClasses = {}, names = {},
	}
	if not me then return s end
	local shuffle = m.bracket == "shuffle" or m.bracket == "shuffle-u"
	local pve = mode == "mplus" or mode == "raid" or mode == "delves"
	local teamDmg = {}
	for pi, p in ipairs(m.players) do
		if p.name then s.names[#s.names + 1] = p.name:lower() end
		if pi ~= m.me then
			if not pve and (shuffle or p.team ~= me.team) then
				s.enemySpecs[#s.enemySpecs + 1] = p.spec or 0
				s.enemyClasses[#s.enemyClasses + 1] = p.class or 0
				if p.name then s.enemies[#s.enemies + 1] = p.name end
			else
				if p.name then s.allies[#s.allies + 1] = p.name end
				local sp = p.spec
				if (not sp or sp == 0) and pve then sp = D.UniqueSpecForClassRole(p.class, p.role) end
				s.allySpecs[#s.allySpecs + 1] = sp or 0
				s.allyClasses[#s.allyClasses + 1] = p.class or 0
			end
		end
		if (pve or p.team == me.team) and p.dmg then teamDmg[#teamDmg + 1] = p.dmg end
	end
	-- Solo Shuffle with round data: track per-round teammates, enemies, comps, and first deaths
	-- so Teammate / Opponent / Comp stats and First-Death analytics work accurately for Shuffle.
	if shuffle and (m.srounds or m.rstats) and Codec.ParseRounds then
		local parsed = Codec.ParseRounds(m.srounds, m.rstats, m.players, m.me)
		if #parsed > 0 then
			local sr, fdMe, fdAlly, fdEnemy, fdTotal = {}, 0, 0, 0, 0
			local seenAlly, seenFoe = {}, {}
			local hasAnyFD = false
			local allWon = true
			for _, r in ipairs(parsed) do
				if r.firstDeath and r.firstDeath > 0 then hasAnyFD = true end
				if r.won ~= true then allWon = false end
			end
			for _, r in ipairs(parsed) do
				local rAllies, rEnemies, rAllySpecs, rEnemySpecs, rEnemyClasses = {}, {}, {}, {}, {}
				local allySet = {}
				for _, idx in ipairs(r.allies or {}) do allySet[idx] = true end
				for pi, p in ipairs(m.players) do
					local st = r.stats and r.stats[pi]
					local side = st and st.side
					if side == nil and #r.allies > 0 then side = (pi == m.me or allySet[pi]) and 0 or 1 end
					if pi ~= m.me and side == 0 then
						if p.name then rAllies[#rAllies + 1] = p.name; seenAlly[p.name] = true end
						rAllySpecs[#rAllySpecs + 1] = p.spec or 0
					elseif pi ~= m.me and side == 1 then
						if p.name then rEnemies[#rEnemies + 1] = p.name; seenFoe[p.name] = true end
						rEnemySpecs[#rEnemySpecs + 1] = p.spec or 0
						rEnemyClasses[#rEnemyClasses + 1] = p.class or 0
					end
				end
				if r.firstDeath and r.firstDeath > 0 then
					local fdSt = r.stats and r.stats[r.firstDeath]
					local fdSide = fdSt and fdSt.side
					if fdSide == nil and #r.allies > 0 then fdSide = (r.firstDeath == m.me or allySet[r.firstDeath]) and 0 or 1 end
					if fdSide == nil and r.won ~= nil then fdSide = r.won and 1 or 0 end
					if r.firstDeath == m.me then
						fdMe = fdMe + 1; fdTotal = fdTotal + 1
					elseif fdSide == 0 then
						fdAlly = fdAlly + 1; fdTotal = fdTotal + 1
					elseif fdSide == 1 then
						fdEnemy = fdEnemy + 1; fdTotal = fdTotal + 1
					end
				elseif r.won == true and (hasAnyFD or allWon or m.src ~= "RT") then
					-- A won Solo Shuffle round always ended on an enemy dying first (even when
					-- Midnight hid the enemy's name/GUID so firstDeath wasn't resolved to a player).
					fdEnemy = fdEnemy + 1; fdTotal = fdTotal + 1
				elseif r.won == false and me and me.deaths == 0 and (hasAnyFD or m.src ~= "RT") then
					-- Lost round while you had 0 total deaths in the lobby: a teammate died first.
					fdAlly = fdAlly + 1; fdTotal = fdTotal + 1
				end
				if #rAllies > 0 or #rEnemies > 0 then
					local myComp = { s.spec or 0 }
					for _, sp in ipairs(rAllySpecs) do myComp[#myComp + 1] = sp end
					local foeComp = {}
					for _, sp in ipairs(rEnemySpecs) do foeComp[#foeComp + 1] = sp end
					sr[#sr + 1] = {
						won = r.won, allies = rAllies, enemies = rEnemies,
						allySpecs = rAllySpecs, enemySpecs = rEnemySpecs, enemyClasses = rEnemyClasses,
						allyComp = SortedKey(myComp), enemyComp = SortedKey(foeComp),
					}
				end
			end
			if #sr > 0 then s.shuffleRounds = sr end
			if fdTotal > 0 then s.fdMe, s.fdAlly, s.fdEnemy, s.fdTotal = fdMe, fdAlly, fdEnemy, fdTotal end
			for n in pairs(seenAlly) do s.allies[#s.allies + 1] = n end
		end
	end
	local specs = {}
	for i, v in ipairs(s.enemySpecs) do specs[i] = v end
	s.enemyComp = SortedKey(specs)
	if #s.allySpecs > 0 then
		local ally = {}
		for i, v in ipairs(s.allySpecs) do
			if v and v > 0 then
				ally[#ally + 1] = v
			else
				local cid = s.allyClasses[i]
				if cid and cid > 0 then ally[#ally + 1] = -cid end
			end
		end
		if #ally > 0 then s.allyComp = SortedKey(ally) end
	end
	-- the side you fought on, in battlegrounds and Blitz (scoreboard team 0 = Horde, 1 = Alliance)
	if D.BG_BRACKETS[m.bracket] and (me.team == 0 or me.team == 1) then s.side = me.team == 0 and "Horde" or "Alliance" end
	table.sort(teamDmg, function(a, b) return a > b end)
	for rank, v in ipairs(teamDmg) do if v == me.dmg then s.dmgRank = rank break end end
	s.teamSize = #teamDmg
	return s
end

-- How far back the window loads: the last N months (Stinkie UI option, default 12), or all of
-- it once "Load all" is clicked (for this session). Older matches stay saved, just not decoded,
-- which keeps the window's memory down with big imported histories.
function D.LoadSince()
	if D.loadAll then return nil end
	local SH = StinkieUI_Shared
	local months = SH and SH.db and SH.db.matchHistory and SH.db.matchHistory.loadMonths or 12
	if not months or months <= 0 then return nil end
	return time() - months * 30 * 86400
end

-- a saved line's time without decoding it ("v<version>;<time>;...")
function D.LineTime(line)
	return tonumber(line:match("^v%d+;(%d+)") or "") or 0
end

function D.BuildSummaries(onProgress)
	local a = D.Archive()
	local out = {}
	local since = D.LoadSince()
	D.skipped = 0
	for i, line in ipairs(a.records) do
		if since and D.LineTime(line) < since then
			D.skipped = D.skipped + 1
		else
			local m = Codec.Decode(line, D.Resolve)
			if m then out[#out + 1] = D.Summarize(m, i) end
		end
		if onProgress and i % 500 == 0 then onProgress(i, #a.records) end
	end
	table.sort(out, function(x, y) return x.t > y.t end)
	D.summaries = out
	D.summarySeq = (D.summarySeq or 0) + 1
	D.dirty = false
	return out
end

function D.Release()
	D.summaries = nil
	D.summarySeq = (D.summarySeq or 0) + 1
end

-- Rolling 24-hour session snapshot for the given mode's summaries.
function D.TodaySummary(list, now)
	now = now or time()
	local start = now - 86400
	local out = { games = 0, w = 0, l = 0, d = 0, a = 0, net = 0, rated = 0 }
	for _, s in ipairs(list or {}) do
		if s.bracket ~= "shuffle-round" and (s.t or 0) >= start then
			out.games = out.games + 1
			if s.result == "W" then out.w = out.w + 1
			elseif s.result == "L" then out.l = out.l + 1
			elseif s.result == "A" then out.a = out.a + 1
			elseif s.result == "D" then out.d = out.d + 1 end
			if s.rating and s.ratingAfter then
				out.net = out.net + (s.ratingAfter - s.rating)
				out.rated = out.rated + 1
			end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Filters
---------------------------------------------------------------------------
-- f = { bracket = "3v3"|"arena"|..|nil, char, season, since (epoch), search (lowercase) }
local GROUPS = {
	arena = { ["2v2"] = true, ["3v3"] = true },
	shuffleAll = { shuffle = true, ["shuffle-u"] = true },
	blitzAll = { blitz = true, ["blitz-u"] = true },
	bgAll = { bg = true, rbg = true, blitz = true, ["blitz-u"] = true, brawl = true },
	raidAll = { ["raid-lfr"] = true, ["raid-normal"] = true, ["raid-heroic"] = true, ["raid-mythic"] = true, raid = true },
	delveBoss = { ["delve-q"] = true, ["delve-qq"] = true },
	delveAll = { delve = true, ["delve-q"] = true, ["delve-qq"] = true },
}
D.BRACKET_GROUPS = GROUPS

local affixNameCache = {}
function D.AffixName(id)
	local n = tonumber(id)
	if not n then return tostring(id or "") end
	if affixNameCache[n] then return affixNameCache[n] end
	if C_ChallengeMode and C_ChallengeMode.GetAffixInfo then
		local ok, name = pcall(C_ChallengeMode.GetAffixInfo, n)
		if ok and type(name) == "string" and name ~= "" then
			affixNameCache[n] = name
			return name
		end
	end
	return "Affix " .. tostring(n)
end

function D.AffixIDs(s)
	local out = {}
	if not (s and s.affixes and s.affixes ~= "") then return out end
	local seen = {}
	for tok in tostring(s.affixes):gmatch("%d+") do
		local id = tonumber(tok)
		if id and id > 0 and not seen[id] then
			seen[id] = true
			out[#out + 1] = id
		end
	end
	return out
end

function D.Affixes(list)
	local counts = {}
	for _, s in ipairs(list or {}) do
		for _, id in ipairs(D.AffixIDs(s)) do
			counts[id] = (counts[id] or 0) + 1
		end
	end
	local out = {}
	for id, cnt in pairs(counts) do
		out[#out + 1] = { id = id, name = D.AffixName(id), count = cnt }
	end
	table.sort(out, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		return a.name < b.name
	end)
	return out
end

local SHUFFLE_ROUND_GROUPS = { teammate = true, opponent = true, enemySpec = true, enemyClass = true, comp = true, allyComp = true }

local function RoundKeys(r, by)
	if by == "teammate" then return r.allies
	elseif by == "opponent" then return r.enemies
	elseif by == "enemySpec" then
		local seen, out = {}, {}
		for _, id in ipairs(r.enemySpecs or {}) do if id ~= 0 and not seen[id] then seen[id] = true; out[#out + 1] = id end end
		return out
	elseif by == "enemyClass" then
		local seen, out = {}, {}
		for _, id in ipairs(r.enemyClasses or {}) do if id and id ~= 0 and not seen[id] then seen[id] = true; out[#out + 1] = id end end
		return out
	elseif by == "comp" then return r.enemyComp ~= "" and { r.enemyComp } or {}
	elseif by == "allyComp" then return r.allyComp ~= "" and { r.allyComp } or {}
	end
	return {}
end

function D.Match(s, f)
	-- single imported Shuffle rounds only show when picked, so they never count twice
	if not f.bracket and s.bracket == "shuffle-round" then return false end
	if f.mode and (s.mode or D.ModeOf(s.bracket)) ~= f.mode then return false end
	if f.bracket then
		local g = GROUPS[f.bracket]
		if g then if not g[s.bracket] then return false end
		elseif s.bracket ~= f.bracket then return false end
	end
	if f.keyMin and (not s.keyLevel or s.keyLevel < f.keyMin) then return false end
	if f.affix then
		local want = tonumber(f.affix)
		local hit = false
		if want then
			for _, id in ipairs(D.AffixIDs(s)) do
				if id == want then hit = true break end
			end
		end
		if not hit then return false end
	end
	if f.boss and s.boss ~= f.boss then return false end
	if f.char and s.char ~= f.char then return false end
	if f.role and s.role ~= f.role then return false end
	if f.spec and s.spec ~= f.spec then return false end
	if f.map and s.map ~= f.map then return false end
	if f.season then
		local okSeason = (s.season == f.season)
		if not okSeason and f.seasonIsCurrent and (s.mode or D.ModeOf(s.bracket)) == "mplus" and D.IsInCurrentMPlusRotation(s) then
			if s.season == nil or s.season == 0 or (f.currentSeasonMinT and (s.t or 0) >= f.currentSeasonMinT) then
				okSeason = true
			end
		end
		if not okSeason then return false end
	end
	if f.since and s.t < f.since then return false end
	if f.tMin and s.t < f.tMin then return false end
	if f.tMax and s.t > f.tMax then return false end
	if f.result == "NO_A" then
		if s.result == "A" then return false end
	elseif f.result and s.result ~= f.result then
		return false
	end
	if f.starred and not D.IsStarred(s) then return false end
	if f.drillBy and f.drillKey ~= nil then
		local hit = false
		if SHUFFLE_ROUND_GROUPS[f.drillBy] and s.shuffleRounds then
			for _, r in ipairs(s.shuffleRounds) do
				for _, kk in ipairs(RoundKeys(r, f.drillBy)) do
					if kk == f.drillKey then hit = true break end
				end
				if hit then break end
			end
		else
			local fn = D.GROUP_BY[f.drillBy]
			if fn then
				local k = fn(s)
				if type(k) == "table" then
					for _, kk in ipairs(k) do if kk == f.drillKey then hit = true break end end
				else
					hit = (k == f.drillKey)
				end
			end
		end
		if not hit then return false end
	end
	if f.search and f.search ~= "" then
		-- every word must match something: map, a player, a spec / class, bracket, result, comp
		local text = D.SearchText(s)
		for word in f.search:gmatch("%S+") do
			if not text:find(word, 1, true) then return false end
		end
	end
	return true
end

-- one lowercase string per match with everything the search box looks at (built once, kept)
local RESULT_WORDS = { W = "win won victory", L = "loss lost defeat", D = "draw", A = "abandoned abandon" }
function D.SearchText(s)
	if s.searchText then return s.searchText end
	local extra = ""
	if s.mode == "mplus" then
		extra = (s.keyLevel and ("+" .. s.keyLevel .. " ") or "") .. (s.result == "W" and "timed" or (s.result == "A" and "abandoned" or "depleted"))
		for _, aid in ipairs(D.AffixIDs(s)) do extra = extra .. " " .. D.AffixName(aid) end
	elseif s.mode == "raid" then
		extra = (s.boss or "") .. " " .. (s.result == "W" and "kill" or "wipe")
	elseif s.mode == "delves" then
		local diffWord = s.bracket == "delve-qq" and "?? nemesis boss" or (s.bracket == "delve-q" and "? nemesis boss" or (s.keyLevel and ("tier " .. s.keyLevel .. " delve") or "delve"))
		extra = diffWord .. " " .. (s.boss or "") .. " " .. (s.result == "W" and "clear kill" or "wipe fail")
	end
	local parts = { s.map or "", s.bracket or "", RESULT_WORDS[s.result or ""] or "", s.char or "", D.GetNote(s) or "", extra }
	local SH = StinkieUI_Shared
	local labels = SH and SH.MatchRecorder and SH.MatchRecorder.BRACKET_LABEL
	local label = labels and labels[s.bracket or ""]
	if label then parts[#parts + 1] = label end
	for _, n in ipairs(s.names or {}) do parts[#parts + 1] = n end
	local specs = {}
	if s.spec then specs[#specs + 1] = s.spec end
	for _, id in ipairs(s.enemySpecs or {}) do specs[#specs + 1] = id end
	for _, id in ipairs(s.allySpecs or {}) do specs[#specs + 1] = id end
	if GetSpecializationInfoByID then
		for _, id in ipairs(specs) do
			if id and id ~= 0 then
				local ok, _, name, _, _, _, classFile = pcall(GetSpecializationInfoByID, id)
				if ok and type(name) == "string" then parts[#parts + 1] = name end
				if ok and type(classFile) == "string" then parts[#parts + 1] = classFile end
			end
		end
	end
	s.searchText = table.concat(parts, " "):lower()
	return s.searchText
end

function D.Filter(list, f)
	local out = {}
	for _, s in ipairs(list or {}) do if D.Match(s, f) then out[#out + 1] = s end end
	return out
end

---------------------------------------------------------------------------
-- Stats
---------------------------------------------------------------------------
-- Wilson score interval: the range the true win rate likely sits in (95%), given wins out of n.
function D.Wilson(wins, n, z)
	if not n or n == 0 then return nil, nil end
	z = z or 1.96
	local p = wins / n
	local z2 = z * z
	local denom = 1 + z2 / n
	local center = (p + z2 / (2 * n)) / denom
	local half = z * math.sqrt(p * (1 - p) / n + z2 / (4 * n * n)) / denom
	return math.max(0, center - half), math.min(1, center + half)
end

local function IsShuffle(s) return s.bracket == "shuffle" or s.bracket == "shuffle-u" end

-- Accumulates a set of summaries. Solo Shuffle counts rounds (6 per match) for the win rate.
function D.Aggregate(list)
	local a = { games = 0, w = 0, l = 0, d = 0, a = 0, rw = 0, rn = 0, net = 0, rated = 0, dmg = 0, heal = 0, dmgN = 0, healN = 0,
		dur = 0, durN = 0, queue = 0, queueN = 0, kb = 0, deaths = 0 }
	for _, s in ipairs(list) do
		a.games = a.games + 1
		if s.result == "W" then a.w = a.w + 1 elseif s.result == "L" then a.l = a.l + 1 elseif s.result == "A" then a.a = a.a + 1 elseif s.result == "D" then a.d = a.d + 1 end
		if IsShuffle(s) and s.rounds then
			a.rw, a.rn = a.rw + s.rounds, a.rn + 6
		elseif s.result == "W" then
			a.rw, a.rn = a.rw + 1, a.rn + 1
		elseif s.result == "L" or s.result == "A" then
			a.rn = a.rn + 1
		end
		if s.rating and s.ratingAfter then a.net, a.rated = a.net + (s.ratingAfter - s.rating), a.rated + 1 end
		if s.dmg then a.dmg, a.dmgN = a.dmg + s.dmg, a.dmgN + 1 end
		if s.heal then a.heal, a.healN = a.heal + s.heal, a.healN + 1 end
		if s.dur then a.dur, a.durN = a.dur + s.dur, a.durN + 1 end
		if s.queue then a.queue, a.queueN = a.queue + s.queue, a.queueN + 1 end
		a.kb = a.kb + (s.kb or 0)
		a.deaths = a.deaths + (s.deaths or 0)
	end
	a.winRate = a.rn > 0 and a.rw / a.rn or nil
	a.lo, a.hi = D.Wilson(a.rw, a.rn)
	a.avgDmg = a.dmgN > 0 and a.dmg / a.dmgN or nil
	a.avgHeal = a.healN > 0 and a.heal / a.healN or nil
	a.avgDur = a.durN > 0 and a.dur / a.durN or nil
	a.avgQueue = a.queueN > 0 and a.queue / a.queueN or nil
	a.avgNet = a.rated > 0 and a.net / a.rated or nil
	return a
end

-- group key functions: return one key, or a list of keys (a match counts in each)
D.GROUP_BY = {
	map = function(s) return s.map or "?" end,
	comp = function(s) return s.enemyComp ~= "" and s.enemyComp or nil end,
	enemySpec = function(s)
		local seen, out = {}, {}
		for _, id in ipairs(s.enemySpecs) do if id ~= 0 and not seen[id] then seen[id] = true; out[#out + 1] = id end end
		return out
	end,
	enemyClass = function(s)
		local seen, out = {}, {}
		for _, id in ipairs(s.enemyClasses or {}) do if id and id ~= 0 and not seen[id] then seen[id] = true; out[#out + 1] = id end end
		return out
	end,
	mySpec = function(s) return s.spec end,
	-- separate shared hero trees by spec (e.g. Hellcaller Destruction vs Hellcaller Affliction)
	hero = function(s)
		if not s.hero then return nil end
		return s.spec and (s.spec .. ":" .. s.hero) or tostring(s.hero)
	end,
	teammate = function(s) return #s.allies > 0 and s.allies or nil end,
	opponent = function(s) return #s.enemies > 0 and s.enemies or nil end,
	faction = function(s) return s.side end,
	-- each battleground map split by the side you fought on ("Warsong Gulch - Horde")
	mapFaction = function(s) return s.side and ((s.map or "?") .. " - " .. s.side) or nil end,
	allyComp = function(s)
		local specs = {}
		for i, v in ipairs(s.allySpecs) do
			if v and v > 0 then
				specs[#specs + 1] = v
			else
				local cid = s.allyClasses and s.allyClasses[i]
				if cid and cid > 0 then specs[#specs + 1] = -cid end
			end
		end
		if s.spec and s.spec > 0 then specs[#specs + 1] = s.spec end
		return #specs > 0 and SortedKey(specs) or nil
	end,
	hour = function(s) return tonumber(date("%H", s.t)) end,
	weekday = function(s) return tonumber(date("%w", s.t)) end,
	length = function(s)
		if not s.dur then return nil end
		local m = math.floor(s.dur / 60)
		if m < 3 then return "0-2 min" elseif m < 6 then return "3-5 min" elseif m < 10 then return "6-9 min"
		elseif m < 15 then return "10-14 min" else return "15+ min" end
	end,
	mmrBand = function(s)
		local v = s.enemyMMR or s.mmr
		if not v then return nil end
		local b = math.floor(v / 100) * 100
		return b
	end,
	char = function(s) return s.char end,
	bracket = function(s) return s.bracket end,
	season = function(s) return s.season end,
	boss = function(s) return s.boss end,
	keyLevel = function(s) return s.keyLevel end,
	affix = function(s)
		local ids = D.AffixIDs(s)
		return #ids > 0 and ids or nil
	end,
	upgrade = function(s)
		if s.mode ~= "mplus" then return nil end
		if s.result == "A" then return "Abandoned" end
		if s.result ~= "W" then return "Depleted" end
		return "+" .. tostring(math.max(1, s.upgrade or 1))
	end,
}

function D.Group(list, by)
	local fn = D.GROUP_BY[by]
	local buckets = {}
	local roundMode = SHUFFLE_ROUND_GROUPS[by]
	for _, s in ipairs(list) do
		if roundMode and s.shuffleRounds then
			-- Count each Shuffle round separately under its actual round teammates / opponents / comps
			for _, r in ipairs(s.shuffleRounds) do
				local synth = {
					result = r.won == true and "W" or r.won == false and "L" or "D",
					bracket = "shuffle-round", dur = s.dur and math.floor(s.dur / math.max(1, #s.shuffleRounds)) or nil,
				}
				for _, kk in ipairs(RoundKeys(r, by)) do
					buckets[kk] = buckets[kk] or {}
					table.insert(buckets[kk], synth)
				end
			end
		else
			local k = fn(s)
			if type(k) == "table" then
				for _, kk in ipairs(k) do
					buckets[kk] = buckets[kk] or {}
					table.insert(buckets[kk], s)
				end
			elseif k ~= nil then
				buckets[k] = buckets[k] or {}
				table.insert(buckets[k], s)
			end
		end
	end
	local rows = {}
	for k, items in pairs(buckets) do
		local agg = D.Aggregate(items)
		agg.key = k
		rows[#rows + 1] = agg
	end
	table.sort(rows, function(x, y)
		if x.games ~= y.games then return x.games > y.games end
		return tostring(x.key) < tostring(y.key)
	end)
	return rows
end

-- rating after each match, oldest first (for the trend line)
function D.RatingSeries(list)
	local out = {}
	for i = #list, 1, -1 do
		local s = list[i]
		if s.ratingAfter then out[#out + 1] = s.ratingAfter end
	end
	return out
end

-- Detailed oldest-first rating & MMR points linked back to each match summary (for interactive charts).
function D.RatingPoints(list)
	local out = {}
	for i = #list, 1, -1 do
		local s = list[i]
		local mmr = (s.mmrAfter and s.mmrAfter > 0) and s.mmrAfter or ((s.mmr and s.mmr > 0) and s.mmr or nil)
		if s.ratingAfter or mmr then
			out[#out + 1] = {
				summary = s, t = s.t, map = s.map, result = s.result, rounds = s.rounds, bracket = s.bracket,
				rating = s.ratingAfter, delta = (s.rating and s.ratingAfter) and (s.ratingAfter - s.rating) or nil,
				mmr = mmr,
			}
		end
	end
	return out
end

-- Picks the single highest-rated (character, spec[, bracket]) series from oldest-first points so
-- rating / MMR / M+ score trend lines show one clean progression instead of zigzagging across alts,
-- off-specs, and brackets. Prefers groups with 2+ points so a one-off game never blanks the chart.
function D.TopRatingSeries(points, opts)
	opts = opts or {}
	local field = opts.field or "rating" -- "rating" | "mmr" | "both" | "score"
	local byBracket = opts.byBracket and true or false
	local groups, order = {}, {}
	for _, pt in ipairs(points or {}) do
		local keep
		if field == "score" then
			keep = pt.score and pt.score > 0
		elseif field == "mmr" then
			keep = pt.mmr and pt.mmr > 0
		elseif field == "both" then
			keep = (pt.rating and pt.rating > 0) or (pt.mmr and pt.mmr > 0)
		else
			keep = pt.rating ~= nil
		end
		if keep then
			local s = pt.summary or {}
			local ch = s.char or ""
			local sp = s.spec or 0
			local br = byBracket and (s.bracket or pt.bracket or "") or ""
			local k = ch .. "\0" .. tostring(sp) .. "\0" .. br
			local g = groups[k]
			if not g then
				g = { pts = {}, char = s.char, spec = s.spec, bracket = byBracket and (s.bracket or pt.bracket) or nil, peak = -math.huge, tie = -math.huge, lastT = 0 }
				groups[k] = g
				order[#order + 1] = g
			end
			g.pts[#g.pts + 1] = pt
			local primary, secondary
			if field == "score" then
				primary, secondary = pt.score or 0, 0
			elseif field == "mmr" then
				primary, secondary = pt.mmr or 0, pt.rating or 0
			else
				-- Rank Rating & Both by peak rating first (falling back to MMR) so switching
				-- between Rating / MMR / Both stays anchored to the same top spec + character.
				primary = pt.rating or pt.mmr or 0
				secondary = pt.mmr or 0
			end
			if primary > g.peak then g.peak = primary end
			if secondary > g.tie then g.tie = secondary end
			if (pt.t or 0) > g.lastT then g.lastT = pt.t or 0 end
		end
	end
	if #order == 0 then return {}, nil end
	local function pick(minCount)
		local best
		for _, g in ipairs(order) do
			if #g.pts >= minCount then
				if not best
					or g.peak > best.peak
					or (g.peak == best.peak and g.tie > best.tie)
					or (g.peak == best.peak and g.tie == best.tie and #g.pts > #best.pts)
					or (g.peak == best.peak and g.tie == best.tie and #g.pts == #best.pts and g.lastT > best.lastT) then
					best = g
				end
			end
		end
		return best
	end
	local best = pick(2) or pick(1)
	if not best then return {}, nil end
	return best.pts, {
		char = best.char, spec = best.spec, bracket = best.bracket,
		peak = best.peak, multi = (#order > 1),
	}
end

-- Sliding-window win rate over oldest-first matches (default 10-game window).
function D.RollingWinRate(list, window)
	window = window or 10
	local ordered = {}
	for i = #list, 1, -1 do
		local s = list[i]
		if (IsShuffle(s) and s.rounds) or s.result == "W" or s.result == "L" or s.result == "A" then
			ordered[#ordered + 1] = s
		end
	end
	local out = {}
	local rw, rn = 0, 0
	local qW, qN = {}, {}
	for idx, s in ipairs(ordered) do
		local w, n
		if IsShuffle(s) and s.rounds then w, n = s.rounds, 6
		elseif s.result == "W" then w, n = 1, 1
		else w, n = 0, 1 end
		qW[idx], qN[idx] = w, n
		rw, rn = rw + w, rn + n
		if idx > window then
			rw = rw - qW[idx - window]
			rn = rn - qN[idx - window]
		end
		if rn > 0 then
			out[#out + 1] = { summary = s, rate = rw / rn, wins = rw, total = rn, idx = idx }
		end
	end
	return out
end

-- 7 days (0=Sun..6=Sat) x 6 four-hour blocks (1=00-04 .. 6=20-24) win-rate grid.
function D.Heatmap(list)
	local grid = {}
	for d = 0, 6 do
		grid[d] = {}
		for b = 1, 6 do grid[d][b] = { games = 0, rw = 0, rn = 0, w = 0, l = 0, a = 0 } end
	end
	for _, s in ipairs(list) do
		if s.t and s.t > 0 then
			local day = tonumber(date("%w", s.t)) or 0
			local hour = tonumber(date("%H", s.t)) or 0
			local block = math.min(6, math.floor(hour / 4) + 1)
			local cell = grid[day][block]
			cell.games = cell.games + 1
			if s.result == "W" then cell.w = cell.w + 1 elseif s.result == "L" then cell.l = cell.l + 1 elseif s.result == "A" then cell.a = cell.a + 1 end
			if IsShuffle(s) and s.rounds then
				cell.rw, cell.rn = cell.rw + s.rounds, cell.rn + 6
			elseif s.result == "W" then
				cell.rw, cell.rn = cell.rw + 1, cell.rn + 1
			elseif s.result == "L" or s.result == "A" then
				cell.rn = cell.rn + 1
			end
		end
	end
	for d = 0, 6 do
		for b = 1, 6 do
			local cell = grid[d][b]
			cell.winRate = cell.rn > 0 and (cell.rw / cell.rn) or nil
		end
	end
	return grid
end

-- Groups matches separated by > gapSec (default 45 min) into play sessions, newest first.
function D.Sessions(list, gapSec)
	gapSec = gapSec or 2700
	if #list == 0 then return {} end
	local ordered = {}
	for i = #list, 1, -1 do ordered[#ordered + 1] = list[i] end
	local sessions, cur = {}, nil
	for _, s in ipairs(ordered) do
		if not cur or (s.t - cur.endT) > gapSec then
			cur = { startT = s.t, endT = s.t, matches = {} }
			sessions[#sessions + 1] = cur
		end
		cur.endT = math.max(cur.endT, s.t)
		cur.matches[#cur.matches + 1] = s
	end
	local out = {}
	for i = #sessions, 1, -1 do
		local raw = sessions[i]
		local agg = D.Aggregate(raw.matches)
		agg.startT = raw.startT
		agg.endT = raw.endT
		agg.span = math.max(agg.dur or 0, raw.endT - raw.startT)
		agg.matches = raw.matches
		out[#out + 1] = agg
	end
	return out
end

-- Momentum / tilt detector: win rate on first game of session, after a win, after a loss,
-- after 2+ wins, and after 2+ losses.
function D.Momentum(list, gapSec)
	gapSec = gapSec or 2700
	local buckets = {
		first = { rw = 0, rn = 0, games = 0 },
		afterWin = { rw = 0, rn = 0, games = 0 },
		afterLoss = { rw = 0, rn = 0, games = 0 },
		after2Wins = { rw = 0, rn = 0, games = 0 },
		after2Losses = { rw = 0, rn = 0, games = 0 },
	}
	local function add(b, s)
		b.games = b.games + 1
		if IsShuffle(s) and s.rounds then b.rw, b.rn = b.rw + s.rounds, b.rn + 6
		elseif s.result == "W" then b.rw, b.rn = b.rw + 1, b.rn + 1
		elseif s.result == "L" or s.result == "A" then b.rn = b.rn + 1 end
	end
	local prevT, streakType, streakLen = nil, nil, 0
	for i = #list, 1, -1 do
		local s = list[i]
		if not prevT or (s.t - prevT) > gapSec then
			add(buckets.first, s)
			streakType, streakLen = nil, 0
		else
			if streakType == "W" then
				add(buckets.afterWin, s)
				if streakLen >= 2 then add(buckets.after2Wins, s) end
			elseif streakType == "L" then
				add(buckets.afterLoss, s)
				if streakLen >= 2 then add(buckets.after2Losses, s) end
			end
		end
		prevT = s.t
		if s.result == "W" or s.result == "L" then
			if s.result == streakType then streakLen = streakLen + 1 else streakType, streakLen = s.result, 1 end
		else
			streakType, streakLen = nil, 0
		end
	end
	for _, b in pairs(buckets) do b.winRate = b.rn > 0 and (b.rw / b.rn) or nil end
	return buckets
end

-- Solo Shuffle 0-6..6-0 finish distribution + first-death breakdown.
function D.ShuffleDist(list)
	local counts = { [0] = 0, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [5] = 0, [6] = 0 }
	local total, fdMe, fdAlly, fdEnemy, fdTotal = 0, 0, 0, 0, 0
	for _, s in ipairs(list) do
		if IsShuffle(s) and s.rounds ~= nil and counts[s.rounds] ~= nil then
			counts[s.rounds] = counts[s.rounds] + 1
			total = total + 1
		end
		if s.fdTotal and s.fdTotal > 0 then
			fdMe = fdMe + (s.fdMe or 0)
			fdAlly = fdAlly + (s.fdAlly or 0)
			fdEnemy = fdEnemy + (s.fdEnemy or 0)
			fdTotal = fdTotal + s.fdTotal
		end
	end
	return { counts = counts, total = total, fdMe = fdMe, fdAlly = fdAlly, fdEnemy = fdEnemy, fdTotal = fdTotal }
end

-- Plain-text Discord-friendly summary of one match scoreboard.
function D.MatchSummaryText(m, specName, heroName)
	specName = specName or tostring
	heroName = heroName or tostring
	local SH = StinkieUI_Shared
	local labels = SH and SH.MatchRecorder and SH.MatchRecorder.BRACKET_LABEL or {}
	local function shortNum(n)
		if not n then return "0" end
		if n >= 1e6 then return string.format("%.1fM", n / 1e6) end
		if n >= 1e3 then return string.format("%.0fk", n / 1e3) end
		return tostring(n)
	end
	local res
	if m.bracket == "mplus" then
		res = m.result == "W" and ("Timed (+" .. math.max(1, m.upgrade or 1) .. ")") or (m.result == "A" and "Abandoned" or "Depleted")
	elseif m.bracket and m.bracket:find("^raid") then
		res = m.result == "W" and "Kill" or "Wipe"
	elseif m.bracket == "delve-q" or m.bracket == "delve-qq" then
		res = m.result == "W" and "Kill" or "Wipe"
	elseif m.bracket == "delve" then
		res = m.result == "W" and "Cleared" or "Failed"
	else
		res = (m.rounds and (m.bracket == "shuffle" or m.bracket == "shuffle-u")) and (m.rounds .. "-" .. (6 - m.rounds))
			or (m.result == "W" and "Win" or m.result == "L" and "Loss" or m.result == "D" and "Draw" or "-")
	end
	local dur = m.dur and string.format("%d:%02d", math.floor(m.dur / 60), m.dur % 60) or "?"
	local head
	if m.bracket == "mplus" then
		local parStr = m.par and string.format(" / %d:%02d", math.floor(m.par / 60), m.par % 60) or ""
		head = string.format("Mythic+ +%d %s | %s | %s%s | %d deaths", m.keyLevel or 0, m.map or "?", res, dur, parStr, m.pveDeaths or 0)
		if m.rating and m.ratingAfter and m.ratingAfter > m.rating then
			head = head .. string.format(" | Score %d -> %d (+%d)", m.rating, m.ratingAfter, m.ratingAfter - m.rating)
		end
	elseif m.bracket and m.bracket:find("^raid") then
		head = string.format("%s %s (%s) | %s | %s", labels[m.bracket] or "Raid", m.boss or "?", m.map or "?", res, dur)
	elseif m.bracket == "delve-q" or m.bracket == "delve-qq" then
		local diffLbl = m.bracket == "delve-qq" and "?? Boss" or "? Boss"
		head = string.format("Delve %s %s (%s) | %s | %s", diffLbl, m.boss or "?", m.map or "?", res, dur)
	elseif m.bracket == "delve" then
		local tierStr = m.keyLevel and ("Tier " .. m.keyLevel .. " ") or ""
		head = string.format("Delve %s%s | %s | %s", tierStr, m.map or "?", res, dur)
	else
		head = string.format("%s | %s | %s | %s", labels[m.bracket] or m.bracket or "?", D.NormalizeMap(m.map) or "?", res, dur)
		if m.rating and m.ratingAfter then
			local d = m.ratingAfter - m.rating
			head = head .. string.format(" | Rating %d -> %d (%s%d)", m.rating, m.ratingAfter, d >= 0 and "+" or "", d)
		end
	end
	local lines = { head }
	local build = specName(m.spec)
	if m.hero then build = build .. " (" .. heroName(m.hero) .. ")" end
	lines[#lines + 1] = "Build: " .. build
	local note = D.GetNote(m)
	if note and note ~= "" then lines[#lines + 1] = "Note: " .. note end
	lines[#lines + 1] = ""
	local me = m.players[m.me or 0]
	local shuffle = m.bracket == "shuffle" or m.bracket == "shuffle-u"
	local function addGroup(title, group)
		if #group == 0 then return end
		if title then lines[#lines + 1] = title end
		for _, p in ipairs(group) do
			local mark = (p == me) and "> " or "  "
			local extras = ""
			if p.int and p.int > 0 then extras = extras .. " Int:" .. p.int end
			if p.disp and p.disp > 0 then extras = extras .. " Disp:" .. p.disp end
			lines[#lines + 1] = string.format("%s%-20s %-14s Dmg:%-7s Heal:%-7s KB:%-2d D:%-2d%s",
				mark, (p.name or "?"):match("^([^-]+)") or "?", specName(p.spec), shortNum(p.dmg), shortNum(p.heal), p.kb or 0, p.deaths or 0, extras)
		end
	end
	if shuffle or not me then
		addGroup("Players:", m.players)
	else
		local allies, foes = {}, {}
		for _, p in ipairs(m.players) do
			if p.team == me.team then allies[#allies + 1] = p else foes[#foes + 1] = p end
		end
		addGroup("My Team:", allies)
		addGroup("Enemy Team:", foes)
	end
	local recap = D.GetRecap(m)
	if recap then
		local function fmtTop(arr)
			local parts = {}
			for i = 1, math.min(3, #(arr or {})) do
				local sp = arr[i]
				parts[#parts + 1] = string.format("%s %s (%.1f%%)", sp.n or ("Spell " .. tostring(sp.id)), shortNum(sp.a), sp.p or 0)
			end
			return table.concat(parts, ", ")
		end
		if recap.d and #recap.d > 0 then lines[#lines + 1] = ""; lines[#lines + 1] = "My Top Damage: " .. fmtTop(recap.d) end
		if recap.h and #recap.h > 0 then lines[#lines + 1] = "My Top Healing: " .. fmtTop(recap.h) end
	end
	return table.concat(lines, "\n")
end

-- longest win and loss streaks, and the current streak (list newest first)
function D.Streaks(list)
	local bestW, bestL, cur, curType = 0, 0, 0, nil
	for i = #list, 1, -1 do
		local r = list[i].result
		if r == "W" or r == "L" then
			if r == curType then cur = cur + 1 else cur, curType = 1, r end
			if r == "W" then bestW = math.max(bestW, cur) else bestL = math.max(bestL, cur) end
		elseif r == "A" then
			cur, curType = 0, nil
		end
	end
	return bestW, bestL, cur, curType
end

local function ShortNum(n)
	if not n then return "0" end
	if n >= 1e6 then return string.format("%.1fM", n / 1e6) end
	if n >= 1e3 then return string.format("%.0fk", n / 1e3) end
	return tostring(math.floor(n + 0.5))
end

local function ClockStr(sec)
	if not sec then return "?" end
	return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

-- Head-to-head record with and against a specific player across the given match list
-- (counts Solo Shuffle per-round pairings accurately when round data exists).
function D.PlayerHeadToHead(list, targetName)
	if not targetName or targetName == "" then return nil end
	local targetLo = targetName:lower()
	local targetShort = targetLo:match("^([^-]+)") or targetLo
	local hasRealm = targetLo:find("-", 1, true) ~= nil
	local function matches(n)
		if not n then return false end
		local lo = n:lower()
		if hasRealm then return lo == targetLo end
		return lo == targetLo or (lo:match("^([^-]+)") or lo) == targetShort
	end
	local res = {
		name = targetName, matches = 0, lastT = nil,
		withW = 0, withL = 0, withG = 0,
		againstW = 0, againstL = 0, againstG = 0,
	}
	for _, s in ipairs(list or {}) do
		local hit = false
		if s.shuffleRounds then
			for _, r in ipairs(s.shuffleRounds) do
				local inAlly, inEnemy = false, false
				for _, n in ipairs(r.allies or {}) do if matches(n) then inAlly = true break end end
				if not inAlly then
					for _, n in ipairs(r.enemies or {}) do if matches(n) then inEnemy = true break end end
				end
				if inAlly then
					hit = true
					res.withG = res.withG + 1
					if r.won == true then res.withW = res.withW + 1 elseif r.won == false then res.withL = res.withL + 1 end
				elseif inEnemy then
					hit = true
					res.againstG = res.againstG + 1
					if r.won == true then res.againstW = res.againstW + 1 elseif r.won == false then res.againstL = res.againstL + 1 end
				end
			end
		else
			local inAlly, inEnemy = false, false
			for _, n in ipairs(s.allies or {}) do if matches(n) then inAlly = true break end end
			if not inAlly then
				for _, n in ipairs(s.enemies or {}) do if matches(n) then inEnemy = true break end end
			end
			if inAlly then
				hit = true
				res.withG = res.withG + 1
				if s.result == "W" then res.withW = res.withW + 1 elseif s.result == "L" then res.withL = res.withL + 1 end
			elseif inEnemy then
				hit = true
				res.againstG = res.againstG + 1
				if s.result == "W" then res.againstW = res.againstW + 1 elseif s.result == "L" then res.againstL = res.againstL + 1 end
			end
		end
		if hit then
			res.matches = res.matches + 1
			if not res.lastT or (s.t and s.t > res.lastT) then res.lastT = s.t end
		end
	end
	local wDec = res.withW + res.withL
	local aDec = res.againstW + res.againstL
	res.winRateWith = wDec > 0 and (res.withW / wDec) or nil
	res.winRateAgainst = aDec > 0 and (res.againstW / aDec) or nil
	return res
end

-- Best Duo (highest win rate teammate) and Biggest Nemesis (lowest win rate opponent).
function D.RivalsAndDuos(list, minGames)
	minGames = minGames or 3
	local bestDuo, nemesis
	for _, g in ipairs(D.Group(list or {}, "teammate")) do
		if g.games >= minGames and g.winRate then
			if not bestDuo or g.winRate > bestDuo.winRate or (g.winRate == bestDuo.winRate and g.games > bestDuo.games) then
				bestDuo = g
			end
		end
	end
	for _, g in ipairs(D.Group(list or {}, "opponent")) do
		if g.games >= minGames and g.winRate then
			if not nemesis or g.winRate < nemesis.winRate or (g.winRate == nemesis.winRate and g.games > nemesis.games) then
				nemesis = g
			end
		end
	end
	return { bestDuo = bestDuo, nemesis = nemesis }
end

-- M+ key-level distribution (timed vs depleted vs abandoned per key level + summary metrics).
function D.KeyLevelDist(list)
	local byLvl = {}
	local total, timed, depleted, abandoned, sumLvl, sumDeaths, deathN, zeroDeath, bestKey = 0, 0, 0, 0, 0, 0, 0, 0, 0
	for _, s in ipairs(list or {}) do
		if (s.mode or D.ModeOf(s.bracket)) == "mplus" and s.keyLevel and s.keyLevel > 0 then
			total = total + 1
			sumLvl = sumLvl + s.keyLevel
			local e = byLvl[s.keyLevel] or { level = s.keyLevel, total = 0, timed = 0, depleted = 0, abandoned = 0 }
			byLvl[s.keyLevel] = e
			e.total = e.total + 1
			if s.result == "W" then
				timed = timed + 1
				e.timed = e.timed + 1
				if s.keyLevel > bestKey then bestKey = s.keyLevel end
			elseif s.result == "A" then
				abandoned = abandoned + 1
				e.abandoned = e.abandoned + 1
			else
				depleted = depleted + 1
				e.depleted = e.depleted + 1
			end
			if s.pveDeaths ~= nil then
				sumDeaths = sumDeaths + s.pveDeaths
				deathN = deathN + 1
				if s.pveDeaths == 0 and s.result ~= "A" then zeroDeath = zeroDeath + 1 end
			end
		end
	end
	local levels = {}
	for _, e in pairs(byLvl) do levels[#levels + 1] = e end
	table.sort(levels, function(a, b) return a.level < b.level end)
	return {
		levels = levels, total = total, timed = timed, depleted = depleted, abandoned = abandoned,
		timedRate = total > 0 and (timed / total) or nil,
		avgKey = total > 0 and (sumLvl / total) or nil,
		avgDeaths = deathN > 0 and (sumDeaths / deathN) or nil,
		zeroDeath = zeroDeath, bestKey = bestKey > 0 and bestKey or nil,
	}
end

-- 8-Dungeon Season Matrix for Mythic+: shows every dungeon in the active rotation (plus any
-- extra dungeons present in `list`), best timed key, best depleted key, timed rate, fastest run,
-- average party deaths, and flags the lowest-bestTimed dungeon(s) as push targets.
function D.MPlusDungeonMatrix(list, includeRotation)
	if includeRotation == nil then includeRotation = true end
	local byNorm = {}
	local function ensure(displayName)
		local k = NormDungeonName(displayName)
		if not k or k == "" then return nil end
		local row = byNorm[k]
		if not row then
			row = {
				map = displayName, norm = k, runs = 0, timed = 0, depleted = 0, abandoned = 0,
				bestTimed = nil, bestDepleted = nil, bestLevel = 0,
				fastestTimed = nil, deathSum = 0, deathN = 0, inRotation = false,
			}
			byNorm[k] = row
		end
		return row
	end
	if includeRotation then
		local liveFound = false
		if C_ChallengeMode and C_ChallengeMode.GetMapTable and C_ChallengeMode.GetMapUIInfo then
			local ok, tbl = pcall(C_ChallengeMode.GetMapTable)
			if ok and type(tbl) == "table" and #tbl > 0 then
				for _, id in ipairs(tbl) do
					local nOk, nm = pcall(C_ChallengeMode.GetMapUIInfo, id)
					if nOk and type(nm) == "string" and nm ~= "" then
						local r = ensure(nm)
						if r then r.inRotation = true; liveFound = true end
					end
				end
			end
		end
		if not liveFound then
			for _, nm in ipairs(MPLUS_S17_LIST) do
				local r = ensure(nm)
				if r then r.inRotation = true end
			end
		end
	end
	for _, s in ipairs(list or {}) do
		if (s.mode or D.ModeOf(s.bracket)) == "mplus" and s.map and s.map ~= "" then
			local row = ensure(s.map)
			if row then
				row.runs = row.runs + 1
				if s.pveDeaths ~= nil then row.deathSum, row.deathN = row.deathSum + s.pveDeaths, row.deathN + 1 end
				if s.result == "W" then
					row.timed = row.timed + 1
					local lvl = s.keyLevel or 0
					local upg = s.upgrade or 1
					if lvl > row.bestLevel then row.bestLevel = lvl end
					local bt = row.bestTimed
					if not bt or lvl > bt.level or (lvl == bt.level and upg > bt.upgrade)
						or (lvl == bt.level and upg == bt.upgrade and s.dur and bt.dur and s.dur < bt.dur) then
						row.bestTimed = { level = lvl, upgrade = upg, dur = s.dur, par = s.par, score = s.ratingAfter, summary = s }
					end
					if s.dur and s.dur > 0 and (not row.fastestTimed or s.dur < row.fastestTimed) then
						row.fastestTimed = s.dur
					end
				elseif s.result == "A" then
					row.abandoned = row.abandoned + 1
				else
					row.depleted = row.depleted + 1
					local lvl = s.keyLevel or 0
					local bd = row.bestDepleted
					if not bd or lvl > bd.level or (lvl == bd.level and s.dur and bd.dur and s.dur < bd.dur) then
						row.bestDepleted = { level = lvl, dur = s.dur, par = s.par, summary = s }
					end
				end
			end
		end
	end
	local rows = {}
	local minBest, anyTimed = math.huge, false
	local restrictRot = includeRotation and true or false
	for _, row in pairs(byNorm) do
		local dec = row.timed + row.depleted + row.abandoned
		row.timedRate = dec > 0 and (row.timed / dec) or nil
		row.avgDeaths = row.deathN > 0 and (row.deathSum / row.deathN) or nil
		if row.bestLevel > 0 then anyTimed = true end
		if (not restrictRot or row.inRotation) and row.bestLevel < minBest then minBest = row.bestLevel end
		rows[#rows + 1] = row
	end
	if anyTimed and minBest < math.huge then
		for _, row in ipairs(rows) do
			if (not restrictRot or row.inRotation) and row.bestLevel == minBest then row.isLowest = true end
		end
	end
	table.sort(rows, function(a, b)
		if a.inRotation ~= b.inRotation then return a.inRotation end
		if a.bestLevel ~= b.bestLevel then return a.bestLevel > b.bestLevel end
		if a.runs ~= b.runs then return a.runs > b.runs end
		return a.map < b.map
	end)
	return rows
end

-- Delve Nemesis (? and ??) boss attempt progression: tracks pulls, wipes, kills,
-- pulls-to-first-kill, fastest kill, longest wipe, and best DPS/HPS per (boss, difficulty).
function D.DelveBossProgress(list)
	local byKey = {}
	-- Walk oldest-first so pullsToFirstKill counts exact attempts in chronological order.
	for i = #(list or {}), 1, -1 do
		local s = list[i]
		if s.bracket == "delve-q" or s.bracket == "delve-qq" then
			local boss = (s.boss and s.boss ~= "") and s.boss or (s.map or "Nemesis Boss")
			local key = boss .. "|" .. s.bracket
			local b = byKey[key]
			if not b then
				b = {
					key = key, boss = boss, bracket = s.bracket,
					diffLabel = s.bracket == "delve-qq" and "??" or "?",
					map = s.map, attempts = 0, kills = 0, wipes = 0,
					durSum = 0, durN = 0, fastestKill = nil, longestWipe = nil,
					bestDPS = nil, bestHPS = nil, lastT = 0,
					pullsToFirstKill = nil, firstKillSummary = nil,
				}
				byKey[key] = b
			end
			b.attempts = b.attempts + 1
			if s.t and s.t > b.lastT then b.lastT = s.t end
			if s.result == "W" then
				b.kills = b.kills + 1
				if not b.pullsToFirstKill then
					b.pullsToFirstKill = b.attempts
					b.firstKillSummary = s
				end
				if s.dur and s.dur > 0 and (not b.fastestKill or s.dur < b.fastestKill) then b.fastestKill = s.dur end
			else
				b.wipes = b.wipes + 1
				if s.dur and s.dur > 0 and (not b.longestWipe or s.dur > b.longestWipe) then b.longestWipe = s.dur end
			end
			if s.dur and s.dur > 0 then
				b.durSum, b.durN = b.durSum + s.dur, b.durN + 1
				if s.dmg and s.dmg > 0 then
					local dps = s.dmg / s.dur
					if not b.bestDPS or dps > b.bestDPS then b.bestDPS = dps end
				end
				if s.heal and s.heal > 0 then
					local hps = s.heal / s.dur
					if not b.bestHPS or hps > b.bestHPS then b.bestHPS = hps end
				end
			end
		end
	end
	local out = {}
	for _, b in pairs(byKey) do
		b.killRate = b.attempts > 0 and (b.kills / b.attempts) or nil
		b.avgDur = b.durN > 0 and (b.durSum / b.durN) or nil
		out[#out + 1] = b
	end
	table.sort(out, function(x, y)
		if x.bracket ~= y.bracket then return x.bracket == "delve-qq" end
		if x.attempts ~= y.attempts then return x.attempts > y.attempts end
		return x.lastT > y.lastT
	end)
	return out
end

-- Returns (attemptIndex, totalAttempts) for a ? / ?? Nemesis boss summary within `list` (newest-first).
function D.DelveAttemptInfo(list, target)
	if not (target and (target.bracket == "delve-q" or target.bracket == "delve-qq")) then return nil, nil end
	local boss = (target.boss and target.boss ~= "") and target.boss or target.map
	local same = {}
	for i = #(list or {}), 1, -1 do
		local s = list[i]
		if s.bracket == target.bracket and (((s.boss and s.boss ~= "") and s.boss or s.map) == boss) then
			same[#same + 1] = s
		end
	end
	for idx, s in ipairs(same) do
		if s.i == target.i or (s.t == target.t and s.char == target.char) then
			return idx, #same
		end
	end
	return nil, #same
end

-- Raid per-boss progression stats (kills, wipes, kill %, fastest kill, best DPS/HPS).
function D.BossProgress(list)
	local byBoss = {}
	for _, s in ipairs(list or {}) do
		if (s.mode or D.ModeOf(s.bracket)) == "raid" and s.boss then
			local b = byBoss[s.boss] or {
				boss = s.boss, raid = s.map, pulls = 0, kills = 0, wipes = 0,
				durSum = 0, durN = 0, fastestKill = nil, bestDPS = nil, bestHPS = nil, lastT = 0,
			}
			byBoss[s.boss] = b
			b.pulls = b.pulls + 1
			if s.t and s.t > b.lastT then b.lastT = s.t end
			if s.result == "W" then
				b.kills = b.kills + 1
				if s.dur and s.dur > 0 and (not b.fastestKill or s.dur < b.fastestKill) then b.fastestKill = s.dur end
			else
				b.wipes = b.wipes + 1
			end
			if s.dur and s.dur > 0 then
				b.durSum, b.durN = b.durSum + s.dur, b.durN + 1
				if s.dmg and s.dmg > 0 then
					local dps = s.dmg / s.dur
					if not b.bestDPS or dps > b.bestDPS then b.bestDPS = dps end
				end
				if s.heal and s.heal > 0 then
					local hps = s.heal / s.dur
					if not b.bestHPS or hps > b.bestHPS then b.bestHPS = hps end
				end
			end
		end
	end
	local out = {}
	for _, b in pairs(byBoss) do
		b.killRate = b.pulls > 0 and (b.kills / b.pulls) or nil
		b.avgDur = b.durN > 0 and (b.durSum / b.durN) or nil
		out[#out + 1] = b
	end
	table.sort(out, function(x, y)
		if x.pulls ~= y.pulls then return x.pulls > y.pulls end
		return x.lastT > y.lastT
	end)
	return out
end

-- Oldest-first performance points for M+ (score, keyLevel, dps) and Raid (dps, hps) charts.
function D.PvETrendPoints(list)
	local out = {}
	for i = #(list or {}), 1, -1 do
		local s = list[i]
		local dps = (s.dmg and s.dur and s.dur > 0) and (s.dmg / s.dur) or nil
		local hps = (s.heal and s.dur and s.dur > 0) and (s.heal / s.dur) or nil
		out[#out + 1] = {
			summary = s, t = s.t, map = s.map, boss = s.boss, result = s.result,
			score = s.ratingAfter, keyLevel = s.keyLevel, upgrade = s.upgrade,
			dps = dps, hps = hps,
		}
	end
	return out
end

-- Clickable Hall of Fame / Personal Records from a match / run / raid list.
-- Tailors cards to mode ("pvp" | "mplus" | "raid"). Every card includes spec and tier styling.
local RAID_DIFF_RANK = { ["raid-lfr"] = 1, raid = 2, ["raid-normal"] = 2, ["raid-heroic"] = 3, ["raid-mythic"] = 4 }
local RAID_DIFF_NAME = { ["raid-lfr"] = "LFR", raid = "Raid", ["raid-normal"] = "Normal", ["raid-heroic"] = "Heroic", ["raid-mythic"] = "Mythic" }

function D.PersonalRecords(list, specName, mode)
	specName = specName or function(id) return id and ("Spec " .. tostring(id)) or "?" end
	local peak, peakMMR, highKey, cleanKey, bloodyKey, highDiff, dmg, heal, dps, hps, dtak, kb, hk, deaths, intr, disp, fastWin, longMatch, longKill
	local bestWin, bestWinSum, curWin = 0, nil, 0
	local bestLoss, bestLossSum, curLoss = 0, nil, 0
	local wipesByBoss, wipeSumByBoss = {}, {}
	local function mmrOf(s)
		if s.mmrAfter and s.mmrAfter > 0 then return s.mmrAfter end
		if s.mmr and s.mmr > 0 then return s.mmr end
		return nil
	end
	for i = #(list or {}), 1, -1 do
		local s = list[i]
		-- Abandoned M+ keys are kept completely out of Hall of Fame / personal records
		-- (they break an active timed streak, without counting as a deplete streak or any record).
		if s.result == "A" then
			curWin, curLoss = 0, 0
		else
		if s.result == "W" then
			curWin = curWin + 1
			curLoss = 0
			if curWin > bestWin then bestWin, bestWinSum = curWin, s end
		elseif s.result == "L" then
			curLoss = curLoss + 1
			curWin = 0
			if curLoss > bestLoss then bestLoss, bestLossSum = curLoss, s end
			if s.boss then
				wipesByBoss[s.boss] = (wipesByBoss[s.boss] or 0) + 1
				wipeSumByBoss[s.boss] = s
			end
		end
		if s.ratingAfter and s.ratingAfter > 0 and (not peak or s.ratingAfter > peak.ratingAfter) then peak = s end
		local mv = mmrOf(s)
		if mv and (not peakMMR or mv > mmrOf(peakMMR)) then peakMMR = s end
		if s.keyLevel and s.keyLevel > 0 and s.result == "W" then
			if not highKey or s.keyLevel > highKey.keyLevel or (s.keyLevel == highKey.keyLevel and (s.upgrade or 0) > (highKey.upgrade or 0)) then
				highKey = s
			end
		end
		if s.pveDeaths ~= nil then
			if s.result == "W" and (not cleanKey or s.pveDeaths < cleanKey.pveDeaths or (s.pveDeaths == cleanKey.pveDeaths and (s.keyLevel or 0) > (cleanKey.keyLevel or 0))) then
				cleanKey = s
			end
			if s.pveDeaths > 0 and (not bloodyKey or s.pveDeaths > bloodyKey.pveDeaths) then bloodyKey = s end
		end
		if s.result == "W" and s.bracket and RAID_DIFF_RANK[s.bracket] then
			if not highDiff or RAID_DIFF_RANK[s.bracket] > RAID_DIFF_RANK[highDiff.bracket] then highDiff = s end
		end
		if s.dmg and s.dmg > 0 and (not dmg or s.dmg > dmg.dmg) then dmg = s end
		if s.heal and s.heal > 0 and (not heal or s.heal > heal.heal) then heal = s end
		if s.dur and s.dur >= 30 then
			if s.dmg and s.dmg > 0 then
				local v = s.dmg / s.dur
				if not dps or v > (dps.dmg / dps.dur) then dps = s end
			end
			if s.heal and s.heal > 0 then
				local hv = s.heal / s.dur
				if not hps or hv > (hps.heal / hps.dur) then hps = s end
			end
		end
		if s.dtak and s.dtak > 0 and (not dtak or s.dtak > dtak.dtak) then dtak = s end
		if s.kb and s.kb > 0 and (not kb or s.kb > kb.kb) then kb = s end
		if s.hk and s.hk > 0 and (not hk or s.hk > hk.hk) then hk = s end
		if s.deaths and s.deaths > 0 and (not deaths or s.deaths > deaths.deaths) then deaths = s end
		if s.int and s.int > 0 and (not intr or s.int > intr.int) then intr = s end
		if s.disp and s.disp > 0 and (not disp or s.disp > disp.disp) then disp = s end
		if s.result == "W" and s.dur and s.dur > 0 then
			if not fastWin or s.dur < fastWin.dur then fastWin = s end
			if not longKill or s.dur > longKill.dur then longKill = s end
		end
		if s.dur and s.dur > 0 and (not longMatch or s.dur > longMatch.dur) then longMatch = s end
		end
	end
	local BRACKET_NAME = {
		blitz = "Blitz", ["blitz-u"] = "Blitz",
		shuffle = "Shuffle", ["shuffle-u"] = "Shuffle",
		["2v2"] = "2v2", ["3v3"] = "3v3", rbg = "RBG", bg = "BG", skirmish = "Skirmish", brawl = "Brawl",
		mplus = "Mythic+", ["raid-lfr"] = "LFR", ["raid-normal"] = "Normal", ["raid-heroic"] = "Heroic", ["raid-mythic"] = "Mythic", raid = "Raid",
		delve = "Delve", ["delve-q"] = "? Boss", ["delve-qq"] = "?? Boss",
	}
	local function br(s)
		local b = s and s.bracket
		return b and (BRACKET_NAME[b] or (b:sub(1, 1):upper() .. b:sub(2))) or nil
	end
	local function sp(s) return (s and s.spec and s.spec ~= 0) and specName(s.spec) or "?" end
	local function sea(s) return (s and s.season) and D.SeasonName(s.season, mode) or nil end
	local function place(s) return s and (s.boss or s.map) or "?" end
	local function keyTag(s) return s and s.keyLevel and ("+" .. s.keyLevel) or nil end
	local function subParts(a, b, c)
		local p = {}
		if a and a ~= "" then p[#p + 1] = a end
		if b and b ~= "" then p[#p + 1] = b end
		if c and c ~= "" then p[#p + 1] = c end
		return table.concat(p, " · ")
	end
	local out = {}
	local function push(id, label, value, sub, summary, tier)
		if summary then
			out[#out + 1] = { id = id, label = label, value = value, sub = sub, summary = summary, tier = tier, spec = summary.spec }
		end
	end

	if mode == "mplus" then
		if peak then push("peak", "Peak M+ Score", tostring(peak.ratingAfter), subParts(sp(peak), sea(peak), peak.map), peak, "gold") end
		if highKey then
			local u = (highKey.upgrade and highKey.upgrade > 0) and (" (+" .. highKey.upgrade .. ")") or ""
			push("highKey", "Highest Key Timed", "+" .. highKey.keyLevel .. u, subParts(sp(highKey), highKey.map, ClockStr(highKey.dur)), highKey, "gold")
		end
		if bestWin >= 2 and bestWinSum then push("streak", "Best Timed Streak", bestWin .. " Keys", subParts(sp(bestWinSum), sea(bestWinSum), date("%m/%d", bestWinSum.t)), bestWinSum, "accent") end
		if bestLoss >= 2 and bestLossSum then push("lossStreak", "Deplete Streak", bestLoss .. " Keys", subParts(sp(bestLossSum), sea(bestLossSum), date("%m/%d", bestLossSum.t)), bestLossSum, "red") end
		if dmg then push("dmg", "Top Overall Damage", ShortNum(dmg.dmg), subParts(sp(dmg), keyTag(dmg), dmg.map), dmg, "orange") end
		if heal then push("heal", "Top Overall Healing", ShortNum(heal.heal), subParts(sp(heal), keyTag(heal), heal.map), heal, "green") end
		if dps then push("dps", "Top Overall DPS", ShortNum(dps.dmg / dps.dur) .. "/s", subParts(sp(dps), keyTag(dps), dps.map), dps, "orange") end
		if hps then push("hps", "Top Overall HPS", ShortNum(hps.heal / hps.dur) .. "/s", subParts(sp(hps), keyTag(hps), hps.map), hps, "green") end
		if dtak then push("dtak", "Most Damage Taken", ShortNum(dtak.dtak), subParts(sp(dtak), keyTag(dtak), dtak.map), dtak, "blue") end
		if intr then push("int", "Most Interrupts", tostring(intr.int), subParts(sp(intr), keyTag(intr), intr.map), intr, "blue") end
		if disp then push("disp", "Most Dispels", tostring(disp.disp), subParts(sp(disp), keyTag(disp), disp.map), disp, "green") end
		if deaths then push("deaths", "Most Personal Deaths", tostring(deaths.deaths), subParts(sp(deaths), keyTag(deaths), deaths.map), deaths, "red") end
		if cleanKey then push("cleanKey", cleanKey.pveDeaths == 0 and "Deathless Key" or "Cleanest Timed Key", cleanKey.pveDeaths .. " Deaths", subParts(sp(cleanKey), keyTag(cleanKey), cleanKey.map), cleanKey, "accent") end
		if bloodyKey then push("bloodyKey", "Bloodiest Key", bloodyKey.pveDeaths .. " Deaths", subParts(sp(bloodyKey), keyTag(bloodyKey), bloodyKey.map), bloodyKey, "red") end
		if fastWin then push("fast", "Fastest Timed Key", ClockStr(fastWin.dur), subParts(sp(fastWin), keyTag(fastWin), fastWin.map), fastWin, "accent") end
		if longMatch then push("long", "Longest Run", ClockStr(longMatch.dur), subParts(sp(longMatch), keyTag(longMatch), longMatch.map), longMatch, "plum") end
		return out
	elseif mode == "raid" then
		local topWipeBoss, topWipes = nil, 0
		for b, n in pairs(wipesByBoss) do if n > topWipes then topWipeBoss, topWipes = b, n end end
		if highDiff then push("highDiff", "Highest Kill", RAID_DIFF_NAME[highDiff.bracket] or "Raid", subParts(sp(highDiff), highDiff.boss, highDiff.map), highDiff, "gold") end
		if dps then push("dps", "Top Boss DPS", ShortNum(dps.dmg / dps.dur) .. "/s", subParts(sp(dps), br(dps), place(dps)), dps, "gold") end
		if bestWin >= 2 and bestWinSum then push("streak", "Best Kill Streak", bestWin .. " Kills", subParts(sp(bestWinSum), place(bestWinSum), date("%m/%d", bestWinSum.t)), bestWinSum, "accent") end
		if topWipeBoss and topWipes >= 2 then push("mostWipes", "Most Boss Wipes", topWipes .. " Wipes", subParts(sp(wipeSumByBoss[topWipeBoss]), topWipeBoss, wipeSumByBoss[topWipeBoss].map), wipeSumByBoss[topWipeBoss], "red") end
		if dmg then push("dmg", "Top Boss Damage", ShortNum(dmg.dmg), subParts(sp(dmg), br(dmg), place(dmg)), dmg, "orange") end
		if heal then push("heal", "Top Boss Healing", ShortNum(heal.heal), subParts(sp(heal), br(heal), place(heal)), heal, "green") end
		if hps then push("hps", "Top Boss HPS", ShortNum(hps.heal / hps.dur) .. "/s", subParts(sp(hps), br(hps), place(hps)), hps, "green") end
		if dtak then push("dtak", "Most Damage Taken", ShortNum(dtak.dtak), subParts(sp(dtak), br(dtak), place(dtak)), dtak, "blue") end
		if intr then push("int", "Most Interrupts", tostring(intr.int), subParts(sp(intr), br(intr), place(intr)), intr, "blue") end
		if disp then push("disp", "Most Dispels", tostring(disp.disp), subParts(sp(disp), br(disp), place(disp)), disp, "green") end
		if deaths then push("deaths", "Most Personal Deaths", tostring(deaths.deaths), subParts(sp(deaths), br(deaths), place(deaths)), deaths, "red") end
		if bloodyKey then push("bloodyKey", "Bloodiest Pull", bloodyKey.pveDeaths .. " Deaths", subParts(sp(bloodyKey), br(bloodyKey), place(bloodyKey)), bloodyKey, "red") end
		if bestLoss >= 2 and bestLossSum then push("lossStreak", "Longest Wipe Streak", bestLoss .. " Wipes", subParts(sp(bestLossSum), place(bestLossSum), date("%m/%d", bestLossSum.t)), bestLossSum, "red") end
		if fastWin then push("fast", "Fastest Boss Kill", ClockStr(fastWin.dur), subParts(sp(fastWin), br(fastWin), place(fastWin)), fastWin, "accent") end
		if longKill then push("longKill", "Longest Boss Kill", ClockStr(longKill.dur), subParts(sp(longKill), br(longKill), place(longKill)), longKill, "plum") end
		if longMatch and longMatch ~= longKill then push("long", "Longest Pull", ClockStr(longMatch.dur), subParts(sp(longMatch), br(longMatch), place(longMatch)), longMatch, "plum") end
		return out
	elseif mode == "delves" then
		local qqKill, qKill, highTier, fastDelve, fastQQ
		local bossProgress = D.DelveBossProgress(list)
		local topAttempts = bossProgress[1]
		for _, bp in ipairs(bossProgress) do
			if bp.attempts > (topAttempts and topAttempts.attempts or 0) then topAttempts = bp end
		end
		for _, s in ipairs(list or {}) do
			if s.bracket == "delve-qq" and s.result == "W" then
				if not qqKill or (s.t or 0) > (qqKill.t or 0) then qqKill = s end
				if s.dur and s.dur > 0 and (not fastQQ or s.dur < fastQQ.dur) then fastQQ = s end
			elseif s.bracket == "delve-q" and s.result == "W" then
				if not qKill or (s.t or 0) > (qKill.t or 0) then qKill = s end
			elseif s.bracket == "delve" and s.result == "W" then
				if s.keyLevel and s.keyLevel > 0 and (not highTier or s.keyLevel > highTier.keyLevel) then highTier = s end
				if s.dur and s.dur > 0 and (not fastDelve or s.dur < fastDelve.dur) then fastDelve = s end
			end
		end
		if qqKill then push("qqKill", "?? Nemesis Slain", qqKill.boss or qqKill.map or "?? Boss", subParts(sp(qqKill), ClockStr(qqKill.dur), date("%m/%d", qqKill.t)), qqKill, "gold") end
		if qKill then push("qKill", "? Nemesis Slain", qKill.boss or qKill.map or "? Boss", subParts(sp(qKill), ClockStr(qKill.dur), date("%m/%d", qKill.t)), qKill, "gold") end
		if highTier then push("highTier", "Highest Delve Tier", "Tier " .. highTier.keyLevel, subParts(sp(highTier), highTier.map, ClockStr(highTier.dur)), highTier, "gold") end
		if topAttempts and topAttempts.attempts >= 1 then
			local ref = topAttempts.firstKillSummary
			if not ref then
				for _, s in ipairs(list or {}) do
					if s.bracket == topAttempts.bracket and (((s.boss and s.boss ~= "") and s.boss or s.map) == topAttempts.boss) then ref = s break end
				end
			end
			local statusStr = topAttempts.kills > 0
				and ("Killed pull #" .. tostring(topAttempts.pullsToFirstKill or topAttempts.attempts))
				or (topAttempts.wipes .. " wipes so far")
			push("delveAttempts", topAttempts.diffLabel .. " Boss Attempts", topAttempts.attempts .. " Pulls", subParts(topAttempts.boss, statusStr), ref, "red")
		end
		if fastQQ then push("fastQQ", "Fastest ?? Kill", ClockStr(fastQQ.dur), subParts(sp(fastQQ), fastQQ.boss or fastQQ.map), fastQQ, "accent") end
		if fastDelve then push("fastDelve", "Fastest Delve Clear", ClockStr(fastDelve.dur), subParts(sp(fastDelve), fastDelve.keyLevel and ("T" .. fastDelve.keyLevel) or nil, fastDelve.map), fastDelve, "accent") end
		if bestWin >= 2 and bestWinSum then push("streak", "Best Clear Streak", bestWin .. " Runs", subParts(sp(bestWinSum), place(bestWinSum), date("%m/%d", bestWinSum.t)), bestWinSum, "accent") end
		if dps then push("dps", "Top DPS", ShortNum(dps.dmg / dps.dur) .. "/s", subParts(sp(dps), br(dps), place(dps)), dps, "orange") end
		if dmg then push("dmg", "Top Damage", ShortNum(dmg.dmg), subParts(sp(dmg), br(dmg), place(dmg)), dmg, "orange") end
		if heal then push("heal", "Top Healing", ShortNum(heal.heal), subParts(sp(heal), br(heal), place(heal)), heal, "green") end
		if hps then push("hps", "Top HPS", ShortNum(hps.heal / hps.dur) .. "/s", subParts(sp(hps), br(hps), place(hps)), hps, "green") end
		if dtak then push("dtak", "Most Damage Taken", ShortNum(dtak.dtak), subParts(sp(dtak), br(dtak), place(dtak)), dtak, "blue") end
		if intr then push("int", "Most Interrupts", tostring(intr.int), subParts(sp(intr), br(intr), place(intr)), intr, "blue") end
		if longMatch then push("long", "Longest Delve / Pull", ClockStr(longMatch.dur), subParts(sp(longMatch), br(longMatch), place(longMatch)), longMatch, "plum") end
		return out
	end

	local allShuffle = #(list or {}) > 0
	for _, s in ipairs(list or {}) do
		if not IsShuffle(s) then allShuffle = false break end
	end
	local winStreakVal = allShuffle and (bestWin .. " Lobbies") or (bestWin .. "W")
	local lossStreakVal = allShuffle and (bestLoss .. " Lobbies") or (bestLoss .. "L")
	local winStreakLbl = allShuffle and "Best Win Streak (Lobbies)" or "Best Win Streak"
	local lossStreakLbl = allShuffle and "Loss Streak (Lobbies)" or "Longest Loss Streak"
	if peak then push("peak", "Peak Rating", tostring(peak.ratingAfter), subParts(sp(peak), br(peak), sea(peak) or peak.map or "?"), peak, "gold") end
	if peakMMR then push("peakMMR", "Peak MMR", tostring(mmrOf(peakMMR)), subParts(sp(peakMMR), br(peakMMR), sea(peakMMR) or peakMMR.map or "?"), peakMMR, "gold") end
	if bestWin >= 2 and bestWinSum then push("streak", winStreakLbl, winStreakVal, subParts(sp(bestWinSum), sea(bestWinSum), date("%m/%d", bestWinSum.t)), bestWinSum, "accent") end
	if bestLoss >= 2 and bestLossSum then push("lossStreak", lossStreakLbl, lossStreakVal, subParts(sp(bestLossSum), sea(bestLossSum), date("%m/%d", bestLossSum.t)), bestLossSum, "red") end
	if dmg then push("dmg", "Top Damage", ShortNum(dmg.dmg), subParts(sp(dmg), dmg.map or "?", ClockStr(dmg.dur)), dmg, "orange") end
	if heal then push("heal", "Top Healing", ShortNum(heal.heal), subParts(sp(heal), heal.map or "?", ClockStr(heal.dur)), heal, "green") end
	if dps then push("dps", "Top DPS", ShortNum(dps.dmg / dps.dur) .. "/s", subParts(sp(dps), dps.map or "?", ClockStr(dps.dur)), dps, "orange") end
	if hps then push("hps", "Top HPS", ShortNum(hps.heal / hps.dur) .. "/s", subParts(sp(hps), hps.map or "?", ClockStr(hps.dur)), hps, "green") end
	if dtak then push("dtak", "Most Damage Taken", ShortNum(dtak.dtak), subParts(sp(dtak), dtak.map or "?", ClockStr(dtak.dur)), dtak, "blue") end
	if kb then push("kb", "Most Killing Blows", tostring(kb.kb), subParts(sp(kb), kb.map or "?", kb.result), kb, "red") end
	if hk then push("hk", "Most Assists", tostring(hk.hk), subParts(sp(hk), hk.map or "?", hk.result), hk, "blue") end
	if deaths then push("deaths", "Most Deaths", tostring(deaths.deaths), subParts(sp(deaths), deaths.map or "?", deaths.result), deaths, "red") end
	if intr then push("int", "Most Interrupts", tostring(intr.int), subParts(sp(intr), intr.map or "?", intr.result), intr, "blue") end
	if disp then push("disp", "Most Dispels", tostring(disp.disp), subParts(sp(disp), disp.map or "?", disp.result), disp, "green") end
	if fastWin then push("fast", "Fastest Win", ClockStr(fastWin.dur), subParts(sp(fastWin), fastWin.map or "?", br(fastWin)), fastWin, "accent") end
	if longMatch then push("long", "Longest Match", ClockStr(longMatch.dur), subParts(sp(longMatch), longMatch.map or "?", br(longMatch)), longMatch, "plum") end
	return out
end

-- Solo Shuffle lobby breakdown: each player's round W-L and your record with/against them.
function D.ShuffleLobby(m)
	if not (m and (m.bracket == "shuffle" or m.bracket == "shuffle-u") and (m.srounds or m.rstats) and Codec.ParseRounds) then
		return nil
	end
	local rounds = Codec.ParseRounds(m.srounds, m.rstats, m.players, m.me)
	if #rounds == 0 then return nil end
	local lobby = {}
	for pi = 1, #(m.players or {}) do
		lobby[pi] = { w = 0, l = 0, withW = 0, withL = 0, vsW = 0, vsL = 0 }
	end
	local any = false
	for _, r in ipairs(rounds) do
		if r.won ~= nil then
			local allySet = {}
			for _, idx in ipairs(r.allies or {}) do allySet[idx] = true end
			for pi = 1, #(m.players or {}) do
				local st = r.stats and r.stats[pi]
				local side = st and st.side
				if side == nil and #r.allies > 0 then side = (pi == m.me or allySet[pi]) and 0 or 1 end
				if side == 0 or side == 1 then
					any = true
					local row = lobby[pi]
					local wonThis = (side == 0 and r.won) or (side == 1 and not r.won)
					if wonThis then row.w = row.w + 1 else row.l = row.l + 1 end
					if pi ~= m.me then
						if side == 0 then
							if r.won then row.withW = row.withW + 1 else row.withL = row.withL + 1 end
						else
							if r.won then row.vsW = row.vsW + 1 else row.vsL = row.vsL + 1 end
						end
					end
				end
			end
		end
	end
	return any and lobby or nil
end

---------------------------------------------------------------------------
-- CSV export of a filtered list
---------------------------------------------------------------------------
local function csvField(v)
	v = tostring(v == nil and "" or v)
	if v:find('[,"\n]') then v = '"' .. v:gsub('"', '""') .. '"' end
	return v
end

function D.CSV(list, specName)
	specName = specName or tostring
	local lines = { "date,character,bracket,map,boss,key_level,result,rounds,rating_before,rating_after,mmr_before,mmr_after,team_mmr,enemy_mmr,duration_s,my_spec,damage,healing,killing_blows,deaths,interrupts,dispels,damage_taken,allies,enemy_specs" }
	for _, s in ipairs(list) do
		local enemies = {}
		for i, id in ipairs(s.enemySpecs or {}) do enemies[i] = specName(id) end
		local row = { date("%Y-%m-%d %H:%M", s.t), s.char, s.bracket, s.map, s.boss, s.keyLevel, s.result, s.rounds, s.rating, s.ratingAfter, s.mmr, s.mmrAfter,
			s.teamMMR, s.enemyMMR, s.dur, specName(s.spec), s.dmg, s.heal, s.kb, s.deaths, s.int, s.disp, s.dtak, table.concat(s.allies or {}, " "), table.concat(enemies, " ") }
		for i = 1, 25 do row[i] = csvField(row[i]) end
		lines[#lines + 1] = table.concat(row, ",", 1, 25)
	end
	return table.concat(lines, "\n")
end
