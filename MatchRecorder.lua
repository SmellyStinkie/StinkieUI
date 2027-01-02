-- StinkieUI: Match History recorder. At the end of every PvP match it reads Blizzard's final
-- scoreboard (readable once the match is over) and saves one compact line: bracket, map, result,
-- rating and MMR before/after, duration, your spec, hero talents, talent loadout and PvP talents,
-- and every player's class, spec, race, team, damage, healing, kills, deaths, rating, MMR and the
-- map's own stats (flag caps, bases, orbs...).
--
-- The recorder stays small: matches go into StinkieUIMatchInbox (a few hundred bytes each). The
-- full archive, browser and stats are the StinkieUI_History addon, which only loads when you open
-- it (/mh), so a big history never costs memory or loading time otherwise.
local _, ns = ...

local R = {}
ns.MatchRecorder = R

local issecret = ns.issecret
local function readable(v) return v ~= nil and not issecret(v) end
local function cfg() return ns.db.matchHistory end

---------------------------------------------------------------------------
-- Codec: one match <-> one line of text
--   top fields separated by ";", players by "^", player fields by ",", lists by "+", pairs by ":"
--   strings go through intern(s) -> token (the archive replaces repeated strings with "#n")
---------------------------------------------------------------------------
local C = {}
R.Codec = C
C.VERSION = 1

-- New fields go at the end so older lines keep decoding (missing trailing fields read as nil).
-- ilvl is no longer recorded (0.38.0); its slot stays so saved lines keep their layout.
-- queue: seconds in queue; srounds: Solo Shuffle rounds "won.duration.ally:ally.firstDeath/..."
-- (won 1/0/x, players by index); src: where the line came from ("RT" = Rated Tracker import);
-- rstats: Solo Shuffle per-round player stats "idx:side:dmg:heal:kb:deaths+.../..." (side 0=my team, 1=enemy).
C.TOP = { "t", "char", "bracket", "map", "mapID", "dur", "result", "rating", "ratingAfter", "mmr", "mmrAfter",
	"teamMMR", "enemyMMR", "spec", "hero", "loadout", "pvpTalents", "ilvl", "rounds", "season", "me", "team", "winner",
	"queue", "srounds", "src", "scoreA", "scoreH", "rstats", "keyLevel", "upgrade", "par", "boss", "pveDeaths", "affixes" }
C.TOP_STRING = { char = true, bracket = true, map = true, loadout = true, pvpTalents = true, result = true, srounds = true, src = true, rstats = true, boss = true, affixes = true }
C.NO_INTERN = { srounds = true, pvpTalents = true, rstats = true, affixes = true } -- unique per match: kept inline
C.PLAYER = { "name", "class", "spec", "race", "team", "role", "dmg", "heal", "kb", "deaths", "hk", "rating", "rchg", "mmr", "mmrchg", "stats", "int", "disp", "dtak" }
C.PLAYER_STRING = { name = true, race = true, stats = true }

local function clean(s)
	s = tostring(s or "")
	return (s:gsub("[;%^,#]", "_"))
end
C.Clean = clean

local function num(v)
	if type(v) ~= "number" then return "" end
	-- WoW's %d only takes 32-bit numbers; bigger whole numbers (huge damage, or "-1" stored as
	-- 4294967295 by other addons) are written with %.0f instead
	if v == math.floor(v) then
		if v >= -2147483648 and v <= 2147483647 then return string.format("%d", v) end
		return string.format("%.0f", v)
	end
	return string.format("%.1f", v)
end

function C.Encode(m, intern)
	intern = intern or function(s) return s end
	local out = { "v" .. C.VERSION }
	for _, k in ipairs(C.TOP) do
		local v = m[k]
		if C.TOP_STRING[k] then
			out[#out + 1] = (v ~= nil and v ~= "") and (C.NO_INTERN[k] and clean(v) or intern(clean(v))) or ""
		else
			out[#out + 1] = num(v)
		end
	end
	local players = {}
	for _, p in ipairs(m.players or {}) do
		local f = {}
		for _, k in ipairs(C.PLAYER) do
			local v = p[k]
			if C.PLAYER_STRING[k] then
				f[#f + 1] = (v ~= nil and v ~= "") and ((k == "stats") and clean(v) or intern(clean(v))) or ""
			else
				f[#f + 1] = num(v)
			end
		end
		players[#players + 1] = table.concat(f, ",")
	end
	out[#out + 1] = table.concat(players, "^")
	return table.concat(out, ";")
end

local function split(s, ch)
	local out = {}
	if s == nil or s == "" then return out end
	local esc = ch:gsub("%p", "%%%0")
	for piece in (s .. ch):gmatch("(.-)" .. esc) do out[#out + 1] = piece end
	return out
end
C.Split = split

function C.Decode(line, resolve)
	resolve = resolve or function(s) return s end
	local parts = split(line, ";")
	if parts[1] ~= "v1" then return nil end
	-- the player list is always the last part: lines saved before a field was added have fewer
	-- top fields, so their missing ones read as nil
	local last = #parts
	local m = {}
	for i, k in ipairs(C.TOP) do
		local v = (i + 1 < last) and parts[i + 1] or nil
		if v == nil or v == "" then
			m[k] = nil
		elseif C.TOP_STRING[k] then
			m[k] = C.NO_INTERN[k] and v or resolve(v)
		else
			m[k] = tonumber(v)
		end
	end
	m.players = {}
	local plist = (last >= 2) and parts[last] or ""
	if plist ~= "" then
		for _, pl in ipairs(split(plist, "^")) do
			local fields = split(pl, ",")
			local p = {}
			for i, k in ipairs(C.PLAYER) do
				local v = fields[i]
				if v == nil or v == "" then
					p[k] = nil
				elseif C.PLAYER_STRING[k] then
					p[k] = (k == "stats") and v or resolve(v)
				else
					p[k] = tonumber(v)
				end
			end
			m.players[#m.players + 1] = p
		end
	end
	return m
end

-- "12:3+44:1" -> { [12] = 3, [44] = 1 }
function C.ParseStats(s)
	local t = {}
	for id, v in tostring(s or ""):gmatch("(%d+):(%-?%d+)") do t[tonumber(id)] = tonumber(v) end
	return t
end

-- Parses srounds ("won.dur.ally:ally.fd/...") and rstats ("idx:side:dmg:heal:kb:deaths+.../...")
-- into a list of round tables ready for the Match History detail view.
function C.ParseRounds(srounds, rstats, players, meIdx)
	local srParts = (srounds and srounds ~= "") and split(srounds, "/") or {}
	local rsParts = (rstats and rstats ~= "") and split(rstats, "/") or {}
	local count = math.max(#srParts, #rsParts)
	if count == 0 then return {} end
	local rounds = {}
	for i = 1, count do
		local r = { n = i, allies = {}, stats = {}, hasStats = false }
		local allySet = {}
		local sr = srParts[i]
		if sr and sr ~= "" then
			local f = split(sr, ".")
			if f[1] == "1" then r.won = true elseif f[1] == "0" then r.won = false end
			local dur = tonumber(f[2])
			if dur and dur > 0 then r.dur = dur end
			for idx in tostring(f[3] or ""):gmatch("%d+") do
				idx = tonumber(idx)
				if idx and not allySet[idx] then
					allySet[idx] = true
					r.allies[#r.allies + 1] = idx
				end
			end
			local fd = tonumber(f[4])
			if fd and fd > 0 then r.firstDeath = fd end
		end
		local rs = rsParts[i]
		if rs and rs ~= "" then
			for _, entry in ipairs(split(rs, "+")) do
				if entry ~= "" then
					local f = split(entry, ":")
					local pIdx = tonumber(f[1])
					if pIdx then
						local side = tonumber(f[2])
						local dmg = tonumber(f[3])
						local heal = tonumber(f[4])
						local kb = tonumber(f[5])
						local deaths = tonumber(f[6])
						r.stats[pIdx] = { side = side, dmg = dmg, heal = heal, kb = kb, deaths = deaths }
						if dmg or heal or kb or deaths then r.hasStats = true end
						if side == 0 and pIdx ~= meIdx and not allySet[pIdx] then
							allySet[pIdx] = true
							r.allies[#r.allies + 1] = pIdx
						end
					end
				end
			end
		end
		-- Fill team sides from allies + me when rstats didn't record them (e.g. Rated Tracker imports)
		if players and meIdx and #r.allies > 0 then
			for pIdx = 1, #players do
				local st = r.stats[pIdx]
				if not st then st = {}; r.stats[pIdx] = st end
				if st.side == nil then
					st.side = (pIdx == meIdx or allySet[pIdx]) and 0 or 1
				end
			end
		end
		rounds[i] = r
	end
	return rounds
end

---------------------------------------------------------------------------
-- Reading the finished match
---------------------------------------------------------------------------
-- realm names the way the scoreboard writes them: spaces removed ("Area52", "Mal'Ganis")
function R.Realm(r) return (tostring(r or ""):gsub("%s", "")) end
-- Your own name and realm, kept from when they were readable: in a match the game can hide them,
-- and a hidden name can't be joined into the character key or compared.
local function MyRealm()
	local r = GetRealmName and GetRealmName()
	if readable(r) and r ~= "" then R.myRealm = R.Realm(r) end
	return R.myRealm or ""
end
local function MyName()
	local n = UnitName("player")
	if readable(n) then R.myName = n end
	return R.myName
end
R.MyName = MyName

local specByClassAndName = {}
local function SpecID(classID, specName)
	if not (classID and readable(specName)) or specName == "" then return nil end
	local key = classID .. ":" .. specName
	if specByClassAndName[key] ~= nil then return specByClassAndName[key] or nil end
	local found = false
	local n = C_SpecializationInfo and C_SpecializationInfo.GetNumSpecializationsForClassID and C_SpecializationInfo.GetNumSpecializationsForClassID(classID) or 0
	for i = 1, n do
		local id, name = GetSpecializationInfoForClassID(classID, i)
		if name == specName then found = id end
	end
	specByClassAndName[key] = found
	return found or nil
end

R.SpecID = function(...) return SpecID(...) end
local classIDByToken
local function ClassID(token)
	if not readable(token) then return nil end
	if not classIDByToken then
		classIDByToken = {}
		for i = 1, (GetNumClasses and GetNumClasses() or 13) do
			local _, file, id = GetClassInfo(i)
			if file then classIDByToken[file] = id end
		end
	end
	return classIDByToken[token]
end

function R.Bracket()
	local P = C_PvP
	if P.IsInBrawl and P.IsInBrawl() then return "brawl" end
	if P.IsRatedSoloShuffle and P.IsRatedSoloShuffle() then return "shuffle" end
	if P.IsSoloShuffle and P.IsSoloShuffle() then return "shuffle-u" end
	if P.IsRatedSoloRBG and P.IsRatedSoloRBG() then return "blitz" end
	if P.IsSoloRBG and P.IsSoloRBG() then return "blitz-u" end
	if P.IsRatedBattleground and P.IsRatedBattleground() then return "rbg" end
	if P.IsRatedArena and P.IsRatedArena() then return "arena" end -- 2v2 / 3v3 decided from the team size
	if P.IsArena and P.IsArena() then return "skirmish" end
	if P.IsBattleground and P.IsBattleground() then return "bg" end
	return nil
end

-- bracket -> settings key
R.ClassID = function(t) return ClassID(t) end

R.BRACKET_SETTING = {
	["2v2"] = "arena", ["3v3"] = "arena", arena = "arena",
	shuffle = "shuffle", ["shuffle-u"] = "unrated",
	blitz = "blitz", ["blitz-u"] = "unrated",
	rbg = "rbg", skirmish = "skirmish", bg = "battleground", brawl = "brawl",
}

local function StatsString(stats, names)
	if type(stats) ~= "table" then return nil end
	local parts = {}
	for _, s in ipairs(stats) do
		if readable(s.pvpStatID) and readable(s.pvpStatValue) then
			parts[#parts + 1] = s.pvpStatID .. ":" .. math.floor(s.pvpStatValue)
			if names and readable(s.name) and s.name ~= "" then names[s.pvpStatID] = s.name end
		end
	end
	return table.concat(parts, "+")
end

local function MyLoadout()
	if not cfg().talents then return nil end
	local ok, s = pcall(function()
		local configID = C_ClassTalents.GetActiveConfigID()
		return configID and C_Traits.GenerateImportString(configID)
	end)
	return (ok and readable(s)) and s or nil
end

local function MyPvpTalents()
	local ok, list = pcall(function() return C_SpecializationInfo.GetAllSelectedPvpTalentIDs() end)
	if not (ok and type(list) == "table") then return nil end
	local out = {}
	for _, id in ipairs(list) do if readable(id) then out[#out + 1] = tostring(id) end end
	return table.concat(out, "+")
end

-- Final battleground score from the score bar at the top of the screen: Alliance (left), Horde
-- (right). Resource maps use the two-bar widget; flag maps show a count per side ("2/3").
-- Returns nil when the score bar isn't there or its numbers are hidden.
local function Num(text)
	if not readable(text) then return nil end
	local n = tostring(text):match("(%d+)%s*/%s*%d+") or tostring(text):match("^%s*(%d+)%s*$")
	return n and tonumber(n) or nil
end

function R.ReadScore()
	local W = C_UIWidgetManager
	local T = Enum.UIWidgetVisualizationType
	if not (W and T and W.GetTopCenterWidgetSetID and W.GetAllWidgetsBySetID) then return nil end
	local setID = W.GetTopCenterWidgetSetID()
	if not setID then return nil end
	local widgets = {}
	for _, w in ipairs(W.GetAllWidgetsBySetID(setID) or {}) do widgets[#widgets + 1] = w end
	table.sort(widgets, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)
	local singles = {}
	for _, w in ipairs(widgets) do
		if w.widgetType == T.DoubleStatusBar and W.GetDoubleStatusBarWidgetVisualizationInfo then
			local i = W.GetDoubleStatusBarWidgetVisualizationInfo(w.widgetID)
			if i and (not readable(i.shownState) or i.shownState ~= 0)
				and readable(i.leftBarValue) and readable(i.rightBarValue) then
				return i.leftBarValue, i.rightBarValue
			end
		elseif T.DoubleIconAndText and w.widgetType == T.DoubleIconAndText and W.GetDoubleIconAndTextWidgetVisualizationInfo then
			local i = W.GetDoubleIconAndTextWidgetVisualizationInfo(w.widgetID)
			if i and (not readable(i.shownState) or i.shownState ~= 0) then
				local a, h = Num(i.leftText), Num(i.rightText)
				if a and h then return a, h end
			end
		elseif w.widgetType == T.IconAndText and W.GetIconAndTextWidgetVisualizationInfo then
			local i = W.GetIconAndTextWidgetVisualizationInfo(w.widgetID)
			local n = i and readable(i.shownState) and i.shownState ~= 0 and Num(i.text)
			if n then singles[#singles + 1] = n end
		end
	end
	if #singles == 2 then return singles[1], singles[2] end
	return nil
end

-- /stinkie score: what the score bar holds right now (for checking a map the reader gets wrong)
function R.DebugScore()
	local W = C_UIWidgetManager
	local setID = W and W.GetTopCenterWidgetSetID and W.GetTopCenterWidgetSetID()
	if not setID then ns:Print("No score bar here.") return end
	for _, w in ipairs(W.GetAllWidgetsBySetID(setID) or {}) do
		local text = ""
		pcall(function()
			local i = W.GetIconAndTextWidgetVisualizationInfo(w.widgetID)
			if i and readable(i.text) then text = i.text end
		end)
		ns:Print(string.format("widget %s type %s order %s %s", tostring(w.widgetID), tostring(w.widgetType), tostring(w.orderIndex), text))
	end
	local a, h = R.ReadScore()
	ns:Print("Score read: " .. (a and (a .. " - " .. h) or "none"))
end

-- Reads the scoreboard. Returns the match table, or nil + reason if it isn't readable yet.
function R.Read(statNames, heroNames)
	local bracket = R.Bracket()
	if not bracket then return nil, "not a PvP match" end
	local n = GetNumBattlefieldScores() or 0
	if n == 0 then return nil, "no scores yet" end
	local myGUID = UnitGUID("player")
	local myName = MyName()
	local myFull = myName and (myName .. "-" .. MyRealm()) or nil
	local players, me, guidToIdx = {}, nil, {}
	local seenTeam0, seenTeam1 = false, false
	for i = 1, n do
		local s = C_PvP.GetScoreInfo(i)
		if s then
			if not readable(s.damageDone) then return nil, "scores still hidden" end
			local classID = ClassID(s.classToken)
			local full = s.name
			if readable(full) and not full:find("-") then
				full = full .. "-" .. MyRealm()
			end
			local p = {
				name = readable(full) and full or nil, class = classID, spec = SpecID(classID, s.talentSpec), race = readable(s.raceName) and s.raceName or nil,
				team = readable(s.faction) and s.faction or nil, role = readable(s.roleAssigned) and s.roleAssigned or nil,
				dmg = s.damageDone,
				heal = readable(s.healingDone) and s.healingDone or 0,
				kb = readable(s.killingBlows) and s.killingBlows or 0,
				deaths = readable(s.deaths) and s.deaths or 0,
				hk = readable(s.honorableKills) and s.honorableKills or nil,
				rating = readable(s.rating) and s.rating or nil,
				rchg = readable(s.ratingChange) and s.ratingChange or nil,
				-- 0 MMR means the game didn't give one (not trackable), not an MMR of 0
				mmr = (readable(s.prematchMMR) and s.prematchMMR ~= 0) and s.prematchMMR or nil,
				mmrchg = readable(s.mmrChange) and s.mmrChange or nil,
				mmrpost = (readable(s.postmatchMMR) and s.postmatchMMR ~= 0) and s.postmatchMMR or nil,
				stats = StatsString(s.stats, statNames),
			}
			players[#players + 1] = p
			if p.team == 0 then seenTeam0 = true elseif p.team == 1 then seenTeam1 = true end
			if readable(s.guid) then guidToIdx[s.guid] = #players end
			local isMe
			if readable(s.guid) and readable(myGUID) then
				isMe = (s.guid == myGUID)
			else
				isMe = (readable(full) and myFull and full == myFull)
			end
			if isMe and not me then me = #players end
		end
	end
	local isBG = bracket == "blitz" or bracket == "rbg" or bracket == "bg" or bracket == "epic"
	if isBG and n > 0 and ((seenTeam0 and not seenTeam1) or (seenTeam1 and not seenTeam0)) then
		if SetBattlefieldScoreFaction then pcall(SetBattlefieldScoreFaction, nil) end
		return nil, "scoreboard filtered to one team"
	end
	-- names and GUIDs on the scoreboard can be hidden: ask for your own line and find it by its numbers
	if not me and C_PvP.GetScoreInfoByPlayerGuid and readable(myGUID) then
		local ok, s = pcall(C_PvP.GetScoreInfoByPlayerGuid, myGUID)
		if ok and s and readable(s.damageDone) and readable(s.healingDone) then
			local hits = {}
			local skb = readable(s.killingBlows) and s.killingBlows or 0
			for i, p in ipairs(players) do
				if p.dmg == s.damageDone and p.heal == s.healingDone and p.kb == skb
					and p.class == ClassID(s.classToken) then hits[#hits + 1] = i end
			end
			if #hits == 1 then me = hits[1] end
		end
	end
	if not me then
		if isBG and SetBattlefieldScoreFaction then pcall(SetBattlefieldScoreFaction, nil) end
		return nil, "you aren't on the scoreboard yet"
	end
	if not MyName() then return nil, "your name is hidden" end
	local mine = players[me]
	local rawTeam = GetBattlefieldArenaFaction and GetBattlefieldArenaFaction()
	local myTeam = (readable(rawTeam) and rawTeam) or mine.team
	if bracket == "arena" or bracket == "skirmish" then
		local size = 0
		for _, p in ipairs(players) do if p.team == mine.team then size = size + 1 end end
		if bracket == "arena" then bracket = (size <= 2) and "2v2" or "3v3" end
	end
	local winner = C_PvP.GetActiveMatchWinner and C_PvP.GetActiveMatchWinner()
	if not readable(winner) then winner = nil end
	local result
	local rounds
	local victoryStat = C_PvP.GetCustomVictoryStatID and C_PvP.GetCustomVictoryStatID() or 0
	if bracket == "shuffle" or bracket == "shuffle-u" then
		if readable(victoryStat) and victoryStat > 0 then
			rounds = C.ParseStats(mine.stats)[victoryStat]
		end
		if rounds then result = (rounds > 3 and "W") or (rounds == 3 and "D") or "L" end
	end
	if not result and winner ~= nil and myTeam ~= nil then
		result = (winner == myTeam and "W") or (winner == (myTeam + 1) % 2 and "L") or "D"
	end
	local teams = {}
	for i = 0, 1 do
		local ok, t = pcall(C_PvP.GetTeamInfo, i)
		teams[i + 1] = ok and t or nil
	end
	local function teamMMR(idx)
		local t = idx and teams[idx + 1]
		return (t and readable(t.ratingMMR) and t.ratingMMR > 0) and t.ratingMMR or nil
	end
	-- Solo Shuffle: the first entry is your own MMR, the second the average of your role's lobby
	local isShuffle = bracket == "shuffle" or bracket == "shuffle-u"
	local myMMRIndex, enemyMMRIndex = myTeam, myTeam and (myTeam + 1) % 2
	if isShuffle then myMMRIndex, enemyMMRIndex = 0, 1 end
	local instName, _, _, _, _, _, _, instanceID = GetInstanceInfo()
	local mySpec
	pcall(function()
		local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or GetSpecialization
		local getInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or GetSpecializationInfo
		local idx = getSpec and getSpec()
		mySpec = idx and getInfo(idx) or nil
	end)
	local hero
	pcall(function()
		local h = C_ClassTalents.GetActiveHeroTalentSpec()
		if readable(h) and h then
			hero = h
			if heroNames and C_Traits and C_Traits.GetSubTreeInfo then
				local info = C_Traits.GetSubTreeInfo(C_ClassTalents.GetActiveConfigID(), hero)
				if info and readable(info.name) and info.name ~= "" then heroNames[hero] = info.name end
			end
		end
	end)
	local rawDur = C_PvP.GetActiveMatchDuration and C_PvP.GetActiveMatchDuration()
	local rawSeason = GetCurrentArenaSeason and GetCurrentArenaSeason()
	local m = {
		t = time(),
		char = MyName() .. "-" .. MyRealm(),
		bracket = bracket,
		map = readable(instName) and instName or "?",
		mapID = readable(instanceID) and instanceID or nil,
		dur = (readable(rawDur) and type(rawDur) == "number") and math.floor(rawDur) or nil,
		result = result,
		rating = mine.rating, ratingAfter = (mine.rating and mine.rchg) and (mine.rating + mine.rchg) or nil,
		mmr = mine.mmr, mmrAfter = mine.mmrpost or ((mine.mmr and mine.mmrchg) and (mine.mmr + mine.mmrchg)) or nil,
		teamMMR = teamMMR(myMMRIndex), enemyMMR = teamMMR(enemyMMRIndex),
		spec = mySpec or mine.spec,
		hero = hero,
		loadout = MyLoadout(),
		pvpTalents = MyPvpTalents(),
		rounds = rounds,
		season = readable(rawSeason) and rawSeason or nil,
		me = me,
		team = myTeam,
		winner = winner,
		players = players,
	}
	if bracket ~= "arena" and bracket ~= "skirmish" and bracket ~= "2v2" and bracket ~= "3v3" and not isShuffle then
		local ok, a, h = pcall(R.ReadScore)
		if ok and a then m.scoreA, m.scoreH = a, h end
	end
	if isShuffle then
		pcall(R.AttachShuffleRounds, m, guidToIdx, victoryStat)
	end
	pcall(R.AttachDamageMeterStats, m, guidToIdx)
	return m
end

---------------------------------------------------------------------------
-- Solo Shuffle per-round tracking
-- Records teammates, duration, winner, first death, and per-player round stats.
-- Between rounds we diff the cumulative scoreboard whenever it is readable; if Midnight keeps
-- scoreboard numbers hidden until match end, we fall back to Blizzard's Damage Meter combat
-- sessions once the match finishes and the player is out of combat.
---------------------------------------------------------------------------
local shuffle = { active = false, rounds = {} }
R.shuffle = shuffle

local function IsShuffleMatch()
	local P = C_PvP
	return P and ((P.IsRatedSoloShuffle and P.IsRatedSoloShuffle()) or (P.IsSoloShuffle and P.IsSoloShuffle())) or false
end

function R.ResetShuffle()
	shuffle.active = false
	shuffle.lastState = nil
	shuffle.rounds = {}
	shuffle.current = nil
	shuffle.prevSnap = nil
	shuffle.pendingSnap = nil
	shuffle.snapTries = 0
end

local function FullUnit(unit)
	local name, realm = UnitName(unit)
	if not readable(name) or name == "" then return nil end
	local r = (readable(realm) and realm ~= "") and R.Realm(realm) or MyRealm()
	return name .. "-" .. r
end

local function ReadPartyAllies()
	local out = {}
	for i = 1, 2 do
		local u = "party" .. i
		if UnitExists(u) then
			local full = FullUnit(u)
			local guid = UnitGUID(u)
			if full or readable(guid) then
				out[#out + 1] = { name = full, guid = readable(guid) and guid or nil }
			end
		end
	end
	return #out > 0 and out or nil
end

local function ReadArenaEnemies()
	local out = {}
	for i = 1, 3 do
		local u = "arena" .. i
		if UnitExists(u) then
			local full = FullUnit(u)
			local guid = UnitGUID(u)
			if full or readable(guid) then
				out[#out + 1] = { name = full, guid = readable(guid) and guid or nil }
			end
		end
	end
	return #out > 0 and out or nil
end

local function ReadFirstDead()
	local units = { "player", "party1", "party2", "arena1", "arena2", "arena3" }
	for _, u in ipairs(units) do
		if UnitExists(u) then
			local dead = UnitIsDeadOrGhost(u)
			if readable(dead) and dead then
				local full = FullUnit(u)
				local guid = UnitGUID(u)
				return {
					isAlly = (u == "player" or u:sub(1, 5) == "party"),
					name = full,
					guid = readable(guid) and guid or nil,
				}
			end
		end
	end
	return nil
end

local function DamageMeterSessionSet()
	local set = {}
	local dm = C_DamageMeter
	if not (dm and dm.GetAvailableCombatSessions) then return set, nil end
	local ok, list = pcall(dm.GetAvailableCombatSessions)
	if not (ok and type(list) == "table") then return set, nil end
	local newest
	for _, s in ipairs(list) do
		if s and readable(s.sessionID) then
			set[s.sessionID] = true
			if not newest or s.sessionID > newest then newest = s.sessionID end
		end
	end
	return set, newest
end

local function NewDamageMeterSessions(before)
	local dm = C_DamageMeter
	if not (dm and dm.GetAvailableCombatSessions) then return nil end
	local ok, list = pcall(dm.GetAvailableCombatSessions)
	if not (ok and type(list) == "table") then return nil end
	local ids = {}
	for _, s in ipairs(list) do
		if s and readable(s.sessionID) and not (before and before[s.sessionID]) then
			ids[#ids + 1] = s.sessionID
		end
	end
	table.sort(ids)
	return #ids > 0 and ids or nil
end

-- Snapshot of the cumulative Solo Shuffle scoreboard (returns nil while values are hidden).
function R.SnapshotScore()
	local n = GetNumBattlefieldScores() or 0
	if n == 0 then return nil end
	local myGUID = UnitGUID("player")
	local myName = MyName()
	local victoryStat = C_PvP.GetCustomVictoryStatID and C_PvP.GetCustomVictoryStatID() or 0
	if not readable(victoryStat) then victoryStat = 0 end
	local byKey, myKey, myTeam, myWins = {}, nil, nil, nil
	local totalDmg, totalDeaths = 0, 0
	for i = 1, n do
		local s = C_PvP.GetScoreInfo(i)
		if s then
			if not readable(s.damageDone) then return nil end
			local full = s.name
			if readable(full) and not full:find("-") then full = full .. "-" .. MyRealm() end
			local guid = readable(s.guid) and s.guid or nil
			local key = guid or (readable(full) and full) or tostring(i)
			local wins = (victoryStat > 0) and C.ParseStats(StatsString(s.stats))[victoryStat] or nil
			local dmg = s.damageDone or 0
			local heal = readable(s.healingDone) and s.healingDone or 0
			local kb = readable(s.killingBlows) and s.killingBlows or 0
			local deaths = readable(s.deaths) and s.deaths or 0
			local team = readable(s.faction) and s.faction or nil
			byKey[key] = { key = key, name = readable(full) and full or nil, guid = guid, team = team,
				dmg = dmg, heal = heal, kb = kb, deaths = deaths, wins = wins }
			totalDmg = totalDmg + dmg
			totalDeaths = totalDeaths + deaths
			local isMe
			if guid and readable(myGUID) then
				isMe = (guid == myGUID)
			else
				isMe = (readable(full) and myName and full == (myName .. "-" .. MyRealm()))
			end
			if isMe and not myKey then
				myKey, myTeam, myWins = key, team, wins
			end
		end
	end
	if not myKey then return nil end
	local arenaFaction = GetBattlefieldArenaFaction and GetBattlefieldArenaFaction()
	if readable(arenaFaction) then myTeam = arenaFaction end
	return { byKey = byKey, myKey = myKey, myTeam = myTeam, myWins = myWins, totalDmg = totalDmg, totalDeaths = totalDeaths }
end

-- Computes one round's per-player stats by subtracting the previous cumulative snapshot.
function R.ApplySnapshotDiff(round, prev, cur)
	if not (round and cur and cur.byKey) then return false end
	local hasLiveAllies = type(round.allies) == "table" and #round.allies >= 2
	local liveAllyKeys = {}
	if hasLiveAllies then
		for _, a in ipairs(round.allies) do
			if a.guid then liveAllyKeys[a.guid] = true end
			if a.name then
				liveAllyKeys[a.name] = true
				local base = a.name:match("^([^-]+)")
				if base then liveAllyKeys[base] = true end
			end
		end
	end
	local statsByKey = {}
	local scoreAllies = {}
	local anyWinGain, deadKey = false, nil
	for key, p in pairs(cur.byKey) do
		local op = prev and prev.byKey and prev.byKey[key]
		local dd = math.max(0, (p.dmg or 0) - (op and op.dmg or 0))
		local dh = math.max(0, (p.heal or 0) - (op and op.heal or 0))
		local dkb = math.max(0, (p.kb or 0) - (op and op.kb or 0))
		local dth = math.max(0, (p.deaths or 0) - (op and op.deaths or 0))
		local side
		if hasLiveAllies then
			local base = p.name and p.name:match("^([^-]+)")
			local isMine = (key == cur.myKey)
				or (p.guid and liveAllyKeys[p.guid])
				or (p.name and liveAllyKeys[p.name])
				or (base and liveAllyKeys[base])
			side = isMine and 0 or 1
		elseif cur.myTeam ~= nil and p.team ~= nil then
			side = (p.team == cur.myTeam) and 0 or 1
		end
		statsByKey[key] = { name = p.name, guid = p.guid, side = side, dmg = dd, heal = dh, kb = dkb, deaths = dth }
		if cur.myTeam ~= nil and p.team == cur.myTeam and key ~= cur.myKey then
			scoreAllies[#scoreAllies + 1] = { name = p.name, guid = p.guid }
		end
		if dth > 0 and not deadKey then deadKey = { name = p.name, guid = p.guid, side = side } end
		if p.wins and p.wins > (op and op.wins or 0) then anyWinGain = true end
	end
	round.statsByKey = statsByKey
	-- Keep party1/party2 captured during the round; only fall back to scoreboard faction when
	-- it looks like a valid 3v3 split (1 or 2 teammates), since Solo Shuffle can shift factions
	-- as soon as the round ends.
	if not hasLiveAllies and #scoreAllies > 0 and #scoreAllies <= 2 then
		round.allies = scoreAllies
	elseif not hasLiveAllies and #scoreAllies > 2 then
		for _, st in pairs(statsByKey) do st.side = nil end
	end
	if cur.myWins ~= nil then
		local prevWins = prev and prev.myWins or 0
		if cur.myWins > prevWins then round.won = true
		elseif anyWinGain then round.won = false end
	end
	if not round.firstDeath and deadKey then
		round.firstDeath = { name = deadKey.name, guid = deadKey.guid }
		if round.won == nil and deadKey.side ~= nil then round.won = (deadKey.side == 1) end
	end
	return true
end

-- Reads per-round damage, healing and deaths from one or more Damage Meter combat sessions
-- (summing across segments when someone drops combat mid-round via stealth / drink).
function R.ReadDamageMeterRound(sessionIDs)
	local dm = C_DamageMeter
	local T = Enum and Enum.DamageMeterType
	if not (sessionIDs and dm and dm.GetCombatSessionFromID and T) then return nil end
	local list = type(sessionIDs) == "table" and sessionIDs or { sessionIDs }
	if #list == 0 then return nil end
	local statsByKey, durTotal, firstDeath, earliest = {}, 0, nil, nil
	local function add(sid, metric, field)
		if metric == nil then return end
		local ok, sess = pcall(dm.GetCombatSessionFromID, sid, metric)
		if not (ok and type(sess) == "table" and type(sess.combatSources) == "table") then return end
		if field == "dmg" and readable(sess.durationSeconds) and sess.durationSeconds > 0 then
			durTotal = durTotal + sess.durationSeconds
		end
		for _, src in ipairs(sess.combatSources) do
			if src and readable(src.totalAmount) then
				local guid = readable(src.sourceGUID) and src.sourceGUID or nil
				local name = readable(src.name) and src.name or nil
				local key = guid or name
				if key then
					local row = statsByKey[key] or { name = name, guid = guid }
					statsByKey[key] = row
					if field == "deaths" then
						row.deaths = (row.deaths or 0) + 1
						local dt = readable(src.deathTimeSeconds) and src.deathTimeSeconds or nil
						if not firstDeath or (dt and (not earliest or dt < earliest)) then
							earliest = dt
							firstDeath = { name = name, guid = guid }
						end
					else
						row[field] = (row[field] or 0) + math.floor(src.totalAmount + 0.5)
					end
				end
			end
		end
	end
	for _, sid in ipairs(list) do
		add(sid, T.DamageDone, "dmg")
		add(sid, T.HealingDone, "heal")
		add(sid, T.Deaths, "deaths")
	end
	if not next(statsByKey) then return nil end
	local dur = durTotal > 0 and math.floor(durTotal + 0.5) or nil
	return { statsByKey = statsByKey, firstDeath = firstDeath, dur = dur }
end

local function TryShuffleSnapshot()
	local idx = shuffle.pendingSnap
	if not idx or not shuffle.rounds[idx] then return end
	shuffle.snapTries = (shuffle.snapTries or 0) + 1
	local snap = R.SnapshotScore()
	local prev = shuffle.prevSnap
	local changed = snap and (
		(not prev and (snap.totalDeaths > 0 or snap.totalDmg > 0 or (snap.myWins and snap.myWins > 0)))
		or (prev and (snap.totalDeaths > prev.totalDeaths
			or snap.totalDmg > prev.totalDmg
			or (snap.myWins and prev.myWins and snap.myWins ~= prev.myWins)))
	)
	if changed then
		R.ApplySnapshotDiff(shuffle.rounds[idx], prev, snap)
		shuffle.prevSnap = snap
		shuffle.pendingSnap = nil
		return
	end
	if shuffle.snapTries < 6 then
		if not shuffle.snapTimerPending then
			shuffle.snapTimerPending = true
			C_Timer.After(1, function()
				shuffle.snapTimerPending = nil
				TryShuffleSnapshot()
			end)
		end
	else
		shuffle.pendingSnap = nil
	end
end

local function CaptureRoundRoster()
	local cur = shuffle.current
	if not cur then return end
	local allies = ReadPartyAllies()
	if allies and #allies > 0 then cur.allies = allies end
	local enemies = ReadArenaEnemies()
	if enemies and #enemies > 0 then cur.enemies = enemies end
end

local function EndShuffleRound(isFinal)
	local cur = shuffle.current
	if not cur then return end
	shuffle.current = nil
	if not cur.startAt and not isFinal then return end
	if cur.startAt then
		cur.dur = math.max(1, math.floor(GetTime() - cur.startAt + 0.5))
	end
	if not (cur.allies and #cur.allies >= 2) then
		local allies = ReadPartyAllies()
		if allies and #allies > 0 then cur.allies = allies end
	end
	if not (cur.enemies and #cur.enemies >= 3) then
		local enemies = ReadArenaEnemies()
		if enemies and #enemies > 0 then cur.enemies = enemies end
	end
	local dead = ReadFirstDead()
	if dead then
		-- Only record firstDeath when name or GUID is readable; in Midnight enemy names/GUIDs
		-- are secret mid-match, so leaving firstDeath nil lets Damage Meter / scoreboard fill it in.
		if not cur.firstDeath and (dead.name or dead.guid) then
			cur.firstDeath = { name = dead.name, guid = dead.guid }
		end
		if cur.won == nil then cur.won = not dead.isAlly end
	end
	cur.dmSessionIDs = NewDamageMeterSessions(cur.dmBefore)
	if not isFinal then cur.dmBefore = nil end
	shuffle.rounds[#shuffle.rounds + 1] = cur
	if not isFinal then
		shuffle.pendingSnap = #shuffle.rounds
		shuffle.snapTries = 0
		if RequestBattlefieldScoreData then RequestBattlefieldScoreData() end
		C_Timer.After(0.5, TryShuffleSnapshot)
	end
end

function R.OnShuffleState()
	if not (cfg().enabled and IsShuffleMatch()) then return end
	if not shuffle.active then
		R.ResetShuffle()
		shuffle.active = true
	end
	local curState = C_PvP.GetActiveMatchState and C_PvP.GetActiveMatchState()
	if not readable(curState) then return end
	local S = Enum and Enum.PvPMatchState
	local STARTUP = S and S.StartUp or 2
	local ENGAGED = S and S.Engaged or 3
	local POSTROUND = S and S.PostRound or 4
	local prev = shuffle.lastState
	shuffle.lastState = curState
	if curState == STARTUP then
		if not shuffle.current then
			local dmBefore = DamageMeterSessionSet()
			shuffle.current = { dmBefore = dmBefore }
		end
		CaptureRoundRoster()
	elseif curState == ENGAGED then
		if not shuffle.current then
			local dmBefore = DamageMeterSessionSet()
			shuffle.current = { dmBefore = dmBefore }
		end
		if not shuffle.current.startAt then shuffle.current.startAt = GetTime() end
		CaptureRoundRoster()
	elseif curState == POSTROUND and prev ~= POSTROUND then
		EndShuffleRound(false)
	end
end

-- Maps recorded round tables to final player indexes and encodes srounds + rstats.
function R.EncodeShuffleRounds(rounds, players, meIdx, guidToIdx)
	if type(rounds) ~= "table" or #rounds == 0 or type(players) ~= "table" or #players == 0 then return nil, nil end
	local byFull, byBase = {}, {}
	for i, p in ipairs(players) do
		if p.name then
			byFull[p.name] = i
			local base = p.name:match("^([^-]+)")
			if base and not byBase[base] then byBase[base] = i end
		end
	end
	local function resolve(ref)
		if type(ref) == "number" then return players[ref] and ref or nil end
		if type(ref) ~= "table" then return nil end
		if ref.guid and guidToIdx and guidToIdx[ref.guid] then return guidToIdx[ref.guid] end
		if ref.name then
			if byFull[ref.name] then return byFull[ref.name] end
			local base = ref.name:match("^([^-]+)")
			if base and byBase[base] then return byBase[base] end
		end
		return nil
	end
	local srOut, rsOut, anyStats = {}, {}, false
	for _, r in ipairs(rounds) do
		local allyList, allySet = {}, {}
		for _, a in ipairs(r.allies or {}) do
			local idx = resolve(a)
			if idx and idx ~= meIdx and not allySet[idx] then
				allySet[idx] = true
				allyList[#allyList + 1] = idx
			end
		end
		-- If we saw all 3 arena enemies but missed a party ally (e.g. name hidden), derive allies
		if #allyList < 2 and type(r.enemies) == "table" and #r.enemies >= 3 then
			local foeSet = {}
			for _, e in ipairs(r.enemies) do
				local idx = resolve(e)
				if idx then foeSet[idx] = true end
			end
			local foeCount = 0
			for _ in pairs(foeSet) do foeCount = foeCount + 1 end
			if foeCount == 3 then
				for idx = 1, #players do
					if idx ~= meIdx and not foeSet[idx] and not allySet[idx] then
						allySet[idx] = true
						allyList[#allyList + 1] = idx
					end
				end
			end
		end
		local byIdx = {}
		for _, st in pairs(r.statsByKey or {}) do
			local idx = resolve(st)
			if idx then
				local prev = byIdx[idx]
				if prev then
					byIdx[idx] = {
						side = prev.side ~= nil and prev.side or st.side,
						dmg = (prev.dmg or st.dmg) and ((prev.dmg or 0) + (st.dmg or 0)) or nil,
						heal = (prev.heal or st.heal) and ((prev.heal or 0) + (st.heal or 0)) or nil,
						kb = (prev.kb or st.kb) and ((prev.kb or 0) + (st.kb or 0)) or nil,
						deaths = (prev.deaths or st.deaths) and ((prev.deaths or 0) + (st.deaths or 0)) or nil,
					}
				else
					byIdx[idx] = st
				end
				if #allyList < 2 and st.side == 0 and idx ~= meIdx and not allySet[idx] then
					allySet[idx] = true
					allyList[#allyList + 1] = idx
				end
			end
		end
		table.sort(allyList)
		local fd = resolve(r.firstDeath) or 0
		local won = r.won
		if won == nil and fd > 0 and meIdx and #allyList > 0 then
			won = not (fd == meIdx or allySet[fd])
		end
		local wonStr = (won == true and "1") or (won == false and "0") or "x"
		local allyStr = {}
		for _, idx in ipairs(allyList) do allyStr[#allyStr + 1] = tostring(idx) end
		srOut[#srOut + 1] = table.concat({ wonStr, tostring(r.dur or 0), table.concat(allyStr, ":"), tostring(fd) }, ".")

		local rsEntries = {}
		for pIdx = 1, #players do
			local st = byIdx[pIdx]
			if st and (st.dmg or st.heal or st.kb or st.deaths) then
				anyStats = true
				local side = st.side
				if side == nil and meIdx and #allyList > 0 then
					side = (pIdx == meIdx or allySet[pIdx]) and 0 or 1
				end
				rsEntries[#rsEntries + 1] = table.concat({
					tostring(pIdx),
					side ~= nil and tostring(side) or "",
					st.dmg ~= nil and tostring(st.dmg) or "",
					st.heal ~= nil and tostring(st.heal) or "",
					st.kb ~= nil and tostring(st.kb) or "",
					st.deaths ~= nil and tostring(st.deaths) or "",
				}, ":")
			end
		end
		rsOut[#rsOut + 1] = table.concat(rsEntries, "+")
	end
	return table.concat(srOut, "/"), anyStats and table.concat(rsOut, "/") or nil
end

-- Builds srounds and rstats for a completed Solo Shuffle match without mutating shuffle.rounds.
function R.AttachShuffleRounds(m, guidToIdx, victoryStat)
	if not (shuffle.active and #shuffle.rounds > 0) then return end
	local copies = {}
	for i, r in ipairs(shuffle.rounds) do
		local sids = r.dmSessionIDs or (r.dmSessionID and { r.dmSessionID }) or nil
		if r.dmBefore then
			local fresh = NewDamageMeterSessions(r.dmBefore)
			if fresh and (not sids or #fresh > #sids) then sids = fresh end
		end
		copies[i] = {
			dur = r.dur, won = r.won, allies = r.allies, enemies = r.enemies, firstDeath = r.firstDeath,
			statsByKey = r.statsByKey, dmSessionIDs = sids,
		}
	end
	-- Final round diff from the final scoreboard when earlier rounds had scoreboard snapshots
	local last = copies[#copies]
	if last and not last.statsByKey and shuffle.prevSnap then
		local byKey, myKey = {}, nil
		local idxToGuid = {}
		for g, i in pairs(guidToIdx or {}) do idxToGuid[i] = g end
		for i, p in ipairs(m.players) do
			local guid = idxToGuid[i]
			local key = guid or p.name or tostring(i)
			local wins = (victoryStat and victoryStat > 0) and C.ParseStats(p.stats)[victoryStat] or nil
			byKey[key] = { key = key, name = p.name, guid = guid, team = p.team,
				dmg = p.dmg or 0, heal = p.heal or 0, kb = p.kb or 0, deaths = p.deaths or 0, wins = wins }
			if i == m.me then myKey = key end
		end
		if myKey then
			R.ApplySnapshotDiff(last, shuffle.prevSnap, { byKey = byKey, myKey = myKey, myTeam = m.team, myWins = m.rounds })
		end
	end
	-- Midnight fallback: fill any round missing scoreboard diffs from Blizzard's Damage Meter
	for _, r in ipairs(copies) do
		if not r.statsByKey and r.dmSessionIDs then
			local dm = R.ReadDamageMeterRound(r.dmSessionIDs)
			if dm then
				r.statsByKey = dm.statsByKey
				if not r.dur and dm.dur then r.dur = dm.dur end
				if not r.firstDeath and dm.firstDeath then r.firstDeath = dm.firstDeath end
			end
		end
	end
	-- If only one round is missing its W/L and we know total rounds won, deduce it
	if m.rounds then
		local wins, unknown = 0, {}
		for _, r in ipairs(copies) do
			if r.won == true then wins = wins + 1
			elseif r.won == nil then unknown[#unknown + 1] = r end
		end
		if #unknown == 1 then
			local rem = m.rounds - wins
			if rem == 0 or rem == 1 then unknown[1].won = (rem == 1) end
		end
	end
	local srounds, rstats = R.EncodeShuffleRounds(copies, m.players, m.me, guidToIdx)
	if srounds and srounds ~= "" then m.srounds = srounds end
	if rstats and rstats ~= "" then m.rstats = rstats end
end

-- Pulls match-wide Interrupts, Dispels and Damage Taken from Blizzard's Damage Meter once the
-- match ends (out of combat). Sums every combat session created during this match so combat
-- drops or multi-round shuffles don't lose earlier segments.
function R.AttachDamageMeterStats(m, guidToIdx)
	local dm = C_DamageMeter
	local T = Enum and Enum.DamageMeterType
	if not (m and m.players and dm and T) then return end
	local sids = R.state and R.state.matchDmBefore and NewDamageMeterSessions(R.state.matchDmBefore)
	local useCurrent = not (sids and #sids > 0)
	if useCurrent and not (dm.GetCombatSessionFromType and Enum.DamageMeterSessionType) then return end
	if not useCurrent and not dm.GetCombatSessionFromID then return end
	local byFull, byBase = {}, {}
	for i, p in ipairs(m.players) do
		if p.name then
			byFull[p.name] = i
			local base = p.name:match("^([^-]+)")
			if base and not byBase[base] then byBase[base] = i end
		end
	end
	local function resolve(guid, name)
		if guid and guidToIdx and guidToIdx[guid] then return guidToIdx[guid] end
		if name then
			if byFull[name] then return byFull[name] end
			local base = name:match("^([^-]+)")
			if base and byBase[base] then return byBase[base] end
		end
		return nil
	end
	local function collect(sess, field)
		if type(sess) ~= "table" or type(sess.combatSources) ~= "table" then return end
		for _, src in ipairs(sess.combatSources) do
			if src and readable(src.totalAmount) then
				local guid = readable(src.sourceGUID) and src.sourceGUID or nil
				local name = readable(src.name) and src.name or nil
				local idx = resolve(guid, name)
				if idx then
					local p = m.players[idx]
					p[field] = (p[field] or 0) + math.floor(src.totalAmount + 0.5)
				end
			end
		end
	end
	local metrics = { { T.Interrupts, "int" }, { T.Dispels, "disp" }, { T.DamageTaken, "dtak" } }
	for _, pair in ipairs(metrics) do
		local metric, field = pair[1], pair[2]
		if metric ~= nil then
			if useCurrent then
				local ok, sess = pcall(dm.GetCombatSessionFromType, Enum.DamageMeterSessionType.Current, metric)
				if ok then collect(sess, field) end
			else
				for _, sid in ipairs(sids) do
					local ok, sess = pcall(dm.GetCombatSessionFromID, sid, metric)
					if ok then collect(sess, field) end
				end
			end
		end
	end
	if not m._recap and R.CapturePersonalRecap then
		local ok, rec = pcall(R.CapturePersonalRecap, R.state and R.state.matchDmBefore, Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current)
		if ok and rec then m._recap = rec end
	end
end

-- Captures your personal top damage & healing abilities from C_DamageMeter once a match, key,
-- raid pull, or delve finishes (out of combat; secret-safe).
function R.CapturePersonalRecap(dmBefore, fallbackType)
	local dm = C_DamageMeter
	local T = Enum and Enum.DamageMeterType
	local ST = Enum and Enum.DamageMeterSessionType
	if not (dm and T) then return nil end
	local myGUID = UnitGUID and UnitGUID("player")
	if not (readable(myGUID) and type(myGUID) == "string" and myGUID ~= "") then return nil end
	local sids = dmBefore and NewDamageMeterSessions(dmBefore)
	local useType = not (sids and #sids > 0)
	if useType and not (dm.GetCombatSessionSourceFromType and ST) then return nil end
	if not useType and not dm.GetCombatSessionSourceFromID then return nil end
	local sessType = fallbackType or (ST and ST.Current)

	local function spellNameFor(id, rawName)
		if readable(rawName) and type(rawName) == "string" and rawName ~= "" then return rawName end
		if C_Spell then
			if C_Spell.GetSpellName then
				local ok, n = pcall(C_Spell.GetSpellName, id)
				if ok and readable(n) and type(n) == "string" and n ~= "" then return n end
			end
			if C_Spell.GetSpellInfo then
				local ok, info = pcall(C_Spell.GetSpellInfo, id)
				if ok and ns.istable(info) and readable(info.name) and info.name ~= "" then return info.name end
			end
		end
		return "Spell " .. tostring(id)
	end

	local function collectMetric(metric)
		if metric == nil then return nil end
		local bySpell, total = {}, 0
		local function ingest(src)
			if not ns.istable(src) then return end
			local list = ns.istable(src.combatSpells) and src.combatSpells or (ns.istable(src.spells) and src.spells or nil)
			if not list then return end
			for _, sp in ipairs(list) do
				if ns.istable(sp) and readable(sp.spellID) and readable(sp.totalAmount) then
					local id = tonumber(sp.spellID)
					local amt = tonumber(sp.totalAmount)
					if id and id > 0 and amt and amt > 0 then
						amt = math.floor(amt + 0.5)
						total = total + amt
						local cur = bySpell[id]
						if cur then
							cur.a = cur.a + amt
						else
							bySpell[id] = { id = id, n = spellNameFor(id, sp.name), a = amt }
						end
					end
				end
			end
		end
		if useType then
			local ok, src = pcall(dm.GetCombatSessionSourceFromType, sessType, metric, myGUID)
			if ok then ingest(src) end
		else
			for _, sid in ipairs(sids) do
				local ok, src = pcall(dm.GetCombatSessionSourceFromID, sid, metric, myGUID)
				if ok then ingest(src) end
			end
			if total <= 0 and dm.GetCombatSessionSourceFromType and sessType ~= nil then
				local ok, src = pcall(dm.GetCombatSessionSourceFromType, sessType, metric, myGUID)
				if ok then ingest(src) end
			end
		end
		if total <= 0 then return nil end
		local rows = {}
		for _, entry in pairs(bySpell) do rows[#rows + 1] = entry end
		table.sort(rows, function(x, y) return x.a > y.a end)
		local out = {}
		for i = 1, math.min(6, #rows) do
			local r = rows[i]
			r.p = math.floor((r.a / total) * 1000 + 0.5) / 10
			out[i] = r
		end
		return #out > 0 and out or nil
	end

	local dmg = collectMetric(T.DamageDone)
	local heal = collectMetric(T.HealingDone)
	if not (dmg or heal) then return nil end
	return { d = dmg, h = heal }
end

---------------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------------
local function Inbox()
	if type(StinkieUIMatchInbox) ~= "table" then StinkieUIMatchInbox = {} end
	local box = StinkieUIMatchInbox
	box.records = box.records or {}
	box.statNames = box.statNames or {}
	box.heroNames = box.heroNames or {}
	box.recaps = box.recaps or {}
	return box
end
R.Inbox = Inbox

-- Stable key shared with StinkieUI_History/Data.lua (D.MatchKey) for sidecar metadata/recaps.
function R.MatchKey(m)
	if not m then return nil end
	return tostring(m.t or 0) .. "|" .. tostring(m.char or "") .. "|" .. tostring(m.bracket or "")
end

local BRACKET_LABEL = { ["2v2"] = "2v2", ["3v3"] = "3v3", shuffle = "Solo Shuffle", ["shuffle-u"] = "Shuffle (unrated)",
	blitz = "Blitz", ["blitz-u"] = "Blitz (unrated)", rbg = "Rated BG", skirmish = "Skirmish", bg = "Battleground", brawl = "Brawl",
	["shuffle-round"] = "Shuffle round",
	mplus = "Mythic+", ["raid-lfr"] = "LFR", ["raid-normal"] = "Normal", ["raid-heroic"] = "Heroic", ["raid-mythic"] = "Mythic", raid = "Raid",
	delve = "Delve", ["delve-q"] = "? Boss", ["delve-qq"] = "?? Boss" }
R.BRACKET_LABEL = BRACKET_LABEL

-- Latest MMR and rating per character and bracket, for the queue display (StinkieUIDB.lastMMR).
-- Matches can arrive in any order (imports), so only a newer match replaces the stored one.
function R.RememberMMR(m)
	if not (m and m.char and m.bracket and StinkieUIDB) then return end
	if m.bracket == "mplus" or m.bracket:find("^raid") or m.bracket:find("^delve") then return end
	local mmr = m.mmrAfter or m.mmr
	if not (mmr or m.ratingAfter) then return end
	StinkieUIDB.lastMMR = StinkieUIDB.lastMMR or {}
	local byChar = StinkieUIDB.lastMMR[m.char] or {}
	StinkieUIDB.lastMMR[m.char] = byChar
	local delta = (m.mmrAfter and m.mmr) and (m.mmrAfter - m.mmr) or nil
	-- Blitz and Solo Shuffle report a change of 0: Blizzard only gives the MMR going into a match
	local noChange = delta == nil or delta == 0
	local function put(key)
		local cur = byChar[key]
		if cur and cur.t and m.t and cur.t > m.t then return end -- keep the newest
		local d = delta
		-- so the change is how far it moved since the last match we saw
		if noChange then
			if cur and cur.t == m.t then d = cur.delta
			elseif cur and cur.mmr and mmr then d = mmr - cur.mmr
			else d = nil end -- nothing to compare with yet: no number, not a false +0
		end
		byChar[key] = { mmr = mmr, rating = m.ratingAfter or m.rating, t = m.t, delta = d, spec = m.spec, season = m.season }
	end
	put(m.bracket)
	-- Solo Shuffle and Blitz have their own rating and MMR per spec
	if m.spec then put(m.bracket .. ":" .. m.spec) end
end

function R.MyChar() return (MyName() or "?") .. "-" .. MyRealm() end

-- what happened to the last match, kept in the saved variables to read when a match goes missing
function R.Note(status, m, why)
	if not StinkieUIDB then return end
	local me = m and m.players and m.players[m.me]
	StinkieUIDB.lastRecord = {
		t = time(), status = status, why = why and tostring(why) or nil, bracket = m and m.bracket, char = m and m.char,
		mmr = m and m.mmr, mmrAfter = m and m.mmrAfter, rchg = me and me.rchg, mmrchg = me and me.mmrchg, mmrpost = me and me.mmrpost,
	}
end

function R.Save(m)
	-- the queue display's number must never cost us the match itself
	local ok, err = pcall(R.RememberMMR, m)
	if not ok then
		R.Note("mmr failed", m, err)
		ns.Error(err)
	end
	local box = Inbox()
	local line = C.Encode(m)
	local recapKey = m._recap and R.MatchKey(m) or nil
	local recap = m._recap
	if R.receiver then
		-- the history window is loaded: hand it over directly
		local ok, err = pcall(R.receiver, line, box.statNames, box.heroNames, recapKey, recap)
		if not ok then
			ns.Error(err)
			table.insert(box.records, line)
			if recapKey and recap then box.recaps[recapKey] = recap end
		end
	else
		table.insert(box.records, line)
		if recapKey and recap then box.recaps[recapKey] = recap end
	end
	if cfg().announce then
		local link = m.t and string.format(" |Haddon:StinkieUIMH:%d|h|cff%s[View]|r|h", m.t, ns.ACCENT_HEX or "bfcc29") or ""
		if m.bracket == "mplus" then
			local timed
			if m.result == "W" then
				timed = "|cff55ff55timed" .. (m.upgrade and m.upgrade > 0 and (" (+" .. m.upgrade .. ")") or "") .. "|r"
			elseif m.result == "A" then
				timed = "|cffffaa44abandoned|r"
			else
				timed = "|cffff5555depleted|r"
			end
			local dur = m.dur and string.format(", %d:%02d", math.floor(m.dur / 60), m.dur % 60) or ""
			local delta = ""
			if m.rating and m.ratingAfter and m.ratingAfter > m.rating then
				delta = string.format(", +%d score (%d)", m.ratingAfter - m.rating, m.ratingAfter)
			end
			ns:Print(string.format("M+ saved: +%d %s, %s%s%s.%s", m.keyLevel or 0, m.map or "?", timed, dur, delta, link))
		elseif m.bracket and m.bracket:find("^raid") then
			local res = m.result == "W" and "|cff55ff55kill|r" or "|cffff5555wipe|r"
			local dur = m.dur and string.format(", %d:%02d", math.floor(m.dur / 60), m.dur % 60) or ""
			ns:Print(string.format("Raid saved: %s %s (%s), %s%s.%s", BRACKET_LABEL[m.bracket] or "Raid", m.boss or "?", m.map or "?", res, dur, link))
		elseif m.bracket == "delve-q" or m.bracket == "delve-qq" then
			local diffLbl = m.bracket == "delve-qq" and "??" or "?"
			local res = m.result == "W" and "|cff55ff55kill|r" or "|cffff5555wipe|r"
			local dur = m.dur and string.format(", %d:%02d", math.floor(m.dur / 60), m.dur % 60) or ""
			ns:Print(string.format("Delve saved: %s %s, %s%s.%s", diffLbl, m.boss or m.map or "Nemesis Boss", res, dur, link))
		elseif m.bracket == "delve" then
			local tierStr = m.keyLevel and ("Tier " .. m.keyLevel .. " ") or ""
			local res = m.result == "W" and "|cff55ff55cleared|r" or "|cffff5555failed|r"
			local dur = m.dur and string.format(", %d:%02d", math.floor(m.dur / 60), m.dur % 60) or ""
			ns:Print(string.format("Delve saved: %s%s, %s%s.%s", tierStr, m.map or "Delve", res, dur, link))
		else
			local res = (m.result == "W" and "|cff55ff55win|r") or (m.result == "L" and "|cffff5555loss|r") or (m.result == "D" and "draw") or "done"
			if m.rounds then res = res .. " (" .. m.rounds .. "-" .. (6 - m.rounds) .. ")" end
			local delta = ""
			if m.rating and m.ratingAfter then
				local d = m.ratingAfter - m.rating
				delta = string.format(", %s%d (%d)", d >= 0 and "+" or "", d, m.ratingAfter)
			end
			ns:Print(string.format("Match saved: %s %s, %s%s.%s", BRACKET_LABEL[m.bracket] or m.bracket, m.map, res, delta, link))
		end
	end
end

---------------------------------------------------------------------------
-- Mythic+ & Raid recording (uses C_ChallengeMode, ENCOUNTER_END & C_DamageMeter)
---------------------------------------------------------------------------
local PVE_ROLE = { TANK = 1, HEALER = 4, DAMAGER = 8 }
local RAID_DIFF = { [17] = "raid-lfr", [14] = "raid-normal", [15] = "raid-heroic", [16] = "raid-mythic" }

local function CurrentHeroAndSpec(heroNames)
	local mySpec, myHero
	if C_SpecializationInfo and C_SpecializationInfo.GetSpecialization then
		local idx = C_SpecializationInfo.GetSpecialization()
		if idx then mySpec = C_SpecializationInfo.GetSpecializationInfo(idx) end
	end
	if C_ClassTalents and C_ClassTalents.GetActiveHeroTalentSpec then
		local ok, h = pcall(C_ClassTalents.GetActiveHeroTalentSpec)
		if ok and readable(h) and h > 0 then
			myHero = h
			if heroNames and C_Traits and C_Traits.GetSubTreeInfo and C_ClassTalents.GetActiveConfigID then
				pcall(function()
					local info = C_Traits.GetSubTreeInfo(C_ClassTalents.GetActiveConfigID(), h)
					if info and readable(info.name) and info.name ~= "" then heroNames[h] = info.name end
				end)
			end
		end
	end
	return mySpec, myHero
end

-- Reverse-lookup specID from (classID, specIconID) reported by C_DamageMeter, or unique class+role fallback.
local specByIcon = {}
local function SpecIDFromIcon(classID, iconID)
	if not readable(iconID) then return nil end
	local wantNum = tonumber(iconID)
	local wantStr = tostring(iconID)
	if wantNum == 0 or wantStr == "" then return nil end
	local ckey = tostring(classID or 0) .. ":" .. wantStr
	if specByIcon[ckey] ~= nil then return specByIcon[ckey] or nil end
	local found = false
	local getNum = C_SpecializationInfo and C_SpecializationInfo.GetNumSpecializationsForClassID
	if getNum and GetSpecializationInfoForClassID then
		local function scanClass(cid)
			local n = getNum(cid) or 0
			for i = 1, n do
				local id, _, _, icon = GetSpecializationInfoForClassID(cid, i)
				if id and icon and ((wantNum and tonumber(icon) == wantNum) or tostring(icon) == wantStr) then
					return id
				end
			end
		end
		if classID and classID > 0 then
			found = scanClass(classID) or false
		end
		if not found then
			for cid = 1, 13 do
				local id = scanClass(cid)
				if id then found = id; break end
			end
		end
	end
	specByIcon[ckey] = found
	return found or nil
end
R.SpecIDFromIcon = SpecIDFromIcon

local ROLE_STR_BY_BIT = { [1] = "TANK", [4] = "HEALER", [8] = "DAMAGER" }
local specByClassRole = {}
local function SpecIDFromClassRole(classID, roleBit)
	local wantRole = ROLE_STR_BY_BIT[roleBit]
	if not (classID and classID > 0 and wantRole) then return nil end
	local key = classID .. ":" .. wantRole
	if specByClassRole[key] ~= nil then return specByClassRole[key] or nil end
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
	specByClassRole[key] = (count == 1) and found or false
	return specByClassRole[key] or nil
end
R.SpecIDFromClassRole = SpecIDFromClassRole

local function PetUnitFor(u)
	if u == "player" then return "pet" end
	local p = u:match("^party(%d+)$")
	if p then return "partypet" .. p end
	local r = u:match("^raid(%d+)$")
	if r then return "raidpet" .. r end
	return nil
end

local function SnapshotGroupSpecs()
	local out = {}
	local function add(u)
		if not UnitExists(u) then return end
		local name, realm = UnitName(u)
		if not readable(name) or name == "" then return end
		local full = (readable(realm) and realm ~= "") and (name .. "-" .. R.Realm(realm)) or (name .. "-" .. MyRealm())
		local sp = ns.Roles and ns.Roles.GetSpecID and ns.Roles.GetSpecID(u)
		if not sp and GetInspectSpecialization then
			local ok, v = pcall(GetInspectSpecialization, u)
			if ok and readable(v) and v > 0 then sp = v end
		end
		if sp and sp > 0 then out[full] = sp end
	end
	if IsInRaid and IsInRaid() then
		local n = GetNumGroupMembers and GetNumGroupMembers() or 0
		for i = 1, n do add("raid" .. i) end
	elseif IsInGroup and IsInGroup() then
		for i = 1, 4 do add("party" .. i) end
	end
	return out
end

local function CapturePvERoster(mySpec, prevSpecs)
	local players, guidToIdx, petToIdx, seen, meIdx = {}, {}, {}, {}, nil
	local function addUnit(u)
		if not UnitExists(u) then return end
		local name, realm = UnitName(u)
		if not readable(name) or name == "" then return end
		local full = (readable(realm) and realm ~= "") and (name .. "-" .. R.Realm(realm)) or (name .. "-" .. MyRealm())
		if seen[full] then return end
		seen[full] = true
		local _, classToken, classID = UnitClass(u)
		local cid = readable(classID) and classID or ClassID(classToken)
		local roleStr = UnitGroupRolesAssigned and UnitGroupRolesAssigned(u)
		local role = readable(roleStr) and PVE_ROLE[roleStr] or nil
		local race = UnitRace and select(1, UnitRace(u))
		local guid = UnitGUID(u)
		local spec = (u == "player") and mySpec or nil
		if not spec and ns.Roles and ns.Roles.GetSpecID then
			spec = ns.Roles.GetSpecID(u)
		end
		if not spec and GetInspectSpecialization then
			local ok, sp = pcall(GetInspectSpecialization, u)
			if ok and readable(sp) and sp > 0 then spec = sp end
		end
		if not spec and prevSpecs and prevSpecs[full] then
			spec = prevSpecs[full]
		end
		local idx = #players + 1
		players[idx] = {
			name = full, class = cid, spec = spec, race = readable(race) and race or nil,
			team = 0, role = role,
		}
		if readable(guid) and guid ~= "" then guidToIdx[guid] = idx end
		local petU = PetUnitFor(u)
		if petU and UnitExists(petU) then
			local pguid = UnitGUID(petU)
			if readable(pguid) and pguid ~= "" then guidToIdx[pguid] = idx end
			local pname = UnitName(petU)
			if readable(pname) and pname ~= "" and not petToIdx[pname] then petToIdx[pname] = idx end
		end
		if u == "player" then meIdx = idx end
	end
	addUnit("player")
	if IsInRaid and IsInRaid() then
		local n = GetNumGroupMembers and GetNumGroupMembers() or 0
		for i = 1, n do addUnit("raid" .. i) end
	elseif IsInGroup and IsInGroup() then
		for i = 1, 4 do addUnit("party" .. i) end
	end
	return players, guidToIdx, meIdx or 1, petToIdx
end

-- Pulls full PvE scoreboard stats (dmg, heal, int, disp, dtak, deaths) from C_DamageMeter.
function R.AttachPvEDamageMeter(m, guidToIdx, dmBefore, fallbackType, petToIdx)
	local dm = C_DamageMeter
	local T = Enum and Enum.DamageMeterType
	local ST = Enum and Enum.DamageMeterSessionType
	if not (m and m.players and dm and T) then return end
	local sids = dmBefore and NewDamageMeterSessions(dmBefore)
	local useType = not (sids and #sids > 0)
	if useType and not (dm.GetCombatSessionFromType and ST) then return end
	if not useType and not dm.GetCombatSessionFromID then return end
	local byFull, byBase = {}, {}
	for i, p in ipairs(m.players) do
		if p.name then
			byFull[p.name] = i
			local base = p.name:match("^([^-]+)")
			if base and not byBase[base] then byBase[base] = i end
		end
	end
	local function resolve(src)
		local guid = readable(src.sourceGUID) and src.sourceGUID or nil
		local idx = guid and guidToIdx and guidToIdx[guid] or nil
		if idx then return idx end
		local name = readable(src.name) and src.name or nil
		if not name then return nil end
		local full = name:find("-", 1, true) and name or (name .. "-" .. MyRealm())
		local base = name:match("^([^-]+)") or name
		return byFull[full] or byBase[base] or (petToIdx and (petToIdx[name] or petToIdx[base]))
	end
	local function collect(sess, field)
		if not ns.istable(sess) or not ns.istable(sess.combatSources) then return end
		for _, src in ipairs(sess.combatSources) do
			if ns.istable(src) and readable(src.totalAmount) then
				local idx = resolve(src)
				if idx then
					local p = m.players[idx]
					local amt = math.floor(src.totalAmount + 0.5)
					if field == "deaths" then
						p.deaths = (p.deaths or 0) + math.max(1, amt)
					elseif amt > 0 then
						p[field] = (p[field] or 0) + amt
					end
					-- Prefer live damage meter spec (most authoritative if teammate respecced mid-session)
					if readable(src.specID) and type(src.specID) == "number" and src.specID > 0 then
						p.spec = src.specID
					elseif readable(src.specIconID) then
						local dmSpec = SpecIDFromIcon(p.class, src.specIconID)
						if dmSpec then p.spec = dmSpec end
					end
				end
			end
		end
	end
	local metrics = {
		{ T.DamageDone, "dmg" }, { T.HealingDone, "heal" },
		{ T.Interrupts, "int" }, { T.Dispels, "disp" },
		{ T.DamageTaken, "dtak" }, { T.Deaths, "deaths" },
	}
	local sessType = fallbackType or (ST and ST.Current)
	for _, pair in ipairs(metrics) do
		local metric, field = pair[1], pair[2]
		if metric ~= nil then
			if useType then
				local ok, sess = pcall(dm.GetCombatSessionFromType, sessType, metric)
				if ok then collect(sess, field) end
			else
				for _, sid in ipairs(sids) do
					local ok, sess = pcall(dm.GetCombatSessionFromID, sid, metric)
					if ok then collect(sess, field) end
				end
			end
		end
	end
	-- Role-unique fallback for any player whose spec still wasn't reported (e.g. Paladin Tank = Prot, Monk DPS = WW)
	for _, p in ipairs(m.players) do
		if not p.spec and p.class and p.role then
			p.spec = SpecIDFromClassRole(p.class, p.role)
		end
	end
	if not m._recap and R.CapturePersonalRecap then
		local ok, rec = pcall(R.CapturePersonalRecap, dmBefore, fallbackType)
		if ok and rec then m._recap = rec end
	end
end

local pve = { mplus = nil, raid = nil, delve = nil, delveBoss = nil }
R.pve = pve

local function CurrentPvESeason()
	if C_MythicPlus then
		if C_MythicPlus.GetCurrentUIDisplaySeason then
			local ok, s = pcall(C_MythicPlus.GetCurrentUIDisplaySeason)
			if ok and readable(s) and type(s) == "number" and s > 0 then return s end
		end
		if C_MythicPlus.GetCurrentSeason then
			local ok, s = pcall(C_MythicPlus.GetCurrentSeason)
			if ok and readable(s) and type(s) == "number" and s > 0 then return s end
		end
	end
	return nil
end

function R.OnMPlusStart()
	if not (cfg().enabled and cfg().mplus) then return end
	if not (C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive and C_ChallengeMode.IsChallengeModeActive()) then return end
	if pve.mplus and pve.mplus.active then return end
	if C_MythicPlus and C_MythicPlus.RequestMapInfo then pcall(C_MythicPlus.RequestMapInfo) end
	local mapID = C_ChallengeMode.GetActiveChallengeMapID and C_ChallengeMode.GetActiveChallengeMapID()
	local level, affixes = nil, nil
	if C_ChallengeMode.GetActiveKeystoneInfo then
		local ok, lvl, aff = pcall(C_ChallengeMode.GetActiveKeystoneInfo)
		if ok then
			if readable(lvl) and lvl > 0 then level = lvl end
			if type(aff) == "table" and #aff > 0 then
				local parts = {}
				for _, id in ipairs(aff) do if readable(id) then parts[#parts + 1] = tostring(id) end end
				if #parts > 0 then affixes = table.concat(parts, "+") end
			end
		end
	end
	local scoreBefore
	if C_ChallengeMode.GetOverallDungeonScore then
		local ok, sc = pcall(C_ChallengeMode.GetOverallDungeonScore)
		if ok and readable(sc) then scoreBefore = sc end
	end
	local dmBefore = DamageMeterSessionSet()
	if ns.Roles and ns.Roles.RequestGroup then ns.Roles.RequestGroup() end
	pve.mplus = {
		active = true, startT = GetTime(), mapID = readable(mapID) and mapID or nil,
		level = level, affixes = affixes, scoreBefore = scoreBefore, dmBefore = dmBefore,
		season = CurrentPvESeason(), startSpecs = SnapshotGroupSpecs(),
	}
end

function R.RecordMPlus(info)
	if not (cfg().enabled and cfg().mplus) then pve.mplus = nil return end
	local st = pve.mplus or {}
	pve.mplus = nil
	if not info and C_ChallengeMode and C_ChallengeMode.GetChallengeCompletionInfo then
		local ok, res = pcall(C_ChallengeMode.GetChallengeCompletionInfo)
		if ok and type(res) == "table" then info = res end
	end
	local mapID = (info and readable(info.mapChallengeModeID) and info.mapChallengeModeID > 0 and info.mapChallengeModeID) or st.mapID
	local level = (info and readable(info.level) and info.level > 0 and info.level) or st.level
	if not (mapID or level) then return end
	local mapName, par
	if mapID and C_ChallengeMode and C_ChallengeMode.GetMapUIInfo then
		local ok, name, _, timeLimit = pcall(C_ChallengeMode.GetMapUIInfo, mapID)
		if ok then
			if readable(name) and name ~= "" then mapName = name end
			if readable(timeLimit) and timeLimit > 0 then par = timeLimit end
		end
	end
	if not mapName then
		local instName = GetInstanceInfo and select(1, GetInstanceInfo())
		mapName = readable(instName) and instName or ("Dungeon " .. tostring(mapID or "?"))
	end
	local dur
	if info and readable(info.time) and info.time > 0 then
		dur = math.floor(info.time / 1000 + 0.5)
	elseif st.startT then
		dur = math.max(1, math.floor(GetTime() - st.startT + 0.5))
	end
	local onTime
	if info and readable(info.onTime) then
		onTime = info.onTime
	else
		onTime = (dur and par and dur <= par) and true or false
	end
	local upg = (info and readable(info.keystoneUpgradeLevels) and info.keystoneUpgradeLevels) or (onTime and 1 or 0)
	local scoreAfter
	if info and readable(info.newOverallDungeonScore) and info.newOverallDungeonScore > 0 then
		scoreAfter = info.newOverallDungeonScore
	elseif C_ChallengeMode and C_ChallengeMode.GetOverallDungeonScore then
		local ok, sc = pcall(C_ChallengeMode.GetOverallDungeonScore)
		if ok and readable(sc) and sc > 0 then scoreAfter = sc end
	end
	local deathCount
	if C_ChallengeMode and C_ChallengeMode.GetDeathCount then
		local ok, d = pcall(C_ChallengeMode.GetDeathCount)
		if ok and readable(d) then deathCount = d end
	end
	local season = CurrentPvESeason() or st.season
	local box = Inbox()
	local mySpec, myHero = CurrentHeroAndSpec(box.heroNames)
	local players, guidToIdx, meIdx, petToIdx = CapturePvERoster(mySpec, st and st.startSpecs)
	local m = {
		t = time(), char = R.MyChar(), bracket = "mplus", map = mapName, mapID = mapID,
		dur = dur, result = onTime and "W" or "L",
		rating = st.scoreBefore, ratingAfter = scoreAfter,
		spec = mySpec, hero = myHero, loadout = MyLoadout(), season = season,
		me = meIdx, team = 0, keyLevel = level, upgrade = upg, par = par,
		pveDeaths = deathCount, affixes = st.affixes, players = players,
	}
	local ST = Enum and Enum.DamageMeterSessionType
	pcall(R.AttachPvEDamageMeter, m, guidToIdx, st.dmBefore, ST and ST.Overall, petToIdx)
	if not m.pveDeaths then
		local sumD = 0
		for _, p in ipairs(players) do sumD = sumD + (p.deaths or 0) end
		m.pveDeaths = sumD
	end
	R.Save(m)
	return m
end

-- Checks whether an INSTANCE_ABANDON_VOTE_FINISHED event actually passed.
-- Failed votes (false) are ignored so active M+ runs keep tracking normally.
function R.IsAbandonVotePassed(votePassed)
	if readable(votePassed) and type(votePassed) == "boolean" then
		return votePassed
	end
	if C_PartyInfo and C_PartyInfo.GetInstanceAbandonShutdownTime then
		local ok, rem = pcall(C_PartyInfo.GetInstanceAbandonShutdownTime)
		if ok and readable(rem) and type(rem) == "number" and rem > 0 then
			return true
		end
	end
	return false
end

-- Records an active Mythic+ run as abandoned (result = "A") when an abandon vote passes.
-- Captured immediately before party members leave the group/instance; ratingAfter stays nil
-- so abandoned runs never affect M+ score trend or personal records.
function R.RecordMPlusAbandoned()
	local st = pve.mplus
	if not (st and st.active) then return nil end
	pve.mplus = nil
	if not (cfg().enabled and cfg().mplus and cfg().mplusAbandoned) then return nil end
	local mapID = st.mapID or (C_ChallengeMode and C_ChallengeMode.GetActiveChallengeMapID and C_ChallengeMode.GetActiveChallengeMapID())
	if not readable(mapID) or mapID == 0 then mapID = nil end
	local level = st.level
	if not (mapID or level) then return nil end
	local mapName, par
	if mapID and C_ChallengeMode and C_ChallengeMode.GetMapUIInfo then
		local ok, name, _, timeLimit = pcall(C_ChallengeMode.GetMapUIInfo, mapID)
		if ok then
			if readable(name) and name ~= "" then mapName = name end
			if readable(timeLimit) and timeLimit > 0 then par = timeLimit end
		end
	end
	if not mapName then
		local instName = GetInstanceInfo and select(1, GetInstanceInfo())
		mapName = readable(instName) and instName or ("Dungeon " .. tostring(mapID or "?"))
	end
	local dur = st.startT and math.max(1, math.floor(GetTime() - st.startT + 0.5)) or nil
	local deathCount
	if C_ChallengeMode and C_ChallengeMode.GetDeathCount then
		local ok, d = pcall(C_ChallengeMode.GetDeathCount)
		if ok and readable(d) then deathCount = d end
	end
	local season = CurrentPvESeason() or st.season
	local box = Inbox()
	local mySpec, myHero = CurrentHeroAndSpec(box.heroNames)
	local players, guidToIdx, meIdx, petToIdx = CapturePvERoster(mySpec, st and st.startSpecs)
	local m = {
		t = time(), char = R.MyChar(), bracket = "mplus", map = mapName, mapID = mapID,
		dur = dur, result = "A",
		rating = st.scoreBefore, ratingAfter = nil,
		spec = mySpec, hero = myHero, loadout = MyLoadout(), season = season,
		me = meIdx, team = 0, keyLevel = level, upgrade = 0, par = par,
		pveDeaths = deathCount, affixes = st.affixes, players = players,
	}
	local ST = Enum and Enum.DamageMeterSessionType
	pcall(R.AttachPvEDamageMeter, m, guidToIdx, st.dmBefore, ST and ST.Overall, petToIdx)
	if not m.pveDeaths then
		local sumD = 0
		for _, p in ipairs(players) do sumD = sumD + (p.deaths or 0) end
		m.pveDeaths = sumD
	end
	R.Save(m)
	return m
end

function R.OnMPlusAbandonVoteFinished(votePassed)
	if not (pve.mplus and pve.mplus.active) then return nil end
	if not R.IsAbandonVotePassed(votePassed) then return nil end
	return R.RecordMPlusAbandoned()
end

function R.OnEncounterStart(encounterID, encounterName, difficultyID, groupSize)
	local instName, instType, _, _, _, _, _, instID = GetInstanceInfo()
	if instType == "raid" then
		if not (cfg().enabled and cfg().raid) then return end
		if ns.Roles and ns.Roles.RequestGroup then ns.Roles.RequestGroup() end
		pve.raid = {
			id = readable(encounterID) and encounterID or nil, boss = readable(encounterName) and encounterName or nil,
			diff = readable(difficultyID) and difficultyID or nil, size = readable(groupSize) and groupSize or nil,
			map = readable(instName) and instName or nil, mapID = readable(instID) and instID or nil,
			startT = GetTime(), dmBefore = DamageMeterSessionSet(),
			startSpecs = SnapshotGroupSpecs(),
		}
		return
	end
	if not (cfg().enabled and cfg().delves) then return end
	local ctx = R.DetectDelveContext()
	if not ctx then return end
	local bossName = readable(encounterName) and encounterName or nil
	if pve.delve and bossName then pve.delve.lastBoss = bossName end
	local isKindo = bossName and bossName:lower():find("kindo", 1, true) ~= nil
	if ctx.isLair or isKindo then
		local bBracket = ctx.bracket
		if bBracket == "delve" then
			bBracket = (ctx.tier and ctx.tier >= 11) and "delve-qq" or "delve-q"
		end
		pve.delveBoss = {
			id = readable(encounterID) and encounterID or nil,
			boss = bossName,
			bracket = bBracket,
			tier = ctx.tier,
			isLabyrinth = ctx.isLabyrinth,
			map = ctx.map or (readable(instName) and instName or nil),
			mapID = ctx.mapID or (readable(instID) and instID or nil),
			startT = GetTime(),
			dmBefore = DamageMeterSessionSet(),
			season = ctx.season,
			startSpecs = SnapshotGroupSpecs(),
		}
	end
end

---------------------------------------------------------------------------
-- Delve, Labyrinth of Kindo'jan & ? / ?? Nemesis final boss recording
---------------------------------------------------------------------------
local function CurrentDelveSeason()
	if C_DelvesUI and C_DelvesUI.GetCurrentDelvesSeasonNumber then
		local ok, s = pcall(C_DelvesUI.GetCurrentDelvesSeasonNumber)
		if ok and readable(s) and type(s) == "number" and s > 0 then return s end
	end
	return CurrentPvESeason()
end

-- Detects whether the player is currently in a standard Delve, Labyrinth of Kindo'jan (mega-delve),
-- or a ? / ?? Nemesis boss lair.
function R.DetectDelveContext()
	local instName, instType, diffID, diffName, _, _, _, instID = GetInstanceInfo()
	if not readable(instType) or instType ~= "scenario" then return nil end
	if not readable(instName) then instName = nil end
	if not readable(diffName) then diffName = nil end
	if not readable(instID) then instID = nil end
	if not readable(diffID) then diffID = nil end
	local scenName
	if C_ScenarioInfo and C_ScenarioInfo.GetScenarioInfo then
		local ok, sinfo = pcall(C_ScenarioInfo.GetScenarioInfo)
		if ok and type(sinfo) == "table" and readable(sinfo.name) and sinfo.name ~= "" then scenName = sinfo.name end
	end
	local lowCheck = (tostring(instName or "") .. " " .. tostring(scenName or "")):lower()
	local isLabyrinth = lowCheck:find("labyrinth", 1, true) ~= nil or lowCheck:find("kindo", 1, true) ~= nil

	local inLair = false
	if C_DelvesUI then
		if C_DelvesUI.IsInLair then
			local ok, v = pcall(C_DelvesUI.IsInLair)
			if ok and readable(v) and v then inLair = true end
		end
		if not inLair and C_DelvesUI.HasActiveLair then
			local ok, v = pcall(C_DelvesUI.HasActiveLair)
			if ok and readable(v) and v then inLair = true end
		end
		if not inLair and C_DelvesUI.HasActiveLFGLair then
			local ok, v = pcall(C_DelvesUI.HasActiveLFGLair)
			if ok and readable(v) and v then inLair = true end
		end
	end
	local inDelve = inLair or isLabyrinth
	if not inDelve and C_DelvesUI then
		if C_DelvesUI.HasActiveDelve then
			local ok, v = pcall(C_DelvesUI.HasActiveDelve)
			if ok and readable(v) and v then inDelve = true end
		end
		if not inDelve and C_DelvesUI.HasActiveTale then
			local ok, v = pcall(C_DelvesUI.HasActiveTale)
			if ok and readable(v) and v then inDelve = true end
		end
	end
	if not inDelve and C_PartyInfo and C_PartyInfo.IsDelveInProgress then
		local ok, v = pcall(C_PartyInfo.IsDelveInProgress)
		if ok and readable(v) and v then inDelve = true end
	end
	if not inDelve and C_ScenarioInfo and C_ScenarioInfo.IsTieredEntranceScenario then
		local ok, v = pcall(C_ScenarioInfo.IsTieredEntranceScenario)
		if ok and readable(v) and v then inDelve = true end
	end
	if not inDelve and instType == "scenario" and diffID == 208 then
		inDelve = true
	end
	if not inDelve then return nil end

	local tier
	if C_DelvesUI and C_DelvesUI.GetActiveDelveTier then
		local ok, t = pcall(C_DelvesUI.GetActiveDelveTier)
		if ok and readable(t) and type(t) == "number" and t > 0 then tier = t end
	end
	local checkStr = tostring(diffName or "")
	local bracket = "delve"
	if checkStr:find("%?%?") then
		inLair = true
		bracket = "delve-qq"
	elseif checkStr:find("%?") then
		inLair = true
		bracket = "delve-q"
	elseif inLair then
		-- Lair tiers: tier 2 (or 11+) is ??, tier 1 (or 8) is ?
		bracket = (tier and (tier == 2 or tier >= 11)) and "delve-qq" or "delve-q"
	end
	return {
		isLair = inLair,
		isLabyrinth = isLabyrinth,
		bracket = bracket,
		tier = tier,
		map = instName or scenName or "Delve",
		mapID = instID,
		season = CurrentDelveSeason(),
	}
end

function R.OnDelveEnter()
	if not (cfg().enabled and cfg().delves) then pve.delve = nil; pve.delveBoss = nil; return end
	local ctx = R.DetectDelveContext()
	if not ctx then
		pve.delve = nil
		pve.delveBoss = nil
		return
	end
	if C_PartyInfo and C_PartyInfo.IsDelveComplete then
		local ok, done = pcall(C_PartyInfo.IsDelveComplete)
		if ok and readable(done) and done then
			if pve.delve then pve.delve.completed = true end
			return
		end
	end
	if pve.delve and pve.delve.mapID == ctx.mapID and pve.delve.map == ctx.map then
		if pve.delve.completed then return end
		-- Refresh tier/lair info when SCENARIO_UPDATE populates late
		if ctx.tier then pve.delve.tier = ctx.tier end
		if ctx.isLair then pve.delve.isLair = true; pve.delve.bracket = ctx.bracket end
		if ctx.isLabyrinth then pve.delve.isLabyrinth = true end
		return
	end
	pve.delve = {
		map = ctx.map, mapID = ctx.mapID, tier = ctx.tier,
		isLair = ctx.isLair, isLabyrinth = ctx.isLabyrinth, bracket = ctx.bracket,
		startT = GetTime(), dmBefore = DamageMeterSessionSet(),
		season = ctx.season, startSpecs = SnapshotGroupSpecs(),
		recordedBossKill = false, completed = false,
	}
end

-- Records every attempt (both kills and wipes) on ? and ?? Nemesis final delve bosses.
function R.RecordDelveBoss(encounterID, encounterName, difficultyID, groupSize, success, snapState)
	local st = snapState or pve.delveBoss
	if not snapState then pve.delveBoss = nil end
	if not (cfg().enabled and cfg().delves) then return nil end
	local ctx = R.DetectDelveContext()
	if not st and not (ctx and ctx.isLair) then return nil end
	if not readable(encounterID) then encounterID = nil end
	local killed = readable(success) and (success == 1 or success == true) or false
	local bracket = (st and (st.bracket == "delve-qq" or st.bracket == "delve-q") and st.bracket)
		or (ctx and (ctx.bracket == "delve-qq" or ctx.bracket == "delve-q") and ctx.bracket)
		or "delve-q"
	local boss = (readable(encounterName) and encounterName ~= "" and encounterName)
		or (st and st.boss) or ("Nemesis Boss " .. tostring(encounterID or "?"))
	local mapName = (st and st.map) or (ctx and ctx.map) or "Delve Lair"
	local mapID = (st and st.mapID) or (ctx and ctx.mapID)
	local tier = (st and st.tier) or (ctx and ctx.tier) or (bracket == "delve-qq" and 2 or 1)
	local dur = st and st.startT and math.max(1, math.floor(GetTime() - st.startT + 0.5)) or nil
	local box = Inbox()
	local mySpec, myHero = CurrentHeroAndSpec(box.heroNames)
	local players, guidToIdx, meIdx, petToIdx = CapturePvERoster(mySpec, st and st.startSpecs)
	local m = {
		t = time(), char = R.MyChar(), bracket = bracket, map = mapName, mapID = mapID,
		dur = dur, result = killed and "W" or "L",
		spec = mySpec, hero = myHero, loadout = MyLoadout(),
		season = (st and st.season) or (ctx and ctx.season) or CurrentDelveSeason(),
		me = meIdx, team = 0, keyLevel = tier, boss = boss, players = players,
	}
	local ST = Enum and Enum.DamageMeterSessionType
	pcall(R.AttachPvEDamageMeter, m, guidToIdx, st and st.dmBefore, ST and ST.Current, petToIdx)
	local sumD = 0
	for _, p in ipairs(players) do sumD = sumD + (p.deaths or 0) end
	if not killed and sumD == 0 then sumD = 1 end
	m.pveDeaths = sumD
	-- Only suppress SCENARIO_COMPLETED for pure single-boss lairs (keep Labyrinth of Kindo'jan run completion too)
	if killed and pve.delve and not (st and st.isLabyrinth) then pve.delve.recordedBossKill = true end
	R.Save(m)
	return m
end

-- Records a completed standard Delve run (Tiers 1-11).
function R.RecordDelve(snapState)
	local st = snapState or pve.delve
	if not snapState then pve.delve = nil end
	if not (cfg().enabled and cfg().delves) then return nil end
	local ctx = R.DetectDelveContext()
	if not st and not ctx then return nil end
	-- Lair boss kills are already recorded per-attempt by RecordDelveBoss (Labyrinth of Kindo'jan records both)
	if (st and ((st.isLair and not st.isLabyrinth) or st.recordedBossKill)) or (ctx and ctx.isLair and not ctx.isLabyrinth) then return nil end
	local mapName = (st and st.map) or (ctx and ctx.map) or "Delve"
	local mapID = (st and st.mapID) or (ctx and ctx.mapID)
	local tier = (ctx and ctx.tier) or (st and st.tier)
	local dur = st and st.startT and math.max(1, math.floor(GetTime() - st.startT + 0.5)) or nil
	local box = Inbox()
	local mySpec, myHero = CurrentHeroAndSpec(box.heroNames)
	local players, guidToIdx, meIdx, petToIdx = CapturePvERoster(mySpec, st and st.startSpecs)
	local m = {
		t = time(), char = R.MyChar(), bracket = "delve", map = mapName, mapID = mapID,
		dur = dur, result = "W",
		spec = mySpec, hero = myHero, loadout = MyLoadout(),
		season = (st and st.season) or (ctx and ctx.season) or CurrentDelveSeason(),
		me = meIdx, team = 0, keyLevel = tier, boss = st and st.lastBoss or nil, players = players,
	}
	local ST = Enum and Enum.DamageMeterSessionType
	pcall(R.AttachPvEDamageMeter, m, guidToIdx, st and st.dmBefore, ST and ST.Overall, petToIdx)
	local sumD = 0
	for _, p in ipairs(players) do sumD = sumD + (p.deaths or 0) end
	m.pveDeaths = sumD
	R.Save(m)
	return m
end

function R.RecordRaid(encounterID, encounterName, difficultyID, groupSize, success, snapState)
	local st = snapState or pve.raid
	if not snapState then pve.raid = nil end
	if not (cfg().enabled and cfg().raid) then return end
	local instName, instType, _, _, _, _, _, instID = GetInstanceInfo()
	if not readable(instID) then instID = nil end
	if not readable(encounterID) then encounterID = nil end
	if not readable(difficultyID) then difficultyID = nil end
	if instType ~= "raid" and not st then return end
	if instType == "raid" and st and st.mapID and instID and st.mapID ~= instID then st = nil end
	if st and st.id and encounterID and st.id ~= encounterID then st = nil end
	local killed = readable(success) and (success == 1 or success == true) or false
	if not killed and not cfg().raidWipes then return end
	local diff = difficultyID or (st and st.diff)
	local bracket = RAID_DIFF[diff] or "raid"
	local boss = (readable(encounterName) and encounterName ~= "" and encounterName) or (st and st.boss) or ("Boss " .. tostring(encounterID or "?"))
	local mapName = (st and st.map) or (readable(instName) and instName) or "Raid"
	local dur = st and st.startT and math.max(1, math.floor(GetTime() - st.startT + 0.5)) or nil
	local box = Inbox()
	local mySpec, myHero = CurrentHeroAndSpec(box.heroNames)
	local players, guidToIdx, meIdx, petToIdx = CapturePvERoster(mySpec, st and st.startSpecs)
	local m = {
		t = time(), char = R.MyChar(), bracket = bracket, map = mapName, mapID = (st and st.mapID) or instID,
		dur = dur, result = killed and "W" or "L",
		spec = mySpec, hero = myHero, loadout = MyLoadout(), season = CurrentPvESeason(),
		me = meIdx, team = 0, boss = boss, players = players,
	}
	local ST = Enum and Enum.DamageMeterSessionType
	pcall(R.AttachPvEDamageMeter, m, guidToIdx, st and st.dmBefore, ST and ST.Current, petToIdx)
	local sumD = 0
	for _, p in ipairs(players) do sumD = sumD + (p.deaths or 0) end
	m.pveDeaths = sumD
	R.Save(m)
	return m
end

R.RATED = { ["2v2"] = true, ["3v3"] = true, shuffle = true, blitz = true, rbg = true }

-- the scoreboard has this match's rating or MMR change (a real 0 for both is rare)
function R.HasChanges(m)
	local me = m.players and m.players[m.me]
	if not me then return true end
	return (me.rchg ~= nil and me.rchg ~= 0) or (me.mmrchg ~= nil and me.mmrchg ~= 0)
end

local state = { done = false, tries = 0 }
R.state = state
R.MAX_TRIES = 45
local pendingRecap -- { key, dmBefore } when C_DamageMeter was secret at PVP_MATCH_COMPLETE

function R.TryBackfillRecap()
	local pr = pendingRecap
	if not pr then return false end
	if InCombatLockdown and InCombatLockdown() then return false end
	local ST = Enum and Enum.DamageMeterSessionType
	local ok, rec = pcall(R.CapturePersonalRecap, pr.dmBefore, ST and ST.Current)
	if not (ok and rec) then return false end
	pendingRecap = nil
	if StinkieUI_History and StinkieUI_History.Data and StinkieUI_History.Data.SetRecap then
		StinkieUI_History.Data.SetRecap(pr.key, rec)
		if StinkieUI_History.Refresh then StinkieUI_History.Refresh() end
	else
		local box = Inbox()
		box.recaps = box.recaps or {}
		box.recaps[pr.key] = rec
	end
	return true
end

function R.DebugRecap()
	local dm = C_DamageMeter
	local T = Enum and Enum.DamageMeterType
	local ST = Enum and Enum.DamageMeterSessionType
	if not dm then ns:Print("Recap debug: C_DamageMeter unavailable."); return end
	local avail = dm.GetAvailableCombatSessions and select(2, pcall(dm.GetAvailableCombatSessions))
	local nSess = (type(avail) == "table") and #avail or 0
	local myGUID = UnitGUID and UnitGUID("player")
	ns:Print(string.format("Recap debug: sessions=%d inCombat=%s guid=%s pending=%s",
		nSess, tostring(InCombatLockdown and InCombatLockdown()),
		readable(myGUID) and "ok" or "<secret>", tostring(pendingRecap ~= nil)))
	if T and ST and dm.GetCombatSessionSourceFromType and readable(myGUID) then
		for _, pair in ipairs({ { "Current", ST.Current }, { "Overall", ST.Overall } }) do
			local ok, src = pcall(dm.GetCombatSessionSourceFromType, pair[2], T.DamageDone, myGUID)
			local list = ok and ns.istable(src) and (ns.istable(src.combatSpells) and src.combatSpells or (ns.istable(src.spells) and src.spells)) or nil
			local cnt = list and #list or 0
			local firstInfo = ""
			if list and list[1] and ns.istable(list[1]) then
				firstInfo = string.format(" first=(id=%s amt=%s)",
					readable(list[1].spellID) and tostring(list[1].spellID) or "<secret>",
					readable(list[1].totalAmount) and tostring(list[1].totalAmount) or "<secret>")
			end
			ns:Print(string.format("  %s DamageDone: ok=%s src=%s spells=%d%s",
				pair[1], tostring(ok), tostring(type(src)), cnt, firstInfo))
		end
	end
end

local function Reset()
	state.done, state.pending, state.tries, state.candidate, state.startedAt, state.timerPending = false, false, 0, nil, nil, nil
end

local function Finish(m)
	local dmBeforeSnap = state.matchDmBefore
	state.done, state.pending, state.candidate, state.matchDmBefore, state.startedAt, state.timerPending = true, false, nil, nil, nil, nil
	R.ResetShuffle()
	local key = R.BRACKET_SETTING[m.bracket]
	-- queue time (waiting outside other matches only), taken even if this bracket isn't saved
	local queued = ns.QueueInfo and ns.QueueInfo.TakeQueue and ns.QueueInfo.TakeQueue(m.bracket)
	if key and cfg()[key] == false then R.Note("bracket off", m) return end
	if queued and not m.queue then m.queue = queued end
	-- If C_DamageMeter was still secret inside the PvP instance at match end, retry on combat
	-- drop and right after zoning back out to open world / city.
	if not m._recap and cfg().enabled then
		pendingRecap = { key = R.MatchKey(m), dmBefore = dmBeforeSnap }
	else
		pendingRecap = nil
	end
	R.Note("saved", m)
	R.Save(m)
end
R.Finish = Finish

local TryRecord
local function ScheduleTryRecord()
	if state.timerPending then return end
	state.timerPending = true
	C_Timer.After(1, function()
		state.timerPending = nil
		TryRecord()
	end)
end

TryRecord = function()
	if state.done or not state.pending then return end
	state.tries = state.tries + 1
	local box = Inbox()
	local ok, m, why = pcall(R.Read, box.statNames, box.heroNames)
	-- rated: the game fills in rating and MMR changes a moment after the scoreboard appears.
	-- Saved too early, a win or loss looked like +0. Wait for them (up to ~8 s), then save anyway.
	-- What was read so far is kept, so leaving the match during the wait still saves it.
	local waitOk, waiting = pcall(function()
		if not (m and R.RATED[m.bracket] and not R.HasChanges(m)) then return false end
		if state.startedAt then
			return (GetTime() - state.startedAt) < 8 and state.tries < 20
		end
		return state.tries < 8
	end)
	if ok and m and waitOk and waiting then
		state.candidate = m
		RequestBattlefieldScoreData()
		ScheduleTryRecord()
		return
	end
	if ok and m then return Finish(m) end
	if not ok then why = m end
	R.lastFailure = why
	-- written each time, so a match that went missing says why in the saved variables
	R.Note("retrying", nil, why)
	if state.tries < R.MAX_TRIES then
		ScheduleTryRecord()
	elseif state.candidate then
		-- Timed out waiting for late rating deltas: save the valid scoreboard candidate rather than losing the match.
		Finish(state.candidate)
	else
		state.pending = false
		R.Note("unreadable", nil, why)
		ns:Print("Match History: couldn't read the final scoreboard (" .. tostring(why) .. ").")
	end
end
R.TryRecord = TryRecord

function R:Init()
	MyName(); MyRealm()
	ns:On("PVP_MATCH_ACTIVE", function()
		Reset()
		if not state.matchDmBefore then state.matchDmBefore = DamageMeterSessionSet() end
		if IsShuffleMatch() then R.OnShuffleState() end
	end)
	ns:On("PVP_MATCH_STATE_CHANGED", function() R.OnShuffleState() end)
	local function MaybeInspectPvEGroup()
		if not (cfg().enabled and (cfg().mplus or cfg().raid)) then return end
		if not (ns.Roles and ns.Roles.RequestGroup) then return end
		local _, instType = IsInInstance()
		if instType == "party" or instType == "raid" then ns.Roles.RequestGroup() end
	end
	ns:On("GROUP_ROSTER_UPDATE", function()
		if shuffle.active and shuffle.current then CaptureRoundRoster() end
		MaybeInspectPvEGroup()
	end)
	ns:On("ARENA_OPPONENT_UPDATE", function()
		if shuffle.active and shuffle.current then CaptureRoundRoster() end
	end)
	ns:On("ARENA_PREP_OPPONENT_SPECIALIZATIONS", function()
		if IsShuffleMatch() then R.OnShuffleState(); CaptureRoundRoster() end
	end)
	ns:On("PLAYER_REGEN_ENABLED", function()
		if pendingRecap then
			C_Timer.After(0.5, function() pcall(R.TryBackfillRecap) end)
		end
	end)
	ns:On("PLAYER_ENTERING_WORLD", function()
		MyName(); MyRealm()
		if C_PvP.IsMatchComplete and C_PvP.IsMatchComplete() then return end
		-- left while waiting for the rating changes: save what was read
		if state.pending and state.candidate and not state.done then
			local ok, err = pcall(Finish, state.candidate)
			if not ok then ns.Error(err) end
		elseif state.pending and not state.done then
			R.Note("left before the scoreboard could be read", nil, R.lastFailure)
		end
		Reset()
		local inBracket = R.Bracket()
		if pendingRecap and not inBracket then
			C_Timer.After(1.2, function() pcall(R.TryBackfillRecap) end)
		elseif inBracket then
			pendingRecap = nil
		end
		state.matchDmBefore = inBracket and DamageMeterSessionSet() or nil
		if not IsShuffleMatch() then R.ResetShuffle() else R.OnShuffleState() end
		pve.raid = nil
		if C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive and C_ChallengeMode.IsChallengeModeActive() then
			R.OnMPlusStart()
		else
			pve.mplus = nil
		end
		R.OnDelveEnter()
		MaybeInspectPvEGroup()
	end)
	ns:On("SCENARIO_UPDATE", function()
		local ok, err = pcall(R.OnDelveEnter)
		if not ok then ns.Error(err) end
	end)
	ns:On("SCENARIO_COMPLETED", function()
		if not (cfg().enabled and cfg().delves) then return end
		local snapDelve = pve.delve
		if not snapDelve or (snapDelve.isLair and not snapDelve.isLabyrinth) or snapDelve.recordedBossKill or snapDelve.completed then return end
		snapDelve.completed = true
		C_Timer.After(1.2, function()
			local ok, err = pcall(R.RecordDelve, snapDelve)
			if not ok then ns.Error(err) end
		end)
	end)
	ns:On("CHALLENGE_MODE_START", function() R.OnMPlusStart() end)
	ns:On("CHALLENGE_MODE_COMPLETED", function()
		if not (cfg().enabled and cfg().mplus) then return end
		local snapMPlus = pve.mplus
		C_Timer.After(1.5, function()
			if snapMPlus and not pve.mplus then pve.mplus = snapMPlus end
			local ok, err = pcall(R.RecordMPlus)
			if not ok then ns.Error(err) end
		end)
	end)
	ns:On("INSTANCE_ABANDON_VOTE_FINISHED", function(_, votePassed)
		local ok, err = pcall(R.OnMPlusAbandonVoteFinished, votePassed)
		if not ok then ns.Error(err) end
	end)
	ns:On("ENCOUNTER_START", function(_, id, name, diff, size)
		local ok, err = pcall(R.OnEncounterStart, id, name, diff, size)
		if not ok then ns.Error(err) end
	end)
	ns:On("ENCOUNTER_END", function(_, id, name, diff, size, success)
		local _, instType = GetInstanceInfo()
		if pve.raid or (readable(instType) and instType == "raid") then
			if not (cfg().enabled and cfg().raid) then pve.raid = nil return end
			local snapRaid = pve.raid
			pve.raid = nil
			C_Timer.After(1.2, function()
				local ok, err = pcall(R.RecordRaid, id, name, diff, size, success, snapRaid)
				if not ok then ns.Error(err) end
			end)
			return
		end
		local isKindo = readable(name) and type(name) == "string" and name:lower():find("kindo", 1, true) ~= nil
		local ctx = (cfg().enabled and cfg().delves) and R.DetectDelveContext() or nil
		if pve.delveBoss or (ctx and (ctx.isLair or isKindo)) then
			local snapDB = pve.delveBoss
			pve.delveBoss = nil
			local killed = readable(success) and (success == 1 or success == true) or false
			-- Mark before SCENARIO_COMPLETED fires on the same frame (except Labyrinth, which records both)
			if killed and pve.delve and not ((snapDB and snapDB.isLabyrinth) or pve.delve.isLabyrinth) then
				pve.delve.recordedBossKill = true
			end
			C_Timer.After(1.0, function()
				local ok, err = pcall(R.RecordDelveBoss, id, name, diff, size, success, snapDB)
				if not ok then ns.Error(err) end
			end)
			return
		end
		pve.raid = nil
	end)
	ns:On("PVP_MATCH_COMPLETE", function()
		if not cfg().enabled or state.done or state.pending then return end
		if C_Commentator and C_Commentator.IsSpectating and C_Commentator.IsSpectating() then return end
		if shuffle.active then EndShuffleRound(true) end
		state.pending, state.tries, state.startedAt = true, 0, GetTime()
		R.Note("match ended")
		RequestBattlefieldScoreData()
		ScheduleTryRecord()
	end)
	ns:On("UPDATE_BATTLEFIELD_SCORE", function()
		if shuffle.pendingSnap then TryShuffleSnapshot() end
		if state.pending and not state.done and state.tries > 0 then TryRecord() end
	end)
	if _G.SetItemRef and not R.hookedLink then
		R.hookedLink = true
		hooksecurefunc("SetItemRef", function(link)
			if ns.issecret(link) or type(link) ~= "string" then return end
			local ts = link:match("^addon:StinkieUIMH:(%d+)$")
			if ts then R.OpenMatch(tonumber(ts)) end
		end)
	end
end

---------------------------------------------------------------------------
-- Opening the history window (/mh)
---------------------------------------------------------------------------
StinkieUI_Shared = ns -- the history addon builds on Stinkie UI's widgets and fonts

function R.Open(tab, mode)
	local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
	if not (StinkieUI_History and StinkieUI_History.Toggle) then
		local loaded, reason = load("StinkieUI_History")
		if not loaded then
			ns:Print("Match History needs the StinkieUI_History addon folder next to StinkieUI (" .. tostring(reason) .. "). Enable it on the AddOns screen.")
			return
		end
	end
	if StinkieUI_History and StinkieUI_History.Toggle then StinkieUI_History.Toggle(tab, mode) end
end

-- Opens the history window directly on a specific match's scoreboard (by epoch timestamp).
function R.OpenMatch(timestamp)
	local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
	if not (StinkieUI_History and StinkieUI_History.OpenMatch) then
		local loaded, reason = load("StinkieUI_History")
		if not loaded then
			ns:Print("Match History needs the StinkieUI_History addon folder next to StinkieUI (" .. tostring(reason) .. "). Enable it on the AddOns screen.")
			return
		end
	end
	if StinkieUI_History and StinkieUI_History.OpenMatch then StinkieUI_History.OpenMatch(timestamp) end
end

-- Loads the history addon and returns a full CSV export of all saved records (PvP, Mythic+, Raid)
function R.ExportCSV()
	local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
	if not (StinkieUI_History and StinkieUI_History.Data) then
		local loaded, reason = load("StinkieUI_History")
		if not loaded then
			return nil, "History export needs the StinkieUI_History addon enabled (" .. tostring(reason) .. ")."
		end
	end
	local D = StinkieUI_History.Data
	D.Archive()
	D.MergeInbox()
	local prevLoadAll = D.loadAll
	D.loadAll = true
	D.summaries = nil
	D.BuildSummaries()
	local function specName(id)
		if not id then return "" end
		if GetSpecializationInfoByID then
			local ok, _, name = pcall(GetSpecializationInfoByID, id)
			if ok and readable(name) and name ~= "" then return name end
		end
		return tostring(id)
	end
	local csv = D.CSV(D.summaries or {}, specName)
	local count = #(D.summaries or {})
	D.loadAll = prevLoadAll
	local uiWin = _G.StinkieUI_MatchHistory
	local uiShown = uiWin and uiWin:IsShown()
	if not uiShown and D.Release then
		D.Release()
	elseif uiShown and not prevLoadAll then
		D.summaries = nil
		D.BuildSummaries()
		if StinkieUI_History and StinkieUI_History.Refresh then StinkieUI_History.Refresh() end
	end
	return csv, nil, count
end

-- Loads the history addon (without opening the window) and imports Rated Tracker's matches
function R.Import()
	local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
	if not (StinkieUI_History and StinkieUI_History.StartImport) then
		local loaded, reason = load("StinkieUI_History")
		if not loaded then
			ns:Print("Match History needs the StinkieUI_History addon folder next to StinkieUI (" .. tostring(reason) .. ").")
			return
		end
	end
	StinkieUI_History.Data.Archive()
	StinkieUI_History.Data.MergeInbox()
	StinkieUI_History.StartImport()
end

SLASH_STINKIEMH1 = "/sh"
SLASH_STINKIEMH2 = "/mh"
SLASH_STINKIEMH3 = "/matchhistory"
SlashCmdList.STINKIEMH = function(msg)
	msg = strlower(strtrim(msg or ""))
	if msg == "import" then R.Import() return end
	if msg == "mplus" or msg == "m+" or msg == "mythic+" or msg == "keys" then R.Open("matches", "mplus") return end
	if msg == "raid" or msg == "raids" or msg == "bosses" then R.Open("matches", "raid") return end
	if msg == "delve" or msg == "delves" or msg == "nemesis" then R.Open("matches", "delves") return end
	if msg == "pvp" then R.Open("matches", "pvp") return end
	R.Open((msg == "stats" or msg == "charts") and msg or nil)
end

ns:RegisterModule("MatchRecorder", R)
