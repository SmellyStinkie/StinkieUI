-- Smoke and logic tests for Stinkie UI 0.27.0 (new features + options).
local ns = TEST_NS
local function print(...) local p = {} for i = 1, select("#", ...) do p[#p + 1] = tostring((select(i, ...))) end io.write(table.concat(p, " ") .. "\n") end
local passed, failed = 0, 0
local function check(name, cond, extra)
	if cond then passed = passed + 1 else failed = failed + 1; print("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end
end
local function flushErrors(label)
	if #MOCK.errors > 0 then
		for _, e in ipairs(MOCK.errors) do io.write("ERROR [" .. label .. "] " .. e .. "\n") end
		failed = failed + #MOCK.errors
		MOCK.errors = {}
	end
end

-- The checks below were written against fixed sizes and switches. The default layout (Preset.lua)
-- is Stinkie's own and changes with it, so the settings those checks lean on are pinned here,
-- before the addon reads them. A fresh install with the real layout is a scenario in modules.lua.
do
	local d = ns.defaults
	d.blitzMap.views = {}
	d.blitzMap.iconSize = 22
	d.blitzMap.nameStyle.size = 10
	d.blitzMap.nodeSize = 22
	d.blitzMap.point[1] = "LEFT"
	d.blitzMap.point[2] = 30
	d.blitzMap.point[3] = 120
	d.blitzMap.width = 340
	d.character.background = "warband:25"
	d.character.dim = 0.65
	d.character.outerDim = 0.65
	d.character.ownedOnly = false
	d.character.scale = 1.45
	d.objectives.hideDungeon = true
	d.objectives.questText.enabled = false
	d.objectives.questText.point[3] = -170
	d.objectives.zoneGroups = false
	d.party.castbar.height = 10
	d.party.castbar.textStyle.size = 10
	d.party.dispelIcons = false
	d.party.dispelPosition = "BELOW"
	d.party.dispelSize = 0
	d.party.leaderIcon = false
	d.party.point[3] = 84
	d.party.showPlayer = false
	d.party.tankIcon = false
	d.party.tankSize = 14
	d.party.targetThickness = 1
	d.partyTargets.healthText = "percent"
	d.partyTargets.nameStyle.size = 10
	d.queueInfo.eyeMove = false
	d.queueInfo.eyePoint[1] = "BOTTOMRIGHT"
	d.queueInfo.eyePoint[2] = -330
	d.queueInfo.eyePoint[3] = 40
	d.queueInfo.eyeScale = 1
	d.queueInfo.header = false
	d.raid.aggro = true
	d.raid.buffSize = 14
	d.raid.buffs = true
	d.raid.debuffSize = 16
	d.raid.debuffs = "all"
	d.raid.defensiveSize = 20
	d.raid.dispelHighlight = true
	d.raid.groupSpacing = 6
	d.raid.height = 44
	d.raid.hideInBattlegrounds = false
	d.raid.keepGroups = true
	d.raid.leaderIcon = false
	d.raid.maxColumns = 8
	d.raid.nameStyle.size = 11
	d.raid.perColumn = 5
	d.raid.point[2] = 20
	d.raid.point[3] = -220
	d.raid.privateAuras = true
	d.raid.privateSize = 18
	d.raid.rangeAlpha = 0.45
	d.raid.roleIcon = "all"
	d.raid.roleSize = 11
	d.raid.sort = "GROUP"
	d.raid.spacing = 2
	d.raid.targetThickness = 1
	d.raid.width = 80
end

-- boot
MOCK.Fire("ADDON_LOADED", "StinkieUI")
MOCK.Fire("PLAYER_LOGIN")
MOCK.Fire("PLAYER_ENTERING_WORLD", true, false)
MOCK.Advance(1)
flushErrors("boot")
ns.db.matchHistory.loadMonths = 0 -- the older tests count every match
check("db loaded", ns.db and ns.db.flagCap and ns.db.bgTimers and ns.db.matchHistory)

---------------------------------------------------------------------------
-- Flag Cap logic
---------------------------------------------------------------------------
local L = ns.FlagCap.Logic
check("yards", math.abs(L.Yards(0, 0, 0.003, 0.004, 1000, 1000) - 5) < 1e-6)
check("status oncap", L.Status(4, 8, true) == "ONCAP")
check("status carried", L.Status(40, 8, true) == "CARRIED")
check("status dropped", L.Status(40, 8, false) == "DROPPED")
local spot = L.Learn({}, 0.5, 0.5)
L.Learn(spot, 0.52, 0.5)
check("learn avg", math.abs(spot.x - 0.51) < 1e-9 and spot.n == 2)
local f = L.NewFlag("Alliance")
check("first absent no event", L.Step(f, 0, nil) == nil)
check("pickup event", L.Step(f, 1, 0.2, 0.2, 1000, 600, false) == "PICKUP")
check("moving = carried", (L.Step(f, 1.2, 0.202, 0.2, 1000, 600, false) == nil) and f.carried)
L.Step(f, 3, 0.202, 0.2, 1000, 600, false)
check("still 1.8s = not carried", not f.carried)
check("gone event", L.Step(f, 4, nil) == "GONE")
do
	-- the cap spot is the base a flag didn't start from, whichever team's flag it is
	local spots = ns.FlagCap.BASE_SPOTS[1339]
	local a, b = spots[1], spots[2]
	check("picked up at one base, caps at the other", L.CapSpot(spots, a.x, a.y, 1145, 764, 50) == b)
	check("and the same the other way", L.CapSpot(spots, b.x, b.y, 1145, 764, 50) == a)
	check("mid-field pickup has no new cap spot", L.CapSpot(spots, 0.5, 0.5, 1145, 764, 50) == nil)
	check("near a base still counts", L.CapSpot(spots, a.x + 0.01, a.y, 1145, 764, 50) == b)
	check("old and current Warsong share bases", ns.FlagCap.BASE_SPOTS[92] == spots)
	check("Twin Peaks is listed", ns.FlagCap.BASE_SPOTS[206] ~= nil)
end

---------------------------------------------------------------------------
-- Flag Cap in a (mock) Warsong Gulch
---------------------------------------------------------------------------
MOCK.instanceType, MOCK.instanceName, MOCK.instanceID, MOCK.mapID = "pvp", "Warsong Gulch", 2106, 1339
MOCK.flags = { { tex = 137200 }, { tex = 137218 } } -- both at base (no position)
MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
MOCK.Advance(1.2)
check("flag map detected", ns.FlagCap.flagMap == true)
check("holder hidden with flags home", not ns.FlagCap.holder:IsShown())
-- Horde player picks up the Alliance flag at the Alliance base (0.5, 0.1)
MOCK.flags[1].x, MOCK.flags[1].y = 0.5, 0.1
MOCK.Advance(0.3)
-- Alliance player picks up the Horde flag at the Horde base (0.5, 0.9)
MOCK.flags[2].x, MOCK.flags[2].y = 0.5, 0.9
MOCK.Advance(0.3)
-- the Alliance flag runs to the Horde base
for i = 1, 20 do MOCK.flags[1].y = 0.1 + i * 0.04; MOCK.Advance(0.2) end
MOCK.flags[1].x, MOCK.flags[1].y = 0.530, 0.930
MOCK.Advance(0.25)
check("indicator shown", ns.FlagCap.holder:IsShown())
local found
for _, o in ipairs(MOCK.frames) do if o._kind == "FontString" and o._text == "ON CAP" then found = true end end
check("ON CAP shown", found)
-- Horde flag dropped mid-field: stops moving -> shows DROPPED countdown
MOCK.flags[2].y = 0.5
MOCK.Advance(2)
local droppedShown
for _, o in ipairs(MOCK.frames) do
	if o._kind == "FontString" and type(o._text) == "string" and (o._text:find("^DROPPED") or o._text:find("^DROP ")) and o._parent and o._parent._parent and o._parent._parent:IsShown() then droppedShown = true end
end
check("dropped flag shown with DROPPED countdown", droppedShown)
check("carried flag still shown", ns.FlagCap.holder:IsShown())
local flagIcon
for _, o in ipairs(MOCK.frames) do if o._kind == "Texture" and o._parent and o._parent._parent == ns.FlagCap.holder and o._tex == ns.MEDIA.flag then flagIcon = true end end
check("plain flag icon only", flagIcon)
flushErrors("flagcap")
ns.FlagCap.Debug()
flushErrors("flagcap debug")

---------------------------------------------------------------------------
-- BG Timers
---------------------------------------------------------------------------
local T = ns.BGTimers.Logic
local d = T.ParseDurations({ "Arathi Basin = 60", "Deepwind Gorge=45", "junk" })
check("durations parsed", d["arathi basin"] == 60 and d["deepwind gorge"] == 45)
local node = {}
check("assault starts", T.OnNodeChange(node, 100, 60, nil) == "START" and node.timerEnd == 160)
check("defended stops", T.OnNodeChange(node, 120, 60, nil) == "STOP" and node.timerEnd == nil)
check("re-assault starts", T.OnNodeChange(node, 130, 60, nil) == "START")
check("turn at end stops", T.OnNodeChange(node, 190, 60, nil) == "STOP" and node.recentEnd == 190)
check("turn after expiry ignored", T.OnNodeChange(node, 191, 60, nil) == nil)
check("atlas contested", T.OnNodeChange({}, 0, 60, "BG-Alliance-Stables-Contested") == "START")
local rA, rH = T.Rates({ { t = 0, a = 100, h = 100 }, { t = 10, a = 200, h = 130 } }, 10, 30)
check("rates", rA == 10 and rH == 3)
local w, secs, lose = T.Predict(1000, 1100, 10, 3, 1500)
check("predict alliance", w == "Alliance" and secs == 50 and lose == 1250)
check("predict none", T.Predict(1, 1, 0, 0, 1500) == nil)

MOCK.flags = {}
MOCK.instanceName, MOCK.instanceID, MOCK.mapID, MOCK.mapName = "Arathi Basin", 2107, 1366, "Arathi Basin"
MOCK.pois = { [1] = { name = "Stables", textureIndex = 10 }, [2] = { name = "Blacksmith", textureIndex = 15 }, [3] = { name = "Stables Graveyard", textureIndex = 4 } }
MOCK.widgets = { { widgetID = 7, widgetType = 3 } }
MOCK.widgetInfo = { [7] = { leftBarValue = 500, rightBarValue = 400, leftBarMax = 1500, rightBarMax = 1500 } }
MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
MOCK.Advance(1.1)
MOCK.pois[1].textureIndex = 11 -- assaulted
MOCK.Fire("AREA_POIS_UPDATED")
for i = 1, 12 do
	MOCK.widgetInfo[7].leftBarValue = 500 + i * 10
	MOCK.widgetInfo[7].rightBarValue = 400 + i * 4
	MOCK.Advance(1)
end
local labels = {}
for _, o in ipairs(MOCK.frames) do if o._kind == "FontString" and o._shown and o._parent and o._parent._parent == ns.BGTimers.holder then labels[o._text] = true end end
check("stables timer bar", labels["Stables"])
local winText
for k in pairs(labels) do if tostring(k):find("wins") then winText = k end end
check("win prediction bar", winText ~= nil, winText)
check("graveyard ignored", not labels["Stables Graveyard"])
MOCK.dead, MOCK.resTime = true, 17
MOCK.Advance(1.1)
local res
for _, o in ipairs(MOCK.frames) do if o._kind == "FontString" and o._text == "RESURRECT" then res = true end end
check("resurrection bar", res)
MOCK.dead = false
ns.BGTimers.Debug()
flushErrors("bgtimers")

-- Blitz base cycle on Arathi Basin and Deepwind Gorge
do
	local BT, L = ns.BGTimers, ns.BGTimers.Logic
	check("cycle maps", L.IsCycleMap("Arathi Basin") and L.IsCycleMap("Deepwind Gorge"))
	check("not Gilneas", not L.IsCycleMap("Battle for Gilneas"))
	local n = {}
	check("assault: 30 seconds", L.OnCycleChange(n, 100, nil) and n.phase == "assault" and n.phaseEnd == 130)
	check("taken over: starts again", L.OnCycleChange(n, 110, nil) and n.phase == "assault" and n.phaseEnd == 140)
	check("turned: locked 45 seconds", L.OnCycleChange(n, 139, nil) and n.phase == "lock" and n.phaseEnd == 184)
	check("locked: icon changes ignored", not L.OnCycleChange(n, 150, nil) and n.phase == "lock" and n.phaseEnd == 184)
	check("still locked: no move", not L.Advance(n, 183) and n.phase == "lock")
	check("lock ends: 5 second reset", L.Advance(n, 184) and n.phase == "reset" and n.phaseEnd == 189)
	check("reset: no team", n.team == nil)
	check("reset ends: open", L.Advance(n, 189) and n.phase == nil)
	check("opening icon isn't an assault", not L.OnCycleChange(n, 190, nil) and n.phase == nil)
	check("next assault counts", L.OnCycleChange(n, 200, nil) and n.phase == "assault")

	n = { }
	L.OnCycleChange(n, 0, "BG-Horde-Stables-Contested")
	check("names give the team", n.team == "Horde")
	check("clock alone moves it on", L.Advance(n, 30) and n.phase == "lock" and n.phaseEnd == 75 and n.team == "Horde")
	check("late turn icon changes nothing", not L.OnCycleChange(n, 31, "BG-Horde-Stables") and n.phaseEnd == 75)
	check("a long gap runs through", L.Advance(n, 500) and n.phase == nil)
	n = {}
	L.OnCycleChange(n, 0, "BG-Horde-Stables-Contested")
	check("other team's assault restarts", L.OnCycleChange(n, 10, "BG-Alliance-Stables-Contested") and n.team == "Alliance" and n.phaseEnd == 40)
	check("same assault doesn't", not L.OnCycleChange(n, 11, "BG-Alliance-Stables-Contested") and n.phaseEnd == 40)
	check("named neutral icon clears it", L.OnCycleChange(n, 12, "BG-Neutral-Stables") and n.phase == nil)
	check("named neutral icon doesn't start one", not L.OnCycleChange(n, 13, "BG-Neutral-Stables") and n.phase == nil)
	check("labels", L.PhaseLabel("Stables", "assault") == "Stables" and L.PhaseLabel("Stables", "lock") == "Stables locked"
		and L.PhaseLabel("Stables", "reset") == "Stables opens")

	local oldName, oldMap, oldBracket = MOCK.instanceName, MOCK.mapName, MOCK.bracket
	local function shown()
		local out = {}
		for _, o in ipairs(MOCK.frames) do
			if o._kind == "FontString" and o._parent and o._parent:IsShown() and o._parent._parent == BT.holder and o._text then
				out[o._text] = true
			end
		end
		return out
	end
	MOCK.bracket = "blitz"
	check("Blitz on Arathi Basin uses the cycle", BT.UsesCycle())
	MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
	MOCK.Advance(1.1)
	MOCK.pois[1].textureIndex = 21
	MOCK.Fire("AREA_POIS_UPDATED")
	MOCK.Advance(1)
	check("bar: assault", shown()["Stables"])
	check("the map list doesn't set the time", shown()["0:29"] or shown()["0:28"])
	for _ = 1, 30 do MOCK.Advance(1) end
	check("bar: locked", shown()["Stables locked"] and not shown()["Stables"])
	for _ = 1, 45 do MOCK.Advance(1) end
	check("bar: opens", shown()["Stables opens"] and not shown()["Stables locked"])
	for _ = 1, 7 do MOCK.Advance(1) end
	check("bar: gone once open", not shown()["Stables opens"])
	MOCK.instanceName, MOCK.mapName = "Battle for Gilneas", "Battle for Gilneas"
	check("Gilneas keeps the normal timer", not BT.UsesCycle())
	MOCK.instanceName, MOCK.mapName = oldName, oldMap
	MOCK.bracket = nil
	check("normal Arathi Basin keeps the normal timer", not BT.UsesCycle())
	MOCK.bracket = oldBracket
	MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
end
flushErrors("blitz cycle")

-- Blitz Map
do
	local BM, L, c = ns.BlitzMap, ns.BlitzMap.Logic, ns.db.blitzMap
	check("blitz map is on in the preset, hidden outside Blitz", c.enabled == true and not BM.frame:IsShown())
	check("map is clipped", BM.view._clips == true)

	-- markers
	local A, H = L.Icon(137200), L.Icon(137218)
	check("alliance flag", A.kind == "flag" and A.color[3] > A.color[1])
	check("horde flag", H.kind == "flag" and H.color[1] > H.color[3])
	check("orbs", L.Icon(625754).kind == "orb" and L.Icon(625757).kind == "orb" and L.Icon(625755).color ~= L.Icon(625756).color)
	check("flag by file name", L.Icon("Interface\\WorldStateFrame\\HordeFlag") == H)
	check("orb by file name", L.Icon("interface/minimap/templeofkotmogu_ball_green").kind == "orb")
	check("unknown marker is a neutral flag", L.Icon(1).kind == "flag" and L.Icon(nil).kind == "flag")

	-- zoom keeps the point under the cursor, and the map fills the window
	local x, y = L.ZoomAt(1, 2, 0, 0, 100, 50, 300, 200)
	check("zoom at the cursor", x == -100 and y == -50)
	x, y = L.ZoomAt(2, 4, -100, -50, 250, 150, 300, 200)
	check("zoomed further", x == -450 and y == -250, x)
	x, y = L.ClampPan(50, 50, 2, 300, 200)
	check("can't pull past the top left", x == 0 and y == 0)
	x, y = L.ClampPan(-900, -900, 2, 300, 200)
	check("or the bottom right", x == -300 and y == -200)
	x, y = L.ZoomAt(2, 1, -300, -200, 10, 10, 300, 200)
	check("zoomed out fits again", x == 0 and y == 0)
	x, y = L.Place(0.5, 0.25, 2, -100, -50, 300, 200)
	check("pin follows zoom", x == 200 and y == 50)
	check("zoom stops", L.NextZoom(1, -1) == 1 and L.NextZoom(6, 1) == 6 and L.NextZoom(1, 1) == 1.25)
	check("zoom gets back to exactly 1", L.NextZoom(1.25, -1) == 1)

	local cols, rows = L.TileGrid({ layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 })
	check("tile grid", cols == 4 and rows == 3)

	-- map art
	local saved = {}
	local function stub(tbl, k, fn) saved[#saved + 1] = { tbl, k, rawget(tbl, k) }; rawset(tbl, k, fn) end
	local art = {}
	for i = 1, 12 do art[i] = 1000 + i end
	local hasArt = true
	local positions = {}
	stub(C_Map, "GetMapArtLayers", function()
		return hasArt and { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } } or nil
	end)
	stub(C_Map, "GetMapArtLayerTextures", function() return art end)
	stub(C_Map, "GetPlayerMapPosition", function(_, unit) return positions[unit] end)
	stub(_G, "IsInRaid", function() return true end)
	stub(_G, "GetNumGroupMembers", function() return 3 end)
	stub(_G, "UnitIsUnit", function(a, b) return a == "raid2" and b == "player" end)

	-- test mode needs nothing but the map
	BM:SetTestMode(true)
	check("test mode shows it, enabled or not", BM.frame:IsShown())
	check("window keeps the map's shape", math.abs(BM.frame._h - c.width * 668 / 1002) < 0.01 and BM.frame._w == c.width,
		tostring(BM.frame._w) .. " " .. tostring(BM.frame._h))
	check("fake team, markers, cart and bases drawn", BM.shownPins == 18, BM.shownPins)
	local pins = L.TestPins(10, true)
	check("Blitz Map test team has expected 8 icons and classes",
		pins[1].name == "Stinkie" and pins[1].class == "WARLOCK"
		and pins[2].name == "Dinkie" and pins[2].class == "DRUID"
		and pins[3].name == "Pinkie" and pins[3].class == "PRIEST" and pins[3].healer == true
		and pins[4].name == "Pack" and pins[4].class == "WARLOCK"
		and pins[5].name == "Caste" and pins[5].class == "ROGUE"
		and pins[6].name == "Vilden" and pins[6].class == "MAGE"
		and pins[7].name == "Thunda" and pins[7].class == "SHAMAN"
		and pins[8].name == "Neo" and pins[8].class == "ROGUE")
	check("test pins stay on the map", (function()
		for _, p in ipairs(pins) do
			if p.x < 0 or p.x > 1 or p.y < 0 or p.y > 1 then return false end
		end
		return true
	end)())
	BM.OnWheel(1)
	check("wheel zooms", BM.canvas._scale == 1.25, BM.canvas._scale)
	BM.OnWheel(-1)
	check("and back", BM.canvas._scale == 1)
	-- each map remembers its zoom and spot
	do
		local u, v = L.ViewCenter(-100, -50, 2, 300, 200)
		x, y = L.PanForCenter(u, v, 2, 300, 200)
		check("view round trip", math.abs(x + 100) < 0.001 and math.abs(y + 50) < 0.001)
		x, y = L.PanForCenter(u, v, 2, 600, 400)
		check("view follows a wider window", math.abs(x + 200) < 0.001 and math.abs(y + 100) < 0.001)
		x, y = L.PanForCenter(0, 0, 2, 300, 200)
		check("a saved view stays on the map", x == 0 and y == 0)

		check("nothing saved at full map", next(c.views) == nil)
		BM.OnWheel(1)
		BM.OnWheel(1)
		local saved = c.views[BM.mapID]
		check("zoom is saved for this map", saved and math.abs(saved.zoom - 1.5625) < 0.001)
		local keptU = saved.u
		BM.mapID = nil
		BM.Check()
		check("zoom comes back", math.abs(BM.canvas._scale - 1.5625) < 0.001, BM.canvas._scale)
		check("so does the spot", math.abs(c.views[BM.mapID].u - keptU) < 0.001)
		c.views[1234] = { zoom = 99, u = 0.5, v = 0.5 }
		check("other maps have their own", c.views[BM.mapID].zoom ~= 99)
		c.views[1234] = nil
		BM.OnWheel(-1)
		BM.OnWheel(-1)
		check("zooming all the way out clears it", c.views[BM.mapID] == nil and BM.canvas._scale == 1)
	end
	local before = BM.shownPins
	MOCK.Advance(0.2)
	check("test mode keeps drawing", BM.shownPins == before)

	-- moving saves where it landed
	local f = BM.frame
	local shift = false
	stub(_G, "IsShiftKeyDown", function() return shift end)
	f:GetScript("OnDragStart")(f, "LeftButton")
	check("drag looks around, doesn't move the window", BM.panning ~= nil and not BM.moving)
	f:GetScript("OnDragStop")(f)
	check("drag ends", BM.panning == nil)
	shift = true
	f:GetScript("OnDragStart")(f, "LeftButton")
	check("shift+drag moves the window", BM.moving == true and BM.panning == nil)
	f:GetScript("OnDragStop")(f)
	check("position saved", c.point[1] == "CENTER" and not BM.moving)
	shift = false
	c.point = ns.defaults.blitzMap.point
	BM:SetTestMode(false)
	check("test mode off hides it", not BM.frame:IsShown())

	-- a real match
	c.enabled = true
	BM:Refresh()
	check("not in Blitz: hidden", not BM.frame:IsShown())
	local oldBracket = MOCK.bracket
	MOCK.bracket = "blitz"
	positions = { player = { x = 0.5, y = 0.5 }, raid1 = { x = 0.2, y = 0.3 }, raid2 = { x = 0.5, y = 0.5 }, raid3 = { x = 0, y = 0 } }
	MOCK.flags = { { x = 0.4, y = 0.4, tex = 137218 }, { x = 0, y = 0, tex = 137200 } }
	BM.Check()
	check("shows in Blitz", BM.frame:IsShown())
	local found = BM.Collect(BM.mapID)
	local units, flags, me = 0, 0, 0
	for _, p in ipairs(found) do
		if p.kind == "unit" then units = units + 1 else flags = flags + 1 end
		if p.me then me = me + 1 end
	end
	check("you once, teammates once", units == 2 and me == 1, units)
	check("no position, no dot of ours", found[1].unit == "raid1")
	do
		-- carts: the game's own icon and facing, nothing else from the vehicle list
		local list = {
			{ x = 0.3, y = 0.4, atlas = "vehicle-silvershardmines-minecartred", facing = 1.5, isAlive = true, isPlayer = false },
			{ x = 0.5, y = 0.5, atlas = "vehicle-ground-occupied", facing = 0, isAlive = true, isPlayer = false },
			{ x = 0.6, y = 0.6, atlas = "vehicle-hordecart", facing = 0, isAlive = false, isPlayer = false },
			{ x = 0.7, y = 0.7, atlas = "vehicle-alliancecart", facing = 0, isAlive = true, isPlayer = true },
			{ x = { __secret = true }, y = 0.7, atlas = "vehicle-hordecart", facing = 0, isAlive = true, isPlayer = false },
		}
		local old = rawget(C_PvP, "GetBattlefieldVehicles")
		rawset(C_PvP, "GetBattlefieldVehicles", function() return list end)
		local carts = {}
		for _, p in ipairs(BM.Collect(BM.mapID)) do
			if p.kind == "cart" then carts[#carts + 1] = p end
		end
		check("one cart on the map", #carts == 1, #carts)
		check("cart keeps the game's icon", carts[1] and carts[1].atlas == "vehicle-silvershardmines-minecartred")
		check("cart faces where it's going", carts[1] and carts[1].facing == 1.5)
		rawset(C_PvP, "GetBattlefieldVehicles", nil)
		local ok = pcall(BM.Collect, BM.mapID)
		check("no vehicle list from the game still draws", ok)
		rawset(C_PvP, "GetBattlefieldVehicles", old)
		BM.Collect(BM.mapID)
	end
	do
		-- the game draws the ones the addon can't place
		local layer, added, cleared, sized = BM.gameLayer, {}, 0, nil
		check("game dots draw over the bases", layer:GetFrameLevel() > BM.pins:GetFrameLevel(), layer:GetFrameLevel())
		local isDot = false
		for _, u in ipairs(BM.gameDots) do if u == "raid3" then isDot = true end end
		check("no position goes to the game's dots", isDot)
		layer.ClearUnits = function() cleared = cleared + 1 end
		layer.AddUnit = function(_, unit, _, w) added[#added + 1] = unit; sized = w end
		BM.UpdateGameDots()
		check("game dots drawn at the dot size", #added == #BM.gameDots and sized == c.dotSize, sized)
		local oldColor = ns.GetUnitClassColor
		local plain = 0
		layer.AddUnit = function(_, _, _, _, _, r)
			if r ~= 1 then error("refused") end
			plain = plain + 1
		end
		ns.GetUnitClassColor = function() return { r = 0.5, g = 0.5, b = 0.5 } end
		BM.UpdateGameDots()
		check("a refused color falls back", plain == #BM.gameDots, plain)
		ns.GetUnitClassColor = oldColor
		-- healers are a plus, a little bigger; a hidden role stays a dot
		local oldRole, art, w = UnitGroupRolesAssigned, nil, nil
		layer.AddUnit = function(_, _, tex, width) art, w = tex, width end
		UnitGroupRolesAssigned = function() return "HEALER" end
		BM.UpdateGameDots()
		check("a healer is a plus", art == ns.MEDIA.cross and w == c.dotSize * BM.HEALER_SCALE, tostring(art))
		UnitGroupRolesAssigned = function() return "DAMAGER" end
		BM.UpdateGameDots()
		check("damage stays a dot", art == ns.MEDIA.dot and w == c.dotSize, tostring(art))
		UnitGroupRolesAssigned = function() return { __secret = true } end
		BM.UpdateGameDots()
		check("a hidden role stays a dot", art == ns.MEDIA.dot, tostring(art))
		UnitGroupRolesAssigned = oldRole
		-- the game's dots have no name beside them: the ones under the mouse are named at the cursor
		local oldOver = BM.frame.IsMouseOver
		BM.frame.IsMouseOver = function() return true end
		layer.GetMouseOverUnits = function() return "raid3", { __secret = true }, "raid4" end
		local units = BM.HoverUnits()
		check("the game says whose dots are under the mouse", units and #units == 2 and units[1] == "raid3" and units[2] == "raid4")
		BM.UpdateHover()
		check("their names show at the cursor", BM.hover:IsShown() and BM.hover.lines[1]:IsShown() and BM.hover.lines[2]:IsShown()
			and not BM.hover.lines[3]:IsShown())
		c.names = false
		BM.UpdateHover()
		check("not with names switched off", not BM.hover:IsShown())
		c.names = true
		layer.GetMouseOverUnits = function() error("refused") end
		BM.UpdateHover()
		check("a refusal just shows nothing", not BM.hover:IsShown())
		layer.GetMouseOverUnits = function() return "raid3" end
		BM.frame.IsMouseOver = function() return false end
		BM.UpdateHover()
		check("nor with the mouse off the map", not BM.hover:IsShown())
		BM.frame.IsMouseOver = oldOver
		flushErrors("blitz map hover names")
		wipe(BM.gameDots)
		cleared = 0
		BM.UpdateGameDots()
		check("dots clear when not needed", cleared == 1)
		BM.UpdateGameDots()
		check("nothing to redo while empty", cleared == 1)
		layer.ClearUnits, layer.AddUnit = nil, nil
		BM.Collect(BM.mapID)
	end
	check("markers with no spot are skipped", flags == 1 and found[#found].color[1] > 0.9)
	do
		local secret, old = {}, ns.issecret
		ns.issecret = function(v) return v == secret end
		check("collect doesn't choke", #BM.Collect(BM.mapID) == 3)
		ns.issecret = old
	end
	-- bases and objectives
	do
		local vignettes = {
			a = { name = "Alliance Flag", onWorldMap = true },
			b = { name = "Crystal", onWorldMap = true, atlasName = "crystal-icon" },
			c = { name = "Dead thing", onWorldMap = true, isDead = true, atlasName = "x" },
			d = { name = "Not on the map", atlasName = "x" },
		}
		local oldVignette = C_VignetteInfo
		C_VignetteInfo = {
			GetVignettes = function() return { "a", "b", "c", "d" } end,
			GetVignetteInfo = function(guid) return vignettes[guid] end,
			GetVignettePosition = function() return { x = 0.6, y = 0.6 } end,
		}
		local oldPois = MOCK.pois
		MOCK.pois = {
			[1] = { name = "Stables", textureIndex = 36, position = { x = 0.3, y = 0.3 } },
			[2] = { name = "Stables Graveyard", textureIndex = 8, position = { x = 0.1, y = 0.1 } },
			[3] = { name = "Farm", atlasName = "farm-horde", position = { x = 0.7, y = 0.7 } },
			[4] = { name = "No icon", position = { x = 0.2, y = 0.2 } },
		}
		local got = BM.ReadObjectives(BM.mapID)
		local names = {}
		for _, p in ipairs(got) do names[#names + 1] = tostring(p.name) .. ":" .. p.kind end
		local list = table.concat(names, ",")
		check("bases, no graveyards or empty spots", list:find("Stables:node", 1, true) and list:find("Farm:node", 1, true)
			and not list:find("Graveyard", 1, true) and not list:find("No icon", 1, true), list)
		check("uncapped flag uses our art", list:find("nil:flag", 1, true) ~= nil, list)
		check("other objectives use their icon", list:find("Crystal:node", 1, true) ~= nil, list)
		check("dead or off-map ones are skipped", #got == 4, #got)
		check("base keeps its icon number", got[1].poiIndex == 36 and got[2].atlas == "farm-horde")
		local flags, hideFlag = C_Map.GetMapInfo, Enum.UIMapFlag
		Enum.UIMapFlag = { HideVignettes = 4 }
		stub(C_Map, "GetMapInfo", function() return { flags = 6 } end)
		check("a map that hides vignettes", #BM.ReadObjectives(BM.mapID) == 2)
		Enum.UIMapFlag = hideFlag
		stub(C_Map, "GetMapInfo", flags)
		local ok, draw = pcall(function()
			BM.UpdateObjectives()
			stub(C_Minimap, "GetPOITextureCoords", function() return 0, 0.1, 0, 0.1 end)
			MOCK.Advance(0.2)
			return BM.shownPins
		end)
		check("objectives are drawn", ok and draw >= 6, tostring(draw))
		c.nodes = false
		BM.UpdateObjectives()
		check("objectives can be turned off", #BM.objectives == 0)
		c.nodes = true
		C_VignetteInfo, MOCK.pois = oldVignette, oldPois
		BM.UpdateObjectives()
	end
	hasArt = false
	BM.mapID = nil
	BM.Check()
	check("no map art: nothing shows", not BM.frame:IsShown())
	hasArt = true
	do
		local title, text
		local real = ns.Chat.ShowText
		ns.Chat.ShowText = function(a, b) title, text = a, b end
		ns.BlitzMap.Debug()
		ns.Chat.ShowText = real
		check("map report opens to copy", title == "Blitz Map report" and text:find("Blitz Map: map", 1, true) ~= nil, title)
		check("map report lists game dots", text:find("game dots", 1, true) ~= nil)
		local p = ns.Chat.ShowText("Test report", "line")
		check("copy window shows the text", p:IsShown() and p.text == "line")
		p:Hide()
	end
	MOCK.bracket = oldBracket
	MOCK.flags = {}
	c.enabled = false
	BM.mapID = nil
	BM:Refresh()
	check("off again", not BM.frame:IsShown())
	for i = #saved, 1, -1 do rawset(saved[i][1], saved[i][2], saved[i][3]) end
end
flushErrors("blitz map")

---------------------------------------------------------------------------
-- Match recorder: a 3v3
---------------------------------------------------------------------------
MOCK.instanceType, MOCK.instanceName, MOCK.instanceID, MOCK.bracket = "arena", "Nagrand Arena", 1505, "arena"
MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
local function score(name, classToken, spec, team, dmg, heal, rating, rchg, mmr, mmrchg)
	return { name = name, guid = (name == "Stinkie") and "Player-1-ABC" or nil, classToken = classToken, talentSpec = spec, raceName = "Orc", faction = team,
		damageDone = dmg, healingDone = heal, killingBlows = 1, deaths = 0, honorableKills = 2, rating = rating, ratingChange = rchg,
		prematchMMR = mmr, mmrChange = mmrchg, roleAssigned = 8, stats = { { pvpStatID = 5, pvpStatValue = 2, name = "Flag, Captures" } } }
end
MOCK.scores = {
	score("Stinkie", "WARLOCK", "Destruction", 0, 3200000, 400000, 1850, 14, 1900, 12),
	score("Pinkie-Area 52", "PRIEST", "Discipline", 0, 900000, 4000000, 1840, 14, 1880, 10),
	score("Minkie", "ROGUE", "Subtlety", 0, 2500000, 100000, 1860, 14, 1910, 9),
	score("Enemy1-Stormrage", "MAGE", "Frost", 1, 2000000, 200000, 1830, -13, 1870, -11),
	score("Enemy2-Stormrage", "ROGUE", "Assassination", 1, 2200000, 100000, 1830, -13, 1870, -11),
	score("Enemy3-Stormrage", "PRIEST", "Holy", 1, 600000, 3800000, 1830, -13, 1870, -11),
}
MOCK.team, MOCK.winner = 0, 0
MOCK.Fire("PVP_MATCH_ACTIVE")
MOCK.Fire("PVP_MATCH_COMPLETE", 0, 312)
MOCK.Advance(1.1)
flushErrors("recorder")
check("inbox has match", StinkieUIMatchInbox and #StinkieUIMatchInbox.records == 1, StinkieUIMatchInbox and #StinkieUIMatchInbox.records)
local C = ns.MatchRecorder.Codec
local m = C.Decode(StinkieUIMatchInbox.records[1])
check("decoded bracket", m and m.bracket == "3v3", m and m.bracket)
check("decoded result", m and m.result == "W")
check("decoded rating", m and m.rating == 1850 and m.ratingAfter == 1864)
check("decoded me", m and m.players[m.me].name == "Stinkie-Tichondrius")
check("decoded enemy spec", m and m.players[4].spec == 64)
check("decoded loadout", m and m.loadout and #m.loadout > 20)
check("decoded pvp talents", m and m.pvpTalents == "3508+5379+5386")
check("stat names kept", StinkieUIMatchInbox.statNames[5] == "Flag, Captures")
check("line size", #StinkieUIMatchInbox.records[1] < 700, #StinkieUIMatchInbox.records[1])
print("3v3 line bytes: " .. #StinkieUIMatchInbox.records[1])
-- a second match never double-saves
MOCK.Fire("PVP_MATCH_COMPLETE", 0, 312)
MOCK.Advance(2)
check("no double save", #StinkieUIMatchInbox.records == 1)

-- Solo Shuffle: rounds from the custom victory stat
MOCK.bracket, MOCK.victoryStat = "shuffle", 99
for _, s in ipairs(MOCK.scores) do s.stats = { { pvpStatID = 99, pvpStatValue = (s.name == "Stinkie") and 4 or 2, name = "Rounds Won" } } end
MOCK.Fire("PVP_MATCH_ACTIVE")
MOCK.Fire("PVP_MATCH_COMPLETE", 0, 300)
MOCK.Advance(1.1)
local sm = C.Decode(StinkieUIMatchInbox.records[2] or "")
check("shuffle saved", sm and sm.bracket == "shuffle" and sm.rounds == 4 and sm.result == "W", sm and (tostring(sm.bracket) .. tostring(sm.rounds)))
flushErrors("recorder shuffle")

-- synthetic history: 300 more matches through the codec
math.randomseed(7)
local maps = { "Nagrand Arena", "Blade's Edge Arena", "Dalaran Sewers", "Ruins of Lordaeron", "Mugambala" }
for i = 1, 300 do
	local mm = C.Decode(StinkieUIMatchInbox.records[1])
	mm.t = mm.t - i * 3600
	mm.map = maps[(i % #maps) + 1]
	local win = math.random() < 0.55
	mm.result = win and "W" or "L"
	mm.ratingAfter = mm.rating + (win and 12 or -12)
	mm.players[4].spec = (i % 3 == 0) and 63 or 64
	table.insert(StinkieUIMatchInbox.records, C.Encode(mm))
end

---------------------------------------------------------------------------
-- History addon (load on demand) + window
---------------------------------------------------------------------------
SlashCmdList.STINKIEMH("")
flushErrors("history open")
local H = StinkieUI_History
check("history loaded", H and H.Data)
local D = H.Data
check("inbox merged", #D.Archive().records == 302 and #StinkieUIMatchInbox.records == 0, #D.Archive().records)
check("summaries built", D.summaries and #D.summaries == 302)
local inlineBytes = 0
for i = 1, 300 do inlineBytes = inlineBytes + 0 end
print(string.format("archive: %d matches, %.1f KB (%.0f bytes/match incl. shared strings)", #D.Archive().records, D.SizeBytes() / 1024, D.SizeBytes() / #D.Archive().records))
local agg = D.Aggregate(D.summaries)
check("aggregate games", agg.games == 302)
check("wilson sane", agg.lo < agg.winRate and agg.winRate < agg.hi)
local lo, hi = D.Wilson(50, 100)
check("wilson 50/100", math.abs(lo - 0.404) < 0.01 and math.abs(hi - 0.596) < 0.01, lo .. " " .. hi)
local byMap = D.Group(D.summaries, "map")
check("group by map", #byMap == 5, #byMap)
local byComp = D.Group(D.summaries, "comp")
check("group by comp", #byComp >= 2)
local byMate = D.Group(D.summaries, "teammate")
check("group by teammate", byMate[1] and byMate[1].games >= 300)
local only3 = D.Filter(D.summaries, { bracket = "arena" })
check("filter arena", #only3 == 301, #only3)
local search = D.Filter(D.summaries, { search = "pinkie" })
check("search player", #search == 302)
local csv = D.CSV(only3, function(id) return tostring(id) end)
check("csv rows", select(2, csv:gsub("\n", "")) == 301)
for _, by in ipairs({ "map", "comp", "enemySpec", "allyComp", "teammate", "mySpec", "hero", "mmrBand", "length", "hour", "weekday", "bracket", "char", "season" }) do
	local ok, err = pcall(D.Group, D.summaries, by)
	check("group " .. by, ok, err)
end
-- window renders both tabs and a detail view
H.Toggle("stats")
flushErrors("stats tab")
H.Toggle("matches")
H.ShowDetail(D.summaries[1])
flushErrors("detail")
do
	local function names(list)
		local out = {}
		for i, pl in ipairs(list) do out[i] = pl.name end
		return table.concat(out, " ")
	end
	local list = {
		{ name = "Ann", dmg = 10, heal = 90, stats = "7:1" },
		{ name = "bob", dmg = 30, heal = 20, stats = "7:5" },
		{ name = "Cy", dmg = 30, heal = 70 },
	}
	H.SortDetail(list, 3, true)
	check("detail sorts by damage, ties in order", names(list) == "bob Cy Ann", names(list))
	H.SortDetail(list, 4, true)
	check("detail sorts by healing", names(list) == "Ann Cy bob", names(list))
	H.SortDetail(list, 4, false)
	check("detail sort reverses", names(list) == "bob Cy Ann", names(list))
	H.SortDetail(list, 1, false)
	check("detail sorts names A-Z", names(list) == "Ann bob Cy", names(list))
	local realParse = ns.MatchRecorder.Codec.ParseStats
	ns.MatchRecorder.Codec.ParseStats = function(s) return s == "7:5" and { [7] = "5" } or s == "7:1" and { [7] = "1" } or {} end
	H.SortDetail(list, "s7", true)
	check("detail sorts by a stat", names(list) == "bob Ann Cy", names(list))
	ns.MatchRecorder.Codec.ParseStats = realParse
	local head = H.DetailHeader(3)
	head:GetScript("OnClick")(head)
	check("clicking a heading sorts", head.text:GetText():find(" v", 1, true) ~= nil, head.text:GetText())
	head:GetScript("OnClick")(head)
	check("clicking it again reverses", head.text:GetText():find(" ^", 1, true) ~= nil, head.text:GetText())
	flushErrors("detail sort")
end
-- a new match while the window is loaded goes straight in
MOCK.bracket = "arena"
for _, s in ipairs(MOCK.scores) do s.stats = {} end
MOCK.Fire("PVP_MATCH_ACTIVE")
MOCK.Fire("PVP_MATCH_COMPLETE", 0, 312)
MOCK.Advance(1.1)
check("live receive", #D.Archive().records == 303 and #StinkieUIMatchInbox.records == 0)
flushErrors("live")
-- reopen after close releases summaries
StinkieUI_MatchHistory:Hide()
check("released on close", D.summaries == nil)
-- archive round trip: dict tokens resolve
local first = D.Get(1)
check("archive decode", first and first.players[2].name == "Pinkie-Area 52", first and first.players[2].name)

---------------------------------------------------------------------------
-- Party targets
---------------------------------------------------------------------------
MOCK.instanceType = "none"
ns.db.partyTargets.enabled = true
ns.PartyTargets:Init()
ns.PartyTargets:Refresh()
check("party target frames", #ns.PartyTargets.frames == 4)
do
	-- your own row needs a group; party members' rows don't change
	local PT, driver, watched = ns.PartyTargets, nil, nil
	local oldDriver, oldWatch = RegisterStateDriver, RegisterUnitWatch
	RegisterStateDriver = function(_, state, rule) driver = state .. " " .. rule end
	RegisterUnitWatch = function(f) watched = f end
	local own, member = { unit = "target" }, { unit = "party1target" }
	PT.Watch(own)
	check("own target row only in a group", driver == "visibility [group,@target,exists] show; hide" and watched == nil, driver)
	driver = nil
	PT.Watch(member)
	check("party member row follows its unit", watched == member and driver == nil)
	RegisterStateDriver, RegisterUnitWatch = oldDriver, oldWatch
end
ns.PartyTargets:SetTestMode(true)
check("party target preview", ns.PartyTargets.frames[2].Name._text == "Pinkie")
ns.PartyTargets:SetTestMode(false)
-- pet / totem plates: the game's own shrinking is switched off unless asked for
do
	local NP, c = ns.Nameplates, ns.db.nameplates
	local oldEnum, oldSet, oldGet = Enum.NamePlateSimplifiedType, SetCVarBitfield, C_CVar.GetCVar
	local wrote
	SetCVarBitfield = function(name, bit, on) wrote = { name, bit, on } end
	Enum.NamePlateSimplifiedType = { Minion = 1, MinusMob = 2 }
	C_CVar.GetCVar = function() return nil end
	check("a client without that game setting: nothing is written", NP.ApplySimplified(c) == false and wrote == nil)
	C_CVar.GetCVar = function() return "1" end
	check("off by default", ns.defaults.nameplates.shrinkMinions == false)
	NP.ApplySimplified(c)
	check("the game's shrinking of pet / totem plates is switched off", wrote and wrote[1] == "nameplateSimplifiedTypes" and wrote[2] == 1 and wrote[3] == false)
	c.shrinkMinions = true
	NP.ApplySimplified(c)
	check("asked for: switched on", wrote[3] == true)
	c.shrinkMinions = false
	Enum.NamePlateSimplifiedType, SetCVarBitfield, C_CVar.GetCVar = oldEnum, oldSet, oldGet
end
-- buffs on the target and focus frames
do
	local UF = ns.UF
	local f, a = UF.frames.target, ns.db.units.target.auras
	check("target frame has a buff row, on by default", f.Buffs ~= nil and ns.defaults.units.target.auras.buffs == true and f.Buffs:IsShown())
	check("player frame shows all buffs and debuffs by default", ns.defaults.units.player.auras.enabled == true
		and ns.defaults.units.player.auras.buffs == true and ns.defaults.units.player.auras.buffFilter == "all"
		and ns.defaults.units.player.auras.debuffs == true and ns.defaults.units.player.auras.debuffFilter == "all")
	check("raid frames show all buffs and debuffs by default", ns.defaults.raid.buffs == true and ns.defaults.raid.buffFilter == "all" and ns.defaults.raid.debuffs == "all")
	check("focus frame has one too", UF.frames.focus.Buffs ~= nil)
	check("everyone's buffs, without the defensives the small row shows",
		UF.BuffFilter({ buffFilter = "all", showSmall = true }) == "HELPFUL|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE")
	check("mine only: the buffs you cast", UF.BuffFilter({ buffFilter = "mine", showSmall = true }) == "HELPFUL|PLAYER|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE")
	check("small row off: defensives show with the buffs", UF.BuffFilter({ buffFilter = "mine", showSmall = false }) == "HELPFUL|PLAYER")
	local spot
	f.Buffs.SetPoint = function(_, p, rel, rp) spot = { p, rel, rp } end
	a.buffs, a.buffFilter = true, "mine"
	ns:Refresh()
	check("on: shown, above the frame while the other icons are below", f.Buffs:IsShown() and spot[1] == "BOTTOMLEFT" and spot[3] == "TOPLEFT")
	check("the choice reaches the row", f.Buffs.SUIFilter and f.Buffs.SUIFilter[1] == "HELPFUL|PLAYER|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE")
	a.position = "ABOVE"
	ns:Refresh()
	check("other icons above: buffs go below", spot[1] == "TOPLEFT" and spot[3] == "BOTTOMLEFT")
	-- your own side for the row, and X / Y
	check("auto side, unmoved, by default", ns.defaults.units.target.auras.buffPosition == "AUTO" and ns.defaults.units.target.auras.buffX == 0
		and ns.defaults.units.focus.auras.buffPosition == "AUTO" and ns.defaults.units.focus.auras.buffY == 0)
	check("auto follows the other icons; a choice wins", UF.BuffsBelow({ position = "ABOVE" }) and not UF.BuffsBelow({ position = "BELOW" })
		and not UF.BuffsBelow({ position = "ABOVE", buffPosition = "ABOVE" }) and UF.BuffsBelow({ position = "BELOW", buffPosition = "BELOW" }))
	f.Buffs.SetPoint = function(_, p, rel, rp, x, y) spot = { p, rel, rp, x, y } end
	a.buffPosition, a.buffX, a.buffY = "ABOVE", 12, 7
	ns:Refresh()
	local baseY = spot[5] - 7
	check("above by choice, moved by X and Y", spot[1] == "BOTTOMLEFT" and spot[3] == "TOPLEFT" and spot[4] == 12 and baseY >= 4, spot[5])
	a.position, a.buffPosition = "BELOW", "BELOW"
	ns:Refresh()
	check("below by choice, even with the other icons below", spot[1] == "TOPLEFT" and spot[3] == "BOTTOMLEFT" and spot[4] == 12 and spot[5] == -4 + 7, spot[5])
	a.position, a.buffPosition, a.buffX, a.buffY = "ABOVE", "AUTO", 0, 0
	ns:Refresh()
	check("back to auto: where it was", spot[1] == "TOPLEFT" and spot[4] == 0 and spot[5] == -4)
	a.enabled = false
	ns:Refresh()
	check("the master switch hides them", not f.Buffs:IsShown())
	a.enabled, a.buffs, a.buffFilter, a.position = true, false, "all", "BELOW"
	f.Buffs.SetPoint = nil
	ns:Refresh()
	check("off again: hidden", not f.Buffs:IsShown())
end
-- the outline on your target, party and raid frames: thickness is an option
do
	local f, c = ns.Party.frames[1], ns.db.party
	check("party / raid target outline: 1 pixel by default", ns.defaults.party.targetThickness == 1 and ns.defaults.raid.targetThickness == 1)
	ns:Refresh()
	local e = f.Highlight.edges
	check("party: 1 pixel on every side", e[1]:GetHeight() == 1 and e[2]:GetHeight() == 1 and e[3]:GetWidth() == 1 and e[4]:GetWidth() == 1)
	c.targetThickness = 4
	ns:Refresh()
	check("party: thicker when asked", e[1]:GetHeight() == 4 and e[2]:GetHeight() == 4 and e[3]:GetWidth() == 4 and e[4]:GetWidth() == 4)
	c.targetThickness = 1
	ns:Refresh()
	local r = ns.db.raid
	check("raid: 1 pixel", ns.Raid.HighlightThickness(0.5) == 0.5)
	r.targetThickness = 3
	check("raid: thicker when asked", ns.Raid.HighlightThickness(0.5) == 1.5)
	r.targetThickness = nil
	check("raid: a profile without the setting still gets a line", ns.Raid.HighlightThickness(1) == 1)
	r.targetThickness = 1
end
-- a reload the game refuses: say so, the settings are saved
do
	local said, reloads = {}, 0
	local oldPrint, oldReload = ns.Print, ReloadUI
	ns.Print = function(_, m) said[#said + 1] = m end
	ReloadUI = function() reloads = reloads + 1 end
	ns.Reload()
	check("Stinkie UI's reload asks the game", reloads == 1)
	if ns.dialog then ns.dialog:Hide() end
	MOCK.Fire("ADDON_ACTION_BLOCKED", "OtherAddon", "Reload()")
	MOCK.Fire("ADDON_ACTION_BLOCKED", "StinkieUI", "CastSpellByName()")
	check("another addon's, or another blocked call: nothing happens", #said == 0 and not (ns.dialog and ns.dialog:IsShown()))
	MOCK.Fire("ADDON_ACTION_BLOCKED", "StinkieUI", "Reload()")
	check("refused: a box with a Reload button", ns.dialog:IsShown() and ns.dialog.info == ns.Dialogs.RELOAD_BLOCKED and #said == 0)
	ns.dialog.yes:GetScript("OnClick")(ns.dialog.yes)
	check("its button only reloads", reloads == 2 and not ns.dialog:IsShown())
	MOCK.Fire("ADDON_ACTION_BLOCKED", "StinkieUI", "Reload()")
	check("refused again: told to type /reload, no second box", #said == 1 and said[1]:find("/reload", 1, true) ~= nil and not ns.dialog:IsShown())
	MOCK.Fire("ADDON_ACTION_BLOCKED", "StinkieUI", "Reload()")
	check("a later refusal offers the box again", ns.dialog:IsShown())
	ns.dialog:Hide()
	ns.Print, ReloadUI = oldPrint, oldReload
end
-- debuffs on the raid frames: where the row starts, and a size for the ones you can dispel
do
	local R, c = ns.Raid, ns.db.raid
	check("raid: debuffs unmoved, one size by default", c.debuffX == 0 and c.debuffY == 0 and c.dispelSize == 0)
	local x, y = R.DebuffOffset({})
	check("raid: the row starts in the health bar's corner", x == 2 and y == 2)
	x, y = R.DebuffOffset({ debuffX = 30, debuffY = -12 })
	check("raid: moved by X and Y", x == 32 and y == -10)
	check("raid: dispellable debuffs are the debuff size unless set", R.DispelSize({ debuffSize = 16 }) == 16
		and R.DispelSize({ debuffSize = 16, dispelSize = 0 }) == 16 and R.DispelSize({ debuffSize = 16, dispelSize = 30 }) == 30)
end
-- dispellable debuffs on the party frames: X / Y offsets
do
	local P, f, c = ns.Party, ns.Party.frames[1], ns.db.party
	check("no offset by default", c.dispelX == 0 and c.dispelY == 0)
	check("size: 60% of the frame height unless set", c.dispelSize == 0 and P.DispelSize({ height = 50 }) == 30
		and P.DispelSize({ height = 50, dispelSize = 0 }) == 30 and P.DispelSize({ height = 50, dispelSize = 44 }) == 44)
	check("the row under the frame is as tall as the icons", P.RowBelow({ height = 50, dispelIcons = true, dispelPosition = "BELOW", dispelSize = 44 }) == 44
		and P.RowBelow({ height = 50, dispelIcons = true, dispelPosition = "SIDE", dispelSize = 44 }) == 0)
	local function pt(cfg, other, off, k, step) return table.concat({ P.DispelPoint(cfg, other, off, k, step) }, " ") end
	check("below: the usual spot under the frame", pt({ dispelPosition = "BELOW" }, "LEFT", 10) == "TOPLEFT BOTTOMLEFT 0 -3")
	check("below: moved up onto the health bar", pt({ dispelPosition = "BELOW", dispelX = 4, dispelY = 30 }, "LEFT", 10) == "TOPLEFT BOTTOMLEFT 4 27")
	check("after CC on the left: the usual spot", pt({ dispelPosition = "SIDE" }, "LEFT", 10) == "TOPRIGHT TOPLEFT -10 0")
	check("after CC on the left: moved", pt({ dispelPosition = "SIDE", dispelX = 40, dispelY = -5 }, "LEFT", 10) == "TOPRIGHT TOPLEFT 30 -5")
	check("after CC on the right: moved", pt({ dispelPosition = "SIDE", dispelX = -40, dispelY = 5 }, "RIGHT", 10) == "TOPLEFT TOPRIGHT -30 5")
	check("health bar: its bottom left corner, moved by the offsets", pt({ dispelPosition = "HEALTH" }, "LEFT", 10) == "BOTTOMLEFT BOTTOMLEFT 0 0"
		and pt({ dispelPosition = "HEALTH", dispelX = 3, dispelY = 2 }, "RIGHT", 10, 2, 14) == "BOTTOMLEFT BOTTOMLEFT 17 2")
	do
		local fake = { Health = {}, Castbar = {} }
		check("health bar: placed against the health bar", P.DispelRelative(fake, { dispelPosition = "HEALTH", castbar = { enabled = true } }) == fake.Health)
		check("below: against the castbar when there is one", P.DispelRelative(fake, { dispelPosition = "BELOW", castbar = { enabled = true } }) == fake.Castbar
			and P.DispelRelative(fake, { dispelPosition = "BELOW", castbar = { enabled = false } }) == fake)
		check("after CC: against the frame", P.DispelRelative(fake, { dispelPosition = "SIDE", castbar = { enabled = true } }) == fake)
		check("health bar: no row is kept under the frame", P.RowBelow({ height = 50, dispelIcons = true, dispelPosition = "HEALTH" }) == 0)
	end
	check("the second stand-in sits one step along", pt({ dispelPosition = "BELOW", dispelX = 4 }, "LEFT", 10, 2, 14) == "TOPLEFT BOTTOMLEFT 18 -3"
		and pt({ dispelPosition = "SIDE" }, "LEFT", 10, 2, 14) == "TOPRIGHT TOPLEFT -24 0")
	if f.DispelIcons then
		local spot
		f.DispelIcons.SetPoint = function(_, p, rel, rp, x, y) spot = { p, rp, x, y } end
		c.dispelX, c.dispelY = 6, 20
		ns:Refresh()
		check("the offsets reach the icons on the frame", spot ~= nil and spot[3] == (c.dispelPosition == "SIDE" and spot[3] or 6) and (c.dispelPosition == "SIDE" or spot[4] == 17), spot and spot[4])
		c.dispelX, c.dispelY = 0, 0
		f.DispelIcons.SetPoint = nil
		ns:Refresh()
	end
end
-- a shield on tanks, party frames
do
	local f, c = ns.Party.frames[1], ns.db.party
	local oldRole = UnitGroupRolesAssigned
	local role = "TANK"
	UnitGroupRolesAssigned = function() return role end
	check("tank shield: off by default, with Stinkie UI's tank art", c.tankIcon == false and f.TankIcon ~= nil and f.TankIcon._tex == ns.MEDIA.roleTank)
	ns:Refresh(); f.PostUpdate(f)
	check("off: no shield on a tank", not f.TankIcon:IsShown())
	c.tankIcon, c.tankSize = true, 20
	ns:Refresh(); f.PostUpdate(f)
	check("on: a tank gets the shield, at the chosen size, and no healer cross", f.TankIcon:IsShown() and f.TankIcon:GetWidth() == 20 and not f.RoleIcon:IsShown())
	role = "HEALER"
	ns:Refresh(); f.PostUpdate(f)
	check("a healer keeps the cross and gets no shield", f.RoleIcon:IsShown() and not f.TankIcon:IsShown())
	role = "DAMAGER"
	ns:Refresh(); f.PostUpdate(f)
	check("a damage dealer gets neither", not f.RoleIcon:IsShown() and not f.TankIcon:IsShown())
	c.tankIcon, c.tankSize = false, 14
	-- a summon or a resurrection on its way
	do
		local P = ns.Party
		local summon, status, res = false, 1, false
		local oldSummon, oldEnum, oldRes, oldExists = rawget(_G, "C_IncomingSummon"), Enum.SummonStatus, UnitHasIncomingResurrection, UnitExists
		rawset(_G, "C_IncomingSummon", { HasIncomingSummon = function() return summon end, IncomingSummonStatus = function() return status end })
		Enum.SummonStatus = { None = 0, Pending = 1, Accepted = 2, Declined = 3 }
		UnitHasIncomingResurrection = function() return res end
		UnitExists = function() return true end
		local atlas
		local oldAtlas = f.StatusIcon.SetAtlas
		f.StatusIcon.SetAtlas = function(_, a) atlas = a end
		check("summon and resurrection icons: on by default", c.statusIcons == true and c.statusIconSize == 24 and f.StatusIcon ~= nil)
		check("nothing on its way: no icon", P.StatusState("party1") == nil)
		f.PostUpdate(f)
		check("and none on the frame", not f.StatusIcon:IsShown())
		res = true
		MOCK.Fire("INCOMING_RESURRECT_CHANGED", "party1")
		check("a resurrection on its way shows", P.StatusState("party1") == "resurrect" and f.StatusIcon:IsShown() and atlas == "RaidFrame-Icon-Rez", atlas)
		summon = true
		MOCK.Fire("INCOMING_SUMMON_CHANGED", "party1")
		check("a pending summon comes first", P.StatusState("party1") == "summonPending" and atlas == "RaidFrame-Icon-SummonPending")
		status = 2
		check("accepted", P.StatusState("party1") == "summonAccepted")
		status = 3
		check("declined", P.StatusState("party1") == "summonDeclined")
		c.statusIcons = false
		f.PostUpdate(f)
		check("off: no icon", not f.StatusIcon:IsShown())
		c.statusIcons, c.statusIconSize = true, 40
		ns:Refresh(); f.PostUpdate(f)
		check("on again, at the chosen size", f.StatusIcon:IsShown() and f.StatusIcon:GetWidth() == 40)
		summon, res = false, false
		MOCK.Fire("INCOMING_SUMMON_CHANGED", "party1")
		check("gone when it's over", not f.StatusIcon:IsShown())
		c.statusIconSize = 24
		f.StatusIcon.SetAtlas = oldAtlas
		rawset(_G, "C_IncomingSummon", oldSummon)
		Enum.SummonStatus = oldEnum
		UnitHasIncomingResurrection, UnitExists = oldRes, oldExists
		ns:Refresh()
	end
	-- the raid icon: where it goes and how big
	do
		local P = ns.Party
		local function pt(t) local a, x, y = P.MarkerPoint(t); return a .. " " .. x .. " " .. y end
		check("raid icon: top edge, unmoved, by default", c.markerAnchor == "TOP" and c.markerX == 0 and c.markerY == 0 and pt(c) == "TOP 0 0")
		check("each spot, moved by X and Y", pt({ markerAnchor = "LEFT", markerX = -12, markerY = 4 }) == "LEFT -12 4"
			and pt({ markerAnchor = "CENTER" }) == "CENTER 0 0" and pt({ markerAnchor = "BOTTOM", markerY = -5 }) == "BOTTOM 0 -5"
			and pt({ markerAnchor = "RIGHT", markerX = 8 }) == "RIGHT 8 0")
		check("an unknown spot is the top edge", pt({ markerAnchor = "NOPE", markerX = 3 }) == "TOP 3 0")
		local was = { c.marker, c.markerSize, c.markerAnchor, c.markerX, c.markerY }
		c.marker, c.markerSize, c.markerAnchor, c.markerX, c.markerY = true, 30, "RIGHT", 10, -2
		local p, rel, rp, x, y
		local oldSet = f.Marker.SetPoint
		f.Marker.SetPoint = function(_, a1, a2, a3, a4, a5) p, rel, rp, x, y = a1, a2, a3, a4, a5 end
		ns.modules.Party:Refresh()
		f.Marker.SetPoint = oldSet
		check("on the frame: its centre on the chosen edge, moved, at the chosen size", p == "CENTER" and rel == f and rp == "RIGHT" and x == 10 and y == -2
			and f.Marker:GetWidth() == 30, tostring(rp))
		c.marker, c.markerSize, c.markerAnchor, c.markerX, c.markerY = was[1], was[2], was[3], was[4], was[5]
		ns.modules.Party:Refresh()
	end
	UnitGroupRolesAssigned = oldRole
	ns:Refresh(); f.PostUpdate(f)
end
-- buffs on the party frames
do
	local P, c = ns.Party, ns.db.party
	local f = P.frames[1]
	check("party frames have a buff row, on by default", f.BuffIcons ~= nil and ns.defaults.party.buffs == true and ns.defaults.party.buffFilter == "all")
	check("no row under the frame for buffs kept on the frame", P.RowBelow({ height = 30, dispelIcons = false, buffs = true, buffPosition = "ON", buffSize = 16 }) == 0)
	check("buffs below make a row as tall as they are", P.RowBelow({ height = 30, dispelIcons = false, buffs = true, buffPosition = "BELOW", buffSize = 16 }) == 16)
	check("the row fits the taller of buffs and debuffs", P.RowBelow({ height = 40, dispelIcons = true, dispelPosition = "BELOW", buffs = true, buffPosition = "BELOW", buffSize = 16 }) == 24)
	check("big defensives aren't repeated among the buffs", P.BUFF_FILTERS.mine:find("!BIG_DEFENSIVE", 1, true) and P.BUFF_FILTERS.mine:find("PLAYER", 1, true)
		and not P.BUFF_FILTERS.all:find("PLAYER", 1, true))
	c.buffs = true
	P:SetTestMode(true)
	local icons = f.SUIPreview
	check("test mode shows stand-in buffs", icons and icons.buff1:IsShown() and icons.buff2:IsShown() and not icons.buff3:IsShown())
	c.buffs = false
	ns:Refresh(); MOCK.Advance(0.2)
	check("and none with buffs off", not icons.buff1:IsShown())
	P:SetTestMode(false)
	flushErrors("party buffs")
end

-- test mode for a team of three: you and two others
do
	local P, PT = ns.Party, ns.PartyTargets
	local shown = function(list) local n = 0; for _, f in ipairs(list) do if f:IsShown() then n = n + 1 end end; return n end
	local old = ns.db.party.showPlayer
	ns.db.party.showPlayer = false
	P:SetTestMode(true, "three")
	check("team of three, without me: the two teammates", shown(P.frames) == 2 and P.frames[1].Name._text == "Pinkie", shown(P.frames))
	check("...and two party targets", shown(PT.frames) == 2, shown(PT.frames))
	ns.db.party.showPlayer = true
	check("with me counted it's three", P.PreviewCount() == 3)
	P.FillPreview(P.frames[1], 1)
	check("...and I come first", P.frames[1].Name._text == "Stinkie")
	ns.db.party.showPlayer = old
	P:SetTestMode(true)
	check("the usual test mode still fills the party", shown(P.frames) == #P.frames and shown(PT.frames) == #PT.frames)
	P:SetTestMode(false)
	flushErrors("party team of three")
end
-- hidden in raid groups by default: the game's own visibility rule, so it also works in combat
do
	local PT, c = ns.PartyTargets, ns.db.partyTargets
	local oldReg, oldUnreg, oldType = RegisterStateDriver, UnregisterStateDriver, MOCK.instanceType
	local rule, cleared
	RegisterStateDriver = function(f, what, text) if f == PT.holder and what == "visibility" then rule = text end end
	UnregisterStateDriver = function(f) if f == PT.holder then cleared = true end end
	check("party targets hide in raids by default", ns.defaults.partyTargets.hideInRaid == true and c.hideInRaid == true)
	MOCK.instanceType = "none"
	PT:UpdateVisibility()
	check("in a raid group they hide", rule == "[group:raid] hide; show" and cleared, tostring(rule))
	rule = nil
	MOCK.instanceType = "arena"
	c.hideInPvP = false
	PT:UpdateVisibility()
	check("Solo Shuffle is a raid group: not there", rule == nil and PT.holder:IsShown())
	MOCK.instanceType = "none"
	c.hideInRaid = false
	PT:UpdateVisibility()
	check("option off: always shown", rule == nil and PT.holder:IsShown())
	c.hideInRaid = true
	PT:SetTestMode(true)
	PT:UpdateVisibility()
	check("test mode shows them anyway", rule == nil and PT.holder:IsShown())
	PT:SetTestMode(false)
	c.hideInPvP = ns.defaults.partyTargets.hideInPvP
	RegisterStateDriver, UnregisterStateDriver, MOCK.instanceType = oldReg, oldUnreg, oldType
	PT:UpdateVisibility()
end
flushErrors("partytargets")

-- Boss frames
do
	local BF = ns.BossFrames
	check("boss frames: five", BF.active and #BF.frames == 5 and BF.frames[5].unit == "boss5")
	BF:SetTestMode(true)
	check("boss test mode fills them", BF.frames[1].Name._text == "Test Boss 1" and BF.frames[3]:IsShown())
	check("boss target outline on the first stand-in", BF.frames[1].Highlight:GetAlpha() == 1 and BF.frames[2].Highlight:GetAlpha() == 0)
	ns.db.bossFrames.growth = "UP"
	ns.db.bossFrames.castbar.enabled = false
	ns:Refresh()
	check("castbar off: no unit", BF.frames[1].Castbar.unit == nil)
	ns.db.bossFrames.castbar.enabled = true
	ns.db.bossFrames.growth = "DOWN"
	ns:Refresh()
	check("castbar back on", BF.frames[1].Castbar.unit == "boss1")
	BF:SetTestMode(false)
	MOCK.Fire("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
	MOCK.Fire("PLAYER_TARGET_CHANGED")
	flushErrors("boss frames")
end

---------------------------------------------------------------------------
-- Options: open every page
---------------------------------------------------------------------------
ns:ToggleOptions()
flushErrors("options open")
local navButtons = {}
for _, o in ipairs(MOCK.frames) do
	if o._kind == "Button" and o.text and o._scripts.OnClick and o._parent and o._parent._w == 150 then navButtons[#navButtons + 1] = o end
end
check("nav buttons", #navButtons >= 20, #navButtons)
local labels = {}
for _, b in ipairs(navButtons) do
	labels[#labels + 1] = b.text._text
	b:Click()
	flushErrors("page " .. tostring(b.text._text))
	-- open groups' children
end
for _, b in ipairs(navButtons) do b:Click(); flushErrors("page2 " .. tostring(b.text._text)) end
print("nav: " .. table.concat(labels, " | "))
-- test buttons and refresh
ns.FlagCap:SetTestMode(true); ns.BGTimers:SetTestMode(true)
ns:Refresh(); MOCK.Advance(0.2)
ns.FlagCap:SetTestMode(false); ns.BGTimers:SetTestMode(false)
ns:SetLocked(false); ns:SetLocked(true)
flushErrors("test modes")

---------------------------------------------------------------------------
-- Queue Time & MMR
---------------------------------------------------------------------------
local Q = ns.QueueInfo
check("queue bracket blitz", Q.Bracket("RATEDSOLORBG", 0, true, "Battleground Blitz") == "blitz")
check("queue bracket 3v3", Q.Bracket("ARENA", 3, true, "Arena") == "3v3")
check("queue bracket shuffle", Q.Bracket("ARENA", 0, true, "Solo Shuffle") == "shuffle")
check("queue bracket rbg", Q.Bracket("BATTLEGROUND", 10, true, "Rated Battleground") == "rbg")
StinkieUIDB.lastMMR["Stinkie-Tichondrius"].blitz = { mmr = 2773, rating = 2677, t = 1 }
MOCK.queues = { { status = "queued", name = "Battleground Blitz", size = 0, rated = true, qt = "RATEDSOLORBG", waited = 192000, est = 160000 } }
MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
check("queue holder shown", ns.QueueInfo.holder:IsShown())
local qtext = {}
for _, o in ipairs(MOCK.frames) do if o._kind == "FontString" and o._parent and o._parent._parent == ns.QueueInfo.holder then qtext[#qtext + 1] = o._text end end
local joined = table.concat(qtext, " | ")
check("queue text", joined:find("Blitz") and joined:find("3:12") and joined:find("est 2:40") and joined:find("MMR 2773"), joined)
MOCK.queues = {}
MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
check("queue holder hidden", not ns.QueueInfo.holder:IsShown())
-- recorder remembers MMR
check("recorder MMR cache", StinkieUIDB.lastMMR["Stinkie-Tichondrius"]["3v3"] and StinkieUIDB.lastMMR["Stinkie-Tichondrius"]["3v3"].mmr == 1912)
flushErrors("queue")

-- 0.32: queue spec icon, header, MMR unknown, hide in PvP, idle-only queue time
ns.db.queueInfo.header = true -- (Stinkie's preset has it off)
C_PvP.GetAssignedSpecForBattlefieldQueue = function(i) return MOCK.queues[i] and MOCK.queues[i].spec or 0 end
MOCK.queues = { { status = "queued", name = "Solo Shuffle", size = 0, rated = true, qt = "ARENA", waited = 2000, est = 60000, spec = 265 } }
MOCK.instanceType = "none"
MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
qtext = {}
for _, o in ipairs(MOCK.frames) do if o._kind == "FontString" and o._parent and o._parent._parent == ns.QueueInfo.holder and o._parent:IsShown() then qtext[#qtext + 1] = o._text end end
joined = table.concat(qtext, " | ")
check("column names on top", joined:find("Queue | In queue | Estimate | MMR", 1, true), joined)
check("under the names the values drop their labels", joined:find("| 1:00 |", 1, true) and not joined:find("est ", 1, true) and not joined:find("MMR unknown", 1, true), joined)
check("MMR unknown for spec with no games", joined:find("unknown"), joined)
check("the names line up with the columns", ns.QueueInfo.header.cells[1]._w == ns.QueueInfo.holder._w / 4 - 6 or ns.QueueInfo.header.cells[1]:GetWidth() > 10)
ns.db.queueInfo.header = false
ns.QueueInfo:Refresh()
qtext = {}
for _, o in ipairs(MOCK.frames) do if o._kind == "FontString" and o._parent and o._parent._parent == ns.QueueInfo.holder and o._parent:IsShown() then qtext[#qtext + 1] = o._text end end
joined = table.concat(qtext, " | ")
check("names off: values keep their labels", joined:find("est 1:00", 1, true) and joined:find("MMR unknown", 1, true) and not joined:find("In queue", 1, true), joined)
ns.db.queueInfo.header = true
ns.QueueInfo:Refresh()
local track = StinkieUIDB.queueTrack["Stinkie-Tichondrius"]
check("queue tracked", track.live.shuffle and track.live.shuffle.since ~= nil)
MOCK.time = MOCK.time + 100
-- walk into another match: the shuffle queue stops counting
MOCK.instanceType = "pvp"
MOCK.Fire("PLAYER_ENTERING_WORLD")
check("queue hidden in pvp", not ns.QueueInfo.holder:IsShown())
check("idle 100 while in match", track.live.shuffle.idle == 100 and track.live.shuffle.since == nil, tostring(track.live.shuffle.idle))
MOCK.time = MOCK.time + 900
MOCK.instanceType = "none"
MOCK.Fire("PLAYER_ENTERING_WORLD")
check("queue shown again outside", ns.QueueInfo.holder:IsShown())
MOCK.time = MOCK.time + 50
MOCK.queues[1].status = "confirm"
MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
check("pop saved idle-only", track.popped.shuffle and track.popped.shuffle.secs == 150, track.popped.shuffle and track.popped.shuffle.secs)
check("take queue", ns.QueueInfo.TakeQueue("shuffle") == 150)
check("take queue once", ns.QueueInfo.TakeQueue("shuffle") == nil)
MOCK.queues = {}
MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
check("left queue cleared", next(track.live) == nil)
do
	-- queue pop volume: off by default, once per pop, and the old volume always comes back
	local oldCV, master = C_CVar, "0.3"
	local sets = 0
	C_CVar = { GetCVar = function() return master end, SetCVar = function(_, v) master = v; sets = sets + 1 end }
	local qi = ns.db.queueInfo
	local pop = { status = "confirm", name = "Battleground Blitz", size = 0, rated = true, qt = "RATEDSOLORBG" }
	check("pop volume is off by default", qi.popSound == false)
	MOCK.queues = { pop }
	MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
	check("off leaves the volume alone", sets == 0 and master == "0.3", master)
	MOCK.queues = {}
	MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
	qi.popSound, qi.popVolume = true, 0.8
	MOCK.queues = { pop }
	MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
	check("pop sets the chosen volume", tonumber(master) == 0.8, master)
	MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
	check("once per pop", sets == 1, sets)
	check("old volume is kept for a reload", StinkieUIDB.popVolumeWas == "0.3", tostring(StinkieUIDB.popVolumeWas))
	MOCK.queues = {}
	MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
	MOCK.queues = { pop }
	MOCK.Advance(1)
	MOCK.Fire("UPDATE_BATTLEFIELD_STATUS") -- a second pop while the first plays
	check("a second pop keeps the first old volume", StinkieUIDB.popVolumeWas == "0.3")
	MOCK.Advance(2.2)
	check("the first timer doesn't cut the second short", tonumber(master) == 0.8, master)
	MOCK.Advance(1)
	check("volume goes back", master == "0.3" and StinkieUIDB.popVolumeWas == nil, master)
	StinkieUIDB.popVolumeWas = "0.5"
	Q.RestoreVolume()
	check("a reload mid sound restores it", master == "0.5" and StinkieUIDB.popVolumeWas == nil, master)
	C_CVar.GetCVar = function() return nil end
	master = "0.3"
	Q.PopVolume()
	check("no readable volume, nothing changes", master == "0.3" and StinkieUIDB.popVolumeWas == nil, master)
	C_CVar = oldCV
	qi.popSound, qi.popVolume = false, 1
	-- queue names
	check("an epic battleground queue is Epic BG", Q.Bracket("BATTLEGROUND", 0, false, "Random Epic Battleground") == "epic"
		and Q.Bracket("BATTLEGROUND", 0, false, "Alterac Valley") == "epic")
	check("a brawl queue is Brawl, by type or by name", Q.Bracket("BRAWL", 0, false, "Southshore vs. Tarren Mill") == "brawl"
		and Q.Bracket("BATTLEGROUND", 0, false, "Brawl: Packed House") == "brawl")
	check("other battlegrounds are unchanged", Q.Bracket("BATTLEGROUND", 0, false, "Random Battleground") == "bg"
		and Q.Bracket("BATTLEGROUND", 0, true, "Rated Battleground") == "rbg" and Q.Bracket("RATEDSOLORBG", 0, true, "Battleground Blitz") == "blitz")
	MOCK.queues = { { status = "queued", name = "Random Epic Battleground", size = 0, rated = false, qt = "BATTLEGROUND" },
		{ status = "queued", name = "Brawl: Packed House", size = 0, rated = false, qt = "BRAWL" } }
	local read = Q.Read()
	check("the Queue column says Epic BG and Brawl", #read == 2 and read[1].label == "Epic BG" and read[2].label == "Brawl", read[1] and read[1].label)
	MOCK.queues = {}
	-- the game's queue eye
	do
		local eye = MOCK.NewObj("Button", "QueueStatusButton", UIParent)
		local ignore, hookedFn
		eye.SetIgnoreParentAlpha = function(_, v) ignore = v end
		eye.UpdatePosition = function() end
		local pt
		eye.SetPoint = function(_, p, rel) pt = { p, rel } end
		eye.ClearAllPoints = function() pt = nil end
		local oldHook = hooksecurefunc
		hooksecurefunc = function(t, name, fn) if t == eye and name == "UpdatePosition" then hookedFn = fn end end
		check("queue eye: shown by default, left where the game puts it", qi.eyeShow == "always" and qi.eyeMove == false)
		Q.eyeHooked = nil
		Q.HookEye()
		Q:Refresh()
		hooksecurefunc = oldHook
		check("shown: it no longer fades with the menu icons", ignore == true and eye:GetAlpha() == 1 and pt == nil)
		qi.eyeShow = "menu"
		Q:Refresh()
		check("with the menu: the game's way", ignore == false and eye:GetAlpha() == 1)
		qi.eyeShow = "hidden"
		Q:Refresh()
		check("hidden", eye:GetAlpha() == 0)
		qi.eyeShow = "always"
		Q:Refresh()
		check("and back", eye:GetAlpha() == 1 and ignore == true)
		qi.eyeMove, qi.eyeScale = true, 1.5
		Q:Refresh()
		check("my own spot: on Stinkie UI's holder, at my size", pt and pt[1] == "CENTER" and pt[2] == Q.eyeHolder and eye:GetScale() == 1.5 and ns.movers.queueEye ~= nil)
		eye:ClearAllPoints()
		eye:SetScale(1)
		check("the game placing it again is watched", type(hookedFn) == "function")
		hookedFn()
		check("and it goes back to my spot", pt and pt[1] == "CENTER" and pt[2] == Q.eyeHolder and eye:GetScale() == 1.5)
		qi.enabled = false
		Q:Refresh()
		check("Queue Time & MMR off: the eye is the game's again", ignore == false)
		qi.enabled, qi.eyeMove, qi.eyeScale = true, false, 1
		rawset(_G, "QueueStatusButton", nil)
	end
	-- a sound of your own in place of the game's
	do
		local played, muted = {}, {}
		local oldPlay, oldMute, oldUnmute, oldKit = PlaySound, rawget(_G, "MuteSoundFile"), rawget(_G, "UnmuteSoundFile"), rawget(_G, "SOUNDKIT")
		PlaySound = function(kit, channel) played[#played + 1] = { kit, channel } end
		rawset(_G, "MuteSoundFile", function(id) muted[id] = true end)
		rawset(_G, "UnmuteSoundFile", function(id) muted[id] = nil end)
		rawset(_G, "SOUNDKIT", { PVP_THROUGH_QUEUE = 8459, READY_CHECK = 8960 })
		check("the game's own pop sound by default", qi.popSoundName == "default" and Q.CustomPop() == nil)
		Q:Refresh()
		MOCK.queues = { pop }
		MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
		check("default: nothing muted, nothing played by Stinkie UI", muted[568011] == nil and #played == 0)
		Q.TestPopSound()
		check("Play it plays the game's sound", #played == 1 and played[1][1] == 8459)
		MOCK.queues = {}
		MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
		played = {}
		qi.popSoundName = "readyCheck"
		Q:Refresh()
		check("another sound: the game's file is muted", muted[568011] == true)
		MOCK.queues = { pop }
		MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
		check("and the chosen sound plays on the pop", #played == 1 and played[1][1] == 8960 and played[1][2] == "Master")
		MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
		check("once per pop", #played == 1)
		Q.TestPopSound()
		check("Play it plays the chosen sound", #played == 2 and played[2][1] == 8960)
		qi.popSoundName = "default"
		Q:Refresh()
		check("back to the game's own: unmuted", muted[568011] == nil)
		MOCK.queues = {}
		MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
		PlaySound = oldPlay
		rawset(_G, "MuteSoundFile", oldMute)
		rawset(_G, "UnmuteSoundFile", oldUnmute)
		rawset(_G, "SOUNDKIT", oldKit)
	end
	MOCK.queues = {}
	MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
end
ns.db.queueInfo.hideInPvP = true
flushErrors("queue 0.32")

---------------------------------------------------------------------------
-- Rated Tracker import (synthetic)
---------------------------------------------------------------------------
local Imp = StinkieUI_History.Import
local function rtMatch(ts, extra)
	local m = { _bracketID = 1, _ownerCharKey = "Stinkie-Ner'zhul", timestamp = ts, mapName = "Nagrand Arena", map = 1505, duration = 200,
		preMatchRating = 2300, postMatchRating = 2310, mmrPre = 2350, mmrPost = 2360, won = true, season = 42, playerClass = "WARLOCK", playerSpec = "Destruction",
		players = { { name = "Stinkie", classToken = "WARLOCK", spec = "Destruction", faction = 1, damage = 100, healing = 5, kills = 1, deaths = 0, rating = 2300, ratingChange = 10 },
			{ name = "Pinkie", classToken = "PRIEST", spec = "Holy", faction = 1, damage = 1, healing = 9 },
			{ name = "Foe-Area 52", classToken = "MAGE", spec = "Frost", faction = 0, damage = 50, healing = 1, bgStats = { ["Flag Captures"] = 2 } } } }
	for k, v in pairs(extra or {}) do m[k] = v end
	return m
end
RatedTrackerDB = { profiles = { Default = { matches = { US = { ["Stinkie-Ner'zhul"] = {
	lastMatch = rtMatch(5000),
	["1"] = { rtMatch(5000), rtMatch(5100, { duration = 90, mapName = "Dalaran Sewers" }), rtMatch(5300, { finalScores = { "Round: 2/6" } }) },
	["6"] = { Demonology = { rtMatch(6000, { _bracketID = 6, roundsWon = 4, shuffleRounds = { { won = true, duration = 100, allies = { { name = "Stinkie-Ner'zhul", isSelf = true }, { name = "Pinkie" } }, firstDeath = { name = "Foe-Area52" } } } }) } },
	["9"] = { rtMatch(7000, { _bracketID = 9 }) },
} } } } } }
-- Rated Tracker's "unknown" saved as 4294967295 (crashed the 0.27 import)
RatedTrackerDB.profiles.Default.matches.US["Stinkie-Ner'zhul"]["1"][2].players[3].honorableKills = 4294967295
RatedTrackerDB.profiles.Default.matches.US["Stinkie-Ner'zhul"]["1"][2].players[2].damage = 3000000000
check("codec big numbers", ns.MatchRecorder.Codec.Encode({ t = 1, players = { { dmg = 3000000000, hk = 4294967295 } } }):find("3000000000"))
local before = #StinkieUI_History.Data.Archive().records
ns.MatchRecorder.Import()
for _ = 1, 20 do MOCK.Advance(0.02) end
local after = #StinkieUI_History.Data.Archive().records
check("import added 4", after - before == 4, after - before)
local big
for i = before + 1, after do local m = StinkieUI_History.Data.Get(i); for _, p in ipairs(m.players) do if p.dmg == 3000000000 then big = p end end end
check("import keeps huge damage", big ~= nil)
local found3v3, foundRound, foundShuffle
for i = before + 1, after do
	local m = StinkieUI_History.Data.Get(i)
	if m.bracket == "3v3" and m.map == "Nagrand Arena" then found3v3 = m end
	if m.bracket == "shuffle-round" then foundRound = m end
	if m.bracket == "shuffle" then foundShuffle = m end
end
check("imported 3v3 fields", found3v3 and found3v3.char == "Stinkie-Ner'zhul" and found3v3.ratingAfter == 2310 and found3v3.mmrAfter == 2360 and found3v3.result == "W" and found3v3.src == "RT")
check("imported names", found3v3 and found3v3.players[1].name == "Stinkie-Ner'zhul" and found3v3.players[3].name == "Foe-Area52")
check("imported stat", found3v3 and found3v3.players[3].stats ~= nil)
check("shuffle round separated", foundRound ~= nil)
check("shuffle rounds string", foundShuffle and foundShuffle.srounds == "1.100.2.3" and foundShuffle.rounds == 4 and foundShuffle.result == "W", foundShuffle and foundShuffle.srounds)
check("imported MMR remembered", StinkieUIDB.lastMMR["Stinkie-Ner'zhul"] and StinkieUIDB.lastMMR["Stinkie-Ner'zhul"]["3v3"].mmr == 2360)
local reportLine = MOCK.prints[#MOCK.prints]
check("import report", reportLine:find("Imported 4 of 5") and reportLine:find("bracket"), reportLine)
ns.MatchRecorder.Import()
for _ = 1, 20 do MOCK.Advance(0.02) end
check("re-import adds nothing", #StinkieUI_History.Data.Archive().records == after)
RatedTrackerDB = nil
ns.MatchRecorder.Import()
check("import without RT explains", MOCK.prints[#MOCK.prints]:find("Enable Rated Tracker"))
StinkieUI_History.Toggle("matches")
for _, s in ipairs(StinkieUI_History.Data.summaries) do if s.bracket == "shuffle" and s.src == "RT" then StinkieUI_History.ShowDetail(s) end end
flushErrors("import")

---------------------------------------------------------------------------
-- Character Sheet
---------------------------------------------------------------------------
local CS = ns.CharacterSheet
MOCK.items = {
	[1] = { link = "item:1001::::::::90", name = "Helm of Stink", quality = 4, ilvl = 723, up = { trackString = "Hero", currentLevel = 6, maxLevel = 6 },
		lines = { { type = 31, leftText = "Item Level 723" }, { type = 0, leftText = "PvP Item Level 730" } }, sockets = { 213746, false }, stats = { ITEM_MOD_CRIT_RATING_SHORT = 500 } },
	[11] = { link = "item:1002:7334:::::::90", name = "Ring", quality = 5, ilvl = 730, up = { trackString = "Myth", currentLevel = 6, maxLevel = 6 },
		lines = { { type = 15, leftText = "Enchanted: Radiant Mastery" } }, stats = { ITEM_MOD_MASTERY_RATING_SHORT = 300 } },
	[17] = { link = "item:1003::::::::90", name = "Shield", quality = 4, ilvl = 720, classID = 4, lines = {} },
}
local h = CS.ReadSlot("player", 1)
check("cs ilvl", h.ilvl == 723)
check("cs pvp", h.pvp == 730)
check("cs track", h.track == "Hero" and h.cur == 6)
check("cs sockets", #h.sockets == 2 and h.sockets[1] == 4242 and h.sockets[2] == false)
check("cs not enchanted, enchantable", h.enchanted == false and h.enchantable == true)
ns.db.character.compact, ns.db.character.enchantIcons = false, false -- the full layout first
local l1, l2, l3 = CS.Lines(h, ns.db.character)
check("cs line1 name", l1:find("Helm of Stink"))
check("cs line2", l2:find("723") and l2:find("PvP 730") and l2:find("Hero 6/6"), l2)
check("cs missing enchant", l3:find("Enchant Missing"))
local r = CS.ReadSlot("player", 11)
local _, _, r3 = CS.Lines(r, ns.db.character)
check("cs enchant name", r3:find("Radiant Mastery"), r3)
local sh = CS.ReadSlot("player", 17)
check("cs shield not enchantable", sh.enchantable == false)
ns.db.character.line1 = "track"
local t1 = CS.Lines(h, ns.db.character)
check("cs track only", t1:find("Hero 6/6") and not t1:find("Helm"), t1)
check("cs ilvl on the track line", t1:find("723") and t1:find("PvP 730"), t1)
ns.db.character.line1 = "name"
-- compact: short name, short track, P for PvP, enchant icon instead of a line
ns.db.character.compact, ns.db.character.enchantIcons = true, true
local c1, c2, c3 = CS.Lines(h, ns.db.character)
check("compact line2", c2:find("723") and c2:find("PvP 730") and c2:find("H6/6") and c2:find("ReadyCheck%-NotReady"), c2)
check("compact no enchant line", c3 == "")
local _, rc2 = CS.Lines(r, ns.db.character)
check("compact enchanted icon", rc2:find("ReadyCheck%-Ready"), rc2)
check("short name drops set prefix", CS.ShortName("Venomous Gladiator's Amulet", 16) == "Amulet")
check("short name cap", CS.ShortName("Thalassian Competitor's Plate Sabatons of Doom", 10) == "Plate Saba..", CS.ShortName("Thalassian Competitor's Plate Sabatons of Doom", 10))
check("short name no prefix", CS.ShortName("Black Swashbuckler's Shirt", 0) == "Shirt")
check("short track", CS.ShortTrack("Champion") == "C" and CS.ShortTrack("Adventurer") == "Ad")
local tab = { slot = 19, name = "Tabard of Brute Force", quality = 1 }
check("no shirt / tabard text", CS.Lines(tab, ns.db.character) == "")
local tr, tg, tb = CS.TrackColor("Myth", 4)
check("cs myth color orange", tr == 1 and tg == 0.5)
check("cs stat label", CS.StatForLabel("Critical Strike:") == "crit" and CS.StatForLabel("Movement Speed:") == "speed")
for _, s in ipairs(CS.SLOTS) do CS.UpdateButton(_G["Character" .. s[2]], "player", s[1], s[3]) end
CS.Highlight("Character", "crit")
check("cs highlight crit on helm", CharacterHeadSlot.SUISheet.highlight:IsShown() and not CharacterFinger0Slot.SUISheet.highlight:IsShown())
CS.Highlight("Character", nil)
check("cs highlight off", not CharacterHeadSlot.SUISheet.highlight:IsShown())
local choices = CS.BackgroundChoices()
for _, v in ipairs(choices) do print("choice", v[1], v[2]) end
check("cs warband choices", #choices == 4 and choices[3][1] == "warband:3", #choices)
CharacterModelScene._w, CharacterModelScene._h = 231, 320
ns.db.character.background = "warband:7"
CS.ApplyBackground(CharacterModelScene)
check("cs warband bg across the window", (CharacterFrame.SUIWide and CharacterFrame.SUIWide.bg._tex == 5000) or CharacterModelScene.SUIBg._tex == 5000)
check("wide bg: model copy hidden", not CharacterFrame.SUIWide or not CharacterModelScene.SUIBg:IsShown())
CharacterStatsPane.ItemLevelFrame = MOCK.NewObj("Frame", nil, CharacterStatsPane)
CharacterStatsPane.ItemLevelFrame.Value = MOCK.NewObj("FontString", nil, CharacterStatsPane.ItemLevelFrame)
CS.UpdateItemLevel()
check("cs ilvl decimals", CharacterStatsPane.ItemLevelFrame.Value._text == "718.60", CharacterStatsPane.ItemLevelFrame.Value._text)
InspectFrame.unit = "target"
for _, s in ipairs(CS.SLOTS) do CS.UpdateButton(_G["Inspect" .. s[2]], "target", s[1], s[3]) end
CS.UpdateInspectItemLevel()
check("cs inspect ilvl", InspectPaperDollFrame.SUIIlvl._text:find("721.33"), InspectPaperDollFrame.SUIIlvl._text)
flushErrors("charsheet")

---------------------------------------------------------------------------
-- Objectives
---------------------------------------------------------------------------
ObjectiveTrackerFrame.NineSlice = MOCK.NewObj("Frame", nil, ObjectiveTrackerFrame)
ns.Objectives:Init()
MOCK.instanceType = "arena"
check("objectives hide in arena", ns.Objectives.WantHidden())
ns.Objectives.ApplyFrame()
check("objectives hidden by alpha, never Hide()", ObjectiveTrackerFrame._alpha == 0 and ObjectiveTrackerFrame:IsShown())
MOCK.instanceType = "none"
ns.Objectives.ApplyFrame()
check("objectives back", ObjectiveTrackerFrame._alpha == 1)
MOCK.instanceType = "arena"
MOCK.instanceType = "none"
check("objectives shown in world", not ns.Objectives.WantHidden())
ns.Objectives:Refresh()
check("objectives bg", ns.Objectives.bg and ns.Objectives.bg:IsShown())
flushErrors("objectives")

-- quests by zone
do
	local QL, c = ns.QuestList, ns.db.objectives
	local t = ObjectiveTrackerFrame
	check("zone list is off by default", c.zoneGroups == false and QL.list == nil)
	local log = {
		{ isHeader = true, title = "Elwynn Forest" },
		{ questID = 1, title = "Boars" }, { questID = 2, title = "Wolves", isAutoComplete = true },
		{ isHeader = true, title = "Westfall" },
		{ questID = 3, title = "Gnolls" }, { questID = 4, title = "Hidden task", isTask = true },
		{ questID = 5, title = "Bounty", isBounty = true },
	}
	local watched, complete, failed, tracked, popups = { 3, 1, 2, 4, 5 }, { [2] = true }, {}, 0, {}
	local objectives = { [1] = { { text = "2/8 Boars" }, { text = "Done bit", finished = true } }, [3] = { { text = "1/5 Gnolls" } } }
	local items = {}
	local saved = {}
	local function stub(tbl, k, fn) saved[#saved + 1] = { tbl, k, rawget(tbl, k) }; rawset(tbl, k, fn) end
	stub(C_QuestLog, "GetNumQuestLogEntries", function() return #log end)
	stub(C_QuestLog, "GetInfo", function(i) return log[i] end)
	stub(C_QuestLog, "GetNumQuestWatches", function() return #watched end)
	stub(C_QuestLog, "GetQuestIDForQuestWatchIndex", function(i) return watched[i] end)
	stub(C_QuestLog, "GetLogIndexForQuestID", function(id)
		for i, e in ipairs(log) do if e.questID == id then return i end end
	end)
	stub(C_QuestLog, "GetTitleForQuestID", function(id) return "Quest " .. id end)
	stub(C_QuestLog, "IsComplete", function(id) return complete[id] end)
	stub(C_QuestLog, "IsFailed", function(id) return failed[id] end)
	stub(C_QuestLog, "GetQuestObjectives", function(id) return objectives[id] end)
	stub(C_QuestLog, "GetNextWaypointText", function() return nil end)
	stub(C_SuperTrack, "GetSuperTrackedQuestID", function() return tracked end)
	stub(_G, "GetQuestLogSpecialItemInfo", function(i) local e = items[i]; if e then return e[1], e[2], e[3], e[4] end end)
	stub(_G, "GetQuestLogCompletionText", function() return nil end)
	stub(_G, "GetQuestLogSpecialItemCooldown", function() return 0, 0 end)
	stub(_G, "GetNumAutoQuestPopUps", function() return #popups end)
	stub(_G, "GetAutoQuestPopUp", function(i) return popups[i][1], popups[i][2] end)
	local inCombat = false
	stub(_G, "InCombatLockdown", function() return inCombat end)

	local groups = QL.Build()
	check("zones in quest log order", #groups == 2 and groups[1].zone == "Elwynn Forest" and groups[2].zone == "Westfall")
	check("quests land in their zone", #groups[1].quests == 2 and #groups[2].quests == 1 and groups[2].quests[1].id == 3)
	check("tasks and bounties are left out", #groups[2].quests == 1)
	local rows = QL.Flatten(groups, {})
	local function texts(list)
		local out = {}
		for i, r in ipairs(list) do out[i] = r.text end
		return table.concat(out, "|")
	end
	check("zone rows with counts", rows[1].text == "Elwynn Forest (2)" and rows[1].kind == "zone")
	check("finished objectives drop off", not texts(rows):find("Done bit") and texts(rows):find("2/8 Boars"))

	check("auto-complete says click", texts(rows):find("CLICK_TO_COMPLETE") ~= nil, texts(rows))

	-- a quest under a header folded in the quest log keeps its zone
	local folded = table.remove(log, 5)
	groups = QL.Build()
	check("folded in the log: still in its zone", groups[#groups].zone == "Westfall" and groups[#groups].quests[1].id == 3)
	table.insert(log, 5, folded)

	-- a zone nobody has seen goes last, under Other
	QL.zoneOf[99] = nil
	watched[#watched + 1] = 99
	groups = QL.Build()
	check("unknown zone goes last", groups[#groups].zone == (OTHER or "Other") and groups[#groups].quests[1].title == "Quest 99")
	watched[#watched] = nil

	-- layout around Blizzard's sections
	local function Module(height, margin)
		local m = MOCK.NewObj("Frame", nil, t)
		m.contentsHeight, m.leftMargin = height, margin
		local anchors = {}
		m.anchors = anchors
		m.SetPoint = function(_, point, rel, relPoint, x, y) anchors[point] = { rel, relPoint, x, y } end
		m.ClearAllPoints = function() for k in pairs(anchors) do anchors[k] = nil end end
		return m
	end
	local scenario, campaign, quests, bonus = Module(50, 0), Module(40, 0), Module(90, 0), Module(30, 5)
	QuestObjectiveTracker, CampaignQuestObjectiveTracker = quests, campaign
	t.modules = { scenario, campaign, quests, bonus }
	t.moduleSpacing, t.bottomModulePadding, t.topModulePadding = 10, 10, 0
	local belowNine
	local oldNine = t.NineSlice.SetPoint
	t.NineSlice.SetPoint = function(_, point, rel) if point == "BOTTOM" then belowNine = rel end end
	c.zoneGroups = true
	QL.Setup()
	check("list is on the tracker", QL.list ~= nil and QL.list:GetParent() == t)
	check("rows built", QL.rows[1] and QL.rows[1].data.kind == "zone")
	t:Update()
	check("Blizzard's quest sections move off screen", quests.anchors.TOPRIGHT and campaign.anchors.TOPRIGHT
		and quests.anchors.TOPRIGHT[3] == -4000)
	check("the section below hangs under the list", bonus.anchors.TOP and bonus.anchors.TOP[1] == QL.list)
	check("and keeps its margin", bonus.anchors.LEFT[3] == 5)
	check("sections above stay put", next(scenario.anchors) == nil)
	check("background ends with the last section", belowNine == bonus)
	-- routine updates skip the Update hook: they put the sections back and anchor the background
	do
		quests:ClearAllPoints()
		quests:SetPoint("TOP", campaign, "BOTTOM", 0, -10)
		bonus:ClearAllPoints()
		bonus:SetPoint("TOP", quests, "BOTTOM", 0, -10)
		t.NineSlice:SetPoint("BOTTOM", bonus, "BOTTOM", 0, -10)
		check("routine update: sections move away again", quests.anchors.TOPRIGHT and not quests.anchors.TOP)
		check("routine update: the one below follows the list", bonus.anchors.TOP[1] == QL.list)
		check("our own background anchor doesn't loop", not QL.placing)
	end
	t.modules = { scenario, campaign, quests }
	t:Update()
	check("list last: background follows it", belowNine == QL.list)
	t.modules = { scenario, campaign, quests, bonus }
	t.isCollapsed = true
	t:Update()
	check("tracker folded: list goes too", not QL.list:IsShown())
	t.Header = MOCK.NewObj("Frame", nil, t)
	ns.Objectives.FitCollapsed()
	check("tracker folded: background ends at the header", belowNine == t.Header and not ns.Objectives.fitting)
	t.isCollapsed = nil
	t:Update()
	check("unfolded: list is back", QL.list:IsShown())

	-- folding a zone
	QL.Update()
	local first = QL.rows[1]
	first:GetScript("OnClick")(first, "LeftButton")
	check("fold is saved", c.collapsedZones["Elwynn Forest"] == true)
	check("fold hides the zone's quests", not texts(QL.Flatten(QL.Build(), {})):find("Boars"))
	check("fold keeps the zone", QL.rows[1].data.zone == "Elwynn Forest" and QL.rows[1].data.closed)
	check("plus when folded", QL.rows[1].bar:IsShown())
	first:GetScript("OnClick")(first, "LeftButton")
	check("unfold", c.collapsedZones["Elwynn Forest"] == nil and not QL.rows[1].bar:IsShown())

	-- hover: the party's progress, only in a group
	do
		local row
		for _, r in ipairs(QL.rows) do if r.data and r.data.kind == "quest" then row = r break end end
		local asked
		local oldGroup, oldSet, oldOwned = IsInGroup, GameTooltip.SetQuestPartyProgress, GameTooltip.IsOwned
		GameTooltip.SetQuestPartyProgress = function(_, id) asked = id end
		GameTooltip.IsOwned = function() return true end
		row:GetScript("OnEnter")(row)
		check("hover alone: no party tooltip", asked == nil and not row.tip)
		IsInGroup = function() return true end
		row:GetScript("OnEnter")(row)
		check("hover in a group: party progress", asked == row.data.quest.id and row.tip)
		row:GetScript("OnLeave")(row)
		check("leave clears it", not row.tip)
		GameTooltip.SetQuestPartyProgress = nil
		asked = nil
		row:GetScript("OnEnter")(row)
		check("client without it: nothing", asked == nil and not row.tip)
		IsInGroup, GameTooltip.SetQuestPartyProgress, GameTooltip.IsOwned = oldGroup, oldSet, oldOwned
	end

	-- quest clicks
	do
		local opened, removed, shown, focused
		stub(_G, "QuestMapFrame_OpenToQuestDetails", function(id) opened = id end)
		stub(C_SuperTrack, "SetSuperTrackedQuestID", function(id) focused = id; tracked = id end)
		stub(_G, "ShowQuestComplete", function(id) shown = id end)
		stub(_G, "RemoveAutoQuestPopUp", function() end)
		stub(_G, "IsModifiedClick", function() return false end)
		stub(C_QuestLog, "RemoveQuestWatch", function(id) removed = id end)
		QL.ClickQuest({}, { id = 1 }, "LeftButton")
		check("click focuses the quest", focused == 1)
		check("click never opens the map", opened == nil)
		QL.ClickQuest({}, { id = 1 }, "LeftButton")
		check("click again takes the focus off", focused == 0)
		inCombat = true
		QL.ClickQuest({}, { id = 1 }, "LeftButton")
		inCombat = false
		check("works in combat too", focused == 1 and opened == nil)
		QL.ClickQuest({}, { id = 2, autoComplete = true, complete = true }, "LeftButton")
		check("auto-complete quest completes", shown == 2 and opened == nil)
		tracked = 0 -- the checks below start with nothing focused
	end

	-- option: a left click opens the quest log, through a secure button lying under the quest rows
	do
		local focused, driver
		stub(C_SuperTrack, "SetSuperTrackedQuestID", function(id) focused = id; tracked = id end)
		stub(_G, "IsModifierKeyDown", function() return false end)
		stub(_G, "RegisterStateDriver", function(_, _, rule) driver = rule end)
		stub(_G, "UnregisterStateDriver", function() driver = nil end)
		local micro = CreateFrame("Button")
		local oldMicro = QuestLogMicroButton
		QuestLogMicroButton = micro
		check("opening a quest on the map with a click is on by default", ns.defaults.objectives.clickOpensLog == true)
		c.clickOpensLog = true
		QL.Update()
		local layer = QL.layer
		check("on: a secure layer that presses a button, aimed at nothing yet", layer ~= nil and QL.layerUp
			and layer:GetAttribute("type1") == "click" and layer:GetAttribute("clickbutton") == nil)
		check("with a modifier held the log stays shut", layer:GetAttribute("shift-type1") == "" and layer:GetAttribute("ctrl-type1") == "")
		check("the game takes the layer away in combat", driver == "[combat] hide; show", driver)
		local row
		for _, r in ipairs(QL.rows) do
			if r.data and r.data.kind == "quest" and r.data.quest.id == 1 then row = r end
		end
		check("quest rows leave their clicks to it, zone rows don't", row and QL.RowToLayer(row.data) and not QL.RowToLayer(QL.rows[1].data))
		check("a quest a click completes keeps its click", not QL.RowToLayer({ kind = "quest", quest = { id = 9, autoComplete = true, complete = true } }))
		row.IsMouseOver = function() return true end
		-- Blizzard's own (off-screen) tracker has a button per quest that opens the map at it
		local header = CreateFrame("Button")
		local tracker = ObjectiveTrackerFrame
		local oldModules, oldQuestModule = tracker.modules, QuestObjectiveTracker
		QuestObjectiveTracker = { usedBlocks = { SomeTemplate = { [1] = { HeaderButton = header } } } }
		tracker.modules = { QuestObjectiveTracker }
		check("Blizzard's button for a quest is found", QL.BlizzardButton(1) == header and QL.BlizzardButton(2) == nil)
		layer.IsMouseOver = function() return true end
		layer:GetScript("OnUpdate")(layer, 1)
		check("the layer is aimed at the hovered quest's own button", layer:GetAttribute("clickbutton") == header and row.over:IsShown())
		QuestObjectiveTracker.usedBlocks = {}
		layer:GetScript("OnUpdate")(layer, 1)
		check("a quest Blizzard has no button for: the Quest Log button", layer:GetAttribute("clickbutton") == micro)
		layer.IsMouseOver = nil
		layer:GetScript("OnUpdate")(layer, 1)
		check("between quests it presses nothing", layer:GetAttribute("clickbutton") == nil)
		tracker.modules, QuestObjectiveTracker = oldModules, oldQuestModule
		local post = layer:GetScript("PostClick")
		post(layer, "LeftButton", true)
		check("nothing on the press", focused == nil)
		post(layer, "LeftButton", false)
		check("the click also focuses the quest under the mouse", focused == 1, focused)
		focused = nil
		post(layer, "LeftButton", false)
		check("a second click leaves the focus on", focused == nil)
		layer:GetScript("OnUpdate")(layer, 1)
		check("no mouse over the layer: no row lit", not row.over:IsShown())
		QL.inCombat = true
		check("in combat the rows take their clicks back", not QL.RowToLayer(row.data))
		QL.inCombat = false
		row.IsMouseOver = nil
		c.clickOpensLog = false
		QL.Update()
		check("switched off: the layer is gone", not QL.layerUp and driver == nil and not layer:IsShown())
		QuestLogMicroButton = oldMicro
		tracked = 0
		flushErrors("quest log layer")
	end

	-- the focus button sets the quest the marker points at
	do
		local focused
		stub(C_SuperTrack, "SetSuperTrackedQuestID", function(id) focused = id end)
		QL.Update()
		local row
		for _, r in ipairs(QL.rows) do
			if r.data and r.data.kind == "quest" and r.data.quest.id == 1 then row = r end
		end
		check("quests have a focus button", row and row.focus:IsShown())
		check("zones don't", not QL.rows[1].focus:IsShown())
		row.focus:GetScript("OnClick")(row.focus)
		check("focus button focuses", focused == 1)
		tracked = 1
		QL.Update()
		row.focus:GetScript("OnClick")(row.focus)
		check("and clears", focused == 0)
		tracked = 0
		QL.Update()
	end

	-- only "Ready for turn-in" is green
	do
		local function green(lines) return lines[#lines].color[2] == 1 and lines[#lines].color[1] < 1 end
		stub(_G, "GetQuestLogCompletionText", function() return "Bring the crate to the wharf." end)
		check("completion text isn't green", not green(QL.QuestLines({ id = 9, index = 1, complete = true })))
		stub(_G, "GetQuestLogCompletionText", function() return nil end)
		check("ready for turn-in is green", green(QL.QuestLines({ id = 9, index = 1, complete = true })))
		check("click to complete isn't", not green(QL.QuestLines({ id = 9, complete = true, autoComplete = true })))
	end

	-- focus shows as filled, otherwise hollow
	do
		QL.Update()
		local row
		for _, r in ipairs(QL.rows) do
			if r.data and r.data.kind == "quest" and r.data.quest.id == 1 then row = r end
		end
		check("not focused: hollow", select(2, QL.FocusColors(row.data.quest))[1] == 0)
		check("no focus tooltip", row.focus:GetScript("OnEnter") == nil)
		MOCK.instanceType = "arena"
		check("no quests in arena, like Blizzard", #QL.Build() == 0)
		MOCK.instanceType = "none"
		tracked = 1
		QL.Update()
		check("focused: filled", select(2, QL.FocusColors(row.data.quest))[1] == 1)
		tracked = 0
		QL.Update()
	end

	-- a quest a click completes gets a yellow box, the prey hunt a red one
	do
		local function rowOf(id)
			for _, r in ipairs(QL.rows) do
				if r.data and r.data.kind == "quest" and r.data.quest.id == id then return r end
			end
		end
		QL.Update()
		local ready, plain = rowOf(2), rowOf(1)
		check("click to complete: boxed", ready.boxOn and ready.box.top:IsShown())
		check("done but handed in elsewhere: no box", QL.BoxColor({ complete = true }) == nil)
		check("the game's Complete pop-up line is boxed", QL.RowBox({ kind = "offer", offer = { id = 7, kind = "COMPLETE" } }) ~= nil)
		check("a new quest offer isn't", QL.RowBox({ kind = "offer", offer = { id = 7, kind = "OFFER" } }) == nil)
		check("zone lines never are", QL.RowBox({ kind = "zone" }) == nil)
		local r, g, b = QL.BoxColor(ready.data.quest)[1], QL.BoxColor(ready.data.quest)[2], QL.BoxColor(ready.data.quest)[3]
		check("the ready box is yellow", r == 1 and g > 0.8 and b == 0)
		check("a quest in progress has no box", not plain.boxOn and plain.box == nil)
		-- the box covers the title and every line under it
		local lines, textHeight = 0, 0
		for _, row in ipairs(QL.rows) do
			if row.data and row.data.quest and row.data.quest.id == 2 then
				lines = lines + 1
				textHeight = textHeight + row:GetHeight()
			end
		end
		check("the box covers the quest's lines", lines > 1 and ready.box.height >= textHeight, ready.box.height)
		stub(C_QuestLog, "GetActivePreyQuest", function() return 1 end)
		QL.Update()
		plain = rowOf(1)
		local color = QL.BoxColor(plain.data.quest)
		check("prey hunt: red box", plain.boxOn and color[1] == 1 and color[2] < 0.3 and color[3] < 0.3)
		c.preyBox = false
		check("prey box can be off", QL.BoxColor(plain.data.quest) == nil)
		c.preyBox = true
		check("ready beats prey", QL.BoxColor({ complete = true, autoComplete = true, prey = true })[2] > 0.8)
		c.readyBox = false
		check("ready box can be off", QL.BoxColor({ complete = true, autoComplete = true }) == nil)
		c.readyBox = true
		stub(C_QuestLog, "GetActivePreyQuest", function() return nil end)
		QL.Update()
		check("the box goes when the hunt does", not rowOf(1).boxOn and not rowOf(1).box.top:IsShown())
		stub(C_QuestLog, "GetActivePreyQuest", nil)
		check("no prey on this client: no error", QL.Build()[1].quests[1].prey == false)
	end

	-- the focus box follows its size setting, and the text makes room
	do
		QL.Update()
		local row
		for _, r in ipairs(QL.rows) do
			if r.data and r.data.kind == "quest" then row = r break end
		end
		check("focus box is 14 by default", c.focusSize == 14 and row.focus.dot:GetWidth() == 14, row.focus.dot:GetWidth())
		check("its button is bigger than the box", row.focus:GetWidth() == 22)
		local before = QL.Indent("quest")
		c.focusSize = 20
		QL.Update()
		check("a bigger focus box", row.focus.dot:GetWidth() == 20 and row.focus:GetWidth() == 28)
		check("the quest text moves over", QL.Indent("quest") == before + 6 and QL.Indent("line") > QL.Indent("quest"))
		c.focusSize = 14
		QL.Update()
	end

	-- quest types color the box outline
	do
		local oldSystem, oldClasses, class = C_QuestInfoSystem, Enum.QuestClassification, nil
		C_QuestInfoSystem = { GetQuestClassification = function() return class end }
		Enum.QuestClassification = { Campaign = 2, Calling = 3, Meta = 4, Recurring = 5, Normal = 7 }
		class = 2
		check("campaign quest", QL.QuestType(1, {}) == "campaign")
		class = 5
		check("recurring quest", QL.QuestType(1, {}) == "repeatable")
		class = 3
		check("calling counts as repeatable", QL.QuestType(1, {}) == "repeatable")
		class = 4
		check("weekly meta quest doesn't", QL.QuestType(1, { frequency = 2 }) == nil)
		class = 7
		check("plain quest", QL.QuestType(1, {}) == nil)
		check("daily by frequency", QL.QuestType(1, { frequency = 1 }) == "repeatable")
		stub(C_QuestLog, "IsRepeatableQuest", function() return true end)
		check("repeatable by the log", QL.QuestType(1, {}) == "repeatable")
		stub(C_QuestLog, "IsRepeatableQuest", function() return false end)
		class = nil
		check("no classification: frequency still works", QL.QuestType(1, { frequency = 2 }) == "repeatable")
		local outline, middle = QL.FocusColors({ questType = "repeatable", tracked = true })
		local blue = QL.FocusColors({ questType = "repeatable" })
		local purple = QL.FocusColors({ questType = "campaign" })
		check("focused keeps its outline, filled yellow", outline == blue and middle[2] > 0.8)
		check("campaign has its own color", purple ~= blue and blue[3] > blue[1])
		C_QuestInfoSystem, Enum.QuestClassification = oldSystem, oldClasses
	end

	-- in a dungeon the whole list folds under one header
	do
		local function firstRow() return QL.Flatten(QL.Build(), {})[1] end
		check("no Quests header in the world", firstRow().kind == "zone")
		MOCK.instanceType = "party"
		check("Quests header in a dungeon", firstRow().kind == "header")
		check("it counts every quest", firstRow().text:find("(3)", 1, true) ~= nil, firstRow().text)
		QL.Update()
		local head = QL.rows[1]
		check("header is on the list with its line", head.data.kind == "header" and head.rule:IsShown() and head.dash:IsShown())
		check("minus while open", not head.bar:IsShown())
		head:GetScript("OnClick")(head, "LeftButton")
		check("folding is saved", c.questsCollapsed == true)
		check("folded: just the header", #QL.Flatten(QL.Build(), {}) == 1 and head.bar:IsShown() and not QL.rows[2]:IsShown())
		MOCK.instanceType = "none"
		check("zones are back outside", firstRow().kind == "zone")
		MOCK.instanceType = "party"
		check("still folded next dungeon", #QL.Flatten(QL.Build(), {}) == 1)
		QL.Update()
		head:GetScript("OnClick")(head, "LeftButton")
		check("unfolds", c.questsCollapsed == false and #QL.Flatten(QL.Build(), {}) > 1)
		MOCK.instanceType = "raid"
		check("raids too", firstRow().kind == "header")
		MOCK.instanceType = "none"
		QL.Update()
		check("no line on a zone row", not QL.rows[1].rule:IsShown())
	end

	-- titles as the client shows them
	do
		stub(_G, "SetQuestTitleLevelAndDifficultyColor", function(id, title) return "|cffff0000[13] " .. title .. "|r" end)
		check("title uses the client's difficulty color", QL.Build()[1].quests[1].display:find("|cffff0000[13] Boars", 1, true) ~= nil)
		check("the plain title stays for menus", QL.Build()[1].quests[1].title == "Boars")
		stub(_G, "SetQuestTitleLevelAndDifficultyColor", function() return nil end)
		check("no client title: plain", QL.Build()[1].quests[1].display == "Boars")
	end

	-- pop-ups stay reachable
	popups[1] = { 7, "OFFER" }
	local offers = QL.Offers()
	check("quest offers show", offers[1].id == 7 and QL.Flatten({}, offers)[1].text == "New quest: Quest 7")
	popups[1] = nil

	-- quest item buttons: secure, so nothing about them changes in combat
	do
		items[5] = { "|Hitem:555:0|h", 134400, 3 }
		QL.Update()
		local b = QL.buttons[1]
		check("item button made", b ~= nil and QL.shownItems == 1, QL.shownItems)
		check("uses the item", b and b:GetAttribute("type") == "item" and b:GetAttribute("item") == "item:555")
		check("item button sits outside the list", b and b:GetParent() == UIParent)
		local before = #QL.itemRows
		objectives[1][1].text = "3/8 Boars"
		table.remove(watched, 1)
		inCombat = true
		QL.Update()
		check("combat: layout waits", #QL.itemRows == before and b:IsShown() and QL.dirty)
		local found = false
		for _, row in ipairs(QL.rows) do
			if row.data and row.text._text == "3/8 Boars" then found = true end
		end
		check("combat: counts still update", found)
		inCombat = false
		MOCK.Fire("PLAYER_REGEN_ENABLED")
		check("after combat the layout catches up", not QL.dirty and not b:IsShown() and QL.shownItems == 0)
		table.insert(watched, 1, 3)
		QL.Update()
		MOCK.instanceType = "arena"
		QL.Update()
		check("hidden tracker takes its item buttons along", not b:IsShown())
		MOCK.instanceType = "none"
		QL.Update()
		check("and brings them back", b:IsShown())
		items[5] = nil
	end

	-- a complete quest only keeps its item if it says so
	items[5] = { "|Hitem:555:0|h", 134400, 1, false }
	complete[3] = true
	check("item gone once complete", QL.Build()[2].quests[1].item == nil)
	complete[3] = nil
	items[5] = nil
	QL.Update()

	t.NineSlice.SetPoint = oldNine
	for i = #saved, 1, -1 do rawset(saved[i][1], saved[i][2], saved[i][3]) end
	t.modules, QuestObjectiveTracker, CampaignQuestObjectiveTracker = nil, nil, nil
	c.zoneGroups = false
end
flushErrors("quest list")

---------------------------------------------------------------------------
-- 0.28: flat skins and sizing
---------------------------------------------------------------------------
CharacterFrame.NineSlice = MOCK.NewObj("Frame", nil, CharacterFrame)
CharacterFrame.PortraitContainer = MOCK.NewObj("Frame", nil, CharacterFrame)
CharacterHeadSlotFrame:SetAlpha(1)
ns.CharacterSheet.ApplySkin()
check("skin hides frame art", CharacterFrame.NineSlice._alpha == 0 and CharacterFrame.PortraitContainer._alpha == 0)
check("skin hides slot frame", CharacterHeadSlotFrame._alpha == 0)
check("skin flat bg", CharacterFrame.SUIFlat ~= nil)
ns.CharacterSheet.ApplyScale()
check("character scale", math.abs(CharacterFrame._scale - ns.defaults.character.scale) < 1e-6, CharacterFrame._scale)
check("resizer", CharacterFrame.SUIResizer ~= nil)
ns.CharacterSheet.UpdateButton(CharacterHeadSlot, "player", 1, "RIGHT")
ns.Objectives.ApplyFlat()
check("objectives bg default 50%", ns.db.objectives.bgAlpha == 0.5)
local mig = { version = 5, objectives = { bgAlpha = 0.5 }, units = {} }
ns.Migrate(mig)
check("migrate objectives alpha", mig.objectives.bgAlpha == 0)
flushErrors("flat")

-- 0.32: Blizzard's stat table is never edited (taint broke the window in rated PvP); our own rows instead
PAPERDOLL_STATCATEGORIES = { { categoryFrame = "EnhancementsCategory", stats = { { stat = "CRITCHANCE", hideAt = 0 }, { stat = "LIFESTEAL", hideAt = 0 } } } }
check("no ApplyStatRows any more", ns.CharacterSheet.ApplyStatRows == nil)
local function StatFrame(label, bottom)
	local f = MOCK.NewObj("Frame", nil, CharacterStatsPane)
	f.Label = MOCK.NewObj("FontString", nil, f); f.Label:SetText(label)
	f.GetBottom = function() return bottom end
	f.IsShown = function() return true end
	return f
end
local statFrames = { StatFrame("Critical Strike:", 300), StatFrame("Haste:", 285), StatFrame("Mastery:", 270) }
CharacterStatsPane.statsFramePool = { EnumerateActive = function() local i = 0; return function() i = i + 1; return statFrames[i] end end }
GetLifesteal = function() return 0 end
GetAvoidance = function() return 0 end
GetSpeed = function() return 0 end
GetUnitSpeed = function() return 7, 7, 4.5, 4.7 end
GetCombatRatingBonus = function() return 3 end
GetVersatilityBonus = function() return 0 end
CR_VERSATILITY_DAMAGE_DONE = 29
ns.db.character.hideZeroStats, ns.db.character.moveSpeed = false, true
ns.CharacterSheet.UpdateExtraStats()
local shownRows = {}
for _, r in ipairs(CharacterStatsPane.SUIExtraRows or {}) do if r:IsShown() then shownRows[#shownRows + 1] = r.Label._text .. " " .. r.Value._text end end
check("extra stat rows", #shownRows == 5 and shownRows[2] == "Leech: 0.00%" and shownRows[5] == "Movement Speed: 100.00%", table.concat(shownRows, ", "))
check("blizzard stat table untouched", PAPERDOLL_STATCATEGORIES[1].stats[1].hideAt == 0 and #PAPERDOLL_STATCATEGORIES[1].stats == 2)
GetLifesteal = function() return { __secret = true } end
ns.db.character.hideZeroStats = true
ns.CharacterSheet.UpdateExtraStats()
shownRows = {}
for _, r in ipairs(CharacterStatsPane.SUIExtraRows) do if r:IsShown() then shownRows[#shownRows + 1] = r.Label._text end end
check("hide zero keeps movement speed only", #shownRows == 1 and shownRows[1] == "Movement Speed:", table.concat(shownRows, ", "))
ns.db.character.hideZeroStats = false
ns.CharacterSheet.UpdateExtraStats()
shownRows = 0
for _, r in ipairs(CharacterStatsPane.SUIExtraRows) do if r:IsShown() then shownRows = shownRows + 1 end end
check("secret value row skipped", shownRows == 4, shownRows)

ns.CharacterSheet.HoverRow(statFrames[1], true)
check("hovered stat row tinted", statFrames[1].SUIHover and statFrames[1].SUIHover:IsShown())
ns.CharacterSheet.HoverRow(statFrames[1], false)
check("hover tint off", not statFrames[1].SUIHover:IsShown())
local nonPvp = { slot = 2, ilvl = 720, pvp = 720, quality = 4, sockets = {} }
local _, nl2 = ns.CharacterSheet.Lines(nonPvp, ns.db.character)
check("no PvP ilvl when same", not nl2:find("PvP"), nl2)
local all = 0
for _, s in ipairs(ns.CharacterSheet.SLOTS) do if _G["Character" .. s[2]].SUISheet and _G["Character" .. s[2]].SUISheet.line2 then all = all + 1 end end
check("every slot got its overlay", all == #ns.CharacterSheet.SLOTS, all)
flushErrors("stats")

-- 0.29: stats sorting by column, opponent / faction groups, my-spec filter, unrated not saved
local Dh = StinkieUI_History.Data
Dh.BuildSummaries()
local opp = Dh.Group(Dh.summaries, "opponent")
check("group by opponent", opp[1] and opp[1].key:find("Enemy") or opp[1].key:find("Foe"), opp[1] and opp[1].key)
check("faction group exists", type(Dh.GROUP_BY.faction) == "function")
local bgSum = Dh.Summarize({ bracket = "blitz", t = 1, me = 1, players = { { name = "Me-R", team = 0 }, { name = "Them-R", team = 1 } } }, 1)
check("faction from blitz team", bgSum.side == "Horde")
local arenaSum = Dh.Summarize({ bracket = "3v3", t = 1, me = 1, players = { { name = "Me-R", team = 0 } } }, 1)
check("no faction in arena", arenaSum.side == nil)
local specFiltered = Dh.Filter(Dh.summaries, { spec = 267 })
check("my spec filter", #specFiltered > 0 and #specFiltered < #Dh.summaries, #specFiltered)
local rows = Dh.Group(Dh.summaries, "map")
StinkieUI_History.Toggle("stats")
StinkieUI_History.SortRows(rows)
local okDesc = true
for i = 2, #rows do if rows[i - 1].games < rows[i].games then okDesc = false end end
check("sort by games desc", okDesc)
check("migrate unrated off", (function() local d = { version = 6, units = {}, matchHistory = { skirmish = true, battleground = true, brawl = true } }; ns.Migrate(d); return d.matchHistory.skirmish == false and d.matchHistory.brawl == false end)())
MOCK.bracket = "arena"
local was = #StinkieUIMatchInbox.records + #Dh.Archive().records
local oldRated = C_PvP.IsRatedArena
C_PvP.IsRatedArena = function() return false end -- a skirmish
MOCK.Fire("PVP_MATCH_ACTIVE")
MOCK.Fire("PVP_MATCH_COMPLETE", 0, 100)
MOCK.Advance(1.2)
check("skirmish not saved", #StinkieUIMatchInbox.records + #Dh.Archive().records == was)
C_PvP.IsRatedArena = oldRated
flushErrors("0.29")

-- Blizzard's flag icons give way to the flag banners, on flag maps only
do
	local W, FC = ns.BGWidgets, ns.FlagCap
	local row = MOCK.NewObj("Frame", nil, UIParent)
	row.widgetType = 7
	local bars = MOCK.NewObj("Frame", nil, UIParent)
	bars.widgetType = 3
	local oldTop = UIWidgetTopCenterContainerFrame
	UIWidgetTopCenterContainerFrame = { widgetFrames = { row, bars } }
	local oldPvP, oldMap = FC.inPvP, FC.flagMap
	FC.inPvP, FC.flagMap = true, true
	W:UpdateFlagRow()
	check("flag icons hidden on a flag map", row:GetAlpha() == 0 and bars:GetAlpha() == 1, row:GetAlpha())
	FC.flagMap = false
	W:UpdateFlagRow()
	check("flag icons back elsewhere", row:GetAlpha() == 1)
	FC.inPvP, FC.flagMap = oldPvP, oldMap
	UIWidgetTopCenterContainerFrame = oldTop
end

-- a spec or role that shows up after the names reaches the rows
do
	local side = ns.BGEnemies.enemies
	local row = side.rows[1]
	local keepEntry, keepShown, keepRoster = row.entry, row:IsShown(), side.roster
	row.entry = { fullName = "Late-Realm", baseName = "Late" }
	row:Show()
	local fresh = { fullName = "Late-Realm", baseName = "Late", specText = "Discipline" }
	side.roster = { fresh }
	local text
	local realSet = row.SpecText.SetText
	row.SpecText.SetText = function(_, v) text = v end
	side:RefreshHiddenInfo()
	check("late spec reaches the row", row.entry == fresh and text == "Discipline", text)
	row.SpecText.SetText = realSet
	row.entry, side.roster = keepEntry, keepRoster
	row:SetShown(keepShown)
end

-- 0.30: MMR change, roomy layout, outside gems, remembered window sizes
ns.MatchRecorder.RememberMMR({ char = "Stinkie-Tichondrius", bracket = "shuffle", spec = 267, mmr = 2700, mmrAfter = 2773, ratingAfter = 2800, t = 2000000000 })
local q = ns.QueueInfo.LastMMR("shuffle")
check("mmr per spec with delta", q and q.mmr == 2773 and q.delta == 73, q and q.delta)
do
	local R, me = ns.MatchRecorder, "Mmr-Test"
	local function save(t, mmr, after, spec)
		R.RememberMMR({ char = me, bracket = "blitz", spec = spec or 265, mmr = mmr, mmrAfter = after, ratingAfter = 2000, t = t })
	end
	local function stored() return StinkieUIDB.lastMMR[me]["blitz:265"] end
	save(100, 2604, 2604)
	check("first match: nothing to compare", stored().delta == nil, stored().delta)
	check("a stored 0 isn't shown for Blitz", not ns.QueueInfo.MMRText({ bracket = "blitz" }, { mmr = 2661, delta = 0 }):find("+0", 1, true))
	check("a real 0 still shows for arena", ns.QueueInfo.MMRText({ bracket = "3v3" }, { mmr = 2661, delta = 0 }):find("+0", 1, true) ~= nil)
	do
		local keep = stored()
		save(150) -- a match with no MMR from the game
		check("no MMR from the game doesn't crash", stored().t == 150)
		StinkieUIDB.lastMMR[me]["blitz:265"], StinkieUIDB.lastMMR[me].blitz = keep, keep
		local realRemember = R.RememberMMR
		R.RememberMMR = function() error("boom") end
		local before = #R.Inbox().records
		local handler = geterrorhandler
		geterrorhandler = function() return function() end end
		local keepAnnounce = ns.db.matchHistory.announce
		ns.db.matchHistory.announce = false
		R.Save({ char = me, bracket = "blitz", t = 160, result = "W", map = "Test", players = {} })
		ns.db.matchHistory.announce = keepAnnounce
		geterrorhandler = handler
		R.RememberMMR = realRemember
		check("a failed MMR note still saves the match", #R.Inbox().records + #StinkieUI_History.Data.Archive().records > before)
		check("and leaves a note", StinkieUIDB.lastRecord.status == "mmr failed", StinkieUIDB.lastRecord.status)
	end
	save(200, 2661, 2661)
	check("no change from the game: moved since the last match", stored().mmr == 2661 and stored().delta == 57, stored().delta)
	save(300, 2630)
	check("drops show too", stored().delta == -31, stored().delta)
	save(300, 2630)
	check("same match again keeps its change", stored().delta == -31, stored().delta)
	save(250, 2000)
	check("an older import changes nothing", stored().mmr == 2630)
	save(400, 2700, 2720)
	check("a real change from the game wins", stored().mmr == 2720 and stored().delta == 20, stored().delta)
	save(500, 2500, 2500, 266)
	check("another spec starts fresh", StinkieUIDB.lastMMR[me]["blitz:266"].delta == nil)
	StinkieUIDB.lastMMR[me] = nil
end
check("delta text green", ns.QueueInfo.DeltaText(73):find("55ff55") and ns.QueueInfo.DeltaText(-40):find("ff5555") and ns.QueueInfo.DeltaText(-40):find("-40"))
ns.CharacterSheet.ApplyLayout()
do
	local ch = ns.db.character
	check("roomy model size", CharacterModelScene._w == 231 + ch.extraWidth and CharacterModelScene._h == 320 + ch.extraHeight, CharacterModelScene._w)
	check("roomy frame height", CharacterFrame._h == 424 + ch.extraHeight)
	check("opacity comes from the defaults", ch.frameAlpha == ns.defaults.character.frameAlpha)
end
MOCK.items[1].sockets = { 213746, false }
ns.CharacterSheet.UpdateButton(CharacterHeadSlot, "player", 1, "RIGHT")
local gem = CharacterHeadSlot.SUISheet.gems[1]
local gp = gem and { gem:GetPoint() }
check("gems outside the icon", gem and gem:IsShown())
local mig8 = { version = 7, units = {}, character = { frameAlpha = 0.95, textWidth = 110 } }
ns.Migrate(mig8)
check("migrate to 0.9 / 140", mig8.character.frameAlpha == 0.9 and mig8.character.textWidth == 140)
StinkieUI_History.Toggle("matches")
check("history window remembers", StinkieUIMatchHistory.window ~= nil)
flushErrors("0.30")

-- 0.31: Window Mover
local WMv = ns.WindowMover
WMv.HookAll()
check("mover hooked character frame", WMv.IsHooked(CharacterFrame) and CharacterFrame.SUIMove == nil)
check("mover hooked spells (auto global)", WMv.IsHooked(PlayerSpellsFrame) and PlayerSpellsFrame.SUIMove == nil)
CharacterFrame._scripts.OnMouseDown(CharacterFrame, "LeftButton")
CharacterFrame._scripts.OnMouseUp(CharacterFrame, "LeftButton")
check("mover saved point", ns.db.windowMover.frames.CharacterFrame and ns.db.windowMover.frames.CharacterFrame.point)
local before = CharacterFrame:GetScale()
IsControlKeyDown = function() return true end
CollectionsJournal:SetScale(1)
CollectionsJournal._scripts.OnMouseWheel(CollectionsJournal, 1)
check("ctrl wheel scales", math.abs(CollectionsJournal:GetScale() - 1.05) < 1e-9, CollectionsJournal:GetScale())
check("ctrl wheel saved", ns.db.windowMover.frames.CollectionsJournal.scale == 1.05)
CharacterFrame:SetScale(1.2)
CharacterFrame._scripts.OnMouseWheel(CharacterFrame, -1)
check("character size is the character sheet setting", ns.db.character.scale == 1.15, ns.db.character.scale)
IsControlKeyDown = nil
WMv.Apply("CollectionsJournal")
WMv.Reset("CollectionsJournal")
check("reset one", ns.db.windowMover.frames.CollectionsJournal == nil)
WMv.ResetAll()
check("reset all", next(ns.db.windowMover.frames) == nil and ns.db.character.scale == ns.defaults.character.scale)
flushErrors("windowmover")

---------------------------------------------------------------------------
-- 0.32: buff frame, sidebar tabs, equipment buttons, arena target border, DR tracker gone
---------------------------------------------------------------------------
local function AuraButton(parent)
	local b = MOCK.NewObj("Button", nil, parent)
	b.Icon = MOCK.NewObj("Texture", nil, b)
	b.Duration = MOCK.NewObj("FontString", nil, b)
	b.Count = MOCK.NewObj("FontString", nil, b)
	b.TempEnchantBorder = MOCK.NewObj("Texture", nil, b)
	b.TempEnchantBorder:Hide()
	return b
end
BuffFrame = MOCK.NewObj("Frame", "BuffFrame", UIParent)
BuffFrame.auraFrames = { AuraButton(BuffFrame), AuraButton(BuffFrame), MOCK.NewObj("Frame", nil, BuffFrame) }
BuffFrame.CollapseAndExpandButton = MOCK.NewObj("Button", nil, BuffFrame)
DebuffFrame = MOCK.NewObj("Frame", "DebuffFrame", UIParent)
DebuffFrame.auraFrames = { AuraButton(DebuffFrame) }
ns.Buffs.ApplySkin()
check("buff icons get a border (without tainting Blizzard buttons)",
	ns.Buffs.GetEdge(BuffFrame.auraFrames[1]) ~= nil
	and ns.Buffs.GetEdge(DebuffFrame.auraFrames[1]) ~= nil
	and rawget(BuffFrame.auraFrames[1], "SUIEdge") == nil)
MOCK.instanceType = "arena"
ns.Buffs.UpdateVisibility()
check("buffs hidden in arena", BuffFrame._alpha == 0 and BuffFrame.CollapseAndExpandButton._alpha == 0)
check("debuffs stay in arena by default", DebuffFrame._alpha == 1)
ns.db.buffs.debuffs = true
ns.Buffs.UpdateVisibility()
check("debuffs hidden when chosen", DebuffFrame._alpha == 0)
MOCK.instanceType = "none"
ns.Buffs.UpdateVisibility()
check("buffs back outside", BuffFrame._alpha == 1 and DebuffFrame._alpha == 1)
ns.db.buffs.debuffs = false
flushErrors("buffs")

for i = 1, 3 do
	local t = MOCK.NewObj("Button", "PaperDollSidebarTab" .. i, CharacterFrame)
	t.TabBg = MOCK.NewObj("Texture", nil, t); t.Hider = MOCK.NewObj("Texture", nil, t); t.Highlight = MOCK.NewObj("Texture", nil, t); t.Icon = MOCK.NewObj("Texture", nil, t)
	t.GetID = function() return i end
	t.IsEnabled = function() return true end
end
local panes = { MOCK.NewObj("Frame", nil, CharacterFrame), MOCK.NewObj("Frame", nil, CharacterFrame), MOCK.NewObj("Frame", nil, CharacterFrame) }
panes[2]:Hide(); panes[3]:Hide()
GetPaperDollSideBarFrame = function(i) return panes[i] end
PaperDollFrame.EquipmentManagerPane = MOCK.NewObj("Frame", nil, PaperDollFrame)
for _, k in ipairs({ "EquipSet", "SaveSet" }) do
	local b = MOCK.NewObj("Button", nil, PaperDollFrame.EquipmentManagerPane)
	b.Left, b.Middle, b.Right = MOCK.NewObj("Texture", nil, b), MOCK.NewObj("Texture", nil, b), MOCK.NewObj("Texture", nil, b)
	b.IsEnabled = function() return true end
	PaperDollFrame.EquipmentManagerPane[k] = b
end
ns.CharacterSheet.ApplySkin("Character")
check("sidebar tab flat", PaperDollSidebarTab1.SUIFlat ~= nil and PaperDollSidebarTab1.TabBg._alpha == 0 and PaperDollSidebarTab1.Hider._alpha == 0)
check("open tab gets the line", PaperDollSidebarTab1.SUILine:IsShown() and not PaperDollSidebarTab2.SUILine:IsShown())
local eq = PaperDollFrame.EquipmentManagerPane.EquipSet
check("equip button flat", eq.SUIFill ~= nil and eq.Left._alpha == 0 and eq.Middle._alpha == 0 and eq.Right._alpha == 0)
flushErrors("sidebar")

check("arena target border default", ns.db.arena.targetBorder == 3)
check("DR tracker gone", ns.PvPDR == nil and ns.db.arenaAssist.drSpells == nil)
local mig9 = { version = 8, queueInfo = { width = 300 }, arenaAssist = { dr = true, drSpells = {}, drPoint = {}, kickSize = 40 }, units = {} }
ns.Migrate(mig9)
check("migrate v9", mig9.queueInfo.width == 440 and mig9.arenaAssist.dr == nil and mig9.arenaAssist.drSpells == nil and mig9.arenaAssist.kickSize == 40)
flushErrors("0.32")
-- the queue time is attached to the next saved match of that bracket
StinkieUIDB.queueTrack["Stinkie-Tichondrius"].popped["3v3"] = { secs = 83, t = time() }
MOCK.instanceType, MOCK.bracket = "arena", "arena"
for _, sc in ipairs(MOCK.scores) do sc.stats = {} end
local before = #D.Archive().records
MOCK.Fire("PVP_MATCH_ACTIVE")
MOCK.Fire("PVP_MATCH_COMPLETE", 0, 312)
MOCK.Advance(1.1)
local qm = D.Get(#D.Archive().records)
check("match got its queue time", #D.Archive().records == before + 1 and qm and qm.queue == 83, tostring(qm and qm.queue))
MOCK.instanceType = "none"
H.Toggle("matches")
if StinkieUI_MatchHistory.clearFilters then
	StinkieUI_MatchHistory.clearFilters:GetScript("OnClick")(StinkieUI_MatchHistory.clearFilters)
end
local qcell
for _, r in ipairs(StinkieUI_MatchHistory.matches and StinkieUI_MatchHistory.matches.rows or {}) do if r.summary and r.summary.queue == 83 then qcell = r.cells[8]._text end end
check("queue column", qcell == "1:23", tostring(qcell))
H.Toggle("stats")
flushErrors("queue column")

---------------------------------------------------------------------------
-- 0.33
---------------------------------------------------------------------------
-- healer cross never on classes without a healing spec
local oldClass, oldPlayer = UnitClass, UnitIsPlayer
UnitIsPlayer = function() return true end
UnitClass = function() return "Mage", "MAGE", 8 end
check("mage can't heal", ns.CanHeal("nameplate1") == false)
UnitClass = function() return "Priest", "PRIEST", 5 end
check("priest can heal", ns.CanHeal("nameplate1") == true)
UnitClass = function() return { __secret = true }, { __secret = true }, 0 end
check("hidden class falls back to role sources", ns.CanHeal("nameplate1") == true)
UnitClass, UnitIsPlayer = oldClass, oldPlayer

-- queue: equal columns, N/A for unrated, unknown without a match
MOCK.instanceType = "none"
ns.db.queueInfo.hideInPvP = true
MOCK.queues = { { status = "queued", name = "Arena Skirmish", size = 2, rated = false, qt = "ARENASKIRMISH", waited = 5000, est = 30000 },
	{ status = "queued", name = "Arena", size = 3, rated = true, qt = "ARENA", waited = 65000, est = 120000 } }
StinkieUIDB.lastMMR["Stinkie-Tichondrius"]["3v3"] = { rating = 1864, t = 5 } -- a match with no MMR from the game
MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
local qrows = {}
for _, o in ipairs(MOCK.frames) do if o.cells and o._parent == ns.QueueInfo.holder then qrows[#qrows + 1] = o end end
local function rowText(r) local t = { r.label._text }; for _, c in ipairs(r.cells) do t[#t + 1] = c._text end; return table.concat(t, " | ") end
local all3 = {}
for _, r in ipairs(qrows) do if r:IsShown() then all3[#all3 + 1] = rowText(r) end end
local qj = table.concat(all3, " // ")
check("skirmish MMR N/A", qj:find("Skirmish | 0:05 | 0:30 | |cffaaaaaaN/A|r", 1, true), qj)
check("3v3 without MMR is N/A", qj:find("3v3 | 1:05 | 2:00 | |cffaaaaaaN/A|r", 1, true), qj)
MOCK.queues = {}
MOCK.Fire("UPDATE_BATTLEFIELD_STATUS")
flushErrors("queue 0.33")

-- recorder waits for the rating / MMR change
check("no changes yet", ns.MatchRecorder.HasChanges({ me = 1, players = { { rchg = 0, mmrchg = 0 } } }) == false)
check("has change", ns.MatchRecorder.HasChanges({ me = 1, players = { { rchg = 14, mmrchg = 0 } } }) == true)

-- arena DEAD / FEIGN
local af = ns.Arena.frames[1]
UnitIsFeignDeath = function() return false end
MOCK.dead = true
af.preview = nil
af.unit = "arena1"
af:PostUpdate()
check("arena dead text", af.Status:IsShown() and af.Status._text:find("DEAD"), af.Status._text)
UnitIsFeignDeath = function() return true end
af:PostUpdate()
check("arena feign text", af.Status._text:find("FEIGN"), af.Status._text)
MOCK.dead = false
UnitIsFeignDeath = function() return false end
af:PostUpdate()
check("arena status clears", not af.Status:IsShown())
flushErrors("arena status")

-- flag cap only on Warsong Gulch / Twin Peaks
check("kotmogu is the orb map", ns.BGEnemies.KOTMOGU == 998)
local oldInfo = GetInstanceInfo
GetInstanceInfo = function() return "Temple of Kotmogu", "pvp", 0, "", 10, 0, false, 998 end
check("kotmogu detected", ns.BGEnemies.IsKotmogu())
GetInstanceInfo = oldInfo

-- match stats: map + faction grouping, search narrows groups
check("map faction key", D.GROUP_BY.mapFaction({ map = "Warsong Gulch", side = "Horde" }) == "Warsong Gulch - Horde")
check("no faction in arena", D.GROUP_BY.mapFaction({ map = "Nagrand Arena" }) == nil)

-- vehicle exit keeps showing on a faded bar
MainMenuBarVehicleLeaveButton = MOCK.NewObj("Button", "MainMenuBarVehicleLeaveButton", UIParent)
local ign
MainMenuBarVehicleLeaveButton.SetIgnoreParentAlpha = function(_, v) ign = v end
ns.ActionBars.KeepVehicleExit()
check("vehicle exit ignores bar fade", ign == true)

-- unticking a bar the preset hides: the choice survives a reload
do
	check("preset does not auto-hide action bars", next(ns.defaults.actionBars.mouseover) == nil)
	local fakeDefaults = { actionBars = { mouseover = { MainActionBar = true, MultiBarLeft = true } } }
	local db = ns.CopyDefaults(fakeDefaults, { actionBars = { mouseover = { MainActionBar = false } } })
	check("unticked bar stays unticked after reload", db.actionBars.mouseover.MainActionBar == false)
	check("other default bars keep their default", db.actionBars.mouseover.MultiBarLeft == true)
end

-- lock buttons: the game's own setting
ns.ActionBars.SetButtonsLocked(true)
check("lock buttons on", ns.ActionBars.ButtonsLocked() == true and MOCK.cvars.lockActionBars == "1")
ns.ActionBars.SetButtonsLocked(false)
check("lock buttons off", ns.ActionBars.ButtonsLocked() == false and MOCK.cvars.lockActionBars == "0")

-- first / last / both
local Short = ns.ShortenName
check("name: both is untouched", Short("Stormwind Guard", "full") == "Stormwind Guard" and Short("Stormwind Guard") == "Stormwind Guard")
check("name: last", Short("Stormwind Guard", "last") == "Guard")
check("name: first", Short("Stormwind Guard", "first") == "Stormwind")
check("name: one word", Short("Stinkie", "last") == "Stinkie" and Short("Stinkie", "first") == "Stinkie")
check("name: title after comma", Short("Thrall, Warchief of the Horde", "last") == "Thrall")
check("name: stray spaces", Short("Lady Liadrin ", "last") == "Liadrin" and Short(" Lady Liadrin", "first") == "Lady")
check("name: accents", Short("Élan Vitàl", "last") == "Vitàl" and Short("Vitàl Élan", "first") == "Vitàl")
check("name: nothing to shorten", Short(nil, "last") == nil and Short("", "first") == "")
do
	local secret, old = {}, ns.issecret
	ns.issecret = function(v) return v == secret end
	check("name: secret passes through untouched", Short(secret, "last") == secret)
	ns.issecret = old
end
do
	local f = ns.UF.frames.player
	local oldUnitName, oldShown = UnitName, f.Name:IsShown()
	UnitName = function(u) if u == f.unit then return "Stormwind Guard" end return oldUnitName(u) end
	f.Name:SetShown(true)
	f.nameFormat = "full"
	ns.UF.UpdateName(f)
	check("unit frame: full name by default", f.Name:GetText() == "Stormwind Guard", f.Name:GetText())
	f.nameFormat = "last"
	ns.UF.UpdateName(f)
	check("unit frame: last name", f.Name:GetText() == "Guard", f.Name:GetText())
	f.nameFormat = "first"
	ns.UF.UpdateName(f)
	check("unit frame: first name", f.Name:GetText() == "Stormwind", f.Name:GetText())
	f.nameFormat = "full"
	UnitName = oldUnitName
	f.Name:SetShown(oldShown)
end

-- player frame level
do
	local f = ns.UF.frames.player
	local cfg = ns.db.units.player
	MOCK.unitLevels = { player = 90 }
	check("level off by default", cfg.showLevel == false and not f.Level:IsShown())
	cfg.showLevel = true
	ns.UF.Layout(f, cfg)
	ns.UF.UpdateLevel(f)
	check("level shows", f.Level:IsShown() and tostring(f.Level:GetText()) == "90", f.Level:GetText())
	MOCK.unitLevels.player = 91
	f:GetScript("OnEvent")(f, "UNIT_LEVEL", "player")
	check("level updates on ding", tostring(f.Level:GetText()) == "91", f.Level:GetText())
	cfg.showLevel = false
	ns.UF.Layout(f, cfg)
	check("level hides again", not f.Level:IsShown())
	-- every unit frame has one, and a boss reads ??
	local t = ns.UF.frames.target
	local tc = ns.db.units.target
	MOCK.unitLevels.target = -1
	tc.showLevel = true
	ns.UF.Layout(t, tc)
	ns.UF.UpdateLevel(t)
	check("boss level reads ??", t.Level:IsShown() and t.Level:GetText() == "??", t.Level:GetText())
	tc.showLevel = false
	ns.UF.Layout(t, tc)
	for _, key in ipairs({ "player", "target", "targettarget", "focus", "pet" }) do
		check(key .. " has the level option", ns.db.units[key].showLevel == false and ns.db.units[key].nameFormat == "full")
	end
	for _, key in ipairs({ "party", "arena", "partyTargets" }) do
		check(key .. " has the level option", ns.db[key].showLevel == false and ns.db[key].nameFormat == "full")
	end
end

-- party frames: the level comes first and the name follows it, both in the top corner
do
	local f = MOCK.NewObj("Frame", "PlaceNameFrame", UIParent)
	f.Name, f.Level = MOCK.NewObj("Frame", "PlaceName", f), MOCK.NewObj("Frame", "PlaceLevel", f)
	local levelAnchor, nameAnchor
	f.Level.SetPoint = function(_, p) levelAnchor = p end
	f.Name.SetPoint = function(_, p, rel) if p == "LEFT" or p == "TOPLEFT" then nameAnchor = { p, rel } end end
	f.Level:Show()
	ns.UF.PlaceNameTopLeft(f)
	check("level in the corner", levelAnchor == "TOPLEFT")
	check("name after the level", nameAnchor[1] == "LEFT" and nameAnchor[2] == f.Level)
	f.Level:Hide()
	ns.UF.PlaceNameTopLeft(f)
	check("name in the corner without level", nameAnchor[1] == "TOPLEFT" and nameAnchor[2] == f)
end

-- target markers
do
	local tex = MOCK.NewObj("Texture", "MarkerTex", UIParent)
	local set
	local oldIndex, oldSet = GetRaidTargetIndex, SetRaidTargetIconTexture
	SetRaidTargetIconTexture = function(_, i) set = i end
	GetRaidTargetIndex = function() return nil end
	tex:Show()
	ns.UpdateMarker(tex, "party1")
	check("no marker: hidden", not tex:IsShown())
	GetRaidTargetIndex = function() return 8 end
	ns.UpdateMarker(tex, "party1")
	check("marker shown", tex:IsShown() and set == 8, set)
	-- a secret index goes straight to the setter; a refusal keeps it hidden
	local secret, oldSecret = {}, ns.issecret
	GetRaidTargetIndex = function() return secret end
	ns.issecret = function(v) return v == secret end
	ns.UpdateMarker(tex, "party1")
	check("secret marker reaches the setter", tex:IsShown() and set == secret)
	SetRaidTargetIconTexture = function() error("refused") end
	ns.UpdateMarker(tex, "party1")
	check("refused marker stays hidden", not tex:IsShown())
	ns.issecret = oldSecret
	GetRaidTargetIndex, SetRaidTargetIconTexture = oldIndex, oldSet
	check("marker defaults", ns.db.nameplates.marker == true and ns.db.party.marker == false)
end

-- keybinds off: shown only on the bar under the mouse
do
	local AB, cfg = ns.ActionBars, ns.db.actionBars
	local function Button(bar)
		local b = MOCK.NewObj("Button", nil, bar)
		b.HotKey = MOCK.NewObj("FontString", nil, b)
		return b
	end
	local hovered = false
	local bar = MOCK.NewObj("Frame", "MultiBar7", UIParent)
	bar.actionButtons = { Button(bar), Button(bar) }
	bar.IsMouseOver = function() return hovered end
	_G.MultiBar7 = bar
	local key = bar.actionButtons[1].HotKey
	local oldHot, oldHover = cfg.hotkeys, cfg.hotkeysHover
	key:SetAlpha(0)
	cfg.hotkeys, cfg.hotkeysHover = false, false
	hovered = true
	AB.UpdateHotkeyHover()
	check("hover option off: keybinds stay hidden", key:GetAlpha() == 0)
	cfg.hotkeysHover = true
	AB.UpdateHotkeyHover()
	check("hovering shows the bar's keybinds", key:GetAlpha() == 1 and bar.actionButtons[2].HotKey:GetAlpha() == 1)
	hovered = false
	AB.UpdateHotkeyHover()
	check("leaving hides them", key:GetAlpha() == 0)
	hovered = true
	AB.UpdateHotkeyHover()
	AB.SkinBar(bar) -- a reskin hides them again; the next tick has to bring them back
	check("reskin hides keybinds", key:GetAlpha() == 0)
	AB.UpdateHotkeyHover()
	check("still hovering after a reskin", key:GetAlpha() == 1)
	cfg.hotkeys = true
	hovered = false
	AB.SkinBar(bar)
	AB.UpdateHotkeyHover()
	check("keybinds on: hover changes nothing", key:GetAlpha() == 1)
	cfg.hotkeys, cfg.hotkeysHover = oldHot, oldHover
	_G.MultiBar7 = nil
end

-- quest marker: follows Blizzard's tracked spot, and stands in for its diamond
do
	local QA, c = ns.QuestArrow, ns.db.misc.questArrow
	local pi = math.pi
	local function near(a, b) return math.abs(a - b) < 0.0001 end
	c.enabled = false
	QA:Refresh()
	check("marker can be off", not QA.holder:IsShown())
	-- textures rotate counter-clockwise from up
	check("off screen above", near(QA.EdgeRotation(100, 200, 100, 100), 0))
	check("off screen to the right", near(QA.EdgeRotation(200, 100, 100, 100), -pi / 2))
	check("off screen to the left", near(QA.EdgeRotation(0, 100, 100, 100), pi / 2))
	check("off screen below", near(math.abs(QA.EdgeRotation(100, 0, 100, 100)), pi))

	do
		local x, y = QA.EdgePosition(250, 0, 900, 480)
		check("edge: straight out to the side", near(x, 900) and near(y, 0), x)
		x, y = QA.EdgePosition(-250, 0, 900, 480)
		check("edge: the left side too", near(x, -900) and near(y, 0), x)
		x, y = QA.EdgePosition(0, 100, 900, 480)
		check("edge: straight up", near(x, 0) and near(y, 480), y)
		x, y = QA.EdgePosition(100, 100, 900, 480)
		check("edge: a corner stops at the nearer edge", near(x, 480) and near(y, 480), x)
		x, y = QA.EdgePosition(0, 0, 900, 480)
		check("edge: nothing to go on", x == 0 and y == 0)
	end
	check("close up: full size", near(QA.DistanceScale(0), 1) and near(QA.DistanceScale(50), 1))
	check("far away: smallest", near(QA.DistanceScale(1000), 0.6) and near(QA.DistanceScale(5000), 0.6))
	check("in between: on the way down", near(QA.DistanceScale(525), 0.8))

	local saved = {}
	local function stub(name, v) saved[name] = _G[name] == nil and false or _G[name]; _G[name] = v end
	local nav, clamped, distance, kind, quest = true, false, 42.4, 1, 77
	local validScreen, navState = true, 2
	stub("C_Navigation", {
		GetFrame = function() return nav end,
		WasClampedToScreen = function() return clamped end,
		GetDistance = function() return distance end,
		HasValidScreenPosition = function() return validScreen end,
		GetTargetState = function() return navState end,
	})
	stub("C_SuperTrack", {
		GetHighestPrioritySuperTrackingType = function() return kind end,
		GetSuperTrackedQuestID = function() return quest end,
	})
	local inArea, questDone = false, false
	stub("C_QuestLog", {
		GetTitleForQuestID = function(id) return "Quest " .. id end,
		IsComplete = function() return questDone end,
	})
	stub("C_Minimap", { IsInsideQuestBlob = function() return inArea end })
	local oldType = Enum.SuperTrackingType
	Enum.SuperTrackingType = { Quest = 1, Corpse = 5 }
	local oldState = Enum.NavigationState
	Enum.NavigationState = { Invalid = 0, Occluded = 1, InRange = 2, Disabled = 3 }
	local blizzard = MOCK.NewObj("Frame", "SuperTrackedFrame", UIParent)
	blizzard.Icon = MOCK.NewObj("Texture", nil, blizzard)
	blizzard.Arrow = MOCK.NewObj("Texture", nil, blizzard)
	blizzard.DistanceText = MOCK.NewObj("FontString", nil, blizzard)
	blizzard.GetCenter = function() return 900, 100 end
	stub("SuperTrackedFrame", blizzard)
	local oldWorld = WorldFrame
	WorldFrame = { GetCenter = function() return 500, 100 end }
	local oldScale = UIParent.GetEffectiveScale
	UIParent.GetEffectiveScale = function() return 1 end
	local oldWidth, oldHeight = UIParent.GetWidth, UIParent.GetHeight
	UIParent.GetWidth = function() return 1000 end
	UIParent.GetHeight = function() return 600 end
	local h = QA.holder
	local turned
	h.Arrow.SetRotation = function(_, r) turned = r end

	QA.Update()
	check("off: Blizzard's diamond stays", blizzard.Icon:GetAlpha() == 1 and not h:IsShown())

	c.enabled = true
	ns:Refresh(); MOCK.Advance(0.2)
	check("marker shows", h:IsShown())
	check("Blizzard's diamond hidden", blizzard.Icon:GetAlpha() == 0 and blizzard.DistanceText:GetAlpha() == 0 and blizzard.Arrow:GetAlpha() == 0)
	check("marker shows yards", h.Distance:GetText() == "42 yd", h.Distance:GetText())
	-- the plate follows the navigation frame itself: Blizzard's marker frame jumps to a small oval
	-- near the middle of the screen as the spot goes off screen
	do
		local anchor
		h.SetPoint = function(_, _, rel) anchor = rel end
		QA.clamped = nil
		QA.Update()
		check("marker follows the navigation frame", anchor == true and anchor ~= blizzard)
		-- going off screen is picked up on the very next frame, not the next tick
		QA.sinceUpdate = 0
		clamped = true
		h.Plate:Show()
		QA.onUpdate(h, 0.001)
		check("off screen is seen straight away", not h.Plate:IsShown())
		clamped = false
		QA.onUpdate(h, 0.001)
		check("back on screen straight away", h.Plate:IsShown())
		validScreen = false
		QA.onUpdate(h, 0.001)
		check("no screen position hides it straight away", h:GetAlpha() == 0)
		validScreen = true
		QA.onUpdate(h, 0.001)
		-- a replaced navigation frame gets anchored again
		local replaced = {}
		nav = replaced
		anchor = nil
		QA.Update()
		check("a new navigation frame is followed", anchor == replaced)
		nav = true
		QA.Update()
		h.SetPoint = nil
	end

	-- the name on top, the distance centered on its own line under it
	do
		local point, rel
		h.Distance.SetPoint = function(_, p, r) point, rel = p, r end
		c.showName = true
		QA.clamped = nil
		QA.Update()
		check("distance sits at the bottom of the plate", point == "BOTTOM" and rel == h.Plate, tostring(point))
		check("the plate is two lines tall", h.Plate:GetHeight() > c.textStyle.size * 2, h.Plate:GetHeight())
		c.showName = false
		QA.clamped = nil
		QA.Update()
		check("no name: one line, distance in the middle", point == "CENTER" and h.Plate:GetHeight() < c.textStyle.size * 2)
		c.showName = ns.defaults.misc.questArrow.showName
		QA.clamped = nil
		QA.Update()
		h.Distance.SetPoint = nil
	end

	-- raised off the spot on screen, but not at the screen edge
	local raised
	h.SetPoint = function(_, _, _, _, _, y) raised = y end
	c.height = 90
	ns:Refresh(); MOCK.Advance(0.2)
	check("height setting raises the marker", raised == 90, raised)
	clamped = true
	QA.Update()
	check("edge arrow isn't raised", raised == 0, raised)
	-- Blizzard has it 400 right of center; it goes out to 60 from the 1000 wide screen edge
	local atX
	h.SetPoint = function(_, _, _, _, x) atX = x end
	c.edgeMargin = 60
	QA.Update()
	check("edge arrow sits near the screen edge", near(atX, 440), atX)
	c.edgeMargin = 200
	QA.Update()
	check("edge gap is a setting", near(atX, 300), atX)
	c.edgeMargin = ns.defaults.misc.questArrow.edgeMargin
	-- dead center says nothing about direction: the arrow stays where it was
	do
		local oldCenter = blizzard.GetCenter
		blizzard.GetCenter = function() return 500, 100 end
		atX = nil
		QA.UpdateEdge()
		check("dead center doesn't move the arrow", atX == nil, atX)
		blizzard.GetCenter = oldCenter
	end
	h.SetPoint = function(_, _, _, _, _, y) raised = y end
	clamped = false
	QA.Update()
	check("raised again back on screen", raised == 90, raised)
	h.SetPoint = nil
	c.height = ns.defaults.misc.questArrow.height
	local scaled
	h.SetScale = function(_, s) scaled = s end
	distance = 1000
	QA.Update()
	check("far away: the marker shrinks", near(scaled, 0.6), scaled)
	clamped = true
	QA.Update()
	check("off screen: the arrow stays full size", scaled == 1, scaled)
	clamped = false
	distance = 42.4
	QA.Update()
	check("close up: full size again", near(scaled, 1), scaled)
	h.SetScale = nil
	check("marker names the quest", h.Name:GetText() == "Quest 77", h.Name:GetText())
	check("on screen: plate with the arrow pointing down", h.Plate:IsShown() and near(turned, pi))

	check("yards draw above the plate", h.Distance:GetParent() == h.TextLayer)
	blizzard:SetAlpha(0.2) -- Blizzard's fade near the mouse
	QA.Update()
	check("the mouse doesn't fade the marker", h:GetAlpha() == 1)
	blizzard:SetAlpha(1)
	navState = 1
	QA.Update()
	check("something in the way dims it", h:GetAlpha() == 0.6)
	clamped = true
	QA.Update()
	check("the edge arrow stays bright", h:GetAlpha() == 1)
	clamped = false
	navState = 0
	QA.Update()
	check("invalid state with a screen position: still shown", h:GetAlpha() == 1)
	navState = 3
	QA.Update()
	check("disabled: hidden", h:GetAlpha() == 0)
	navState = 2
	validScreen = false
	QA.Update()
	check("no screen position: hidden", h:GetAlpha() == 0)
	validScreen = true
	QA.Update()

	clamped = true
	QA.Update()
	check("off screen: arrow only", not h.Plate:IsShown())
	check("off screen: arrow points the way", near(turned, -pi / 2), turned)
	check("off screen: yards stay", h.Distance:GetText() == "42 yd")
	clamped = false
	QA.Update()
	check("back on screen", h.Plate:IsShown() and near(turned, pi))

	quest = 88
	QA.Update()
	check("a new tracked quest is picked up", h.Name:GetText() == "Quest 88")

	-- close to an unfinished objective the point swings about, so it hides
	distance = 25
	QA.Update()
	check("close to an objective: marker gone", not h:IsShown())
	questDone = true
	QA.Update()
	check("close to a turn-in: marker stays", h:IsShown())
	questDone = false
	c.hideYards = 0
	QA.Update()
	check("close range hiding can be off", h:IsShown())
	c.hideYards = ns.defaults.misc.questArrow.hideYards
	distance = 42.4
	QA.Update()

	-- a blip from the game doesn't flash anything: a change has to hold first
	do
		local oldTime, t = GetTime, 500
		GetTime = function() return t end
		QA.Update()
		check("settle: marker up to start", h:IsShown() and blizzard.Icon:GetAlpha() == 0)
		nav = nil
		QA.Update(true)
		check("a blip leaves the marker up", h:IsShown())
		check("a blip doesn't show Blizzard's diamond", blizzard.Icon:GetAlpha() == 0)
		nav = true
		t = 500.2
		QA.Update(true)
		check("after the blip nothing changed", h:IsShown() and blizzard.Icon:GetAlpha() == 0)
		nav = nil
		t = 500.3
		QA.Update(true)
		t = 500.6
		QA.Update(true)
		check("still early", h:IsShown())
		t = 500.8
		QA.Update(true)
		check("a change that holds goes through", not h:IsShown() and blizzard.Icon:GetAlpha() == 1)
		nav = true
		t = 501
		QA.Update(true)
		check("coming back holds too", not h:IsShown())
		t = 501.5
		QA.Update(true)
		check("back once it holds", h:IsShown() and blizzard.Icon:GetAlpha() == 0)
		GetTime = oldTime
	end

	-- in the quest area with things left to find: nothing to point at
	inArea = true
	QA.Update()
	check("in the quest area: marker gone", not h:IsShown())
	check("in the quest area: Blizzard's diamond stays hidden too", blizzard.Icon:GetAlpha() == 0)
	questDone = true
	QA.Update()
	check("finished quest: still points at the turn-in", h:IsShown())
	questDone = false
	inArea = false
	QA.Update()
	check("leaving the area: marker back", h:IsShown())
	C_Minimap = {}
	QA.Update()
	check("a client without the area check: marker stays", h:IsShown())
	C_Minimap = { IsInsideQuestBlob = function() return inArea end }

	-- dead: your corpse, even where a quest area would hide the marker
	kind = 5
	inArea = true
	QA.Update()
	check("corpse: marker shows", h:IsShown() and blizzard.Icon:GetAlpha() == 0)
	check("corpse: named", h.Name:GetText() == "Your corpse", h.Name:GetText())
	distance = nil
	QA.Update()
	check("corpse without distance: marker shows, no yards", h:IsShown() and h.Distance:GetText() == "", h.Distance:GetText())
	kind = 1
	inArea = false
	QA.Update()
	check("quest without distance: marker shows, no yards", h:IsShown() and h.Distance:GetText() == "", h.Distance:GetText())
	check("alive again: back to the quest", h.Name:GetText() == "Quest 88", h.Name:GetText())
	distance = 42.4
	QA.Update()

	-- a map pin or anything else: Blizzard's own marker comes back
	kind = 2
	QA.Update()
	check("not a quest: marker gone", not h:IsShown() and blizzard.Icon:GetAlpha() == 1)
	kind = 1
	nav = nil
	QA.Update()
	check("nothing to navigate to: marker gone", not h:IsShown() and blizzard.Icon:GetAlpha() == 1)
	nav = true
	quest = 0
	QA.Update()
	check("no quest tracked: marker gone", not h:IsShown())
	quest = 77

	c.enabled = false
	ns:Refresh(); MOCK.Advance(0.2)
	check("turned off: Blizzard's diamond back", not h:IsShown() and blizzard.Icon:GetAlpha() == 1)

	-- /stinkie quest reports each step
	do
		local lines, oldPrint = {}, ns.Print
		ns.Print = function(_, m) lines[#lines + 1] = m end
		quest = 77
		QA.Debug()
		ns.Print = oldPrint
		local text = table.concat(lines, "\n")
		check("debug names the tracked quest", text:find("tracked quest: 77", 1, true) ~= nil, text)
		check("debug reports navigation", text:find("navigation frame: true", 1, true) ~= nil, text)
		check("debug reports the marker", text:find("marker shown", 1, true) ~= nil, text)
	end

	-- a client without Blizzard's frame
	SuperTrackedFrame = nil
	QA.Update()
	check("no Blizzard frame: nothing breaks", true)

	Enum.SuperTrackingType = oldType
	Enum.NavigationState = oldState
	WorldFrame = oldWorld
	UIParent.GetEffectiveScale = oldScale
	UIParent.GetWidth, UIParent.GetHeight = oldWidth, oldHeight
	h.Arrow.SetRotation = nil
	QA.blizzardShown, QA.clamped, QA.target, QA.state, QA.pending, QA.nav = nil, nil, nil, nil, nil, nil
	for k, v in pairs(saved) do _G[k] = v or nil end
end
flushErrors("quest arrow")

-- swing timers: Blizzard's bars restyled, and clients without them are fine
do
	local ST = ns.SwingTimers
	ST.SkinAll() -- no such frames here: nothing to do, nothing breaks
	check("no swing timers: no error", true)
	local function Tex(parent) return MOCK.NewObj("Texture", nil, parent) end
	local function Bar(name)
		local f = MOCK.NewObj("Frame", name, UIParent)
		f.Background, f.Border = Tex(f), Tex(f)
		f.StatusBar = MOCK.NewObj("StatusBar", nil, f)
		local b = f.StatusBar
		b.Pip, b.TypeLabelShadow = Tex(b), Tex(b)
		b.TypeLabel, b.TimeLabel = MOCK.NewObj("FontString", nil, b), MOCK.NewObj("FontString", nil, b)
		local colors = {}
		b.TimeLabel.SetTextColor = function(_, r, g, bl) colors.time = { r, g, bl } end
		b.SetStatusBarColor = function(_, r, g, bl) colors.bar = { r, g, bl } end
		b.GetStatusBarTexture = function() return b.fill end
		b.fill = Tex(b)
		f.colors = colors
		f.outOfRange = false
		f.IsOutOfRange = function(self) return self.outOfRange end
		f.ApplyRangePresentation = function() end
		f.HasSwingTimer = function(self) return self.swinging == true end
		f.ResetSwingTimer = function(self) self.swinging = true end
		f.ClearSwingTimer = function(self) self.swinging = nil end
		f.SetIsInEditMode = function(self, on) self.isInEditMode = on end
		return f
	end
	local main, off, ranged = Bar("SwingTimerMainHandFrame"), Bar("SwingTimerOffHandFrame"), Bar("SwingTimerRangedFrame")
	_G.SwingTimerMainHandFrame, _G.SwingTimerOffHandFrame, _G.SwingTimerRangedFrame = main, off, ranged
	local cfg = ns.db.swingTimers
	cfg.enabled = false
	ST.SkinAll()
	check("swing timers: off leaves Blizzard's look", not ST.IsSkinned(main))
	cfg.enabled = true
	ST.SkinAll()
	check("all three skinned", ST.IsSkinned(main) and ST.IsSkinned(off) and ST.IsSkinned(ranged))
	check("melee color", main.colors.bar[1] == cfg.mainColor[1] and main.colors.bar[3] == cfg.mainColor[3])
	check("off-hand color", off.colors.bar[1] == cfg.offColor[1])
	check("ranged color", ranged.colors.bar[1] == cfg.rangedColor[1])
	check("flat border (taint-free, no fields written on Blizzard frame)", main.SUISwingSkin == nil and main.SUIBorder == nil)
	check("label shadow gone", main.StatusBar.TypeLabelShadow:GetAlpha() == 0)
	-- Blizzard's own range update can't undo the look: text color follows, red stays red
	cfg.textStyle.color = { 0.1, 0.2, 0.3 }
	main.colors.time = nil
	main:ApplyRangePresentation()
	check("text color survives Blizzard's update", main.colors.time and main.colors.time[1] == 0.1, main.colors.time)
	main.outOfRange = true
	main.colors.time = nil
	main:ApplyRangePresentation()
	check("out of range keeps Blizzard's red", main.colors.time == nil)
	main.outOfRange = false
	cfg.textStyle.color = { 1, 1, 1 }
	cfg.showTime = false
	ST:Refresh()
	check("time can be hidden", main.StatusBar.TimeLabel:GetAlpha() == 0)
	cfg.showTime = true
	ST:Refresh()
	check("time comes back", main.StatusBar.TimeLabel:GetAlpha() == 1)
	-- Blizzard's addon loading after ours is picked up
	local late = Bar("SwingTimerRangedFrame")
	_G.SwingTimerRangedFrame = late
	ST.SkinAll()
	check("late bar skinned", ST.IsSkinned(late))
	_G.SwingTimerRangedFrame = ranged

	-- only show while attacking
	cfg.hideIdle = false
	ST:Refresh()
	check("idle hiding off shows the bars", main:GetAlpha() == 1)
	cfg.hideIdle = true
	ST:Refresh()
	check("idle: all hidden", main:GetAlpha() == 0 and off:GetAlpha() == 0 and ranged:GetAlpha() == 0)
	MOCK.Fire("PLAYER_ENTER_COMBAT")
	check("auto attack shows melee bars only", main:GetAlpha() == 1 and off:GetAlpha() == 1 and ranged:GetAlpha() == 0)
	MOCK.Fire("PLAYER_LEAVE_COMBAT")
	check("auto attack off hides them", main:GetAlpha() == 0)
	MOCK.Fire("START_AUTOREPEAT_SPELL")
	check("auto shot shows the ranged bar only", ranged:GetAlpha() == 1 and main:GetAlpha() == 0)
	MOCK.Fire("STOP_AUTOREPEAT_SPELL")
	main:ResetSwingTimer()
	check("a swing under way stays visible", main:GetAlpha() == 1)
	main:ClearSwingTimer()
	check("hides when that swing ends", main:GetAlpha() == 0)
	ranged:SetIsInEditMode(true)
	check("Edit Mode always sees it", ranged:GetAlpha() == 1)
	ranged:SetIsInEditMode(false)
	check("back to hidden after Edit Mode", ranged:GetAlpha() == 0)
	-- with the flat look off, the option still works
	cfg.enabled = false
	ST.SkinAll()
	check("idle hiding without the flat look", main:GetAlpha() == 0)
	cfg.enabled, cfg.hideIdle = true, false
	ST:Refresh()
	check("option off shows them again", main:GetAlpha() == 1 and ranged:GetAlpha() == 1)
	_G.SwingTimerMainHandFrame, _G.SwingTimerOffHandFrame, _G.SwingTimerRangedFrame = nil, nil, nil
end

-- healing numbers: the game's switch, on whichever name this client has
do
	local DT, c = ns.DamageText, ns.db.damageText
	local old, set = C_CVar, {}
	local have = { floatingCombatTextCombatHealing_v2 = "0" }
	C_CVar = { GetCVar = function(n) return have[n] end, SetCVar = function(n, v) set[n] = v end, GetCVarDefault = function() return "1" end }
	check("healing numbers on by default", c.healing == true)
	DT.Apply()
	check("healing switched on", set.floatingCombatTextCombatHealing_v2 == "1")
	check("a name this client lacks is left alone", set.floatingCombatTextCombatHealing == nil)
	c.healing = false
	DT.Apply()
	check("healing switched off", set.floatingCombatTextCombatHealing_v2 == "0")
	c.healing = true
	c.enabled = false
	DT.Apply()
	check("healing doesn't depend on the size and position switch", set.floatingCombatTextCombatHealing_v2 == "1")
	c.enabled = true
	C_CVar = old
end

-- ally buffs: all of them, or only yours
do
	local BG, c = ns.BGEnemies, ns.db.bgAllies
	local A, E = BG.allies, BG.enemies
	c.buffs, c.buffsMine = false, false
	check("all buffs filter", BG.BuffFilter(c) == "HELPFUL")
	c.buffsMine = true
	check("my buffs filter", BG.BuffFilter(c) == "HELPFUL|PLAYER")
	c.buffsMine = false
	check("enemies get no buffs", E.rows[1].Buffs == nil and ns.db.bgEnemies.buffs == nil)
	local row = A.rows[1]
	check("ally rows have buffs", row.Buffs ~= nil)
	local unit, enabled, filter, max
	local b = row.Buffs
	b.SetUnit = function(_, u) unit = u end
	b.GetUnit = function() return unit end
	b.SetEnabled = function(_, on) enabled = on end
	b.SetAuraGroupFilterString = function(_, _, f) filter = f end
	b.SetAuraGroupMaxFrameCount = function(_, _, n) max = n end
	b.UpdateAllAuras = function() end

	row.unit = "raid3"
	A:UpdateBuffs(row)
	check("off: nothing watched", enabled == false)
	c.buffs = true
	A:LayoutRow(row)
	check("on: watches the ally", enabled == true and unit == "raid3", unit)
	check("on: icons shown", b:IsShown())
	check("buff count applied", max == c.buffMax, max)
	c.buffsMine = true
	A:LayoutRow(row)
	check("only mine changes the filter live", filter == "HELPFUL|PLAYER", filter)
	row.preview = true
	A:UpdateBuffs(row)
	check("test mode: your own buffs", unit == "player")
	row.preview = nil
	row.unit = nil
	A:UpdateBuffs(row)
	check("unbound row watches nobody", enabled == false)
	c.buffs, c.buffsMine = false, false
	A:LayoutRow(row)
	check("off again: icons hidden", not b:IsShown())
end
flushErrors("ally buffs")

-- teammates' rows are that player to the game (mouseover macros), and your Atonement on them
do
	local BG, c = ns.BGEnemies, ns.db.bgAllies
	local A, E = BG.allies, BG.enemies
	local row, erow = A.rows[1], E.rows[1]
	local e = { fullName = "Healbot-Realm", baseName = "Healbot", classToken = "PRIEST" }
	local oldEntry, oldEEntry = row.entry, erow.entry
	A:FillRow(row, e)
	check("a teammate's row is that player, by name", row:GetAttribute("unit") == "Healbot-Realm" and row:GetAttribute("macrotext1") == "/targetexact Healbot-Realm")
	E:FillRow(erow, { fullName = "Foe-Realm", baseName = "Foe", classToken = "MAGE" })
	check("an enemy's row has no unit: click to target only", erow:GetAttribute("unit") == nil and erow:GetAttribute("macrotext1") == "/targetexact Foe-Realm")
	row.entry, erow.entry = oldEntry, oldEEntry
	row:SetAttribute("unit", nil)

	check("Atonement: on by default, in the middle, sized to the row", c.atonement == true and c.atonementSize == 0 and c.atonementAnchor == "CENTER"
		and c.atonementX == 0 and c.atonementY == 0)
	check("only the Atonement buff", BG.ATONEMENT[194384] == true)
	check("size: fits the row, or your own", BG.AtonementSize({ height = 20, atonementSize = 0 }) == 16 and BG.AtonementSize({ height = 20, atonementSize = 30 }) == 30)
	local function pt(t) local p, x, y = BG.AtonementPoint(t); return p .. " " .. x .. " " .. y end
	check("middle of the row", pt({ height = 20, atonementSize = 0, atonementAnchor = "CENTER" }) == "TOP -8 -2")
	check("left and right, moved by X / Y", pt({ height = 20, atonementSize = 10, atonementAnchor = "LEFT", atonementX = 3, atonementY = 1 }) == "TOPLEFT 5 -4"
		and pt({ height = 20, atonementSize = 10, atonementAnchor = "RIGHT" }) == "TOPRIGHT -12 -5")
	local oldPriest = BG.IsPriest
	check("the mock player is no Priest", BG.IsPriest() == false)
	A:LayoutRow(row)
	check("not a Priest: no icon is even made", row.Atonement == nil)
	BG.IsPriest = function() return true end
	A:LayoutRow(row)
	local a = row.Atonement
	check("a Priest: the row gets one", a ~= nil and a:IsShown())
	check("enemy rows never do", (E:LayoutRow(erow) or true) and erow.Atonement == nil)
	local unit, enabled
	a.SetUnit = function(_, u) unit = u end
	a.GetUnit = function() return unit end
	a.SetEnabled = function(_, on) enabled = on end
	a.UpdateAllAuras = function() end
	row.unit = "raid4"
	A:UpdateBuffs(row)
	check("it watches that teammate, with buffs off", c.buffs == false and enabled == true and unit == "raid4", unit)
	c.atonement = false
	A:LayoutRow(row)
	check("off: hidden and watching nobody", not a:IsShown() and enabled == false)
	c.atonement = true
	row.unit = nil
	A:LayoutRow(row)
	check("an unbound row watches nobody", enabled == false and a:IsShown())
	BG.IsPriest = oldPriest
	A:LayoutRow(row)
end
flushErrors("ally mouseover and atonement")

-- /rl reloads
do
	local old, reloaded = ReloadUI, false
	ReloadUI = function() reloaded = true end
	check("/rl registered", SLASH_STINKIERELOAD1 == "/rl")
	SlashCmdList.STINKIERELOAD("")
	check("/rl reloads", reloaded)
	ReloadUI = old
end

-- window skins: side tabs keep their icon, text tabs lose all their art
do
	local SK = ns.Skins
	local function Tab(name, parent, side)
		local t = MOCK.NewObj("Button", name, parent)
		_G[name] = t
		t.Art = MOCK.NewObj("Texture", nil, t)
		local regions = { t.Art }
		if side then
			t.Icon = MOCK.NewObj("Texture", nil, t)
			t.SelectedTexture = MOCK.NewObj("Texture", nil, t)
			regions[2], regions[3] = t.Icon, t.SelectedTexture
			t.SetChecked = function() end
		end
		t.GetRegions = function() return unpack(regions) end
		return t
	end
	local window = MOCK.NewObj("Frame", "SkinTestWindow", UIParent)
	_G.SkinTestWindow = window
	local side = Tab("SkinTestTab1", window, true)
	local text = Tab("SkinTestTab2", window, false)
	side.Icon:SetAlpha(1)
	SK.SkinWindow({ key = "collections", frame = "SkinTestWindow", tabs = "SkinTestTab%d" })
	check("side tab keeps its icon", side.Icon:GetAlpha() == 1, side.Icon:GetAlpha())
	check("side tab art is hidden", side.Art:GetAlpha() == 0 and side.SelectedTexture:GetAlpha() == 0)
	check("text tab art is hidden", text.Art:GetAlpha() == 0)
	local painted
	side.SUIFlat.tex.SetColorTexture = function(_, _, _, _, a) painted = a end
	side:SetChecked(true)
	check("selected side tab fills solid", painted == 1, painted)
	side:SetChecked(false)
	check("unselected side tab goes back", painted == ns.db.character.tabAlpha, painted)
	_G.SkinTestWindow, _G.SkinTestTab1, _G.SkinTestTab2 = nil, nil, nil
end
flushErrors("side tabs")

-- healing you receive: the game's scrolling text setting
do
	local DT = ns.DamageText
	DT.SetScrollingText(true)
	check("scrolling text on", DT.ScrollingText() == true and MOCK.cvars.enableFloatingCombatText == "1")
	DT.SetScrollingText(false)
	check("scrolling text off", DT.ScrollingText() == false and MOCK.cvars.enableFloatingCombatText == "0")
end

-- party targets sit on their own party frame
do
	local PT, c = ns.PartyTargets, ns.db.partyTargets
	local oldParty = ns.Party.frames
	local mine, first = { unit = "player" }, { unit = "party1" }
	ns.Party.frames = { first, mine }
	check("my target goes on my frame", PT.PartyFrameFor({ unit = "target" }) == mine)
	check("a party target goes on that member", PT.PartyFrameFor({ unit = "party1target" }) == first)
	check("no frame for that member", PT.PartyFrameFor({ unit = "party3target" }) == nil)
	check("attaching is off by default", c.attachAbove == false)

	local f = PT.frames[1]
	local placed
	local oldSet = f.SetPoint
	f.SetPoint = function(_, p, rel, _, _, y) placed = { p, rel, y } end
	local oldEnabled = c.enabled
	c.attachAbove, c.attachGap = true, 5
	ns.Party.frames = { { unit = f.unit:match("^(party%d)target$") } }
	local partyFrame = ns.Party.frames[1]
	PT:Refresh()
	check("row sits on its party frame", placed[1] == "BOTTOMLEFT" and placed[2] == partyFrame and placed[3] == 5)
	check("attached rows have no mover", PT.holder.SUIActive == false)
	c.attachAbove, c.attachGap = false, 3
	PT:Refresh()
	check("back to its own position", placed[2] == PT.holder, placed[2])
	check("mover back", PT.holder.SUIActive == true)
	f.SetPoint = oldSet
	c.enabled = oldEnabled
	ns.Party.frames = oldParty
end

-- the bar behind the zone name, on either client
do
	local MM, c = ns.MinimapSkin, ns.db.minimap
	local old, oldHide = MinimapCluster, c.hideHeaderArt
	local function Tex() return MOCK.NewObj("Texture", nil, UIParent) end
	-- retail 12.1.5: BorderTop directly on the cluster
	MinimapCluster = { BorderTop = Tex() }
	c.hideHeaderArt = true
	MM.ApplyHeaderArt()
	check("retail 12.1.5 bar hidden", MinimapCluster.BorderTop:GetAlpha() == 0)
	c.hideHeaderArt = false
	MM.ApplyHeaderArt()
	check("retail 12.1.5 bar back", MinimapCluster.BorderTop:GetAlpha() == 1)
	-- retail 12.1.7: BorderTop moved onto ZoneTextButton
	local zone1217 = { BorderTop = Tex() }
	MinimapCluster = { ZoneTextButton = zone1217 }
	c.hideHeaderArt = true
	MM.ApplyHeaderArt()
	check("retail 12.1.7 bar hidden", zone1217.BorderTop:GetAlpha() == 0)
	c.hideHeaderArt = false
	MM.ApplyHeaderArt()
	check("retail 12.1.7 bar back", zone1217.BorderTop:GetAlpha() == 1)
	-- WoW Forever: the zone button's art, relit by Blizzard on hover
	local zone = { StateTexture = Tex(), AddTexture = Tex() }
	zone.OnButtonStateChanged = function(self) self.AddTexture:SetAlpha(0.1) end
	MinimapCluster = { ZoneTextButton = zone }
	c.hideHeaderArt = true
	MM.ApplyHeaderArt()
	check("Forever bar hidden", zone.StateTexture:GetAlpha() == 0)
	zone:OnButtonStateChanged()
	check("Forever bar stays hidden on hover", zone.AddTexture:GetAlpha() == 0)
	c.hideHeaderArt = false
	MM.ApplyHeaderArt()
	check("Forever bar back", zone.StateTexture:GetAlpha() == 1)
	zone:OnButtonStateChanged()
	check("Forever hover works again", zone.AddTexture:GetAlpha() == 0.1)
	MinimapCluster, c.hideHeaderArt = old, oldHide
end
do
	local MM, c = ns.MinimapSkin, ns.db.minimap
	local oldBD, oldButtons, oldMM = _G.MinimapBackdrop, c.buttons, Minimap
	local promo = MOCK.NewObj("Button", nil, UIParent)
	_G.MinimapBackdrop = { ExternalEventURLButton = promo }
	Minimap = MOCK.NewObj("Frame", "MinimapBtnTest", UIParent)
	c.buttons = "hide"
	MM:UpdateButtons()
	check("12.1.7 event button hidden", promo:GetAlpha() == 0)
	c.buttons = "show"
	MM:UpdateButtons()
	check("12.1.7 event button shown", promo:GetAlpha() == 1)
	_G.MinimapBackdrop, c.buttons, Minimap = oldBD, oldButtons, oldMM
end
check("Omnium Folio follows the client", ns.HAS_FOLIO == not ns.IS_FOREVER)

-- WoW Forever surnames come back where retail has the realm
do
	local oldForever, oldName = ns.IS_FOREVER, UnitName
	UnitName = function() return "Stinkie", "Smelly" end
	ns.IS_FOREVER = true
	check("Forever both", ns.UnitDisplayName("player", "full") == "Stinkie Smelly", ns.UnitDisplayName("player", "full"))
	check("Forever first", ns.UnitDisplayName("player", "first") == "Stinkie")
	check("Forever last", ns.UnitDisplayName("player", "last") == "Smelly")
	UnitName = function() return "Stormwind Guard", nil end
	check("Forever NPC last word", ns.UnitDisplayName("target", "last") == "Guard")
	UnitName = function() return "Stormwind Guard", "" end
	check("Forever empty surname", ns.UnitDisplayName("target", "full") == "Stormwind Guard")
	ns.IS_FOREVER = false
	UnitName = function() return "Stinkie", "Stormrage" end
	check("retail: a realm is no surname", ns.UnitDisplayName("target", "full") == "Stinkie" and ns.UnitDisplayName("target", "last") == "Stinkie")
	do
		local secret, old = {}, ns.issecret
		ns.issecret = function(v) return v == secret end
		ns.IS_FOREVER = true
		UnitName = function() return secret, secret end
		check("hidden name stays whole", ns.UnitDisplayName("target", "last") == secret)
		ns.issecret = old
	end
	ns.IS_FOREVER, UnitName = oldForever, oldName
end

-- a reply stops the flash on that whisper's tab, as it does for Blizzard
do
	local CH = ns.Chat
	local tab = {}
	do
		-- a match can hide a chat widget's own state: nothing here may test it
		local SECRET = { __secret = true }
		local function hide(o, focus)
			o.IsMouseOver = function() return SECRET end
			o.IsShown = function() return SECRET end
			o.GetAlpha = function() return SECRET end
			o.IsSelectingText = function() return SECRET end
			o.HasFocus = function() return SECRET end
		end
		local f = CreateFrame("Frame", "StinkieTestChat")
		_G.StinkieTestChat = f
		f.editBox = CreateFrame("Frame")
		hide(f); hide(f.editBox)
		local oldFrames, oldDock = CHAT_FRAMES, GeneralDockManager
		local chat1 = rawget(_G, "ChatFrame1")
		local saved = {}
		if chat1 then
			for _, k in ipairs({ "IsMouseOver", "IsShown", "GetAlpha", "IsSelectingText" }) do saved[k] = rawget(chat1, k) end
			hide(chat1)
		end
		CHAT_FRAMES = chat1 and { "StinkieTestChat", "ChatFrame1" } or { "StinkieTestChat" }
		GeneralDockManager = CreateFrame("Frame")
		hide(GeneralDockManager)
		local oldMouse = ns.db.chat.mouseover
		for _, on in ipairs({ true, false }) do
			ns.db.chat.mouseover = on
			local ok, err = pcall(CH.Tick)
			check("hidden chat state doesn't break the tick (" .. tostring(on) .. ")", ok, tostring(err))
		end
		local ok, err = pcall(CH.Hovered, f)
		check("hidden focus isn't a hover", ok and err == false, tostring(err))
		f.editBox.HasFocus = function() return true end
		check("focus counts when it can be read", CH.Hovered(f) == true)
		f.editBox.HasFocus = function() return SECRET end
		check("hidden focus keeps the last answer", CH.Hovered(f) == true)
		f.editBox.HasFocus = function() return false end
		CH.Hovered(f)
		ns.db.chat.mouseover = oldMouse
		CHAT_FRAMES, GeneralDockManager = oldFrames, oldDock
		_G.StinkieTestChat = nil
		if chat1 then
			chat1.HasFocus = nil
			for _, k in ipairs({ "IsMouseOver", "IsShown", "GetAlpha", "IsSelectingText" }) do chat1[k] = saved[k] end
		end
	end
	CH.StopFlash(tab)
	check("no flash left after a reply", CH.IsFlashing(tab) == false)
end

-- whispers: where they show, and that they aren't lost
do
	local CH, c = ns.Chat, ns.db.chat
	check("whispers default to both", ns.defaults.chat.whisperDisplay == "both" and c.whisperDisplay == "both")
	local oldGet, mode = GetCVar, "inline"
	GetCVar = function(n) if n == "whisperMode" then return mode end return oldGet(n) end
	local oldSet = SetCVar
	SetCVar = function(n, v) if n == "whisperMode" then mode = v else oldSet(n, v) end end
	CH.ApplyCVars()
	check("both is the game's both mode", mode == "popout_and_inline", mode)
	c.whisperDisplay = "tab"
	CH.ApplyCVars()
	check("own tab only", mode == "popout", mode)
	c.whisperDisplay = "main"
	CH.ApplyCVars()
	check("main tab only", mode == "inline", mode)
	c.whisperDisplay = "both"
	CH.ApplyCVars()
	check("both is left alone once set", mode == "popout_and_inline", mode)

	-- temporary whisper tabs: nothing else holds tab-only whispers, so history goes to the main window
	local tempTab = { isTemporary = true, chatType = "WHISPER", GetID = function() return 12 end }
	local bnTab = { isTemporary = true, chatType = "BN_WHISPER", GetID = function() return 13 end }
	local other = { isTemporary = true, chatType = "GUILD", GetID = function() return 14 end }
	local normal = { GetID = function() return 4 end }
	check("normal window keeps its own history", CH.HistoryID(normal) == 4)
	check("both: main already has it, so no second copy", CH.HistoryID(tempTab) == nil)
	mode = "popout"
	check("tab only: character whisper kept", CH.HistoryID(tempTab) == 1, CH.HistoryID(tempTab))
	check("tab only: Battle.net whisper kept", CH.HistoryID(bnTab) == 1, CH.HistoryID(bnTab))
	check("other temporary windows aren't", CH.HistoryID(other) == nil)
	GetCVar, SetCVar = oldGet, oldSet

	-- the whisper that opens a new tab arrives right away, so the hook can't wait a frame
	local name = "ChatFrame27"
	local f = MOCK.NewObj("Frame", name, UIParent)
	f.AddMessage = function() end
	_G[name] = f
	local before = f.AddMessage
	local oldFrames, oldTextures = CHAT_FRAMES, CHAT_FRAME_TEXTURES
	CHAT_FRAMES, CHAT_FRAME_TEXTURES = { name }, {}
	CH.OnTemporaryWindow()
	check("new whisper tab is hooked at once", f.AddMessage ~= before)
	MOCK.Advance(0.1)
	CHAT_FRAMES, CHAT_FRAME_TEXTURES = oldFrames, oldTextures
	_G[name] = nil

	-- a whisper tab's conversation comes back when the game reopens that person's tab
	do
		local name2 = "ChatFrame28"
		local tab = MOCK.NewObj("Frame", name2, UIParent)
		local back = {}
		tab.AddMessage = function() end
		tab.BackFillMessage = function(_, m) back[#back + 1] = m end
		tab.isTemporary, tab.inUse, tab.chatType, tab.chatTarget = true, true, "WHISPER", "Bob-Realm"
		_G[name2] = tab
		local oldF, oldT = CHAT_FRAMES, CHAT_FRAME_TEXTURES
		CHAT_FRAMES, CHAT_FRAME_TEXTURES = { name2 }, {}
		local oldStamps, oldDivider = c.timestamps, c.restoreDivider
		c.timestamps, c.restoreDivider = "none", true
		CH.OnFirstEnteringWorld(false)
		local hist = StinkieUIChatHistory
		local oldWhispers = hist.whispers
		hist.whispers = {}
		check("on by default", c.restoreWhispers == true and ns.defaults.chat.restoreWhispers == true)
		check("a whisper tab is known by who it's with", CH.WhisperKey(tab) == "WHISPER:bob-realm"
			and CH.WhisperKey(nil, "BN_WHISPER", "Pal") == "BN_WHISPER:pal" and CH.WhisperKey(nil, "GUILD", "x") == nil)
		CH.OnTemporaryWindow("WHISPER", "Bob-Realm")
		check("nothing saved for them: nothing put back", #back == 0)
		tab:AddMessage("hello there", 1, 0.5, 1, nil, nil, nil, "CHAT_MSG_WHISPER")
		local list = hist.whispers["WHISPER:bob-realm"]
		check("its lines are kept under that person", list ~= nil and #list == 1 and list[1].m == "hello there" and list[1].e == "WHISPER")
		CH.OnTemporaryWindow("WHISPER", "Bob-Realm")
		check("lines from since this load aren't added twice (the game copies those)", #back == 0)
		-- after a reload: the saved lines are no longer this load's
		hist.whispers["WHISPER:bob-realm"] = { { t = 100, m = "first", r = 1, g = 1, b = 1, e = "WHISPER", s = hist.session },
			{ t = 200, m = "second", r = 1, g = 1, b = 1, e = "WHISPER_INFORM", s = hist.session } }
		CH.OnTemporaryWindow("WHISPER", "Someone-Else")
		check("another person's tab opening leaves it alone", #back == 0)
		CH.OnTemporaryWindow("WHISPER", "Bob-Realm")
		check("their tab reopens with the conversation, newest first under a divider", #back == 3
			and back[1]:find("earlier messages", 1, true) ~= nil and back[2]:find("second", 1, true) ~= nil and back[3]:find("first", 1, true) ~= nil, #back)
		back = {}
		tab.inUse = false
		CH.OnTemporaryWindow("WHISPER", "Bob-Realm")
		check("a closed tab isn't filled", #back == 0)
		tab.inUse = true
		c.restoreWhispers = false
		CH.OnTemporaryWindow("WHISPER", "Bob-Realm")
		tab:AddMessage("not kept", 1, 1, 1, nil, nil, nil, "CHAT_MSG_WHISPER")
		check("off: nothing put back, nothing kept", #back == 0 and #hist.whispers["WHISPER:bob-realm"] == 2)
		c.restoreWhispers = true
		CH.ClearHistory()
		check("Clear saved messages clears them too", next(hist.whispers) == nil)
		hist.whispers = oldWhispers
		c.timestamps, c.restoreDivider = oldStamps, oldDivider
		CHAT_FRAMES, CHAT_FRAME_TEXTURES = oldF, oldT
		_G[name2] = nil
	end

	-- older profiles
	local kept = { version = 13, units = {}, chat = { whisperTabs = true, whisperDisplay = "both" } }
	ns.Migrate(kept)
	check("tab users move to both", kept.chat.whisperDisplay == "both" and kept.chat.whisperTabs == nil)
	local off = { version = 13, units = {}, chat = { whisperTabs = false, whisperDisplay = "both" } }
	ns.Migrate(off)
	check("main tab users stay there", off.chat.whisperDisplay == "main" and off.chat.whisperTabs == nil)
end
flushErrors("whispers")

-- Per-tab chat font sizes and right-click Font Size menu sync
do
	local CH, c = ns.Chat, ns.db.chat
	check("tabFontSizes defaults to empty table", type(ns.defaults.chat.tabFontSizes) == "table")
	local oldSize, oldTabs = c.fontSize, c.tabFontSizes
	local oldFrames, oldTextures, oldInfo = CHAT_FRAMES, CHAT_FRAME_TEXTURES, FCF_GetChatWindowInfo
	local oldC1, oldC2, oldC3, oldC11 = rawget(_G, "ChatFrame1"), rawget(_G, "ChatFrame2"), rawget(_G, "ChatFrame3"), rawget(_G, "ChatFrame11")

	local function makeChat(id, name, docked, temp)
		local f = MOCK.NewObj("Frame", "ChatFrame" .. id, UIParent)
		f.AddMessage = function() end
		f.GetID = function() return id end
		f.name = name
		f.isDocked = docked and true or false
		f.isTemporary = temp and true or false
		f.lastFontSize = nil
		f.SetFont = function(self, _, sz) self.lastFontSize = sz end
		return f
	end

	local f1 = makeChat(1, "General", true, false)
	local f2 = makeChat(2, "Log", true, false)
	local f3 = makeChat(3, "Guild", true, false)
	local f11 = makeChat(11, "Bob", false, true)
	_G.ChatFrame1, _G.ChatFrame2, _G.ChatFrame3, _G.ChatFrame11 = f1, f2, f3, f11
	CHAT_FRAMES, CHAT_FRAME_TEXTURES = { "ChatFrame1", "ChatFrame2", "ChatFrame3", "ChatFrame11" }, {}
	FCF_GetChatWindowInfo = function(id)
		if id == 1 then return "General", 14, 0, 0, 0, 0, true, false, 1
		elseif id == 2 then return "Log", 14, 0, 0, 0, 0, true, false, 2
		elseif id == 3 then return "Guild", 14, 0, 0, 0, 0, true, false, 3 end
	end

	c.fontSize = 19
	c.tabFontSizes = {}
	check("default font size applies to all tabs", CH.FontSizeFor(f1) == 19 and CH.FontSizeFor(f2) == 19 and CH.FontSizeFor(f3) == 19)

	local open = CH.OpenTabs()
	check("OpenTabs lists open permanent tabs in order and skips temporary ones",
		#open == 3 and open[1].id == 1 and open[1].name == "General"
		and open[2].id == 2 and open[2].name == "Log"
		and open[3].id == 3 and open[3].name == "Guild")

	CH.SetTabFontSize(2, 12)
	check("per-tab override sets only that tab",
		CH.GetTabFontSize(2) == 12 and CH.FontSizeFor(f2) == 12 and f2.lastFontSize == 12
		and CH.FontSizeFor(f1) == 19 and CH.FontSizeFor(f3) == 19)

	CH.SetTabFontSize(2, 0)
	check("setting per-tab size to 0 falls back to default",
		CH.GetTabFontSize(2) == 0 and CH.FontSizeFor(f2) == 19 and f2.lastFontSize == 19)

	-- right-click menu selection updates that tab's saved size (Retail signature)
	local synced = 0
	local oldSync = ns.Options.SyncCurrentPage
	ns.Options.SyncCurrentPage = function() synced = synced + 1 end
	CH.NoteTabMenu({ GetID = function() return 1 end })
	CH.OnBlizzardFontSize(nil, f1, 27)
	check("right-click Font Size updates that tab and syncs options",
		c.tabFontSizes[1] == 27 and CH.FontSizeFor(f1) == 27 and f1.lastFontSize == 27
		and CH.FontSizeFor(f2) == 19 and synced == 1)

	-- legacy dropdown signature (self.value, nil chatFrame -> uses right-clicked tab's frame)
	CH.NoteTabMenu({ GetID = function() return 3 end })
	CH.OnBlizzardFontSize({ value = 16 }, nil, nil)
	check("legacy dropdown Font Size updates right-clicked tab",
		c.tabFontSizes[3] == 16 and CH.FontSizeFor(f3) == 16 and f3.lastFontSize == 16
		and c.tabFontSizes[1] == 27)

	-- temporary whisper tab right-click resizes in-session without polluting tabFontSizes
	CH.NoteTabMenu({ GetID = function() return 11 end })
	CH.OnBlizzardFontSize(nil, f11, 14)
	check("temporary whisper tab right-click applies size without saving an ID",
		CH.FontSizeFor(f11) == 14 and f11.lastFontSize == 14 and c.tabFontSizes[11] == nil)

	-- non-menu (system/startup) call after timeout does NOT overwrite saved size
	MOCK.Advance(120)
	f1.lastFontSize = nil
	CH.OnBlizzardFontSize(nil, f1, 12)
	check("system font size call does not overwrite Stinkie UI's saved size",
		c.tabFontSizes[1] == 27 and f1.lastFontSize == 27)

	-- CopyText stays safe when GetNumMessages or GetMessageInfo returns secret values (in dungeons/PvP)
	f1.GetNumMessages = function() return MOCK.Secret(5) end
	local okCopy, txt = pcall(CH.CopyText, f1)
	check("CopyText handles secret GetNumMessages without error", okCopy and type(txt) == "string")
	f1.GetNumMessages = function() return 2 end
	f1.GetMessageInfo = function(_, i) return i == 1 and "hello world" or MOCK.Secret("secret") end
	local txt2 = CH.CopyText(f1)
	check("CopyText copies readable lines and marks secret lines",
		txt2:find("hello world", 1, true) ~= nil and txt2:find("hidden", 1, true) ~= nil)

	ns.Options.SyncCurrentPage = oldSync
	c.fontSize, c.tabFontSizes = oldSize, oldTabs
	CHAT_FRAMES, CHAT_FRAME_TEXTURES, FCF_GetChatWindowInfo = oldFrames, oldTextures, oldInfo
	_G.ChatFrame1, _G.ChatFrame2, _G.ChatFrame3, _G.ChatFrame11 = oldC1, oldC2, oldC3, oldC11
end
flushErrors("chat tab font sizes")

-- Tab in the chat box goes to the next chat type
do
	local CH, c = ns.Chat, ns.db.chat
	local oldGroup, oldRaid, oldGuild, oldShift, oldAfter = IsInGroup, IsInRaid, rawget(_G, "IsInGuild"), rawget(_G, "IsShiftKeyDown"), C_Timer.After
	local wasActive = CH.active
	CH.active = true
	local home, inst, raid, guild, shift = false, false, false, false, false
	IsInGroup = function(cat) if cat == 2 or cat == "LE_PARTY_CATEGORY_INSTANCE" then return inst end return home end
	IsInRaid = function() return raid end
	rawset(_G, "IsInGuild", function() return guild end)
	rawset(_G, "IsShiftKeyDown", function() return shift end)
	local later = {}
	C_Timer.After = function(_, fn) later[#later + 1] = fn end
	local function run() for _, fn in ipairs(later) do fn() end later = {} end
	local attrs, headers, text, parent = { chatType = "SAY" }, 0, "", {}
	local eb = {
		GetAttribute = function(_, k) return attrs[k] end,
		SetAttribute = function(_, k, v) attrs[k] = v end,
		GetText = function() return text end,
		GetParent = function() return parent end,
		UpdateHeader = function() headers = headers + 1 end,
	}
	local function tab() CH.OnTabPressed(eb) run() end
	CH.ForgetWhispers()
	check("tab cycling is on by default", c.tabCycle == true and ns.defaults.chat.tabCycle == true)
	tab()
	check("alone, with nobody whispered: Tab has nowhere to go", attrs.chatType == "SAY" and headers == 0)
	home, guild = true, true
	tab()
	check("Say to Party, and the box's label is redrawn", attrs.chatType == "PARTY" and headers == 1)
	tab()
	check("Party to Guild", attrs.chatType == "GUILD")
	tab()
	check("and round to Say", attrs.chatType == "SAY")
	inst, raid = true, true
	local order = {}
	for _, e in ipairs(CH.TabList()) do order[#order + 1] = e[1] end
	check("the order: say, party, raid, instance, guild", table.concat(order, " ") == "SAY PARTY RAID INSTANCE_CHAT GUILD", table.concat(order, " "))
	raid = false
	MOCK.Fire("CHAT_MSG_WHISPER", "hi", "Bob-Realm")
	MOCK.Fire("CHAT_MSG_BN_WHISPER_INFORM", "yo", "Pal")
	MOCK.Fire("CHAT_MSG_WHISPER_INFORM", "hi back", "bob-realm")
	local list = CH.TabList()
	check("people whispered with come last, newest first, once each", #list == 6 and list[5][1] == "WHISPER" and list[5][2] == "bob-realm"
		and list[6][1] == "BN_WHISPER" and list[6][2] == "Pal", #list)
	attrs.chatType = "GUILD"
	tab()
	check("Guild to the newest whisper", attrs.chatType == "WHISPER" and attrs.tellTarget == "bob-realm")
	tab()
	check("then the Battle.net one", attrs.chatType == "BN_WHISPER" and attrs.tellTarget == "Pal")
	tab()
	check("then Say again", attrs.chatType == "SAY")
	shift = true
	tab()
	check("Shift + Tab goes back", attrs.chatType == "BN_WHISPER" and attrs.tellTarget == "Pal")
	tab()
	check("and back again", attrs.chatType == "WHISPER" and attrs.tellTarget == "bob-realm")
	shift = false
	attrs.chatType, attrs.tellTarget = "WHISPER", "Stranger"
	tab()
	check("from somewhere not in the list: the start", attrs.chatType == "SAY")
	text = "/gui"
	tab()
	check("a slash command is left to the game", attrs.chatType == "SAY")
	text = "hello"
	tab()
	check("typed text doesn't stop it", attrs.chatType == "PARTY")
	parent.isTemporary = true
	tab()
	check("a whisper tab stays with its person", attrs.chatType == "PARTY")
	parent.isTemporary = nil
	c.tabCycle = false
	tab()
	check("off: Tab is the game's", attrs.chatType == "PARTY")
	c.tabCycle = true
	for i = 1, 8 do CH.NoteWhisper("WHISPER", "P" .. i) end
	list = CH.TabList()
	check("only the last five people", #list == 4 + 5 and list[5][2] == "P8" and list[9][2] == "P4", #list)
	CH.ForgetWhispers()
	CH.active = wasActive
	IsInGroup, IsInRaid, C_Timer.After = oldGroup, oldRaid, oldAfter
	rawset(_G, "IsInGuild", oldGuild)
	rawset(_G, "IsShiftKeyDown", oldShift)
end

-- social button stays beside the chat tabs, whatever Blizzard's alerts do
do
	local CH, c = ns.Chat, ns.db.chat
	local oldSocial, oldSide = QuickJoinToastButton, ChatFrame1ButtonFrame
	local side = MOCK.NewObj("Frame", "SideButtons", UIParent)
	local social = MOCK.NewObj("Frame", "SocialTest", UIParent)
	local placed
	social.SetPoint = function(_, p, rel, rp, x, y) placed = { p, rel, rp, x, y } end
	QuickJoinToastButton, ChatFrame1ButtonFrame = social, side
	check("social by the tabs by default", c.socialByTabs == true)
	local wasActive = CH.active
	CH.active = true
	CH.PlaceSocial()
	check("social sits on the side buttons", placed[1] == "BOTTOM" and placed[2] == side and placed[3] == "TOP")
	placed = nil
	c.socialByTabs = false
	CH.PlaceSocial()
	check("option off: left alone", placed == nil)
	c.socialByTabs = true
	CH.active = wasActive
	QuickJoinToastButton, ChatFrame1ButtonFrame = oldSocial, oldSide
end

-- day / night icon on a square map
do
	local MM, c = ns.MinimapSkin, ns.db.minimap
	local old, oldMinimap, oldShape, oldActive = MinimapCluster, Minimap, c.shape, MM.active
	local diel = MOCK.NewObj("Frame", "DielTest", UIParent)
	local points = {}
	diel.SetPoint = function(_, ...) points[#points + 1] = { ... } end
	diel.GetPoint = function() return "CENTER", UIParent, "CENTER", 55, 86 end
	MinimapCluster = { DielFrame = diel }
	Minimap = MOCK.NewObj("Frame", "MinimapTest", UIParent)
	MM.active = true
	c.shape, c.dielCorner = "SQUARE", "TOPLEFT"
	MM.PinSquare()
	local p = points[#points]
	check("day / night goes in the corner", p[1] == "TOPLEFT" and p[2] == Minimap and p[3] == "TOPLEFT", p[1])
	c.dielCorner = "HIDE"
	MM.PinSquare()
	check("day / night can be hidden", diel:GetAlpha() == 0)
	c.dielCorner = "BOTTOMRIGHT"
	MM.PinSquare()
	check("shown again in another corner", diel:GetAlpha() == 1 and points[#points][1] == "BOTTOMRIGHT")
	c.shape = "ROUND"
	MM.PinSquare()
	p = points[#points]
	check("round map: back to Blizzard's spot", p[1] == "CENTER" and p[4] == 55 and p[5] == 86, p[1])
	c.shape, c.dielCorner = "SQUARE", "DEFAULT"
	local before = #points
	MM.PinSquare()
	check("Blizzard's spot: left alone", #points == before)
	MinimapCluster, Minimap, c.shape, MM.active = old, oldMinimap, oldShape, oldActive
	c.dielCorner = ns.defaults.minimap.dielCorner
	MM.dielPoint = nil
end

-- zone bar sits on a square map, on retail's bar or Forever's zone button
do
	local MM, c = ns.MinimapSkin, ns.db.minimap
	local old, oldMinimap, oldShape, oldActive, oldUnder = MinimapCluster, Minimap, c.shape, MM.active, MM.headerUnder
	local oldGap, oldBorder, oldCal = c.headerGap, c.border, GameTimeFrame
	local zone = MOCK.NewObj("Frame", "ZoneTest", UIParent)
	local points, restored = {}, nil
	zone.SetPoint = function(_, ...) points[#points + 1] = { ... } end
	Minimap = MOCK.NewObj("Frame", "MinimapTest2", UIParent)
	MinimapCluster = { ZoneTextButton = zone, SetHeaderUnderneath = function(_, under) restored = under end }
	GameTimeFrame = nil
	MM.active, MM.headerUnder, MM.pinnedHeader = true, false, nil
	c.shape, c.headerGap, c.border = "SQUARE", 4, false
	MM.PinSquare()
	local p = points[#points]
	check("Forever bar sits on the map", p and p[1] == "BOTTOM" and p[2] == Minimap and p[3] == "TOP", p and p[1])
	check("gap slider reaches it", p and p[5] == 4, p and p[5])
	c.headerGap = 0
	MM.PinSquare()
	check("gap can close completely", points[#points][5] == 0)
	c.shape = "ROUND"
	MM.PinSquare()
	check("round map: Blizzard's layout back", restored == false, restored)
	MinimapCluster, Minimap, c.shape, MM.active, MM.headerUnder = old, oldMinimap, oldShape, oldActive, oldUnder
	c.headerGap, c.border, GameTimeFrame = oldGap, oldBorder, oldCal
	MM.pinnedHeader = nil
end

-- group leader icon
do
	local UF = ns.UF
	local f = UF.frames.target
	local cfg = ns.db.units.target
	local old, leader = UnitIsGroupLeader, true
	UnitIsGroupLeader = function() return leader end
	check("leader icon off by default", cfg.leaderIcon == false and ns.db.party.leaderIcon == false)
	UF.UpdateLeader(f)
	check("off: hidden", not f.Leader:IsShown())
	cfg.leaderIcon = true
	UF.Layout(f, cfg)
	UF.UpdateLeader(f)
	check("leader shows the icon", f.Leader:IsShown() and f.Leader:GetAlpha() == 1)
	leader = false
	f:GetScript("OnEvent")(f, "PARTY_LEADER_CHANGED")
	check("not leader: hidden", not f.Leader:IsShown())
	-- a secret answer can't be tested: the game decides
	local secret, oldSecret, seen = {}, ns.issecret, nil
	ns.issecret = function(v) return v == secret end
	UnitIsGroupLeader = function() return secret end
	local oldBool = f.Leader.SetAlphaFromBoolean
	f.Leader.SetAlphaFromBoolean = function(_, v) seen = v end
	UF.UpdateLeader(f)
	check("secret leader goes straight to the icon", seen == secret and f.Leader:IsShown())
	f.Leader.SetAlphaFromBoolean = oldBool
	ns.issecret = oldSecret
	cfg.leaderIcon = false
	UF.Layout(f, cfg)
	UnitIsGroupLeader = old
	UF.UpdateLeader(f)
	check("every unit frame has the option", ns.db.units.player.leaderIcon == false and ns.db.units.focus.leaderIcon == false)
end
flushErrors("social, day / night, leader")

-- scrolling text look: our sizes on Blizzard's lines, and never a value written into its frame
do
	local DT, c = ns.DamageText, ns.db.damageText.scroll
	check("scrolling look on by default", c.enabled == true and c.size == 22)
	local function Line()
		local fs = MOCK.NewObj("FontString", nil, UIParent)
		fs.fonts, fs.heights, fs.points = {}, {}, {}
		fs.SetFont = function(self, path, size) self.fonts[#self.fonts + 1] = { path, size } end
		fs.SetTextHeight = function(self, h) self.heights[#self.heights + 1] = h end
		fs.SetPoint = function(self, _, _, _, x, y) self.points[#self.points + 1] = { x, y } end
		return fs
	end
	local frame = { activeFontStrings = {}, textSpacing = 15, textOffsetMax = 130, textScaleX = 1, textScaleY = 1,
		textLocations = { startX = 0, startY = 384, endX = 0, endY = 609 } }
	frame.AddMessage = function(self, _, _, _, _) end
	local oldFrame, oldHooked, oldConst = CombatText, DT.scrollHooked, CombatTextConstants
	CombatText, DT.scrollHooked = frame, nil
	CombatTextConstants = { MessageScrollSpeed = 2 }
	DT.HookScrollingText()
	DT.ForgetLines()
	local function Add(message, r, g, crit)
		local fs = Line()
		fs.isCrit = crit
		table.insert(frame.activeFontStrings, fs)
		frame:AddMessage(message, nil, r, g)
		return fs
	end

	local l = Add("123", 1, 1)
	check("a real font size, not a scaled one", l.fonts[1][2] == 22 and l.heights[#l.heights] == 22)
	check("in the addon's font", l.fonts[1][1] == ns.GetFontPath())
	local crit = Add("456", 1, 1, 1)
	check("crit gets its own size", crit.fonts[1][2] == 32 and DT.SizeOf(crit) == 32)
	crit:SetTextHeight(55) -- Blizzard's pop
	check("crit keeps its size through Blizzard's animation", crit.heights[#crit.heights] == 32)
	check("Blizzard's crit marker isn't touched", crit.isCrit == 1)
	c.critPop = true
	local pop = Add("789", 1, 1, 1)
	check("crit pop leaves Blizzard's look", #pop.fonts == 0 and DT.SizeOf(pop) == nil)
	c.critPop = false

	-- the rule that broke the game: nothing written into Blizzard's frame
	check("Blizzard's gap isn't touched", frame.textSpacing == 15, frame.textSpacing)

	-- the two directions, one choice
	local oldGet, oldSet, mode = GetCVar, SetCVar, "2"
	GetCVar = function(n) if n == DT.FLOAT_MODE then return mode end return oldGet(n) end
	SetCVar = function(n, v) if n == DT.FLOAT_MODE then mode = v else oldSet(n, v) end end
	check("direction shows the game's setting", DT.ScrollMode() == "2")
	DT.SetScrollMode("healsDown")
	check("split shows as the choice", DT.ScrollMode() == "healsDown" and c.split == "healsDown")
	check("everything else scrolls up", mode == "1", mode)
	DT.SetScrollMode("3")
	check("a plain direction ends the split", c.split == "same" and mode == "3" and DT.ScrollMode() == "3")
	GetCVar, SetCVar = oldGet, oldSet

	-- telling heals from damage
	check("damage is read", DT.ScrollKind("-1,234", 1, 0.1) == "damage")
	check("a heal is read", DT.ScrollKind("+500", 0.1, 1) == "heal")
	check("a heal with a name too", DT.ScrollKind("+500 [Pinkie]", 0.1, 1) == "heal")
	check("mana gain isn't a heal", DT.ScrollKind("+50 Mana", 0.1, 0.1) == nil)
	check("other lines aren't", DT.ScrollKind("<Shadow Bolt>", 0.1, 1) == nil)
	do
		local secret, old = {}, ns.issecret
		ns.issecret = function(v) return v == secret end
		check("a hidden heal is known by its color", DT.ScrollKind(secret, 0.1, 1) == "heal")
		check("hidden damage is known by its color", DT.ScrollKind(secret, 1, 0.1) == "damage")
		check("hidden spell damage too", DT.ScrollKind(secret, 0.79, 0.3) == "damage")
		check("any other hidden line isn't", DT.ScrollKind(secret, 0.1, 0.1) == nil)
		ns.issecret = old
	end
	check("heals up", DT.ScrollLane("healsUp", "heal") == 1 and DT.ScrollLane("healsUp", "damage") == -1)
	check("heals down", DT.ScrollLane("healsDown", "heal") == -1 and DT.ScrollLane("healsDown", "damage") == 1)
	check("same way leaves it", DT.ScrollLane("same", "heal") == nil)
	check("other lines leave it", DT.ScrollLane("healsUp", nil) == nil)

	-- lanes, kept in our own table
	DT.ForgetLines()
	frame.activeFontStrings = {}
	c.split = "healsUp"
	local oldTime, now = GetTime, 100
	GetTime = function() return now end
	local heal = Add("+500", 0.1, 1)
	local hit = Add("-90", 1, 0.1)
	check("heal rises on its side", DT.LaneOf(heal).lane == 1 and heal.points[#heal.points][1] == 40)
	check("damage falls on the other side", DT.LaneOf(hit).lane == -1 and hit.points[#hit.points][1] == -40)
	check("nothing written on Blizzard's line", heal.startY == nil and heal.scrollFunction == nil and heal.endY == nil)
	now = 101
	hit:SetPoint("TOP", WorldFrame, "BOTTOM", 0, 999) -- Blizzard's own move each frame
	check("Blizzard's move is put right", hit.points[#hit.points][2] == 384 - 225 / 2, hit.points[#hit.points][2])
	local heal2 = Add("+600", 0.1, 1)
	check("a falling hit doesn't drag the next heal down", DT.LaneOf(heal2).startY == 384, DT.LaneOf(heal2).startY)
	local other = Add("<Aura>", 0.1, 1)
	check("other lines keep Blizzard's route", DT.LaneOf(other) == nil)
	c.split = "same"
	local same = Add("-5", 1, 0.1)
	check("same way: Blizzard's route", DT.LaneOf(same) == nil)
	c.enabled = false
	local off = Add("-5", 1, 0.1)
	check("off: lines left to Blizzard", #off.fonts == 0)
	c.enabled = true
	GetTime = oldTime

	frame.activeFontStrings = {}
	DT.StyleScrollLine()
	check("no lines: nothing breaks", true)
	CombatText, DT.scrollHooked, CombatTextConstants = oldFrame, oldHooked, oldConst
	DT.ForgetLines()
end
flushErrors("scrolling text")

-- what a new player starts with: junk sold, nothing else done for them
do
	local auto = ns.defaults.misc.auto
	check("new players sell junk", auto.sellJunk == true)
	check("no other automation for new players", auto.questAccept == false and auto.questTurnIn == false
		and auto.repair == false and auto.releasePvP == false and auto.hideErrors == false)
	check("no GCD History for new players", ns.defaults.misc.gcd.enabled == false)
end

-- nameplate options: enemy and friendly plates have their own settings
do
	local np = ns.db.nameplates
	for _, key in ipairs({ "friendlyNameFormat", "friendlyNameMaxChars", "friendlyMarker", "friendlyMarkerSize",
		"friendlyHealerSize", "friendlyShowLevel", "friendlyHealthText", "friendlyHealthStyle" }) do
		check("friendly plates have " .. key, np[key] ~= nil)
	end
	-- older profiles keep their look: friendly plates start from the shared value
	local old = { version = 14, units = {}, nameplates = { nameFormat = "last", nameMaxChars = 12, marker = false,
		markerSize = 40, healerSize = 55, healthStyle = { size = 11, outline = "NONE" } } }
	ns.Migrate(old)
	local o = old.nameplates
	check("old name settings carried over", o.friendlyNameFormat == "last" and o.friendlyNameMaxChars == 12)
	check("old marker settings carried over", o.friendlyMarker == false and o.friendlyMarkerSize == 40)
	check("old cross size carried over", o.friendlyHealerSize == 55)
	check("old health text carried over", o.friendlyHealthStyle.size == 11 and o.friendlyHealthStyle ~= o.healthStyle)

	-- a real plate for each side
	local NP = ns.Nameplates
	local plate = MOCK.NewObj("Frame", nil, UIParent)
	local oldGet, oldCan, oldName, oldThreat, oldColor = C_NamePlate.GetNamePlateForUnit, UnitCanAttack, UnitName, UnitDetailedThreatSituation, GetThreatStatusColor
	local hostile, targeted = true, true
	rawset(C_NamePlate, "GetNamePlateForUnit", function(u)
		if u == "nameplate8" or (u == "target" and targeted) then return plate end
	end)
	UnitCanAttack = function() return hostile end
	UnitName = function() return "Stormwind Guard" end
	local percent, status = 87.4, 1
	UnitDetailedThreatSituation = function() return false, status, percent, 90, 1000 end
	local oldSituation = UnitThreatSituation
	UnitThreatSituation = function() return status end
	GetThreatStatusColor = function() return 1, 1, 0 end
	NP.SetupPlate("nameplate8")
	local f = plate.SUIFrame

	np.nameFormat, np.friendlyNameFormat = "last", "first"
	NP.SetupPlate("nameplate8")
	check("enemy name setting", f.Name:GetText() == "Guard", f.Name:GetText())
	hostile = false
	NP.SetupPlate("nameplate8")
	check("friendly name setting", f.Name:GetText() == "Stormwind", f.Name:GetText())
	np.nameFormat, np.friendlyNameFormat = "full", "full"

	-- threat: only on an enemy target, only when switched on
	hostile = true
	np.threatText = false
	NP.SetupPlate("nameplate8")
	NP.UpdateThreat(f)
	check("threat off by default", not f.Threat:IsShown())
	np.threatText = true
	local shown
	f.Threat.SetFormattedText = function(_, _, v) shown = v end
	NP.UpdateThreat(f)
	check("threat shows on the target", f.Threat:IsShown() and shown == 87.4, shown)
	targeted = false
	NP.UpdateThreat(f)
	check("not your target: no threat", not f.Threat:IsShown())
	targeted, hostile = true, false
	NP.SetupPlate("nameplate8")
	NP.UpdateThreat(f)
	check("friendly plate: no threat", not f.Threat:IsShown())
	hostile, percent = true, nil
	NP.SetupPlate("nameplate8")
	NP.UpdateThreat(f)
	check("no threat number: hidden", not f.Threat:IsShown())
	f.Threat.SetFormattedText = nil
	np.threatText = false

	-- threat color: the percent's steps, sharpened by the game's own threat level
	do
		local function near(a, b) return math.abs(a - b) < 0.001 end
		local function isColor(percent, st, r, g, b)
			local c = NP.ThreatColor(percent, st)
			return near(c[1], r) and near(c[2], g) and near(c[3], b)
		end
		local GREEN, YELLOW, ORANGE, RED = { 0.25, 1, 0.25 }, { 1, 1, 0 }, { 1, 0.55, 0 }, { 1, 0.15, 0.15 }
		local function is(percent, st, want) return isColor(percent, st, want[1], want[2], want[3]) end
		np.threatYellow, np.threatOrange = 30, 70
		check("low threat green", is(0, 0, GREEN) and is(29.9, 0, GREEN))
		check("threat yellow", is(30, 0, YELLOW) and is(69.9, 0, YELLOW))
		check("threat orange", is(70, 0, ORANGE) and is(99.9, 0, ORANGE))
		check("steps follow the sliders", (function()
			np.threatYellow, np.threatOrange = 60, 90
			local ok = is(50, 0, GREEN) and is(60, 0, YELLOW) and is(90, 0, ORANGE)
			np.threatYellow, np.threatOrange = 30, 70
			return ok
		end)())
		check("the game's level can raise the color", is(10, 1, YELLOW) and is(10, 2, ORANGE))
		check("under 100% is never red", is(99, 3, ORANGE))
		check("aggro held for good is red", is(100, 3, RED))
		check("aggro about to go is orange", is(100, 2, ORANGE))
		check("100% with no level is red", is(100, nil, RED))
		do
			local secret, old = {}, ns.issecret
			ns.issecret = function(v) return v == secret end
			check("hidden %: level 0 green", is(secret, 0, GREEN))
			check("hidden %: level 1 yellow", is(secret, 1, YELLOW))
			check("hidden %: level 2 orange", is(secret, 2, ORANGE))
			check("hidden %: level 3 red", is(secret, 3, RED))
			check("both hidden: white", is(secret, secret, { 1, 1, 1 }))
			check("hidden level: the percent still works", is(40, secret, YELLOW) and is(100, secret, RED))
			ns.issecret = old
		end
		local tinted
		local oldColor = f.Threat.SetTextColor
		f.Threat.SetTextColor = function(_, r, g, b) tinted = { r, g, b } end
		f.Threat.SetFormattedText = function() end
		hostile, targeted, percent, status = true, true, 60, 0
		np.threatText = true
		NP.SetupPlate("nameplate8")
		NP.UpdateThreat(f)
		check("the percent sets the color, not the game's status", tinted[1] == 1 and tinted[2] == 1 and tinted[3] == 0, tinted[2])
		-- a layout paints the text plain; the threat color has to come back with no new threat event
		percent = 20
		tinted = nil
		NP.SetupPlate("nameplate8")
		check("a layout keeps the threat color", tinted and near(tinted[1], 0.25) and near(tinted[2], 1), tinted and tinted[1])
		f.Threat.SetTextColor, f.Threat.SetFormattedText = oldColor, nil
		np.threatText = false
	end

	-- threat sits above the bar, so it can't pass for health percent, in the size you set
	hostile, percent = true, 87.4
	local spot, sized
	local setPoint, setFont = f.Threat.SetPoint, f.Threat.SetFont
	f.Threat.SetPoint = function(_, p, rel, rp, x, y) spot = { p, rel, rp, x, y } end
	f.Threat.SetFont = function(_, _, size) sized = size end
	np.threatSide, np.threatStyle.size = "RIGHT", 22
	NP.SetupPlate("nameplate8")
	check("threat at the top right of the plate", spot[1] == "BOTTOMRIGHT" and spot[2] == f.HealthFrame and spot[3] == "TOPRIGHT" and spot[5] > 0)
	check("threat text can be resized", sized == 22, sized)
	np.threatSide = "LEFT"
	NP.SetupPlate("nameplate8")
	check("threat at the top left", spot[1] == "BOTTOMLEFT" and spot[3] == "TOPLEFT")
	np.threatSide = "CENTER"
	NP.SetupPlate("nameplate8")
	check("threat at the top middle", spot[1] == "BOTTOM" and spot[3] == "TOP")
	np.threatSide, np.threatStyle.size = "RIGHT", 14
	f.Threat.SetPoint, f.Threat.SetFont = setPoint, setFont

	-- a bigger target border pushes what's around the bar out of its way
	do
		local oldPixel, oldOutset, y = ns.Pixel, np.highlight.outset, {}
		ns.Pixel = function() return 1 end
		local function Watch(region, key)
			region.SetPoint = function(_, p, _, _, _, py)
				if p ~= "TOPRIGHT" then y[key] = py end
			end
		end
		Watch(f.Auras, "auras"); Watch(f.Castbar, "cast"); Watch(f.Threat, "threat")
		np.highlight.outset = 4
		f.auraY = 10
		targeted = true
		NP.PlaceAroundBar(f)
		check("auras clear the target border", y.auras == 14, y.auras)
		check("castbar clears it", y.cast == -6, y.cast)
		check("threat clears it", y.threat == 6, y.threat)
		targeted = false
		NP.PlaceAroundBar(f)
		check("other plates stay put", y.auras == 10 and y.cast == -2 and y.threat == 2, y.auras)
		targeted = true
		np.highlight.outset = 0
		NP.PlaceAroundBar(f)
		check("no outer border: nothing moves", y.auras == 10 and y.cast == -2)
		f.Highlight:Hide()
		np.highlight.outset = 4
		NP.PlaceAroundBar(f)
		check("a plate without the border stays put", y.auras == 10)
		f.Highlight:Show()
		local nameY
		local name = MOCK.NewObj("FontString", nil, UIParent)
		name.SetPoint = function(_, _, _, _, _, py) nameY = py end
		f.aboveBar = name
		NP.PlaceAroundBar(f)
		check("a name above the bar clears it too", nameY == 7, nameY)
		f.friendTarget = true
		check("friendly target icons sit over name and border", NP.SlotHeight(f, false, 12) == 21, NP.SlotHeight(f, false, 12))
		check("name in the bar: just over the border", NP.SlotHeight(f, true, 12) == 6, NP.SlotHeight(f, true, 12))
		f.friendTarget = nil
		check("enemy icons stay above the auras", NP.SlotHeight(f, false, 12) == 22 + np.auraSize, NP.SlotHeight(f, false, 12))
		f.aboveBar = nil
		f.Auras.SetPoint, f.Castbar.SetPoint, f.Threat.SetPoint = nil, nil, nil
		ns.Pixel, np.highlight.outset = oldPixel, oldOutset
	end

	-- a totem as it drops: "can't be attacked" for a moment, with no event when that changes
	do
		local wasTargeted = targeted
		targeted = false
		hostile = false
		UnitName = function() return "Grounding Totem" end
		NP.BuildImportant()
		NP.SetupPlate("nameplate8")
		check("a fresh totem can come up as friendly: the thin plate", f.friendly and not f.important
			and f.HealthFrame:GetHeight() == np.friendlyHeight)
		hostile = true
		MOCK.Advance(0.4)
		check("a moment later it's asked again: enemy, important, full size", not f.friendly and f.important
			and f.HealthFrame:GetHeight() > np.height, f.HealthFrame:GetHeight())
		hostile = { __secret = true }
		NP.SetupPlate("nameplate8")
		check("no answer about its side: an enemy plate", f.friendly == false)
		MOCK.Advance(1.2)
		check("...and nothing changes it while there's no answer", f.friendly == false)
		hostile = false
		NP.SetupPlate("nameplate8")
		MOCK.Advance(1.2)
		check("a real friendly plate stays friendly", f.friendly == true)
		hostile, targeted = true, wasTargeted
		flushErrors("totem plate side")
	end

	rawset(C_NamePlate, "GetNamePlateForUnit", oldGet)
	UnitCanAttack, UnitName, UnitDetailedThreatSituation, GetThreatStatusColor = oldCan, oldName, oldThreat, oldColor
	UnitThreatSituation = oldSituation
end
flushErrors("nameplate options")

-- gray out abilities you can't use
do
	local CD, c = ns.Cooldowns, ns.db.cooldowns
	check("gray out is off by default", c.grayUnusable == false)
	local oldUsable, usable = C_Spell.IsSpellUsable, false
	rawset(C_Spell, "IsSpellUsable", function() return usable, false end)
	local gray
	local icon = { SetDesaturated = function(_, v) gray = v end }
	local function Item()
		local item = {
			cooldownDesaturated = false,
			GetIconTexture = function() return icon end,
			GetSpellID = function() return 163201 end,
			IsExpired = function() return false end,
			RefreshIconColor = function() end,
			RefreshIconDesaturation = function() end,
		}
		return item
	end
	local item = Item()
	CD.WatchUsable(item)
	check("off: icon left alone", gray == nil)
	c.grayUnusable = true
	item:RefreshIconColor()
	check("unusable goes gray", gray == true)
	usable = true
	item:RefreshIconColor()
	check("usable or proc'd comes back", gray == false)
	gray = nil
	item:RefreshIconColor()
	check("a usable ability isn't touched", gray == nil)
	usable = false
	item:RefreshIconDesaturation()
	check("Blizzard's update can't undo the gray", gray == true)
	item.cooldownDesaturated = true
	usable = true
	item:RefreshIconColor()
	check("usable but on cooldown stays gray", gray == true)
	item.cooldownDesaturated = false
	do
		local secret, old = {}, ns.issecret
		ns.issecret = function(v) return v == secret end
		rawset(C_Spell, "IsSpellUsable", function() return secret, false end)
		check("a hidden answer leaves the icon alone", CD.Unusable(163201) == false)
		ns.issecret = old
		rawset(C_Spell, "IsSpellUsable", function() return usable, false end)
	end
	-- turning it off puts a gray icon back
	usable = false
	item:RefreshIconColor()
	c.grayUnusable = false
	CD.ApplyUsable(item)
	check("turned off: the gray goes", gray == false)
	-- buff icons have no usable state
	local buff = { GetIconTexture = function() return icon end }
	CD.WatchUsable(buff)
	check("buff icons are skipped", buff.RefreshIconColor == nil)
	check("custom bars ask the same check", CD.Unusable(nil) == false)
	do
		-- proc: entries show only while the spell has turned into another one
		check("proc entry parses", select(2, CD.ParseEntry("proc:1464")) == 1464 and CD.ParseEntry("proc:1464") == "proc")
		check("proc by id is kept", CD.EntryFromInput("proc:1464") == "proc:1464")
		local oldInfo, oldOver, oldKnown = C_Spell.GetSpellInfo, C_Spell.GetOverrideSpell, IsPlayerSpell
		local oldTex, oldDur, oldCD, oldCh = C_Spell.GetSpellTexture, C_Spell.GetSpellCooldownDuration, C_Spell.GetSpellCooldown, C_Spell.GetSpellCharges
		rawset(C_Spell, "GetSpellInfo", function(s) return (s == "Slam" or s == 1464) and { spellID = 1464 } or nil end)
		check("proc by name finds the spell", CD.EntryFromInput("proc:Slam") == "proc:1464")
		check("proc with an unknown name is refused", CD.EntryFromInput("proc:Nothing") == nil)
		local over = 1464
		rawset(C_Spell, "GetOverrideSpell", function() return over end)
		rawset(C_Spell, "GetSpellTexture", function(id) return id end)
		rawset(C_Spell, "GetSpellCooldownDuration", function() return nil end)
		rawset(C_Spell, "GetSpellCooldown", function() return nil end)
		rawset(C_Spell, "GetSpellCharges", function() return nil end)
		IsPlayerSpell = function(id) return id == 1464 end
		local b = CreateFrame("Frame")
		b.Icon, b.Cooldown, b.Count = b:CreateTexture(), CreateFrame("Frame"), b:CreateFontString()
		check("proc entry takes a place in the bar", CD.SetupButton(b, "proc:1464") == true)
		CD.UpdateButton(b)
		check("no proc, not seen", b:GetAlpha() == 0, b:GetAlpha())
		over = 1269383
		CD.UpdateButton(b)
		check("proc up, seen", b:GetAlpha() == 1, b:GetAlpha())
		check("and shows the upgraded spell", b.Icon._tex == 1269383, tostring(b.Icon._tex))
		over = { __secret = true }
		CD.UpdateButton(b)
		check("hidden answer, not seen", b:GetAlpha() == 0, b:GetAlpha())
		check("a proc entry stays in the list text", CD.DescribeEntry("proc:1464"):find("only when upgraded", 1, true))
		IsPlayerSpell = function() return false end
		check("proc entry for a spell you don't have is hidden", CD.SetupButton(b, "proc:1464") == false)
		rawset(C_Spell, "GetSpellInfo", oldInfo); rawset(C_Spell, "GetOverrideSpell", oldOver)
		rawset(C_Spell, "GetSpellTexture", oldTex); rawset(C_Spell, "GetSpellCooldownDuration", oldDur)
		rawset(C_Spell, "GetSpellCooldown", oldCD); rawset(C_Spell, "GetSpellCharges", oldCh)
		IsPlayerSpell = oldKnown
	end
	do
		-- the game can hand the DR tray a hidden item in a match
		local secret = setmetatable({ __secret = true }, { __index = function() error("indexed a secret") end })
		local ok, err = pcall(ns.Arena.StyleDRItem, secret, secret)
		check("a hidden DR item is left alone", ok, tostring(err))
	end
	rawset(C_Spell, "IsSpellUsable", oldUsable)
end
flushErrors("gray unusable")

-- hide error messages: only the red event, and only what we changed
do
	local M, A = ns.Misc, ns.db.misc.auto
	local oldFrame, log = UIErrorsFrame, {}
	UIErrorsFrame = {
		UnregisterEvent = function(_, e) log[#log + 1] = "off " .. e end,
		RegisterEvent = function(_, e) log[#log + 1] = "on " .. e end,
	}
	A.hideErrors, M.errorsHidden = false, false
	M.ApplyHideErrors()
	check("off does nothing, so another addon's choice stands", #log == 0)
	A.hideErrors = true
	M.ApplyHideErrors()
	M.ApplyHideErrors()
	check("hides red errors once", #log == 1 and log[1] == "off UI_ERROR_MESSAGE", log[1])
	A.hideErrors = false
	M:Refresh()
	check("turning it off brings them back", #log == 2 and log[2] == "on UI_ERROR_MESSAGE", log[2])
	UIErrorsFrame = oldFrame
end

-- automation: nothing happens until it's switched on, and decisions stay with the player
do
	local M, A = ns.Misc, ns.db.misc.auto
	local calls = {}
	local function log(name) return function(...) calls[#calls + 1] = name; calls[name] = { ... } end end
	local saved = {}
	local function stub(name, fn) saved[name] = _G[name]; _G[name] = fn end
	local function reset() for k in pairs(calls) do calls[k] = nil end end
	for _, k in ipairs({ "questAccept", "questTurnIn", "repair", "repairGuild", "sellJunk", "releasePvP" }) do
		A[k] = false
	end
	A.announce = false
	stub("IsShiftKeyDown", function() return false end)
	stub("AcceptQuest", log("AcceptQuest"))
	stub("AcknowledgeAutoAcceptQuest", log("Ack"))
	stub("QuestFlagsPVP", function() return false end)
	stub("QuestGetAutoAccept", function() return false end)
	stub("CompleteQuest", log("CompleteQuest"))
	stub("IsQuestCompletable", function() return true end)
	stub("GetQuestMoneyToGet", function() return 0 end)
	stub("GetNumQuestCurrencies", function() return 0 end)
	stub("GetNumQuestChoices", function() return 1 end)
	stub("GetQuestReward", log("GetQuestReward"))
	stub("C_GossipInfo", {
		GetActiveQuests = function() return { { questID = 1, isComplete = false }, { questID = 2, isComplete = true } } end,
		GetAvailableQuests = function() return { { questID = 3, isIgnored = true }, { questID = 4 } } end,
		SelectActiveQuest = log("SelectActive"), SelectAvailableQuest = log("SelectAvailable"),
	})

	M.OnQuestDetail(); M.OnQuestProgress(); M.OnQuestComplete(); M.OnGossip()
	check("quests: off does nothing", #calls == 0)
	A.questAccept, A.questTurnIn = true, true
	M.OnGossip()
	check("gossip: finished quest first", calls.SelectActive and calls.SelectActive[1] == 2 and not calls.SelectAvailable)
	reset()
	A.questTurnIn = false
	M.OnGossip()
	check("gossip: skips ignored quests", calls.SelectAvailable and calls.SelectAvailable[1] == 4)
	A.questTurnIn = true
	reset()
	M.OnQuestDetail()
	check("accepts", calls.AcceptQuest ~= nil)
	reset()
	QuestFlagsPVP = function() return true end
	M.OnQuestDetail()
	check("PvP-flagging quest left alone", #calls == 0)
	QuestFlagsPVP = function() return false end
	QuestGetAutoAccept = function() return true end
	M.OnQuestDetail()
	check("auto-accept quest acknowledged", calls.Ack ~= nil and calls.AcceptQuest == nil)
	reset()
	IsShiftKeyDown = function() return true end
	M.OnQuestDetail(); M.OnQuestProgress(); M.OnQuestComplete(); M.OnGossip()
	check("Shift pauses all of it", #calls == 0)
	IsShiftKeyDown = function() return false end
	M.OnQuestProgress()
	check("turns in", calls.CompleteQuest ~= nil)
	reset()
	GetNumQuestCurrencies = function() return 1 end
	M.OnQuestProgress()
	check("quest that costs currency left alone", #calls == 0)
	GetNumQuestCurrencies = function() return 0 end
	GetQuestMoneyToGet = function() return 100 end
	M.OnQuestProgress(); M.OnQuestComplete()
	check("quest that costs gold left alone", #calls == 0)
	GetQuestMoneyToGet = function() return 0 end
	M.OnQuestComplete()
	check("single reward taken", calls.GetQuestReward and calls.GetQuestReward[1] == 1)
	reset()
	GetNumQuestChoices = function() return 0 end
	M.OnQuestComplete()
	check("no reward choice", calls.GetQuestReward and calls.GetQuestReward[1] == 0)
	reset()
	GetNumQuestChoices = function() return 3 end
	M.OnQuestComplete()
	check("a choice of rewards waits for you", #calls == 0)
	do
		local said, oldPrint, oldID = 0, ns.Print, rawget(_G, "GetQuestID")
		local id = 101
		rawset(_G, "GetQuestID", function() return id end)
		ns.Print = function() said = said + 1 end
		local was = ns.db.misc.auto.announce
		ns.db.misc.auto.announce = true
		M.choiceSaid = nil
		M.OnQuestComplete(); M.OnQuestComplete(); M.OnQuestComplete()
		check("and says so once for that quest", said == 1 and #calls == 0, said)
		id = 102
		M.OnQuestComplete()
		check("another quest with a choice says it again", said == 2)
		ns.db.misc.auto.announce = was
		ns.Print = oldPrint
		rawset(_G, "GetQuestID", oldID)
	end

	-- vendors
	stub("CanMerchantRepair", function() return true end)
	stub("GetRepairAllCost", function() return 5000, true end)
	stub("RepairAllItems", log("Repair"))
	stub("GetMoney", function() return 10000 end)
	stub("CanGuildBankRepair", function() return false end)
	stub("GetGuildBankWithdrawMoney", function() return 100000 end)
	stub("GetGuildBankMoney", function() return 100000 end)
	stub("C_MerchantFrame", { IsSellAllJunkEnabled = function() return true end, GetNumJunkItems = function() return 2 end, SellAllJunkItems = log("SellJunk") })
	reset()
	M.OnMerchant()
	check("vendor: off does nothing", #calls == 0)
	A.repair, A.sellJunk = true, true
	M.OnMerchant()
	check("junk goes before repairs", calls[1] == "SellJunk" and calls[2] == "Repair")
	check("repairs with your gold", calls.Repair and calls.Repair[1] == nil)
	reset()
	A.repairGuild = true
	CanGuildBankRepair = function() return true end
	M.Repair()
	check("repairs with guild funds", calls.Repair and calls.Repair[1] == true)
	reset()
	GetGuildBankWithdrawMoney = function() return 100 end
	M.Repair()
	check("guild limit too low: your gold", calls.Repair and calls.Repair[1] == nil)
	reset()
	GetGuildBankWithdrawMoney = function() return -1 end
	M.Repair()
	check("no guild limit", calls.Repair and calls.Repair[1] == true)
	reset()
	CanGuildBankRepair = function() return false end
	GetMoney = function() return 1 end
	M.Repair()
	check("can't afford it: no repair", #calls == 0)
	GetRepairAllCost = function() return 0, false end
	GetMoney = function() return 10000 end
	M.Repair()
	check("nothing to repair", #calls == 0)
	CanMerchantRepair = function() return false end
	GetRepairAllCost = function() return 5000, true end
	M.Repair()
	check("vendor can't repair", #calls == 0)
	C_MerchantFrame = { IsSellAllJunkEnabled = function() return true end, GetNumJunkItems = function() return 0 end, SellAllJunkItems = log("SellJunk") }
	M.SellJunk()
	check("no junk: nothing sold", #calls == 0)
	-- clients without Blizzard's sell-all button
	C_MerchantFrame = {}
	stub("C_Container", {
		GetContainerNumSlots = function(bag) return bag == 0 and 3 or 0 end,
		GetContainerItemInfo = function(_, slot)
			if slot == 1 then return { quality = 0 } end
			if slot == 2 then return { quality = 1 } end
			return { quality = 0, hasNoValue = true }
		end,
		UseContainerItem = log("Use"),
	})
	M.SellJunk()
	check("fallback sells only valuable grays", #calls == 1 and calls.Use[2] == 1)
	reset()

	-- release
	stub("RepopMe", log("Repop"))
	stub("IsInInstance", function() return true, "pvp" end)
	stub("C_DeathInfo", { GetSelfResurrectOptions = function() return {} end })
	M.OnDead()
	check("release: off does nothing", #calls == 0)
	A.releasePvP = true
	M.OnDead()
	check("releases in a battleground", calls.Repop ~= nil)
	reset()
	IsInInstance = function() return true, "arena" end
	M.OnDead()
	check("no release in arena", #calls == 0)
	IsInInstance = function() return false, "none" end
	M.OnDead()
	check("no release in the world", #calls == 0)
	IsInInstance = function() return true, "pvp" end
	C_DeathInfo = { GetSelfResurrectOptions = function() return { { name = "Soulstone" } } end }
	M.OnDead()
	check("self-resurrect: your choice", #calls == 0)

	for k, v in pairs(saved) do _G[k] = v end
	for _, k in ipairs({ "questAccept", "questTurnIn", "repair", "repairGuild", "sellJunk", "releasePvP" }) do A[k] = false end
	A.announce = true
end

-- Error Catcher
do
	local E, R, c = ns.Errors, ns.Report, ns.db.errors
	local saved = {}
	local function stub(name, v) saved[#saved + 1] = { name, rawget(_G, name) }; rawset(_G, name, v) end
	check("error catcher: quiet by default", c.sound == false and c.popup == false and c.blizzard == false and c.chat == "stinkie")
	check("it's a module, off while BugGrabber is loaded", ns.Modules.byId.errors ~= nil and E.CONFLICTS[1] == "!BugGrabber")
	local oldBugs = StinkieUIDB.bugs
	StinkieUIDB.bugs = { session = 4, list = {
		{ m = "old one", s = "OtherAddon/x.lua:1", n = 2, t = 100, ses = 3, v = "0.1" },
		{ m = "StinkieUI/Party.lua:9: last time", s = "StinkieUI/Party.lua:9", n = 1, t = 200, ses = 4, v = "0.2" },
	} }
	local handler, passed = nil, {}
	local previous = function(m) passed[#passed + 1] = m end
	stub("seterrorhandler", function(fn) handler = fn end)
	stub("geterrorhandler", function() return previous end)
	stub("debugstack", function() return "StinkieUI/Raid.lua:10: in function 'Layout'\nStinkieUI/Core.lua:5: in function 'Refresh'" end)
	stub("debuglocals", function() return "x = 1" end)
	stub("InCombatLockdown", function() return false end)
	stub("time", function() return 1000 end)
	stub("date", function() return "2026-11-15 12:00" end)
	local now = 100
	stub("GetTime", function() return now end)
	local sounds, lastKit = 0, nil
	stub("PlaySound", function(kit) sounds = sounds + 1; lastKit = kit end)
	stub("SOUNDKIT", { READY_CHECK = 111 })
	local master, timers = "0.8", {}
	stub("C_CVar", { GetCVar = function() return master end, SetCVar = function(_, v) master = v end })
	local oldAfter = C_Timer.After
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	local oldWas = StinkieUIDB.popVolumeWas
	StinkieUIDB.popVolumeWas = nil
	local said = {}
	local oldPrint = ns.Print
	ns.Print = function(_, m) said[#said + 1] = m end
	local wasInstalled, wasSession, wasPrev = E.installed, E.sessionId, E.previous
	E.installed, E.frame = false, nil

	-- another catcher loaded: ours stays out
	local oldConflict = ns.Modules.Conflict
	ns.Modules.Conflict = function() return "!BugGrabber" end
	check("BugGrabber loaded: the game's handler is left alone", E.Install() == false and handler == nil)
	ns.Modules.Conflict = function() return nil end
	check("installs as the game's error handler", E.Install() == true and handler == E.Handler and E.installed)
	check("a new session starts", E.sessionId == 5 and StinkieUIDB.bugs.session == 5)
	check("installing twice changes nothing", E.Install() == true and E.sessionId == 5)

	handler("Interface/AddOns/StinkieUI/Raid.lua:10: attempt to index a nil value")
	local list = StinkieUIDB.bugs.list
	local e = list[#list]
	check("an error is kept with where it happened and the values", #list == 3 and e.ses == 5 and e.n == 1
		and e.s:find("Raid.lua:10", 1, true) ~= nil and e.l == "x = 1" and e.v == ns.version)
	check("the game's own window isn't asked", #passed == 0)
	check("a Stinkie UI error says so in chat", #said == 1 and said[1]:find("in Stinkie UI", 1, true) ~= nil
		and said[1]:find("StinkieUI/Raid.lua:10", 1, true) ~= nil and said[1]:find("Interface", 1, true) == nil)
	check("no sound unless asked", sounds == 0)
	handler("Interface/AddOns/StinkieUI/Raid.lua:10: attempt to index a nil value")
	check("the same error again only counts up", #list == 3 and e.n == 2 and #said == 1)

	stub("debugstack", function() return "OtherAddon/main.lua:3: in function 'x'" end)
	now = 200
	handler("OtherAddon/main.lua:3: boom")
	check("another addon's error is kept without a chat line", #list == 4 and #said == 1 and not E.IsOurs(list[4]))
	c.chat = "all"
	handler("OtherAddon/main.lua:4: boom two")
	check("any addon's, when asked", #said == 2 and said[2]:find("in Stinkie UI", 1, true) == nil)
	handler("OtherAddon/main.lua:5: boom three")
	check("chat lines are spaced out", #said == 2 and #list == 6)
	c.chat = "none"
	now = 300
	c.sound, c.blizzard = true, true
	handler("OtherAddon/main.lua:6: boom four")
	check("never: no line; sound and the game's window when asked", #said == 2 and sounds == 1 and passed[1] == "OtherAddon/main.lua:6: boom four")
	check("the whisper sound by default, the game's volume untouched", lastKit == 3081 and master == "0.8" and #timers == 0)
	c.sound, c.blizzard, c.chat = false, false, "stinkie"
	c.soundName, c.volume = "readyCheck", 50
	E.PlaySound()
	check("the chosen sound, by the game's name for it", lastKit == 111)
	check("quieter: the game's volume drops for the sound", tonumber(master) == 0.4 and StinkieUIDB.popVolumeWas == "0.8" and #timers == 1)
	E.PlaySound()
	check("a second sound meanwhile doesn't save the lowered volume", tonumber(master) == 0.4 and StinkieUIDB.popVolumeWas == "0.8" and #timers == 1)
	timers[1]()
	check("and comes back after it", master == "0.8" and StinkieUIDB.popVolumeWas == nil)
	StinkieUIDB.popVolumeWas = "0.6"
	timers = {}
	E.PlaySound()
	check("while the queue pop holds the volume, it isn't touched", master == "0.8" and #timers == 0 and StinkieUIDB.popVolumeWas == "0.6")
	E.RestoreVolume()
	check("a volume left lowered by a reload is put back", master == "0.6" and StinkieUIDB.popVolumeWas == nil)
	c.soundName = "gone"
	check("an unknown choice falls back to the first sound", E.SoundKit("gone") == 3081)
	c.soundName, c.volume = "whisper", 100
	master = "0.8"

	stub("InCombatLockdown", function() return true end)
	handler("OtherAddon/main.lua:7: in combat")
	check("in combat the values aren't read", list[#list].l == nil and list[#list].s ~= nil)
	stub("InCombatLockdown", function() return false end)
	check("a broken catch never raises", pcall(handler, nil) and pcall(handler, {}))
	stub("debugstack", function() return "s" end)
	E.OnBlocked("ADDON_ACTION_BLOCKED", "OtherAddon", "CastSpellByName()")
	check("a blocked action is kept as an error", list[#list].m == "OtherAddon: the game blocked it from calling CastSpellByName().")

	-- the list is trimmed, oldest first
	c.keep = 10
	for i = 1, 12 do handler("OtherAddon/loop.lua:" .. i) end
	check("only the newest are kept", #list == 10 and list[#list].m == "OtherAddon/loop.lua:12" and list[1].m ~= "old one")
	c.keep = 50

	-- views, newest first
	StinkieUIDB.bugs.list = {
		{ m = "old one", s = "OtherAddon/x.lua:1", n = 2, t = 100, ses = 3, v = "0.1" },
		{ m = "StinkieUI/Party.lua:9: last time", s = "StinkieUI/Party.lua:9: in function 'a'\nline2\nline3\nline4\nline5", l = "name = \"Someone\"", n = 1, t = 200, ses = 4, v = "0.2" },
		{ m = "now A", s = "sA", n = 1, t = 300, ses = 5, v = "0.3" },
		{ m = "now B", s = "sB", l = "y = 2", n = 3, t = 400, ses = 5, v = "0.3" },
	}
	check("this session, newest first", #E.List("session") == 2 and E.List("session")[1].m == "now B")
	check("last session", #E.List("last") == 1 and E.List("last")[1].m:find("last time", 1, true) ~= nil)
	check("all", #E.List("all") == 4 and E.List("all")[4].m == "old one")
	local text = E.Text(E.List("session")[1])
	check("an error as text: count, when, version, message, stack, values",
		text == "[x3] 2026-11-15 12:00, Stinkie UI 0.3\nnow B\n\nStack:\nsB\n\nLocals:\ny = 2", text)

	-- the window
	E.view, E.index = "session", 1
	local oldSpecial = rawget(_G, "UISpecialFrames")
	rawset(_G, "UISpecialFrames", {})
	local f = E.Show()
	check("Escape closes the window (it's on the game's list for that)", UISpecialFrames[1] == "StinkieUIErrors" and _G.StinkieUIErrors == f)
	rawset(_G, "UISpecialFrames", oldSpecial)
	check("the window opens on the newest error of this session", f:IsShown() and f.title._text == "Errors: this session, 1 of 2" and f.edit:GetText() == text)
	f.next:GetScript("OnClick")(f.next)
	check("Older moves on", f.title._text == "Errors: this session, 2 of 2" and f.edit:GetText():find("now A", 1, true) ~= nil)
	f.next:GetScript("OnClick")(f.next)
	check("and stops at the last", f.title._text == "Errors: this session, 2 of 2")
	f.prev:GetScript("OnClick")(f.prev)
	f.prev:GetScript("OnClick")(f.prev)
	check("Newer stops at the first", f.title._text == "Errors: this session, 1 of 2")
	f.tabs[3]:GetScript("OnClick")(f.tabs[3])
	check("the All tab", E.view == "all" and f.title._text == "Errors: all, 1 of 4" and f.tabs[3].selected and not f.tabs[1].selected)
	f.edit:GetScript("OnTextChanged")(f.edit, true)
	check("typing puts the text back", f.edit:GetText() == f.shown)
	handler("StinkieUI/New.lua:1: while open")
	check("a new error shows up while the window is open", f.title._text == "Errors: all, 1 of 5")
	c.popup = true
	f:Hide()
	handler("StinkieUI/New.lua:2: pops")
	check("open on error, when asked", f:IsShown() and E.view == "session" and f.edit:GetText():find("pops", 1, true) ~= nil)
	c.popup = false

	-- the support report carries Stinkie UI's, with where, without the values
	local caught = R.CaughtErrors()
	local hasNames = false
	for _, x in ipairs(caught) do for _, w in ipairs(x.where) do if w:find("Someone", 1, true) then hasNames = true end end end
	check("report: only Stinkie UI's errors, four lines of where at most, no values", #caught == 3 and caught[3].msg:find("last time", 1, true) ~= nil
		and #caught[3].where == 4 and not hasNames, #caught)
	local report = R.Build()
	check("and they're in the report", report:find("From the Error Catcher", 1, true) ~= nil and report:find("StinkieUI/Party.lua:9: in function 'a'", 1, true) ~= nil
		and report:find("Someone", 1, true) == nil and report:find("old one", 1, true) == nil)

	local count = #StinkieUIDB.bugs.list
	f.wipe:GetScript("OnClick")(f.wipe)
	check("wipe asks first, saying how many", #StinkieUIDB.bugs.list == count and ns.dialog:IsShown()
		and ns.dialog.text._text:find("all " .. count .. " saved errors", 1, true) ~= nil and ns.dialog.yes.text._text == "Wipe")
	ns.dialog.no:GetScript("OnClick")(ns.dialog.no)
	check("Keep keeps them", #StinkieUIDB.bugs.list == count and not ns.dialog:IsShown())
	f.wipe:GetScript("OnClick")(f.wipe)
	ns.dialog.yes:GetScript("OnClick")(ns.dialog.yes)
	check("wipe empties it", #StinkieUIDB.bugs.list == 0 and f.title._text == "Errors: this session" and f.edit:GetText() == "No errors here.")
	f.wipe:GetScript("OnClick")(f.wipe)
	check("nothing saved: nothing to ask", not ns.dialog:IsShown())
	SlashCmdList.STINKIEUI("e")
	check("/st e closes the open window", not f:IsShown())
	SlashCmdList.STINKIEUI("errors")
	check("/st errors opens it", f:IsShown())
	f:Hide()
	E.Toggle()
	check("/stinkie errors opens it", f:IsShown())
	E.Toggle()
	check("and closes it", not f:IsShown())

	E.installed, E.sessionId, E.previous = wasInstalled, wasSession, wasPrev
	C_Timer.After = oldAfter
	StinkieUIDB.popVolumeWas = oldWas
	ns.Modules.Conflict = oldConflict
	ns.Print = oldPrint
	StinkieUIDB.bugs = oldBugs
	for i = #saved, 1, -1 do rawset(_G, saved[i][1], saved[i][2]) end
end

-- the entry in the game's own options: what Stinkie UI is, and a button that stands out
do
	local O = ns.Options
	local registered
	local oldSettings, oldPanel = rawget(_G, "Settings"), rawget(_G, "SettingsPanel")
	rawset(_G, "Settings", { RegisterCanvasLayoutCategory = function(panel, name) registered = name; return {} end, RegisterAddOnCategory = function() end })
	rawset(_G, "SettingsPanel", nil)
	O:Init()
	local p = O.gamePanel
	check("the game's options get a Stinkie UI entry", registered == "Stinkie UI" and p ~= nil)
	check("it says what the addon is, with the version", p.tagline._text:find("modular", 1, true) ~= nil and p.tagline._text:find(tostring(ns.version), 1, true) ~= nil)
	check("and how many modules there are", p.about._text:find(tostring(#ns.Modules.LIST) .. " modules", 1, true) ~= nil)
	check("the options button has the accent box around it", p.open.text._text == "Open Stinkie UI options" and p.open:GetHeight() == 34)
	local opened
	local oldToggle, oldOpen = ns.ToggleOptions, ns.Modules.Open
	ns.ToggleOptions = function() opened = "options" end
	ns.Modules.Open = function(view) opened = view end
	local was = O.window
	O.window = nil
	p.open:GetScript("OnClick")(p.open)
	check("it opens the options", opened == "options")
	p.modules:GetScript("OnClick")(p.modules)
	check("Choose modules opens the module list", opened == "list")
	O.window = was
	ns.ToggleOptions, ns.Modules.Open = oldToggle, oldOpen
	rawset(_G, "Settings", oldSettings)
	rawset(_G, "SettingsPanel", oldPanel)
end

-- Boss Warnings
do
	local BW, c = ns.BossWarnings, ns.db.bossWarnings
	local oldCV = MOCK.cvars
	MOCK.cvars = { combatWarningsEnabled = "0", encounterWarningsEnabled = "0", encounterWarningsLevel = "0",
		encounterWarningsHideIfNotTargetingPlayer = "0", encounterTimelineEnabled = "1" }
	local cv = MOCK.cvars
	check("boss warnings: a module with its own page", ns.Modules.byId.bossWarnings ~= nil and ns.Modules.byPage["Boss Warnings"] ~= nil)
	check("defaults: your font, thin outline, the game's sizes", c.font == true and c.outline == "OUTLINE" and c.critical == 0 and c.medium == 0 and c.minor == 0)
	check("off while the game's master switch is off", BW.Available() and not BW.Enabled() and not BW.Timeline())
	BW.SetEnabled(true)
	check("on: the master switch and the text warnings", cv.combatWarningsEnabled == "1" and cv.encounterWarningsEnabled == "1" and BW.Enabled() and BW.Timeline())
	BW.SetEnabled(false)
	check("off: only the text warnings, the timeline keeps the master switch", cv.combatWarningsEnabled == "1" and cv.encounterWarningsEnabled == "0" and not BW.Enabled() and BW.Timeline())
	BW.SetTimeline(false)
	check("the timeline has its own switch", cv.encounterTimelineEnabled == "0" and not BW.Timeline())
	check("all warnings by default", BW.Level() == "minor")
	BW.SetLevel("critical")
	check("critical only", cv.encounterWarningsLevel == "2" and BW.Level() == "critical")
	BW.SetLevel("medium")
	check("medium and up", cv.encounterWarningsLevel == "1" and BW.Level() == "medium")
	BW.SetOnlyMine(true)
	check("only the ones aimed at me", cv.encounterWarningsHideIfNotTargetingPlayer == "1" and BW.OnlyMine())

	-- the look: after the game sets up a warning's text
	local function fakeText()
		local fs = { font = { "gameFont", 24, "SLUG" }, sets = 0 }
		fs.Init = function(self) self.font = { "gameFont", 24, "SLUG" } end -- Blizzard puts its own font back
		fs.GetFont = function(self) return self.font[1], self.font[2], self.font[3] end
		fs.SetFont = function(self, p, s, f) self.font = { p, s, f }; self.sets = self.sets + 1 end
		return fs
	end
	local texts, hooks = {}, {}
	for _, entry in ipairs(BW.FRAMES) do
		texts[entry[2]] = fakeText()
		rawset(_G, entry[1], { View = { Text = texts[entry[2]] } })
	end
	local oldHook = hooksecurefunc
	local hookCount = 0
	hooksecurefunc = function(t, name, fn) if name == "Init" then hooks[t] = fn; hookCount = hookCount + 1 end end
	BW.Hook()
	BW.Hook()
	hooksecurefunc = oldHook
	local crit, minor = texts.critical, texts.minor
	check("each of the three texts is watched, once", hookCount == 3 and type(hooks[crit]) == "function" and type(hooks[minor]) == "function", hookCount)
	crit:Init()
	hooks[crit](crit)
	check("your font and outline, at the game's size", crit.font[1] == ns.GetFontPath() and crit.font[2] == 24 and crit.font[3] == ns.OutlineFlags("OUTLINE"))
	c.critical = 40
	BW:Refresh()
	check("a size of your own, straight away", crit.font[2] == 40 and crit.font[1] == ns.GetFontPath())
	check("only for that kind of warning", minor.font[1] == "gameFont" and minor.sets == 0)
	minor:Init()
	hooks[minor](minor)
	check("minor keeps the game's size", minor.font[2] == 24 and minor.font[1] == ns.GetFontPath())
	c.font = false
	BW:Refresh()
	check("the game's font, your size", crit.font[1] == "gameFont" and crit.font[3] == "SLUG" and crit.font[2] == 40)
	c.critical = 0
	BW:Refresh()
	check("everything back to the game's", crit.font[1] == "gameFont" and crit.font[2] == 24 and crit.font[3] == "SLUG")
	c.font, c.outline = true, "THICKOUTLINE"
	crit:Init()
	hooks[crit](crit)
	check("the next warning starts from the game's font again", crit.font[2] == 24 and crit.font[3] == ns.OutlineFlags("THICKOUTLINE"))
	c.outline = "OUTLINE"

	-- long warnings: the game's box is lifted
	do
		check("long warnings aren't cut by default", c.noCut == true and c.wrapWidth == 700)
		local fs = fakeText()
		local w, h, scale, textWidth = "game", "game", 0.6, 300
		fs.SetWidth = function(_, v) w = v end
		fs.SetHeight = function(_, v) h = v end
		fs.SetTextScale = function(_, v) scale = v end
		fs.GetUnboundedStringWidth = function() return textWidth end
		check("a short warning: one line, as wide as its text, at full size", BW.Fit(fs, 700) == true and w == 0 and h == 0 and scale == 1)
		textWidth = 1500
		BW.Fit(fs, 700)
		check("a long one wraps at the widest line, as tall as it needs", w == 700 and h == 0 and scale == 1)
		BW.Fit(fs, 0)
		check("no widest line: always one line", w == 0 and h == 0)
		fs.GetUnboundedStringWidth = function() return nil end
		w, h = "game", "game"
		check("a width the game hides: the box is left as the game set it", BW.Fit(fs, 700) == false and w == "game" and h == "game")
		check("a text without these calls is left alone", BW.Fit(fakeText(), 700) == false)
		-- through the hook, and off
		local t2 = fakeText()
		local w2
		t2.SetWidth = function(_, v) w2 = v end
		t2.SetHeight = function() end
		t2.SetTextScale = function() end
		t2.GetUnboundedStringWidth = function() return 2000 end
		rawset(_G, "CriticalEncounterWarnings", { View = { Text = t2 } })
		local fn
		local old = hooksecurefunc
		hooksecurefunc = function(t, name, f) if t == t2 then fn = f end end
		BW.Hook()
		hooksecurefunc = old
		fn(t2)
		check("a new warning gets the room", w2 == 700)
		c.noCut = false
		w2 = nil
		fn(t2)
		check("off: the game's box", w2 == nil)
		c.noCut = true
	end

	-- a game version without them
	local oldGet = C_CVar.GetCVar
	C_CVar.GetCVar = function() return nil end
	check("no boss warnings in this game version: nothing to switch", not BW.Available() and not BW.Enabled() and pcall(BW.SetEnabled, true))
	C_CVar.GetCVar = oldGet
	for _, entry in ipairs(BW.FRAMES) do rawset(_G, entry[1], nil) end
	check("no frames: nothing breaks", pcall(BW.Hook))
	MOCK.cvars = oldCV
end

-- Quick Buy
do
	local M, QB, q = ns.Misc, ns.Misc.QuickBuy, ns.db.misc.quickBuy
	local saved = {}
	local function stub(name, v) saved[#saved + 1] = { name, rawget(_G, name) }; rawset(_G, name, v) end
	check("quick buy: on by default, the extras off", q.enabled == true and q.skipConfirm == false and q.bankRefund == false)
	-- slot 1: arrows, 5 silver for 200, stacks of 1000. slot 2: a chest for 700 of a currency. slot 3: 2 left in stock.
	local items = {
		{ name = "Arrow", price = 500, stackCount = 200, numAvailable = -1, texture = 1 },
		{ name = "Chest", price = 0, stackCount = 1, numAvailable = -1, hasExtendedCost = true, texture = 2 },
		{ name = "Rare", price = 100, stackCount = 1, numAvailable = 2, texture = 3 },
	}
	local maxStack, money, conquest, bought = { 1000, 1, 20 }, 2600, 1500, {}
	stub("C_MerchantFrame", { GetItemInfo = function(i) return items[i] end })
	stub("GetMerchantItemMaxStack", function(i) return maxStack[i] end)
	stub("GetMerchantItemLink", function(i) return items[i] and ("[" .. items[i].name .. "]") end)
	stub("GetMerchantItemCostItem", function(i, n) if i == 2 and n == 1 then return 9, 700, "currency:1", "Conquest" end end)
	local oldBrand = ns.BRAND
	ns.BRAND = { plum = { 0.5, 0.2, 0.4 } }
	stub("GetMoney", function() return money end)
	stub("BuyMerchantItem", function(i, n) bought[#bought + 1] = { i, n } end)
	stub("C_CurrencyInfo", { GetCurrencyInfoFromLink = function() return { quantity = conquest } end, GetCoinTextureString = function(c) return c .. "c" end })
	stub("C_Container", { GetContainerNumFreeSlots = function(bag) return bag == 0 and 4 or 0, 0 end })
	stub("MerchantFrame", { selectedTab = 1, IsShown = function() return true end })
	local shift = true
	stub("IsShiftKeyDown", function() return shift end)
	stub("GetCurrentKeyboardFocus", function() return nil end)
	local said = {}
	local oldPrint = ns.Print
	ns.Print = function(_, m) said[#said + 1] = m end

	local d = QB.Info(1)
	check("a bundle item: sold 200 at a time, 1000 to a stack", d.bundle == 200 and d.stack == 1000)
	check("max: what your gold pays for (5 purchases)", d.afford == 1000 and d.max == 1000, d.afford .. " " .. d.max)
	check("a typed number rounds down to whole purchases", QB.Clamp(d, 450) == 400 and QB.Clamp(d, 150) == 0)
	check("and never more than you can pay for", QB.Clamp(d, 99999) == 1000)
	check("the total", QB.CostText(d, 400) == "1000c")
	money = 500 * 30
	check("more gold than bag space: max is what fits (4 slots)", QB.Info(1).afford == 6000 and QB.Info(1).max == 4000)
	check("buys a stack at a time", QB.Buy(1, 2300) == 2200 and #bought == 3 and bought[1][2] == 1000 and bought[3][2] == 200 and bought[1][1] == 1)
	check("says what it bought", #said == 1 and said[1]:find("2200x", 1, true) ~= nil)
	bought = {}
	d = QB.Info(2)
	check("a currency cost: max from what you have (1500 / 700)", d.afford == 2 and d.max == 2 and QB.CostText(d, 2) == "1400 |T9:14:14:0:0|t", QB.CostText(d, 2))
	check("no icon known: the currency's name", QB.CostText({ bundle = 1, price = 0, costs = { { value = 3, name = "Honor" } } }, 2) == "6 Honor")
	check("items that don't stack are bought one by one", QB.Buy(2, 5) == 2 and #bought == 2 and bought[1][2] == 1)
	bought = {}
	check("the vendor's stock limits it", QB.Info(3).afford == 2)
	check("a list that changed under the box buys nothing", QB.Buy(3, 1, "[Other]") == 0 and #bought == 0)
	check("an empty slot: nothing", QB.Info(9) == nil and QB.Open(9) == nil)

	-- the box
	local split = MOCK.NewObj("Frame", "StackSplitFrame", UIParent)
	local button = MOCK.NewObj("Button", nil, UIParent)
	button.GetID = function() return 1 end
	QB.OnClick(button, "LeftButton")
	check("Shift + left click is left to the game", QB.frame == nil or not QB.frame:IsShown())
	shift = false
	QB.OnClick(button, "RightButton")
	check("a plain right click too", QB.frame == nil or not QB.frame:IsShown())
	shift = true
	QB.OnClick(button, "RightButton")
	local f = QB.frame
	check("Shift + right click opens the box and closes the game's split box", f ~= nil and f:IsShown() and not split:IsShown())
	check("it starts at one purchase and shows the total", f.edit:GetText() == "200" and f.cost._text == "Total: 500c", f.cost._text)
	check("the buttons say how many", f.stack.text._text == "Stack (1000)" and f.max.text._text == "Max (4000)")
	f.max:GetScript("OnClick")(f.max)
	check("Max fills it in", f.edit:GetText() == "4000")
	f.edit:SetText("400")
	f.more:GetScript("OnClick")(f.more)
	check("the right arrow adds one purchase", f.edit:GetText() == "600" and f.cost._text == "Total: 1500c")
	f.less:GetScript("OnClick")(f.less)
	f.less:GetScript("OnClick")(f.less)
	f.less:GetScript("OnClick")(f.less)
	check("the left arrow takes one off, never below one purchase", f.edit:GetText() == "200")
	f.edit:SetText("6000")
	f.more:GetScript("OnClick")(f.more)
	check("and never above what you can pay for", f.edit:GetText() == "6000")
	local painted
	f.buy.bg.SetColorTexture = function(_, r, g, b) painted = { r, g, b } end
	f.buy:GetScript("OnEnter")(f.buy)
	check("a button lights up under the mouse", painted and math.abs(painted[1] - 0.3) < 0.001 and math.abs(painted[2] - 0.12) < 0.001)
	f.buy:GetScript("OnLeave")(f.buy)
	check("and goes back when the mouse leaves", painted[1] == 0.15)
	f.buy.bg.SetColorTexture = nil
	f.stack:GetScript("OnClick")(f.stack)
	f.buy:GetScript("OnClick")(f.buy)
	check("Buy buys and closes", #bought == 1 and bought[1][2] == 1000 and not f:IsShown())
	bought = {}
	QB.OnClick(button, "RightButton")
	f.edit:SetText("600")
	f.edit:GetScript("OnEnterPressed")(f.edit)
	check("Enter buys the typed number", #bought == 1 and bought[1][2] == 600 and not f:IsShown())
	bought = {}
	QB.OnClick(button, "RightButton")
	f.edit:GetScript("OnEscapePressed")(f.edit)
	check("Escape closes without buying", #bought == 0 and not f:IsShown())
	MerchantFrame.selectedTab = 2
	QB.OnClick(button, "RightButton")
	check("not on the buyback tab", not f:IsShown())
	MerchantFrame.selectedTab = 1
	GetCurrentKeyBoardFocus = function() return {} end
	QB.OnClick(button, "RightButton")
	check("not while typing in chat", not f:IsShown())
	GetCurrentKeyBoardFocus = function() return nil end
	q.enabled = false
	QB.OnClick(button, "RightButton")
	check("off: nothing", not f:IsShown())
	q.enabled = true

	-- the game's "are you sure" popup on an ordinary purchase
	local hidden = {}
	stub("StaticPopup_Hide", function(w) hidden[#hidden + 1] = w end)
	MerchantFrame.itemIndex, MerchantFrame.count = 3, 1
	M.OnPopup("CONFIRM_PURCHASE_TOKEN_ITEM")
	check("ordinary purchases still ask by default", #bought == 0 and #hidden == 0)
	q.skipConfirm = true
	M.OnPopup("CONFIRM_PURCHASE_TOKEN_ITEM")
	check("the option answers it", #bought == 1 and bought[1][1] == 3 and hidden[1] == "CONFIRM_PURCHASE_TOKEN_ITEM")
	M.OnPopup("CONFIRM_PURCHASE_ITEM_DELAYED")
	check("the limited-currency warning is never skipped", #bought == 1)
	q.skipConfirm = false

	-- warband bank: the "can no longer be refunded" question
	local bank = {}
	stub("C_Bank", { AutoDepositItemsIntoBank = function(t) bank[#bank + 1] = { "all", t } end })
	C_Container.UseContainerItem = function(b, s, _, t) bank[#bank + 1] = { "use", b, s, t } end
	C_Container.PickupContainerItem = function(b, s) bank[#bank + 1] = { "pickup", b, s } end
	local oldBank = Enum.BankType
	Enum.BankType = { Account = 2 }
	local item = { GetItemLocation = function() return { GetBagAndSlot = function() return 1, 7 end } end }
	hidden = {}
	M.OnPopup("ACCOUNT_BANK_DEPOSIT_NO_REFUND_CONFIRM", { itemToDeposit = item })
	check("off: the bank question waits for you", #bank == 0 and #hidden == 0)
	q.bankRefund = true
	M.OnPopup("ACCOUNT_BANK_DEPOSIT_NO_REFUND_CONFIRM", { itemToDeposit = item })
	check("on: the item goes into the warband bank and the question closes", #bank == 1 and bank[1][1] == "use" and bank[1][2] == 1 and bank[1][3] == 7 and bank[1][4] == 2 and #hidden == 1)
	bank, hidden = {}, {}
	M.OnPopup("ACCOUNT_BANK_DEPOSIT_NO_REFUND_CONFIRM", { itemToDeposit = item, targetItemLocation = { GetBagAndSlot = function() return 13, 4 end } })
	check("dropped on a bank slot: placed there", #bank == 1 and bank[1][1] == "pickup" and bank[1][2] == 13 and bank[1][3] == 4 and #hidden == 1)
	bank, hidden = {}, {}
	M.OnPopup("ACCOUNT_BANK_DEPOSIT_ALL_NO_REFUND_CONFIRM")
	check("deposit all: done", #bank == 1 and bank[1][1] == "all" and #hidden == 1)
	bank, hidden = {}, {}
	M.OnPopup("ACCOUNT_BANK_DEPOSIT_NO_REFUND_CONFIRM", nil)
	check("nothing to go on: the question stays", #bank == 0 and #hidden == 0)
	M.OnPopup("USE_NO_REFUND_CONFIRM")
	check("other refund questions are left alone", #bank == 0 and #hidden == 0)
	q.bankRefund = false
	Enum.BankType = oldBank
	ns.Print = oldPrint
	ns.BRAND = oldBrand
	rawset(_G, "StackSplitFrame", nil)
	for i = #saved, 1, -1 do rawset(_G, saved[i][1], saved[i][2]) end
end

-- the Group Finder's Premade Groups title gets the font on the text itself
do
	local GF = ns.GlobalFont
	local label = MOCK.NewObj("FontString", nil, UIParent)
	local font = { "Fonts\\MORPHEUS.TTF", 22, "" }
	label.GetFont = function() return font[1], font[2], font[3] end
	label.SetFont = function(_, p, s, f) font = { p, s, f } end
	local old = rawget(_G, "LFGListFrame")
	local first = MOCK.NewObj("FontString", nil, UIParent)
	local firstFont = { "Fonts\\MORPHEUS.TTF", 12, "" }
	first.GetFont = function() return firstFont[1], firstFont[2], firstFont[3] end
	first.SetFont = function(_, p, s, f) firstFont = { p, s, f } end
	rawset(_G, "LFGListFrame", { CategorySelection = { Label = label, CategoryButtons = { { Label = first }, {} } } })
	local was = ns.db.globalFont
	ns.db.globalFont = true
	GF:Apply()
	check("Premade Groups title: the chosen font, same size", font[1] == ns.GetFontPath() and font[2] == 22, tostring(font[1]))
	check("the first category button (Questing / Arenas) too", firstFont[1] == ns.GetFontPath() and firstFont[2] == 12)
	ns.db.globalFont = false
	GF:Apply()
	check("font off: the title gets the game's font back", font[1] == "Fonts\\MORPHEUS.TTF" and font[2] == 22)
	check("and so does the button", firstFont[1] == "Fonts\\MORPHEUS.TTF")
	ns.db.globalFont = was
	GF:Apply()
	rawset(_G, "LFGListFrame", old)
end

-- Character Sheet: window opacity reaches what's on screen
do
	local CS = ns.CharacterSheet
	local panel = MOCK.NewObj("Frame", "OpacityPanel", UIParent)
	local fill = {}
	panel.SUIFlat = { tex = { SetColorTexture = function(_, _, _, _, a) fill.a = a end } }
	local model = MOCK.NewObj("Frame", "OpacityModel", panel)
	local ch = ns.db.character
	local oldAlpha = ch.frameAlpha
	ch.frameAlpha = 0.4
	local tex = CS.WideBackground(model, panel)
	check("wide background built", tex ~= nil and tex ~= false, tex)
	check("window opacity reaches the picture", panel.SUIWide:GetAlpha() == 0.4, panel.SUIWide:GetAlpha())
	check("no second layer under the picture", fill.a == 0, fill.a)
	panel.SUIWide:Hide()
	CS.PaintWindowFill(panel)
	check("other tabs use the fill", fill.a == 0.4, fill.a)
	ch.frameAlpha = oldAlpha

	-- same darkness inside and out: one pane, so no join can show
	local oldDim, oldOuter = ch.dim, ch.outerDim
	ch.dim, ch.outerDim = 0.65, 0.65
	CS.WideBackground(model, panel)
	local p = panel.SUIWide.panes
	check("equal shades are one pane", p[5]:IsShown() and not p[1]:IsShown() and not p[3]:IsShown())
	ch.dim, ch.outerDim = 0.25, 0.65
	CS.WideBackground(model, panel)
	check("different shades get their panes", p[1]:IsShown() and p[5]:IsShown())
	ch.dim, ch.outerDim = oldDim, oldOuter
	panel.SUIWide:Hide()

	-- no black lines over the whole-window picture
	local edges = {}
	local realEdge = ns.SetBorderColor
	ns.SetBorderColor = function(frame, _, _, _, a) edges[frame] = a; return realEdge(frame, 0, 0, 0, a) end
	local cf, scene = CharacterFrame, CharacterModelScene
	local oldBg = ch.background
	ch.background = "dark"
	CS.ApplySkin("Character")
	CS.ApplyBackground(scene)
	check("art reaches the window edge", cf.SUIWide:IsShown() and edges[cf.SUIFlat] == 0, edges[cf.SUIFlat])
	check("no line around the character", edges[scene] == 0, edges[scene])
	CS.ApplySkin("Character")
	check("skinning again keeps it off", edges[scene] == 0, edges[scene])
	ch.background = "blizzard"
	CS.ApplyBackground(scene)
	check("plain window keeps its border", edges[cf.SUIFlat] == 1 and edges[scene] == 1, edges[scene])
	ch.background = oldBg
	CS.ApplyBackground(scene)
	ns.SetBorderColor = realEdge

	-- camp pictures lose their dark edge
	do
		local oldInfo, coords = C_Texture.GetAtlasInfo, nil
		rawset(C_Texture, "GetAtlasInfo", function() return { file = 1, leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1, width = 100, height = 100 } end)
		local tex = { SetTexture = function() end, SetTexCoord = function(_, a, b, c2, d) coords = { a, b, c2, d } end }
		CS.SetAtlasCropped(tex, "x", 100, 100, 0.03)
		check("picture edge trimmed", math.abs(coords[1] - 0.03) < 1e-6 and math.abs(coords[4] - 0.97) < 1e-6, coords[1])
		CS.SetAtlasCropped(tex, "x", 100, 100)
		check("custom art keeps its edge", coords[1] == 0 and coords[4] == 1)
		rawset(C_Texture, "GetAtlasInfo", oldInfo)
	end
	local choices = CS.BackgroundChoices()
	check("Blizzard background gone", choices[1][1] == "dark")
	local migBg = { version = 15, units = {}, character = { background = "blizzard" } }
	ns.Migrate(migBg)
	check("Blizzard background moves to flat dark", migBg.character.background == "dark")

	-- durability line
	check("full durability, full line", CS.DurabilityHeight(1, 40) == 40)
	check("half worn, half line", CS.DurabilityHeight(0.5, 40) == 20)
	check("broken still shows", CS.DurabilityHeight(0, 40) == 2)
	check("durability line stays on the icon", CS.DurabilityHeight(1.5, 40) == 40)
	local d = ns.defaults.character
	check("character defaults", d.frameAlpha == 1 and d.dim == 0.65 and d.outerDim == 0.65)
end
flushErrors("new options")

-- options search finds pages
ns:ToggleOptions()
ns.Options.search:SetText("buff")
local sh = ns.Options.search:GetScript("OnTextChanged"); if sh then sh(ns.Options.search) end
check("options search active", ns.Options.searchActive == true and ns.Options.searchIndex ~= nil)
ns.Options.search:SetText("")
if sh then sh(ns.Options.search) end
check("options search off", ns.Options.searchActive == false)
ns:ToggleOptions()
flushErrors("0.33")

-- 0.34: target found by its nameplate frame (secret-proof)
local plateA, plateB = MOCK.NewObj("Frame", nil, UIParent), MOCK.NewObj("Frame", nil, UIParent)
local oldGet = C_NamePlate.GetNamePlateForUnit
rawset(C_NamePlate, "GetNamePlateForUnit", function(u) if u == "target" then return plateA end end)
do
	-- a carrier gets one flag: ours, whether from the classification or from the carry aura
	local NP = ns.Nameplates
	local all = {}
	for _, carry in ipairs(NP.CARRY_GROUPS) do
		for id in pairs(carry.ids) do all[id] = carry.style or "orb" end
	end
	check("Horde flags look like the Horde carrier", all[23333] == "FlagCarrierHorde" and all[156618] == "FlagCarrierHorde")
	check("Alliance flags look like the Alliance carrier", all[23335] == "FlagCarrierAlliance" and all[156621] == "FlagCarrierAlliance")
	check("Eye of the Storm flag is the white flag", all[34976] == "FlagCarrierNeutral")
	check("orbs keep their icon", all[121164] == "orb" and all[121177] == "orb")
	local b = CreateFrame("Frame")
	b.Icon = b:CreateTexture()
	b.Cooldown = CreateFrame("Frame")
	ns.CreateBackdrop(b, 1)
	NP.DecorateCarry("FlagCarrierNeutral", b, CreateFrame("Frame"))
	check("aura icon is hidden for our flag", b.Icon:GetAlpha() == 0 and b.SUIBorder.bg:GetAlpha() == 0, tostring(b.Icon:GetAlpha()))
	check("our flag is on the button", b.SUIFlag._tex == ns.MEDIA.flag, tostring(b.SUIFlag._tex))
	local BG, old = ns.BGEnemies, ns.BGEnemies.ClassificationStyle
	local aura = CreateFrame("Frame")
	local plate = { unit = "nameplate1", Carrier = CreateFrame("Frame"):CreateTexture(), FlagAura = aura }
	BG.ClassificationStyle = function() return ns.CARRIER_STYLE.FlagCarrierNeutral end
	NP.UpdateCarrier(plate)
	check("classification shown, the aura steps aside", aura:GetAlpha() == 0, aura:GetAlpha())
	BG.ClassificationStyle = function() return nil end
	NP.UpdateCarrier(plate)
	check("no classification, the aura stands in", aura:GetAlpha() == 1, aura:GetAlpha())
	BG.ClassificationStyle = old
end
check("target plate by frame", ns.Nameplates.IsTargetPlate({ nameplate = plateA, unit = "nameplate1" }) == true)
check("other plate not target", ns.Nameplates.IsTargetPlate({ nameplate = plateB, unit = "nameplate2" }) == false)
-- target marker on a real plate: built by plate setup, follows the marker event
do
	local plate = MOCK.NewObj("Frame", nil, UIParent)
	rawset(C_NamePlate, "GetNamePlateForUnit", function(u) if u == "nameplate9" then return plate end end)
	local oldPlates = C_NamePlate.GetNamePlates
	rawset(C_NamePlate, "GetNamePlates", function() return { plate } end)
	local oldIndex, oldSet = GetRaidTargetIndex, SetRaidTargetIconTexture
	local index, set = 4, nil
	GetRaidTargetIndex = function() return index end
	SetRaidTargetIconTexture = function(_, i) set = i end
	ns.Nameplates.SetupPlate("nameplate9")
	local f = plate.SUIFrame
	check("plate built", f ~= nil and f.unit == "nameplate9")
	do
		local oldWidgets, plain = UnitNameplateShowsWidgetsOnly, MOCK.NewObj("Frame", nil, UIParent)
		local realGet = C_NamePlate.GetNamePlateForUnit
		UnitNameplateShowsWidgetsOnly = function() return true end
		rawset(C_NamePlate, "GetNamePlateForUnit", function() return plain end)
		ns.Nameplates.SetupPlate("nameplate8")
		check("widget-only plate is left alone", plain.SUIFrame and plain.SUIFrame.unit == nil)
		UnitNameplateShowsWidgetsOnly = oldWidgets
		rawset(C_NamePlate, "GetNamePlateForUnit", realGet)
	end
	check("plate marker shown on setup", f.Marker:IsShown() and set == 4, set)
	index = nil
	ns.Nameplates.driver:GetScript("OnEvent")(ns.Nameplates.driver, "RAID_TARGET_UPDATE")
	check("plate marker follows the event", not f.Marker:IsShown())
	index = 2
	ns.db.nameplates.friendlyMarker = false
	ns.Nameplates.UpdateMarker(f)
	check("plate marker off", not f.Marker:IsShown())
	ns.db.nameplates.friendlyMarker = true
	-- a quest mark on enemies your quests want
	do
		local NP, c = ns.Nameplates, ns.db.nameplates
		local oldQ = rawget(_G, "C_QuestLog")
		local wanted = true
		rawset(_G, "C_QuestLog", { UnitIsRelatedToActiveQuest = function(u) return wanted and u == "nameplate9" end })
		local wasFriendly = f.friendly
		local d = ns.defaults.nameplates
		check("quest mark: on by default, left of the bar, 6 to the right", d.questIcon == true and d.questIconAnchor == "LEFT"
			and d.questIconX == 6 and d.questIconY == 0 and f.QuestIcon ~= nil)
		check("a friendly plate has no mark", not f.QuestIcon:IsShown())
		f.friendly = false
		c.questIcon = true
		NP.UpdateQuestIcon(f)
		check("on: an enemy your quest wants gets the mark", f.QuestIcon:IsShown())
		wanted = false
		NP.driver:GetScript("OnEvent")(NP.driver, "QUEST_LOG_UPDATE")
		check("quest done: the mark goes when the quest log changes", not f.QuestIcon:IsShown())
		wanted = true
		f.friendly = true
		NP.UpdateQuestIcon(f)
		check("never on friendly plates", not f.QuestIcon:IsShown())
		f.friendly = false
		c.questIcon = false
		NP.UpdateQuestIcon(f)
		check("off: no mark", not f.QuestIcon:IsShown())
		local function pt(t) return table.concat({ NP.QuestIconPoint(t) }, " ") end
		check("quest mark: left of the health bar", pt({}) == "RIGHT LEFT -3 0" and pt(d) == "RIGHT LEFT 3 0")
		check("right, above and below", pt({ questIconAnchor = "RIGHT" }) == "LEFT RIGHT 3 0"
			and pt({ questIconAnchor = "TOP" }) == "BOTTOM TOP 0 3" and pt({ questIconAnchor = "BOTTOM" }) == "TOP BOTTOM 0 -3")
		check("moved by X and Y", pt({ questIconAnchor = "TOP", questIconX = 10, questIconY = -5 }) == "BOTTOM TOP 10 -2"
			and pt({ questIconX = -7, questIconY = 4 }) == "RIGHT LEFT -10 4")
		rawset(_G, "C_QuestLog", { UnitIsRelatedToActiveQuest = function() error("no") end })
		check("the game refusing the question: no mark, no error", NP.IsQuestUnit("nameplate9") == false)
		rawset(_G, "C_QuestLog", nil)
		check("a client without the question: no mark", NP.IsQuestUnit("nameplate9") == false)
		f.friendly = wasFriendly
		rawset(_G, "C_QuestLog", oldQ)
	end
	f.nameFormat = nil
	ns.db.nameplates.friendlyNameFormat = "last"
	local oldUnitName = UnitName
	UnitName = function() return "Stormwind Guard" end
	ns.Nameplates.SetupPlate("nameplate9")
	check("plate name follows the option", f.Name:GetText() == "Guard", f.Name:GetText())
	ns.db.nameplates.friendlyNameFormat = "full"
	UnitName = oldUnitName
	GetRaidTargetIndex, SetRaidTargetIconTexture = oldIndex, oldSet
	rawset(C_NamePlate, "GetNamePlates", oldPlates)
end
flushErrors("plate marker")
rawset(C_NamePlate, "GetNamePlateForUnit", oldGet)
check("important aura marker default", ns.db.nameplates.important.auraMarker == true and ns.db.nameplates.important.auraIDs[1] == "8178")
flushErrors("0.34")

-- 0.34.1: each flag sits under the score of the team carrying it
local FL = ns.FlagCap.Logic
local sl = FL.Slots({ { faction = "Alliance", carrier = { name = "Wind" } } }, "SIDE", false)
check("Horde carrier of the Alliance flag goes right, left empty", sl[1] == nil and sl[2] and sl[2].carrier.name == "Wind")
sl = FL.Slots({ { faction = "Alliance" }, { faction = "Horde" } }, "SIDE", false)
check("both flags under their carriers' scores", sl[1].faction == "Horde" and sl[2].faction == "Alliance")
sl = FL.Slots({ { faction = "Alliance" } }, "SIDE", true)
check("swapped sides", sl[1].faction == "Alliance")
sl = FL.Slots({ { faction = "Alliance" } }, "STACK", false)
check("stack fills from top", sl[1].faction == "Alliance")
check("unknown art keeps the nearest team", FL.NearestFaction({ Alliance = { x = 0.5, y = 0.2 }, Horde = { lastX = 0.5, lastY = 0.8 } }, 0.52, 0.75) == "Horde")
check("taken team skipped", FL.NearestFaction({ Alliance = { x = 0.5, y = 0.2 }, Horde = { x = 0.5, y = 0.8 } }, 0.5, 0.79, { Horde = true }) == "Alliance")

-- 0.36: tooltip
local TT = ns.Tooltip
do -- a tooltip the game has locked away from addons is left alone
	local tt, scaled = ShoppingTooltip1, 0
	local oldF, oldS = tt.IsForbidden, tt.SetScale
	tt.IsForbidden = function() return true end
	tt.SetScale = function() scaled = scaled + 1 end
	ns.Tooltip.ApplyScale()
	check("a forbidden tooltip isn't scaled", scaled == 0)
	tt.IsForbidden = function() return false end
	tt.SetScale = function() scaled = scaled + 1; error("forbidden") end
	check("a tooltip that refuses doesn't raise an error", pcall(ns.Tooltip.ApplyScale) and scaled == 1)
	tt.IsForbidden, tt.SetScale = oldF, oldS
end
check("tooltip defaults", ns.db.tooltip.anchor == "mouse" and ns.db.tooltip.offsetX == 128 and ns.db.tooltip.offsetY == 25)
ns.db.tooltip.combat = "units"
check("tooltip shown out of combat", TT.ShouldHide(true) == false)
local oldIC = InCombatLockdown
InCombatLockdown = function() return true end
check("unit tooltip hidden in combat", TT.ShouldHide(true) == true and TT.ShouldHide(false) == false)
IsShiftKeyDown = function() return true end
check("shift shows it", TT.ShouldHide(true) == false)
IsShiftKeyDown = function() return false end
InCombatLockdown = oldIC
ns.db.tooltip.combat = "show"
local oldUIU, oldUE, oldUN = UnitIsUnit, UnitExists, UnitName
UnitExists = function() return true end
UnitIsUnit = function(a, b) return b == "player" end
check("target YOU", TT.TargetText("mouseover"):find("YOU"))
UnitIsUnit = function() return false end
UnitName = function() return "Pinkie" end
check("target name", TT.TargetText("mouseover"):find("Pinkie"))
UnitIsUnit = function() return { __secret = true } end
UnitName = function() return { __secret = true } end
check("hidden target left out", TT.TargetText("mouseover") == nil)
UnitIsUnit, UnitExists, UnitName = oldUIU, oldUE, oldUN
flushErrors("tooltip")

-- 0.37: collapse arrow, centered header
CharacterFrame.InsetRight = CharacterFrame.InsetRight or MOCK.NewObj("Frame", nil, CharacterFrame)
CharacterFrame.Inset = CharacterFrame.Inset or MOCK.NewObj("Frame", nil, CharacterFrame)
CharacterFrame.TitleContainer = MOCK.NewObj("Frame", nil, CharacterFrame)
CharacterFrame.TitleContainer.TitleText = MOCK.NewObj("FontString", nil, CharacterFrame.TitleContainer)
ns.db.character.collapsed = true
ns.CharacterSheet.ApplyLayout()
MOCK.Advance(0.1)
check("collapse parks the stat side", CharacterFrame.InsetRight.SUIParked ~= nil)
check("collapse arrow made", ns.CharacterSheet.collapseButton and ns.CharacterSheet.collapseButton.text._text == ">")
ns.db.character.collapsed = false
ns.CharacterSheet.ApplyLayout()
check("expand puts it back", CharacterFrame.InsetRight.SUIParked == nil and ns.CharacterSheet.collapseButton.text._text == "<")
ns.CharacterSheet.CenterHeader()
flushErrors("collapse")

-- 0.37 (round 3): history search, scroll bar, stacking
check("plates don't stack by default", ns.defaults.nameplates.stacking.enemies == false and ns.defaults.nameplates.stacking.friendly == false)
local mig13 = { version = 12, units = {}, nameplates = { stacking = { enemies = true, friendly = true } } }
ns.Migrate(mig13)
check("migrate stacking off", mig13.nameplates.stacking.enemies == false and mig13.nameplates.stacking.friendly == false)
H.Toggle("matches")
local mw = StinkieUI_MatchHistory
local function SearchFor(t) mw.search:SetText(t); mw.search:GetScript("OnTextChanged")(mw.search, true); return tonumber(mw.count._text:match("^(%d+)")) end
local everything = SearchFor("")
check("search nobody", SearchFor("zzzz-nobody") == 0)
local frost = SearchFor("frost")
check("search a spec name", frost > 0 and frost <= everything, frost)
local two = SearchFor("pinkie nagrand")
check("search two words narrows", two <= SearchFor("pinkie"), two)
SearchFor("")
local importBtn = false
for _, o in ipairs(MOCK.frames) do if o._text == "Import Rated Tracker" then importBtn = true end end
check("import button gone from the window", not importBtn)
check("scroll bar is a button", mw.matches.scrollBar and mw.matches.scrollBar:GetScript("OnMouseDown") ~= nil)
flushErrors("history search")

-- 0.38: the window loads recent matches unless asked for all
ns.db.matchHistory.loadMonths = 1
Dh.summaries = nil
local Arch = Dh.Archive()
Arch.records[#Arch.records + 1] = Arch.records[1]:gsub("^(v%d+;)%d+", "%1" .. (time() - 400 * 86400))
Dh.BuildSummaries()
check("old match not loaded", (Dh.skipped or 0) >= 1, Dh.skipped)
Dh.loadAll = true
Dh.BuildSummaries()
check("load all", Dh.skipped == 0)
Dh.loadAll = nil
table.remove(Arch.records)
ns.db.matchHistory.loadMonths = 0
Dh.BuildSummaries()
flushErrors("recent")

-- 0.38: window skins, durability, party in raid, profiler
local fr = MOCK.NewObj("Frame", "FriendsFrame", UIParent)
fr.NineSlice = MOCK.NewObj("Frame", nil, fr)
fr.PortraitContainer = MOCK.NewObj("Frame", nil, fr)
local t1 = MOCK.NewObj("Button", "FriendsFrameTab1", fr)
t1.Left = MOCK.NewObj("Texture", nil, t1)
check("skin friends", ns.Skins.SkinWindow(ns.Skins.WINDOWS[1]) and fr.SUISkin ~= nil and fr.NineSlice._alpha == 0 and FriendsFrameTab1.SUIFlat ~= nil)
local r, g, b = ns.CharacterSheet.DurabilityColor(1)
local r2, g2 = ns.CharacterSheet.DurabilityColor(0)
check("durability colors", g > r and r2 == 1 and g2 == 0, string.format("%.2f %.2f / %.2f %.2f", r, g, r2, g2))
GetInventoryItemDurability = function(slot) return 30, 100 end
ns.CharacterSheet.UpdateButton(CharacterHeadSlot, "player", 1, "RIGHT")
check("durability line shown", CharacterHeadSlot.SUISheet.dura:IsShown())
CharacterHeadSlot:SetHeight(40)
ns.CharacterSheet.UpdateButton(CharacterHeadSlot, "player", 1, "RIGHT")
check("durability line matches the item", CharacterHeadSlot.SUISheet.dura:GetHeight() == 12, CharacterHeadSlot.SUISheet.dura:GetHeight())
check("party hidden in raids by default", ns.db.party.hideInRaid == true)
ns.StartProfile(1)
MOCK.Fire("PLAYER_TARGET_CHANGED")
MOCK.Advance(1.2)
check("profiler stops itself", ns.profile.on == false)
do
	local cu, oldRing = ns.db.cursor, ns.db.cursor.ring
	cu.ring = true
	ns.Cursor:Apply()
	local tex, snap, bias = ns.Cursor.frame.tex, nil, nil
	tex.SetSnapToPixelGrid = function(_, v) snap = v end
	tex.SetTexelSnappingBias = function(_, v) bias = v end
	ns.Cursor:Apply()
	check("cursor ring moves smoothly between pixels", snap == false and bias == 0, snap)
	tex.SetSnapToPixelGrid, tex.SetTexelSnappingBias = nil, nil
	cu.ring = oldRing
	ns.Cursor:Apply()
end
check("cursor ring and GCD History have defaults", type(ns.defaults.cursor.ringCombatOnly) == "boolean" and type(ns.defaults.misc.gcd.enabled) == "boolean")
flushErrors("0.38")

-- 0.38: title bars and the Achievements header
local ach = MOCK.NewObj("Frame", "AchievementFrame", UIParent)
ach.Header = MOCK.NewObj("Frame", nil, ach)
for _, k in ipairs({ "Left", "Right", "PointBorder", "Shield" }) do ach.Header[k] = MOCK.NewObj("Texture", nil, ach.Header) end
ach.Header.Title = MOCK.NewObj("FontString", nil, ach.Header)
ach.Header.Points = MOCK.NewObj("FontString", nil, ach.Header)
local achDef
for _, d in ipairs(ns.Skins.WINDOWS) do if d.frame == "AchievementFrame" then achDef = d end end
check("achievements skinned", ns.Skins.SkinWindow(achDef) and ach.Header.Left._alpha == 0 and ach.Header.Shield._alpha == 1 and ach.SUISkin.band ~= nil)
fr.TitleContainer = MOCK.NewObj("Frame", nil, fr)
fr.TitleContainer.TitleText = MOCK.NewObj("FontString", nil, fr.TitleContainer)
ns.Skins.SkinWindow(ns.Skins.WINDOWS[1])
check("title band on friends", fr.SUISkin.band ~= nil)
flushErrors("titles")

-- achievements title: Statistics tab
ach.Header.Title:SetText("Warband Achievement Points")
PanelTemplates_GetSelectedTab = function() return 3 end
ns.Skins.AchievementTitleForTab()
check("statistics title", ach.Header.Title._text == (STATISTICS or "Statistics") and not ach.Header.Points:IsShown(), ach.Header.Title._text)
PanelTemplates_GetSelectedTab = function() return 1 end
ns.Skins.AchievementTitleForTab()
check("back to the achievements title", ach.Header.Title._text == "Warband Achievement Points" and ach.Header.Points:IsShown())
flushErrors("ach tabs")

-- damage numbers
local setTo = {}
local oldCV = C_CVar
C_CVar = { GetCVar = function(n) return n == "WorldTextNonRandomZ" and "1" or nil end, SetCVar = function(n, v) setTo[n] = v end, GetCVarDefault = function() return "1" end }
check("height setting available", ns.DamageText.Available("height") and not ns.DamageText.Available("size"))
ns.db.damageText.height = 3
ns.DamageText.Apply()
check("height applied", setTo.WorldTextNonRandomZ == "3", setTo.WorldTextNonRandomZ)
ns.db.damageText.height = 0
ns.DamageText.Apply()
check("height back to default", setTo.WorldTextNonRandomZ == "1")
C_CVar = oldCV
flushErrors("damage numbers")

-- final battleground score
do
	local R = ns.MatchRecorder
	MOCK.widgets = { { widgetID = 7, widgetType = 3, orderIndex = 1 } }
	MOCK.widgetInfo = { [7] = { leftBarValue = 1500, rightBarValue = 1230, leftBarMax = 1500, rightBarMax = 1500 } }
	local a, h = R.ReadScore()
	check("score: resource bars", a == 1500 and h == 1230)
	local oldIT = C_UIWidgetManager.GetIconAndTextWidgetVisualizationInfo
	Enum.UIWidgetVisualizationType.IconAndText = 0
	MOCK.widgets = { { widgetID = 2, widgetType = 0, orderIndex = 2 }, { widgetID = 1, widgetType = 0, orderIndex = 1 } }
	rawset(C_UIWidgetManager, "GetIconAndTextWidgetVisualizationInfo", function(id)
		return ({ [1] = { shownState = 1, text = "2/3" }, [2] = { shownState = 1, text = "1/3" } })[id]
	end)
	a, h = R.ReadScore()
	check("score: flag counts in order", a == 2 and h == 1, tostring(a) .. " " .. tostring(h))
	rawset(C_UIWidgetManager, "GetIconAndTextWidgetVisualizationInfo", oldIT)
	MOCK.widgets, MOCK.widgetInfo = nil, nil
	check("score: none without a score bar", R.ReadScore() == nil)
	local C = R.Codec
	local line = C.Encode({ t = 1, char = "A-B", bracket = "blitz", map = "X", result = "W", scoreA = 1500, scoreH = 980, players = {} })
	local m = C.Decode(line)
	check("score: saved and read back", m and m.scoreA == 1500 and m.scoreH == 980)
	-- a line saved before the score fields existed (two fewer top fields) keeps its players
	local full = C.Encode({ t = 1, char = "A-B", bracket = "3v3", map = "X", result = "W", players = { { name = "Me-R", dmg = 5 }, { name = "Them-R", dmg = 7 } } })
	local parts = C.Split(full, ";")
	table.remove(parts, #parts - 1); table.remove(parts, #parts - 1)
	local old = C.Decode(table.concat(parts, ";"))
	check("old line: players kept", old and #old.players == 2 and old.players[2].dmg == 7 and old.scoreA == nil and old.map == "X")
	-- a line with an empty player list
	local empty = C.Decode(C.Encode({ t = 1, char = "A-B", bracket = "bg", map = "Y", scoreA = 3, scoreH = 1, players = {} }))
	check("empty players: score kept", empty and #empty.players == 0 and empty.scoreA == 3 and empty.scoreH == 1)
end
flushErrors("final score")

-- Match recording when the game hides names, and when you leave early
do
	local R = ns.MatchRecorder
	local SECRET = { __secret = true }
	MOCK.bracket = "arena"
	for _, sc in ipairs(MOCK.scores) do sc.stats = {} end
	local saved = {}
	for i, sc in ipairs(MOCK.scores) do saved[i] = { sc.name, sc.guid } end
	-- every name and GUID hidden; your own line still comes by GUID
	for _, sc in ipairs(MOCK.scores) do sc.name, sc.guid = SECRET, SECRET end
	local mine = MOCK.scores[1]
	local oldByGuid = C_PvP.GetScoreInfoByPlayerGuid
	rawset(C_PvP, "GetScoreInfoByPlayerGuid", function(g) return g == "Player-1-ABC" and mine or nil end)
	local oldName = UnitName
	UnitName = function(u) if u == "player" then return SECRET end return oldName(u) end
	local before = #D.Archive().records
	MOCK.Fire("PVP_MATCH_ACTIVE")
	MOCK.Fire("PVP_MATCH_COMPLETE", 0, 312)
	MOCK.Advance(1.1)
	check("hidden names: still saved", #D.Archive().records == before + 1 and StinkieUIDB.lastRecord.status == "saved",
		StinkieUIDB.lastRecord.status .. " " .. tostring(StinkieUIDB.lastRecord.why))
	check("hidden names: your character from before", StinkieUIDB.lastRecord.char == "Stinkie-Tichondrius", tostring(StinkieUIDB.lastRecord.char))
	UnitName = oldName
	rawset(C_PvP, "GetScoreInfoByPlayerGuid", oldByGuid)
	for i, sc in ipairs(MOCK.scores) do sc.name, sc.guid = saved[i][1], saved[i][2] end
	-- rated, waiting for the rating change, and you leave: what was read is saved
	local oldChg = {}
	for i, sc in ipairs(MOCK.scores) do oldChg[i] = { sc.ratingChange, sc.mmrChange }; sc.ratingChange, sc.mmrChange = 0, 0 end
	before = #D.Archive().records
	MOCK.Fire("PVP_MATCH_ACTIVE")
	MOCK.Fire("PVP_MATCH_COMPLETE", 0, 312)
	MOCK.Advance(2.1)
	check("waiting for the rating change", #D.Archive().records == before and R.state.candidate ~= nil)
	MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
	check("left during the wait: saved anyway", #D.Archive().records == before + 1 and R.state.pending == false)
	for i, sc in ipairs(MOCK.scores) do sc.ratingChange, sc.mmrChange = oldChg[i][1], oldChg[i][2] end
	-- unreadable, and you leave: the reason is kept
	local oldN = GetNumBattlefieldScores
	GetNumBattlefieldScores = function() return 0 end
	MOCK.Fire("PVP_MATCH_ACTIVE")
	MOCK.Fire("PVP_MATCH_COMPLETE", 0, 312)
	MOCK.Advance(3.1)
	check("each failed try is noted", StinkieUIDB.lastRecord.status == "retrying" and StinkieUIDB.lastRecord.why == "no scores yet")
	MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
	check("left before it could read: says why", StinkieUIDB.lastRecord.status:find("left before", 1, true) and StinkieUIDB.lastRecord.why == "no scores yet")
	GetNumBattlefieldScores = oldN
	MOCK.bracket = nil
	flushErrors("recorder hidden")
end

-- Party frames in Solo Shuffle (a raid-type group): the raid rule doesn't apply in arenas
do
	local drivers = {}
	local oldReg, oldUnreg = RegisterStateDriver, UnregisterStateDriver
	RegisterStateDriver = function(f, k, v) drivers[f] = v end
	UnregisterStateDriver = function(f) drivers[f] = nil end
	local holder = ns.Party.holder
	ns.db.party.hideInRaid = true
	MOCK.instanceType = "arena"
	ns.Party:UpdateVisibility()
	check("shuffle: no raid rule, party shown", drivers[holder] == nil and holder:IsShown())
	MOCK.instanceType = "none"
	ns.Party:UpdateVisibility()
	check("outside arenas the raid rule stays", drivers[holder] == "[group:raid] hide; show")
	RegisterStateDriver, UnregisterStateDriver = oldReg, oldUnreg
	ns.Party:UpdateVisibility()
	flushErrors("party shuffle")
end

-- A disconnected player: a full grey bar, even when the game says 0 max health
do
	local f = ns.Party.frames[1]
	local oldConn, oldMax = UnitIsConnected, UnitHealthMax
	UnitIsConnected = function() return false end
	UnitHealthMax = function() return 0 end
	ns.UF.UpdateHealthColor(f)
	ns.UF.UpdateHealth(f, true)
	local lo, hi = f.Health:GetMinMaxValues()
	check("offline: full bar", lo == 0 and hi == 1 and f.Health:GetValue() == 1)
	UnitIsConnected, UnitHealthMax = oldConn, oldMax
	ns.UF.UpdateHealth(f, true)
	lo, hi = f.Health:GetMinMaxValues()
	check("back online: real health", hi == 1000)
	flushErrors("offline")
end

-- One module's event handler failing doesn't stop the others
do
	local got = 0
	ns:On("STINKIE_TEST_EVENT", function() error("first handler broke") end)
	ns:On("STINKIE_TEST_EVENT", function(_, a) got = a end)
	MOCK.errors = {}
	MOCK.Fire("STINKIE_TEST_EVENT", 7)
	check("later handlers still run", got == 7)
	check("the error is still reported", #MOCK.errors == 1 and tostring(MOCK.errors[1]):find("first handler broke", 1, true) ~= nil)
	MOCK.errors = {}
end

-- Raid frames come back without running Blizzard's update as the addon
do
	local W = ns.BGWidgets
	local shows, called = 0, false
	local box = { enabled = true, IsShown = function() return false end, Show = function() shows = shows + 1 end }
	local oldRaid, oldUpdate = IsInRaid, rawget(_G, "CompactRaidFrameManager_UpdateContainerVisibility")
	CompactRaidFrameManager_UpdateContainerVisibility = function() called = true end
	local keepHide = ns.db.bgWidgets.hideRaidFrames
	ns.db.bgWidgets.hideRaidFrames = false
	IsInRaid = function() return false end
	W.ShowRaidAgain(box)
	check("not in a raid: nothing to show", shows == 0)
	IsInRaid = function() return true end
	box.enabled = false
	W.ShowRaidAgain(box)
	check("raid frames switched off in Blizzard's manager: left alone", shows == 0)
	box.enabled = true
	W.ShowRaidAgain(box)
	check("in a raid: shown again", shows == 1)
	check("Blizzard's update is never called", called == false)
	IsInRaid = oldRaid
	CompactRaidFrameManager_UpdateContainerVisibility = oldUpdate
	ns.db.bgWidgets.hideRaidFrames = keepHide
	flushErrors("raid frames back")
end

-- /stinkie taint
do
	local old = issecurevariable
	WorldMapFrame = WorldMapFrame or {}
	WorldMapFrame.pinPools = { quest = { active = {} } }
	WorldMapFrame.SUIMove = true
	BlizzardThing = 1
	issecurevariable = function(t, k)
		if k == nil then k, t = t, nil end
		if (t == WorldMapFrame.pinPools.quest and k == "active") or (t == WorldMapFrame and k == "SUIMove") or (t == nil and k == "BlizzardThing") then
			return false, "StinkieUI"
		end
		return true
	end
	local found, own = ns.TaintScan(4)
	local text = table.concat(found, " ")
	check("taint scan finds a tainted Blizzard value", text:find("WorldMapFrame.pinPools.quest.active", 1, true) ~= nil, text)
	check("taint scan finds a tainted global", text:find("_G.BlizzardThing", 1, true) ~= nil)
	check("our own markers counted apart", own == 1 and not text:find("SUIMove", 1, true))
	SlashCmdList.STINKIEUI("taint")
	issecurevariable = nil
	check("taint scan without the API", ns.TaintScan(4) == nil)
	issecurevariable, BlizzardThing = old, nil
	WorldMapFrame.pinPools, WorldMapFrame.SUIMove = nil, nil
	flushErrors("taint")
end

-- APM
do
	local APM, c = ns.Misc.APM, ns.db.misc.apm
	check("APM off by default", ns.defaults.misc.apm.enabled == false and not APM.frame:IsShown())
	APM.times = {}
	for i = 1, 10 do APM.Add(116858, 100 + i) end
	APM.Add(6603, 105)
	APM.Add({ __secret = true }, 106)
	check("APM: 11 casts in 30s = 22", APM.Current(111) == 22)
	check("APM: old casts drop out", APM.Current(135) == 14 and APM.Current(200) == 0)
	APM.StartFight(300)
	for i = 1, 20 do APM.Add(686, 300 + i) end
	check("fight average", APM.FightAverage(320) == 60)
	check("too early: no fight number", (function() APM.StartFight(400); return APM.FightAverage(402) == nil end)())
	APM.StartFight(300); APM.fightCount = 20
	APM.EndFight(330)
	check("last fight kept", APM.FightAverage(500) == 40 and APM.fightStart == nil)
	check("text", APM.Text(500):find("APM 0", 1, true) and APM.Text(500):find("fight 40", 1, true))
	c.label = false; c.showFight = false
	check("text without label or fight", APM.Text(500) == "0")
	c.label = true; c.showFight = true
	c.enabled = true
	ns:Refresh()
	check("on: shows", APM.frame:IsShown())
	c.where = "pvp"
	APM.UpdateShown()
	check("pvp only: hidden in the world", not APM.frame:IsShown())
	APM.times = {}
	ns:SetLocked(false)
	check("unlocked: a sample", APM.frame:IsShown() and APM.frame.text._text:find("APM 42", 1, true))
	ns:SetLocked(true)
	-- key presses: polled, no keyboard frame
	local held, focus = {}, nil
	local oldDown, oldFocus = IsKeyDown, GetCurrentKeyBoardFocus
	IsKeyDown = function(k) return held[k] or false end
	GetCurrentKeyBoardFocus = function() return focus end
	APM.keyList = nil
	APM.times, APM.down = {}, {}
	held["1"] = true; APM.PollKeys(600); APM.PollKeys(600.1)
	held["1"] = nil; APM.PollKeys(600.2)
	held["1"] = true; held.W = true; held.LSHIFT = true; APM.PollKeys(600.3)
	check("keys: held key once, modifiers skipped", #APM.times == 3, #APM.times)
	held = {}; APM.PollKeys(601)
	focus = {}; held.H = true; APM.PollKeys(602)
	check("keys: typing in chat doesn't count", #APM.times == 3)
	focus = nil; held = {}
	c.count = "keys"
	ns:Refresh()
	check("keys paused when APM is hidden by where=pvp", not APM.keysOn)
	c.where = "always"
	ns:Refresh()
	check("keys on: polling", APM.keysOn and APM.keys:IsShown() and APM.keys:GetScript("OnUpdate") ~= nil)
	check("no keyboard frame", not (APM.keys.keyboardEnabled))
	c.count = "casts"
	ns:Refresh()
	check("keys off: polling stops", not APM.keysOn and not APM.keys:IsShown())
	IsKeyDown, GetCurrentKeyBoardFocus = oldDown, oldFocus
	c.enabled, c.where = false, "always"
	ns:Refresh()
	check("off: hidden", not APM.frame:IsShown())
	flushErrors("apm")
end

-- Quest progress text
do
	local OB, QT = ns.Objectives, ns.Objectives.QuestText
	local c = ns.db.objectives.questText
	check("quest text off by default", c.enabled == false and not QT.taken)
	local regs = {}
	UIErrorsFrame = UIErrorsFrame or CreateFrame("Frame")
	local oldReg, oldUnreg = UIErrorsFrame.RegisterEvent, UIErrorsFrame.UnregisterEvent
	UIErrorsFrame.RegisterEvent = function(_, e) regs[e] = true end
	UIErrorsFrame.UnregisterEvent = function(_, e) regs[e] = false end
	c.enabled = true
	ns:Refresh()
	check("on: Blizzard's frame lets go of yellow messages", regs.UI_INFO_MESSAGE == false and QT.frame and QT.frame:IsShown())
	check("red errors untouched", regs.UI_ERROR_MESSAGE == nil)
	QT.frame:GetScript("OnEvent")(QT.frame, "UI_INFO_MESSAGE", 0, "Boars slain: 1/10")
	QT.frame:GetScript("OnEvent")(QT.frame, "UI_INFO_MESSAGE", 0, "Boars slain: 2/10")
	check("newest on top", QT.lines[1].fs._text == "Boars slain: 2/10" and QT.lines[2].fs._text == "Boars slain: 1/10")
	QT.frame:GetScript("OnEvent")(QT.frame, "UI_INFO_MESSAGE", 0, "Boars slain: 2/10")
	check("same text starts over, no duplicate", QT.lines[2].fs._text == "Boars slain: 1/10")
	QT.frame:GetScript("OnEvent")(QT.frame, "UI_INFO_MESSAGE", 0, { __secret = true })
	check("a secret message still shows", QT.lines[1].fs:IsShown())
	MOCK.Advance(5)
	check("fades out", not QT.lines[1].fs:IsShown() and not QT.lines[2].fs:IsShown())
	ns:SetLocked(false)
	check("unlocked: a sample to place it", QT.lines[1].fs:IsShown() and QT.lines[1].fs._text == "Boars slain: 3/10")
	ns:SetLocked(true)
	check("locked: sample gone", not QT.lines[1].fs:IsShown())
	-- battleground announcements come to the same box
	do
		local oldWarn, oldInfo, oldType = RaidWarningFrame, ChatTypeInfo, MOCK.instanceType
		local warn = CreateFrame("Frame")
		warn:RegisterEvent("RAID_BOSS_EMOTE")
		RaidWarningFrame = warn
		ChatTypeInfo = { RAID_BOSS_EMOTE = { r = 1, g = 0.9, b = 0.1 }, BG_SYSTEM_HORDE = { r = 1, g = 0, b = 0 } }
		local run = QT.frame:GetScript("OnEvent")
		QT.ApplyAnnounce()
		check("outside a battleground Blizzard keeps its announcements", warn:IsEventRegistered("RAID_BOSS_EMOTE")
			and not QT.frame:IsEventRegistered("RAID_BOSS_EMOTE"))
		MOCK.instanceType = "pvp"
		QT.ApplyAnnounce()
		check("in a battleground they come to our box", not warn:IsEventRegistered("RAID_BOSS_EMOTE")
			and QT.frame:IsEventRegistered("RAID_BOSS_EMOTE"))
		check("one Blizzard wasn't showing is left alone", not QT.frame:IsEventRegistered("CHAT_MSG_BG_SYSTEM_HORDE"))
		run(QT.frame, "UI_INFO_MESSAGE", 0, "Carts escorted: 1/3")
		run(QT.frame, "RAID_BOSS_EMOTE", "The mine cart has arrived, %s!", "Pinkie", 5, false)
		check("the announcement shows, with its name filled in", QT.lines[1].fs._text == "The mine cart has arrived, Pinkie!", QT.lines[1].fs._text)
		check("in its own color, the quest line keeping its own", QT.lines[1].color[2] == 0.9 and QT.lines[2].fs._text == "Carts escorted: 1/3"
			and QT.lines[2].color[2] == (c.textStyle.color or { 1, 0.82, 0 })[2])
		run(QT.frame, "RAID_BOSS_EMOTE", { __secret = true }, { __secret = true }, 5, false)
		check("a hidden announcement still shows", QT.lines[1].fs:IsShown())
		flushErrors("battleground announcements")
		c.bgAnnounce = false
		ns:Refresh()
		check("switched off: Blizzard has them back", warn:IsEventRegistered("RAID_BOSS_EMOTE") and not QT.frame:IsEventRegistered("RAID_BOSS_EMOTE"))
		c.bgAnnounce = true
		ns:Refresh()
		MOCK.instanceType = oldType
		QT.ApplyAnnounce()
		check("and again on leaving the battleground", warn:IsEventRegistered("RAID_BOSS_EMOTE") and #QT.taking == 0)
		RaidWarningFrame, ChatTypeInfo = oldWarn, oldInfo
		MOCK.Advance(5)
	end
	c.enabled = false
	ns:Refresh()
	check("off: Blizzard gets them back", regs.UI_INFO_MESSAGE == true and not QT.frame:IsShown())
	UIErrorsFrame.RegisterEvent, UIErrorsFrame.UnregisterEvent = oldReg, oldUnreg
	flushErrors("quest text")
end

-- Castbar: empower ranks
do
	local m = ns.EmpowerMarks({ 1, 1, 1, 2 }) -- three ranks, then the hold at full power
	check("empower: a mark where each rank is reached", m and #m == 3 and m[1] == 0.2 and m[2] == 0.4 and m[3] == 0.6)
	check("empower: hidden shares give no marks", ns.EmpowerMarks({ 1, { __secret = true }, 1 }) == nil
		and ns.EmpowerMarks({ __secret = true }) == nil and ns.EmpowerMarks(nil) == nil and ns.EmpowerMarks({ 1 }) == nil)
	local bar = ns.CreateCastbar(UIParent)
	bar:SetSize(200, 20)
	local oldChannel, oldCasting, oldParts, oldDur = UnitChannelInfo, UnitCastingInfo, UnitEmpoweredStagePercentages, UnitEmpoweredChannelDuration
	local empowered = true
	UnitCastingInfo = function() return nil end
	UnitChannelInfo = function() return "Fire Breath", "Fire Breath", nil, nil, nil, false, false, 1, empowered, 3, 77 end
	UnitEmpoweredChannelDuration = function() return {} end
	UnitEmpoweredStagePercentages = function() return { 25, 25, 25, 25 } end
	bar:SetUnit("player")
	local marks = bar.RankMarks
	check("empowered cast: three rank lines with numbers", bar.empowering and marks and #marks == 3 and marks[3].line:IsShown()
		and marks[1].text:IsShown() and marks[2].text:GetText() == 2, marks and #marks)
	bar:SetSize(200, 8)
	bar:ForceUpdate()
	check("a thin bar gets the lines only", marks[1].line:IsShown() and not marks[1].text:IsShown())
	ns.db.castEmpowerRanks = false
	bar:ForceUpdate()
	check("switched off: no marks", not marks[1].line:IsShown())
	ns.db.castEmpowerRanks = true
	bar:ForceUpdate()
	empowered = false
	bar:ForceUpdate()
	check("the next plain channel has none", bar.channeling and not marks[1].line:IsShown())
	UnitChannelInfo, UnitCastingInfo, UnitEmpoweredStagePercentages, UnitEmpoweredChannelDuration = oldChannel, oldCasting, oldParts, oldDur
	bar:SetUnit(nil)
	flushErrors("empower ranks")
end

-- Arena info centering
do
	local W = ns.BGWidgets
	-- text spanning 900..1100 screen px, anchor centered at 960: move left 40 px (scale 1)
	check("arena nudge left", math.abs(W.CenterNudge(900, 1100, 960, 1) - (-40)) < 1e-9)
	-- the same at container scale 2: half as many of its own units
	check("arena nudge scaled", math.abs(W.CenterNudge(900, 1100, 960, 2) - (-20)) < 1e-9)
	check("arena nudge centered", W.CenterNudge(860, 1060, 960, 1.3) == 0)
	check("arena nudge without bounds", W.CenterNudge(nil, nil, 960, 1) == 0)
	-- "1/6 Players Ready": widget 900..1100, icon and text only reach 1040 in our font
	check("widget shrinks to its text", W.FitWidth(900, 200, 905, 1040, 1) == 145)
	check("widget grows to its text", W.FitWidth(900, 200, 900, 1150, 1) == 250)
	check("widget at scale 1.3: already fits in its own units", W.FitWidth(900, 200, 900, 1160, 1.3) == nil)
	check("widget at scale 2", W.FitWidth(900, 100, 900, 1300, 2) == 200)
	check("fitting widget left alone", W.FitWidth(900, 200, 905, 1095, 1) == nil)
	-- a pass through a (mock) arena runs clean
	MOCK.instanceType, MOCK.instanceName = "arena", "Nagrand Arena"
	MOCK.Fire("ZONE_CHANGED_NEW_AREA")
	W:SkinScore(); MOCK.Advance(0.1)
	MOCK.instanceType, MOCK.instanceName = "none", "Dornogal"
	MOCK.Fire("ZONE_CHANGED_NEW_AREA"); MOCK.Advance(0.1)
	flushErrors("arena centering")
end

-- raid frames: our buttons on the game's group header
do
	local Raid, c = ns.Raid, ns.db.raid
	local saved = {}
	local function stub(name, v) saved[#saved + 1] = { name, rawget(_G, name) }; rawset(_G, name, v) end
	check("raid frames are off until switched on", ns.defaults.raid.enabled == false and Raid.holder == nil)
	check("off: Blizzard's raid frames are left alone", Raid.HidesBlizzard() == false)

	-- the mock has no group header. This stands in for the one thing the game's does here: asked
	-- to start N places before the first unit, it makes N buttons.
	local function actLikeHeader(h)
		h.SetAttribute = function(self, k, v)
			self._attr = self._attr or {}
			self._attr[k] = v
			if k == "startingIndex" and v < 1 then
				for i = 1, 1 - v do
					if not self._attr["child" .. i] then
						local b = CreateFrame("Button", nil, self)
						b:Hide()
						self._attr["child" .. i] = b
					end
				end
			end
		end
	end
	-- the game tells a button about a new attribute; the mock doesn't
	local function giveUnit(b, unit)
		b:SetAttribute("unit", unit)
		b:GetScript("OnAttributeChanged")(b, "unit", unit)
	end

	c.enabled = true
	local oldCreate = CreateFrame
	CreateFrame = function(kind, name, parent, template)
		local f = oldCreate(kind, name, parent, template)
		if template == "SecureGroupHeaderTemplate" or template == "SecureGroupPetHeaderTemplate" then actLikeHeader(f) end
		return f
	end
	Raid:Init()
	CreateFrame = oldCreate
	flushErrors("raid init")
	check("raid holder and its mover", Raid.holder ~= nil and ns.movers.raid ~= nil)
	check("eight group headers, main tanks and pets", #Raid.headers == 8 and Raid.headers.tanks ~= nil and Raid.headers.pets ~= nil)
	check("on: Blizzard's raid frames give way", Raid.HidesBlizzard() == true)
	check("every button is made up front", #Raid.buttons == 8 * 5 + 2, #Raid.buttons)
	local h1, h3 = Raid.headers[1], Raid.headers[3]
	check("each header keeps to its raid group", h3:GetAttribute("groupFilter") == "3" and h3:GetAttribute("unitsPerColumn") == 5
		and h3:GetAttribute("showRaid") == true)
	check("groups run top to bottom by default", h1:GetAttribute("point") == "TOP" and h1:GetAttribute("yOffset") == -c.spacing)
	check("not used in a party unless asked", h1:GetAttribute("showParty") == false)
	check("pets and main tanks are off by default", Raid.headers.pets:GetAttribute("showRaid") == false
		and Raid.headers.tanks:GetAttribute("showRaid") == false)
	check("buttons are made at the set size", h1:GetAttribute("initialConfigFunction"):find("SetWidth%(" .. c.width .. "%)") ~= nil)
	check("a header ends back at its first unit", h1:GetAttribute("startingIndex") == 1)

	local b = h1:GetAttribute("child1")
	check("a button is a full raid frame", b.SUIRaid == "raid" and b.Health and b.HealPredict and b.HealAbsorb and b.Ready and b.Aggro
		and b:GetAttribute("toggleForVehicle") == true and b:GetAttribute("*type1") == "target")
	check("sized from the settings", b:GetWidth() == c.width and b:GetHeight() == c.height)
	check("no unit yet: nothing to watch", b.unit == nil and not b:IsEventRegistered("UNIT_HEALTH"))

	-- the header hands out units
	MOCK.unitNames = MOCK.unitNames or {}
	local oldNames = {}
	for _, u in ipairs({ "raid1", "raid2", "raidpet1" }) do oldNames[u] = MOCK.unitNames[u] end
	MOCK.unitNames.raid1, MOCK.unitNames.raid2 = "Pinkie", "Minkie"
	b:Show()
	giveUnit(b, "raid1")
	flushErrors("raid unit")
	check("the button follows its unit", b.unit == "raid1" and Raid.byUnit.raid1 and Raid.byUnit.raid1[b])
	check("it listens for that unit", b:IsEventRegistered("UNIT_HEALTH") and b:IsEventRegistered("UNIT_HEAL_PREDICTION"))
	check("aura icons are made once someone is on it", b.aurasBuilt and b.Debuffs ~= nil and b.DispelGlow ~= nil)
	giveUnit(b, "raid2")
	check("a new unit replaces the old one", Raid.byUnit.raid1 == nil and Raid.byUnit.raid2 and Raid.byUnit.raid2[b] and b.unit == "raid2")
	giveUnit(b, nil)
	check("an emptied button lets go", b.unit == nil and Raid.byUnit.raid2 == nil and not b:IsEventRegistered("UNIT_HEALTH"))
	giveUnit(b, "raid1")

	-- vehicles
	check("pet of a raid member", Raid.PetOf("raid7") == "raidpet7" and Raid.PetOf("party2") == "partypet2" and Raid.PetOf("player") == "pet")
	local driving = false
	stub("UnitHasVehicleUI", function() return driving end)
	check("on foot: the player", Raid.DisplayUnit("raid1") == "raid1")
	driving = true
	check("driving, but no vehicle unit: still the player", Raid.DisplayUnit("raid1") == "raid1")
	MOCK.unitNames.raidpet1 = "Siege Engine"
	check("driving: the vehicle", Raid.DisplayUnit("raid1") == "raidpet1")
	MOCK.Fire("UNIT_ENTERED_VEHICLE", "raid1")
	check("the button switches to the vehicle", b.unit == "raidpet1" and b.realUnit == "raid1" and Raid.byUnit.raid1 and Raid.byUnit.raid1[b])
	c.vehicles = false
	check("vehicles can be off", Raid.DisplayUnit("raid1") == "raid1")
	c.vehicles = true
	driving = false
	MOCK.Fire("UNIT_EXITED_VEHICLE", "raid1")
	check("and back to the player", b.unit == "raid1")
	flushErrors("raid vehicle")

	-- roles and power
	local role = "HEALER"
	stub("UnitGroupRolesAssigned", function() return role end)
	MOCK.Fire("PLAYER_ROLES_ASSIGNED")
	check("healer: role icon and power bar", b.RoleIcon:IsShown() and b.Power:IsShown())
	check("the health makes room for the power bar", b.Health:GetHeight() < c.height)
	role = "DAMAGER"
	MOCK.Fire("PLAYER_ROLES_ASSIGNED")
	check("damage: icon, no power bar", b.RoleIcon:IsShown() and not b.Power:IsShown() and b.Health:GetHeight() == c.height)
	c.roleIcon = "tankHealer"
	MOCK.Fire("PLAYER_ROLES_ASSIGNED")
	check("tank and healer icons only", not b.RoleIcon:IsShown())
	role = { __secret = true }
	c.roleIcon = "all"
	MOCK.Fire("PLAYER_ROLES_ASSIGNED")
	check("a hidden role: no icon, no error", not b.RoleIcon:IsShown())
	role = "DAMAGER"
	flushErrors("raid roles")

	-- aggro
	local threat = 3
	stub("UnitThreatSituation", function() return threat end)
	stub("GetThreatStatusColor", function() return 1, 0, 0 end)
	MOCK.Fire("UNIT_THREAT_SITUATION_UPDATE", "raid1")
	check("aggro outline", b.Aggro:IsShown())
	threat = 0
	MOCK.Fire("UNIT_THREAT_SITUATION_UPDATE", "raid1")
	check("no threat, no outline", not b.Aggro:IsShown())
	threat = { __secret = true }
	MOCK.Fire("UNIT_THREAT_SITUATION_UPDATE", "raid1")
	check("hidden threat: no outline, no error", not b.Aggro:IsShown())
	threat = 3
	c.aggro = false
	MOCK.Fire("UNIT_THREAT_SITUATION_UPDATE", "raid1")
	check("aggro outline can be off", not b.Aggro:IsShown())
	c.aggro = true
	flushErrors("raid aggro")

	-- the icon in the middle
	local summon, summonStatus, res, phase, other = false, 1, false, nil, false
	stub("C_IncomingSummon", { HasIncomingSummon = function() return summon end, IncomingSummonStatus = function() return summonStatus end })
	local oldSummonEnum = Enum.SummonStatus
	Enum.SummonStatus = { None = 0, Pending = 1, Accepted = 2, Declined = 3 }
	stub("UnitHasIncomingResurrection", function() return res end)
	stub("UnitPhaseReason", function() return phase end)
	stub("UnitInOtherParty", function() return other end)
	check("nothing going on: no icon", Raid.CenterState("raid1") == nil)
	other = true
	check("in another group", Raid.CenterState("raid1") == "otherGroup")
	phase = 2
	check("phased comes first", Raid.CenterState("raid1") == "phase")
	res = true
	check("a resurrection comes before that", Raid.CenterState("raid1") == "resurrect")
	summon = true
	check("a summon comes first of all", Raid.CenterState("raid1") == "summonPending")
	summonStatus = 2
	check("summon accepted", Raid.CenterState("raid1") == "summonAccepted")
	MOCK.Fire("INCOMING_SUMMON_CHANGED", "raid1")
	check("the icon shows on the frame", b.CenterIcon:IsShown())
	summon, res, phase, other = false, false, nil, false
	MOCK.Fire("UNIT_PHASE", "raid1")
	check("and goes again", not b.CenterIcon:IsShown())
	Enum.SummonStatus = oldSummonEnum
	flushErrors("raid center icon")

	-- ready check
	local answer = "waiting"
	stub("GetReadyCheckStatus", function() return answer end)
	MOCK.Fire("READY_CHECK")
	check("ready check: waiting", b.Ready:IsShown() and b.readyStatus == "waiting")
	answer = "ready"
	MOCK.Fire("READY_CHECK_CONFIRM", "raid1", true)
	check("ready check: ready", b.readyStatus == "ready")
	answer = "waiting"
	MOCK.Fire("READY_CHECK_CONFIRM", "raid1", true)
	MOCK.Fire("READY_CHECK_FINISHED")
	check("no answer by the end is not ready", b.readyStatus == "notready" and b.Ready:IsShown())
	MOCK.Advance(7)
	check("the answers clear after a few seconds", not b.Ready:IsShown() and b.readyStatus == nil)
	flushErrors("raid ready check")

	-- incoming heals
	local calc = { GetIncomingHeals = function() return 250, 100, 150, false end, GetHealAbsorbs = function() return 80, false end }
	b.calc = calc
	local healed, eaten
	b.HealPredict.SetValue = function(_, v) healed = v end
	b.HealAbsorb.SetValue = function(_, v) eaten = v end
	Raid.UpdatePrediction(b)
	check("incoming heals and heal absorbs go to their bars", healed == 250 and eaten == 80)
	c.healPrediction = false
	Raid.UpdatePrediction(b)
	check("heal prediction can be off", healed == 0 and eaten == 0)
	c.healPrediction = true
	b.calc = nil
	Raid.UpdatePrediction(b)
	check("no calculator on this client: empty, no error", healed == 0)
	b.HealPredict.SetValue, b.HealAbsorb.SetValue = nil, nil

	-- boss debuffs the game draws itself: spots belong to a unit
	local added, removed = {}, {}
	local oldAuras = C_UnitAuras
	C_UnitAuras = setmetatable({
		AddPrivateAuraAnchor = function(args) added[#added + 1] = args; return #added end,
		RemovePrivateAuraAnchor = function(id) removed[#removed + 1] = id end,
	}, { __index = oldAuras })
	Raid.UpdatePrivate(b)
	check("two spots for the unit", #added == 2 and added[1].unitToken == "raid1" and added[2].auraIndex == 2
		and added[1].iconInfo.iconWidth == c.privateSize)
	Raid.UpdatePrivate(b)
	check("old spots are given back first", #removed == 2 and #added == 4)
	c.privateAuras = false
	Raid.UpdatePrivate(b)
	check("boss debuffs can be off", #added == 4 and #b.privateIDs == 0)
	c.privateAuras = true
	C_UnitAuras = oldAuras
	flushErrors("raid private auras")

	-- layout: one list
	c.keepGroups, c.sort = false, "ROLE"
	ns:Refresh(); MOCK.Advance(0.2)
	check("one list: tanks, then healers, then damage", h1:GetAttribute("groupBy") == "ASSIGNEDROLE"
		and h1:GetAttribute("groupingOrder") == "TANK,HEALER,DAMAGER,NONE" and h1:GetAttribute("groupFilter") == "1,2,3,4,5,6,7,8")
	check("five to a column, eight columns by default", h1:GetAttribute("unitsPerColumn") == 5 and h1:GetAttribute("maxColumns") == 8)
	c.perColumn, c.maxColumns = 10, 4
	ns:Refresh(); MOCK.Advance(0.2)
	check("players per column and columns can both be set", h1:GetAttribute("unitsPerColumn") == 10 and h1:GetAttribute("maxColumns") == 4)
	check("the mover is as big as that block", Raid.holder:GetWidth() == 4 * c.width + 3 * c.spacing
		and Raid.holder:GetHeight() == 10 * c.height + 9 * c.spacing, Raid.holder:GetWidth())
	c.perColumn, c.maxColumns = 5, 8
	c.keepGroups = true
	ns:Refresh(); MOCK.Advance(0.2)
	check("kept in groups: tanks first inside each group too", h3:GetAttribute("groupBy") == "ASSIGNEDROLE" and h3:GetAttribute("groupFilter") == "3")
	c.keepGroups = false
	ns:Refresh(); MOCK.Advance(0.2)
	check("the other headers stand empty", h3:GetAttribute("showRaid") == false)
	check("the one list has a button for everyone", #Raid.buttons >= 40)
	c.sort = "NAME"
	ns:Refresh(); MOCK.Advance(0.2)
	check("one list, by name", h1:GetAttribute("groupBy") == nil and h1:GetAttribute("sortMethod") == "NAME")
	c.groups = 4
	ns:Refresh(); MOCK.Advance(0.2)
	check("fewer raid groups shown", h1:GetAttribute("groupFilter") == "1,2,3,4")
	c.keepGroups, c.sort, c.groups = true, "GROUP", 8
	c.layout = "ROWS"
	ns:Refresh(); MOCK.Advance(0.2)
	check("groups can run across", h1:GetAttribute("point") == "LEFT" and h1:GetAttribute("xOffset") == c.spacing and h1:GetAttribute("yOffset") == 0)
	c.layout = "COLUMNS"
	c.pets = true
	ns:Refresh(); MOCK.Advance(0.2)
	local pet = Raid.headers.pets:GetAttribute("child1")
	check("pets get their own smaller frames", Raid.headers.pets:GetAttribute("showRaid") == true and pet.SUIRaid == "pet"
		and pet:GetHeight() == c.petHeight)
	c.pets = false
	ns:Refresh(); MOCK.Advance(0.2)
	flushErrors("raid layout")

	-- empty groups leave no gap
	local roster = { 1, 1, 3 } -- subgroup of raid1..3
	stub("IsInRaid", function() return true end)
	stub("GetNumGroupMembers", function() return #roster end)
	stub("GetRaidRosterInfo", function(i) return "Name" .. i, 0, roster[i] end)
	local at = {}
	for i = 1, 8 do
		local h = Raid.headers[i]
		h.SetPoint = function(_, _, _, _, x) at[i] = x end
	end
	Raid.Arrange()
	check("group 3 moves up next to group 1", at[1] == 0 and at[3] == c.width + c.groupSpacing, at[3])
	check("nothing to move while the roster is the same", Raid.NeedsArrange() == false)
	roster[4] = 2
	check("a group filling up needs a new arrangement", Raid.NeedsArrange() == true)
	MOCK.Fire("GROUP_ROSTER_UPDATE")
	check("and gets it", at[2] == c.width + c.groupSpacing and at[3] == 2 * (c.width + c.groupSpacing))
	c.compact = false
	Raid.Arrange()
	check("gaps can be kept", at[3] == 2 * (c.width + c.groupSpacing) and at[5] == 4 * (c.width + c.groupSpacing))
	c.compact = true
	for i = 1, 8 do Raid.headers[i].SetPoint = nil end
	flushErrors("raid arrange")

	-- where it shows
	local oldType = MOCK.instanceType
	MOCK.instanceType = "arena"
	Raid:UpdateVisibility()
	check("hidden in arenas", not Raid.holder:IsShown())
	MOCK.instanceType = "pvp"
	Raid:UpdateVisibility()
	check("shown in battlegrounds", Raid.holder:IsShown())
	c.hideInBattlegrounds = true
	Raid:UpdateVisibility()
	check("unless that's switched off", not Raid.holder:IsShown())
	c.hideInBattlegrounds = false
	MOCK.instanceType = oldType
	Raid:UpdateVisibility()

	-- test mode
	Raid:SetTestMode(true)
	flushErrors("raid test mode")
	check("test mode: four groups of stand-ins", h1.SUIPreview == 5 and Raid.headers[4].SUIPreview == 5 and Raid.headers[5].SUIPreview == nil)
	check("the header is asked to show them", h1:GetAttribute("startingIndex") == -4)
	check("stand-ins have names", b.preview and b.Name:GetText() == "Tankie", b.Name:GetText())
	check("the first two are tanks, each group has a healer", Raid.PreviewData(1).role == "TANK" and Raid.PreviewData(7).role == "HEALER")
	check("a stand-in doesn't listen to a real unit", not b:IsEventRegistered("UNIT_HEALTH"))
	local icons = b.SUIPreviewIcons
	check("stand-ins: the first has a big defensive up", icons and icons.def:IsShown() and not icons.debuff1:IsShown())
	local second, fourth = h1:GetAttribute("child2"), h1:GetAttribute("child4")
	check("some have debuffs, one of them dispellable with its outline", second.SUIPreviewIcons.debuff1:IsShown()
		and not second.PreviewDispel:IsShown() and fourth.SUIPreviewIcons.debuff2:IsShown()
		and fourth.SUIPreviewIcons.debuff1.edge:IsShown() and fourth.PreviewDispel:IsShown())
	check("some have boss debuffs and your own buffs", h1:GetAttribute("child3").SUIPreviewIcons.boss1:IsShown()
		and second.SUIPreviewIcons.buff2:IsShown() and not second.SUIPreviewIcons.buff3:IsShown())
	local far = Raid.headers[2]:GetAttribute("child4") -- the ninth stand-in
	check("a couple are out of range, and stay faded", far.previewIndex == 9 and far:GetAlpha() == c.rangeAlpha, far:GetAlpha())
	MOCK.Advance(0.5)
	check("...after the range check has run too", far:GetAlpha() == c.rangeAlpha and b:GetAlpha() == 1)
	c.debuffs, c.defensiveIcon = "dispellable", false
	ns:Refresh(); MOCK.Advance(0.2)
	check("stand-in icons follow the settings", not icons.def:IsShown() and not second.SUIPreviewIcons.debuff1:IsShown()
		and fourth.SUIPreviewIcons.debuff1:IsShown() and not fourth.SUIPreviewIcons.debuff2:IsShown())
	c.debuffs, c.defensiveIcon = "all", true
	c.nameMaxChars = 3
	ns:Refresh(); MOCK.Advance(0.2)
	check("stand-in names are cut to the name length", b.Name:GetText() == "Tan", b.Name:GetText())
	c.nameMaxChars = 0
	-- changing the shape with test mode on
	local cleared = 0
	local oldClear = b.ClearAllPoints
	b.ClearAllPoints = function(self) cleared = cleared + 1; return oldClear(self) end
	c.keepGroups, c.perColumn, c.maxColumns = false, 4, 3
	ns:Refresh(); MOCK.Advance(0.2)
	b.ClearAllPoints = oldClear
	check("one list in test mode: every stand-in moves to the first header", h1.SUIPreview == 20
		and Raid.headers[2].SUIPreview == nil and h1:GetAttribute("startingIndex") == -19, h1.SUIPreview)
	check("...with the column limits set", h1:GetAttribute("unitsPerColumn") == 4 and h1:GetAttribute("maxColumns") == 3)
	check("...and old anchors cleared before the header places them again", cleared > 0)
	check("the others' stand-ins are gone", not far.preview and not far.SUIPreviewIcons.def:IsShown())
	c.keepGroups, c.perColumn, c.maxColumns = true, 5, 8
	ns:Refresh(); MOCK.Advance(0.2)
	check("back in groups", h1.SUIPreview == 5 and Raid.headers[4].SUIPreview == 5)
	c.previewSize = 40
	Raid:SetTestMode(true)
	check("test mode can show all forty", Raid.headers[8].SUIPreview == 5)
	c.previewSize = 20
	Raid:SetTestMode(false)
	check("out of test mode the real unit is back", not b.preview and b.unit == "raid1" and b:IsEventRegistered("UNIT_HEALTH")
		and h1:GetAttribute("startingIndex") == 1)
	check("and the stand-in icons are gone", not icons.def:IsShown() and not fourth.PreviewDispel:IsShown())
	c.nameMaxChars = 3
	ns:Refresh(); MOCK.Advance(0.2)
	ns.UF.UpdateName(b)
	check("names can be cut short", b.Name:GetText() == "Pin", b.Name:GetText())
	c.nameMaxChars = 0
	local inCombat = InCombatLockdown
	InCombatLockdown = function() return true end
	Raid:SetTestMode(true)
	check("no test mode in combat", Raid.testMode == nil)
	InCombatLockdown = inCombat
	flushErrors("raid test mode off")

	-- Blizzard's raid frames stay away while ours are up
	if ns.BGWidgets and ns.BGWidgets.ShowRaidAgain then
		local container = MOCK.NewObj("Frame", nil, UIParent)
		container:Hide()
		ns.BGWidgets.ShowRaidAgain(container)
		check("the BG score doesn't bring Blizzard's raid frames back", not container:IsShown())
	end

	for i = #saved, 1, -1 do rawset(_G, saved[i][1], saved[i][2]) end
	for u, v in pairs(oldNames) do MOCK.unitNames[u] = v end
	MOCK.unitNames.raid1, MOCK.unitNames.raid2, MOCK.unitNames.raidpet1 = oldNames.raid1, oldNames.raid2, oldNames.raidpet1
	flushErrors("raid frames")
end

-- important unit fallback when rated PvP hides names / NPC IDs, and ImpAura under secret UnitIsPlayer
do
	local NP, np = ns.Nameplates, ns.db.nameplates
	local imp, ut = np.important, np.unitTypes
	check("secretTotems default is on", imp.secretTotems == true)

	local saved = {}
	local function stub(k, fn) saved[#saved + 1] = { k, rawget(_G, k) }; rawset(_G, k, fn) end
	local oldGet, oldPlates = C_NamePlate.GetNamePlateForUnit, C_NamePlate.GetNamePlates
	local plate = MOCK.NewObj("Frame", nil, UIParent)
	rawset(C_NamePlate, "GetNamePlateForUnit", function(u) return u == "nameplate_imp" and plate or nil end)
	rawset(C_NamePlate, "GetNamePlates", function() return { plate } end)

	local isPlayer, id, name, minion, otherPet = false, { __secret = true }, { __secret = true }, true, false
	stub("UnitCanAttack", function() return true end)
	stub("UnitIsPlayer", function() return isPlayer end)
	stub("UnitCreatureID", function() return id end)
	stub("UnitName", function() return name end)
	stub("UnitIsMinion", function() return minion end)
	stub("UnitIsOtherPlayersPet", function() return otherPet end)

	local oldGuardians, oldFallback = ut.guardians, imp.secretTotems
	ut.guardians, imp.secretTotems = false, true
	NP.BuildImportant()

	NP.SetupPlate("nameplate_imp")
	local f = plate.SUIFrame
	check("secret totem highlighted as important", f.important == true and f.HealthFrame:GetHeight() > np.height)
	check("ImpAura shown on enemy totem", f.ImpAura:IsShown() == true)

	otherPet = true
	check("enemy main pet is not highlighted by totem fallback", NP.IsImportant("nameplate_imp") == false)
	otherPet = { __secret = true }
	check("secret pet check fails closed (not highlighted)", NP.IsImportant("nameplate_imp") == false)
	otherPet = false

	minion = false
	check("non-minion NPC is not highlighted by totem fallback", NP.IsImportant("nameplate_imp") == false)
	minion = true

	NP.SetUnitType("guardians", true)
	check("fallback holds back while Guardians are enabled", f.important == false)
	NP.SetUnitType("guardians", false)
	check("fallback resumes once Guardians are off again", f.important == true)

	imp.secretTotems = false
	check("secretTotems off disables fallback", NP.IsImportant("nameplate_imp") == false)
	imp.secretTotems = true

	id, name = 3527, "Healing Stream Totem"
	check("readable non-important totem is not highlighted", NP.IsImportant("nameplate_imp") == false)
	id, name = { __secret = true }, { __secret = true }

	isPlayer = { __secret = true }
	NP.SetupPlate("nameplate_imp")
	check("ImpAura still watches when UnitIsPlayer is secret", f.ImpAura:IsShown() == true)
	check("secret UnitIsPlayer is not highlighted as totem", f.important == false)
	isPlayer = true
	NP.SetupPlate("nameplate_imp")
	check("ImpAura hidden on known enemy player", f.ImpAura:IsShown() == false)

	ut.guardians, imp.secretTotems = oldGuardians, oldFallback
	rawset(C_NamePlate, "GetNamePlateForUnit", oldGet)
	rawset(C_NamePlate, "GetNamePlates", oldPlates)
	for i = #saved, 1, -1 do rawset(_G, saved[i][1], saved[i][2]) end
	flushErrors("important totem fallback")
end

-- non-player units (NPCs/pets) with a healing class never get a healer cross
do
	local oldIsPlayer, oldClass = UnitIsPlayer, UnitClass
	UnitClass = function() return "Paladin", "PALADIN", 2 end
	UnitIsPlayer = function() return false end
	check("NPC paladin can't heal", ns.CanHeal("nameplate1") == false)
	UnitIsPlayer = function() return true end
	check("player paladin can heal", ns.CanHeal("nameplate1") == true)
	UnitIsPlayer, UnitClass = oldIsPlayer, oldClass
end

-- talent loadout sync across characters of the same class
do
	local TS = ns.TalentSync
	local saved = {}
	local function stub(k, v) saved[#saved + 1] = { k, rawget(_G, k) }; rawset(_G, k, v) end
	local configs = {
		[267] = { 101 },
		[265] = {},
	}
	local configInfo = {
		[101] = { ID = 101, name = "PvP Shuffle" },
	}
	local nodes = {
		[101] = {
			[10] = { ranksPurchased = 1, activeEntry = { entryID = 1001 } },
			[11] = { ranksPurchased = 2 },
			[12] = { ranksPurchased = 0 },
		},
	}
	local imported, nextID = {}, 200
	local inCombat = false
	stub("InCombatLockdown", function() return inCombat end)
	stub("C_ClassTalents", {
		GetConfigIDsBySpecID = function(sid) return configs[sid] or {} end,
		GetTraitTreeForSpec = function(sid) return sid * 10 end,
		CanEditTalents = function() return true end,
		CanCreateNewConfig = function() return true end,
		RequestNewConfig = function(name)
			nextID = nextID + 1
			configInfo[nextID] = { ID = nextID, name = name }
			table.insert(configs[267], nextID)
			nodes[nextID] = {}
			C_Timer.After(0.05, function() TS.OnConfigCreated("TRAIT_CONFIG_CREATED", { ID = nextID }) end)
			return true
		end,
		ImportLoadout = function(cid, entries, name)
			imported[#imported + 1] = { cid = cid, name = name, count = #entries }
			return true
		end,
	})
	stub("C_Traits", {
		GetConfigInfo = function(cid) return configInfo[cid] end,
		GetTreeNodes = function() return { 10, 11, 12 } end,
		GetNodeInfo = function(cid, nid) return nodes[cid] and nodes[cid][nid] end,
	})
	stub("C_SpecializationInfo", {
		GetNumSpecializations = function() return 2 end,
		GetSpecialization = function() return 1 end,
		GetSpecializationInfo = function(i)
			if i == 1 then return 267, "Destruction" end
			return 265, "Affliction"
		end,
	})

	local ok, count = TS.Snapshot()
	check("talent snapshot saves active character's loadouts", ok and count == 1, count)
	-- add another character of the same class (WARLOCK in mock)
	StinkieUIDB.talentLoadouts.WARLOCK["Altlock - Area 52"] = {
		updated = 100,
		specs = {
			[267] = {
				name = "Destruction",
				loadouts = {
					{ name = "PvP Shuffle", entries = { { nodeID = 10, ranksPurchased = 1, selectionEntryID = 1001 } } },
					{ name = "Blitz", entries = { { nodeID = 10, ranksPurchased = 1 }, { nodeID = 11, ranksPurchased = 2 } } },
				},
			},
			[265] = {
				name = "Affliction",
				loadouts = { { name = "Aff Blitz", entries = { { nodeID = 10, ranksPurchased = 1 } } } },
			},
		},
	}
	local others = TS.OtherCharacters()
	check("other characters of same class listed", #others == 1 and others[1].charKey == "Altlock - Area 52" and others[1].total == 3)

	inCombat = true
	local cok, cerr = TS.CopyFrom("Altlock - Area 52", true)
	check("copy blocked in combat", not cok and cerr ~= nil)
	inCombat = false

	local doneJob
	local started = TS.CopyFrom("Altlock - Area 52", true, function(j) doneJob = j end)
	check("copy started", started == true)
	for _ = 1, 6 do MOCK.Advance(0.2) end
	check("copy updated existing and created missing", doneJob and doneJob.updated == 1 and doneJob.created == 1 and doneJob.failed == 0,
		doneJob and (doneJob.updated .. "/" .. doneJob.created .. "/" .. doneJob.failed))
	check("both loadouts imported", #imported == 2 and imported[1].cid == 101 and imported[2].name == "Blitz" and imported[2].count == 2)
	check("mentions other specs to sync", doneJob and #doneJob.otherSpecs == 1)

	-- overwrite = false skips matching names
	imported, doneJob = {}, nil
	TS.CopyFrom("Altlock - Area 52", false, function(j) doneJob = j end)
	for _ = 1, 4 do MOCK.Advance(0.2) end
	check("overwrite off skips matching loadouts", doneJob and doneJob.skipped == 2 and doneJob.updated == 0 and #imported == 0)

	check("forget removes saved alt", TS.RemoveCharacter("Altlock - Area 52") and #TS.OtherCharacters() == 0)
	for i = #saved, 1, -1 do rawset(_G, saved[i][1], saved[i][2]) end
	flushErrors("talent loadout sync")
end

-- dispel health bar color tint on friendly unit frames
do
	local uf = ns.UF.frames.player
	check("player frame has dispel tint, off by default", uf and uf.DispelTint ~= nil and ns.defaults.units.player.dispelColor == false and not uf.DispelTint:IsShown())
	check("dispel tint asset is a valid texture path", type(ns.TEXTURE) == "string" and ns.TEXTURE ~= "")
	ns.db.units.player.dispelColor = true
	ns.UF:Refresh()
	check("player dispel tint shows when enabled", uf.DispelTint:IsShown())
	ns.db.units.player.dispelColor = false
	ns.UF:Refresh()
	check("player dispel tint hides when disabled", not uf.DispelTint:IsShown())

	local pf = ns.Party.frames[1]
	check("party frame has dispel tint, off by default", pf and pf.DispelTint ~= nil and ns.defaults.party.dispelColor == false)
	check("raid default dispelColor off", ns.defaults.raid.dispelColor == false)
	check("bgAllies default dispelColor off", ns.defaults.bgAllies.dispelColor == false)
	flushErrors("dispel health tint")
end

-- action bar conditional hide (combat / arena / BG / dungeon / raid)
do
	local AB = ns.ActionBars
	local c = ns.db.actionBars
	local oldCombat, oldInst = UnitAffectingCombat, MOCK.instanceType
	local combat = false
	UnitAffectingCombat = function() return combat end
	MOCK.instanceType = "none"

	c.fadeWhen = "always"
	check("always fades everywhere", AB.ShouldFadeNow(c) == true)

	c.fadeWhen = "conditions"
	c.fadeCombat, c.fadeArena, c.fadeBG, c.fadeDungeon, c.fadeRaid = false, false, false, false, false
	check("conditions with none ticked: stays visible", AB.ShouldFadeNow(c) == false)

	c.fadeCombat = true
	check("combat condition: visible out of combat", AB.ShouldFadeNow(c) == false)
	combat = true
	check("combat condition: fades in combat", AB.ShouldFadeNow(c) == true)
	combat = false
	c.fadeCombat = false

	c.fadeArena = true
	MOCK.instanceType = "arena"
	check("arena condition: fades in arena", AB.ShouldFadeNow(c) == true)
	MOCK.instanceType = "pvp"
	check("arena condition: visible in BG", AB.ShouldFadeNow(c) == false)
	c.fadeBG = true
	check("BG condition: fades in BG", AB.ShouldFadeNow(c) == true)
	MOCK.instanceType = "party"
	c.fadeDungeon = true
	check("dungeon condition: fades in dungeon", AB.ShouldFadeNow(c) == true)
	MOCK.instanceType = "raid"
	c.fadeRaid = true
	check("raid condition: fades in raid", AB.ShouldFadeNow(c) == true)

	c.fadeWhen = "always"
	c.fadeCombat, c.fadeArena, c.fadeBG, c.fadeDungeon, c.fadeRaid = false, false, false, false, false
	UnitAffectingCombat, MOCK.instanceType = oldCombat, oldInst
	flushErrors("action bar hide conditions")
end

-- per-bar action bar visibility, conditions, and scale
do
	local AB = ns.ActionBars
	local c = ns.db.actionBars
	local oldCombat, oldInst = UnitAffectingCombat, MOCK.instanceType
	local combat = false
	UnitAffectingCombat = function() return combat end
	MOCK.instanceType = "none"

	c.bars = {
		MainActionBar = { mode = "hide", fadeWhen = "conditions", fadeOutOfCombat = true },
		MultiBarBottomLeft = { mode = "mouseover", fadeWhen = "conditions", fadeArena = true },
		MultiBarRight = { mode = "show" },
	}
	check("per-bar mode reads bar override", AB.BarMode("MainActionBar", c) == "hide" and AB.BarMode("MultiBarBottomLeft", c) == "mouseover" and AB.BarMode("MultiBarRight", c) == "show")
	check("bar 1 hides out of combat", AB.ShouldFadeBar("MainActionBar", c) == true)
	check("bar 2 stays visible outside arena", AB.ShouldFadeBar("MultiBarBottomLeft", c) == false)
	combat = true
	check("bar 1 shows in combat when out-of-combat only", AB.ShouldFadeBar("MainActionBar", c) == false)
	MOCK.instanceType = "arena"
	check("bar 2 fades in arena", AB.ShouldFadeBar("MultiBarBottomLeft", c) == true)
	check("bar 3 set to show never fades", AB.ShouldFadeBar("MultiBarRight", c) == false)

	c.bars = {}
	UnitAffectingCombat, MOCK.instanceType = oldCombat, oldInst
	flushErrors("action bar per-bar settings")
end

-- Druid Bear rage default + Druid mana bar in shifted forms
do
	check("player power bar shows by default (Bear rage, etc.)", ns.defaults.units.player.showPower == true)
	local f = ns.UF.frames.player
	local oldClass, oldPT, oldP, oldPM = UnitClass, UnitPowerType, UnitPower, UnitPowerMax
	local cls, pt = "DRUID", 1 -- Rage (Bear form)
	UnitClass = function() return cls, cls, 11 end
	UnitPowerType = function() return pt, pt == 1 and "RAGE" or "MANA" end
	UnitPower = function(_, t) return t == 0 and 4500 or 60 end
	UnitPowerMax = function(_, t) return t == 0 and 10000 or 100 end

	ns.db.units.player.showPower = true
	ns.db.units.player.druidMana = true
	ns.UF:Refresh()
	check("druid mana bar shows in Bear form", f.DruidMana and f.DruidMana:IsShown())

	pt = 0 -- Caster form (Mana)
	ns.UF.UpdateDruidMana(f, true)
	check("druid mana bar hides in Caster form when main power bar is on", not f.DruidMana:IsShown())

	ns.db.units.player.showPower = false
	ns.UF.UpdateDruidMana(f, true)
	check("druid mana bar shows in Caster form when main power bar is off", f.DruidMana:IsShown())

	cls = "WARLOCK"
	ns.UF.UpdateDruidMana(f, true)
	check("druid mana bar never shows on non-Druids", not f.DruidMana:IsShown())

	ns.db.units.player.showPower = true
	ns.db.units.player.druidMana = false
	UnitClass, UnitPowerType, UnitPower, UnitPowerMax = oldClass, oldPT, oldP, oldPM
	ns.UF:Refresh()
	flushErrors("druid power and mana bar")
end

-- durability percentage next to repair lines
do
	local CS = ns.CharacterSheet
	local oldDura = GetInventoryItemDurability
	GetInventoryItemDurability = function() return 75, 100 end
	local parent = MOCK.NewObj("Frame", nil, UIParent)
	parent:SetSize(36, 36)
	local o = {
		dura = parent:CreateTexture(nil, "OVERLAY"),
		duraText = parent:CreateFontString(nil, "OVERLAY"),
	}
	ns.db.character.durability = true
	ns.db.character.durabilityText = false
	CS.UpdateDurability(o, "player", 1)
	check("durability line shows without % when text off", o.dura:IsShown() and not o.duraText:IsShown())
	ns.db.character.durabilityText = true
	CS.UpdateDurability(o, "player", 1)
	check("durability % shows next to line when enabled", o.dura:IsShown() and o.duraText:IsShown() and o.duraText:GetText() == "75%", o.duraText:GetText())
	ns.db.character.durabilityText = false
	GetInventoryItemDurability = oldDura
	flushErrors("durability percentage")
end

-- global Preview Mode (unlocks frames + activates test modes, cleans up on lock)
do
	ns:SetPreviewMode(true)
	check("preview mode activates and unlocks", ns.previewMode == true and ns.unlocked == true)
	check("preview mode turns on QueueInfo test mode", ns.QueueInfo and ns.QueueInfo.testMode == true)
	ns:SetLocked(true)
	check("locking exits preview mode and turns off test modes", ns.previewMode == false and ns.unlocked == false and (not ns.QueueInfo or not ns.QueueInfo.testMode))
	flushErrors("global preview mode")
end

-- Druid Bear Form rage on ClassPower + no default trinket bar
do
	check("custom cooldown bar 1 off by default so trinket doesn't pop up", ns.defaults.cooldowns.bars[1].enabled == false)
	local oldClass, oldPT = UnitClass, UnitPowerType
	UnitClass = function() return "Druid", "DRUID", 11 end
	UnitPowerType = function() return Enum.PowerType.Rage, "RAGE" end
	check("ClassPower shows Rage in Druid Bear form", ns.ClassPower.GetResource() == Enum.PowerType.Rage)
	UnitPowerType = function() return Enum.PowerType.Energy, "ENERGY" end
	check("ClassPower shows Combo Points in Druid Cat form", ns.ClassPower.GetResource() == Enum.PowerType.ComboPoints)
	UnitClass, UnitPowerType = oldClass, oldPT
	flushErrors("druid bear class power")
end

-- bundled serif, sans-serif, and monospace fonts
do
	local byName = {}
	for _, f in ipairs(ns.FONTS) do byName[f[1]] = f[2] end
	check("17 bundled fonts registered across sans, display, serif, fantasy, and mono",
		byName["Barlow Condensed Bold"] and byName["Bebas Neue"] and byName["Anton"] and byName["Fjalla One"]
		and byName["Poppins Bold"] and byName["Lato Bold"] and byName["Fira Sans Bold"]
		and byName["PT Serif Bold"] and byName["Spectral Bold"] and byName["Crimson Text Bold"]
		and byName["Cardo Bold"] and byName["Arvo Bold"] and byName["Caudex Bold"] and byName["MedievalSharp"]
		and byName["IBM Plex Mono Bold"] and byName["Share Tech Mono"] and true or false)
end

-- nameplate caster color and custom priority unit color
do
	local NP = ns.Nameplates
	local c = ns.db.nameplates
	local oldIsPlayer, oldPT, oldPM, oldName, oldID = UnitIsPlayer, UnitPowerType, UnitPowerMax, UnitName, UnitCreatureID
	UnitIsPlayer = function() return false end
	UnitPowerType = function() return 0, "MANA" end
	UnitPowerMax = function() return 50000 end
	UnitName = function() return "Frostbolt Caster" end
	UnitCreatureID = function() return 99999 end

	c.casterColor.enabled = true
	check("mana-using NPC matches caster color", NP.IsCaster("nameplate1") == true)
	UnitPowerMax = function() return 0 end
	check("NPC with 0 max mana is not a caster", NP.IsCaster("nameplate1") == false)
	UnitPowerMax = function() return 50000 end
	UnitIsPlayer = function() return true end
	c.casterColor.players = false
	check("enemy players keep class colors unless opted in", NP.IsCaster("nameplate1") == false)
	c.casterColor.players = true
	check("enemy mana players match when opted in", NP.IsCaster("nameplate1") == true)

	UnitIsPlayer = function() return false end
	c.customColors.enabled = true
	c.customColors.units = { "Frostbolt Caster" }
	NP.BuildImportant()
	check("custom unit name matches custom color", NP.IsCustomColor("nameplate1") == true)
	c.casterColor.enabled, c.casterColor.players = false, false
	c.customColors.enabled, c.customColors.units = false, {}
	NP.BuildImportant()
	UnitIsPlayer, UnitPowerType, UnitPowerMax, UnitName, UnitCreatureID = oldIsPlayer, oldPT, oldPM, oldName, oldID
	flushErrors("nameplate caster and custom colors")
end

-- unit frame debuff filter + target/focus/party dispel highlights
do
	local UF = ns.UF
	check("debuff filter defaults to mine", UF.DebuffFilter({ debuffFilter = "mine" }) == ns.AuraFilters.mine)
	check("debuff filter can show all debuffs", UF.DebuffFilter({ debuffFilter = "all" }) == ns.AuraFilters.anyDebuff)
	check("target frame has dispel tint and border", UF.frames.target and UF.frames.target.DispelTint ~= nil and UF.frames.target.DispelBorder ~= nil)
	check("focus frame has dispel tint and border", UF.frames.focus and UF.frames.focus.DispelTint ~= nil and UF.frames.focus.DispelBorder ~= nil)
	check("party frame has dispel border", ns.Party.frames[1] and ns.Party.frames[1].DispelBorder ~= nil)
	check("player and pet have optional aura defaults", ns.defaults.units.player.auras ~= nil and ns.defaults.units.pet.auras ~= nil)
	flushErrors("unit frame auras and dispel highlights")
end

-- match history: map filter and team-separated detail sorting
do
	local H = StinkieUI_History
	local D = H.Data
	local list = {
		{ bracket = "blitz", map = "Arathi Basin", season = 42, result = "W", t = 100 },
		{ bracket = "blitz", map = "Warsong Gulch", season = 42, result = "L", t = 101 },
		{ bracket = "blitz", map = "Arathi Basin", season = 41, result = "W", t = 102 },
		{ bracket = "3v3", map = "Arathi Basin", season = 42, result = "W", t = 103 },
	}
	local got = D.Filter(list, { bracket = "blitz", map = "Arathi Basin", season = 42 })
	check("map + season + bracket filter narrows to exact matches", #got == 1 and got[1].t == 100, #got)

	local players = {
		{ name = "AllyLow", team = 0, dmg = 100 },
		{ name = "EnemyTop", team = 1, dmg = 900 },
		{ name = "AllyTop", team = 0, dmg = 500 },
		{ name = "EnemyLow", team = 1, dmg = 200 },
	}
	H.SortDetail(players, 3, true, function(pl) return pl.team end)
	local order = players[1].name .. " " .. players[2].name .. " " .. players[3].name .. " " .. players[4].name
	check("detail sort keeps teams separated while sorting each team", order == "AllyTop AllyLow EnemyTop EnemyLow", order)
	flushErrors("match history map filter and team sort")
end

-- options in-page navigation: section jump bar, draggable scrollbar, search flash
do
	ns:ToggleOptions()
	local w = _G.StinkieUIOptions
	check("options has section jump bar and draggable scrollbar", w and w.jumpBar ~= nil and w.scrollTrack ~= nil and w.scrollTrack:GetScript("OnMouseDown") ~= nil)
	check("options exposes FlashRegion for search/jump highlights", ns.Options and type(ns.Options.FlashRegion) == "function")

	-- font dropdown popup renders each entry in its own font path and shows a scrollbar when >14 items
	local owner = CreateFrame("Button", nil, w)
	owner:SetSize(220, 22)
	local items = {}
	for _, f in ipairs(ns.FONTS) do items[#items + 1] = { f[1], f[1], f[2] } end
	ns.Options.ShowPopup(owner, items, ns.FONTS[1][1], function() end)
	local p
	for _, f in ipairs(MOCK.frames) do if f.thumb and f.buttons and f.owner == owner then p = f end end
	check("font popup applies each font's own face on its row", p and p.buttons[2] and p.buttons[2].text:GetFont() == ns.FONTS[2][2], p and p.buttons[2] and p.buttons[2].text:GetFont())
	check("font popup shows scroll indicator when list exceeds 14 items", p and p.thumb:IsShown() == true)
	if p then p:Hide() end

	w:Hide()
	flushErrors("options in-page nav and font preview popup")
end

-- class power: secret Bear Rage passes straight through; Forever target combo points fallback
do
	local CP = ns.ClassPower
	local oldClass, oldPT, oldPower, oldPowerMax, oldCP = UnitClass, UnitPowerType, UnitPower, UnitPowerMax, rawget(_G, "GetComboPoints")
	local secretCur = { __secret = true, val = 65 }
	local secretMax = { __secret = true, val = 100 }
	UnitClass = function() return "Druid", "DRUID" end
	UnitPowerType = function() return Enum.PowerType.Rage end
	UnitPowerMax = function() return secretMax end
	UnitPower = function() return secretCur end
	CP:UpdateResource()
	check("secret Bear Rage keeps bar shown and passes secret cur/max straight to widgets",
		CP.bar:IsShown() and CP.bar:GetValue() == secretCur and CP.bar.Text:GetText() == secretCur and select(2, CP.bar:GetMinMaxValues()) == secretMax)

	-- Classic / Forever target combo points fallback when player power reads 0
	UnitPowerType = function() return Enum.PowerType.Energy end
	UnitPowerMax = function() return 5 end
	UnitPower = function() return 0 end
	rawset(_G, "GetComboPoints", function() return 4 end)
	CP:UpdateResource()
	check("Cat Form falls back to target combo points when player combo power reads 0",
		CP.bar:IsShown() and CP.bar:GetValue() == 4 and CP.bar.Text:GetText() == 4)

	UnitClass, UnitPowerType, UnitPower, UnitPowerMax = oldClass, oldPT, oldPower, oldPowerMax
	rawset(_G, "GetComboPoints", oldCP)
	CP:UpdateResource()
	flushErrors("class power secret rage and target combo points")
end

-- arena frames: absolute zero vertical spacing when castbar does not reserve space or overlays the frame
do
	local A, c = ns.Arena, ns.db.arena
	local oldSpacing, oldPos, oldRes, oldH = c.spacing, c.castbar.position, c.castbar.reserveSpace, c.height
	c.height, c.spacing = 32, 0
	c.castbar.position, c.castbar.reserveSpace = "BELOW", false
	local ys = {}
	for i, f in ipairs(A.frames) do
		local orig = f.SetPoint
		f.SetPoint = function(self, _, _, _, _, y) ys[i] = y; orig(self, "TOPLEFT", A.holder, "TOPLEFT", 0, y) end
	end
	A:Refresh()
	check("arena spacing 0 with reserveSpace=false gives exact 0px gap between frames",
		ys[1] == 0 and ys[2] == -32 and ys[3] == -64 and A.holder:GetHeight() == 96,
		tostring(ys[1]) .. "," .. tostring(ys[2]) .. "," .. tostring(ys[3]) .. " h=" .. tostring(A.holder:GetHeight()))

	c.castbar.position, c.castbar.reserveSpace = "OVERLAY", true
	A:Refresh()
	check("arena castbar OVERLAY gives exact 0px gap even with reserveSpace=true",
		ys[1] == 0 and ys[2] == -32 and ys[3] == -64 and A.holder:GetHeight() == 96)

	for _, f in ipairs(A.frames) do f.SetPoint = nil end
	c.spacing, c.castbar.position, c.castbar.reserveSpace, c.height = oldSpacing, oldPos, oldRes, oldH
	A:Refresh()
	flushErrors("arena zero spacing")
end

-- v18 migration: untouched old Custom Cooldown Bar 1 disabled; customized/moved bars kept on
do
	local untouchedPreset = {
		version = 17,
		cooldowns = { bars = { {
			enabled = true,
			entries = { "spell:1276452", "spell:119898", "spell:6789", "item:224464", "item:235895", "spell:5484", "slot:14" },
			point = { "BOTTOM", 0, 275 },
		} } },
	}
	ns.Migrate(untouchedPreset)
	check("v18 disables untouched old preset Bar 1 and keeps entries", untouchedPreset.cooldowns.bars[1].enabled == false and #untouchedPreset.cooldowns.bars[1].entries == 7)

	local untouchedDefault = {
		version = 17,
		cooldowns = { bars = { {
			enabled = true,
			entries = { "slot:13", "slot:14", "racial", "item:5512" },
			point = { "BOTTOM", 0, 140 },
		} } },
	}
	ns.Migrate(untouchedDefault)
	check("v18 disables untouched old default Bar 1", untouchedDefault.cooldowns.bars[1].enabled == false)

	local movedBar = {
		version = 17,
		cooldowns = { bars = { {
			enabled = true,
			entries = { "spell:1276452", "spell:119898", "spell:6789", "item:224464", "item:235895", "spell:5484", "slot:14" },
			point = { "CENTER", 100, -100 },
		} } },
	}
	ns.Migrate(movedBar)
	check("v18 keeps moved Bar 1 enabled", movedBar.cooldowns.bars[1].enabled == true)

	local editedBar = {
		version = 17,
		cooldowns = { bars = { {
			enabled = true,
			entries = { "slot:13", "spell:100" },
			point = { "BOTTOM", 0, 140 },
		} } },
	}
	ns.Migrate(editedBar)
	check("v18 keeps customized Bar 1 enabled", editedBar.cooldowns.bars[1].enabled == true)

	local untouchedBar2 = {
		version = 18,
		cooldowns = { bars = { { enabled = false }, {
			enabled = true,
			entries = { "spell:333889", "spell:353753", "spell:256948", "spell:212295", "spell:104773", "spell:48020" },
			point = { "BOTTOM", 0, 234 },
		} } },
	}
	ns.Migrate(untouchedBar2)
	check("v19 disables untouched old preset Bar 2 and keeps entries", untouchedBar2.cooldowns.bars[2].enabled == false and #untouchedBar2.cooldowns.bars[2].entries == 6)

	local movedBar2 = {
		version = 18,
		cooldowns = { bars = { { enabled = false }, {
			enabled = true,
			entries = { "spell:333889", "spell:353753", "spell:256948", "spell:212295", "spell:104773", "spell:48020" },
			point = { "CENTER", 50, -50 },
		} } },
	}
	ns.Migrate(movedBar2)
	check("v19 keeps moved Bar 2 enabled", movedBar2.cooldowns.bars[2].enabled == true)
	flushErrors("v18/v19 cooldown bar migration")
end

-- class power: Druid Cat Form can show Energy instead of Combo Points
do
	local CP = ns.ClassPower
	local oldClass, oldPT, oldPower, oldPowerMax = UnitClass, UnitPowerType, UnitPower, UnitPowerMax
	local oldCat = ns.db.classPower.catResource
	UnitClass = function() return "Druid", "DRUID" end
	UnitPowerType = function() return Enum.PowerType.Energy end
	UnitPowerMax = function() return 100 end
	UnitPower = function() return 80 end
	ns.db.classPower.catResource = "energy"
	CP:UpdateResource()
	check("Druid Cat Form shows Energy when catResource=energy", CP.powerType == Enum.PowerType.Energy and CP.bar:GetValue() == 80 and CP.bar.Text:GetText() == 80)
	ns.db.classPower.catResource = oldCat
	UnitClass, UnitPowerType, UnitPower, UnitPowerMax = oldClass, oldPT, oldPower, oldPowerMax
	CP:UpdateResource()
	flushErrors("class power druid cat energy option")
end

-- dispel border/tint on target: friendly watches harmful only, enemy watches helpful only
do
	local UF = ns.UF
	local f = UF.frames.target
	local c = ns.db.units.target
	local oldBorder, oldTint = c.dispelBorder, c.dispelColor
	local oldCanAttack, oldExists = UnitCanAttack, UnitExists
	local states = {}
	local origEnable = f.DispelBorder.SetAuraGroupEnabled
	f.DispelBorder.SetAuraGroupEnabled = function(self, key, en) states[key] = en; origEnable(self, key, en) end

	c.dispelBorder = true
	UnitExists = function() return true end
	UnitCanAttack = function() return false end
	UF.UpdateDispel(f)
	check("friendly target enables harmful dispel group and disables helpful group",
		states[f.DispelBorder.SUIGroupKeys[1]] == true and states[f.DispelBorder.SUIGroupKeys[2]] == false)

	UnitCanAttack = function() return true end
	UF.UpdateDispel(f)
	check("enemy target disables harmful dispel group and enables helpful purge group",
		states[f.DispelBorder.SUIGroupKeys[1]] == false and states[f.DispelBorder.SUIGroupKeys[2]] == true)

	f.DispelBorder.SetAuraGroupEnabled = origEnable
	c.dispelBorder, c.dispelColor = oldBorder, oldTint
	UnitCanAttack, UnitExists = oldCanAttack, oldExists
	UF.UpdateDispel(f)
	-- ResizeDispelTint updates SUIOpts so lazily-created border buttons match the full frame size
	ns.ResizeDispelTint(f.DispelBorder, 210, 44)
	check("ResizeDispelTint updates stored outline dimensions for future buttons",
		f.DispelBorder.SUIOpts and f.DispelBorder.SUIOpts.outlineWidth == 210 and f.DispelBorder.SUIOpts.outlineHeight == 44)
	flushErrors("target dispel friendly vs enemy groups")
end

-- tracked buff bars: BarBG is snapped to Bar so Blizzard's shadow offsets don't protrude
do
	local CD = ns.Cooldowns
	local item = CreateFrame("Frame", nil, UIParent)
	local bar = CreateFrame("StatusBar", nil, item)
	local bg = bar:CreateTexture(nil, "BACKGROUND")
	local cleared, snappedTo = false, nil
	bg.ClearAllPoints = function() cleared = true end
	bg.SetAllPoints = function(_, target) snappedTo = target end
	bar.BarBG = bg
	bar.Name = bar:CreateFontString(nil, "OVERLAY")
	bar.Duration = bar:CreateFontString(nil, "OVERLAY")
	item.Bar = bar
	local oldSkin = ns.db.cooldowns.skinBlizzard
	ns.db.cooldowns.skinBlizzard = true
	CD.SkinItem(item)
	check("tracked bar SkinItem clears and snaps BarBG to bar", cleared and snappedTo == bar)
	ns.db.cooldowns.skinBlizzard = oldSkin
	flushErrors("tracked bar BarBG snap")
end

-- player frame incoming heals and heal absorbs
do
	local UF = ns.UF
	local f = UF.frames.player
	local c = ns.db.units.player
	local oldPred = c.healPrediction
	local oldCalc = f.calc
	check("player frame builds HealPredict and HealAbsorb bars", f.HealPredict ~= nil and f.HealAbsorb ~= nil and f.SUIHealPredict == true)
	f.calc = {
		GetDamageAbsorbs = function() return 0, false end,
		GetIncomingHeals = function() return 25000 end,
		GetHealAbsorbs = function() return 6000 end,
	}
	c.healPrediction = true
	UF.UpdateHealth(f, true)
	check("player frame shows incoming heals and heal absorbs when enabled",
		f.HealPredict:GetValue() == 25000 and f.HealAbsorb:GetValue() == 6000)
	c.healPrediction = false
	UF.UpdateHealth(f, true)
	check("player frame clears incoming heals and heal absorbs when disabled",
		f.HealPredict:GetValue() == 0 and f.HealAbsorb:GetValue() == 0)
	f.calc = oldCalc
	c.healPrediction = oldPred
	UF.UpdateHealth(f, true)
	flushErrors("player incoming heals")
end

-- Match History: Solo Shuffle individual round stats (codec, snapshot diff, DamageMeter fallback, detail UI)
do
	local R = ns.MatchRecorder
	local C = R.Codec
	local H = StinkieUI_History
	local D = H.Data

	-- codec round-trip with rstats + backwards compatibility without rstats
	local players = {
		{ name = "Stinkie-Area52", class = 9, spec = 265, team = 0, dmg = 900000, heal = 120000, kb = 3, deaths = 1, rating = 2100, rchg = 24, mmr = 2150 },
		{ name = "MateA-Area52", class = 1, spec = 71, team = 0, dmg = 850000, heal = 40000, kb = 2, deaths = 1 },
		{ name = "HealA-Area52", class = 5, spec = 256, team = 0, dmg = 110000, heal = 1400000, kb = 0, deaths = 1 },
		{ name = "FoeA-Tichondrius", class = 8, spec = 64, team = 1, dmg = 780000, heal = 50000, kb = 1, deaths = 2 },
		{ name = "FoeB-Tichondrius", class = 4, spec = 261, team = 1, dmg = 720000, heal = 30000, kb = 1, deaths = 1 },
		{ name = "HealB-Tichondrius", class = 11, spec = 105, team = 1, dmg = 90000, heal = 1350000, kb = 0, deaths = 0 },
	}
	local m = {
		t = 1700000000, char = "Stinkie-Area52", bracket = "shuffle", map = "Nagrand Arena",
		dur = 480, result = "W", rounds = 4, me = 1, team = 0,
		srounds = "1.75.2:3.4/0.92.4:6.1",
		rstats = "1:0:220000:30000:1:0+2:0:180000:10000:0:0+3:0:20000:360000:0:0+4:1:190000:12000:0:1+5:1:150000:5000:0:0+6:1:15000:310000:0:0/1:0:140000:25000:0:1+4:0:200000:10000:0:0+6:0:18000:290000:0:0+2:1:240000:8000:1:0+5:1:210000:6000:0:0+3:1:12000:330000:0:0",
		players = players,
	}
	local line = C.Encode(m)
	local dec = C.Decode(line)
	check("rstats survives codec round-trip", dec.rstats == m.rstats and dec.srounds == m.srounds and #dec.players == 6)

	local parsed = C.ParseRounds(dec.srounds, dec.rstats, dec.players, dec.me)
	check("ParseRounds decodes both rounds with per-round stats and teams",
		#parsed == 2 and parsed[1].won == true and parsed[1].dur == 75 and parsed[1].firstDeath == 4
		and parsed[1].hasStats == true and parsed[1].stats[1].dmg == 220000 and parsed[1].stats[4].side == 1
		and parsed[2].won == false and parsed[2].stats[4].side == 0 and parsed[2].stats[2].side == 1)

	-- Rated Tracker import with srounds only (no rstats): still infers 3v3 teams
	local rtParsed = C.ParseRounds("1.80.2:3.4", nil, players, 1)
	check("ParseRounds infers 3v3 team sides from srounds when rstats is absent",
		#rtParsed == 1 and rtParsed[1].hasStats == false and rtParsed[1].stats[1].side == 0
		and rtParsed[1].stats[2].side == 0 and rtParsed[1].stats[3].side == 0 and rtParsed[1].stats[4].side == 1)

	-- snapshot diff calculation across two consecutive rounds
	local snap1 = {
		myKey = "g1", myTeam = 0, myWins = 1, totalDmg = 400000, totalDeaths = 1,
		byKey = {
			g1 = { key = "g1", name = "Stinkie-Area52", guid = "g1", team = 0, dmg = 220000, heal = 30000, kb = 1, deaths = 0, wins = 1 },
			g2 = { key = "g2", name = "MateA-Area52", guid = "g2", team = 0, dmg = 180000, heal = 10000, kb = 0, deaths = 0, wins = 1 },
			g4 = { key = "g4", name = "FoeA-Tichondrius", guid = "g4", team = 1, dmg = 190000, heal = 12000, kb = 0, deaths = 1, wins = 0 },
		},
	}
	local snap2 = {
		myKey = "g1", myTeam = 1, myWins = 1, totalDmg = 850000, totalDeaths = 2,
		byKey = {
			g1 = { key = "g1", name = "Stinkie-Area52", guid = "g1", team = 1, dmg = 360000, heal = 55000, kb = 1, deaths = 1, wins = 1 },
			g2 = { key = "g2", name = "MateA-Area52", guid = "g2", team = 0, dmg = 420000, heal = 18000, kb = 1, deaths = 0, wins = 2 },
			g4 = { key = "g4", name = "FoeA-Tichondrius", guid = "g4", team = 1, dmg = 390000, heal = 22000, kb = 0, deaths = 1, wins = 0 },
		},
	}
	local r1, r2 = { dur = 75 }, { dur = 92 }
	R.ApplySnapshotDiff(r1, nil, snap1)
	R.ApplySnapshotDiff(r2, snap1, snap2)
	check("ApplySnapshotDiff computes exact per-round deltas, winner and firstDeath",
		r1.won == true and r1.statsByKey.g1.dmg == 220000 and r1.firstDeath.guid == "g4"
		and r2.won == false and r2.statsByKey.g1.dmg == 140000 and r2.statsByKey.g2.dmg == 240000
		and r2.statsByKey.g2.kb == 1 and r2.statsByKey.g2.side == 1 and r2.statsByKey.g4.side == 0 and r2.firstDeath.guid == "g1")

	-- DamageMeter fallback when between-round scoreboards stayed hidden
	local oldDM = rawget(_G, "C_DamageMeter")
	local oldEnumDM = Enum.DamageMeterType
	Enum.DamageMeterType = { DamageDone = 0, HealingDone = 2, Deaths = 9 }
	rawset(_G, "C_DamageMeter", {
		GetCombatSessionFromID = function(sid, metric)
			if sid ~= 42 then return nil end
			if metric == 0 then
				return { durationSeconds = 64, combatSources = {
					{ sourceGUID = "g1", name = "Stinkie", totalAmount = 310000 },
					{ sourceGUID = "g4", name = "FoeA", totalAmount = 250000 },
				} }
			elseif metric == 2 then
				return { combatSources = { { sourceGUID = "g1", name = "Stinkie", totalAmount = 45000 } } }
			elseif metric == 9 then
				return { combatSources = { { sourceGUID = "g4", name = "FoeA", totalAmount = 1, deathTimeSeconds = 63 } } }
			end
		end,
	})
	R.ResetShuffle()
	R.shuffle.active = true
	R.shuffle.rounds = { { dmSessionID = 42, allies = { { name = "MateA-Area52" }, { name = "HealA-Area52" } } } }
	local dmMatch = { bracket = "shuffle", rounds = 1, me = 1, team = 0, players = players }
	R.AttachShuffleRounds(dmMatch, { g1 = 1, g4 = 4 }, 0)
	local dmParsed = C.ParseRounds(dmMatch.srounds, dmMatch.rstats, players, 1)
	check("DamageMeter fallback fills per-round dmg, heal, deaths, duration, firstDeath and W/L",
		#dmParsed == 1 and dmParsed[1].dur == 64 and dmParsed[1].won == true and dmParsed[1].firstDeath == 4
		and dmParsed[1].stats[1].dmg == 310000 and dmParsed[1].stats[1].heal == 45000 and dmParsed[1].stats[4].deaths == 1)
	R.ResetShuffle()
	rawset(_G, "C_DamageMeter", oldDM)
	Enum.DamageMeterType = oldEnumDM

	-- Match History detail UI: round tabs and team separation in Round 1
	local oldArch = D.Archive()
	D.SetArchive({ v = 1, dict = {}, records = {}, statNames = {} })
	D.AddMatch(m)
	D.BuildSummaries()
	if not H.DetailRoundButton(1) then H.Toggle() end
	local sum = D.summaries[1]
	H.ShowDetail(sum)
	local bAll, bR1, bR2 = H.DetailRoundButton(1), H.DetailRoundButton(2), H.DetailRoundButton(3)
	check("Match History detail builds All + R1..R2 tabs for Solo Shuffle",
		bAll and bAll:IsShown() and bR1 and bR1:IsShown() and bR2 and bR2:IsShown())
	-- Click Round 1 button and verify Round 1 stats & team separation
	bR1:GetScript("OnClick")(bR1)
	check("Clicking R1 selects Round 1 tab", bR1.selected == true and bAll.selected == false)
	-- Click Damage header while on R1: teams must still stay separated (my team rows 1-3, enemies rows 4-6)
	local dmgHdr = H.DetailHeader(3)
	dmgHdr:GetScript("OnClick")(dmgHdr)
	local p = bR1:GetParent()
	local r1Top3 = (p.rows[1].cells[1]:GetText() or "") .. (p.rows[2].cells[1]:GetText() or "") .. (p.rows[3].cells[1]:GetText() or "")
	local r1Bot3 = (p.rows[4].cells[1]:GetText() or "") .. (p.rows[5].cells[1]:GetText() or "") .. (p.rows[6].cells[1]:GetText() or "")
	check("Round 1 keeps my team on top and enemies below with first death tag",
		r1Top3:find("Stinkie", 1, true) ~= nil and r1Top3:find("MateA", 1, true) ~= nil and r1Top3:find("HealA", 1, true) ~= nil
		and r1Bot3:find("FoeA", 1, true) ~= nil and r1Bot3:find("(1st)", 1, true) ~= nil)
	check("Round 1 shows round damage (220k) instead of match total (900k)",
		(p.rows[1].cells[3]:GetText() == "220k"))
	D.SetArchive(oldArch)

	-- Solo Shuffle fixes: preserve live party allies against shifted scoreboard factions + sum multi-segment DamageMeter sessions
	local shiftedSnap = {
		myKey = "g1", myTeam = 0, myWins = 1, totalDmg = 400000, totalDeaths = 1,
		byKey = {
			g1 = { key = "g1", name = "Stinkie-Area52", guid = "g1", team = 0, dmg = 200000, heal = 10000, kb = 1, deaths = 0, wins = 1 },
			g2 = { key = "g2", name = "MateA-Area52", guid = "g2", team = 1, dmg = 180000, heal = 10000, kb = 0, deaths = 0, wins = 1 },
			g3 = { key = "g3", name = "HealA-Area52", guid = "g3", team = 1, dmg = 20000, heal = 300000, kb = 0, deaths = 0, wins = 1 },
			g4 = { key = "g4", name = "FoeA-Tichondrius", guid = "g4", team = 0, dmg = 190000, heal = 5000, kb = 0, deaths = 1, wins = 0 },
		},
	}
	local liveRound = { dur = 60, allies = { { name = "MateA-Area52", guid = "g2" }, { name = "HealA-Area52", guid = "g3" } } }
	R.ApplySnapshotDiff(liveRound, nil, shiftedSnap)
	check("ApplySnapshotDiff keeps live party allies even when scoreboard factions shifted",
		liveRound.statsByKey.g2.side == 0 and liveRound.statsByKey.g3.side == 0 and liveRound.statsByKey.g4.side == 1)

	local oldDM2, oldEnumDM2 = rawget(_G, "C_DamageMeter"), Enum.DamageMeterType
	Enum.DamageMeterType = { DamageDone = 0, HealingDone = 2, Deaths = 9 }
	rawset(_G, "C_DamageMeter", {
		GetCombatSessionFromID = function(sid, metric)
			if metric == 0 then
				if sid == 10 then return { durationSeconds = 30, combatSources = { { sourceGUID = "g1", name = "Stinkie", totalAmount = 120000 } } } end
				if sid == 11 then return { durationSeconds = 25, combatSources = { { sourceGUID = "g1", name = "Stinkie", totalAmount = 180000 } } } end
			elseif metric == 2 then
				if sid == 10 then return { combatSources = { { sourceGUID = "g1", name = "Stinkie", totalAmount = 20000 } } } end
				if sid == 11 then return { combatSources = { { sourceGUID = "g1", name = "Stinkie", totalAmount = 35000 } } } end
			end
		end,
	})
	local multiDM = R.ReadDamageMeterRound({ 10, 11 })
	check("ReadDamageMeterRound sums damage, healing and duration across multiple combat segments in one round",
		multiDM and multiDM.dur == 55 and multiDM.statsByKey.g1.dmg == 300000 and multiDM.statsByKey.g1.heal == 55000)
	rawset(_G, "C_DamageMeter", oldDM2)
	Enum.DamageMeterType = oldEnumDM2
	flushErrors("Solo Shuffle individual round stats")
end

-- Shaman class resource bar (Elemental Maelstrom + Enhancement Maelstrom Weapon)
do
	local CP = ns.ClassPower
	local oldClass, oldPT, oldPower, oldPowerMax = UnitClass, UnitPowerType, UnitPower, UnitPowerMax
	local oldGetSpec = C_SpecializationInfo.GetSpecialization
	local oldGetAura = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
	UnitClass = function() return "Shaman", "SHAMAN" end
	UnitPowerType = function() return Enum.PowerType.Maelstrom end
	UnitPowerMax = function() return 100 end
	UnitPower = function() return 65 end
	C_SpecializationInfo.GetSpecialization = function() return 1 end
	CP:UpdateResource()
	check("Elemental Shaman shows Maelstrom on Class Resource bar",
		CP.powerType == Enum.PowerType.Maelstrom and CP.bar:IsShown() and CP.bar:GetValue() == 65)

	C_SpecializationInfo.GetSpecialization = function() return 2 end
	UnitPowerType = function() return Enum.PowerType.Mana end
	C_UnitAuras.GetPlayerAuraBySpellID = function(id) return id == 344179 and { applications = 7 } or nil end
	CP:UpdateResource()
	check("Enhancement Shaman shows Maelstrom Weapon stacks on Class Resource bar",
		CP.powerType == "MAELSTROM_WEAPON" and CP.bar:IsShown() and CP.bar:GetValue() == 7 and CP.bar.Text:GetText() == 7)

	UnitClass, UnitPowerType, UnitPower, UnitPowerMax = oldClass, oldPT, oldPower, oldPowerMax
	C_SpecializationInfo.GetSpecialization = oldGetSpec
	C_UnitAuras.GetPlayerAuraBySpellID = oldGetAura
	CP:UpdateResource()
	flushErrors("Shaman class resource bar")
end

-- Action bar RANGE_INDICATOR placeholder hidden so missing-glyph rectangle never renders
do
	local AB = ns.ActionBars
	local oldRI = rawget(_G, "RANGE_INDICATOR")
	rawset(_G, "RANGE_INDICATOR", "●")
	local btn = CreateFrame("Button", nil, UIParent)
	btn.HotKey = btn:CreateFontString(nil, "OVERLAY")
	local oldHK = ns.db.actionBars.hotkeys
	ns.db.actionBars.hotkeys = true
	btn.HotKey:SetText("●")
	AB.SyncHotkeyAlpha(btn)
	check("action bar hides RANGE_INDICATOR placeholder via alpha", btn.HotKey:GetAlpha() == 0)
	btn.HotKey:SetText("Q")
	AB.SyncHotkeyAlpha(btn)
	check("action bar keeps real keybind text visible", btn.HotKey:GetAlpha() == 1)
	ns.db.actionBars.hotkeys = oldHK
	rawset(_G, "RANGE_INDICATOR", oldRI)
	flushErrors("action bar RANGE_INDICATOR hide")
end

-- Flag Cap: enemy carrier distance uses enemy cap base even when revealed late in Blitz
do
	local FC = ns.FlagCap
	local L = FC.Logic
	local wsg = FC.BASE_SPOTS[1339]
	-- Alliance flag (carried by Horde) appearing right inside Horde base (Blitz delayed reveal) must still cap at Horde base
	local capA = L.CapSpotFor(wsg, "Alliance", wsg.Horde.x, wsg.Horde.y, 1000, 1000, 50)
	local capH = L.CapSpotFor(wsg, "Horde", wsg.Alliance.x, wsg.Alliance.y, 1000, 1000, 50)
	check("Alliance flag always caps at Horde base (even if first revealed at Horde base)", capA == wsg.Horde)
	check("Horde flag always caps at Alliance base (even if first revealed at Alliance base)", capH == wsg.Alliance)
	flushErrors("Flag Cap faction cap spots")
end

-- Player power bar: only show when using Mana (e.g. hide Shadow Insanity, show Holy Mana)
do
	local UF = ns.UF
	local f = UF.frames.player
	local c = ns.db.units.player
	local oldOnly, oldShow, oldPT = c.powerOnlyMana, c.showPower, UnitPowerType
	c.showPower = true
	c.powerOnlyMana = true
	UnitPowerType = function() return Enum.PowerType.Insanity end
	UF.SyncPowerBar(f)
	check("powerOnlyMana hides player power bar when resource is Insanity", not f.Power:IsShown())
	UnitPowerType = function() return Enum.PowerType.Mana end
	UF.SyncPowerBar(f)
	check("powerOnlyMana shows player power bar when resource is Mana", f.Power:IsShown())
	c.powerOnlyMana, c.showPower, UnitPowerType = oldOnly, oldShow, oldPT
	UF.SyncPowerBar(f)
	flushErrors("player powerOnlyMana option")
end

-- Party frames: ready check status on by default
do
	local P = ns.Party
	check("party readyCheck is on by default", ns.db.party.readyCheck == true)
	local f = P.frames[1]
	if f then
		P.ShowReady(f, "waiting")
		check("party ready check shows waiting icon", f.Ready:IsShown() and f.readyStatus == "waiting")
		P.FinishReady()
		check("party FinishReady converts waiting to notready", f.readyStatus == "notready" and f.Ready:IsShown())
		ns.db.party.readyCheck = false
		P.ShowReady(f, "ready")
		check("party ready check hides when option is off", not f.Ready:IsShown())
		ns.db.party.readyCheck = true
		P.ShowReady(f, nil)
	end
	flushErrors("party ready check")
end

-- Blitz auto-assist: off by default, promotes everyone when leader in Blitz
do
	local M = ns.Misc
	local A = ns.db.misc.auto
	check("blitzAssist is off by default (preset rule)", A.blitzAssist == false)
	local oldLeader, oldBlitz, oldEveryone, oldPartyInfo, oldIsInRaid = UnitIsGroupLeader, C_PvP.IsRatedSoloRBG, rawget(_G, "IsEveryoneAssistant"), rawget(_G, "C_PartyInfo"), IsInRaid
	local setCalls = 0
	rawset(_G, "C_PartyInfo", { SetEveryoneIsAssistant = function(v) if v then setCalls = setCalls + 1 end; return true end })
	rawset(_G, "IsEveryoneAssistant", function() return false end)
	C_PvP.IsRatedSoloRBG = function() return true end
	IsInRaid = function() return true end
	UnitIsGroupLeader = function() return true end
	M.blitzAssistDone = nil
	M.ApplyBlitzAssist()
	check("blitzAssist does nothing when disabled", setCalls == 0)
	A.blitzAssist = true
	M.ApplyBlitzAssist()
	check("blitzAssist sets everyone assistant when leader in Blitz", setCalls == 1 and M.blitzAssistDone == true)
	M.ApplyBlitzAssist()
	check("blitzAssist only triggers once per Blitz match", setCalls == 1)
	M.blitzAssistDone = nil
	C_PvP.IsRatedSoloRBG = function() return false end
	M.ApplyBlitzAssist()
	check("blitzAssist does nothing outside Blitz", setCalls == 1)
	-- Duo-queue HOME party leader while NOT instance raid leader must not trigger Blitz assist
	C_PvP.IsRatedSoloRBG = function() return true end
	M.blitzAssistDone = nil
	IsInRaid = function(cat) return cat == nil end -- not in instance raid
	UnitIsGroupLeader = function(_, cat) return cat == nil end -- HOME leader only
	M.ApplyBlitzAssist()
	check("blitzAssist ignores HOME duo-queue party leader when not instance raid leader", setCalls == 1 and not M.blitzAssistDone)
	A.blitzAssist = false
	M.blitzAssistDone = nil
	UnitIsGroupLeader, C_PvP.IsRatedSoloRBG, IsInRaid = oldLeader, oldBlitz, oldIsInRaid
	rawset(_G, "IsEveryoneAssistant", oldEveryone)
	rawset(_G, "C_PartyInfo", oldPartyInfo)
	flushErrors("Blitz auto-assist")
end

-- M+ Dungeon Teleporter popup
do
	local TP = ns.MPlusTeleport
	local c = ns.db.misc.mplusTeleport
	check("M+ teleporter is off by default (preset rule)", c.enabled == false)
	local oldLFG = rawget(_G, "C_LFGList")
	local oldSB = rawget(_G, "C_SpellBook")
	local oldFlyout = rawget(_G, "C_Flyout")
	local oldSpellCD = C_Spell.GetSpellCooldown
	local oldSpellName = C_Spell.GetSpellName
	local oldSpellDesc = C_Spell.GetSpellDescription
	local oldKnown = rawget(_G, "IsSpellKnown")
	local oldInst = GetInstanceInfo
	local oldNow = GetTime

	local known = {}
	rawset(_G, "C_SpellBook", {
		IsSpellKnown = function(id) return known[id] == true end,
		GetNumSpellBookSkillLines = function() return 1 end,
		GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 1 } end,
		GetSpellBookItemInfo = function() return { itemType = Enum.SpellBookItemType.Flyout, actionID = 99 } end,
	})
	rawset(_G, "C_Flyout", {
		GetFlyoutInfo = function(fid) return "Hero's Path", "", 1, fid == 99 end,
		GetFlyoutSlotInfo = function(fid, j) if fid == 99 and j == 1 then return 999999, 999999, true end end,
	})
	rawset(_G, "IsSpellKnown", function(id) return known[id] == true end)
	C_Spell.GetSpellName = function(id) return id == 1254400 and "Path of the Windrunners" or "Teleport" end
	C_Spell.GetSpellDescription = function(id) return id == 999999 and "Teleport to the entrance of Future Spire." or "" end
	local cdStart, cdDur = 0, 0
	C_Spell.GetSpellCooldown = function() return { startTime = cdStart, duration = cdDur, isEnabled = true } end
	local now = 1000
	GetTime = function() return now end
	GetInstanceInfo = function() return "Dornogal", "none", 0, "", 0, 0, false, 2552 end
	rawset(_G, "C_LFGList", {
		GetSearchResultInfo = function(id)
			if id == 1 then return { activityIDs = { 501 } } end
			if id == 2 then return { activityIDs = { 502 } } end
			if id == 3 then return { activityIDs = { 503 } } end
		end,
		GetActivityInfoTable = function(aid)
			if aid == 501 then return { mapID = 2805, fullName = "Windrunner Spire (Mythic Keystone)", categoryID = 2, isMythicPlusActivity = true } end
			if aid == 502 then return { mapID = 1209, fullName = "Skyreach (Mythic Keystone)", categoryID = 2, isMythicPlusActivity = true } end
			if aid == 503 then return { mapID = 9999, fullName = "Future Spire (Mythic Keystone)", categoryID = 2, isMythicPlusActivity = true } end
		end,
	})

	-- off: does nothing
	known[1254400] = true
	TP.OnJoinedGroup(1)
	check("M+ teleporter does not show when disabled", not (TP.frame and TP.frame:IsShown()))

	-- enabled, spell NOT learned: does not show
	c.enabled = true
	known[1254400] = false
	TP.OnJoinedGroup(1)
	check("M+ teleporter does not show when spell is not learned", not (TP.frame and TP.frame:IsShown()))

	-- enabled, spell learned, ready: shows secure button with spell attribute
	known[1254400] = true
	TP.OnJoinedGroup(1)
	check("M+ teleporter shows when joining a dungeon with a learned teleport",
		TP.frame and TP.frame:IsShown() and TP.frame.btn:GetAttribute("type") == "spell"
		and TP.frame.btn:GetAttribute("spell") == 1254400
		and TP.frame.btn.dungeon:GetText() == "Windrunner Spire"
		and TP.frame.btn.status:GetText():find("Path of the Windrunners", 1, true) ~= nil)

	-- on cooldown: displays remaining time AND prints a chat message once when opening on cooldown
	cdStart, cdDur = 1000, 7200 -- 2h 0m
	TP.UpdateCooldown()
	check("M+ teleporter shows remaining cooldown when spell is on cooldown",
		TP.frame.btn.status:GetText() == "On cooldown: 2h 0m")
	local printed = {}
	local oldPrint = ns.Print
	ns.Print = function(_, msg) printed[#printed + 1] = msg end
	TP.Hide("leftGroup")
	TP.OnJoinedGroup(1)
	ns.Print = oldPrint
	check("M+ teleporter prints a chat message when teleport is on cooldown",
		#printed == 1 and printed[1] == "Windrunner Spire teleport is on cooldown (2h 0m remaining).",
		tostring(printed[1]))
	cdStart, cdDur = 0, 0

	-- Intentionally not in UISpecialFrames so pressing Esc to close Group Finder never kills the teleport popup
	local inSpecial = false
	for _, n in ipairs(UISpecialFrames) do
		if n == "StinkieUI_MPlusTeleport" or n == "StinkieUI_MPlusTeleportEsc" then inSpecial = true end
	end
	check("M+ teleporter is not registered in UISpecialFrames (Esc closes Group Finder without dismissing popup)",
		not inSpecial)
	TP.Hide("close")
	check("dismissing M+ teleport popup hides it", not TP.frame:IsShown())

	-- Skyreach supports legacy WoD spell ID (159898) if Midnight ID (1254555) isn't known
	known[159898] = true
	TP.OnJoinedGroup(2)
	check("Skyreach falls back to learned legacy WoD teleport spell",
		TP.frame:IsShown() and TP.frame.btn:GetAttribute("spell") == 159898)
	TP.frame.close:GetScript("OnClick")(TP.frame.close)
	check("clicking X button dismisses M+ teleport popup", not TP.frame:IsShown())

	-- Future-proof Hero's Path flyout fallback matches unmapped dungeons by description
	known[999999] = true
	TP.OnJoinedGroup(3)
	check("M+ teleporter discovers unmapped future dungeons via Hero's Path flyouts",
		TP.frame:IsShown() and TP.frame.btn:GetAttribute("spell") == 999999)
	TP.Hide()

	-- Already inside the dungeon: does not pop up
	GetInstanceInfo = function() return "Windrunner Spire", "party", 8, "", 5, 0, false, 2805 end
	now = 1020
	TP.OnJoinedGroup(1)
	check("M+ teleporter skips popup if already inside the dungeon", not TP.frame:IsShown())

	c.enabled = false
	rawset(_G, "C_LFGList", oldLFG)
	rawset(_G, "C_SpellBook", oldSB)
	rawset(_G, "C_Flyout", oldFlyout)
	C_Spell.GetSpellCooldown = oldSpellCD
	C_Spell.GetSpellName = oldSpellName
	C_Spell.GetSpellDescription = oldSpellDesc
	rawset(_G, "IsSpellKnown", oldKnown)
	GetInstanceInfo = oldInst
	GetTime = oldNow
	flushErrors("M+ Dungeon Teleporter")
end

-- Match History Stats: hero split by spec, weekday Sun-Sat order, context-aware column 1 header
do
	local H = StinkieUI_History
	local D = H.Data
	local sample = {
		{ spec = 265, hero = 58, result = "W", t = 1700000000, allies = { "Ally-Area52" }, enemies = {}, enemySpecs = {}, allySpecs = {} },
		{ spec = 267, hero = 58, result = "L", t = 1700000000, allies = { "Ally-Area52" }, enemies = {}, enemySpecs = {}, allySpecs = {} },
	}
	local hrows = D.Group(sample, "hero")
	check("hero talent grouping separates same hero tree across specs",
		#hrows == 2 and ((hrows[1].key == "265:58" and hrows[2].key == "267:58") or (hrows[1].key == "267:58" and hrows[2].key == "265:58")))

	if not _G.StinkieUI_MatchHistory then H.Toggle() end
	local win = _G.StinkieUI_MatchHistory
	local p = win and win.stats
	if p then
		local wd = { { key = 5, games = 2 }, { key = 0, games = 1 }, { key = 3, games = 4 }, { key = 6, games = 1 }, { key = 1, games = 3 } }
		local oldArch = D.Archive()
		D.SetArchive({ v = 1, dict = {}, records = {}, statNames = {} })
		D.AddMatch({ t = 1700000000, char = "Stinkie-Area52", bracket = "2v2", map = "Nagrand", result = "W", me = 1, team = 0, spec = 265, hero = 58,
			players = { { name = "Stinkie-Area52", team = 0, spec = 265, dmg = 100 }, { name = "Mate-Area52", team = 0, spec = 256, dmg = 50 }, { name = "Foe-Area52", team = 1, spec = 71, dmg = 80 } } })
		D.BuildSummaries()
		H.SetGroupBy("weekday")
		H.SortRows(wd)
		check("weekday sorts Sunday (0) through Saturday (6), not alphabetically",
			wd[1].key == 0 and wd[2].key == 1 and wd[3].key == 3 and wd[4].key == 5 and wd[5].key == 6)
		H.SetGroupBy("teammate")
		check("teammate stats header says 'With' instead of 'Group' or 'v'",
			p.headers[1].label == "With" and p.headers[1].text:GetText():find("With", 1, true) ~= nil)
		H.SetGroupBy("map")
		D.SetArchive(oldArch)
	end
	flushErrors("Match History hero/weekday/header fixes")
end

-- Match History v1.0 upgrade: codec int/disp/dtak, DamageMeter stats, heroNames, notes/stars,
-- Solo Shuffle round-accurate stats & drill-down, Charts & Analytics, and Match Detail UX
do
	local R = ns.MatchRecorder
	local C = R.Codec
	local H = StinkieUI_History
	local D = H.Data

	-- 1. Codec backwards compatibility & new trailing player fields (int, disp, dtak)
	local mNew = {
		t = 1730000000, char = "Stinkie-Area52", bracket = "3v3", map = "Nagrand Arena",
		result = "W", dur = 180, me = 1, team = 0, spec = 265, hero = 58,
		rating = 1950, ratingAfter = 1972, mmr = 1980, enemyMMR = 1960,
		players = {
			{ name = "Stinkie-Area52", class = "WARLOCK", spec = 265, team = 0, dmg = 360000, heal = 40000, kb = 2, deaths = 0, rating = 1950, change = 22, mmr = 1980, role = 8, int = 5, disp = 1, dtak = 190000 },
			{ name = "HealA-Area52", class = "PRIEST", spec = 256, team = 0, dmg = 40000, heal = 420000, kb = 0, deaths = 0, rating = 1960, change = 20, mmr = 1980, role = 4, int = 0, disp = 9, dtak = 120000 },
			{ name = "FoeA-Tichondrius", class = "MAGE", spec = 63, team = 1, dmg = 290000, heal = 15000, kb = 0, deaths = 1, rating = 1970, change = -18, mmr = 1960, role = 8, int = 3, disp = 2, dtak = 340000 },
		},
	}
	local encoded = C.Encode(mNew)
	local decoded = C.Decode(encoded)
	check("Codec round-trips player interrupts, dispels and damage taken",
		decoded and decoded.players[1].int == 5 and decoded.players[1].disp == 1 and decoded.players[1].dtak == 190000
		and decoded.players[2].disp == 9 and decoded.players[3].int == 3)
	-- Strip the 3 trailing player fields to simulate an older saved line
	local oldRow = "Stinkie-Area52,9,265,Human,0,8,360000,40000,2,0,0,1950,22,1980,0,"
	local oldLine = encoded:match("^(.*;)[^;]*$") .. oldRow
	local decodedOld = C.Decode(oldLine)
	check("Codec decodes legacy player rows without int/disp/dtak cleanly",
		decodedOld and decodedOld.players[1].name == "Stinkie-Area52" and decodedOld.players[1].dmg == 360000
		and decodedOld.players[1].int == nil and decodedOld.players[1].disp == nil and decodedOld.players[1].dtak == nil)

	-- 2. AttachDamageMeterStats captures Interrupts, Dispels, DamageTaken from new sessions
	local oldDM, oldEnumT, oldEnumST = rawget(_G, "C_DamageMeter"), Enum.DamageMeterType, Enum.DamageMeterSessionType
	Enum.DamageMeterType = { DamageDone = 0, HealingDone = 2, Interrupts = 5, Dispels = 6, DamageTaken = 7, Deaths = 9 }
	Enum.DamageMeterSessionType = { Overall = 0, Current = 1, Expired = 2 }
	rawset(_G, "C_DamageMeter", {
		GetAvailableCombatSessions = function() return { { sessionID = 100 }, { sessionID = 101 } } end,
		GetCombatSessionFromID = function(sid, metric)
			if sid ~= 101 then return nil end
			if metric == 5 then return { combatSources = { { sourceGUID = "g1", name = "Stinkie", totalAmount = 4 } } }
			elseif metric == 6 then return { combatSources = { { sourceGUID = "g2", name = "HealA", totalAmount = 7 } } }
			elseif metric == 7 then return { combatSources = { { sourceGUID = "g1", name = "Stinkie", totalAmount = 215000 } } }
			end
		end,
	})
	R.state.matchDmBefore = { [100] = true }
	local dmTarget = { players = { { name = "Stinkie-Area52" }, { name = "HealA-Area52" } } }
	R.AttachDamageMeterStats(dmTarget, { g1 = 1, g2 = 2 })
	check("AttachDamageMeterStats fills int, disp and dtak from post-match sessions",
		dmTarget.players[1].int == 4 and dmTarget.players[1].dtak == 215000 and dmTarget.players[2].disp == 7)
	R.state.matchDmBefore = nil
	rawset(_G, "C_DamageMeter", oldDM)
	Enum.DamageMeterType, Enum.DamageMeterSessionType = oldEnumT, oldEnumST

	-- 3. Archive heroNames, personal notes & stars, and analytics
	local oldArch = D.Archive()
	D.SetArchive({ v = 1, dict = {}, records = {}, statNames = {} })
	D.Add(encoded, nil, { [58] = "Hellcaller" })
	check("D.Add persists heroNames across alts in archive", D.Archive().heroNames[58] == "Hellcaller")

	-- Add a rich sequence of matches (2 sessions separated by >45 min, plus a Solo Shuffle with rounds)
	local baseT = 1730000000
	local function mk3v3(offsetSec, res, r0, r1, mmr, map)
		return {
			t = baseT + offsetSec, char = "Stinkie-Area52", bracket = "3v3", map = map or "Nagrand Arena",
			result = res, dur = 150, queue = 90, me = 1, team = 0, spec = 265, hero = 58,
			rating = r0, ratingAfter = r1, mmr = mmr, enemyMMR = mmr - 10,
			players = {
				{ name = "Stinkie-Area52", class = "WARLOCK", spec = 265, team = 0, dmg = 300000, heal = 30000, kb = 1, deaths = res == "L" and 1 or 0, rating = r0, change = r1 - r0, mmr = mmr, role = 8, int = 3, disp = 1, dtak = 180000 },
				{ name = "HealA-Area52", class = "PRIEST", spec = 256, team = 0, dmg = 20000, heal = 380000, kb = 0, deaths = 0, rating = r0, change = r1 - r0, mmr = mmr, role = 4, int = 0, disp = 6, dtak = 100000 },
				{ name = "FoeA-Tichondrius", class = "MAGE", spec = 63, team = 1, dmg = 250000, heal = 10000, kb = res == "L" and 1 or 0, deaths = res == "W" and 1 or 0, rating = r0, change = r0 - r1, mmr = mmr - 10, role = 8, int = 2, disp = 0, dtak = 290000 },
			},
		}
	end
	D.AddMatch(mk3v3(300, "L", 1972, 1958, 1970, "Blade's Edge Arena"))
	D.AddMatch(mk3v3(600, "L", 1958, 1942, 1955, "Blade's Edge Arena"))
	D.AddMatch(mk3v3(900, "W", 1942, 1960, 1965, "Nagrand Arena"))
	-- New session (>45m later): Solo Shuffle with 6 rounds and first deaths
	local shufPlayers = {
		{ name = "Stinkie-Area52", class = "WARLOCK", spec = 265, team = 0, dmg = 900000, heal = 100000, kb = 4, deaths = 1, rating = 2000, change = 25, mmr = 2050, role = 8 },
		{ name = "MateA-Area52", class = "WARRIOR", spec = 71, team = 0, dmg = 850000, heal = 50000, kb = 2, deaths = 1, role = 8 },
		{ name = "HealA-Area52", class = "PRIEST", spec = 256, team = 0, dmg = 100000, heal = 1400000, kb = 0, deaths = 0, role = 4 },
		{ name = "FoeA-Tichondrius", class = "MAGE", spec = 63, team = 1, dmg = 820000, heal = 40000, kb = 1, deaths = 2, role = 8 },
		{ name = "FoeB-Tichondrius", class = "ROGUE", spec = 261, team = 1, dmg = 780000, heal = 30000, kb = 1, deaths = 1, role = 8 },
		{ name = "HealB-Tichondrius", class = "DRUID", spec = 105, team = 1, dmg = 80000, heal = 1350000, kb = 0, deaths = 1, role = 4 },
	}
	D.AddMatch({
		t = baseT + 5000, char = "Stinkie-Area52", bracket = "shuffle", map = "Ruins of Lordaeron",
		result = "W", rounds = 4, dur = 465, queue = 420, me = 1, team = 0, spec = 265, hero = 58,
		rating = 2000, ratingAfter = 2025, mmr = 2050, enemyMMR = 2040,
		players = shufPlayers, srounds = "1.70.2:3.4/1.80.2:6.5/0.65.4:3.1/1.75.4:6.2/0.90.5:3.5/1.85.5:6.2",
	})
	D.BuildSummaries()

	-- Notes & Stars
	local shufSum = D.summaries[1]
	check("Shuffle summary records 6 rounds and first-death breakdown",
		shufSum.shuffleRounds and #shufSum.shuffleRounds == 6 and shufSum.fdMe == 1 and shufSum.fdAlly == 1 and shufSum.fdEnemy == 4 and shufSum.fdTotal == 6)
	D.SetNote(shufSum, "Watched pillar positioning vs Mage")
	check("D.SetNote persists personal note and makes it searchable",
		D.GetNote(shufSum) == "Watched pillar positioning vs Mage"
		and D.Match(shufSum, { search = "pillar" }))
	local starred = D.ToggleStar(shufSum)
	check("D.ToggleStar bookmarks match and starred filter matches only starred games",
		starred == true and D.IsStarred(shufSum) and #D.Filter(D.summaries, { starred = true }) == 1)

	-- Solo Shuffle round-accurate teammate grouping & drill-down
	local shufOnly = D.Filter(D.summaries, { bracket = "shuffle" })
	local mateRows = D.Group(shufOnly, "teammate")
	local mateMap = {}
	for _, r in ipairs(mateRows) do mateMap[r.key] = r end
	check("Solo Shuffle teammate stats count actual per-round pairings (MateA 2-0, FoeA 1-1)",
		mateMap["MateA-Area52"] and mateMap["MateA-Area52"].w == 2 and mateMap["MateA-Area52"].l == 0
		and mateMap["FoeA-Tichondrius"] and mateMap["FoeA-Tichondrius"].w == 1 and mateMap["FoeA-Tichondrius"].l == 1)
	check("Solo Shuffle drill-down by allyComp matches round compositions",
		#D.Filter(shufOnly, { drillBy = "allyComp", drillKey = "71+256+265" }) == 1)

	-- Analytics functions: RatingPoints, RollingWinRate, Heatmap, Sessions, Momentum, ShuffleDist, MatchSummaryText
	local rpts = D.RatingPoints(D.summaries)
	check("D.RatingPoints returns chronological rated points with peak", #rpts == 5 and rpts[1].t < rpts[#rpts].t)

	-- TopRatingSeries focuses PvP rating/MMR/both & M+ score trends on the single highest (char, spec[, bracket])
	local mixedPvP = {
		{ summary = { char = "Main - Area52", spec = 265, bracket = "blitz" }, t = 100, bracket = "blitz", rating = 2900, mmr = 3000 },
		{ summary = { char = "Alt - Area52", spec = 266, bracket = "shuffle" }, t = 200, bracket = "shuffle", rating = 1600, mmr = 1650 },
		{ summary = { char = "Main - Area52", spec = 265, bracket = "blitz" }, t = 300, bracket = "blitz", rating = 3200, mmr = 3350 },
		{ summary = { char = "Main - Area52", spec = 267, bracket = "blitz" }, t = 400, bracket = "blitz", rating = 2100, mmr = 2200 },
		{ summary = { char = "Main - Area52", spec = 265, bracket = "3v3" }, t = 450, bracket = "3v3", rating = 2400, mmr = 2450 },
		{ summary = { char = "Alt - Area52", spec = 266, bracket = "shuffle" }, t = 500, bracket = "shuffle", rating = 1750, mmr = 1800 },
		{ summary = { char = "Main - Area52", spec = 265, bracket = "blitz" }, t = 600, bracket = "blitz", rating = 3413, mmr = 3550 },
		-- One-off higher peak with only 1 match should not starve a real multi-match series
		{ summary = { char = "OneOff - Area52", spec = 267, bracket = "blitz" }, t = 700, bracket = "blitz", rating = 3500, mmr = 3600 },
	}
	local topR, metaR = D.TopRatingSeries(mixedPvP, { field = "rating", byBracket = true })
	check("TopRatingSeries PvP rating picks highest multi-match (char, spec, bracket)",
		#topR == 3 and metaR.char == "Main - Area52" and metaR.spec == 265 and metaR.bracket == "blitz"
		and topR[1].rating == 2900 and topR[3].rating == 3413 and metaR.multi == true)
	local topM, metaM = D.TopRatingSeries(mixedPvP, { field = "mmr", byBracket = true })
	check("TopRatingSeries PvP mmr picks highest multi-match (char, spec, bracket)",
		#topM == 3 and metaM.char == "Main - Area52" and metaM.spec == 265 and topM[3].mmr == 3550)
	local topB, metaB = D.TopRatingSeries(mixedPvP, { field = "both", byBracket = true })
	check("TopRatingSeries PvP both picks highest multi-match (char, spec, bracket)",
		#topB == 3 and metaB.char == "Main - Area52" and metaB.spec == 265)

	local mixedMPlus = {
		{ summary = { char = "Main - Area52", spec = 266 }, t = 100, score = 2800 },
		{ summary = { char = "Alt - Area52", spec = 64 }, t = 200, score = 1400 },
		{ summary = { char = "Main - Area52", spec = 266 }, t = 300, score = 3150 },
		{ summary = { char = "Alt - Area52", spec = 64 }, t = 400, score = 1650 },
		{ summary = { char = "Main - Area52", spec = 266 }, t = 500, score = 3420 },
	}
	local topS, metaS = D.TopRatingSeries(mixedMPlus, { field = "score", byBracket = false })
	check("TopRatingSeries M+ score picks highest (char, spec) without alt zigzags",
		#topS == 3 and metaS.char == "Main - Area52" and metaS.spec == 266 and topS[1].score == 2800 and topS[3].score == 3420)
	local rwr = D.RollingWinRate(D.summaries, 3)
	check("D.RollingWinRate produces rolling window entries", #rwr == 5 and rwr[#rwr].rate >= 0 and rwr[#rwr].rate <= 1)
	local hm = D.Heatmap(D.summaries)
	local hmTotal = 0
	for d = 0, 6 do for b = 1, 6 do hmTotal = hmTotal + hm[d][b].games end end
	check("D.Heatmap bins every match into day x 4h block", hmTotal == 5)
	local sess = D.Sessions(D.summaries, 2700)
	check("D.Sessions groups matches separated by >45m into 2 sessions (newest first)",
		#sess == 2 and sess[1].games == 1 and sess[2].games == 4)
	local mom = D.Momentum(D.summaries)
	check("D.Momentum tracks first game, after win, after loss and after 2+ losses",
		mom.first.games == 2 and mom.afterWin.games == 1 and mom.afterLoss.games == 2 and mom.after2Losses.games == 1 and mom.after2Losses.rw == 1)
	local sdist = D.ShuffleDist(D.summaries)
	check("D.ShuffleDist counts 0-6 distribution and first deaths",
		sdist.total == 1 and sdist.counts[4] == 1 and sdist.fdMe == 1 and sdist.fdAlly == 1 and sdist.fdEnemy == 4)
	local summaryTxt = D.MatchSummaryText(D.Get(shufSum.i))
	check("D.MatchSummaryText builds shareable Discord summary with map, rating and top stats",
		summaryTxt:find("Ruins of Lordaeron", 1, true) ~= nil and summaryTxt:find("2025", 1, true) ~= nil and summaryTxt:find("Stinkie", 1, true) ~= nil)

	-- 4. UI smoke & behavior tests: Match Detail UX, Drill-down, and Charts tab
	if not _G.StinkieUI_MatchHistory then H.Toggle() end
	local win = _G.StinkieUI_MatchHistory
	win:Show()
	H.Refresh()
	H.ShowDetail(D.summaries[2])
	local det = win.detail
	check("Match Detail shows Prev/Next, Star, Copy summary, Note box and Team Total rows",
		det:IsShown() and det.prevBtn and det.nextBtn and det.starBtn and det.copySummary and det.noteBox
		and det.teamTotals[1]:IsShown() and det.teamTotals[2]:IsShown()
		and det.teamTotals[1].cells[1]:GetText():find("My Team Total", 1, true) ~= nil)
	-- Step to previous (newer) match via Prev button
	det.prevBtn:GetScript("OnClick")(det.prevBtn)
	check("Prev button in Match Detail steps to the newer match in the filtered list",
		det.summary == D.summaries[1])
	-- Copy summary button runs cleanly without error
	det.copySummary:GetScript("OnClick")(det.copySummary)
	det:Hide()

	-- Drill-down from stats -> filtered matches with persistent top activeBar chip visible across tabs
	if win.clearFilters then win.clearFilters:GetScript("OnClick")(win.clearFilters) end
	H.DrillDown("teammate", "HealA-Area52", "HealA-Area52")
	check("H.DrillDown switches to Matches tab, applies drill filter and displays top-bar filter chip",
		win.matches:IsShown() and win.activeBar and win.activeBar.chips[1]:IsShown()
		and win.activeBar.chips[1].text:GetText():find("HealA-Area52", 1, true) ~= nil
		and win.clearFilters and win.clearFilters.text:GetText() == "Clear filters")
	-- Switching to Match Stats keeps the active filter chip visible in the top bar
	win.tabStats:GetScript("OnClick")(win.tabStats)
	check("Active filter chip stays visible on Match Stats tab and clicking it removes the filter",
		win.stats:IsShown() and win.activeBar.chips[1]:IsShown())
	check("Stats KPI card 3 shows CURRENT STREAK without 'Now ' prefix",
		win.stats.statCards and win.stats.statCards[3].label:GetText() == "CURRENT STREAK"
		and not tostring(win.stats.statCards[3].value:GetText() or ""):find("^Now "))
	win.activeBar.chips[1]:GetScript("OnClick")(win.activeBar.chips[1])
	check("Clicking top-bar filter chip clears that filter immediately", not win.activeBar.chips[1]:IsShown())

	-- Eye of the Storm + Rated Eye of the Storm merge into one "Eye of the Storm" map
	D.SetArchive({ v = 1, dict = {}, records = {}, statNames = {} })
	D.AddMatch({ t = baseT + 100, char = "Stinkie-Area52", bracket = "blitz", map = "Rated Eye of the Storm", result = "W", me = 1, team = 0, spec = 265,
		players = { { name = "Stinkie-Area52", team = 0, spec = 265, dmg = 100 } } })
	D.AddMatch({ t = baseT + 200, char = "Stinkie-Area52", bracket = "blitz", map = "Eye of the Storm", result = "L", me = 1, team = 0, spec = 265,
		players = { { name = "Stinkie-Area52", team = 0, spec = 265, dmg = 100 } } })
	D.BuildSummaries()
	local eotsMaps = D.Group(D.summaries, "map")
	check("Rated Eye of the Storm and Eye of the Storm combine under Eye of the Storm",
		#eotsMaps == 1 and eotsMaps[1].key == "Eye of the Storm" and eotsMaps[1].games == 2
		and D.MatchSummaryText(D.Get(D.summaries[2].i)):find("Eye of the Storm", 1, true) ~= nil
		and D.MatchSummaryText(D.Get(D.summaries[2].i)):find("Rated Eye of the Storm", 1, true) == nil)
	D.SetArchive({ v = 1, dict = {}, records = {}, statNames = {} })
	D.Add(encoded, nil, { [58] = "Hellcaller" })
	D.AddMatch(mk3v3(300, "L", 1972, 1958, 1970, "Blade's Edge Arena"))
	D.AddMatch({
		t = baseT + 5000, char = "Stinkie-Area52", bracket = "shuffle", map = "Ruins of Lordaeron",
		result = "W", rounds = 4, dur = 465, queue = 420, me = 1, team = 0, spec = 265, hero = 58,
		rating = 2000, ratingAfter = 2025, mmr = 2050, enemyMMR = 2040,
		players = shufPlayers, srounds = "1.70.2:3.4/1.80.2:6.5/0.65.4:3.1/1.75.4:6.2/0.90.5:3.5/1.85.5:6.2",
	})
	D.BuildSummaries()

	-- Charts tab: render every mode cleanly without errors
	win.tabCharts:GetScript("OnClick")(win.tabCharts)
	check("Charts tab activates and renders performance, sessions, heatmap and map/shuffle panels",
		win.charts and win.charts:IsShown() and win.charts.sess.rows[1]:IsShown())
	for _, mode in ipairs({ "rating", "mmr", "both", "winrate" }) do
		local btn = win.charts.perf.modeBtns[mode]
		btn:GetScript("OnClick")(btn)
	end
	win.charts.dist.btnShuffle:GetScript("OnClick")(win.charts.dist.btnShuffle)
	check("Charts Shuffle 0-6 mode shows shuffle histogram panel", win.charts.dist.shuf:IsShown())
	win.charts.dist.btnMaps:GetScript("OnClick")(win.charts.dist.btnMaps)
	check("Charts Top Maps mode shows map win-rate bars", win.charts.dist.maps:IsShown())

	D.SetArchive(oldArch)
	flushErrors("Match History v1.0 upgrade")
end

-- Stinkie UI Minimap Button: shown by default, round/square placement, left/right/middle clicks, toggleable
do
	local MB = ns.MinimapButton
	local mbc = ns.db.minimapButton
	check("Stinkie UI minimap button is created and shown by default", MB and MB.button and MB.button:IsShown())
	local rx, ry = MB.OffsetFor(45, 140, 140, false)
	local sx, sy = MB.OffsetFor(45, 140, 140, true)
	check("Minimap button OffsetFor projects onto circle for round and corner for square",
		math.abs(rx - 78 * math.cos(math.rad(45))) < 0.01 and math.abs(sx - 78) < 0.01 and math.abs(sy - 78) < 0.01)

	local openedTab, toggledOpts
	local oldToggle, oldOpen = ns.ToggleOptions, ns.MatchRecorder.Open
	ns.ToggleOptions = function() toggledOpts = true end
	ns.MatchRecorder.Open = function(tab) openedTab = tab or "matches" end
	MB.button:GetScript("OnClick")(MB.button, "LeftButton")
	check("Minimap button left-click opens Stinkie UI options", toggledOpts == true)
	MB.button:GetScript("OnClick")(MB.button, "RightButton")
	check("Minimap button right-click opens Match History", openedTab == "matches")
	MB.button:GetScript("OnClick")(MB.button, "MiddleButton")
	check("Minimap button middle-click opens Match Stats", openedTab == "stats")
	ns.ToggleOptions, ns.MatchRecorder.Open = oldToggle, oldOpen

	mbc.enabled = false
	MB:Refresh()
	check("Minimap button hides when disabled in options", not MB.button:IsShown())
	mbc.enabled = true
	mbc.size = 34
	MB:Refresh()
	check("Minimap button shows and resizes when re-enabled", MB.button:IsShown() and MB.button:GetWidth() == 34)
	mbc.size = 30
	MB:Refresh()
	flushErrors("Stinkie UI minimap button")
end

-- Combat logging defaults: automatic logging off for new setups, advanced combat logging on
check("default combatLog has enabled=false and advanced=true",
	ns.defaults.combatLog.enabled == false and ns.defaults.combatLog.advanced == true)

-- Match History deep-dive & Whole-UI ease-of-use (pre-1.0 batch)
do
	local H = StinkieUI_History
	local D = H.Data
	local R = ns.MatchRecorder
	local oldArch = D.Archive()
	D.SetArchive({ v = 1, dict = {}, records = {}, statNames = {} })

	local baseT = 1731000000
	local function mk3(off, res, r0, r1, map, dmg, heal)
		return {
			t = baseT + off, char = "Stinkie-Area52", bracket = "3v3", map = map, season = 1,
			result = res, dur = 120, queue = 60, me = 1, team = 0, spec = 265, hero = 58,
			rating = r0, ratingAfter = r1, mmr = r1 + 10, enemyMMR = r1,
			players = {
				{ name = "Stinkie-Area52", class = 9, spec = 265, team = 0, dmg = dmg, heal = heal, kb = 2, hk = 9, deaths = res == "L" and 3 or 0, rating = r0, rchg = r1 - r0, mmr = r1 + 10, role = 8, int = 4, disp = 1, dtak = 150000 },
				{ name = "BestBud-Area52", class = 5, spec = 256, team = 0, dmg = 20000, heal = 400000, kb = 0, deaths = 0, role = 4, int = 0, disp = 7 },
				{ name = "RivalGuy-Tichondrius", class = 8, spec = 63, team = 1, dmg = 280000, heal = 10000, kb = 1, deaths = res == "W" and 1 or 0, role = 8, int = 2, disp = 0 },
			},
		}
	end
	D.AddMatch(mk3(100, "W", 1900, 1924, "Nagrand Arena", 420000, 40000))
	D.AddMatch(mk3(400, "W", 1924, 1952, "Nagrand Arena", 510000, 55000))
	local mLoss1 = mk3(700, "L", 1952, 1938, "Blade's Edge Arena", 310000, 30000)
	mLoss1.players[2].name = "OtherHeal-Area52"
	D.AddMatch(mLoss1)
	local mLoss2 = mk3(850, "L", 1938, 1920, "Blade's Edge Arena", 290000, 25000)
	mLoss2.players[2].name = "OtherHeal-Area52"
	D.AddMatch(mLoss2)
	D.AddMatch(mk3(1000, "W", 1920, 1966, "Nagrand Arena", 480000, 50000))
	D.AddMatch(mk3(1300, "W", 1966, 1986, "Nagrand Arena", 490000, 45000))
	-- Blitz match for Blitz Maps & Blitz Hall of Fame
	D.AddMatch({
		t = baseT + 1600, char = "Stinkie-Area52", bracket = "blitz", map = "Eye of the Storm", season = 1,
		result = "W", dur = 500, queue = 120, me = 1, team = 0, spec = 265, hero = 58,
		rating = 1800, ratingAfter = 1840, mmr = 1850, enemyMMR = 1830,
		players = {
			{ name = "Stinkie-Area52", class = 9, spec = 265, team = 0, dmg = 1200000, heal = 120000, kb = 7, hk = 24, deaths = 5, role = 8, int = 6, disp = 2, dtak = 640000 },
		},
	})

	-- Solo Shuffle match with 6 rounds for lobby scores + head-to-head
	local shufPlayers = {
		{ name = "Stinkie-Area52", class = 9, spec = 265, team = 0, dmg = 900000, heal = 100000, kb = 4, deaths = 1, rating = 2000, rchg = 25, mmr = 2050, role = 8 },
		{ name = "MateA-Area52", class = 1, spec = 71, team = 0, dmg = 850000, heal = 50000, kb = 2, deaths = 1, role = 8 },
		{ name = "HealA-Area52", class = 5, spec = 256, team = 0, dmg = 100000, heal = 1400000, kb = 0, deaths = 0, role = 4 },
		{ name = "FoeA-Tichondrius", class = 8, spec = 63, team = 1, dmg = 820000, heal = 40000, kb = 1, deaths = 2, role = 8 },
		{ name = "FoeB-Tichondrius", class = 4, spec = 261, team = 1, dmg = 780000, heal = 30000, kb = 1, deaths = 1, role = 8 },
		{ name = "HealB-Tichondrius", class = 11, spec = 105, team = 1, dmg = 80000, heal = 1350000, kb = 0, deaths = 1, role = 4 },
	}
	D.AddMatch({
		t = baseT + 2000, char = "Stinkie-Area52", bracket = "shuffle", map = "Ruins of Lordaeron", season = 1,
		result = "W", rounds = 4, dur = 420, queue = 300, me = 1, team = 0, spec = 265, hero = 58,
		rating = 2000, ratingAfter = 2025, mmr = 2050, enemyMMR = 2040,
		players = shufPlayers, srounds = "1.70.2:3.4/1.80.2:6.5/0.65.4:3.1/1.75.4:6.2/0.90.5:3.5/1.85.5:6.2",
	})
	D.BuildSummaries()

	-- 1. Player Head-to-Head + Rivals & Duos
	local h2hBud = D.PlayerHeadToHead(D.summaries, "BestBud-Area52")
	check("PlayerHeadToHead computes with/against records and shared match count",
		h2hBud and h2hBud.withW == 4 and h2hBud.withL == 0 and h2hBud.againstG == 0 and h2hBud.matches == 4)
	local h2hMate = D.PlayerHeadToHead(D.summaries, "MateA-Area52")
	check("PlayerHeadToHead tracks Solo Shuffle per-round with and against pairings",
		h2hMate and h2hMate.withW == 2 and h2hMate.withL == 0 and h2hMate.againstW == 2 and h2hMate.againstL == 2)
	local rd = D.RivalsAndDuos(D.summaries, 3)
	check("RivalsAndDuos finds Best Duo and Nemesis (min 3 games)",
		rd.bestDuo and rd.bestDuo.key == "BestBud-Area52" and rd.nemesis ~= nil)

	-- 2. Personal Records / Hall of Fame (Peak Rating, Peak MMR, Top HPS, spec, season, loss streak, assists, deaths, dmg taken; no Biggest Gain)
	local recs = D.PersonalRecords(D.summaries, function() return "Affliction" end)
	local recById = {}
	for _, r in ipairs(recs) do recById[r.id] = r end
	check("PersonalRecords includes Peak MMR, Top HPS, spec, season, loss streak, assists, deaths, dmg taken and omits Biggest Gain",
		recById.gain == nil
		and recById.peak and recById.peak.value == "2025" and recById.peak.tier == "gold" and recById.peak.sub:find("Affliction", 1, true) ~= nil
		and recById.peakMMR and recById.peakMMR.value == "2050" and recById.peakMMR.tier == "gold" and recById.peakMMR.sub:find("Shuffle", 1, true) ~= nil
		and recById.hps and recById.hps.summary ~= nil
		and recById.streak and recById.streak.value == "4W" and recById.streak.sub:find("Affliction", 1, true) ~= nil and recById.streak.sub:find("Season 1", 1, true) ~= nil
		and recById.lossStreak and recById.lossStreak.value == "2L" and recById.lossStreak.sub:find("Affliction", 1, true) ~= nil
		and recById.dtak and recById.dtak.value == "640k"
		and recById.hk and recById.hk.value == "24"
		and recById.deaths and recById.deaths.value == "5")

	-- 2b. Shuffle-only Hall of Fame labels streaks as Lobbies, Fastest Win sits right next to Longest Match,
	-- and won Solo Shuffle rounds with secret enemy names still count as Enemy first deaths
	local shufSecret = {
		t = baseT + 2500, char = "Stinkie-Area52", bracket = "shuffle", map = "Nagrand Arena", season = 1,
		result = "W", rounds = 4, dur = 400, me = 1, team = 0, spec = 265,
		rating = 2025, ratingAfter = 2045, mmr = 2060,
		players = shufPlayers,
		-- Wins have fd=0 (enemy name was secret in Midnight), losses have fd=1 (me) and fd=5 (ally)
		srounds = "1.70.2:3.0/1.80.2:6.0/0.65.4:3.1/1.75.4:6.0/0.90.5:3.5/1.85.5:6.0",
	}
	local secSum = D.Summarize(shufSecret, 99)
	check("Won Solo Shuffle rounds with secret enemy firstDeath still count as Enemy first deaths",
		secSum.fdEnemy == 4 and secSum.fdMe == 1 and secSum.fdAlly == 1 and secSum.fdTotal == 6)
	local shufRecs = D.PersonalRecords({ secSum, D.summaries[1] }, function() return "Affliction" end)
	local shufById, fastIdx, longIdx = {}, nil, nil
	for idx, r in ipairs(shufRecs) do
		shufById[r.id] = r
		if r.id == "fast" then fastIdx = idx end
		if r.id == "long" then longIdx = idx end
	end
	check("Shuffle Hall of Fame labels streaks as Lobbies and places Fastest Win next to Longest Match",
		shufById.streak and shufById.streak.label:find("Lobbies", 1, true) ~= nil
		and shufById.streak.value == "2 Lobbies"
		and fastIdx ~= nil and longIdx == fastIdx + 1)

	-- 3. Solo Shuffle lobby summary scores
	local shufDecoded = D.Get(D.summaries[1].i)
	local lobby = D.ShuffleLobby(shufDecoded)
	check("D.ShuffleLobby computes each player's round W-L and with/against splits",
		lobby and lobby[1].w == 4 and lobby[1].l == 2
		and lobby[2].withW == 2 and lobby[2].withL == 0 and lobby[2].vsW == 2 and lobby[2].vsL == 2)

	-- 4. Recap feature removed
	check("Recap feature is removed from Data and UI", D.RecapText == nil and H.ShowRecapPopup == nil)

	-- 5. UI: Match Detail lobby badges, clickable player card, Charts Records view, and OpenMatch (chat View link)
	local win = _G.StinkieUI_MatchHistory
	if not win then H.Toggle(); win = _G.StinkieUI_MatchHistory end
	R.OpenMatch(baseT + 2000)
	local det = win.detail
	check("R.OpenMatch jumps straight to the match scoreboard (used by chat [View] link)",
		det:IsShown() and det.summary and det.summary.t == baseT + 2000)
	local foundLobbyBadge = false
	for i = 1, 6 do
		local txt = det.rows[i].cells[1]:GetText() or ""
		if txt:find("(4-2)", 1, true) then foundLobbyBadge = true break end
	end
	check("Solo Shuffle Match Detail shows per-player lobby W-L badge", foundLobbyBadge)
	-- Click a non-me player row to open the Player History card
	local clickedRow
	for i = 1, 6 do
		if det.rows[i].playerName and not det.rows[i].isMe then clickedRow = det.rows[i] break end
	end
	clickedRow:GetScript("OnClick")(clickedRow)
	check("Clicking a player row in Match Detail opens the head-to-head Player History card",
		det.playerCard and det.playerCard:IsShown() and det.playerCard.playerName == clickedRow.playerName)
	det.playerCard.viewBtn:GetScript("OnClick")(det.playerCard.viewBtn)
	check("Clicking 'View shared matches' filters Matches to that player",
		win.matches:IsShown() and win.activeBar.chips[1]:IsShown())
	win.clearFilters:GetScript("OnClick")(win.clearFilters)

	-- Charts -> full-width Hall of Fame (quick Blitz/Shuffle/Arena switcher, no Duo/Nemesis banner) + expandable Day & Time + Blitz Maps
	win.tabCharts:GetScript("OnClick")(win.tabCharts)
	win.charts.dist.btnRecords:GetScript("OnClick")(win.charts.dist.btnRecords)
	check("Charts Hall of Fame shows 12-card grid without Duo/Nemesis highlight and quick Blitz/Shuffle/Arena switcher",
		win.charts.dist.records:IsShown() and win.charts.dist.records.duoBtn == nil
		and win.charts.dist.btnShuffle.text:GetText() == "Shuffle Stats"
		and win.charts.dist.records.cards[1]:IsShown() and win.charts.dist.records.bracketBtns.blitzAll ~= nil
		and win.charts.dist.records.cards[1].sub:GetText():find("Shuffle", 1, true) ~= nil)
	win.charts.dist.records.bracketBtns.blitzAll:GetScript("OnClick")(win.charts.dist.records.bracketBtns.blitzAll)
	check("Clicking Blitz pill inside Hall of Fame shows Blitz-only records (Peak 1840, capitalized Blitz)",
		win.charts.dist.records.cards[1].val:GetText() == "1840"
		and win.charts.dist.records.cards[1].sub:GetText():find("Blitz", 1, true) ~= nil)
	win.charts.dist.records.bracketBtns.all:GetScript("OnClick")(win.charts.dist.records.bracketBtns.all)
	win.charts.dist.records.cards[1]:GetScript("OnClick")(win.charts.dist.records.cards[1])
	check("Clicking a Hall of Fame record card opens that exact match's scoreboard",
		det:IsShown() and det.summary == recById.peak.summary)
	det:Hide()
	win.charts.dist.btnHeat:GetScript("OnClick")(win.charts.dist.btnHeat)
	check("Day & Time button expands heatmap as its own full-width view",
		win.charts.dist.heat:IsShown() and not win.charts.dist.records:IsShown())
	win.charts.dist.btnMaps:GetScript("OnClick")(win.charts.dist.btnMaps)
	check("Blitz Maps button shows Blitz Maps view with Eye of the Storm",
		win.charts.dist.btnMaps.text:GetText() == "Blitz Maps" and win.charts.dist.maps:IsShown()
		and win.charts.dist.maps.rows[1]:IsShown() and win.charts.dist.maps.rows[1].mapName == "Eye of the Storm")

	-- Post-match chat announcement includes clickable [View] addon hyperlink
	local beforePrints = #MOCK.prints
	local oldAnn = ns.db.matchHistory.announce
	ns.db.matchHistory.announce = true
	R.Save(mk3(3000, "W", 2025, 2040, "Nagrand Arena", 400000, 30000))
	ns.db.matchHistory.announce = oldAnn
	local lastPrint = MOCK.prints[#MOCK.prints] or ""
	check("Post-match chat announcement includes clickable [View] hyperlink",
		#MOCK.prints > beforePrints and lastPrint:find("|Haddon:StinkieUIMH:" .. (baseT + 3000) .. "|h", 1, true) ~= nil)

	D.SetArchive(oldArch)
	flushErrors("Match History pre-1.0 features")
end

-- Whole-UI ease-of-use: Preview bar, alignment grid, Center/Reset mover, right-click jump,
-- Reset page, Edit Mode button, and Healer Starter
do
	-- 1. Preview floating bar + Revert button + alignment grid + CenterMover + ResetMover + right-click options jump
	local pMover = ns.movers.player
	local origPt = { pMover.getPoint()[1], pMover.getPoint()[2], pMover.getPoint()[3] }
	ns:SetPreviewMode(true)
	check("Preview mode shows floating control bar with Revert button",
		ns.moverBar and ns.moverBar:IsShown() and ns.moverBar.revertBtn and ns.moverBar.revertBtn:IsShown())
	ns:SetMoverPoint("player", { "CENTER", 123, -77 })
	ns.moverBar.revertBtn:GetScript("OnClick")(ns.moverBar.revertBtn)
	check("Clicking Revert restores every moved frame and exits Preview mode",
		not ns.previewMode and not ns.unlocked and not ns.moverBar:IsShown()
		and pMover.getPoint()[1] == origPt[1] and pMover.getPoint()[2] == origPt[2] and pMover.getPoint()[3] == origPt[3])

	ns:SetPreviewMode(true)
	ns.moverBar.gridBtn:GetScript("OnClick")(ns.moverBar.gridBtn)
	check("Grid button toggles fullscreen alignment grid and crosshair", ns.alignGrid and ns.alignGrid:IsShown())
	ns:SelectMover(pMover)
	ns:CenterMover("player", "X")
	check("CenterMover centers selected mover horizontally at X=0", pMover.getPoint()[2] == 0)
	ns:ResetMover("player")
	check("ResetMover restores mover to default coordinates",
		pMover.getPoint()[1] == ns.defaults.units.player.point[1] and pMover.getPoint()[2] == ns.defaults.units.player.point[2])
	ns:SetMoverPoint("player", origPt)
	-- Right-clicking an unlocked mover jumps straight to its Options page
	pMover.overlay:GetScript("OnMouseUp")(pMover.overlay, "RightButton")
	check("Right-clicking unlocked player box opens Options directly on Unit Frames > Player",
		ns.Options.window and ns.Options.window:IsShown() and ns.Options.resetPageButton and ns.Options.resetPageButton:IsShown())
	ns:SetLocked(true)
	check("Locking frames hides floating control bar and alignment grid",
		not ns.moverBar:IsShown() and not ns.alignGrid:IsShown())

	-- 2. Reset page (ns.ResetSection) resets only the targeted section
	local oldW, oldArenaW = ns.db.party.width, ns.db.arena.width
	ns.db.party.width = 299
	ns.db.arena.width = 277
	ns.ResetSection({ "party" })
	check("ns.ResetSection resets only the target section back to defaults",
		ns.db.party.width == ns.defaults.party.width and ns.db.arena.width == 277)
	ns.db.party.width, ns.db.arena.width = oldW, oldArenaW

	-- 3. Open Edit Mode button on Action Bars page is a taint-free secure macro button
	ns.OpenOptionsPage("Interface > Action Bars")
	local foundEditBtn = false
	for _, f in ipairs(MOCK.frames) do
		if f.GetAttribute and f:GetAttribute("type") == "macro" and f:GetAttribute("macrotext") == "/editmode" then
			foundEditBtn = true break
		end
	end
	check("Open Edit Mode button uses secure /editmode macro (zero taint)", foundEditBtn)

	-- 4. Healer Starter setup applies healer-friendly settings cleanly
	local oldRaidOn, oldPartyDC, oldBGDC = ns.db.raid.enabled, ns.db.party.dispelColor, ns.db.bgAllies.dispelColor
	ns.db.raid.enabled, ns.db.party.dispelColor, ns.db.bgAllies.dispelColor = false, false, false
	ns.ApplyHealerStarter()
	check("Healer Starter enables Raid frames, dispel colors/borders and larger dispellable debuffs",
		ns.db.raid.enabled == true and ns.db.party.dispelColor == true and ns.db.party.dispelBorder == true
		and ns.db.raid.dispelColor == true and ns.db.bgAllies.dispelColor == true and ns.db.party.dispelSize == 24)
	ns.db.raid.enabled, ns.db.party.dispelColor, ns.db.bgAllies.dispelColor = oldRaidOn, oldPartyDC, oldBGDC
	ns:Refresh()
	flushErrors("Whole-UI ease-of-use features")
end

-- Mythic+ & Raid History: codec, recorders, analytics, Hall of Fame, and UI mode switching
do
	local H = StinkieUI_History
	local D = H.Data
	local R = ns.MatchRecorder
	local C = R.Codec
	local oldArch = D.Archive()
	D.SetArchive({ v = 1, dict = {}, records = {}, statNames = {} })

	-- 1. Codec round-trip preserves new trailing M+ & Raid fields without breaking PvP
	local mpRec = {
		t = 1790000100, char = "Stinkie-Area52", bracket = "mplus", map = "Ara-Kara, City of Echoes", mapID = 503,
		dur = 1480, result = "W", rating = 2780, ratingAfter = 2825, me = 1, spec = 265, hero = 58, season = 15,
		keyLevel = 12, upgrade = 2, par = 1800, pveDeaths = 3, affixes = "10+152+147",
		players = {
			{ name = "Stinkie-Area52", team = 0, class = 9, spec = 265, dmg = 9200000, heal = 420000, deaths = 0, int = 14, disp = 3, dtak = 1100000 },
			{ name = "Tankpal-Area52", team = 0, class = 2, spec = 66, dmg = 4100000, heal = 2600000, deaths = 1, int = 22, disp = 5, dtak = 4800000 },
			{ name = "Healpriest-Area52", team = 0, class = 5, spec = 256, dmg = 1400000, heal = 8800000, deaths = 1, int = 0, disp = 19, dtak = 900000 },
			{ name = "Firemage-Area52", team = 0, class = 8, spec = 63, dmg = 8900000, heal = 180000, deaths = 1, int = 11, disp = 2, dtak = 950000 },
			{ name = "Subrogue-Area52", team = 0, class = 4, spec = 261, dmg = 8600000, heal = 210000, deaths = 0, int = 16, disp = 0, dtak = 850000 },
		},
	}
	local mpLine = C.Encode(mpRec)
	local mpDec = C.Decode(mpLine)
	check("M+ codec round-trips keyLevel, upgrade, par, pveDeaths, affixes and players",
		mpDec and mpDec.bracket == "mplus" and mpDec.keyLevel == 12 and mpDec.upgrade == 2
		and mpDec.par == 1800 and mpDec.pveDeaths == 3 and mpDec.affixes == "10+152+147"
		and #mpDec.players == 5 and mpDec.players[1].int == 14 and mpDec.players[3].disp == 19)

	local raidRec = {
		t = 1790005000, char = "Stinkie-Area52", bracket = "raid-heroic", map = "Liberation of Undermine", mapID = 2769,
		dur = 342, result = "W", me = 1, spec = 265, hero = 58, season = 15, boss = "Chrome King Gallywix", pveDeaths = 2,
		players = {
			{ name = "Stinkie-Area52", team = 0, class = 9, spec = 265, dmg = 6400000, heal = 210000, deaths = 0, int = 4, disp = 1, dtak = 680000 },
			{ name = "Tankpal-Area52", team = 0, class = 2, spec = 66, dmg = 2800000, heal = 1700000, deaths = 0, int = 9, disp = 2, dtak = 3200000 },
			{ name = "Healpriest-Area52", team = 0, class = 5, spec = 256, dmg = 950000, heal = 7200000, deaths = 1, int = 0, disp = 12, dtak = 540000 },
			{ name = "Firemage-Area52", team = 0, class = 8, spec = 63, dmg = 6100000, heal = 110000, deaths = 1, int = 3, disp = 0, dtak = 610000 },
		},
	}
	local raidDec = C.Decode(C.Encode(raidRec))
	check("Raid codec round-trips difficulty bracket, boss name, pveDeaths and roster",
		raidDec and raidDec.bracket == "raid-heroic" and raidDec.boss == "Chrome King Gallywix"
		and raidDec.pveDeaths == 2 and #raidDec.players == 4)

	-- 2. RememberMMR ignores PvE records so QueueInfo MMR is never polluted
	local mmrStore = ns.db.queueInfo.mmrByKey or {}
	local beforeMPlus = mmrStore["Stinkie-Area52:mplus:265"]
	R.RememberMMR(mpRec)
	check("RememberMMR skips Mythic+ and Raid brackets",
		(ns.db.queueInfo.mmrByKey or {})["Stinkie-Area52:mplus:265"] == beforeMPlus)

	-- 3. Populate archive with PvP, M+ and Raid entries and verify analytics + mode isolation
	D.AddMatch({
		t = 1790000000, char = "Stinkie-Area52", bracket = "2v2", map = "Nagrand Arena",
		dur = 180, result = "W", rating = 1900, ratingAfter = 1915, mmr = 1920, me = 1, spec = 265, hero = 58, season = 15,
		players = {
			{ name = "Stinkie-Area52", team = 0, class = 9, spec = 265, dmg = 500000, heal = 40000, kb = 1, deaths = 0 },
			{ name = "Enemy-Area52", team = 1, class = 1, spec = 71, dmg = 420000, heal = 20000, kb = 0, deaths = 1 },
		},
	})
	D.AddMatch(mpRec)
	D.AddMatch({
		t = 1790002200, char = "Stinkie-Area52", bracket = "mplus", map = "The Stonevault", mapID = 501,
		dur = 2110, result = "L", rating = 2825, ratingAfter = 2825, me = 1, spec = 265, hero = 58, season = 15,
		keyLevel = 13, upgrade = 0, par = 1980, pveDeaths = 11,
		players = mpRec.players,
	})
	D.AddMatch({
		t = 1790003800, char = "Stinkie-Area52", bracket = "mplus", map = "Ara-Kara, City of Echoes", mapID = 503,
		dur = 1410, result = "W", rating = 2825, ratingAfter = 2870, me = 1, spec = 265, hero = 58, season = 15,
		keyLevel = 13, upgrade = 1, par = 1800, pveDeaths = 0,
		players = mpRec.players,
	})
	D.AddMatch({
		t = 1790004200, char = "Stinkie-Area52", bracket = "raid-heroic", map = "Liberation of Undermine", mapID = 2769,
		dur = 220, result = "L", me = 1, spec = 265, hero = 58, season = 15, boss = "Chrome King Gallywix", pveDeaths = 14,
		players = raidRec.players,
	})
	D.AddMatch(raidRec)
	D.AddMatch({
		t = 1790006000, char = "Stinkie-Area52", bracket = "raid-mythic", map = "Liberation of Undermine", mapID = 2769,
		dur = 415, result = "W", me = 1, spec = 265, hero = 58, season = 15, boss = "Vexie and the Geargrinders", pveDeaths = 3,
		players = raidRec.players,
	})
	D.BuildSummaries()

	local pvpOnly = D.Filter(D.summaries, { mode = "pvp" })
	local mpOnly = D.Filter(D.summaries, { mode = "mplus" })
	local raidOnly = D.Filter(D.summaries, { mode = "raid" })
	check("Mode filtering cleanly isolates PvP (1), Mythic+ (3) and Raid (3)",
		#pvpOnly == 1 and #mpOnly == 3 and #raidOnly == 3)
	check("M+ keyMin filter filters +13 and up", #D.Filter(D.summaries, { mode = "mplus", keyMin = 13 }) == 2)
	check("Raid boss filter isolates pulls on one boss",
		#D.Filter(D.summaries, { mode = "raid", boss = "Chrome King Gallywix" }) == 2)

	local kd = D.KeyLevelDist(mpOnly)
	check("KeyLevelDist computes timed rate, best key, deathless count and levels",
		kd.total == 3 and kd.timed == 2 and kd.depleted == 1 and kd.bestKey == 13 and kd.zeroDeath == 1 and #kd.levels == 2)

	local bp = D.BossProgress(raidOnly)
	check("BossProgress computes kills, wipes, fastest kill and best DPS per boss",
		#bp == 2 and bp[1].boss == "Chrome King Gallywix" and bp[1].pulls == 2 and bp[1].kills == 1
		and bp[1].wipes == 1 and bp[1].fastestKill == 342 and bp[1].bestDPS > 0)

	local mpRecs = D.PersonalRecords(mpOnly, nil, "mplus")
	local mpIds = {}
	for _, r in ipairs(mpRecs) do mpIds[r.id] = r end
	check("Mythic+ Hall of Fame includes Peak M+ Score, Highest Key Timed (+13), Deathless Key and Bloodiest Key",
		mpIds.peak and mpIds.peak.value == "2870"
		and mpIds.highKey and mpIds.highKey.value == "+13 (+1)"
		and mpIds.cleanKey and mpIds.cleanKey.label == "Deathless Key"
		and mpIds.bloodyKey and mpIds.bloodyKey.value == "11 Deaths")

	local raidRecs = D.PersonalRecords(raidOnly, nil, "raid")
	local raidIds = {}
	for _, r in ipairs(raidRecs) do raidIds[r.id] = r end
	check("Raid Hall of Fame includes Highest Kill (Mythic), Top Boss DPS and Fastest Boss Kill",
		raidIds.highDiff and raidIds.highDiff.value == "Mythic"
		and raidIds.dps and raidIds.fast and raidIds.fast.value == "5:42")

	check("MatchSummaryText formats M+ and Raid summaries cleanly",
		D.MatchSummaryText(mpRec):find("Mythic+ +12", 1, true) ~= nil
		and D.MatchSummaryText(raidRec):find("Heroic Chrome King Gallywix", 1, true) ~= nil)

	-- 4. UI mode switching across Runs/Bosses, Stats, Charts, Detail and OpenMatch
	H.Toggle("matches", "mplus")
	local win = _G.StinkieUI_MatchHistory
	check("Opening History in Mythic+ mode shows Runs tab, M+ Stats label, and +13 row",
		win and win:IsShown() and win.tabMatches.text:GetText() == "Runs"
		and win.tabStats.text:GetText() == "M+ Stats"
		and win.matches.rows[1]:IsShown() and win.matches.rows[1].cells[2]:GetText():find("+13", 1, true) ~= nil)
	win.matches.rows[1]:GetScript("OnClick")(win.matches.rows[1])
	check("M+ detail scoreboard shows Party Total and hides PvP talents",
		win.detail:IsShown() and win.detail.teamTotals[1]:IsShown()
		and win.detail.line2:GetText():find("PvP talents", 1, true) == nil)
	win.tabStats:GetScript("OnClick")(win.tabStats)
	check("M+ Stats tab renders Timed % header and dungeon rows",
		win.stats:IsShown() and win.stats.headers[3].label == "Timed %" and win.stats.rows[1]:IsShown())
	win.tabCharts:GetScript("OnClick")(win.tabCharts)
	check("M+ Charts tab renders Hall of Fame, Key Levels and Dungeons views cleanly",
		win.charts:IsShown() and win.charts.dist.records:IsShown() and win.charts.dist.records.cards[1]:IsShown())
	win.charts.dist.btnShuffle:GetScript("OnClick")(win.charts.dist.btnShuffle)
	check("M+ Key Levels button shows stacked key-level histogram and 6 summary boxes",
		win.charts.dist.keys:IsShown() and win.charts.dist.keys.statBoxes[2].val:GetText() == "+13")
	win.charts.dist.btnMaps:GetScript("OnClick")(win.charts.dist.btnMaps)
	check("M+ Dungeon Matrix button shows 8-dungeon season matrix cards",
		win.charts.dist.matrix:IsShown() and win.charts.dist.matrix.cards[1]:IsShown())

	H.SetMode("raid")
	check("Switching to Raid mode updates tabs to Bosses / Raid Stats and Boss Progress chart",
		win.tabMatches.text:GetText() == "Bosses" and win.tabStats.text:GetText() == "Raid Stats"
		and win.charts.dist.btnMaps.text:GetText() == "Boss Progress" and not win.charts.dist.btnShuffle:IsShown())
	win.charts.dist.btnMaps:GetScript("OnClick")(win.charts.dist.btnMaps)
	check("Raid Boss Progress shows boss rows with kill/wipe breakdown",
		win.charts.dist.maps:IsShown() and win.charts.dist.maps.rows[1]:IsShown()
		and win.charts.dist.maps.rows[1].drillKey == "Chrome King Gallywix")
	win.tabStats:GetScript("OnClick")(win.tabStats)
	check("Raid Stats tab renders Kill % header and boss rows",
		win.stats:IsShown() and win.stats.headers[3].label == "Kill %" and win.stats.rows[1]:IsShown())

	-- OpenMatch auto-switches mode when clicking a [View] link for a Raid or M+ timestamp
	H.SetMode("pvp")
	H.OpenMatch(1790005000)
	check("OpenMatch auto-switches to Raid mode and opens the boss pull scoreboard",
		win.detail:IsShown() and win.tabMatches.text:GetText() == "Bosses"
		and win.detail.title:GetText():find("Chrome King Gallywix", 1, true) ~= nil)
	win.detail:Hide()
	H.SetMode("pvp")

	-- 5. Live recorder helpers (RecordMPlus / RecordRaid) save properly with mocked Blizzard APIs
	local oldSaved = #D.Archive().records
	local oldAnn = ns.db.matchHistory.announce
	local oldInst = _G.GetInstanceInfo
	ns.db.matchHistory.announce = true
	_G.GetInstanceInfo = function() return "Liberation of Undermine", "raid", 15, "Heroic", 20, 0, false, 2769 end
	R.RecordRaid(2920, "One-Armed Bandit", 15, 20, 1)
	check("RecordRaid saves a Heroic kill and prints clickable [View] line",
		#D.Archive().records == oldSaved + 1
		and (MOCK.prints[#MOCK.prints] or ""):find("Raid saved: Heroic One-Armed Bandit", 1, true) ~= nil
		and (MOCK.prints[#MOCK.prints] or ""):find("|Haddon:StinkieUIMH:", 1, true) ~= nil)
	ns.db.matchHistory.raidWipes = false
	R.RecordRaid(2920, "One-Armed Bandit", 15, 20, 0)
	check("RecordRaid skips wipes when raidWipes option is off", #D.Archive().records == oldSaved + 1)
	ns.db.matchHistory.raidWipes = true

	_G.GetInstanceInfo = function() return "The Stonevault", "party", 8, "Mythic Keystone", 5, 0, false, 2652 end
	R.RecordMPlus({ mapChallengeModeID = 501, level = 11, time = 1520000, onTime = true, keystoneUpgradeLevels = 2, newOverallDungeonScore = 2910 })
	check("RecordMPlus saves a timed keystone and prints clickable [View] line",
		#D.Archive().records == oldSaved + 2
		and (MOCK.prints[#MOCK.prints] or ""):find("M+ saved: +11", 1, true) ~= nil
		and (MOCK.prints[#MOCK.prints] or ""):find("|Haddon:StinkieUIMH:", 1, true) ~= nil)
	_G.GetInstanceInfo = oldInst
	ns.db.matchHistory.announce = oldAnn

	-- 6. History polish: /sh command, boxed mode selector, lastMode persistence, compact count, Reset button in page panel, M+ combat log on dungeon entry
	check("/sh and /mh both open History", _G.SLASH_STINKIEMH1 == "/sh" and _G.SLASH_STINKIEMH2 == "/mh")
	H.SetMode("mplus")
	check("History persists lastMode in archive window state and boxes mode buttons",
		D.Archive().window and D.Archive().window.lastMode == "mplus"
		and win.modeBox ~= nil and win.count:GetText() == "4 runs")
	H.SetMode("pvp")

	-- Reset this Page to Defaults lives at the bottom of the page panel (not nav) with confirm dialog
	ns.OpenOptionsPage("Unit Frames > Player")
	local rb = ns.Options.resetPageButton
	check("Reset this Page to Defaults button is inside the page panel with updated text",
		rb ~= nil and rb.text:GetText() == "Reset this Page to Defaults" and rb:GetParent() ~= ns.Options.window)
	ns.OpenOptionsPage("General")
	check("General page has no Reset this Page button", ns.Options.resetPageButton == nil)

	-- CombatLog starts logging for Mythic+ as soon as you enter a Mythic dungeon (difficulty 23)
	local oldInInst, oldInstInfo = _G.IsInInstance, _G.GetInstanceInfo
	_G.IsInInstance = function() return true, "party" end
	_G.GetInstanceInfo = function() return "The Stonevault", "party", 23, "Mythic", 5, 0, false, 2652 end
	check("CombatLog MatchType treats entering a Mythic dungeon (diff 23) as mplus",
		ns.CombatLog.MatchType() == "mplus")
	_G.IsInInstance, _G.GetInstanceInfo = oldInInst, oldInstInfo

	D.SetArchive(oldArch)
	flushErrors("Mythic+ & Raid History")
end

-- Tooltip Mythic+ score & season best dungeon runs (player units + Premade Groups)
do
	local T = ns.Tooltip
	local c = ns.db.tooltip
	local oldPI, oldCM, oldLFG = _G.C_PlayerInfo, _G.C_ChallengeMode, _G.C_LFGList
	local oldShift = _G.IsShiftKeyDown
	local mapNames = { [503] = "Ara-Kara, City of Echoes", [501] = "The Stonevault", [505] = "The Dawnbreaker" }
	_G.C_ChallengeMode = {
		GetMapTable = function() return { 503, 501, 505 } end,
		GetMapUIInfo = function(id) return mapNames[id], id, 1800 end,
		GetDungeonScoreRarityColor = function() return { r = 0.64, g = 0.21, b = 0.93 } end,
		GetKeystoneLevelRarityColor = function() return { r = 1, g = 0.5, b = 0 } end,
	}
	_G.C_PlayerInfo = {
		GetPlayerMythicPlusRatingSummary = function(unit)
			if unit == "target" then
				return {
					currentSeasonScore = 2845,
					runs = {
						{ challengeModeID = 501, bestRunLevel = 12, finishedSuccess = false, mapScore = 315 },
						{ challengeModeID = 503, bestRunLevel = 13, finishedSuccess = true, mapScore = 365 },
					},
				}
			end
			return { currentSeasonScore = 0, runs = {} }
		end,
	}
	local data = T.BuildPlayerMPlus("target")
	check("BuildPlayerMPlus returns score and all season dungeons sorted highest key first with unrun at bottom",
		data and data.score == 2845 and #data.runs == 3
		and data.runs[1].name == "Ara-Kara, City of Echoes" and data.runs[1].level == 13 and data.runs[1].timed == true
		and data.runs[2].name == "The Stonevault" and data.runs[2].level == 12 and data.runs[2].timed == false
		and data.runs[3].name == "The Dawnbreaker" and data.runs[3].level == 0)
	check("BuildPlayerMPlus skips players with 0 score and no runs", T.BuildPlayerMPlus("focus") == nil)

	local lines = {}
	local fakeTT = {
		AddLine = function(_, l) lines[#lines + 1] = { l } end,
		AddDoubleLine = function(_, l, r) lines[#lines + 1] = { l, r } end,
		Show = function() end,
	}
	T.AddPlayerMPlusLines(fakeTT, "target")
	check("AddPlayerMPlusLines outputs M+ Score plus all 3 current-season dungeon lines without per-run points",
		#lines == 4 and lines[1][1] == "Mythic+ Score" and lines[1][2] == "2845"
		and lines[2][1]:find("Ara-Kara", 1, true) ~= nil and lines[2][2]:find("+13", 1, true) ~= nil
		and lines[2][2]:find("365", 1, true) == nil
		and lines[3][2]:find("(dep)", 1, true) ~= nil and lines[4][2]:find("-", 1, true) ~= nil)

	-- Hold Shift option hides dungeon runs silently until Shift is held (no "Hold Shift..." hint line)
	c.mplusShift = true
	_G.IsShiftKeyDown = function() return false end
	lines = {}
	T.AddPlayerMPlusLines(fakeTT, "target")
	check("mplusShift hides dungeon list without adding a hint line until Shift is held",
		#lines == 1 and lines[1][1] == "Mythic+ Score")
	c.mplusShift = false

	-- Premade Groups: M+ listing tooltips skip duplicate bottom score; applicant tooltips show Best & Highest Key
	_G.C_LFGList = {
		GetActivityInfoTable = function(id)
			if id == 1284 then return { categoryID = 2 } end -- Dungeons
			if id == 6 then return { categoryID = 4 } end -- Arenas
			if id == 900 then return { categoryID = 3 } end -- Raids
			return { categoryID = 6 } -- Custom
		end,
		GetSearchResultInfo = function()
			return {
				activityIDs = { 1284 },
				leaderOverallDungeonScore = 2910,
				leaderDungeonScoreInfo = { mapName = "Ara-Kara, City of Echoes", bestRunLevel = 13, finishedSuccess = true, mapScore = 368 },
			}
		end,
		GetActiveEntryInfo = function() return { activityIDs = { 1284 } } end,
		GetApplicantDungeonScoreForListing = function()
			return { mapName = "The Stonevault", bestRunLevel = 12, finishedSuccess = true, mapScore = 345 }
		end,
		GetApplicantBestDungeonScore = function()
			return { mapName = "Ara-Kara, City of Echoes", bestRunLevel = 14, finishedSuccess = true, mapScore = 382 }
		end,
	}
	lines = {}
	T.AddLFGSearchLines(fakeTT, 42)
	check("AddLFGSearchLines does not duplicate Blizzard's M+ rating at the bottom of Dungeon listing tooltips",
		#lines == 0)

	lines = {}
	T.AddLFGApplicantLines(fakeTT, 7, 1)
	check("AddLFGApplicantLines appends Best (this dungeon) and Highest Key (season)",
		#lines == 4 and lines[3][1]:find("The Stonevault", 1, true) ~= nil and lines[3][2]:find("+12", 1, true) ~= nil
		and lines[4][1]:find("Highest Key", 1, true) ~= nil and lines[4][2]:find("+14", 1, true) ~= nil)

	c.mplusLFG = false
	lines = {}
	T.AddLFGSearchLines(fakeTT, 42)
	T.AddLFGApplicantLines(fakeTT, 7, 1)
	check("mplusLFG=false suppresses Premade Groups M+ lines", #lines == 0)
	c.mplusLFG = true

	-- PvP ratings on player tooltips (self + inspected other players) and Premade Groups
	local oldPR, oldIA, oldPD, oldCanI, oldNotI, oldUIU, oldUG = _G.GetPersonalRatedInfo, _G.GetInspectArenaData, _G.C_PaperDollInfo, _G.CanInspect, _G.NotifyInspect, _G.UnitIsUnit, _G.UnitGUID
	_G.GetPersonalRatedInfo = function(idx)
		if idx == 9 then return 2180, 2210, 2180, 30, 21 end -- BG Blitz
		if idx == 7 then return 2415, 2415, 2415, 96, 58 end -- Solo Shuffle
		if idx == 2 then return 1920, 1950, 1920, 40, 24 end -- 3v3
		return 0, 0, 0, 0, 0
	end
	_G.UnitIsUnit = function(u, b) return u == "player" and b == "player" end
	_G.IsShiftKeyDown = function() return false end
	lines = {}
	T.AddPlayerPvPLines(fakeTT, "player")
	check("AddPlayerPvPLines shows own rated brackets sorted highest first and hides W-L until Shift by default",
		#lines == 4 and lines[1][1] == "PvP Ratings"
		and lines[2][1]:find("Solo Shuffle", 1, true) ~= nil and lines[2][2]:find("2415", 1, true) ~= nil
		and lines[3][1]:find("BG Blitz", 1, true) ~= nil and lines[3][2]:find("21-9", 1, true) == nil
		and lines[4][1]:find("3v3", 1, true) ~= nil)
	_G.IsShiftKeyDown = function() return true end
	lines = {}
	T.AddPlayerPvPLines(fakeTT, "player")
	check("Holding Shift reveals PvP win-loss record on player tooltip",
		#lines == 4 and lines[3][2]:find("21-9", 1, true) ~= nil)
	_G.IsShiftKeyDown = function() return false end

	-- Other player inspect + cache (never interferes while InspectFrame is open)
	T.ClearPvPCache()
	local inspectedUnit
	local oldInspectShown = _G.InspectFrame and _G.InspectFrame:IsShown()
	_G.UnitGUID = function(u) return u == "target" and "Player-1234-ABCD" or "Player-0000-SELF" end
	_G.CanInspect = function() return true end
	_G.NotifyInspect = function(u) inspectedUnit = u end
	_G.C_PaperDollInfo = {
		GetInspectRatedSoloShuffleData = function() return { rating = 2310, roundsWon = 44, roundsPlayed = 72 } end,
		GetInspectRatedBGBlitzData = function() return { rating = 2140, gamesWon = 18, gamesPlayed = 26 } end,
		GetInspectRatedBGData = function() return { rating = 0, won = 0, played = 0 } end,
	}
	_G.GetInspectArenaData = function(idx) if idx == 2 then return 2010, 50, 31 end return 0, 0, 0 end
	if _G.InspectFrame then _G.InspectFrame:Show() end
	T.AddPlayerPvPLines(fakeTT, "target")
	check("Skips NotifyInspect while InspectFrame is open", inspectedUnit == nil)
	if _G.InspectFrame then _G.InspectFrame:Hide() end
	lines = {}
	T.AddPlayerPvPLines(fakeTT, "target")
	check("Hovering uncached other player triggers NotifyInspect once", inspectedUnit == "target")
	T.OnInspectPvP(nil, true)
	lines = {}
	T.AddPlayerPvPLines(fakeTT, "target")
	check("Cached inspect PvP ratings render immediately on next hover sorted highest first",
		#lines == 4 and lines[2][1]:find("Solo Shuffle", 1, true) ~= nil and lines[2][2]:find("2310", 1, true) ~= nil
		and lines[3][1]:find("BG Blitz", 1, true) ~= nil and lines[4][1]:find("3v3", 1, true) ~= nil)
	if _G.InspectFrame and oldInspectShown then _G.InspectFrame:Show() end

	-- Premade Groups PvP listings & applicants
	_G.C_LFGList.GetSearchResultInfo = function()
		return { activityIDs = { 6 }, leaderPvpRatingInfo = { rating = 2420, activityName = "3v3 Arena" } }
	end
	_G.C_LFGList.GetApplicantPvpRatingInfoForListing = function()
		return { rating = 2150, activityName = "3v3 Arena" }
	end
	c.mplusLFG = false
	lines = {}
	T.AddLFGSearchLines(fakeTT, 99)
	check("AddLFGSearchLines appends Leader PvP Rating and rank title in Premade Groups",
		#lines == 3 and lines[2][1] == "PvP (Current Season)"
		and lines[3][1]:find("3v3 Arena", 1, true) ~= nil and lines[3][2]:find("2420 (Elite)", 1, true) ~= nil)
	lines = {}
	T.AddLFGApplicantLines(fakeTT, 7, 1)
	check("AddLFGApplicantLines appends Applicant PvP Rating and rank title in Premade Groups",
		#lines == 3 and lines[3][2]:find("2150 (Duelist)", 1, true) ~= nil)
	c.pvpLFG = false
	lines = {}
	T.AddLFGSearchLines(fakeTT, 99)
	T.AddLFGApplicantLines(fakeTT, 7, 1)
	check("pvpLFG=false suppresses Premade Groups PvP lines", #lines == 0)
	c.mplusLFG, c.pvpLFG = true, true
	T.ClearPvPCache()

	_G.GetPersonalRatedInfo, _G.GetInspectArenaData, _G.C_PaperDollInfo, _G.CanInspect, _G.NotifyInspect, _G.UnitIsUnit, _G.UnitGUID = oldPR, oldIA, oldPD, oldCanI, oldNotI, oldUIU, oldUG
	_G.C_PlayerInfo, _G.C_ChallengeMode, _G.C_LFGList, _G.IsShiftKeyDown = oldPI, oldCM, oldLFG, oldShift
	flushErrors("Tooltip Mythic+ & PvP score & Premade Groups")
end

-- Premade Groups inline badge, Auto-insert keystone, !keys responder, Dispel preview, History role filter
do
	-- 1. Premade Groups inline rating badge: Dungeons = M+ score, Arenas = listed bracket rating (via leaderPvpRatingInfo or GetSearchResultLeaderInfo), Raids/Custom = hidden
	local T = ns.Tooltip
	local oldLFG = _G.C_LFGList
	_G.C_LFGList = {
		GetActivityInfoTable = function(id)
			if id == 101 then return { categoryID = 2 } end -- Dungeons
			if id == 201 then return { categoryID = 4, isArenaActivity = true } end -- Arenas
			if id == 202 then return { categoryID = 4, isArenaActivity = true } end -- Arenas (via LeaderInfo)
			if id == 301 then return { categoryID = 3 } end -- Raids
			return { categoryID = 6 } -- Custom
		end,
		GetSearchResultInfo = function(id)
			if id == 1 then return { activityIDs = { 101 }, leaderOverallDungeonScore = 3050, leaderPvpRatingInfo = { rating = 2100 } } end
			if id == 2 then return { activityIDs = { 201 }, leaderOverallDungeonScore = 2500, leaderPvpRatingInfo = { rating = 2425 } } end
			if id == 5 then return { activityIDs = { 202 } } end
			if id == 3 then return { activityIDs = { 301 }, leaderOverallDungeonScore = 3100 } end
			if id == 4 then return { activityIDs = { 401 }, leaderOverallDungeonScore = 2900 } end
			return {}
		end,
		GetSearchResultLeaderInfo = function(id)
			if id == 5 then return { pvpRating = 2280 } end
			if id == 3 then return { specName = "Affliction", className = "Warlock", classFilename = "WARLOCK" } end
			return nil
		end,
		GetSearchResultEncounterInfo = function(id)
			if id == 3 then return { "Vexie", "Cauldron of Carnage" } end
			return nil
		end,
	}
	local entry = CreateFrame("Button", nil, UIParent)
	entry.resultID = 1
	T.UpdateLFGSearchEntry(entry)
	local b = T.lfgBadges[entry]
	check("Premade Group inline badge renders M+ score on Dungeons tab in weak-keyed table",
		b ~= nil and b:IsShown() and b:GetText() == "3050" and entry.SUIBadge == nil)
	entry.resultID = 2
	T.UpdateLFGSearchEntry(entry)
	check("Premade Group inline badge shows Arena bracket rating (not M+ score) on Arenas tab",
		b:IsShown() and b:GetText() == "2425")
	entry.resultID = 5
	T.UpdateLFGSearchEntry(entry)
	check("Premade Group inline badge falls back to GetSearchResultLeaderInfo PvP rating on Arenas tab",
		b:IsShown() and b:GetText() == "2280")
	entry.resultID = 3
	T.UpdateLFGSearchEntry(entry)
	check("Premade Group inline badge stays hidden on Raids tab", not b:IsShown())
	entry.resultID = 4
	T.UpdateLFGSearchEntry(entry)
	check("Premade Group inline badge stays hidden on Custom/Questing tabs", not b:IsShown())

	-- Premade Groups > Raids tooltip stays untouched (no redundant leader info)
	local rlines = {}
	local fakeRaidTT = {
		AddLine = function(_, l) rlines[#rlines + 1] = { l } end,
		AddDoubleLine = function(_, l, r) rlines[#rlines + 1] = { l, r } end,
		Show = function() end,
	}
	T.AddLFGSearchLines(fakeRaidTT, 3)
	check("Premade Groups Raids tooltip adds no extra lines", #rlines == 0)

	entry.resultID = 1
	ns.db.tooltip.lfgBadges = false
	T.UpdateLFGSearchEntry(entry)
	check("lfgBadges=false hides Premade Group inline badge", not b:IsShown())
	ns.db.tooltip.lfgBadges = true
	_G.C_LFGList = oldLFG

	-- 1b. Seasonal PvP Title Progress on ConquestFrame (compact x/100, x/25, x/50 without title text)
	local AA = ns.ArenaAssist
	AA.ClearConquestCache()
	local oldCatList, oldCatInfo, oldCatNum, oldAchInfo, oldNumCrit, oldCritInfo =
		_G.GetCategoryList, _G.GetCategoryInfo, _G.GetCategoryNumAchievements, _G.GetAchievementInfo, _G.GetAchievementNumCriteria, _G.GetAchievementCriteriaInfo
	local oldCF, oldTitle, oldPvP = _G.ConquestFrame, _G.PVEFrameTitleText, _G.C_PvP
	_G.PVEFrameTitleText = { GetText = function() return "Player vs. Player (Midnight Season 2)" end }
	local fakeAchs = {
		[40100] = { name = "Legend: Midnight Season 1", completed = true, cur = 100, req = 100 },
		[41100] = { name = "Legend: Midnight Season 2", completed = true, cur = 100, req = 100 },
		[41101] = { name = "Strategist: Midnight Season 2", completed = false, cur = 19, req = 25 },
		[41102] = { name = "Gladiator: Midnight Season 2", completed = false, cur = 0, req = 50 },
	}
	local catListIds = { 40100, 41100, 41101, 41102 }
	_G.GetCategoryList = function() return { 15270 } end
	_G.GetCategoryInfo = function() return "Player vs. Player", 81 end
	_G.GetCategoryNumAchievements = function() return #catListIds end
	_G.GetAchievementInfo = function(a, bIdx)
		local id = bIdx and catListIds[bIdx] or a
		local rec = fakeAchs[id]
		if not rec then return nil end
		return id, rec.name, 0, rec.completed
	end
	_G.GetAchievementNumCriteria = function() return 1 end
	_G.GetAchievementCriteriaInfo = function(id)
		local rec = fakeAchs[id]
		return "Wins above 2400", 0, rec.completed, rec.cur, rec.req
	end
	local cf = CreateFrame("Frame", nil, UIParent)
	local function makeRatedBtn(br)
		local fb = CreateFrame("Button", nil, cf)
		fb.bracketIndex = br
		fb.CurrentRating = fb:CreateFontString(nil, "OVERLAY")
		return fb
	end
	cf.RatedSoloShuffle = makeRatedBtn(7)
	cf.RatedBGBlitz = makeRatedBtn(9)
	cf.Arena3v3 = makeRatedBtn(2)
	_G.ConquestFrame = cf
	-- When ConquestFrame is hidden, UpdateConquestProgress must skip scanning achievements completely
	cf:Hide()
	local scanCalls = 0
	local realCatNum = _G.GetCategoryNumAchievements
	_G.GetCategoryNumAchievements = function(...) scanCalls = scanCalls + 1; return realCatNum(...) end
	AA.UpdateConquestProgress()
	check("UpdateConquestProgress does not scan achievements while ConquestFrame is hidden", scanCalls == 0)
	cf:Show()
	AA.UpdateConquestProgress()
	check("UpdateConquestProgress scans category 15270 once when ConquestFrame is shown", scanCalls == 1)
	-- Second call hits cache (zero scans), and empty result also caches so it never loops
	AA.UpdateConquestProgress()
	check("Conquest progress scan result is cached", scanCalls == 1)
	_G.GetCategoryNumAchievements = realCatNum
	local lShuf = AA.conquestLabels[cf.RatedSoloShuffle]
	local lBlitz = AA.conquestLabels[cf.RatedBGBlitz]
	local l3v3 = AA.conquestLabels[cf.Arena3v3]
	check("ConquestFrame shows compact small numbers only (100/100, 19/25, 0/50) without title words",
		lShuf and lShuf:IsShown() and lShuf:GetText():find("100/100", 1, true) ~= nil and lShuf:GetText():find("Legend", 1, true) == nil
		and lBlitz and lBlitz:IsShown() and lBlitz:GetText():find("19/25", 1, true) ~= nil and lBlitz:GetText():find("Strategist", 1, true) == nil
		and l3v3 and l3v3:IsShown() and l3v3:GetText():find("0/50", 1, true) ~= nil and l3v3:GetText():find("Gladiator", 1, true) == nil)
	ns.db.arenaAssist.conquestProgress = false
	AA.UpdateConquestProgress()
	check("conquestProgress=false hides seasonal PvP title progress labels",
		not lShuf:IsShown() and not lBlitz:IsShown() and not l3v3:IsShown())
	ns.db.arenaAssist.conquestProgress = true
	AA.ClearConquestCache()
	_G.GetCategoryList, _G.GetCategoryInfo, _G.GetCategoryNumAchievements, _G.GetAchievementInfo, _G.GetAchievementNumCriteria, _G.GetAchievementCriteriaInfo =
		oldCatList, oldCatInfo, oldCatNum, oldAchInfo, oldNumCrit, oldCritInfo
	_G.ConquestFrame, _G.PVEFrameTitleText, _G.C_PvP = oldCF, oldTitle, oldPvP

	-- 1c. Dispel border/tint options (opacity, thickness, glow) + Target border options (color, size, opacity, glow)
	local oldPD = { ns.db.party.dispelColor, ns.db.party.dispelBorder, ns.db.party.dispelAlpha, ns.db.party.dispelBorderThickness, ns.db.party.dispelGlow,
		ns.db.party.targetThickness, ns.db.party.targetColor, ns.db.party.targetAlpha, ns.db.party.targetGlow }
	ns.db.party.dispelColor, ns.db.party.dispelBorder = true, true
	ns.db.party.dispelAlpha, ns.db.party.dispelBorderThickness, ns.db.party.dispelGlow = 0.75, 4, "pulse"
	ns.db.party.targetThickness, ns.db.party.targetColor, ns.db.party.targetAlpha, ns.db.party.targetGlow = 3, { 0.2, 0.9, 0.4 }, 0.85, "pulse"
	ns.Party:SetTestMode(true)
	ns.Party:Refresh()
	local pf = ns.Party.frames[1]
	check("Party dispel and target border style options apply cleanly in test mode",
		pf and pf.SUIDispelPreview and pf.SUIDispelPreview.border.SUIBorderPulse ~= nil
		and pf.Highlight and pf.Highlight.SUIBorderPulse ~= nil)
	ns.Party:SetTestMode(false)
	ns.db.party.dispelColor, ns.db.party.dispelBorder, ns.db.party.dispelAlpha, ns.db.party.dispelBorderThickness, ns.db.party.dispelGlow,
		ns.db.party.targetThickness, ns.db.party.targetColor, ns.db.party.targetAlpha, ns.db.party.targetGlow = unpack(oldPD)
	ns.Party:Refresh()

	-- 2. Auto-insert keystone & !keys responder (both off by default)
	local M = ns.Misc
	check("autoKeystone and keysResponder default to off for new players",
		ns.defaults.misc.auto.autoKeystone == false and ns.defaults.misc.auto.keysResponder == false)
	local oldCont, oldItem, oldCM, oldChat = _G.C_Container, _G.C_Item, _G.C_ChallengeMode, _G.C_ChatInfo
	local pickedBag, pickedSlot, slotted, sentMsg, sentChan
	_G.C_Container = {
		GetContainerNumSlots = function(b) return b == 0 and 4 or 0 end,
		GetContainerItemID = function(b, s) return (b == 0 and s == 2) and 180653 or nil end,
		GetContainerItemLink = function(b, s) return (b == 0 and s == 2) and "|Hkeystone:180653:503:12|h[Keystone: Ara-Kara (12)]|h" or nil end,
		PickupContainerItem = function(b, s) pickedBag, pickedSlot = b, s end,
	}
	_G.C_Item = { IsItemKeystoneByID = function(id) return id == 180653 end }
	_G.C_ChallengeMode = { HasSlottedKeystone = function() return false end, SlotKeystone = function() slotted = true end }
	_G.C_ChatInfo = { SendChatMessage = function(m, ch) sentMsg, sentChan = m, ch end }

	check("TrySlotKeystone does nothing while disabled", M.TrySlotKeystone() == false and not slotted)
	ns.db.misc.auto.autoKeystone = true
	check("TrySlotKeystone picks up and slots owned keystone when enabled",
		M.TrySlotKeystone() == true and pickedBag == 0 and pickedSlot == 2 and slotted == true)
	ns.db.misc.auto.autoKeystone = false

	M.ResetKeysCooldown()
	check("OnKeysChat ignores !keys while disabled", M.OnKeysChat("CHAT_MSG_PARTY", "!keys") == false)
	ns.db.misc.auto.keysResponder = true
	check("OnKeysChat replies with keystone link on !keys in party chat",
		M.OnKeysChat("CHAT_MSG_PARTY", " !KEYS ") == true and sentChan == "PARTY" and sentMsg:find("Ara-Kara", 1, true) ~= nil)
	check("OnKeysChat throttles repeated !keys within 5s",
		M.OnKeysChat("CHAT_MSG_PARTY", "!keys") == false)
	check("OnKeysChat replies in guild chat independently of party cooldown",
		M.OnKeysChat("CHAT_MSG_GUILD", "!keys") == true and sentChan == "GUILD")
	ns.db.misc.auto.keysResponder = false
	M.ResetKeysCooldown()
	_G.C_Container, _G.C_Item, _G.C_ChallengeMode, _G.C_ChatInfo = oldCont, oldItem, oldCM, oldChat

	-- 3. Dispel highlight preview in Test Mode (Party + UnitFrames)
	local oldDC, oldDB = ns.db.party.dispelColor, ns.db.party.dispelBorder
	ns.db.party.dispelColor, ns.db.party.dispelBorder = true, true
	ns.Party:SetTestMode(true)
	local pf1 = ns.Party.frames[1]
	check("Party test mode shows sample dispel tint and border preview when enabled",
		pf1 and pf1.SUIDispelPreview and pf1.SUIDispelPreview.tint:IsShown() and pf1.SUIDispelPreview.border:IsShown())
	ns.Party:SetTestMode(false)
	check("Leaving Party test mode hides dispel preview overlays",
		not pf1.SUIDispelPreview.tint:IsShown() and not pf1.SUIDispelPreview.border:IsShown())
	ns.db.party.dispelColor, ns.db.party.dispelBorder = oldDC, oldDB

	-- 4. History Role filter (TANK / HEALER / DAMAGER)
	local H = StinkieUI_History
	local D = H.Data
	local oldArch = D.Archive()
	D.SetArchive({ v = 1, dict = {}, records = {}, statNames = {} })
	D.AddMatch({ t = 1791000100, char = "A-R", bracket = "mplus", map = "Ara-Kara", dur = 1400, result = "W", me = 1, spec = 66, keyLevel = 12,
		players = { { name = "A-R", team = 0, class = 2, spec = 66, role = 1, dmg = 100, heal = 50 } } })
	D.AddMatch({ t = 1791000200, char = "A-R", bracket = "mplus", map = "Ara-Kara", dur = 1400, result = "W", me = 1, spec = 65, keyLevel = 12,
		players = { { name = "A-R", team = 0, class = 2, spec = 65, role = 4, dmg = 50, heal = 200 } } })
	D.AddMatch({ t = 1791000300, char = "A-R", bracket = "mplus", map = "Ara-Kara", dur = 1400, result = "W", me = 1, spec = 70, keyLevel = 12,
		players = { { name = "A-R", team = 0, class = 2, spec = 70, role = 2, dmg = 300, heal = 20 } } })
	D.BuildSummaries()
	check("History Role filter isolates Tank, Healer and DPS runs cleanly",
		#D.Filter(D.summaries, { mode = "mplus", role = "TANK" }) == 1
		and #D.Filter(D.summaries, { mode = "mplus", role = "HEALER" }) == 1
		and #D.Filter(D.summaries, { mode = "mplus", role = "DAMAGER" }) == 1)
	D.SetArchive(oldArch)
	flushErrors("Premade badge, keystone QoL, dispel preview & role filter")
end

-- Waypoints (/way), map pin tracking, World Map coordinates, QoL automation,
-- bag/bank/vault item level badges, and minimap button collector
do
	-- 1. Quest Marker: map pins, /way waypoints & World Map coordinates
	local QA = ns.QuestArrow
	local oldST, oldNav, oldMap, oldUiPt, oldEnum = _G.C_SuperTrack, _G.C_Navigation, _G.C_Map, _G.UiMapPoint, _G.Enum
	local navFrame = MOCK.NewObj("Frame", nil, UIParent)
	local trackedKind, trackedPinName, userPt, superTrackedUser = 4, "Rare Boss", nil, false
	local fakeEnum = setmetatable({
		SuperTrackingType = { None = 0, Quest = 1, UserWaypoint = 2, Corpse = 3, MapPin = 4, Content = 5, Vignette = 6 },
	}, { __index = oldEnum })
	_G.Enum = fakeEnum
	_G.C_Navigation = {
		GetFrame = function() return navFrame end,
		GetDistance = function() return 120 end,
		HasValidScreenPosition = function() return true end,
		GetTargetState = function() return 1 end,
		WasClampedToScreen = function() return false end,
	}
	_G.C_SuperTrack = {
		GetHighestPrioritySuperTrackingType = function() return trackedKind end,
		GetSuperTrackedQuestID = function() return 0 end,
		GetSuperTrackedItemName = function() return trackedPinName end,
		SetSuperTrackedUserWaypoint = function(v) superTrackedUser = v end,
	}
	_G.C_Map = {
		GetBestMapForUnit = function() return 2339 end,
		SetUserWaypoint = function(pt) userPt = pt end,
		ClearUserWaypoint = function() userPt = nil end,
		HasUserWaypoint = function() return userPt ~= nil end,
	}
	_G.UiMapPoint = {
		CreateFromCoordinates = function(m, x, y) return { uiMapID = m, x = x, y = y } end,
	}

	ns.db.misc.questArrow.trackPins = true
	check("TrackedTarget handles Blizzard map pins when trackPins is on", QA.TrackedTarget() == "pin")
	check("TargetLabel reads super-tracked map pin name", QA.TargetLabel("pin") == "Rare Boss")
	check("InQuestArea returns false for map pins", QA.InQuestArea("pin") == false)
	ns.db.misc.questArrow.trackPins = false
	check("TrackedTarget skips map pins when trackPins is off", QA.TrackedTarget() == nil)
	ns.db.misc.questArrow.trackPins = true

	local act, mid, x, y, lbl = QA.ParseWaypoint("45.2, 61.8 Hidden Chest")
	check("ParseWaypoint parses x, y and label", act == "set" and mid == nil and x == 45.2 and y == 61.8 and lbl == "Hidden Chest")
	local act2, mid2, x2, y2, lbl2 = QA.ParseWaypoint("#2339 12.5 88 Bank")
	check("ParseWaypoint parses explicit #mapID", act2 == "set" and mid2 == 2339 and x2 == 12.5 and y2 == 88 and lbl2 == "Bank")
	check("ParseWaypoint handles clear", QA.ParseWaypoint("clear") == "clear")
	check("SetWaypoint places native waypoint and super-tracks it",
		QA.SetWaypoint("45.2 61.8 Rare Spawn") == true and userPt and userPt.uiMapID == 2339
		and math.abs(userPt.x - 0.452) < 0.001 and superTrackedUser == true)
	trackedKind = 2 -- UserWaypoint
	check("TrackedTarget handles user waypoints with custom label", QA.TrackedTarget() == "waypoint" and QA.TargetLabel("waypoint") == "Rare Spawn")
	check("SetWaypoint clear removes user waypoint and label", QA.SetWaypoint("clear") == true and userPt == nil and QA.waypointLabel == nil)
	check("FormatCoords formats player and cursor coordinates cleanly",
		QA.FormatCoords(0.452, 0.618, 0.5, 0.25) == "Player: 45.2, 61.8    Cursor: 50.0, 25.0"
		and QA.FormatCoords(nil, nil, 0.5, 0.25) == "Player: --    Cursor: 50.0, 25.0")

	-- Duplicate Blizzard WorldMap coords overlay hidden via alpha while ours is shown
	local oldWM = _G.WorldMapFrame
	local fakeWM = MOCK.NewObj("Frame", "WorldMapFrame", UIParent)
	local blizzCoords = MOCK.NewObj("Frame", nil, fakeWM)
	blizzCoords.SetShowPlayerCoords = function() end
	fakeWM.GetChildren = function() return blizzCoords end
	_G.WorldMapFrame = fakeWM
	QA.SetDuplicateCoordsHidden(true)
	check("Duplicate World Map coords panel hidden via alpha", blizzCoords._alpha == 0)
	QA.SetDuplicateCoordsHidden(false)
	check("Duplicate World Map coords panel restored when toggled off", blizzCoords._alpha == 1)
	_G.WorldMapFrame = oldWM

	_G.C_SuperTrack, _G.C_Navigation, _G.C_Map, _G.UiMapPoint, _G.Enum = oldST, oldNav, oldMap, oldUiPt, oldEnum
	flushErrors("Waypoints, map pin tracking & World Map coordinates")
end

-- 2. QoL Automation & Camera in Misc.lua
do
	local M = ns.Misc
	local auto = ns.db.misc.auto
	check("All new QoL automation options default off / 0",
		ns.defaults.misc.auto.fastLoot == false
		and ns.defaults.misc.auto.autoFillDelete == false
		and ns.defaults.misc.auto.cameraZoom == 0
		and ns.defaults.misc.auto.skipCinematics == false
		and ns.defaults.misc.auto.blockDuels == false
		and ns.defaults.misc.auto.autoAcceptInvites == false)

	-- Fast auto-loot
	local oldLootItems, oldLootSlot, oldCVarBool, oldModClick = _G.GetNumLootItems, _G.LootSlot, _G.GetCVarBool, _G.IsModifiedClick
	local looted = {}
	_G.GetNumLootItems = function() return 3 end
	_G.LootSlot = function(i) looted[#looted + 1] = i end
	_G.GetCVarBool = function(k) return k == "autoLootDefault" end
	_G.IsModifiedClick = function() return false end
	M.ResetLootTimer()
	check("OnLootReady does nothing while fastLoot is off", M.OnLootReady() == false and #looted == 0)
	auto.fastLoot = true
	MOCK.Advance(1)
	check("OnLootReady loots every slot in reverse order when enabled",
		M.OnLootReady() == true and #looted == 3 and looted[1] == 3 and looted[3] == 1)
	auto.fastLoot = false
	_G.GetNumLootItems, _G.LootSlot, _G.GetCVarBool, _G.IsModifiedClick = oldLootItems, oldLootSlot, oldCVarBool, oldModClick

	-- Auto-fill DELETE (never clicks confirm)
	local oldSP1 = _G.StaticPopup1
	local fakeSP = MOCK.NewObj("Frame", "StaticPopup1", UIParent)
	local fakeEB = MOCK.NewObj("EditBox", nil, fakeSP)
	local clickedConfirm = false
	fakeSP.which = "DELETE_GOOD_ITEM"
	fakeSP.editBox = fakeEB
	fakeSP.button1 = { Click = function() clickedConfirm = true end }
	fakeSP:Show()
	_G.StaticPopup1 = fakeSP
	check("OnDeletePopup does nothing while autoFillDelete is off", M.OnDeletePopup("DELETE_GOOD_ITEM") == false and (fakeEB:GetText() or "") == "")
	auto.autoFillDelete = true
	check("OnDeletePopup fills DELETE without clicking confirm",
		M.OnDeletePopup("DELETE_GOOD_ITEM") == true and fakeEB:GetText() ~= "" and clickedConfirm == false)
	auto.autoFillDelete = false
	_G.StaticPopup1 = oldSP1

	-- Hide & disable "Clean Up Bags" button
	local oldSortBtn = _G.BagItemAutoSortButton
	local sortBtn = MOCK.NewObj("Button", "BagItemAutoSortButton", UIParent)
	local sortMouse = true
	sortBtn.EnableMouse = function(_, v) sortMouse = v end
	_G.BagItemAutoSortButton = sortBtn
	check("hideBagSort defaults off", ns.defaults.misc.auto.hideBagSort == false)
	auto.hideBagSort = true
	M.ApplyHideBagSort()
	check("ApplyHideBagSort hides and disables Clean Up Bags button", sortBtn._alpha == 0 and sortMouse == false)
	auto.hideBagSort = false
	M.ApplyHideBagSort()
	check("Disabling hideBagSort restores Clean Up Bags button", sortBtn._alpha == 1 and sortMouse == true)
	_G.BagItemAutoSortButton = oldSortBtn

	-- Max camera distance zoom
	local oldCCVar = _G.C_CVar
	local cvarVals = { cameraDistanceMaxZoomFactor = "1.9" }
	_G.C_CVar = setmetatable({
		GetCVar = function(k) return cvarVals[k] end,
		SetCVar = function(k, v) cvarVals[k] = tostring(v) end,
	}, { __index = oldCCVar })
	auto.cameraZoom = 2.6
	M.ApplyCameraZoom()
	check("ApplyCameraZoom sets cameraDistanceMaxZoomFactor", cvarVals.cameraDistanceMaxZoomFactor == "2.60")
	auto.cameraZoom = 0
	M.ApplyCameraZoom()
	check("ApplyCameraZoom restores original value when set back to 0", cvarVals.cameraDistanceMaxZoomFactor == "1.9")
	_G.C_CVar = oldCCVar

	-- Skip cinematics / scripted scenes & movies (hold Shift to watch)
	local oldStopCin, oldMovie, oldShift = _G.StopCinematic, _G.MovieFrame, _G.IsShiftKeyDown
	local oldInScene, oldCanCancel, oldCancelScene = _G.IsInCinematicScene, _G.CanCancelScene, _G.CancelScene
	local cinStopped, sceneCanceled, movStopped, movHidden, shiftHeld = false, false, false, false, false
	local inScene, canCancel = false, false
	local function flushZeroTimers()
		for i = #MOCK.timers, 1, -1 do
			local t = MOCK.timers[i]
			if t and t.fn then table.remove(MOCK.timers, i); t.fn() end
		end
	end
	_G.StopCinematic = function() cinStopped = true end
	_G.IsInCinematicScene = function() return inScene end
	_G.CanCancelScene = function() return canCancel end
	_G.CancelScene = function() sceneCanceled = true end
	_G.MovieFrame = { StopMovie = function() movStopped = true end, Hide = function() movHidden = true end }
	_G.IsShiftKeyDown = function() return shiftHeld end
	auto.skipCinematics = true
	-- 1) Real cinematic (canBeCancelled=true) calls StopCinematic
	M.OnCinematic("CINEMATIC_START", true); flushZeroTimers()
	check("OnCinematic stops real cinematic when enabled", cinStopped == true and not sceneCanceled)
	-- 2) Scripted scene (canBeCancelled=false, e.g. King's Rest) uses CancelScene, NEVER StopCinematic
	cinStopped, sceneCanceled, inScene, canCancel = false, false, true, true
	M.OnCinematic("CINEMATIC_START", false); flushZeroTimers()
	check("OnCinematic cancels scripted scene via CancelScene instead of StopCinematic",
		sceneCanceled == true and not cinStopped)
	-- 3) Uncancellable scene does nothing (never breaks Esc/CinematicFrame)
	cinStopped, sceneCanceled, inScene, canCancel = false, false, true, false
	M.OnCinematic("CINEMATIC_START", false); flushZeroTimers()
	check("OnCinematic leaves uncancellable scene untouched", not cinStopped and not sceneCanceled)
	-- 4) Movie stops AND hides MovieFrame
	M.OnMovie(); flushZeroTimers()
	check("OnMovie stops and hides MovieFrame when enabled", movStopped == true and movHidden == true)
	cinStopped, sceneCanceled, movStopped, movHidden, shiftHeld = false, false, false, false, true
	check("Shift bypasses skipping cinematics and movies", M.OnCinematic("CINEMATIC_START", true) == false and M.OnMovie() == false and not cinStopped and not movStopped)
	auto.skipCinematics = false
	_G.StopCinematic, _G.MovieFrame, _G.IsShiftKeyDown = oldStopCin, oldMovie, oldShift
	_G.IsInCinematicScene, _G.CanCancelScene, _G.CancelScene = oldInScene, oldCanCancel, oldCancelScene

	-- Block duels
	local oldCancelDuel, oldHidePopup = _G.CancelDuel, _G.StaticPopup_Hide
	local duelCanceled, hiddenPopup = false, nil
	_G.CancelDuel = function() duelCanceled = true end
	_G.StaticPopup_Hide = function(w) hiddenPopup = w end
	auto.blockDuels = true
	check("OnDuel cancels duel and hides popup", M.OnDuel("DUEL_REQUESTED", "Tester") == true and duelCanceled and hiddenPopup == "DUEL_REQUESTED")
	auto.blockDuels = false
	_G.CancelDuel, _G.StaticPopup_Hide = oldCancelDuel, oldHidePopup

	-- Auto-accept invites from friends & guildmates only
	local oldAcceptGroup, oldInGroup, oldInRaid, oldBNet, oldFL, oldGuild, oldHide2 =
		_G.AcceptGroup, _G.IsInGroup, _G.IsInRaid, _G.C_BattleNet, _G.C_FriendList, _G.IsGuildMember, _G.StaticPopup_Hide
	local accepted = false
	_G.AcceptGroup = function() accepted = true end
	_G.IsInGroup = function() return false end
	_G.IsInRaid = function() return false end
	_G.C_BattleNet = { GetAccountInfoByGUID = function(g) return g == "Player-BNet" and { bnetAccountID = 1 } or nil end }
	_G.C_FriendList = { IsFriend = function(g) return g == "Player-Friend" end, GetFriendInfo = function() return nil end }
	_G.IsGuildMember = function(g) return g == "Player-Guild" end
	_G.StaticPopup_Hide = function() end
	auto.autoAcceptInvites = true
	check("OnPartyInvite ignores strangers", M.OnPartyInvite("PARTY_INVITE_REQUEST", "Stranger", nil, nil, nil, nil, nil, "Player-Stranger") == false and not accepted)
	check("OnPartyInvite accepts Battle.net friends", M.OnPartyInvite("PARTY_INVITE_REQUEST", "Pal", nil, nil, nil, nil, nil, "Player-BNet") == true and accepted)
	accepted = false
	check("OnPartyInvite accepts guildmates", M.OnPartyInvite("PARTY_INVITE_REQUEST", "Guildie", nil, nil, nil, nil, nil, "Player-Guild") == true and accepted)
	auto.autoAcceptInvites = false
	_G.AcceptGroup, _G.IsInGroup, _G.IsInRaid, _G.C_BattleNet, _G.C_FriendList, _G.IsGuildMember, _G.StaticPopup_Hide =
		oldAcceptGroup, oldInGroup, oldInRaid, oldBNet, oldFL, oldGuild, oldHide2
	flushErrors("QoL automation & camera zoom")
end

-- 3. Character Sheet slot icon zoom lock & character name title style
do
	local CS = ns.CharacterSheet
	check("titleStyle defaults bigger (15pt)", ns.defaults.character.titleStyle and ns.defaults.character.titleStyle.size == 15)

	local slotBtn = MOCK.NewObj("Button", "TestCharSlot", UIParent)
	local icon = slotBtn:CreateTexture(nil, "ARTWORK")
	local lastTC = {}
	icon.SetTexCoord = function(_, l, r, t, b) lastTC = { l, r, t, b } end
	slotBtn.icon = icon
	ns.db.character.enabled = true
	ns.db.character.flat = true
	CS.SkinSlot(slotBtn)
	check("SkinSlot zooms icon texcoords immediately", lastTC[1] == 0.08 and lastTC[2] == 0.92)
	-- simulate Blizzard resetting texcoords to (0, 1, 0, 1) during PaperDollItemSlotButton_Update
	icon:SetTexCoord(0, 1, 0, 1)
	check("SetTexCoord hook snaps icon right back to zoomed coordinates (no blip)", lastTC[1] == 0.08 and lastTC[2] == 0.92)

	local fakeCF = MOCK.NewObj("Frame", nil, UIParent)
	fakeCF.TitleContainer = MOCK.NewObj("Frame", nil, fakeCF)
	fakeCF.TitleContainer.TitleText = fakeCF.TitleContainer:CreateFontString(nil, "OVERLAY")
	ns.db.character.titleStyle.size = 24
	CS.ApplyTitleStyle(fakeCF, "player")
	local _, fontSize = fakeCF.TitleContainer.TitleText:GetFont()
	check("ApplyTitleStyle sets character name font size", fontSize == 24)
	ns.db.character.titleStyle.size = 15
	flushErrors("Character Sheet icon zoom lock & title style")
end

-- 3b. Window Skins: Bags, Map & Quest Log, Professions Book, and Talents & Spellbook
do
	local SK = ns.Skins
	local function FindDef(key)
		for _, d in ipairs(SK.WINDOWS) do if d.key == key then return d end end
	end

	-- Bags (Combined + individual, zero fields written on Blizzard frame)
	local oldBag, oldBag1 = _G.ContainerFrameCombinedBags, _G.ContainerFrame1
	local bag = MOCK.NewObj("Frame", "ContainerFrameCombinedBags", UIParent)
	bag.NineSlice = MOCK.NewObj("Frame", nil, bag)
	bag.Bg = MOCK.NewObj("Frame", nil, bag)
	bag.Bg.TopSection = bag.Bg:CreateTexture(nil, "BACKGROUND")
	bag.TitleContainer = MOCK.NewObj("Frame", nil, bag)
	bag.TitleContainer.TitleText = bag.TitleContainer:CreateFontString(nil, "OVERLAY")
	local bag1 = MOCK.NewObj("Frame", "ContainerFrame1", UIParent)
	bag1.NineSlice = MOCK.NewObj("Frame", nil, bag1)
	_G.ContainerFrameCombinedBags, _G.ContainerFrame1 = bag, bag1
	check("Bags skin styles combined and individual bags without writing fields to Blizzard frames",
		SK.SkinWindow(FindDef("bags")) == true
		and bag.NineSlice._alpha == 0 and bag.Bg.TopSection._alpha == 0
		and SK.GetBackdrop(bag) ~= nil and SK.GetBackdrop(bag1) ~= nil
		and rawget(bag, "SUISkin") == nil and rawget(bag, "SUISkinned") == nil)
	_G.ContainerFrameCombinedBags, _G.ContainerFrame1 = oldBag, oldBag1

	-- Map & Quest Log
	local oldMap = _G.WorldMapFrame
	local wm = MOCK.NewObj("Frame", "WorldMapFrame", UIParent)
	wm.BorderFrame = MOCK.NewObj("Frame", nil, wm)
	wm.BorderFrame.NineSlice = MOCK.NewObj("Frame", nil, wm.BorderFrame)
	wm.BorderFrame.Bg = MOCK.NewObj("Frame", nil, wm.BorderFrame)
	wm.BorderFrame.TitleContainer = MOCK.NewObj("Frame", nil, wm.BorderFrame)
	wm.BorderFrame.TitleContainer.TitleText = wm.BorderFrame.TitleContainer:CreateFontString(nil, "OVERLAY")
	_G.WorldMapFrame = wm
	check("Map & Quest Log skin hides BorderFrame art and adds level-0 backdrop on WorldMapFrame without writing fields",
		SK.SkinWindow(FindDef("worldMap")) == true
		and wm.BorderFrame.NineSlice._alpha == 0 and SK.GetBackdrop(wm) ~= nil
		and SK.GetBackdrop(wm):GetParent() == wm and SK.GetBackdrop(wm):GetFrameLevel() == 0
		and rawget(wm, "SUISkin") == nil and rawget(wm, "SUISkinned") == nil)
	_G.WorldMapFrame = oldMap

	-- Talents & Spellbook (tabs and Hero Talents selection dialog skinned without writing fields)
	local oldPS, oldHT = _G.PlayerSpellsFrame, _G.HeroTalentsSelectionDialog
	local ps = MOCK.NewObj("Frame", "PlayerSpellsFrame", UIParent)
	ps.NineSlice = MOCK.NewObj("Frame", nil, ps)
	local t1 = MOCK.NewObj("Button", nil, ps)
	t1.Left = t1:CreateTexture(nil, "BACKGROUND")
	ps.TabSystem = { tabs = { t1 } }
	local ht = MOCK.NewObj("Frame", "HeroTalentsSelectionDialog", UIParent)
	ht.Border = MOCK.NewObj("Frame", nil, ht)
	ht.Border.Bg = ht.Border:CreateTexture(nil, "BACKGROUND")
	ht.Border.TopEdge = ht.Border:CreateTexture(nil, "BORDER")
	ht.Border.GetRegions = function() return ht.Border.Bg, ht.Border.TopEdge end
	ht.TopLeftCorner = ht:CreateTexture(nil, "BORDER")
	_G.PlayerSpellsFrame, _G.HeroTalentsSelectionDialog = ps, ht
	check("Talents & Spellbook skin styles frame, tabs and HeroTalentsSelectionDialog without writing fields to Blizzard frames",
		SK.SkinWindow(FindDef("talents")) == true
		and ps.NineSlice._alpha == 0 and t1.Left._alpha == 0
		and SK.GetBackdrop(ps) ~= nil
		and rawget(ps, "SUISkin") == nil and rawget(t1, "SUIFlat") == nil
		and ht.Border._alpha == 0 and ht.Border.Bg._alpha == 0 and ht.Border.TopEdge._alpha == 0
		and ht.TopLeftCorner._alpha == 0
		and SK.GetBackdrop(ht) ~= nil and SK.GetBackdrop(ht).line ~= nil
		and rawget(ht, "SUISkin") == nil and rawget(ht, "SUISkinned") == nil)
	-- KeepHidden prevents Blizzard from restoring Border alpha on later opens
	ht.Border:SetAlpha(1)
	check("HeroTalentsSelectionDialog Border stays hidden when Blizzard tries to restore alpha", ht.Border._alpha == 0)
	_G.PlayerSpellsFrame, _G.HeroTalentsSelectionDialog = oldPS, oldHT

	-- Professions Book (K window) covered alongside ProfessionsFrame, with cards + custom primary icons & empty placeholder
	local oldPB, oldP1, oldP2, oldS1 = _G.ProfessionsBookFrame, _G.PrimaryProfession1, _G.PrimaryProfession2, _G.SecondaryProfession1
	local oldGetProfs, oldGetProfInfo = _G.GetProfessions, _G.GetProfessionInfo
	_G.GetProfessions = function() return 1, 2 end
	_G.GetProfessionInfo = function(idx)
		if idx == 1 then return "Tailoring", 136249 end
		if idx == 2 then return "Engineering", 136243 end
	end
	local pb = MOCK.NewObj("Frame", "ProfessionsBookFrame", UIParent)
	pb.NineSlice = MOCK.NewObj("Frame", nil, pb)
	local p1 = MOCK.NewObj("Frame", "PrimaryProfession1", pb)
	p1.icon = p1:CreateTexture(nil, "ARTWORK")
	local p2 = MOCK.NewObj("Frame", "PrimaryProfession2", pb)
	p2.icon = p2:CreateTexture(nil, "ARTWORK")
	local s1 = MOCK.NewObj("Frame", "SecondaryProfession1", pb)
	s1.missingHeader = s1:CreateFontString(nil, "OVERLAY")
	_G.ProfessionsBookFrame, _G.PrimaryProfession1, _G.PrimaryProfession2, _G.SecondaryProfession1 = pb, p1, p2, s1
	check("Professions skin loads BOTH primary profession icons and keeps secondary rows clean",
		SK.SkinWindow(FindDef("professions")) == true and pb.NineSlice._alpha == 0 and pb.SUISkin ~= nil
		and p1.SUICard ~= nil and p2.SUICard ~= nil and s1.SUICard ~= nil and pb.SUIProfCards.profSep ~= nil
		and p1.icon._alpha == 0 and p1.SUIIconBox and p1.SUIIconBox.tex:IsShown() and not p1.SUIIconBox.empty:IsShown()
		and p2.SUIIconBox and p2.SUIIconBox.tex:IsShown() and not p2.SUIIconBox.empty:IsShown()
		and s1.SUIIconBox == nil)
	-- Verify empty primary slot placeholder when second profession is unlearned
	_G.GetProfessions = function() return 1, nil end
	SK.UpdatePrimaryProfessionIcon(pb, p2, 2, p2.SUICard)
	check("Unlearned primary slot shows + placeholder",
		not p2.SUIIconBox.tex:IsShown() and p2.SUIIconBox.empty:IsShown())
	_G.GetProfessions, _G.GetProfessionInfo = oldGetProfs, oldGetProfInfo
	_G.ProfessionsBookFrame, _G.PrimaryProfession1, _G.PrimaryProfession2, _G.SecondaryProfession1 = oldPB, oldP1, oldP2, oldS1

	-- Bank & Warband Bank (zero fields written on Blizzard frames)
	local oldBank, oldBP = _G.BankFrame, _G.BankPanel
	local bf = MOCK.NewObj("Frame", "BankFrame", UIParent)
	bf.NineSlice = MOCK.NewObj("Frame", nil, bf)
	local bp = MOCK.NewObj("Frame", "BankPanel", bf)
	bp.NineSlice = MOCK.NewObj("Frame", nil, bp)
	bp.EdgeShadows = MOCK.NewObj("Frame", nil, bp)
	local bt1 = MOCK.NewObj("Button", nil, bf)
	bt1.Left = bt1:CreateTexture(nil, "BACKGROUND")
	bf.TabSystem = { tabs = { bt1 } }
	_G.BankFrame, _G.BankPanel = bf, bp
	check("Bank & Warband skin styles BankFrame, BankPanel and tabs without writing fields to Blizzard frames",
		SK.SkinWindow(FindDef("bank")) == true
		and bf.NineSlice._alpha == 0 and bp.NineSlice._alpha == 0 and bp.EdgeShadows._alpha == 0
		and bt1.Left._alpha == 0 and SK.GetBackdrop(bf) ~= nil
		and rawget(bf, "SUISkin") == nil and rawget(bt1, "SUIFlat") == nil)
	_G.BankFrame, _G.BankPanel = oldBank, oldBP

	-- Transmogrify (zero fields written on Blizzard frames)
	local oldTM = _G.TransmogFrame
	local tm = MOCK.NewObj("Frame", "TransmogFrame", UIParent)
	tm.NineSlice = MOCK.NewObj("Frame", nil, tm)
	tm.Inset = MOCK.NewObj("Frame", nil, tm)
	tm.Inset.NineSlice = MOCK.NewObj("Frame", nil, tm.Inset)
	_G.TransmogFrame = tm
	check("Transmogrify skin styles TransmogFrame without writing fields to Blizzard frames",
		SK.SkinWindow(FindDef("transmog")) == true
		and tm.NineSlice._alpha == 0 and tm.Inset.NineSlice._alpha == 0
		and SK.GetBackdrop(tm) ~= nil and rawget(tm, "SUISkin") == nil)
	_G.TransmogFrame = oldTM

	-- Vendors (MerchantFrame) & Mail (MailFrame + OpenMailFrame)
	local oldMerch, oldMT1, oldMail, oldOpenMail = _G.MerchantFrame, _G.MerchantFrameTab1, _G.MailFrame, _G.OpenMailFrame
	local mf = MOCK.NewObj("Frame", "MerchantFrame", UIParent)
	mf.NineSlice = MOCK.NewObj("Frame", nil, mf)
	local mt1 = MOCK.NewObj("Button", "MerchantFrameTab1", mf)
	local mail = MOCK.NewObj("Frame", "MailFrame", UIParent)
	mail.NineSlice = MOCK.NewObj("Frame", nil, mail)
	local om = MOCK.NewObj("Frame", "OpenMailFrame", UIParent)
	om.NineSlice = MOCK.NewObj("Frame", nil, om)
	_G.MerchantFrame, _G.MerchantFrameTab1, _G.MailFrame, _G.OpenMailFrame = mf, mt1, mail, om
	check("Vendors skin styles MerchantFrame and tabs",
		SK.SkinWindow(FindDef("merchant")) == true and mf.NineSlice._alpha == 0 and mf.SUISkin ~= nil and mt1.SUIFlat ~= nil)
	check("Mail skin styles MailFrame and OpenMailFrame",
		SK.SkinWindow(FindDef("mail")) == true and mail.NineSlice._alpha == 0 and mail.SUISkin ~= nil
		and om.NineSlice._alpha == 0 and om.SUISkin ~= nil)
	_G.MerchantFrame, _G.MerchantFrameTab1, _G.MailFrame, _G.OpenMailFrame = oldMerch, oldMT1, oldMail, oldOpenMail

	-- Auction House (zero fields written) + Great Vault intentionally excluded
	local oldAH = _G.AuctionHouseFrame
	local ah = MOCK.NewObj("Frame", "AuctionHouseFrame", UIParent)
	ah.NineSlice = MOCK.NewObj("Frame", nil, ah)
	local aht = MOCK.NewObj("Button", nil, ah)
	aht.Left = aht:CreateTexture(nil, "BACKGROUND")
	ah.Tabs = { aht }
	_G.AuctionHouseFrame = ah
	check("Auction House skin styles AuctionHouseFrame and tabs without writing fields",
		SK.SkinWindow(FindDef("auctionHouse")) == true
		and ah.NineSlice._alpha == 0 and aht.Left._alpha == 0
		and SK.GetBackdrop(ah) ~= nil and rawget(ah, "SUISkin") == nil and rawget(aht, "SUIFlat") == nil)
	check("Great Vault is not in Window Skins", FindDef("greatVault") == nil)
	_G.AuctionHouseFrame = oldAH

	-- Additional taint-safe skins: Crafting Orders, Item Upgrade/Catalyst, Gossip, Trade, Group Loot, Flight Map, Calendar, Macros, Popups, Dressing Room
	local function TestSafeWindow(defKey, globalName)
		local oldF = _G[globalName]
		local f = MOCK.NewObj("Frame", globalName, UIParent)
		f.NineSlice = MOCK.NewObj("Frame", nil, f)
		f.Border = MOCK.NewObj("Frame", nil, f)
		_G[globalName] = f
		local ok = SK.SkinWindow(FindDef(defKey)) == true
			and SK.GetBackdrop(f) ~= nil and rawget(f, "SUISkin") == nil
		_G[globalName] = oldF
		return ok
	end
	check("Crafting Orders, Item Upgrade, Catalyst, Gossip, Trade, Group Loot, Flight Map, Calendar, Macros, Popups and Dressing Room skin cleanly without writing fields",
		TestSafeWindow("craftingOrders", "ProfessionsCustomerOrdersFrame")
		and TestSafeWindow("itemUpgrade", "ItemUpgradeFrame")
		and TestSafeWindow("itemUpgrade", "ItemInteractionFrame")
		and TestSafeWindow("gossip", "GossipFrame")
		and TestSafeWindow("trade", "TradeFrame")
		and TestSafeWindow("groupLoot", "GroupLootFrame1")
		and TestSafeWindow("flightMap", "FlightMapFrame")
		and TestSafeWindow("flightMap", "TaxiFrame")
		and TestSafeWindow("calendar", "CalendarFrame")
		and TestSafeWindow("macros", "MacroFrame")
		and TestSafeWindow("popups", "StaticPopup1")
		and TestSafeWindow("popups", "ReadyCheckFrame")
		and TestSafeWindow("dressingRoom", "DressUpFrame"))

	-- World floating name minimum size (WorldTextMinSize CVar)
	local oldCCVar2 = _G.C_CVar
	local wtVals = { WorldTextMinSize = "10" }
	_G.C_CVar = setmetatable({
		GetCVar = function(k) return wtVals[k] end,
		SetCVar = function(k, v) wtVals[k] = tostring(v) end,
	}, { __index = oldCCVar2 })
	check("worldNameMinSize defaults to 0 (game default)", ns.defaults.worldNameMinSize == 0)
	ns.db.worldNameMinSize = 18
	ns.GlobalFont.ApplyWorldNameSize()
	check("ApplyWorldNameSize sets WorldTextMinSize CVar", wtVals.WorldTextMinSize == "18")
	ns.db.worldNameMinSize = 0
	ns.GlobalFont.ApplyWorldNameSize()
	check("ApplyWorldNameSize restores original WorldTextMinSize when set back to 0", wtVals.WorldTextMinSize == "10")
	_G.C_CVar = oldCCVar2

	-- Macro tab selection updates weak-keyed safe tab fill color
	local oldMF, oldMT1, oldMT2 = _G.MacroFrame, _G.MacroFrameTab1, _G.MacroFrameTab2
	local mfr = MOCK.NewObj("Frame", "MacroFrame", UIParent)
	local tab1 = MOCK.NewObj("Button", "MacroFrameTab1", mfr)
	local tab2 = MOCK.NewObj("Button", "MacroFrameTab2", mfr)
	_G.MacroFrame, _G.MacroFrameTab1, _G.MacroFrameTab2 = mfr, tab1, tab2
	SK.SkinWindow(FindDef("macros"))
	local tab2Alpha = 0
	-- PaintTab switches safeTabFlats fill to plum (alpha 1) when selected
	SK.PaintTab(tab2, true)
	check("PaintTab updates safe-skinned MacroFrameTab2 cleanly", rawget(tab2, "SUIFlat") == nil)
	_G.MacroFrame, _G.MacroFrameTab1, _G.MacroFrameTab2 = oldMF, oldMT1, oldMT2
	flushErrors("Window Skins, world names & Macro tabs")
end

-- History SeasonName, Enemy Spec & Enemy Class grouping, TodaySummary & dropdown cache
do
	local D = StinkieUI_History.Data
	check("SeasonName maps PvP seasons to expansion names",
		D.SeasonName(42, "pvp") == "Midnight S2"
		and D.SeasonName(41, "pvp") == "Midnight S1"
		and D.SeasonName(40, "pvp") == "War Within S3"
		and D.SeasonName(38, "pvp") == "War Within S1"
		and D.SeasonName(17, "mplus") == "Midnight S2"
		and D.SeasonName(99, "pvp") == "Season 99")

	-- History: Group by Enemy Spec & Enemy Class + TodaySummary + summarySeq cache bump
	local oldArch2 = D.Archive()
	D.SetArchive({ v = 1, dict = {}, records = {}, statNames = {} })
	local nowT = time()
	D.AddMatch({ t = nowT - 300, char = "A-R", bracket = "2v2", map = "Nagrand Arena", dur = 120, result = "W",
		rating = 2000, ratingAfter = 2018, me = 1, spec = 265,
		players = {
			{ name = "A-R", team = 0, class = 9, spec = 265 },
			{ name = "Foe1-R", team = 1, class = 5, spec = 256 }, -- Disc Priest
			{ name = "Foe2-R", team = 1, class = 4, spec = 261 }, -- Sub Rogue
		} })
	D.AddMatch({ t = nowT - 90000, char = "A-R", bracket = "2v2", map = "Nagrand Arena", dur = 120, result = "L",
		rating = 2015, ratingAfter = 2000, me = 1, spec = 265,
		players = {
			{ name = "A-R", team = 0, class = 9, spec = 265 },
			{ name = "Foe3-R", team = 1, class = 5, spec = 257 }, -- Holy Priest
		} })
	local seqBefore = D.summarySeq or 0
	D.BuildSummaries()
	check("BuildSummaries bumps summarySeq for dropdown caching", (D.summarySeq or 0) > seqBefore)
	local byClass = D.Group(D.summaries, "enemyClass")
	local priestRow
	for _, r in ipairs(byClass) do if r.key == 5 then priestRow = r end end
	check("Group by enemyClass aggregates all enemy Priest matches (1W-1L)",
		priestRow ~= nil and priestRow.games == 2 and priestRow.w == 1 and priestRow.l == 1)
	local bySpec = D.Group(D.summaries, "enemySpec")
	local discRow
	for _, r in ipairs(bySpec) do if r.key == 256 then discRow = r end end
	check("Group by enemySpec isolates Discipline Priest matches",
		discRow ~= nil and discRow.games == 1 and discRow.w == 1)
	local todaySum = D.TodaySummary(D.summaries, nowT)
	check("TodaySummary counts matches from the last 24 hours and excludes older ones",
		todaySum.games == 1 and todaySum.w == 1 and todaySum.l == 0 and todaySum.net == 18)
	local twentyThreeHoursAgo = D.TodaySummary({ { t = nowT - 82800, result = "W", rating = 2000, ratingAfter = 2012 } }, nowT)
	check("TodaySummary includes matches from 23 hours ago (rolling 24h window)",
		twentyThreeHoursAgo.games == 1 and twentyThreeHoursAgo.net == 12)
	-- Last 24h pill updates when filtering to a single bracket (e.g. Blitz)
	D.AddMatch({ t = nowT - 120, char = "A-R", bracket = "blitz", map = "Arathi Basin", dur = 400, result = "L",
		rating = 2100, ratingAfter = 2088, me = 1, spec = 265,
		players = { { name = "A-R", team = 0, class = 9, spec = 265 } } })
	D.BuildSummaries()
	if not _G.StinkieUI_MatchHistory then H.Toggle() end
	local hwin = _G.StinkieUI_MatchHistory
	H.Refresh()
	local allPill = hwin.todayPill.text:GetText()
	hwin.dropdowns[1].set("blitz")
	local blitzPill = hwin.todayPill.text:GetText()
	hwin.dropdowns[1].set(nil)
	check("Last 24h pill updates to reflect selected bracket filter (all 1W-1L vs Blitz 0W-1L)",
		allPill:find("1W", 1, true) ~= nil and allPill:find("1L", 1, true) ~= nil
		and blitzPill:find("0W", 1, true) ~= nil and blitzPill:find("1L", 1, true) ~= nil)
	D.SetArchive(oldArch2)

	flushErrors("Window Skins, world names, Macro tabs & History enemy class/today")
end

-- Out-of-combat Reminders (Missing Pet, M+/Raid Buffs, Raid Soulstone)
do
	local oldInst = MOCK.instanceType
	local REM = ns.Reminders
	local r = ns.db.misc.reminders
	check("All reminders default off",
		ns.defaults.misc.reminders.missingPet == false
		and ns.defaults.misc.reminders.missingBuffs == false
		and ns.defaults.misc.reminders.soulstoneRaid == false)

	local oldCombat, oldDead, oldMount, oldVeh, oldTaxi, oldExists, oldPetDead, oldClass, oldAuras, oldInstInfo, oldInRaid, oldInGroup, oldNumGrp, oldNumSub, oldConn =
		_G.UnitAffectingCombat, _G.UnitIsDeadOrGhost, _G.IsMounted, _G.UnitInVehicle, _G.UnitOnTaxi,
		_G.UnitExists, _G.UnitIsDead, _G.UnitClass, _G.C_UnitAuras, _G.GetInstanceInfo,
		_G.IsInRaid, _G.IsInGroup, _G.GetNumGroupMembers, _G.GetNumSubgroupMembers, _G.UnitIsConnected

	local inCombat, petUp, curInst, curDiff, curClass = false, false, "party", 23, "WARLOCK"
	local activeAuras = {}
	_G.UnitAffectingCombat = function() return inCombat end
	_G.UnitIsDeadOrGhost = function() return false end
	_G.IsMounted = function() return false end
	_G.UnitInVehicle = function() return false end
	_G.UnitOnTaxi = function() return false end
	_G.UnitExists = function(u) if u == "pet" then return petUp end return u == "player" or u == "party1" or u == "raid1" end
	_G.UnitIsDead = function() return false end
	_G.UnitIsConnected = function() return true end
	_G.UnitClass = function(u)
		if u == "party1" or u == "raid1" then return "Priest", "PRIEST", 5 end
		return curClass, curClass, 9
	end
	_G.C_UnitAuras = {
		GetUnitAuraBySpellID = function(u, id) return activeAuras[u .. ":" .. id] end,
	}
	_G.GetInstanceInfo = function() return "Test", curInst, curDiff end
	MOCK.instanceType = "party"
	_G.IsInRaid = function() return curInst == "raid" end
	_G.IsInGroup = function() return curInst == "party" or curInst == "raid" end
	_G.GetNumGroupMembers = function() return 2 end
	_G.GetNumSubgroupMembers = function() return 1 end

	r.missingPet = true
	check("Missing Pet shows for Warlock without pet in dungeon", REM.ShouldShowMissingPet() == true)
	petUp = true
	check("Missing Pet hides when pet is alive", REM.ShouldShowMissingPet() == false)
	petUp = false
	activeAuras["player:196099"] = { name = "Grimoire of Sacrifice" }
	check("Missing Pet hides with Grimoire of Sacrifice", REM.ShouldShowMissingPet() == false)
	activeAuras["player:196099"] = nil
	MOCK.instanceType = "none"; curInst = "none"
	check("Missing Pet hides in open world", REM.ShouldShowMissingPet() == false)
	MOCK.instanceType = "arena"; curInst = "arena"
	activeAuras["player:32727"] = { name = "Arena Preparation" }
	check("Missing Pet shows before Arena gates open", REM.ShouldShowMissingPet() == true)
	activeAuras["player:32727"] = nil
	check("Missing Pet hides once Arena gates open", REM.ShouldShowMissingPet() == false)

	-- Missing Group Buffs: M+ & Raid ONLY (never Arena or PvP)
	r.missingBuffs = true
	MOCK.instanceType = "arena"; curInst = "arena"; curDiff = 0
	check("Missing Group Buffs never shows in Arena", #REM.MissingGroupBuffs() == 0)
	MOCK.instanceType = "pvp"; curInst = "pvp"
	check("Missing Group Buffs never shows in Battlegrounds", #REM.MissingGroupBuffs() == 0)
	MOCK.instanceType = "party"; curInst = "party"; curDiff = 23 -- Mythic dungeon
	local mb = REM.MissingGroupBuffs()
	check("Missing Group Buffs detects missing Fortitude when Priest is in M+ group",
		#mb == 1 and mb[1].name == "Power Word: Fortitude")
	activeAuras["player:21562"] = { name = "Fortitude" }
	activeAuras["party1:21562"] = { name = "Fortitude" }
	check("Missing Group Buffs clears once everyone has Fortitude", #REM.MissingGroupBuffs() == 0)

	-- Soulstone reminder: Raid ONLY, Warlocks ONLY
	r.soulstoneRaid = true
	MOCK.instanceType = "party"; curInst = "party"; curDiff = 23
	check("Soulstone reminder never shows in Mythic+", REM.ShouldShowSoulstone() == false)
	MOCK.instanceType = "raid"; curInst = "raid"; curDiff = 16
	check("Soulstone reminder shows for Warlock in Raid when nobody has Soulstone", REM.ShouldShowSoulstone() == true)
	activeAuras["raid1:20707"] = { name = "Soulstone" }
	check("Soulstone reminder hides once a raid member has Soulstone", REM.ShouldShowSoulstone() == false)
	activeAuras["raid1:20707"] = nil
	curClass = "MAGE"
	check("Soulstone reminder never shows for non-Warlocks", REM.ShouldShowSoulstone() == false)

	r.missingPet, r.missingBuffs, r.soulstoneRaid = false, false, false
	REM.Update()
	_G.UnitAffectingCombat, _G.UnitIsDeadOrGhost, _G.IsMounted, _G.UnitInVehicle, _G.UnitOnTaxi,
		_G.UnitExists, _G.UnitIsDead, _G.UnitClass, _G.C_UnitAuras, _G.GetInstanceInfo,
		_G.IsInRaid, _G.IsInGroup, _G.GetNumGroupMembers, _G.GetNumSubgroupMembers, _G.UnitIsConnected =
		oldCombat, oldDead, oldMount, oldVeh, oldTaxi, oldExists, oldPetDead, oldClass, oldAuras, oldInstInfo,
		oldInRaid, oldInGroup, oldNumGrp, oldNumSub, oldConn
	MOCK.instanceType = oldInst
	flushErrors("Killing Blow alert & Out-of-combat Reminders")
end

-- 4. Minimap Button Collector
do
	local MM = ns.MinimapSkin
	check("buttonCollector defaults off", ns.defaults.minimap.buttonCollector == false)
	local oldAddOns = _G.C_AddOns
	_G.C_AddOns = setmetatable({ IsAddOnLoaded = function() return false end }, { __index = oldAddOns })
	local fakeAddonBtn = MOCK.NewObj("Button", "LibDBIcon10_FakeAddon", Minimap)
	fakeAddonBtn:SetSize(31, 31)
	fakeAddonBtn:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -5, 5)
	fakeAddonBtn:Show()
	local fakeStinkieBtn = MOCK.NewObj("Button", "StinkieUI_MinimapButton", Minimap)
	fakeStinkieBtn:SetSize(30, 30)
	local oldGetChildren = rawget(Minimap, "GetChildren")
	Minimap.GetChildren = function() return fakeAddonBtn, fakeStinkieBtn end
	check("IsCollectable accepts LibDBIcon buttons and skips StinkieUI_MinimapButton",
		MM.IsCollectable(fakeAddonBtn) == true and MM.IsCollectable(fakeStinkieBtn) == false)
	local oldColl = ns.db.minimap.buttonCollector
	ns.db.minimap.buttonCollector = true
	local nCollected = MM.CollectButtons()
	check("CollectButtons gathers addon minimap buttons into tray",
		nCollected >= 1 and fakeAddonBtn:GetParent() == MM.tray and MM.trayToggle:IsShown())
	ns.db.minimap.buttonCollector = false
	MM.CollectButtons()
	check("Turning off buttonCollector restores buttons back to Minimap",
		fakeAddonBtn:GetParent() == Minimap and not MM.trayToggle:IsShown() and #MM.trayButtons == 0)
	Minimap.GetChildren = oldGetChildren
	ns.db.minimap.buttonCollector = oldColl
	_G.C_AddOns = oldAddOns

	flushErrors("Waypoints, map coords, QoL automation, item level badges & minimap collector")
end

-- Catalyst title centering, Killing Blow sound/volume/size-100, and Reminders page & centering
do
	-- 1. Catalyst (ItemInteractionFrame) title centering
	local oldCat = rawget(_G, "ItemInteractionFrame")
	local cat = MOCK.NewObj("Frame", "ItemInteractionFrame", UIParent)
	cat.TitleContainer = MOCK.NewObj("Frame", nil, cat)
	cat.TitleContainer.TitleText = cat.TitleContainer:CreateFontString(nil, "OVERLAY")
	local catPts = {}
	cat.TitleContainer.ClearAllPoints = function() catPts = {} end
	cat.TitleContainer.SetPoint = function(_, ...) catPts[#catPts + 1] = { ... } end
	rawset(_G, "ItemInteractionFrame", cat)
	local catDef
	for _, d in ipairs(ns.Skins.WINDOWS) do
		if d.key == "itemUpgrade" then catDef = d; break end
	end
	ns.Skins.SkinWindow(catDef)
	check("Catalyst title container is re-anchored symmetrically so title is centered",
		#catPts == 2 and catPts[1][1] == "TOPLEFT" and catPts[1][4] == 28
		and catPts[2][1] == "TOPRIGHT" and catPts[2][4] == -28)
	rawset(_G, "ItemInteractionFrame", oldCat)

	-- 2. Expanded sounds list + RestoreKBVolume safety cleanup
	check("ns.SOUNDS includes fun sounds while keeping Whisper first",
		#ns.SOUNDS >= 15 and ns.SOUNDS[1][1] == "whisper" and ns.SoundKit("levelUp") == 888 and ns.SoundKit("epicLoot") == 31578)
	local AA = ns.ArenaAssist
	local oldSetCVar = C_CVar.SetCVar
	local curVol = "0.25"
	C_CVar.SetCVar = function(k, v) if k == "Sound_MasterVolume" then curVol = tostring(v) end return oldSetCVar(k, v) end
	StinkieUIDB.popVolumeWas = "0.5"
	AA.RestoreKBVolume()
	check("RestoreKBVolume restores original Sound_MasterVolume", tonumber(curVol) == 0.5 and StinkieUIDB.popVolumeWas == nil)
	C_CVar.SetCVar = oldSetCVar

	-- 3. Reminders centering & sizing up to 100 + dedicated Quality of Life > Reminders page
	local REM = ns.Reminders
	local r = ns.db.misc.reminders
	local oldPetSz, oldPetTxtSz, oldSSSz, oldBuffSz = r.missingPetSize, r.missingPetTextStyle.size, r.soulstoneSize, r.missingBuffsSize
	r.missingPetSize = 100
	r.missingPetTextStyle.size = 100
	r.soulstoneSize = 100
	r.missingBuffsSize = 100
	r.missingPet, r.missingBuffs, r.soulstoneRaid = true, true, true
	REM.SetTestMode(true)
	check("Reminders resize cleanly to 100 with matching bounds for CENTER anchoring",
		REM.petFrame:GetHeight() >= 100 and REM.petFrame:GetWidth() > 100
		and REM.ssFrame:GetHeight() >= 100
		and REM.buffFrame:GetHeight() == 100 and REM.buffFrame:GetWidth() == 308)
	REM.SetTestMode(false)
	r.missingPet, r.missingBuffs, r.soulstoneRaid = false, false, false
	r.missingPetSize, r.missingPetTextStyle.size, r.soulstoneSize, r.missingBuffsSize = oldPetSz, oldPetTxtSz, oldSSSz, oldBuffSz
	REM.Update()

	ns.OpenOptionsPage("Quality of Life > Reminders")
	check("Reminders page is registered on misc module, MOVER_PAGE and Options navigation",
		ns.Modules.byPage["Reminders"] == ns.Modules.byId["misc"]
		and ns.MOVER_PAGE.missingPet == "Quality of Life > Reminders"
		and ns.MOVER_PAGE.missingBuffs == "Quality of Life > Reminders"
		and ns.MOVER_PAGE.soulstoneRaid == "Quality of Life > Reminders"
		and ns.Options.SelectPageByName("Quality of Life > Reminders") == true)
	-- 4. Grimoire of Sacrifice talented: never shows Missing Pet; shows "SAC A PET!" until buff 196099 is active
	local oldInst, oldCombat, oldDead, oldMount, oldVeh, oldTaxi, oldExists, oldPetDead, oldClass, oldAuras, oldSB =
		MOCK.instanceType, _G.UnitAffectingCombat, _G.UnitIsDeadOrGhost, _G.IsMounted, _G.UnitInVehicle, _G.UnitOnTaxi,
		_G.UnitExists, _G.UnitIsDead, _G.UnitClass, _G.C_UnitAuras, rawget(_G, "C_SpellBook")
	local sacBuff = nil
	MOCK.instanceType = "party"
	_G.UnitAffectingCombat = function() return false end
	_G.UnitIsDeadOrGhost = function() return false end
	_G.IsMounted = function() return false end
	_G.UnitInVehicle = function() return false end
	_G.UnitOnTaxi = function() return false end
	_G.UnitExists = function() return true end
	_G.UnitIsDead = function() return false end
	_G.UnitClass = function() return "Warlock", "WARLOCK", 9 end
	_G.C_UnitAuras = { GetUnitAuraBySpellID = function(_, id) return (id == 196099) and sacBuff or nil end }
	rawset(_G, "C_SpellBook", { IsSpellKnown = function(id) return id == 108503 end })
	r.missingPet = true
	REM.Update()
	check("Grimoire of Sacrifice talented without buff shows 'SAC A PET!' instead of Missing Pet (even with pet out)",
		REM.NeedsPet() == false and REM.MissingPetMode() == "sac"
		and REM.petFrame:IsShown() and REM.petFrame.text:GetText() == "SAC A PET!")
	sacBuff = { name = "Grimoire of Sacrifice" }
	REM.Update()
	check("Grimoire of Sacrifice talented hides reminder once Sacrifice buff is active",
		REM.MissingPetMode() == nil and not REM.petFrame:IsShown())
	r.missingPet = false
	REM.Update()
	MOCK.instanceType, _G.UnitAffectingCombat, _G.UnitIsDeadOrGhost, _G.IsMounted, _G.UnitInVehicle, _G.UnitOnTaxi,
		_G.UnitExists, _G.UnitIsDead, _G.UnitClass, _G.C_UnitAuras =
		oldInst, oldCombat, oldDead, oldMount, oldVeh, oldTaxi, oldExists, oldPetDead, oldClass, oldAuras
	rawset(_G, "C_SpellBook", oldSB)

	flushErrors("Catalyst title, Killing Blow polish & Reminders page")
end

-- Queue Time & MMR: Current PvP Ratings overlay (all specs & selectable brackets for stream)
do
	local Q = ns.QueueInfo
	local rc = ns.db.queueInfo.ratings
	check("Current ratings overlay defaults off, onlyWhileQueued defaults on, and pvpRatings mover mapped",
		ns.defaults.queueInfo.ratings.enabled == false
		and ns.defaults.queueInfo.ratings.onlyWhileQueued == true
		and ns.MOVER_PAGE.pvpRatings == "PvP > Queue Time & MMR"
		and Q.ratingsHolder ~= nil)

	local oldGetNumSpec, oldCSpec, oldGetPR, oldSpecByID, oldInst, oldSpecRatings, oldLastMMR =
		_G.GetNumSpecializations, _G.C_SpecializationInfo, _G.GetPersonalRatedInfo, _G.GetSpecializationInfoByID, MOCK.instanceType,
		StinkieUIDB.specRatings, StinkieUIDB.lastMMR
	StinkieUIDB.specRatings = {}
	StinkieUIDB.lastMMR = {}
	local curSpecIdx = 1
	local liveRated = { [1] = 2150, [2] = 2480, [4] = 0, [7] = 2390, [9] = 2989 }
	local specDefs = {
		{ 265, "Affliction", 136145 },
		{ 266, "Demonology", 136172 },
		{ 267, "Destruction", 136186 },
	}
	_G.GetNumSpecializations = function() return #specDefs end
	_G.C_SpecializationInfo = {
		GetSpecialization = function() return curSpecIdx end,
		GetSpecializationInfo = function(i)
			local s = specDefs[i]
			if s then return s[1], s[2], "", s[3] end
		end,
	}
	_G.GetSpecializationInfoByID = function(id)
		for _, s in ipairs(specDefs) do if s[1] == id then return s[1], s[2], "", s[3] end end
	end
	_G.GetPersonalRatedInfo = function(idx) return liveRated[idx] or 0 end
	MOCK.instanceType = "none"

	-- Snapshot Affliction, then switch to Demonology with its own ratings
	Q.SnapshotRatings()
	curSpecIdx = 2
	liveRated[7] = 2210
	liveRated[9] = 2640
	Q.SnapshotRatings()

	rc.enabled = true
	rc.showAllSpecs = true
	rc.hideUnrated = true
	rc.blitz, rc.shuffle, rc.arena3v3, rc.arena2v2, rc.rbg = true, true, true, false, false
	local data = Q.ReadRatings(false)
	check("ReadRatings shows both cached Affliction and live Demonology specs plus selected 3v3 bracket (hiding unrated Destruction)",
		#data.specCols == 2 and #data.specRows == 2
		and data.specRows[1].name == "Affliction" and data.specRows[1].vals.blitz == 2989 and data.specRows[1].vals.shuffle == 2390
		and data.specRows[2].name == "Demonology" and data.specRows[2].vals.blitz == 2640 and data.specRows[2].vals.shuffle == 2210
		and #data.charRows == 1 and data.charRows[1].label == "3v3" and data.charRows[1].rating == 2480)

	-- Toggle showAllSpecs off: shows current spec Blitz/Shuffle + 3v3 in single compact list
	rc.showAllSpecs = false
	local curOnly = Q.ReadRatings(false)
	check("With showAllSpecs off, shows only current spec ratings + selected character brackets",
		#curOnly.specRows == 0 and #curOnly.charRows == 3
		and curOnly.charRows[1].rating == 2640 and curOnly.charRows[2].rating == 2210 and curOnly.charRows[3].rating == 2480)

	-- Unchecking Blitz removes Blitz column; checking 2v2 and unplayed RBG shows 2v2 + RBG (0 -> "--")
	rc.onlyWhileQueued = false
	rc.showAllSpecs = true
	rc.blitz = false
	rc.arena2v2 = true
	rc.rbg = true
	Q:UpdateRatings()
	local filtered = Q.ReadRatings(false)
	check("Bracket checkboxes control which columns appear and always show checked unplayed brackets like RBG as 0",
		#filtered.specCols == 1 and filtered.specCols[1].key == "shuffle"
		and #filtered.charRows == 3 and filtered.charRows[3].label == "Rated BG" and filtered.charRows[3].rating == 0
		and Q.ratingsHolder:IsShown())

	-- onlyWhileQueued hides overlay when not queued and shows it once in queue
	local oldMaxBF, oldBFStatus = _G.GetMaxBattlefieldID, _G.GetBattlefieldStatus
	local qState = "none"
	_G.GetMaxBattlefieldID = function() return 1 end
	_G.GetBattlefieldStatus = function() return qState end
	rc.onlyWhileQueued = true
	Q:UpdateRatings()
	check("Ratings overlay hides when onlyWhileQueued is on and not in queue", not Q.ratingsHolder:IsShown())
	qState = "queued"
	Q:UpdateRatings()
	check("Ratings overlay shows when onlyWhileQueued is on and player is queued", Q.ratingsHolder:IsShown())
	rc.onlyWhileQueued = false
	_G.GetMaxBattlefieldID, _G.GetBattlefieldStatus = oldMaxBF, oldBFStatus

	-- Test mode still shows real live ratings (not fake preview numbers) when character has ratings
	Q.testMode = true
	Q:UpdateRatings()
	local foundLive = false
	for _, ch in ipairs(Q.ratingRows) do
		if ch:IsShown() and ch.cells then
			for _, cell in ipairs(ch.cells) do
				if (cell:GetText() or ""):find("2210", 1, true) then foundLive = true end
			end
		end
	end
	check("Ratings overlay keeps showing real live ratings during Test mode instead of fake numbers", foundLive)
	Q.testMode = nil

	-- Show alts' best ratings (Layout 2: unified matching columns, per-rating spec icons)
	local oldSpecFn = _G.GetSpecializationInfoByID
	_G.GetSpecializationInfoByID = function(id)
		if id == 256 then return 256, "Discipline", "", 135940 end
		if id == 257 then return 257, "Holy", "", 135920 end
		return oldSpecFn and oldSpecFn(id)
	end
	StinkieUIDB.specRatings["Altpriest-Area52"] = {
		_name = "Altpriest", _class = "PRIEST",
		_char = { arena3v3 = 2200, arena2v2 = 2100, rbg = 0 },
		[256] = { blitz = 2810, shuffle = 2490 },
		[257] = { blitz = 2500, shuffle = 2550 },
	}
	StinkieUIDB.specRatings["Bankalt-Area52"] = {
		_name = "Bankalt", _class = "WARRIOR",
		_char = { arena3v3 = 0, arena2v2 = 0, rbg = 0 },
	}
	rc.showAlts = true
	rc.blitz, rc.shuffle, rc.arena3v3, rc.arena2v2, rc.rbg = true, true, true, false, false
	rc.hideUnrated = true
	local altView = Q.ReadRatings(false)
	Q:UpdateRatings()
	local altRow
	for _, r in ipairs(Q.ratingRows) do
		if r:IsShown() and (r.label:GetText() or ""):find("Altpriest", 1, true) then altRow = r; break end
	end
	check("showAlts renders unified matching columns with per-rating spec icons (Disc for Blitz, Holy for Shuffle, no icon next to alt name)",
		altView.unified == true and #altView.cols == 3
		and #altView.altRows == 1 and altView.altRows[1].name == "Altpriest"
		and altView.altRows[1].vals.blitz == 2810 and altView.altRows[1].icons.blitz == 135940
		and altView.altRows[1].vals.shuffle == 2550 and altView.altRows[1].icons.shuffle == 135920
		and altView.altRows[1].vals.arena3v3 == 2200
		and altRow ~= nil and not altRow.icon:IsShown()
		and (altRow.cells[1]:GetText() or ""):find("|T135940:", 1, true) ~= nil
		and (altRow.cells[2]:GetText() or ""):find("|T135920:", 1, true) ~= nil)
	_G.GetSpecializationInfoByID = oldSpecFn
	rc.showAlts = false

	-- Top 3 (diamond), #4-12 (gold) and #13-50 (pink) ladder rank colors
	check("TierColorHex uses diamond for Top 3, gold for #4-12, pink for #13-50, and orange for Elite outside Top 50",
		Q.TierColorHex(3100, 1, true) == "a8f4ff"
		and Q.TierColorHex(3020, 3, true) == "a8f4ff"
		and Q.TierColorHex(2948, 4, true) == "ffd700"
		and Q.TierColorHex(2700, 12, true) == "ffd700"
		and Q.TierColorHex(2650, 13, true) == "ff66cc"
		and Q.TierColorHex(2500, 50, true) == "ff66cc"
		and Q.TierColorHex(2450, 51, true) == "ff8822"
		and Q.TierColorHex(2948, 4, false) == "ff8822")

	-- M+/Raid spec detection from Damage Meter specIconID + unique class/role fallback + pet interrupt attribution + History sidebar & CSV export
	do
		local R = ns.MatchRecorder
		local oldCSpec, oldSpecForClass, oldDM, oldEnumT, oldEnumST =
			_G.C_SpecializationInfo, _G.GetSpecializationInfoForClassID, rawget(_G, "C_DamageMeter"), Enum.DamageMeterType, Enum.DamageMeterSessionType
		_G.C_SpecializationInfo = {
			GetNumSpecializationsForClassID = function(cid)
				if cid == 6 then return 3 end -- DK
				if cid == 2 then return 3 end -- Paladin
				if cid == 10 then return 3 end -- Monk
				return 0
			end,
		}
		_G.GetSpecializationInfoForClassID = function(cid, i)
			local t = {
				[6] = { { 250, "Blood", "", 135770, "TANK" }, { 251, "Frost", "", 135773, "DAMAGER" }, { 252, "Unholy", "", 135775, "DAMAGER" } },
				[2] = { { 65, "Holy", "", 135920, "HEALER" }, { 66, "Protection", "", 236264, "TANK" }, { 70, "Retribution", "", 135873, "DAMAGER" } },
				[10] = { { 268, "Brewmaster", "", 608951, "TANK" }, { 270, "Mistweaver", "", 608952, "HEALER" }, { 269, "Windwalker", "", 608953, "DAMAGER" } },
			}
			local row = t[cid] and t[cid][i]
			if row then return row[1], row[2], row[3], row[4], row[5] end
		end
		Enum.DamageMeterType = { DamageDone = 0, HealingDone = 2, Interrupts = 5, Dispels = 6, DamageTaken = 7, Deaths = 9 }
		Enum.DamageMeterSessionType = { Overall = 0, Current = 1 }
		rawset(_G, "C_DamageMeter", {
			GetCombatSessionFromType = function(_, metric)
				if metric == 0 then
					return { combatSources = {
						{ sourceGUID = "g-dk", name = "Dk-Realm", totalAmount = 1000, specIconID = 135773 },
						{ sourceGUID = "g-pal", name = "Pal-Realm", totalAmount = 500 },
					} }
				elseif metric == 5 then
					return { combatSources = {
						{ sourceGUID = "g-pet", name = "Felguard", totalAmount = 7 },
					} }
				end
			end,
		})
		local rec = {
			players = {
				{ name = "Me-Realm", class = 9, spec = 266, role = 8 },
				{ name = "Dk-Realm", class = 6, role = 8 },
				{ name = "Pal-Realm", class = 2, role = 1 },
			},
		}
		R.AttachPvEDamageMeter(rec, { ["g-dk"] = 2, ["g-pal"] = 3, ["g-pet"] = 1 }, nil, 0, { Felguard = 1 })
		check("AttachPvEDamageMeter resolves specs via specIconID (Frost DK), unique class+role fallback (Prot Pal), and merges pet interrupts onto owner",
			rec.players[2].spec == 251 and rec.players[3].spec == 66 and rec.players[1].int == 7)
		_G.C_SpecializationInfo, _G.GetSpecializationInfoForClassID = oldCSpec, oldSpecForClass
		rawset(_G, "C_DamageMeter", oldDM)
		Enum.DamageMeterType, Enum.DamageMeterSessionType = oldEnumT, oldEnumST

		ns.OpenOptionsPage("History")
		local csv, err = R.ExportCSV()
		check("History is a top-level sidebar category and ExportCSV produces header with M+/Raid columns",
			ns.Modules.byPage["History"] == ns.Modules.byId["matchHistory"]
			and ns.Options.SelectPageByName("History") == true
			and err == nil and type(csv) == "string" and csv:find("key_level", 1, true) ~= nil and csv:find("interrupts", 1, true) ~= nil)

		-- Tooltip LFG search badge must skip secret tables in Blitz/PvP without indexing them
		local secretTbl = setmetatable({ __secret = true }, { __index = function() error("attempt to index a secret table value") end })
		local oldLFG = rawget(_G, "C_LFGList")
		rawset(_G, "C_LFGList", { GetSearchResultInfo = function() return secretTbl end })
		local fakeEntry = MOCK.NewObj("Button", nil, UIParent)
		fakeEntry.resultID = 1025
		local okSecret, errSecret = pcall(ns.Tooltip.UpdateLFGSearchEntry, fakeEntry)
		check("UpdateLFGSearchEntry skips secret tables in PvP without erroring", okSecret == true, tostring(errSecret))
		-- Also test a non-secret info table whose activityIDs field is a secret table
		local nestedInfo = { activityIDs = secretTbl }
		rawset(_G, "C_LFGList", { GetSearchResultInfo = function() return nestedInfo end, GetActivityInfoTable = function() return nil end })
		local okNested, errNested = pcall(ns.Tooltip.UpdateLFGSearchEntry, fakeEntry)
		check("UpdateLFGSearchEntry skips secret activityIDs sub-tables in PvP without erroring", okNested == true, tostring(errNested))
		rawset(_G, "C_LFGList", oldLFG)

		-- Font load-screen optimization: RetryFonts skips already-matching FontStrings unless forced
		local probeFS = UIParent:CreateFontString(nil, "OVERLAY")
		ns.SetFont(probeFS, 14, "OUTLINE")
		local setCalls = 0
		local origSet = probeFS.SetFont
		probeFS.SetFont = function(self, ...) setCalls = setCalls + 1; return origSet(self, ...) end
		ns.RetryFonts(false)
		local callsNonForce = setCalls
		ns.RetryFonts(false, true)
		check("RetryFonts skips already-matching FontStrings on load screens and reapplies when forced",
			callsNonForce == 0 and setCalls == 1)

		-- Premade Groups > Dungeons ONLY side tooltip showing your own M+ score & dungeon keys (no per-dungeon score)
		local oldPI, oldCM, oldLFG2 = rawget(_G, "C_PlayerInfo"), rawget(_G, "C_ChallengeMode"), rawget(_G, "C_LFGList")
		rawset(_G, "C_PlayerInfo", {
			GetPlayerMythicPlusRatingSummary = function(u)
				if u == "player" then
					return {
						currentSeasonScore = 3530,
						runs = {
							{ challengeModeID = 901, bestRunLevel = 18, finishedSuccess = true, mapScore = 445 },
							{ challengeModeID = 902, bestRunLevel = 16, finishedSuccess = false, mapScore = 380 },
						},
					}
				end
			end,
		})
		rawset(_G, "C_ChallengeMode", {
			GetMapUIInfo = function(id)
				if id == 901 then return "The Blinding Vale" end
				if id == 902 then return "Windrunner Spire" end
				if id == 903 then return "Skyreach" end
			end,
			GetMapTable = function() return { 901, 902, 903 } end,
		})
		rawset(_G, "C_LFGList", {
			GetSearchResultInfo = function(rid)
				if rid == 1 then return { activityIDs = { 101 } } end -- Dungeons (cat 2)
				if rid == 2 then return { activityIDs = { 102 } } end -- Raids (cat 3)
			end,
			GetActivityInfoTable = function(aid)
				if aid == 101 then return { categoryID = 2, fullName = "The Blinding Vale (Mythic Keystone)" } end
				if aid == 102 then return { categoryID = 3, fullName = "The Voidspire (Heroic)" } end
			end,
		})
		local fakeTT = MOCK.NewObj("Frame", "FakeLFGTT", UIParent)
		ns.Tooltip.AddLFGSearchLines(fakeTT, 1)
		local side = ns.Tooltip.selfMPlusTip
		check("Premade Dungeons listing shows self M+ side tooltip with score, +key only (no per-dungeon score), and highlights hovered dungeon",
			side and side:IsShown()
			and side.score:GetText() == "3530"
			and side.rows[1].name:GetText() == "The Blinding Vale"
			and side.rows[1].hl:IsShown()
			and (side.rows[1].val:GetText() or ""):find("+18", 1, true) ~= nil
			and (side.rows[1].val:GetText() or ""):find("445", 1, true) == nil
			and side.rows[3].name:GetText() == "Skyreach" and side.rows[3].val:GetText():find("-", 1, true) ~= nil)
		-- Non-Dungeons listing (Raid) hides the side tooltip
		ns.Tooltip.AddLFGSearchLines(fakeTT, 2)
		check("Premade Raids listing does not show self M+ side tooltip", not side:IsShown())
		rawset(_G, "C_PlayerInfo", oldPI)
		rawset(_G, "C_ChallengeMode", oldCM)
		rawset(_G, "C_LFGList", oldLFG2)
	end

	-- BGTimers: predicted winner never shows on Capture the Flag maps (Warsong Gulch / Twin Peaks)
	check("BGTimers identifies Warsong Gulch and Twin Peaks as Capture the Flag maps",
		ns.BGTimers.Logic.IsCaptureTheFlagMap("Warsong Gulch") == true
		and ns.BGTimers.Logic.IsCaptureTheFlagMap("Twin Peaks") == true
		and ns.BGTimers.Logic.IsCaptureTheFlagMap("Arathi Basin") == false)

	-- Hide in PvP option hides overlay inside arena/BG when enabled
	rc.hideInPvP = true
	MOCK.instanceType = "pvp"
	Q:UpdateRatings()
	check("Ratings overlay hides in PvP when hideInPvP is enabled", not Q.ratingsHolder:IsShown())
	rc.hideInPvP = false
	Q:UpdateRatings()
	check("Ratings overlay stays visible in PvP for stream viewers when hideInPvP is off", Q.ratingsHolder:IsShown())

	rc.enabled = false
	rc.onlyWhileQueued = true
	rc.blitz, rc.shuffle, rc.arena3v3, rc.arena2v2, rc.rbg = true, true, true, false, false
	Q:UpdateRatings()
	StinkieUIDB.specRatings, StinkieUIDB.lastMMR = oldSpecRatings, oldLastMMR
	_G.GetNumSpecializations, _G.C_SpecializationInfo, _G.GetPersonalRatedInfo, _G.GetSpecializationInfoByID, MOCK.instanceType =
		oldGetNumSpec, oldCSpec, oldGetPR, oldSpecByID, oldInst
	flushErrors("Queue Time & MMR current ratings stream overlay")
end

-- Tooltip: passive Auction House price capture (anti-bait)
do
	local T = ns.Tooltip
	local tc = ns.db.tooltip
	local oldAH = tc.ahPrice
	local oldStore = StinkieUIDB.ahPrices
	local oldCAH = rawget(_G, "C_AuctionHouse")
	local oldCItem = rawget(_G, "C_Item")
	local oldCCont = rawget(_G, "C_Container")
	StinkieUIDB.ahPrices = nil
	tc.ahPrice = true

	-- Anti-bait CleanAHPrice checks
	check("CleanAHPrice skips single thin bait listing far below market wall",
		T.CleanAHPrice({
			{ price = 150000, qty = 2 },   -- 15g x2 bait
			{ price = 349000, qty = 150 }, -- 34g 90s real wall
			{ price = 350000, qty = 500 },
		}) == 349000)

	check("CleanAHPrice skips multiple staggered thin bait tiers",
		T.CleanAHPrice({
			{ price = 100000, qty = 1 },
			{ price = 120000, qty = 2 },
			{ price = 150000, qty = 1 },
			{ price = 350000, qty = 120 },
			{ price = 360000, qty = 300 },
		}) == 350000)

	check("CleanAHPrice keeps legitimate small undercut near market price",
		T.CleanAHPrice({
			{ price = 330000, qty = 5 },
			{ price = 340000, qty = 200 },
			{ price = 350000, qty = 500 },
		}) == 330000)

	check("CleanAHPrice captures real market drop when volume is substantial",
		T.CleanAHPrice({
			{ price = 180000, qty = 200 },
			{ price = 350000, qty = 200 },
		}) == 180000)

	check("CleanAHPrice skips 1-unit bait on small-volume rare item",
		T.CleanAHPrice({
			{ price = 5000000, qty = 1 },
			{ price = 25000000, qty = 3 },
		}) == 25000000)

	check("CleanAHPrice rejects solitary thin bait against recent saved price",
		T.CleanAHPrice({ { price = 100000, qty = 1 } }, 350000, 2) == nil)

	-- Commodity & Item search hooks + browse bait protection
	local commRows = {
		{ unitPrice = 100000, quantity = 1 },   -- bait
		{ unitPrice = 345000, quantity = 180 }, -- real
		{ unitPrice = 350000, quantity = 400 },
	}
	local itemRows = {
		{ buyoutAmount = 2000000, quantity = 1 },  -- bait
		{ buyoutAmount = 12000000, quantity = 1 }, -- real
		{ buyoutAmount = 12500000, quantity = 1 },
		{ buyoutAmount = 13000000, quantity = 1 },
	}
	rawset(_G, "C_AuctionHouse", {
		GetNumCommoditySearchResults = function(id) return id == 210001 and #commRows or 0 end,
		GetCommoditySearchResultInfo = function(id, i) return id == 210001 and commRows[i] or nil end,
		GetNumItemSearchResults = function(key) return key and key.itemID == 210002 and #itemRows or 0 end,
		GetItemSearchResultInfo = function(key, i) return key and key.itemID == 210002 and itemRows[i] or nil end,
		GetBrowseResults = function()
			return {
				{ itemKey = { itemID = 210001 }, minPrice = 100000, totalQuantity = 581 }, -- bait minPrice!
				{ itemKey = { itemID = 210003 }, minPrice = 800000, totalQuantity = 40 },
			}
		end,
	})
	rawset(_G, "C_Item", setmetatable({
		GetItemInfo = function(id)
			if id == 210001 then return "Herb", "item:210001", 2, 1, 1, "", "", 1000, "", 1, 5000 end
			if id == 210002 then return "BoE Ring", "item:210002", 4, 1, 1, "", "", 1, "", 1, 125000 end
			if id == 210003 then return "Flask", "item:210003", 3, 1, 1, "", "", 200, "", 1, 2500 end
		end,
	}, { __index = oldCItem }))

	T.OnCommoditySearch(210001)
	local p1 = T.GetAHPrice(210001)
	check("commodity search stores anti-bait filtered price", p1 == 345000)

	T.OnItemSearch({ itemID = 210002 })
	local p2 = T.GetAHPrice(210002)
	check("non-commodity item search stores anti-bait filtered price per realm", p2 == 12000000)

	T.OnBrowseResults()
	check("browse results do not overwrite fresh detailed commodity price with bait minPrice",
		T.GetAHPrice(210001) == 345000)
	check("browse results passively record unseen items", T.GetAHPrice(210003) == 800000)
	check("CountAHPrices reports total remembered items", T.CountAHPrices() == 3)

	-- Item tooltip line: stacked bag slot shows AH (today) without quantity prefix + stack total and unit price
	local lines = {}
	local fakeOwner = { GetBagID = function() return 0 end, GetID = function() return 1 end }
	rawset(_G, "C_Container", {
		GetContainerItemInfo = function() return { stackCount = 20 } end,
	})
	local fakeItemTT = {
		GetName = function() return "StinkieFakeItemTT" end,
		GetOwner = function() return fakeOwner end,
		AddDoubleLine = function(_, l, r) lines[#lines + 1] = { l, r } end,
	}
	T.AddItemPriceLines(fakeItemTT, 210001)
	check("stacked item tooltip shows AH (today) with stack total and unit price (no Vendor line, no x20)",
		#lines == 1
		and lines[1][1] == "AH (today)"
		and lines[1][2]:find("690g", 1, true) ~= nil
		and lines[1][2]:find("34g 50s ea", 1, true) ~= nil)

	-- Packed-number storage: exact up to AH gold cap, zero strings, and migrates legacy strings on prune
	local today = math.floor(time() / 86400)
	local bigGold = 99999999999 -- 9,999,999g 99s 99c
	local packed = T.PackAHEntry(bigGold, today, true)
	local up, ud, udet = T.ParseAHEntry(packed)
	check("packed AH entry stores numbers without strings and is exact up to gold cap",
		type(StinkieUIDB.ahPrices.c[210001]) == "number"
		and type(packed) == "number" and up == bigGold and ud == today and udet == true)
	StinkieUIDB.ahPrices.c[210098] = "75000:" .. tostring(today - 2) .. ":1"
	StinkieUIDB.ahPrices.c[210099] = "50000:" .. tostring(today - 65) .. ":1"
	local dropped = T.PruneAHPrices(today)
	local mp, md, mdet = T.GetAHPrice(210098)
	check("PruneAHPrices removes >60d entries and migrates recent legacy strings to packed numbers",
		dropped == 1 and T.GetAHPrice(210099) == nil
		and type(StinkieUIDB.ahPrices.c[210098]) == "number" and mp == 75000 and md == today - 2 and mdet == true)

	local cleared = T.ClearAHPrices()
	check("ClearAHPrices wipes saved prices and returns count", cleared == 4 and T.CountAHPrices() == 0)

	-- Current-expansion AH scan (multi-page + AH window button + closing AH stops cleanly)
	do
		local oldAHF = rawget(_G, "AuctionHouseFrame")
		local oldEnum = Enum and Enum.AuctionHouseFilter
		local oldSortEnum = Enum and Enum.AuctionHouseSortOrder
		if Enum then
			Enum.AuctionHouseFilter = {
				CurrentExpansionOnly = 3, PoorQuality = 6, CommonQuality = 7, UncommonQuality = 8,
				RareQuality = 9, EpicQuality = 10, LegendaryQuality = 11, ArtifactQuality = 12,
			}
			Enum.AuctionHouseSortOrder = { Price = 0 }
		end
		rawset(_G, "AuctionHouseFrame", nil)
		check("StartAHScan refuses when Auction House is closed", T.StartAHScan() == false)

		local fakeAH = MOCK.NewObj("Frame", "AuctionHouseFrame", UIParent)
		fakeAH.CloseButton = MOCK.NewObj("Button", nil, fakeAH)
		rawset(_G, "AuctionHouseFrame", fakeAH)
		T.AttachAHScanButton()
		check("AttachAHScanButton attaches Scan AH button to AuctionHouseFrame",
			T.ahScanButton ~= nil and T.ahScanButton:IsShown() and T.ahScanButton.text:GetText() == "Scan AH")

		local sentQuery, moreCount, full = nil, 0, false
		rawset(_G, "C_AuctionHouse", {
			IsThrottledMessageSystemReady = function() return true end,
			SendBrowseQuery = function(q) sentQuery = q end,
			RequestMoreBrowseResults = function() moreCount = moreCount + 1 end,
			HasFullBrowseResults = function() return full end,
			GetBrowseResults = function()
				return { { itemKey = { itemID = 220001 }, minPrice = 420000, totalQuantity = 50 } }
			end,
		})
		check("StartAHScan starts full AH scan with all quality filters and Price sort",
			T.StartAHScan() == true and sentQuery ~= nil
			and #sentQuery.filters == 7 and sentQuery.filters[1] == 6
			and sentQuery.sorts[1] and sentQuery.sorts[1].sortOrder == 0
			and sentQuery.itemClassFilters == nil)
		T.OnBrowseResults()
		check("first browse page records item and requests next page",
			T.GetAHPrice(220001) == 420000 and moreCount == 1 and T.ahScanButton.text:GetText() == "Scan: 1")
		full = true
		T.OnBrowseResults({ { itemKey = { itemID = 220002 }, minPrice = 910000, totalQuantity = 12 } })
		check("final browse page finishes scan and resets button",
			T.GetAHPrice(220002) == 910000 and T.ahScanButton.text:GetText() == "Scan AH")

		if Enum then
			Enum.AuctionHouseFilter = oldEnum
			Enum.AuctionHouseSortOrder = oldSortEnum
		end
		rawset(_G, "AuctionHouseFrame", oldAHF)
		T.ClearAHPrices()
	end

	rawset(_G, "C_AuctionHouse", oldCAH)
	rawset(_G, "C_Item", oldCItem)
	rawset(_G, "C_Container", oldCCont)
	StinkieUIDB.ahPrices = oldStore
	tc.ahPrice = oldAH
	flushErrors("tooltip passive AH prices")
end

-- Idle-loop and event-gating performance checks
do
	-- ArenaAssist ticker sleeps when solo with no active kicks
	local AA = ns.ArenaAssist
	AA.SyncTicker()
	check("ArenaAssist ticker sleeps when solo with no active kicks", not AA.ticker:IsShown())

	-- Arena, BGEnemies, Raid, ActionBars, QuestArrow sleep when idle
	if ns.Arena and ns.Arena.ticker then
		check("Arena ticker sleeps outside arena", not ns.Arena.ticker:IsShown())
	end
	if ns.BGEnemies and ns.BGEnemies.ticker then
		check("BGEnemies ticker sleeps outside battlegrounds", not ns.BGEnemies.ticker:IsShown())
	end
	if ns.Raid and ns.Raid.rangeDriver then
		check("Raid rangeDriver sleeps when solo", not ns.Raid.rangeDriver:IsShown())
	end
	if ns.QuestArrow and ns.QuestArrow.driver then
		ns.QuestArrow.SyncDriver()
		check("QuestArrow driver sleeps when nothing is super-tracked", not ns.QuestArrow.driver:IsShown())
	end
	flushErrors("idle-loop optimizations")
end

-- M+ Teleporter dynamic flyout discovery (Den of Nalorakk / Season 2), delayed description retry, LFG cache,
-- and CombatLog early Mythic+ detection before keystone starts
do
	local TP = ns.MPlusTeleport
	local oldTPOn = ns.db.misc.mplusTeleport.enabled
	local oldFlyout = rawget(_G, "C_Flyout")
	local oldCSpell = rawget(_G, "C_Spell")
	local oldCLFG = rawget(_G, "C_LFGList")
	ns.db.misc.mplusTeleport.enabled = true

	local loaded = false
	local requested = 0
	rawset(_G, "C_Flyout", {
		GetNumFlyouts = function() return 1 end,
		GetFlyoutID = function(i) return i == 1 and 230 or nil end,
		GetFlyoutInfo = function(id) return "Hero's Path: Midnight", "", 1, true end,
		GetFlyoutSlotInfo = function(id, j) return 999888, 999888, true, "Path of the Worthy Aspirant", nil end,
	})
	rawset(_G, "C_Spell", setmetatable({
		GetSpellName = function(sid) return sid == 999888 and "Path of the Worthy Aspirant" or nil end,
		GetSpellTexture = function() return 134400 end,
		GetSpellDescription = function(sid)
			if sid == 999888 and loaded then return "Teleport to the entrance to Den of Nalorakk." end
			return ""
		end,
		RequestLoadSpellData = function(sid) if sid == 999888 then requested = requested + 1; loaded = true end end,
	}, { __index = oldCSpell }))

	local resultAlive = true
	rawset(_G, "C_LFGList", {
		GetSearchResultInfo = function(rid)
			if rid == 777 and resultAlive then return { activityIDs = { 555 } } end
		end,
		GetActivityInfoTable = function(aid)
			if aid == 555 then return { categoryID = 2, isMythicPlusActivity = true, mapID = 2999, fullName = "Den of Nalorakk (Mythic Keystone)" } end
		end,
	})

	-- Cache on application, then search result expires before inviteaccepted, AND spell desc wasn't cached yet
	TP.CacheApplication(777)
	resultAlive = false
	TP.Hide()
	TP.OnJoinedGroup(777)
	check("M+ Teleporter requests uncached flyout spell description when joining Den of Nalorakk",
		requested == 1 and not (TP.frame and TP.frame:IsShown()))
	MOCK.Advance(0.6)
	check("M+ Teleporter retries after spell data loads and pops using cached LFG application",
		TP.frame ~= nil and TP.frame:IsShown() and TP.spellID == 999888)
	TP.Hide()

	-- Midnight Season 2 direct mapID + name lookup, active LFG listing, groupName fallback, and table-shaped C_Flyout
	local oldSB = rawget(_G, "C_SpellBook")
	local oldKnown = rawget(_G, "IsSpellKnown")
	local s2Known = { [1286807] = true, [1286828] = true }
	rawset(_G, "C_SpellBook", {
		IsSpellKnownOrInSpellBook = function(id) return s2Known[id] == true end,
		IsSpellKnown = function(id) return s2Known[id] == true end,
	})
	rawset(_G, "IsSpellKnown", function(id) return s2Known[id] == true end)

	check("Den of Nalorakk (map 2825) maps directly to Path of the Worthy Aspirant (1286807)",
		TP.FindTeleport(2825, "Den of Nalorakk (Mythic Keystone)") == 1286807)
	check("NAME_TELEPORT resolves Den of Nalorakk even when mapID is missing",
		TP.FindTeleport(nil, "Den of Nalorakk (Mythic Keystone)") == 1286807)
	check("NAME_TELEPORT resolves Temple of Sethraliss from freeform group title",
		TP.FindTeleport(nil, "+12 Temple of Sethraliss chill") == 1286828)

	-- Active LFG entry (listing own group) pops once, stays dismissed on duplicate updates, resets on delist
	local activeEntry = { activityIDs = { 801 } }
	rawset(_G, "C_LFGList", {
		GetActiveEntryInfo = function() return activeEntry end,
		GetActivityInfoTable = function(aid)
			if aid == 801 then return { categoryID = 2, isMythicPlusActivity = true, mapID = 2825, fullName = "Den of Nalorakk (Mythic Keystone)" } end
		end,
	})
	TP.OnActiveEntryUpdate(0)
	check("M+ Teleporter pops on LFG_LIST_ACTIVE_ENTRY_UPDATE for Den of Nalorakk",
		TP.frame ~= nil and TP.frame:IsShown() and TP.spellID == 1286807)
	TP.Hide()
	TP.OnActiveEntryUpdate(0)
	check("M+ Teleporter stays dismissed on repeat active-entry updates for same listing",
		not TP.frame:IsShown())
	activeEntry = nil
	TP.OnActiveEntryUpdate(0)
	activeEntry = { activityIDs = { 801 } }
	TP.OnActiveEntryUpdate(0)
	check("M+ Teleporter pops again after delisting and relisting",
		TP.frame:IsShown() and TP.spellID == 1286807)
	TP.Hide()

	-- Joining via LFG_LIST_JOINED_GROUP with expired searchResultID still resolves via groupName
	activeEntry = nil
	TP.OnJoinedGroup(99999, 0, "+10 Den of Nalorakk")
	check("M+ Teleporter falls back to LFG_LIST_JOINED_GROUP groupName when search result expired",
		TP.frame:IsShown() and TP.spellID == 1286807)
	TP.Hide()

	-- Table-shaped C_Flyout returns (and flyout-level isKnown=false) still discover learned slots
	s2Known[1286807] = false
	rawset(_G, "C_Flyout", {
		GetNumFlyouts = function() return 1 end,
		GetFlyoutID = function() return 240 end,
		GetFlyoutInfo = function() return { name = "Hero's Path: Future", numSlots = 1, isKnown = false } end,
		GetFlyoutSlotInfo = function() return { spellID = 777666, overrideSpellID = 0, isKnown = true, spellName = "Path of the Future" } end,
	})
	rawset(_G, "C_Spell", setmetatable({
		GetSpellName = function(sid) return sid == 777666 and "Path of the Future" or nil end,
		GetSpellDescription = function(sid) return sid == 777666 and "Teleport to the entrance of Future Vault." or "" end,
	}, { __index = oldCSpell }))
	check("ForEachFlyoutSpell handles table-shaped C_Flyout returns",
		TP.FindTeleport(nil, "Future Vault (Mythic Keystone)") == 777666)

	-- Invite-accept handshake: GROUP_ROSTER_UPDATE while IsInGroup() is still false must not hide the popup,
	-- and once in group -> leaving group hides it cleanly
	s2Known[1286809] = true
	local oldInGroup = IsInGroup
	local inGrp = false
	IsInGroup = function() return inGrp end
	rawset(_G, "C_LFGList", {
		GetSearchResultInfo = function(rid) if rid == 900 then return { activityIDs = { 809 } } end end,
		GetActivityInfoTable = function(aid)
			if aid == 809 then return { categoryID = 2, isMythicPlusActivity = true, mapID = 2813, fullName = "Murder Row (Mythic Keystone)" } end
		end,
	})
	TP.OnJoinedGroup(900, 0)
	check("Murder Row popup opens on inviteaccepted before IsInGroup flips true",
		TP.frame:IsShown() and TP.spellID == 1286809)
	MOCK.Fire("GROUP_ROSTER_UPDATE")
	check("GROUP_ROSTER_UPDATE while IsInGroup is still false does not prematurely hide popup",
		TP.frame:IsShown())
	inGrp = true
	MOCK.Fire("GROUP_ROSTER_UPDATE")
	check("popup stays shown once in group", TP.frame:IsShown())
	inGrp = false
	MOCK.Fire("GROUP_ROSTER_UPDATE")
	check("leaving group after joining hides M+ teleport popup", not TP.frame:IsShown() and TP.lastHideReason == "leftGroup")
	-- Clicking X remembers user dismissal so repeat events for the same group don't re-open it
	TP.OnJoinedGroup(900, 0)
	TP.Hide("close")
	TP.OnJoinedGroup(900, 0)
	check("clicking X keeps popup dismissed for the same group", not TP.frame:IsShown())
	IsInGroup = oldInGroup

	-- Chat Copy: strip Battle.net |K...|k tokens that blank WoW's EditBox:SetText
	if ns.Chat and ns.Chat.Plain then
		local bnet = "|cff00fff6|HBNplayer:|Kq42|k:123:0:BN_WHISPER:|Kq42|k|h[|Kq42|k]|h whispers: hi|r"
		local cleaned = ns.Chat.Plain(bnet)
		check("Chat.Plain strips Battle.net |K...|k tokens completely",
			not cleaned:find("|K", 1, true) and not cleaned:find("|k", 1, true) and cleaned:find("whispers: hi", 1, true) ~= nil,
			cleaned)
	end

	rawset(_G, "C_SpellBook", oldSB)
	rawset(_G, "IsSpellKnown", oldKnown)
	rawset(_G, "C_Flyout", oldFlyout)
	rawset(_G, "C_Spell", oldCSpell)
	rawset(_G, "C_LFGList", oldCLFG)
	ns.db.misc.mplusTeleport.enabled = oldTPOn

	-- CombatLog early Mythic+ zone-in detection when GetInstanceInfo diff is still 0 but dungeon diff is Mythic (23)
	local CL = ns.CombatLog
	local oldInst, oldGetInst, oldGetDD, oldCM = MOCK.instanceType, GetInstanceInfo, rawget(_G, "GetDungeonDifficultyID"), rawget(_G, "C_ChallengeMode")
	MOCK.instanceType = "party"
	GetInstanceInfo = function() return "Den of Nalorakk", "party", 0, "", 5, 0, false, 2999 end
	rawset(_G, "GetDungeonDifficultyID", function() return 23 end)
	rawset(_G, "C_ChallengeMode", { IsChallengeModeActive = function() return false end, HasSlottedKeystone = function() return false end })
	check("CombatLog detects Mythic+ on zone-in even before GetInstanceInfo settles difficultyID",
		CL.MatchType() == "mplus")
	GetInstanceInfo = function() return "Den of Nalorakk", "party", 2, "Heroic", 5, 0, false, 2999 end
	check("CombatLog still treats Heroic dungeon (diff 2) as regular dungeon, not mplus",
		CL.MatchType() == "dungeon")
	check("PvE sidebar & Combat Indicator move update MOVER_PAGE and Modules.byPage",
		ns.MOVER_PAGE.mplusTeleport == "PvE > Mythic+"
		and ns.MOVER_PAGE.combatIcon == "Quality of Life > Combat Indicator"
		and ns.MOVER_PAGE.combatText == "Quality of Life > Combat Indicator"
		and ns.Modules.byPage["Mythic+"] == ns.Modules.byId.misc
		and ns.Modules.byPage["Boss Warnings"] == ns.Modules.byId.bossWarnings)

	-- Enemy nameplate Show level: Off / NPCs only / All
	do
		local NP = ns.Nameplates
		local nc = ns.db.nameplates
		local oldSL, oldNPC = nc.showLevel, nc.showLevelNPCOnly
		local oldUIP = UnitIsPlayer
		UnitIsPlayer = function(u) return u == "nameplate1" end
		local enemyPlayer = { friendly = false, unit = "nameplate1" }
		local enemyNPC = { friendly = false, unit = "nameplate2" }
		nc.showLevel, nc.showLevelNPCOnly = true, false
		check("Show level = All shows on both enemy players and NPCs",
			NP.ShouldShowLevel(enemyPlayer) == true and NP.ShouldShowLevel(enemyNPC) == true)
		nc.showLevel, nc.showLevelNPCOnly = true, true
		check("Show level = NPCs only shows on NPCs and hides on enemy players",
			NP.ShouldShowLevel(enemyPlayer) == false and NP.ShouldShowLevel(enemyNPC) == true)
		nc.showLevel, nc.showLevelNPCOnly = false, false
		check("Show level = Off hides on both",
			NP.ShouldShowLevel(enemyPlayer) == false and NP.ShouldShowLevel(enemyNPC) == false)

		-- Target frame Show level: Off / NPCs only / All (dynamically updates when switching targets)
		local UF = ns.UF
		local tf = UF.frames and UF.frames.target
		if tf then
			local tc = ns.db.units.target
			local oldTSL, oldTNPC = tc.showLevel, tc.showLevelNPCOnly
			tc.showLevel, tc.showLevelNPCOnly = true, true
			UF.Layout(tf, tc)
			UnitIsPlayer = function() return true end
			UF.UpdateLevel(tf)
			check("Target frame NPCs only hides level on player target", not tf.Level:IsShown())
			UnitIsPlayer = function() return false end
			local oldUL, oldGCDC = UnitLevel, GetCreatureDifficultyColor
			local r, g, b
			local oldSTC = tf.Level.SetTextColor
			tf.Level.SetTextColor = function(self, cr, cg, cb) r, g, b = cr, cg, cb; oldSTC(self, cr, cg, cb) end
			UnitLevel = function() return 80 end
			GetCreatureDifficultyColor = function() return { r = 1, g = 0.82, b = 0 } end
			UF.UpdateLevel(tf)
			check("Target frame NPCs only shows level on NPC target with nameplate difficulty color",
				tf.Level:IsShown() and r == 1 and g == 0.82 and b == 0)
			UnitLevel = function() return -1 end
			UF.UpdateLevel(tf)
			check("Target frame ?? boss level uses nameplate red color",
				tf.Level:GetText() == "??" and r == 1 and g == 0.2 and b == 0.2)
			tf.Level.SetTextColor = oldSTC
			UnitLevel, GetCreatureDifficultyColor = oldUL, oldGCDC
			tc.showLevel, tc.showLevelNPCOnly = oldTSL, oldTNPC
			UF.Layout(tf, tc)
		end

		UnitIsPlayer = oldUIP
		nc.showLevel, nc.showLevelNPCOnly = oldSL, oldNPC
	end

	-- Health text number precision options (1M / 1.2M / 1,245,678)
	do
		check("FormatHealthNumber decimal shows consistent 1 decimal across B, M, and K including .0",
			ns.FormatHealthNumber(1000000, "decimal") == "1.0M"
			and ns.FormatHealthNumber(1040000, "decimal") == "1.0M"
			and ns.FormatHealthNumber(1245678, "decimal") == "1.2M"
			and ns.FormatHealthNumber(1290000, "decimal") == "1.3M"
			and ns.FormatHealthNumber(993000, "decimal") == "993.0K"
			and ns.FormatHealthNumber(993400, "decimal") == "993.4K"
			and ns.FormatHealthNumber(42500, "decimal") == "42.5K"
			and ns.FormatHealthNumber(850, "decimal") == "850")
		check("FormatHealthNumber maps legacy thousands setting cleanly to decimal",
			ns.FormatHealthNumber(1245678, "thousands") == "1.2M"
			and ns.FormatHealthNumber(993400, "thousands") == "993.4K")
		check("FormatHealthNumber exact formats full number with commas",
			ns.FormatHealthNumber(990231, "exact") == "990,231"
			and ns.FormatHealthNumber(1245678, "exact") == "1,245,678")
		-- Verify Midnight 12.x options table { config = CreateAbbreviateConfig(spec) } path
		local oldCAC, oldAN = _G.CreateAbbreviateConfig, _G.AbbreviateNumbers
		local seenWrapped = false
		_G.CreateAbbreviateConfig = function(spec) return { _spec = spec } end
		_G.AbbreviateNumbers = function(val, opts)
			if type(opts) == "table" and type(opts.config) == "table" and type(opts.config._spec) == "table" then
				seenWrapped = true
				for _, b in ipairs(opts.config._spec) do
					if val >= b.breakpoint then
						local v = math.floor(val / b.significandDivisor + 0.5) / b.fractionDivisor
						return b.fractionDivisor > 1 and string.format("%.1f%s", v, b.abbreviation) or (tostring(math.floor(v + 0.5)) .. b.abbreviation)
					end
				end
			end
			return oldAN(val)
		end
		ns.ResetHealthAbbrevCache()
		check("FormatHealthNumber passes { config = cfg } options table to AbbreviateNumbers and keeps .0 on even values",
			ns.FormatHealthNumber(993400, "decimal") == "993.4K"
			and ns.FormatHealthNumber(1000000, "decimal") == "1.0M"
			and seenWrapped == true)
		-- Verify secret values pass straight through without touching the returned secret string,
		-- and comma-decimal locales ("1,2M") still honor the options table probe.
		local secretOut = { __secret = true }
		_G.AbbreviateNumbers = function(val, opts)
			if type(opts) == "table" and type(opts.config) == "table" then
				if val == 1245678 then return "1,2M" end
				if issecretvalue(val) then return secretOut end
				return "1M"
			end
			return oldAN(val)
		end
		ns.ResetHealthAbbrevCache()
		check("FormatHealthNumber honors comma-decimal locales and passes secret strings through untouched",
			ns.FormatHealthNumber(1000000, "decimal") == "1.0M"
			and ns.FormatHealthNumber({ __secret = true }, "decimal") == secretOut)
		_G.CreateAbbreviateConfig, _G.AbbreviateNumbers = oldCAC, oldAN
		ns.ResetHealthAbbrevCache()
		local oldUH = UnitHealth
		UnitHealth = function() return 993400 end
		check("FormatHealth passes precision through for current and both modes",
			ns.FormatHealth("player", "current", "exact") == "993,400"
			and ns.FormatHealth("player", "both", "decimal"):find("993.4K", 1, true) ~= nil)
		UnitHealth = oldUH
	end

	-- Warlock Grimoire: Imp Lord magic dispel support (Party, Raid, Player, BG Allies)
	do
		local oldUC = UnitClass
		local oldSB = rawget(_G, "C_SpellBook")
		local oldSpell = rawget(_G, "C_Spell")
		local oldCT = rawget(_G, "C_ClassTalents")
		local oldTr = rawget(_G, "C_Traits")

		-- Default mock Warlock without Imp Lord
		rawset(_G, "C_SpellBook", { IsSpellKnownOrInSpellBook = function() return false end, IsSpellKnown = function() return false end })
		rawset(_G, "C_Spell", { GetSpellInfo = function() return nil end, GetSpellName = function() return nil end })
		rawset(_G, "C_ClassTalents", nil)
		check("HasImpLord false when not talented", ns.HasImpLord() == false)
		local f0, c0 = ns.DispelFilterSpec(false)
		local f0cc, c0cc = ns.DispelFilterSpec(true)
		check("DispelFilterSpec uses RAID_PLAYER_DISPELLABLE without Imp Lord",
			f0 == "HARMFUL|RAID_PLAYER_DISPELLABLE" and c0 == nil
			and f0cc == "HARMFUL|RAID_PLAYER_DISPELLABLE|!CROWD_CONTROL" and c0cc == nil)

		-- Warlock WITH Grimoire: Imp Lord (1276452) known in spellbook
		rawset(_G, "C_SpellBook", {
			IsSpellKnownOrInSpellBook = function(id) return id == 1276452 end,
			IsSpellKnown = function(id) return id == 1276452 end,
		})
		check("HasImpLord true on Warlock when 1276452 is known", ns.HasImpLord() == true)
		local f1, c1 = ns.DispelFilterSpec(false)
		local f1cc, c1cc = ns.DispelFilterSpec(true)
		local of1, oc1 = ns.OtherDebuffFilterSpec()
		check("DispelFilterSpec switches to HARMFUL + Magic candidate filter with Imp Lord",
			f1 == "HARMFUL" and c1 and c1.includeDispelTypes and c1.includeDispelTypes.Magic == true
			and f1cc == "HARMFUL|!CROWD_CONTROL" and c1cc and c1cc.includeDispelTypes and c1cc.includeDispelTypes.Magic == true)
		check("OtherDebuffFilterSpec excludes Magic when Imp Lord is active",
			of1 == "HARMFUL|!CROWD_CONTROL" and oc1 and oc1.excludeDispelTypes and oc1.excludeDispelTypes.Magic == true)

		-- Non-Warlock never triggers Imp Lord even if spell check returned true
		UnitClass = function() return "Priest", "PRIEST", 5 end
		check("HasImpLord false for non-Warlock", ns.HasImpLord() == false)
		UnitClass = oldUC

		-- Fallback via active C_Traits talent tree node
		rawset(_G, "C_SpellBook", { IsSpellKnownOrInSpellBook = function() return false end, IsSpellKnown = function() return false end })
		rawset(_G, "C_ClassTalents", { GetActiveConfigID = function() return 42 end })
		rawset(_G, "C_Traits", {
			GetConfigInfo = function() return { treeIDs = { 1 } } end,
			GetTreeNodes = function() return { 100 } end,
			GetNodeInfo = function() return { ranksPurchased = 1, activeEntry = { entryID = 200 } } end,
			GetEntryInfo = function() return { definitionID = 300 } end,
			GetDefinitionInfo = function() return { spellID = 1276452 } end,
		})
		ns.RefreshDispelFilters()
		check("HasImpLord detects active Grimoire: Imp Lord talent via C_Traits fallback", ns.HasImpLord() == true)

		-- Singe Magic left behind after Grimoire: Imp Lord expires (override or Command Demon spell)
		rawset(_G, "C_ClassTalents", nil)
		rawset(_G, "C_SpellBook", {
			IsSpellKnownOrInSpellBook = function(id) return id == 119905 end,
			IsSpellKnown = function(id) return id == 119905 end,
		})
		check("HasImpLord stays true when Singe Magic (119905) is available after Imp Lord expires", ns.HasImpLord() == true)
		rawset(_G, "C_SpellBook", {
			IsSpellKnownOrInSpellBook = function(id) return id == 999888 end,
			IsSpellKnown = function(id) return id == 999888 end,
		})
		rawset(_G, "C_Spell", {
			GetOverrideSpell = function(id) return id == 1276452 and 999888 or id end,
			GetSpellInfo = function() return nil end,
			GetSpellName = function() return nil end,
		})
		check("HasImpLord detects Singe Magic override of 1276452", ns.HasImpLord() == true)

		-- Restore C_Traits for live toggle checks (Party + BG Allies + Target isolation).
		-- First revert containers to untalented state so SetAuraGroupFilter's no-op cache
		-- actually sees the untalented -> talented transition when the spies are installed.
		rawset(_G, "C_SpellBook", { IsSpellKnownOrInSpellBook = function() return false end, IsSpellKnown = function() return false end })
		rawset(_G, "C_Spell", { GetSpellInfo = function() return nil end, GetSpellName = function() return nil end })
		rawset(_G, "C_ClassTalents", nil)
		ns.RefreshDispelFilters(true)
		rawset(_G, "C_ClassTalents", { GetActiveConfigID = function() return 42 end })

		-- Live talent toggle updates Party & BG Ally dispel containers without /reload, leaves Target/Focus untouched
		local pf = ns.Party and ns.Party.frames and ns.Party.frames[1]
		local bga = ns.BGEnemies and ns.BGEnemies.allies and ns.BGEnemies.allies.rows and ns.BGEnemies.allies.rows[1]
		local tf = ns.UF and ns.UF.frames and ns.UF.frames.target
		if pf and pf.DispelBorder and pf.DispelIcons then
			local bFilter, bCand, iFilter, iCand, bgFilter, bgCand, tFilter
			local oldBF, oldBC = pf.DispelBorder.SetAuraGroupFilterString, pf.DispelBorder.SetAuraGroupCandidateFilters
			local oldIF, oldIC = pf.DispelIcons.SetAuraGroupFilterString, pf.DispelIcons.SetAuraGroupCandidateFilters
			local oldBGF, oldBGC = bga and bga.DispelBorder and bga.DispelBorder.SetAuraGroupFilterString, bga and bga.DispelBorder and bga.DispelBorder.SetAuraGroupCandidateFilters
			local oldTF = tf and tf.DispelBorder and tf.DispelBorder.SetAuraGroupFilterString
			pf.DispelBorder.SetAuraGroupFilterString = function(_, _, flt) bFilter = flt end
			pf.DispelBorder.SetAuraGroupCandidateFilters = function(_, _, cnd) bCand = cnd end
			pf.DispelIcons.SetAuraGroupFilterString = function(_, _, flt) iFilter = flt end
			pf.DispelIcons.SetAuraGroupCandidateFilters = function(_, _, cnd) iCand = cnd end
			if bga and bga.DispelBorder then
				bga.DispelBorder.SetAuraGroupFilterString = function(_, _, flt) bgFilter = flt end
				bga.DispelBorder.SetAuraGroupCandidateFilters = function(_, _, cnd) bgCand = cnd end
			end
			if tf and tf.DispelBorder then
				tf.DispelBorder.SetAuraGroupFilterString = function(_, _, flt) tFilter = flt end
			end
			ns.RefreshDispelFilters(true)
			check("RefreshDispelFilters updates Party & BG Ally border/icons to Magic when Imp Lord talented",
				bFilter == "HARMFUL" and bCand and bCand.includeDispelTypes and bCand.includeDispelTypes.Magic == true
				and iFilter == "HARMFUL|!CROWD_CONTROL" and iCand and iCand.includeDispelTypes and iCand.includeDispelTypes.Magic == true
				and (not bga or (bgFilter == "HARMFUL" and bgCand and bgCand.includeDispelTypes and bgCand.includeDispelTypes.Magic == true)))
			check("RefreshDispelFilters does not alter enemy-capable Target dispel border", tFilter == nil)

			-- Untalent Imp Lord -> reverts cleanly to RAID_PLAYER_DISPELLABLE
			rawset(_G, "C_ClassTalents", nil)
			ns.RefreshDispelFilters()
			check("RefreshDispelFilters reverts Party & BG Ally border/icons when Imp Lord is untalented",
				bFilter == "HARMFUL|RAID_PLAYER_DISPELLABLE" and bCand == nil
				and iFilter == "HARMFUL|RAID_PLAYER_DISPELLABLE|!CROWD_CONTROL" and iCand == nil
				and (not bga or (bgFilter == "HARMFUL|RAID_PLAYER_DISPELLABLE" and bgCand == nil)))

			pf.DispelBorder.SetAuraGroupFilterString, pf.DispelBorder.SetAuraGroupCandidateFilters = oldBF, oldBC
			pf.DispelIcons.SetAuraGroupFilterString, pf.DispelIcons.SetAuraGroupCandidateFilters = oldIF, oldIC
			if bga and bga.DispelBorder then
				bga.DispelBorder.SetAuraGroupFilterString, bga.DispelBorder.SetAuraGroupCandidateFilters = oldBGF, oldBGC
			end
			if tf and tf.DispelBorder then tf.DispelBorder.SetAuraGroupFilterString = oldTF end
		end

		UnitClass = oldUC
		rawset(_G, "C_SpellBook", oldSB)
		rawset(_G, "C_Spell", oldSpell)
		rawset(_G, "C_ClassTalents", oldCT)
		rawset(_G, "C_Traits", oldTr)
		ns.RefreshDispelFilters(true)
		SlashCmdList.STINKIEUI("dispel")
	end

	-- M+ side tooltip ++ / +++ chest upgrade indicators
	do
		local TT = ns.Tooltip
		check("KeystoneUpgrades computes +3, +2, +1, and overtime from duration vs par timer",
			TT.KeystoneUpgrades(1080, 1800) == 3
			and TT.KeystoneUpgrades(1440, 1800) == 2
			and TT.KeystoneUpgrades(1790, 1800) == 1
			and TT.KeystoneUpgrades(1850, 1800) == 0)
		check("FormatRunRight formats +, ++, +++ and depleted keys",
			TT.FormatRunRight(17, true, 1):find("+17", 1, true) ~= nil and TT.FormatRunRight(17, true, 1):find("++", 1, true) == nil
			and TT.FormatRunRight(17, true, 2):find("++17", 1, true) ~= nil and TT.FormatRunRight(17, true, 2):find("+++", 1, true) == nil
			and TT.FormatRunRight(17, true, 3):find("+++17", 1, true) ~= nil
			and TT.FormatRunRight(17, false, 3):find("+17", 1, true) ~= nil and TT.FormatRunRight(17, false, 3):find("(dep)", 1, true) ~= nil)

		local oldPI, oldMP, oldCM2 = rawget(_G, "C_PlayerInfo"), rawget(_G, "C_MythicPlus"), rawget(_G, "C_ChallengeMode")
		rawset(_G, "C_PlayerInfo", {
			GetPlayerMythicPlusRatingSummary = function()
				return {
					currentSeasonScore = 3520,
					runs = {
						{ challengeModeID = 9001, bestRunLevel = 18, finishedSuccess = true, mapScore = 450 },
						{ challengeModeID = 9002, bestRunLevel = 17, finishedSuccess = true, mapScore = 440 },
						{ challengeModeID = 9003, bestRunLevel = 16, finishedSuccess = true, mapScore = 420 },
					},
				}
			end,
		})
		rawset(_G, "C_ChallengeMode", {
			GetMapUIInfo = function(id)
				local names = { [9001] = "Test Dungeon A", [9002] = "Test Dungeon B", [9003] = "Test Dungeon C" }
				return names[id], id, 1800
			end,
			GetMapTable = function() return { 9001, 9002, 9003 } end,
		})
		rawset(_G, "C_MythicPlus", {
			GetSeasonBestForMap = function(id)
				if id == 9001 then return { level = 18, durationSec = 1000 } end -- +++
				if id == 9002 then return { level = 17, durationSec = 1350 } end -- ++
				if id == 9003 then return { level = 16, durationSec = 1700 } end -- +
			end,
		})
		local data = TT.BuildPlayerMPlus("player")
		check("BuildPlayerMPlus attaches +3 / +2 / +1 upgrades for player season best runs",
			data and #data.runs == 3
			and data.runs[1].upgrades == 3
			and data.runs[2].upgrades == 2
			and data.runs[3].upgrades == 1)
		local fakeTT = MOCK.NewObj("GameTooltip", nil, UIParent)
		TT.ShowSelfMPlusSide(fakeTT, { fullName = "Test Dungeon B" })
		check("ShowSelfMPlusSide displays +++18, ++17, +16 on side tooltip rows",
			TT.selfMPlusTip and TT.selfMPlusTip.rows[1].val:GetText():find("+++18", 1, true) ~= nil
			and TT.selfMPlusTip.rows[2].val:GetText():find("++17", 1, true) ~= nil
			and TT.selfMPlusTip.rows[3].val:GetText():find("+16", 1, true) ~= nil
			and TT.selfMPlusTip.rows[3].val:GetText():find("++", 1, true) == nil)
		TT.HideSelfMPlusSide()
		rawset(_G, "C_PlayerInfo", oldPI)
		rawset(_G, "C_MythicPlus", oldMP)
		rawset(_G, "C_ChallengeMode", oldCM2)
	end

	-- Nameplate raid marker drops down when healer and spec icons are hidden
	do
		local NP = ns.Nameplates
		local plate = MOCK.NewObj("Frame", nil, UIParent)
		local oldGet = C_NamePlate.GetNamePlateForUnit
		rawset(C_NamePlate, "GetNamePlateForUnit", function(u) if u == "nameplate99" then return plate end end)
		NP.SetupPlate("nameplate99")
		local pf = plate.SUIFrame
		check("Nameplate marker test plate built", pf ~= nil)
		local mRel, mY
		local oldSet = pf.Marker.SetPoint
		pf.Marker.SetPoint = function(_, _, rel, _, _, y) mRel, mY = rel, y end
		pf.slotRel, pf.slotBaseY = pf.HealthFrame, 28
		pf.markerFriendly, pf.markerNameInBar, pf.markerFontSize = false, true, 10
		pf.specCentered, pf.crossAbove = true, true

		-- 1) Both spec + healer shown: marker sits above Healer
		pf.SpecIcon:Show(); pf.Healer:Show(); pf.SecretRoles:Hide()
		pf.markerRel, pf.markerY = nil, nil
		NP.PlaceMarker(pf)
		check("Nameplate marker stacks above Healer when both healer and spec icons show",
			mRel == pf.Healer and mY == 2)

		-- 2) Only centered spec shown (DPS player): marker drops down onto SpecIcon
		pf.Healer:Hide(); pf.SpecIcon:Show()
		NP.PlaceMarker(pf)
		check("Nameplate marker drops to SpecIcon when healer icon is hidden",
			mRel == pf.SpecIcon and mY == 2)

		-- 3) Neither healer nor spec shown (mob): marker drops right above the bar (no aura-row gap)
		pf.SpecIcon:Hide(); pf.Healer:Hide(); pf.SecretRoles:Hide()
		NP.PlaceMarker(pf)
		check("Nameplate marker drops right above mob bar when neither healer nor spec icon shows",
			mRel == pf.HealthFrame and mY == 3 + NP.BorderReach(pf))

		-- 4) Secret healer role shown (arena/BG): marker stays above Healer
		pf.SecretRoles:Show()
		NP.PlaceMarker(pf)
		check("Nameplate marker stays above Healer when SecretRoles is active",
			mRel == pf.Healer and mY == 2)

		pf.Marker.SetPoint = oldSet
		rawset(C_NamePlate, "GetNamePlateForUnit", oldGet)
	end

	-- Raid target marker option on Unit Frames (player, target, focus, etc.)
	do
		local UF = ns.UF
		local tf = UF.frames.target
		local tc = ns.db.units.target
		check("Unit frame has Marker texture and defaults to off",
			tf and tf.Marker ~= nil and tc.marker == false and tc.markerSize == 18 and tc.markerAnchor == "TOP")
		local oldM, oldS, oldA, oldX, oldY = tc.marker, tc.markerSize, tc.markerAnchor, tc.markerX, tc.markerY
		local oldIdx, oldTex, oldUE = GetRaidTargetIndex, SetRaidTargetIconTexture, UnitExists
		local gotIdx
		UnitExists = function() return true end
		GetRaidTargetIndex = function() return 8 end
		SetRaidTargetIconTexture = function(_, i) gotIdx = i end
		local p, rel, rp, x, y
		local oldSP = tf.Marker.SetPoint
		tf.Marker.SetPoint = function(_, a1, a2, a3, a4, a5) p, rel, rp, x, y = a1, a2, a3, a4, a5 end
		tc.marker, tc.markerSize, tc.markerAnchor, tc.markerX, tc.markerY = true, 26, "LEFT", -6, 4
		UF:Refresh()
		tf.Marker.SetPoint = oldSP
		check("Target frame raid icon applies size, anchor, offsets and shows when marked",
			tf.Marker:IsShown() and gotIdx == 8 and tf.Marker:GetWidth() == 26
			and p == "CENTER" and rel == tf and rp == "LEFT" and x == -6 and y == 4)
		tc.marker = false
		UF:Refresh()
		check("Target frame raid icon hides when disabled", not tf.Marker:IsShown())
		tc.marker, tc.markerSize, tc.markerAnchor, tc.markerX, tc.markerY = oldM, oldS, oldA, oldX, oldY
		GetRaidTargetIndex, SetRaidTargetIconTexture, UnitExists = oldIdx, oldTex, oldUE
		UF:Refresh()
	end

	-- Achievement & Alert Toast skins, previews, and auto-screenshot
	do
		local SK, sc = ns.Skins, ns.db.skins
		check("Toast skin defaults: toasts on, larger default scale, auto-screenshot off",
			sc.achievementToasts == true and sc.otherToasts == true and sc.toastScale == 1.25
			and sc.achievementScreenshot == false and sc.achievementScreenshotFoSOnly == false)

		local oldCat, oldCatInfo, oldAch = _G.GetAchievementCategory, _G.GetCategoryInfo, _G.GetAchievementInfo
		_G.GetAchievementCategory = function(id) return id == 9901 and 15270 or 95 end
		_G.GetCategoryInfo = function(cat) return "PvP", cat == 15270 and 81 or -1 end
		check("IsFeatOfStrength detects FoS category 15270 and 0-point fallback",
			SK.IsFeatOfStrength(9901, 0) == true and SK.IsFeatOfStrength(9902, 10) == false and SK.IsFeatOfStrength(9902, 0) == true)

		-- Preview toasts build and display cleanly (bright full-card flash + shine sweep, no expand/stars)
		local p1 = SK.PreviewToast("achievement")
		check("PreviewToast achievement", p1 and p1.card.kicker:GetText() == "ACHIEVEMENT EARNED"
			and p1.card.title:GetText() == "Accomplished Angler"
			and p1.card.sub:GetText() == "Reward: Title: Salty"
			and p1.card.badgeText:GetText() == "25" and p1.card.flashHolder:IsShown()
			and p1.card.expandHolder == nil and p1.card.sparkleAGs == nil)
		local p2 = SK.PreviewToast("fos")
		check("PreviewToast fos uses FoS crest icon instead of text",
			p2 and p2.card.kicker:GetText() == "FEAT OF STRENGTH"
			and p2.card.title:GetText() == "Strategist: Midnight Season 2"
			and p2.card.badgeIcon:IsShown() and not p2.card.badgeText:IsShown())
		local p3 = SK.PreviewToast("guild")
		check("PreviewToast guild", p3 and p3.card.kicker:GetText() == "GUILD ACHIEVEMENT")
		local p4 = SK.PreviewToast("loot")
		check("PreviewToast loot has clean subdued flash (no expanding glow)",
			p4 and p4.card.kicker:GetText() == "YOU RECEIVED LOOT"
			and p4.card.title:GetText() == "[Jan'thrazet, the Soul Fang]"
			and p4.card.flashHolder:IsShown() and p4.card.expandHolder == nil)
		local p5 = SK.PreviewToast("mount")
		check("PreviewToast mount has clean subdued flash (no expanding glow)",
			p5 and p5.card.kicker:GetText() == "NEW MOUNT COLLECTED"
			and p5.card.title:GetText() == "Ashes of Al'ar"
			and p5.card.flashHolder:IsShown() and p5.card.expandHolder == nil)
		for _, p in ipairs({ p1, p2, p3, p4, p5 }) do
			if p and p:IsShown() and p:GetScript("OnClick") then p:GetScript("OnClick")(p) end
		end

		-- SkinAchievementToast uses weak-keyed table (zero fields written onto Blizzard frame)
		local fakeAlert = MOCK.NewObj("Button", nil, UIParent)
		fakeAlert.Background = fakeAlert:CreateTexture()
		fakeAlert.Icon = { Texture = fakeAlert:CreateTexture(), Overlay = fakeAlert:CreateTexture() }
		fakeAlert.Shield = { Icon = fakeAlert:CreateTexture(), Points = fakeAlert:CreateFontString() }
		fakeAlert.Unlocked = fakeAlert:CreateFontString()
		fakeAlert.Name = fakeAlert:CreateFontString()
		fakeAlert.GuildName = fakeAlert:CreateFontString()
		_G.GetAchievementInfo = function()
			return 9901, "Gladiator: Midnight Season 2", 0, true, 12, 30, 26, "Win 50 games", 0, 135884, "Reward: Title", false
		end
		SK.SkinAchievementToast(fakeAlert, 9901, false)
		check("SkinAchievementToast hides Blizzard background without writing fields onto alert frame",
			fakeAlert.Background:GetAlpha() == 0 and fakeAlert.SUISkin == nil and fakeAlert.SUICard == nil)

		-- Auto-screenshot obeys off default, FoS-only filter, alreadyEarned guard, and debounce
		local shots = 0
		local oldShot = _G.Screenshot
		_G.Screenshot = function() shots = shots + 1 end
		check("Auto-screenshot does nothing when disabled", SK.OnAchievementEarned(9901, false) == false)
		sc.achievementScreenshot = true
		check("Auto-screenshot skips alreadyEarned achievements", SK.OnAchievementEarned(9901, true) == false)
		sc.achievementScreenshotFoSOnly = true
		_G.GetAchievementInfo = function() return 9902, "Normal Ach", 10 end
		check("Auto-screenshot FoS-only skips regular achievements", SK.OnAchievementEarned(9902, false) == false)
		_G.GetAchievementInfo = function() return 9901, "FoS Ach", 0 end
		MOCK.time = MOCK.time + 10
		check("Auto-screenshot triggers on FoS and debounces immediate duplicates",
			SK.OnAchievementEarned(9901, false) == true and SK.OnAchievementEarned(9901, false) == false)
		-- Flush delayed screenshot timer
		for i = #MOCK.timers, 1, -1 do
			local t = MOCK.timers[i]
			if t and t.fn then table.remove(MOCK.timers, i); t.fn() end
		end
		check("Auto-screenshot fires Screenshot() after toast appears", shots == 1, shots)
		sc.achievementScreenshot, sc.achievementScreenshotFoSOnly = false, false
		_G.Screenshot, _G.GetAchievementCategory, _G.GetCategoryInfo, _G.GetAchievementInfo = oldShot, oldCat, oldCatInfo, oldAch

		-- Custom toast mover & AlertFrame anchoring
		check("Toast mover registered and active in Preview Mode whenever toasts are enabled",
			SK.toastAnchor ~= nil and ns.movers.toasts ~= nil and sc.toastMove == false and SK.toastAnchor.SUIActive == true)
		local oldAF = _G.AlertFrame
		local afPt, afRel
		local fakeAF = MOCK.NewObj("Frame", nil, UIParent)
		fakeAF.UpdateAnchors = function() end
		fakeAF.SetPoint = function(_, pt, rel) afPt, afRel = pt, rel end
		_G.AlertFrame = fakeAF
		sc.toastMove, sc.toastGrowth = true, "DOWN"
		SK:Refresh()
		check("Enabling toastMove keeps mover active and anchors AlertFrame to toastAnchor",
			SK.toastAnchor.SUIActive == true and afRel == SK.toastAnchor and afPt == "TOP")
		local pm = SK.PreviewToast("achievement")
		check("PreviewToast anchors onto toastAnchor when toastMove is on", pm and pm:IsShown())
		if pm and pm:GetScript("OnClick") then pm:GetScript("OnClick")(pm) end
		sc.toastMove, sc.toastGrowth = false, "UP"
		_G.AlertFrame = oldAF
		SK:Refresh()
		check("Toast mover stays active while toast skins are on so Preview Mode can move it", SK.toastAnchor.SUIActive == true)
		sc.achievementToasts, sc.otherToasts = false, false
		SK:Refresh()
		check("Disabling all toast skins deactivates toast mover", SK.toastAnchor.SUIActive == false)
		sc.achievementToasts, sc.otherToasts = true, true
		SK:Refresh()
		-- Moving via SetMoverPoint automatically enables toastMove so preview toasts follow immediately
		ns:SetMoverPoint("toasts", { "TOP", 0, -180 })
		check("SetMoverPoint on toasts auto-enables toastMove and updates toastPoint",
			sc.toastMove == true and sc.toastPoint[1] == "TOP" and sc.toastPoint[3] == -180 and SK.toastAnchor.SUIActive == true)
		sc.toastMove, sc.toastPoint = false, { "BOTTOM", 0, 145 }
		SK:Refresh()

		-- ReadyCheckFrame centers title, text, and Ready/Not Ready buttons when portrait is hidden
		local oldRC, oldLF, oldTxt, oldYes, oldNo, oldPort =
			_G.ReadyCheckFrame, _G.ReadyCheckListenerFrame, _G.ReadyCheckFrameText,
			_G.ReadyCheckFrameYesButton, _G.ReadyCheckFrameNoButton, _G.ReadyCheckPortrait
		local rc = MOCK.NewObj("Frame", "ReadyCheckFrame", UIParent)
		local lf = MOCK.NewObj("Frame", "ReadyCheckListenerFrame", rc)
		lf.TitleContainer = MOCK.NewObj("Frame", nil, lf)
		local rTxt = MOCK.NewObj("FontString", "ReadyCheckFrameText", lf)
		local rYes = MOCK.NewObj("Button", "ReadyCheckFrameYesButton", lf)
		local rNo = MOCK.NewObj("Button", "ReadyCheckFrameNoButton", lf)
		local rPort = MOCK.NewObj("Texture", "ReadyCheckPortrait", lf)
		local pts = {}
		local function rec(obj, k)
			obj.SetPoint = function(_, p, rel, rp, x, y) pts[k] = { p, rel, rp, x, y } end
		end
		rec(rTxt, "txt"); rec(rYes, "yes"); rec(rNo, "no")
		_G.ReadyCheckFrame, _G.ReadyCheckListenerFrame, _G.ReadyCheckFrameText,
			_G.ReadyCheckFrameYesButton, _G.ReadyCheckFrameNoButton, _G.ReadyCheckPortrait = rc, lf, rTxt, rYes, rNo, rPort
		SK.SkinWindow({ key = "popups", frame = "ReadyCheckFrame", safe = true, kind = "popup" })
		check("ReadyCheckFrame centers text and Ready/Not Ready buttons symmetrically",
			pts.txt and pts.txt[1] == "TOP" and pts.txt[4] == 0
			and pts.yes and pts.yes[1] == "BOTTOMRIGHT" and pts.yes[4] == -6
			and pts.no and pts.no[1] == "BOTTOMLEFT" and pts.no[4] == 6)
		_G.ReadyCheckFrame, _G.ReadyCheckListenerFrame, _G.ReadyCheckFrameText,
			_G.ReadyCheckFrameYesButton, _G.ReadyCheckFrameNoButton, _G.ReadyCheckPortrait = oldRC, oldLF, oldTxt, oldYes, oldNo, oldPort
	end
	MOCK.instanceType = oldInst
	GetInstanceInfo = oldGetInst
	rawset(_G, "GetDungeonDifficultyID", oldGetDD)
	rawset(_G, "C_ChallengeMode", oldCM)
	flushErrors("M+ teleporter & CombatLog fixes")
end

-- Flat Stinkie tooltip skin (hides Blizzard NineSlice, 1px border backdrop in weak-keyed table,
-- leaves embedded tooltips unboxed, skins GameTooltipStatusBar flat while keeping proportions)
(function()
	local T = ns.Tooltip
	local tc = ns.db.tooltip
	check("Tooltip flat skin defaults on with 0.96 background opacity",
		ns.defaults.tooltip.skin == true and ns.defaults.tooltip.bgAlpha == 0.96)
	local fakeTip = MOCK.NewObj("Frame", nil, UIParent)
	fakeTip.NineSlice = MOCK.NewObj("Frame", nil, fakeTip)
	fakeTip:SetFrameLevel(10)
	T.SkinTooltip(fakeTip)
	local ts = T.GetTipSkin(fakeTip)
	check("SkinTooltip hides NineSlice, creates flat 1px backdrop behind tooltip, writes zero fields on tooltip",
		fakeTip.NineSlice:GetAlpha() == 0 and ts ~= nil and ts:IsShown()
		and ts.SUIBorder ~= nil and fakeTip.SUIBorder == nil and fakeTip.SUISkin == nil
		and ts:GetFrameLevel() == 9)
	T.SkinTooltip(fakeTip, true)
	check("SkinTooltip hides backdrop for embedded tooltips", not ts:IsShown())
	T.SkinTooltip(fakeTip, false)
	check("SkinTooltip re-shows backdrop for non-embedded tooltips", ts:IsShown())
	tc.bgAlpha = 0.70
	local bgAlphaSet
	local oldBgCT = ts.bg.SetColorTexture
	ts.bg.SetColorTexture = function(self, r, g, b, a) bgAlphaSet = a; return oldBgCT(self, r, g, b, a) end
	T.SkinTooltip(fakeTip)
	ts.bg.SetColorTexture = oldBgCT
	check("Tooltip background opacity option updates backdrop alpha live", bgAlphaSet == 0.70)
	tc.bgAlpha = 0.96
	tc.skin = false
	T.SkinTooltip(fakeTip)
	check("Disabling tooltip flat look restores NineSlice alpha and hides custom backdrop",
		fakeTip.NineSlice:GetAlpha() == 1 and not ts:IsShown())
	tc.skin = true

	local oldBar = _G.GameTooltipStatusBar
	local fakeBar = MOCK.NewObj("StatusBar", "GameTooltipStatusBar", UIParent)
	local setTex, barH, barPts = nil, 8, {}
	fakeBar:SetFrameLevel(12)
	fakeBar.GetHeight = function() return barH end
	fakeBar.SetHeight = function(_, h) barH = h end
	fakeBar.GetStatusBarTexture = function() return { GetTexture = function() return "Interface\\TargetingFrame\\UI-StatusBar" end } end
	fakeBar.SetStatusBarTexture = function(_, tex) setTex = tex end
	fakeBar.ClearAllPoints = function() barPts = {} end
	fakeBar.SetPoint = function(_, p, rel, rp, x, y) barPts[#barPts + 1] = { p, rel, rp, x, y } end
	fakeBar.GetNumPoints = function() return 1 end
	fakeBar.GetPoint = function() return "TOPLEFT", GameTooltip, "BOTTOMLEFT", 2, -1 end
	_G.GameTooltipStatusBar = fakeBar
	T.SkinStatusBar()
	local bs = T.GetBarSkin()
	check("SkinStatusBar applies flat texture, thinner height (5px), exact tooltip width anchors, and 1px backdrop",
		setTex == ns.TEXTURE and barH == 5 and #barPts == 2
		and barPts[1][1] == "TOPLEFT" and barPts[2][1] == "TOPRIGHT"
		and bs ~= nil and bs:IsShown() and bs.SUIBorder ~= nil
		and bs:GetFrameLevel() == 11 and fakeBar.SUIBorder == nil)
	tc.skin = false
	T.SkinStatusBar()
	check("Disabling tooltip flat look restores original health bar texture, height, points, and hides backdrop",
		setTex == "Interface\\TargetingFrame\\UI-StatusBar" and barH == 8 and #barPts == 1 and not bs:IsShown())
	tc.skin = true
	_G.GameTooltipStatusBar = oldBar
	flushErrors("Flat tooltip skin")
end)()

-- Perf & bug audit: idle event gating, castbar OnUpdate sleep, secret nameplate level, toast anim stop
do
	check("BGEnemies unregisters combat/unit events outside battlegrounds",
		ns.BGEnemies and ns.BGEnemies.activeEv and not ns.BGEnemies.activeEv.listening)
	check("Arena unregisters UNIT_TARGET outside arenas",
		ns.Arena and ns.Arena.targetEv and not ns.Arena.targetEv.listening)
	check("Cooldowns unregisters combat/bag events when all custom bars are disabled",
		ns.Cooldowns and ns.Cooldowns.updateEv and not ns.Cooldowns.updateEv.listening
		and ns.Cooldowns.rebuildEv and not ns.Cooldowns.rebuildEv.listening)
	-- Castbar only runs OnUpdate during interrupted/failed holdTime fade, never while casting
	local cb = ns.CreateCastbar(UIParent)
	check("Castbar starts with no OnUpdate script attached", cb:GetScript("OnUpdate") == nil)
	cb.unit = "target"
	local oldCast = UnitCastingInfo
	UnitCastingInfo = function() return "Shadow Bolt", "Shadow Bolt", 0, 0, 0, false, 1, false, 0, 1 end
	cb:GetScript("OnEvent")(cb, "UNIT_SPELLCAST_START", "target")
	check("Castbar has no OnUpdate while actively casting", cb:IsShown() and cb:GetScript("OnUpdate") == nil)
	cb:GetScript("OnEvent")(cb, "UNIT_SPELLCAST_INTERRUPTED", "target", nil, nil, nil, 1)
	check("Castbar attaches OnUpdate during interrupt fade", cb:GetScript("OnUpdate") ~= nil)
	cb:GetScript("OnUpdate")(cb, 1.0)
	check("Castbar detaches OnUpdate once fade finishes", not cb:IsShown() and cb:GetScript("OnUpdate") == nil)
	UnitCastingInfo = oldCast

	-- Nameplate UpdateName safely handles secret UnitLevel without throwing
	local NP = ns.Nameplates
	local plate = MOCK.NewObj("Frame", nil, UIParent)
	local oldGet, oldUL, oldUIP, oldUCA = C_NamePlate.GetNamePlateForUnit, UnitLevel, UnitIsPlayer, UnitCanAttack
	local oldSL = ns.db.nameplates.showLevel
	ns.db.nameplates.showLevel = true
	rawset(C_NamePlate, "GetNamePlateForUnit", function(u) if u == "nameplate88" then return plate end end)
	UnitCanAttack = function() return true end
	UnitIsPlayer = function() return false end
	UnitLevel = function() return { __secret = true } end
	NP.SetupPlate("nameplate88")
	check("Nameplate UpdateName handles secret UnitLevel cleanly", plate.SUIFrame and plate.SUIFrame.Level:IsShown())
	ns.db.nameplates.showLevel = oldSL
	rawset(C_NamePlate, "GetNamePlateForUnit", oldGet)
	UnitLevel, UnitIsPlayer, UnitCanAttack = oldUL, oldUIP, oldUCA

	-- Toast card stops animations and hides flashHolder & shine when hidden
	local p = ns.Skins.PreviewToast("achievement")
	check("Toast preview shows flashHolder on play", p and p.card.flashHolder:IsShown())
	p:GetScript("OnClick")(p)
	p.card:Hide()
	check("Toast card OnHide hides flashHolder and shine", not p.card.flashHolder:IsShown() and not p.card.shine:IsShown())

	flushErrors("Perf & bug audit")
end

-- Mythic+ abandoned keys (3rd outcome, separate from depleted & records, default-on toggle, easy filter)
do
	local R = ns.MatchRecorder
	local D = StinkieUI_History.Data
	check("mplusAbandoned toggle defaults to on", ns.defaults.matchHistory.mplusAbandoned == true and ns.db.matchHistory.mplusAbandoned == true)

	local oldCM, oldPI, oldMP = rawget(_G, "C_ChallengeMode"), rawget(_G, "C_PartyInfo"), rawget(_G, "C_MythicPlus")
	local shutdownTime = 0
	rawset(_G, "C_ChallengeMode", {
		IsChallengeModeActive = function() return true end,
		GetActiveChallengeMapID = function() return 501 end,
		GetActiveKeystoneInfo = function() return 14, { 9, 148 } end,
		GetOverallDungeonScore = function() return 3100 end,
		GetMapUIInfo = function() return "Stonevault", 501, 1980 end,
		GetDeathCount = function() return 7 end,
	})
	rawset(_G, "C_PartyInfo", {
		GetInstanceAbandonShutdownTime = function() return shutdownTime end,
	})
	rawset(_G, "C_MythicPlus", {
		GetCurrentUIDisplaySeason = function() return 15 end,
	})

	-- 1) Failed abandon vote does nothing and leaves active key tracking untouched
	R.pve.mplus = nil
	R.OnMPlusStart()
	check("OnMPlusStart starts active M+ session", R.pve.mplus and R.pve.mplus.active and R.pve.mplus.level == 14)
	MOCK.time = MOCK.time + 240
	local failRes = R.OnMPlusAbandonVoteFinished(false)
	check("Failed abandon vote does not record and keeps M+ session active",
		failRes == nil and R.pve.mplus ~= nil and R.pve.mplus.active == true)

	-- 2) Passed abandon vote records result = "A" with upgrade = 0 and ratingAfter = nil
	local rec = R.OnMPlusAbandonVoteFinished(true)
	check("Passed abandon vote records abandoned M+ run (result A, no ratingAfter)",
		rec ~= nil and rec.bracket == "mplus" and rec.result == "A" and rec.upgrade == 0
		and rec.keyLevel == 14 and rec.map == "Stonevault" and rec.pveDeaths == 7
		and rec.rating == 3100 and rec.ratingAfter == nil and R.pve.mplus == nil)

	-- 3) Fallback check via GetInstanceAbandonShutdownTime when payload is nil
	R.OnMPlusStart()
	shutdownTime = 0
	check("IsAbandonVotePassed returns false when payload nil and shutdownTime 0", R.IsAbandonVotePassed(nil) == false)
	shutdownTime = 15
	check("IsAbandonVotePassed returns true when payload nil and shutdownTime > 0", R.IsAbandonVotePassed(nil) == true)
	local rec2 = R.OnMPlusAbandonVoteFinished(nil)
	check("Nil payload with positive shutdownTime records abandoned key", rec2 ~= nil and rec2.result == "A")

	-- 4) Disabled mplusAbandoned toggle skips saving and clears active session
	ns.db.matchHistory.mplusAbandoned = false
	R.OnMPlusStart()
	local recOff = R.OnMPlusAbandonVoteFinished(true)
	check("Disabled mplusAbandoned toggle skips saving abandoned keys", recOff == nil and R.pve.mplus == nil)
	ns.db.matchHistory.mplusAbandoned = true

	-- 5) History Data: separate from depleted, excluded from Hall of Fame / records, filterable via NO_A and A
	local t0 = time() - 1800
	local sTimed = { i = 1, t = t0, mode = "mplus", bracket = "mplus", map = "Stonevault", keyLevel = 14, upgrade = 2, dur = 1500, result = "W", rating = 3000, ratingAfter = 3100, dmg = 300000000, heal = 5000000, pveDeaths = 1, spec = 267, names = {}, allies = {}, enemies = {}, allySpecs = {}, enemySpecs = {}, enemyClasses = {} }
	local sDep   = { i = 2, t = t0 + 300, mode = "mplus", bracket = "mplus", map = "Stonevault", keyLevel = 14, upgrade = 0, dur = 2100, result = "L", rating = 3100, ratingAfter = 3100, dmg = 350000000, heal = 6000000, pveDeaths = 5, spec = 267, names = {}, allies = {}, enemies = {}, allySpecs = {}, enemySpecs = {}, enemyClasses = {} }
	local sAbnd  = { i = 3, t = t0 + 600, mode = "mplus", bracket = "mplus", map = "Stonevault", keyLevel = 15, upgrade = 0, dur = 180,  result = "A", rating = 3100, ratingAfter = 9999, dmg = 900000000, heal = 90000000, pveDeaths = 0, spec = 267, names = {}, allies = {}, enemies = {}, allySpecs = {}, enemySpecs = {}, enemyClasses = {} }
	local list = { sAbnd, sDep, sTimed } -- newest first

	local aggAll = D.Aggregate(list)
	check("Aggregate counts abandoned separately from depleted",
		aggAll.games == 3 and aggAll.w == 1 and aggAll.l == 1 and aggAll.a == 1)

	local noAbnd = D.Filter(list, { mode = "mplus", result = "NO_A" })
	local onlyAbnd = D.Filter(list, { mode = "mplus", result = "A" })
	local aggNoAbnd = D.Aggregate(noAbnd)
	check("NO_A filter hides abandoned keys for stats and A filter isolates them",
		#noAbnd == 2 and #onlyAbnd == 1 and onlyAbnd[1] == sAbnd
		and aggNoAbnd.games == 2 and aggNoAbnd.w == 1 and aggNoAbnd.l == 1 and aggNoAbnd.a == 0
		and aggNoAbnd.winRate == 0.5)

	local kd = D.KeyLevelDist(list)
	check("KeyLevelDist tracks abandoned separately and excludes abandoned from deathless count",
		kd.total == 3 and kd.timed == 1 and kd.depleted == 1 and kd.abandoned == 1 and kd.zeroDeath == 0)

	check("GROUP_BY.upgrade separates Abandoned from Depleted",
		D.GROUP_BY.upgrade(sAbnd) == "Abandoned" and D.GROUP_BY.upgrade(sDep) == "Depleted" and D.GROUP_BY.upgrade(sTimed) == "+2")

	local recs = D.PersonalRecords(list, nil, "mplus")
	local badRec = false
	for _, r in ipairs(recs) do if r.summary == sAbnd then badRec = true end end
	check("PersonalRecords (Hall of Fame) completely excludes abandoned keys", not badRec and #recs > 0)

	local bestW, bestL, cur, curType = D.Streaks({ sAbnd, sTimed, sTimed })
	check("Streaks breaks timed streak on abandoned without counting as deplete streak",
		bestW == 2 and bestL == 0 and cur == 0 and curType == nil)

	check("MatchSummaryText labels abandoned runs as Abandoned",
		D.MatchSummaryText({ bracket = "mplus", map = "Stonevault", keyLevel = 15, result = "A", dur = 180, pveDeaths = 7, players = {} }):find("Abandoned", 1, true) ~= nil)

	local td = D.TodaySummary(list)
	check("TodaySummary tracks abandoned count separately", td.w == 1 and td.l == 1 and td.a == 1)

	-- 6) UI: Hide abandoned button visible in M+ mode and hidden in PvP mode
	StinkieUI_History.Toggle("matches", "mplus")
	local mw = _G.StinkieUI_MatchHistory
	check("History window shows Hide abandoned button in M+ mode",
		mw and mw.hideAbandonedBtn and mw.hideAbandonedBtn:IsShown())
	mw.hideAbandonedBtn:Click()
	check("Clicking Hide abandoned activates NO_A filter", mw.hideAbandonedBtn.selected == true)
	StinkieUI_History.SetMode("pvp")
	check("Switching to PvP hides the Hide abandoned button", not mw.hideAbandonedBtn:IsShown())
	mw:Hide()

	rawset(_G, "C_ChallengeMode", oldCM)
	rawset(_G, "C_PartyInfo", oldPI)
	rawset(_G, "C_MythicPlus", oldMP)
	flushErrors("M+ abandoned keys")
end

-- Out-of-combat (Sap) indicator on Nameplates and Unit Frames (default off, secret-safe)
do
	local UF = ns.UF
	local NP = ns.Nameplates
	local tc = ns.db.units.target
	local nc = ns.db.nameplates
	check("OOC Sap icon defaults to off on unit frames and nameplates",
		ns.defaults.units.target.oocIcon == false and tc.oocIcon == false
		and ns.defaults.nameplates.oocIcon == false and nc.oocIcon == false)

	local oldUE, oldUD, oldUCA, oldUIP, oldUAC = UnitExists, UnitIsDeadOrGhost, UnitCanAttack, UnitIsPlayer, UnitAffectingCombat
	local inCombat, isDead, canAtk, isPlr = false, false, true, true
	UnitExists = function() return true end
	UnitIsDeadOrGhost = function() return isDead end
	UnitCanAttack = function() return canAtk end
	UnitIsPlayer = function() return isPlr end
	UnitAffectingCombat = function() return inCombat end

	-- Unit Frame (target): hidden when off, shown out of combat on living enemy, hidden in combat / dead / friendly
	local tf = UF.frames.target
	check("Target frame creates OOCIcon with Sap texture", tf and tf.OOCIcon ~= nil and tf.OOCIcon.tex._tex == ns.OOC_ICON)
	UF.UpdateOOC(tf)
	check("Target OOCIcon hidden when option is off", not tf.OOCIcon:IsShown())

	tc.oocIcon, tc.oocIconSize, tc.oocIconAnchor, tc.oocIconX, tc.oocIconY = true, 24, "RIGHT", 6, -2
	UF:Refresh()
	check("Target OOCIcon shows on out-of-combat enemy target with configured size",
		tf.OOCIcon:IsShown() and tf.OOCIcon:GetWidth() == 24)

	inCombat = true
	tf:GetScript("OnEvent")(tf, "UNIT_FLAGS", "target")
	check("Target OOCIcon hides when enemy enters combat", not tf.OOCIcon:IsShown())

	inCombat, isDead = false, true
	UF.UpdateOOC(tf)
	check("Target OOCIcon hides on dead target", not tf.OOCIcon:IsShown())

	isDead, canAtk = false, false
	UF.UpdateOOC(tf)
	check("Target OOCIcon hides on friendly target", not tf.OOCIcon:IsShown())

	-- Secret boolean UnitAffectingCombat uses SetAlphaFromBoolean(inCombat, 0, 1) without erroring
	canAtk = true
	local sabArg, sabT, sabF
	local oldSAB = tf.OOCIcon.SetAlphaFromBoolean
	tf.OOCIcon.SetAlphaFromBoolean = function(_, b, t, f) sabArg, sabT, sabF = b, t, f end
	local secBool = { __secret = true }
	UnitAffectingCombat = function() return secBool end
	UF.UpdateOOC(tf)
	tf.OOCIcon.SetAlphaFromBoolean = oldSAB
	check("OOCIcon handles secret UnitAffectingCombat via SetAlphaFromBoolean(inCombat, 0, 1)",
		tf.OOCIcon:IsShown() and sabArg == secBool and sabT == 0 and sabF == 1)

	-- Nameplate: hidden when off, shown on OOC enemy, respects playersOnly, hides on combat & friendly
	UnitAffectingCombat = function() return inCombat end
	inCombat, isDead, canAtk, isPlr = false, false, true, false
	local plate = MOCK.NewObj("Frame", nil, UIParent)
	local oldGetNP = C_NamePlate.GetNamePlateForUnit
	rawset(C_NamePlate, "GetNamePlateForUnit", function(u) if u == "nameplate77" then return plate end end)
	NP.SetupPlate("nameplate77")
	local pf = plate.SUIFrame
	check("Nameplate OOCIcon hidden by default", pf and pf.OOCIcon and not pf.OOCIcon:IsShown())

	nc.oocIcon, nc.oocIconSize, nc.oocIconAnchor = true, 22, "RIGHT"
	NP.SetupPlate("nameplate77")
	check("Nameplate OOCIcon shows on out-of-combat enemy NPC when enabled",
		pf.OOCIcon:IsShown() and pf.OOCIcon:GetWidth() == 22)

	nc.oocIconPlayersOnly = true
	NP.UpdateOOCIcon(pf)
	check("Nameplate OOCIcon hides on NPC when playersOnly is enabled", not pf.OOCIcon:IsShown())
	isPlr = true
	NP.UpdateOOCIcon(pf)
	check("Nameplate OOCIcon shows on OOC enemy player when playersOnly is enabled", pf.OOCIcon:IsShown())

	inCombat = true
	pf:GetScript("OnEvent")(pf, "UNIT_FLAGS", "nameplate77")
	check("Nameplate OOCIcon hides immediately on UNIT_FLAGS when unit enters combat", not pf.OOCIcon:IsShown())

	-- Restore
	nc.oocIcon, nc.oocIconSize, nc.oocIconAnchor, nc.oocIconPlayersOnly = false, 20, "RIGHT", false
	tc.oocIcon, tc.oocIconSize, tc.oocIconAnchor, tc.oocIconX, tc.oocIconY = false, 20, "TOPRIGHT", 0, 0
	rawset(C_NamePlate, "GetNamePlateForUnit", oldGetNP)
	UnitExists, UnitIsDeadOrGhost, UnitCanAttack, UnitIsPlayer, UnitAffectingCombat = oldUE, oldUD, oldUCA, oldUIP, oldUAC
	UF:Refresh()
	flushErrors("OOC Sap indicator")
end

-- Battleground frames: out-of-combat (Sap) indicator on enemies and allies
do
	local BG = ns.BGEnemies
	local E, A = BG.enemies, BG.allies
	local ec, ac = ns.db.bgEnemies, ns.db.bgAllies

	check("BG OOC defaults off for both enemies and allies",
		ec.oocIcon == false and ac.oocIcon == false
		and ec.oocIconSize == 20 and ec.oocIconAnchor == "RIGHT"
		and ac.oocIconSize == 20 and ac.oocIconAnchor == "RIGHT")

	local function pt(t) local p, rp, x, y = BG.OOCIconPoint(t); return p .. " " .. rp .. " " .. x .. " " .. y end
	check("BG.OOCIconPoint RIGHT", pt({ oocIconAnchor = "RIGHT", oocIconX = 2, oocIconY = -1 }) == "LEFT RIGHT 5 -1")
	check("BG.OOCIconPoint LEFT clears spec icon", pt({ oocIconAnchor = "LEFT", specIcon = true, height = 20, oocIconX = -2, oocIconY = 1 }) == "RIGHT LEFT -28 1")
	check("BG.OOCIconPoint LEFT without spec icon", pt({ oocIconAnchor = "LEFT", specIcon = false, height = 20 }) == "RIGHT LEFT -3 0")
	check("BG.OOCIconPoint CENTER", pt({ oocIconAnchor = "CENTER", oocIconX = 4, oocIconY = -3 }) == "CENTER CENTER 4 -3")

	local erow, arow = E.rows[1], A.rows[1]
	check("BG rows create OOCIcon with Sap texture",
		erow.OOCIcon ~= nil and erow.OOCIcon.tex._tex == ns.OOC_ICON
		and arow.OOCIcon ~= nil and arow.OOCIcon.tex._tex == ns.OOC_ICON)

	local oldUE, oldUD, oldUAC, oldActive = UnitExists, UnitIsDeadOrGhost, UnitAffectingCombat, BG.active
	local inCombat, isDead = false, false
	UnitExists = function() return true end
	UnitIsDeadOrGhost = function() return isDead end
	UnitAffectingCombat = function() return inCombat end

	-- Enemy row: off by default, hidden when unbound, shown when bound & OOC, updates on UNIT_FLAGS, hides on Unbind / dead
	erow.entry = { fullName = "Foe-Realm", baseName = "Foe", classToken = "MAGE" }
	erow:Show()
	E:Bind(erow, "nameplate12")
	check("BG enemy OOCIcon hidden when option off", not erow.OOCIcon:IsShown())

	ec.oocIcon, ec.oocIconSize = true, 22
	E:LayoutRow(erow)
	check("BG enemy OOCIcon shows on bound OOC enemy with configured size",
		erow.OOCIcon:IsShown() and erow.OOCIcon:GetWidth() == 22)

	BG.active = true
	inCombat = true
	BG.activeEv:GetScript("OnEvent")(BG.activeEv, "UNIT_FLAGS", "nameplate12")
	check("BG enemy OOCIcon hides on UNIT_FLAGS when enemy enters combat", not erow.OOCIcon:IsShown())

	inCombat = false
	BG.activeEv:GetScript("OnEvent")(BG.activeEv, "UNIT_FLAGS", "nameplate12")
	check("BG enemy OOCIcon reappears on UNIT_FLAGS when enemy drops combat", erow.OOCIcon:IsShown())

	isDead = true
	E:UpdateRowHealth(erow)
	check("BG enemy OOCIcon hides when enemy dies", not erow.OOCIcon:IsShown())
	isDead = false

	-- Secret UnitAffectingCombat handled via SetAlphaFromBoolean(inCombat, 0, 1)
	local sabArg, sabT, sabF
	local oldSAB = erow.OOCIcon.SetAlphaFromBoolean
	erow.OOCIcon.SetAlphaFromBoolean = function(_, b, t, f) sabArg, sabT, sabF = b, t, f end
	local secBool = { __secret = true }
	UnitAffectingCombat = function() return secBool end
	E:UpdateRowOOC(erow)
	erow.OOCIcon.SetAlphaFromBoolean = oldSAB
	check("BG OOCIcon handles secret UnitAffectingCombat via SetAlphaFromBoolean(inCombat, 0, 1)",
		erow.OOCIcon:IsShown() and sabArg == secBool and sabT == 0 and sabF == 1)

	UnitAffectingCombat = function() return inCombat end
	E:Unbind(erow)
	check("BG enemy OOCIcon hides when enemy unbinds (out of sight)", not erow.OOCIcon:IsShown())

	-- Ally row: shows on OOC teammate when bgAllies.oocIcon is enabled
	arow.entry = { fullName = "Pal-Realm", baseName = "Pal", classToken = "PRIEST" }
	arow:Show()
	A:Bind(arow, "raid2")
	check("BG ally OOCIcon stays off when only bgEnemies.oocIcon is enabled", not arow.OOCIcon:IsShown())
	ac.oocIcon = true
	A:LayoutRow(arow)
	check("BG ally OOCIcon shows on OOC teammate when enabled", arow.OOCIcon:IsShown())
	A:Unbind(arow)

	-- Test mode preview shows OOCIcon on alternating alive preview rows, hides on dead row & when exited
	E:ShowPreview(true)
	local shownBG, hasEinkie = 0, false
	for _, r in ipairs(E.rows) do
		if r:IsShown() then
			shownBG = shownBG + 1
			if r.entry and r.entry.baseName == "Einkie" then hasEinkie = true end
		end
	end
	check("BG test mode shows 8 names and omits Einkie", shownBG == 8 and not hasEinkie, shownBG)
	check("BG test mode shows OOCIcon on sample alive preview row", E.rows[1].OOCIcon:IsShown() and not E.rows[2].OOCIcon:IsShown())
	E:ShowPreview(false)
	check("BG test mode off hides OOCIcon", not E.rows[1].OOCIcon:IsShown())

	-- Restore
	ec.oocIcon, ec.oocIconSize, ac.oocIcon = false, 20, false
	erow.entry, arow.entry = nil, nil
	erow:Hide()
	arow:Hide()
	BG.active = oldActive
	UnitExists, UnitIsDeadOrGhost, UnitAffectingCombat = oldUE, oldUD, oldUAC
	E:LayoutRow(erow)
	A:LayoutRow(arow)
	flushErrors("BG OOC Sap indicator")
end

-- Arena frames: out-of-combat (Sap) indicator
do
	local A, UF = ns.Arena, ns.UF
	local ac = ns.db.arena
	local f1, f3 = A.frames[1], A.frames[3]
	check("Arena OOC defaults off", ac.oocIcon == false and ac.oocIconSize == 20 and ac.oocIconAnchor == "TOPRIGHT")
	check("Arena frames create OOCIcon with Sap texture", f1 and f1.OOCIcon ~= nil and f1.OOCIcon.tex._tex == ns.OOC_ICON)

	local oldUE, oldUD, oldUAC = UnitExists, UnitIsDeadOrGhost, UnitAffectingCombat
	local exists, inCombat, isDead = true, false, false
	UnitExists = function() return exists end
	UnitIsDeadOrGhost = function() return isDead end
	UnitAffectingCombat = function() return inCombat end

	UF.UpdateOOC(f1)
	check("Arena OOCIcon hidden when option is off", not f1.OOCIcon:IsShown())

	ac.oocIcon, ac.oocIconSize, ac.oocIconAnchor = true, 24, "TOPLEFT"
	A:Refresh()
	check("Arena OOCIcon shows on OOC opponent with configured size",
		f1.OOCIcon:IsShown() and f1.OOCIcon:GetWidth() == 24)

	inCombat = true
	f1:GetScript("OnEvent")(f1, "UNIT_FLAGS", "arena1")
	check("Arena OOCIcon hides on UNIT_FLAGS when opponent enters combat", not f1.OOCIcon:IsShown())

	inCombat, exists = false, false
	UF.UpdateOOC(f1)
	check("Arena OOCIcon hides when opponent is stealthed / not existing", not f1.OOCIcon:IsShown())

	exists = true
	UF.UpdateOOC(f1)
	check("Arena OOCIcon shows again when OOC opponent reappears", f1.OOCIcon:IsShown())

	-- Secret UnitAffectingCombat
	local sabArg, sabT, sabF
	local oldSAB = f1.OOCIcon.SetAlphaFromBoolean
	f1.OOCIcon.SetAlphaFromBoolean = function(_, b, t, f) sabArg, sabT, sabF = b, t, f end
	local secBool = { __secret = true }
	UnitAffectingCombat = function() return secBool end
	UF.UpdateOOC(f1)
	f1.OOCIcon.SetAlphaFromBoolean = oldSAB
	check("Arena OOCIcon handles secret UnitAffectingCombat via SetAlphaFromBoolean(inCombat, 0, 1)",
		f1.OOCIcon:IsShown() and sabArg == secBool and sabT == 0 and sabF == 1)

	-- Test mode shows on alive preview frames (1, 2) and hides on feign preview (3)
	UnitAffectingCombat = function() return inCombat end
	A:SetTestMode(true)
	check("Arena test mode shows OOCIcon on frames 1-2 and hides on frame 3",
		f1.OOCIcon:IsShown() and not f3.OOCIcon:IsShown())
	A:SetTestMode(false)

	-- Restore
	ac.oocIcon, ac.oocIconSize, ac.oocIconAnchor = false, 20, "TOPRIGHT"
	UnitExists, UnitIsDeadOrGhost, UnitAffectingCombat = oldUE, oldUD, oldUAC
	A:Refresh()
	flushErrors("Arena OOC Sap indicator")
end

-- PvE Battle Res standalone button
do
	local BR = ns.BattleRes
	local c = ns.db.misc.battleRes
	local btn = BR and BR.btn

	check("BattleRes defaults off with expected settings",
		c and c.enabled == false and c.size == 44 and c.where == "pve" and c.clickable == true and c.showRefillSwipe == true)
	check("BattleRes button and mover registered", btn ~= nil and ns.movers.battleRes ~= nil and not btn:IsShown())

	local oldKnown = C_SpellBook and C_SpellBook.IsSpellKnown
	local oldKnownBook = C_SpellBook and C_SpellBook.IsSpellKnownOrInSpellBook
	local oldIsPlayer = IsPlayerSpell
	local oldIsSpell = IsSpellKnown
	local oldInst = IsInInstance
	local oldCM = C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive
	local oldCh = C_Spell.GetSpellCharges
	local oldCD = C_Spell.GetSpellCooldown
	local oldChDur = C_Spell.GetSpellChargeDuration
	local oldCDDur = C_Spell.GetSpellCooldownDuration
	local oldTex = C_Spell.GetSpellTexture

	local knownID = nil
	local instType = "none"
	local cmActive = false
	local chargesVal, cdVal, chDurVal, cdDurVal

	if C_SpellBook then
		rawset(C_SpellBook, "IsSpellKnown", function(id) return knownID == id end)
		rawset(C_SpellBook, "IsSpellKnownOrInSpellBook", function(id) return knownID == id end)
	end
	IsPlayerSpell = function(id) return knownID == id end
	IsSpellKnown = function(id) return knownID == id end
	IsInInstance = function() return instType ~= "none", instType end
	if C_ChallengeMode then rawset(C_ChallengeMode, "IsChallengeModeActive", function() return cmActive end) end
	rawset(C_Spell, "GetSpellCharges", function() return chargesVal end)
	rawset(C_Spell, "GetSpellCooldown", function() return cdVal end)
	rawset(C_Spell, "GetSpellChargeDuration", function() return chDurVal end)
	rawset(C_Spell, "GetSpellCooldownDuration", function() return cdDurVal end)
	rawset(C_Spell, "GetSpellTexture", function(id) return "tex_" .. tostring(id) end)

	-- Track Cooldown / ChargeCooldown / Desaturated calls
	local cdCalls, chCalls, desat = 0, 0, nil
	local lastCDDurObj, lastChDurObj, cdCleared, chCleared
	local oldSetCD, oldSetCDDur, oldCDClear = btn.Cooldown.SetCooldown, btn.Cooldown.SetCooldownFromDurationObject, btn.Cooldown.Clear
	local oldSetCh, oldSetChDur, oldChClear = btn.ChargeCooldown.SetCooldown, btn.ChargeCooldown.SetCooldownFromDurationObject, btn.ChargeCooldown.Clear
	local oldDesat = btn.Icon.SetDesaturated
	btn.Cooldown.SetCooldown = function() cdCalls = cdCalls + 1; cdCleared = false end
	btn.Cooldown.SetCooldownFromDurationObject = function(_, d) cdCalls = cdCalls + 1; lastCDDurObj = d; cdCleared = false end
	btn.Cooldown.Clear = function() cdCleared = true end
	btn.ChargeCooldown.SetCooldown = function() chCalls = chCalls + 1; chCleared = false end
	btn.ChargeCooldown.SetCooldownFromDurationObject = function(_, d) chCalls = chCalls + 1; lastChDurObj = d; chCleared = false end
	btn.ChargeCooldown.Clear = function() chCleared = true end
	btn.Icon.SetDesaturated = function(_, v) desat = v end

	-- Classes without battle res stay hidden even when enabled in a raid
	c.enabled = true
	instType = "raid"
	BR.Refresh()
	check("BattleRes stays hidden on classes without a bres spell",
		BR.FindSpell() == nil and not btn:IsShown() and not BR.activeEv.listening)

	-- Warlock with Soulstone (20707): hidden in open world when where = "pve", shown in dungeon/raid
	knownID = 20707
	instType = "none"
	BR.Refresh()
	check("BattleRes finds Soulstone and hides in open world when where=pve",
		BR.FindSpell() == 20707 and not btn:IsShown())

	instType = "party"
	BR.Refresh()
	check("BattleRes shows in dungeon with Soulstone icon and click-to-cast attributes",
		btn:IsShown() and btn.Icon._tex == "tex_20707"
		and btn:GetAttribute("type") == "spell" and btn:GetAttribute("spell") == 20707
		and BR.activeEv.listening == true)

	-- where = "mplusRaid": hidden in normal dungeon, shown when M+ active or in raid
	c.where = "mplusRaid"
	cmActive = false
	BR.Refresh()
	check("BattleRes hides in normal dungeon when where=mplusRaid", not btn:IsShown())
	cmActive = true
	BR.Refresh()
	check("BattleRes shows in active M+ when where=mplusRaid", btn:IsShown())

	-- Charges available + recharging: count = 1, colored, ChargeCooldown active, main Cooldown clear
	local fakeChargeDur = { kind = "charge" }
	local fakeCDDur = { kind = "cd" }
	chargesVal = { currentCharges = 1, maxCharges = 5, cooldownStartTime = 100, cooldownDuration = 600 }
	chDurVal, cdDurVal = fakeChargeDur, fakeCDDur
	BR.UpdateCooldown()
	check("BattleRes with 1/5 charges shows count 1, colored icon, refill swipe, clear main CD",
		btn.Count:GetText() == "1" and desat == false and lastChDurObj == fakeChargeDur and cdCleared == true)

	-- 0 charges left: count = 0, desaturated, main Cooldown shows time to next bres, ChargeCooldown clear
	chargesVal = { currentCharges = 0, maxCharges = 5, cooldownStartTime = 100, cooldownDuration = 600 }
	BR.UpdateCooldown()
	check("BattleRes with 0/5 charges shows count 0, desaturated icon, main CD timer, clear refill swipe",
		btn.Count:GetText() == "0" and desat == true and lastCDDurObj == fakeChargeDur and chCleared == true)

	-- Max charges: count = 2, colored, both cooldowns clear
	chargesVal = { currentCharges = 2, maxCharges = 2, cooldownStartTime = 0, cooldownDuration = 0 }
	BR.UpdateCooldown()
	check("BattleRes at max charges clears both swipes",
		btn.Count:GetText() == "2" and desat == false and cdCleared == true and chCleared == true)

	-- Secret charges in Midnight combat: passes secret count straight to SetText and DurationObjects to widgets
	local secCount = { __secret = true }
	chargesVal = { currentCharges = secCount, maxCharges = { __secret = true } }
	chDurVal, cdDurVal = fakeChargeDur, fakeCDDur
	lastChDurObj, lastCDDurObj = nil, nil
	BR.UpdateCooldown()
	check("BattleRes handles secret charges safely via SetText + DurationObjects",
		btn.Count:GetText() == secCount and lastChDurObj == fakeChargeDur and lastCDDurObj == fakeCDDur)

	-- Outside M+/Raid (no charges): regular spell cooldown
	chargesVal = nil
	cdVal = { isActive = true, isOnGCD = false, startTime = 200, duration = 600 }
	lastCDDurObj = nil
	BR.UpdateCooldown()
	check("BattleRes outside encounter shows regular cooldown when on CD",
		btn.Count:GetText() == "" and desat == true and lastCDDurObj == fakeCDDur and chCleared == true)

	-- Non-clickable mode clears spell attributes
	c.clickable = false
	BR.Refresh()
	check("BattleRes clickable=false removes spell attributes", btn:GetAttribute("type") == nil and btn:GetAttribute("spell") == nil)

	-- Only while in combat + only when a party or raid member is dead
	c.where = "pve"
	instType = "party"
	local oldUAC, oldInGrp, oldInRaid, oldNumGrp = UnitAffectingCombat, IsInGroup, IsInRaid, GetNumGroupMembers
	local oldUE, oldUD, oldUF, oldConn, oldUIU = UnitExists, UnitIsDeadOrGhost, UnitIsFeignDeath, UnitIsConnected, UnitIsUnit
	local playerCombat, grpRaid, grpParty, deadUnit, feignUnit = false, false, true, nil, nil
	UnitAffectingCombat = function() return playerCombat end
	IsInRaid = function() return grpRaid end
	IsInGroup = function() return grpParty or grpRaid end
	GetNumGroupMembers = function() return grpRaid and 3 or 4 end
	UnitExists = function(u) return u == "party1" or u == "party2" or u == "raid1" or u == "raid2" end
	UnitIsUnit = function(u, b) return u == "raid1" and b == "player" end
	UnitIsConnected = function() return true end
	UnitIsDeadOrGhost = function(u) return u == deadUnit end
	UnitIsFeignDeath = function(u) return u == feignUnit end

	c.onlyInCombat, c.onlyWhenDead = true, false
	BR.Refresh()
	check("BattleRes onlyInCombat hides out of combat and registers no dead-watch events",
		not btn:IsShown() and btn:GetAlpha() == 0 and not BR.deadEv.listening)
	playerCombat = true
	btn:Show() -- state driver reveals on combat entry
	BR.activeEv:GetScript("OnEvent")(BR.activeEv, "PLAYER_REGEN_DISABLED")
	check("BattleRes onlyInCombat shows when entering combat", btn:IsShown() and btn:GetAlpha() == 1)

	c.onlyWhenDead = true
	BR.Refresh()
	check("BattleRes onlyWhenDead registers dead-watch events and hides when nobody is dead",
		BR.deadEv.listening == true and btn:GetAlpha() == 0)

	deadUnit, feignUnit = "party2", "party2"
	BR.deadEv:GetScript("OnEvent")(BR.deadEv, "UNIT_HEALTH", "party2")
	check("BattleRes onlyWhenDead ignores Feign Death", btn:GetAlpha() == 0)

	feignUnit = nil
	BR.deadEv:GetScript("OnEvent")(BR.deadEv, "UNIT_HEALTH", "party2")
	check("BattleRes onlyWhenDead shows immediately when a party member dies in combat", btn:GetAlpha() == 1)

	-- Raid: ignores self being dead, detects raid2 dead
	grpRaid, grpParty, deadUnit = true, false, "raid1"
	BR.deadEv:GetScript("OnEvent")(BR.deadEv, "UNIT_HEALTH", "raid1")
	check("BattleRes onlyWhenDead ignores yourself being dead in raid", btn:GetAlpha() == 0)
	deadUnit = "raid2"
	BR.deadEv:GetScript("OnEvent")(BR.deadEv, "UNIT_HEALTH", "raid2")
	check("BattleRes onlyWhenDead shows when raid teammate dies", btn:GetAlpha() == 1)

	-- Both onlyInCombat + onlyWhenDead: out of combat with dead teammate stays hidden
	playerCombat = false
	BR.activeEv:GetScript("OnEvent")(BR.activeEv, "PLAYER_REGEN_ENABLED")
	check("BattleRes onlyInCombat + onlyWhenDead hides when leaving combat even if teammate is dead", btn:GetAlpha() == 0)

	UnitAffectingCombat, IsInGroup, IsInRaid, GetNumGroupMembers = oldUAC, oldInGrp, oldInRaid, oldNumGrp
	UnitExists, UnitIsDeadOrGhost, UnitIsFeignDeath, UnitIsConnected, UnitIsUnit = oldUE, oldUD, oldUF, oldConn, oldUIU
	c.onlyInCombat, c.onlyWhenDead = false, false

	-- Test mode shows even for a class without bres and sets preview count
	knownID = nil
	instType = "none"
	c.enabled = false
	BR.SetTestMode(true)
	check("BattleRes test mode shows preview button with count 2", btn:IsShown() and btn:GetAlpha() == 1 and btn.Count:GetText() == "2")
	BR.SetTestMode(false)
	check("BattleRes test mode off hides button again", not btn:IsShown())

	-- Restore
	btn.Cooldown.SetCooldown, btn.Cooldown.SetCooldownFromDurationObject, btn.Cooldown.Clear = oldSetCD, oldSetCDDur, oldCDClear
	btn.ChargeCooldown.SetCooldown, btn.ChargeCooldown.SetCooldownFromDurationObject, btn.ChargeCooldown.Clear = oldSetCh, oldSetChDur, oldChClear
	btn.Icon.SetDesaturated = oldDesat
	if C_SpellBook then
		rawset(C_SpellBook, "IsSpellKnown", oldKnown)
		rawset(C_SpellBook, "IsSpellKnownOrInSpellBook", oldKnownBook)
	end
	IsPlayerSpell, IsSpellKnown, IsInInstance = oldIsPlayer, oldIsSpell, oldInst
	if C_ChallengeMode then rawset(C_ChallengeMode, "IsChallengeModeActive", oldCM) end
	rawset(C_Spell, "GetSpellCharges", oldCh)
	rawset(C_Spell, "GetSpellCooldown", oldCD)
	rawset(C_Spell, "GetSpellChargeDuration", oldChDur)
	rawset(C_Spell, "GetSpellCooldownDuration", oldCDDur)
	rawset(C_Spell, "GetSpellTexture", oldTex)
	c.enabled, c.where, c.clickable = false, "pve", true
	BR.Refresh()
	flushErrors("Battle Res")
end

-- Achievements window: header pill, draggable Header handle, and toast-styled achievement cards
do
	local SK, WM = ns.Skins, ns.WindowMover
	local ach = _G.AchievementFrame
	local close = MOCK.NewObj("Button", "AchievementFrameCloseButton", ach)
	_G.AchievementFrameCloseButton = close
	ach.HeaderDetails = MOCK.NewObj("Frame", nil, ach)
	ach.HeaderDetails.TopTileStreaks = MOCK.NewObj("Texture", nil, ach.HeaderDetails)

	local achDef
	for _, d in ipairs(SK.WINDOWS) do if d.frame == "AchievementFrame" then achDef = d end end
	SK.SkinWindow(achDef)
	check("Achievement header creates gold points pill and hides TopTileStreaks",
		ach.SUISkin.achPill ~= nil and ach.HeaderDetails.TopTileStreaks._alpha == 0)

	-- WindowMover drags AchievementFrame when dragging AchievementFrame.Header
	local moved, stopped = false, false
	ach.StartMoving = function() moved = true end
	ach.StopMovingOrSizing = function() stopped = true end
	WM.HookAll()
	ach.Header:GetScript("OnMouseDown")(ach.Header, "LeftButton")
	ach.Header:GetScript("OnMouseUp")(ach.Header, "LeftButton")
	check("Dragging AchievementFrame.Header moves AchievementFrame", moved and stopped)

	-- Toast-style Achievement card
	local btn = MOCK.NewObj("Button", nil, UIParent)
	btn.id = 99999
	btn.completed = true
	btn.accountWide = true
	btn.saturatedStyle = "account"
	for _, k in ipairs({ "Background", "TitleBar", "Glow", "BottomTsunami1", "TopTsunami1", "RewardBackground", "TopEdge", "Center" }) do
		btn[k] = MOCK.NewObj("Texture", nil, btn)
	end
	btn.Label = MOCK.NewObj("FontString", nil, btn)
	btn.Description = MOCK.NewObj("FontString", nil, btn)
	btn.HiddenDescription = MOCK.NewObj("FontString", nil, btn)
	btn.Reward = MOCK.NewObj("FontString", nil, btn)
	btn.Reward:Show()
	btn.Icon = MOCK.NewObj("Frame", nil, btn)
	btn.Icon.texture = MOCK.NewObj("Texture", nil, btn.Icon)
	btn.Icon.frame = MOCK.NewObj("Texture", nil, btn.Icon)
	btn.Shield = MOCK.NewObj("Button", nil, btn)
	btn.Shield.Icon = MOCK.NewObj("Texture", nil, btn.Shield)
	btn.Shield.Points = MOCK.NewObj("FontString", nil, btn.Shield)
	btn.Shield.Points:SetText("50")
	btn.Shield.DateCompleted = MOCK.NewObj("FontString", nil, btn.Shield)
	btn.Highlight = MOCK.NewObj("Frame", nil, btn)
	btn.Highlight.Top = MOCK.NewObj("Texture", nil, btn.Highlight)
	local descR
	btn.Description.SetTextColor = function(_, r) descR = r end
	btn.Saturate = function(self) self.Description:SetTextColor(0, 0, 0, 1); self.TitleBar:SetAlpha(1) end

	SK.StyleAchievementCard(btn)
	check("Achievement card hides Blizzard parchment/frame/shield/highlight art",
		btn.Background._alpha == 0 and btn.TitleBar._alpha == 0 and btn.Icon.frame._alpha == 0
		and btn.Shield.Icon._alpha == 0 and btn.Highlight.Top._alpha == 0)
	check("Achievement card overrides Blizzard black description text to readable light color",
		descR and descR > 0.7, descR)

	-- Post-hook re-applies styling after Blizzard calls Saturate
	btn:Saturate()
	check("Achievement card post-hook restores flat look after Blizzard Saturate()",
		btn.TitleBar._alpha == 0 and descR and descR > 0.7)

	-- Expanded completed criteria and meta sub-achievement text recolored off black
	local critR, metaR, incompMetaR
	local crit = MOCK.NewObj("Frame", nil, UIParent)
	crit:Show()
	crit.Check = MOCK.NewObj("Texture", nil, crit); crit.Check:Show()
	crit.Name = MOCK.NewObj("FontString", nil, crit)
	crit.Name.SetTextColor = function(_, r) critR = r end
	local metaDone = MOCK.NewObj("Button", nil, UIParent)
	metaDone:Show()
	metaDone.Check = MOCK.NewObj("Texture", nil, metaDone); metaDone.Check:Show()
	metaDone.Label = MOCK.NewObj("FontString", nil, metaDone)
	metaDone.Label.SetTextColor = function(_, r) metaR = r end
	local metaTodo = MOCK.NewObj("Button", nil, UIParent)
	metaTodo:Show()
	metaTodo.Check = MOCK.NewObj("Texture", nil, metaTodo); metaTodo.Check:Hide()
	metaTodo.Label = MOCK.NewObj("FontString", nil, metaTodo)
	metaTodo.Label.SetTextColor = function(_, r) incompMetaR = r end
	SK.FixAchievementCriteriaColors({ completed = true, criterias = { crit }, metas = { metaDone, metaTodo } })
	check("Completed criteria and meta sub-achievement labels recolored off black (incomplete meta untouched)",
		critR and critR > 0.4 and metaR and metaR > 0.4 and incompMetaR == nil)

	-- Feat of Strength preview toast uses legendary orange (r=1, g=0.5, b=0)
	local fosToast = SK.PreviewToast("fos")
	local sr, sg, sb
	if fosToast and fosToast.card and fosToast.card.stripe then
		fosToast:Hide()
		local oldSCT = fosToast.card.stripe.SetColorTexture
		fosToast.card.stripe.SetColorTexture = function(_, r, g, b) sr, sg, sb = r, g, b end
		SK.PreviewToast("fos")
		fosToast.card.stripe.SetColorTexture = oldSCT
	end
	check("Feat of Strength toast uses legendary orange", sr == 1 and sg == 0.5 and sb == 0, tostring(sr) .. "," .. tostring(sg) .. "," .. tostring(sb))

	-- Summary page: hides parchment, styles headers, recent cards, and progress bars
	local summary = MOCK.NewObj("Frame", "AchievementFrameSummary", ach)
	summary.Background = MOCK.NewObj("Texture", nil, summary)
	_G.AchievementFrameSummary = summary
	local sHdr = MOCK.NewObj("Frame", "AchievementFrameSummaryAchievementsHeader", summary)
	local sHdrTex = MOCK.NewObj("Texture", "AchievementFrameSummaryAchievementsHeaderHeader", sHdr)
	local sHdrTitle = MOCK.NewObj("FontString", "AchievementFrameSummaryAchievementsHeaderTitle", sHdr)
	_G.AchievementFrameSummaryAchievementsHeader = sHdr
	_G.AchievementFrameSummaryAchievementsHeaderHeader = sHdrTex
	_G.AchievementFrameSummaryAchievementsHeaderTitle = sHdrTitle
	local sBar = MOCK.NewObj("StatusBar", "AchievementFrameSummaryCategoriesStatusBar", summary)
	local sBarL = MOCK.NewObj("Texture", "AchievementFrameSummaryCategoriesStatusBarLeft", sBar)
	_G.AchievementFrameSummaryCategoriesStatusBar = sBar
	_G.AchievementFrameSummaryCategoriesStatusBarLeft = sBarL
	local sCard = MOCK.NewObj("Button", "AchievementFrameSummaryAchievement1", summary)
	sCard.isSummary, sCard.saturatedStyle = true, "normal"
	sCard.Background = MOCK.NewObj("Texture", nil, sCard)
	sCard.Label = MOCK.NewObj("FontString", nil, sCard)
	sCard.Description = MOCK.NewObj("FontString", nil, sCard)
	sCard.DateCompleted = MOCK.NewObj("FontString", nil, sCard)
	sCard.Shield = MOCK.NewObj("Button", nil, sCard)
	sCard.Shield.Icon = MOCK.NewObj("Texture", nil, sCard.Shield)
	sCard.Shield.Points = MOCK.NewObj("FontString", nil, sCard.Shield)
	sCard.Shield.Points:SetText("10")
	_G.AchievementFrameSummaryAchievement1 = sCard
	SK.SkinAchievementSummary()
	check("Summary page hides parchment, ribbon header, bar cap art, and skins recent card",
		summary.Background._alpha == 0 and sHdrTex._alpha == 0 and sBarL._alpha == 0
		and sCard.Background._alpha == 0 and sCard.Shield.Icon._alpha == 0)

	_G.AchievementFrameSummary, _G.AchievementFrameSummaryAchievementsHeader = nil, nil
	_G.AchievementFrameSummaryAchievementsHeaderHeader, _G.AchievementFrameSummaryAchievementsHeaderTitle = nil, nil
	_G.AchievementFrameSummaryCategoriesStatusBar, _G.AchievementFrameSummaryCategoriesStatusBarLeft = nil, nil
	_G.AchievementFrameSummaryAchievement1 = nil
	_G.AchievementFrameCloseButton = nil

	-- Legacy achievements stay purple, Warband achievements stay regular gold, FoS stays legendary orange
	local oldCat, oldCatInfo = _G.GetAchievementCategory, _G.GetCategoryInfo
	_G.GetAchievementCategory = function(id)
		if id == 8801 then return 15236 end -- Legacy > Dungeons (parent 15234)
		if id == 8802 then return 15270 end -- FoS subcategory (parent 81)
		return 95 -- normal PvP
	end
	_G.GetCategoryInfo = function(cat)
		if cat == 15236 then return "Dungeons", 15234 end
		if cat == 15234 then return "Legacy", -1 end
		if cat == 15270 then return "PvP", 81 end
		if cat == 81 then return "Feats of Strength", -1 end
		return "PvP", -1
	end
	check("IsLegacyAchievement detects Legacy subcategory and excludes it from FoS",
		SK.IsLegacyAchievement(8801) == true and SK.IsFeatOfStrength(8801, 0) == false
		and SK.IsLegacyAchievement(8802) == false and SK.IsFeatOfStrength(8802, 0) == true)

	local function cardStripeRGB(id, pts, accountWide)
		local b = MOCK.NewObj("Button", nil, UIParent)
		b.id, b.completed, b.accountWide = id, true, accountWide
		b.saturatedStyle = accountWide and "account" or "normal"
		b.Shield = MOCK.NewObj("Button", nil, b)
		b.Shield.Points = MOCK.NewObj("FontString", nil, b.Shield)
		b.Shield.Points:SetText(pts > 0 and tostring(pts) or "")
		local cr, cg, cb
		local origCreate = b.CreateTexture
		b.CreateTexture = function(self, name, layer, tmpl, sub)
			local t = origCreate(self, name, layer, tmpl, sub)
			if layer == "ARTWORK" and sub == 1 then
				local origSCT = t.SetColorTexture
				t.SetColorTexture = function(s, r, g, bl, a) cr, cg, cb = r, g, bl; origSCT(s, r, g, bl, a) end
			end
			return t
		end
		SK.StyleAchievementCard(b)
		return cr, cg, cb
	end
	local lr, lg, lb = cardStripeRGB(8801, 0, false)
	check("Legacy card uses purple", lr == 0.8 and lg == 0.45 and lb == 1, tostring(lr) .. "," .. tostring(lg) .. "," .. tostring(lb))
	local wr, wg, wb = cardStripeRGB(8803, 25, true)
	check("Warband achievement card uses same gold as regular achievements", wr == 1 and wg == 0.8 and wb == 0.22, tostring(wr) .. "," .. tostring(wg) .. "," .. tostring(wb))
	local fr, fg, fb = cardStripeRGB(8802, 0, false)
	check("Feat of Strength card uses legendary orange", fr == 1 and fg == 0.5 and fb == 0, tostring(fr) .. "," .. tostring(fg) .. "," .. tostring(fb))
	_G.GetAchievementCategory, _G.GetCategoryInfo = oldCat, oldCatInfo

	-- OverlayPlayerCastingBarFrame (Activating Specialization / Changing Talents) flat castbar skin
	local ov = MOCK.NewObj("StatusBar", "OverlayPlayerCastingBarFrame", UIParent)
	ov.Border = MOCK.NewObj("Texture", nil, ov)
	ov.TextBorder = MOCK.NewObj("Texture", nil, ov)
	ov.Background = MOCK.NewObj("Texture", nil, ov)
	ov.Spark = MOCK.NewObj("Texture", nil, ov)
	ov.Text = MOCK.NewObj("FontString", nil, ov)
	local ovTex, ovW, ovH
	ov.SetStatusBarTexture = function(_, t) ovTex = t end
	local origSetSize = ov.SetSize
	ov.SetSize = function(s, w, h) ovW, ovH = w, h; origSetSize(s, w, h) end
	ov.SetLook = function(self) self.Border:SetAlpha(1); ovTex = "atlas" end
	_G.OverlayPlayerCastingBarFrame = ov
	SK.SkinOverlayCastbar()
	check("OverlayPlayerCastingBarFrame hides Blizzard border/spark and applies flat castbar texture",
		ov.Border._alpha == 0 and ov.TextBorder._alpha == 0 and ov.Spark._alpha == 0
		and ovTex == ns.TEXTURE and ovW >= 208 and ovH >= 18)
	ov:SetLook("OVERLAY")
	check("OverlayPlayerCastingBarFrame post-hook re-applies flat style after Blizzard SetLook",
		ov.Border._alpha == 0 and ovTex == ns.TEXTURE)
	_G.OverlayPlayerCastingBarFrame = nil
	flushErrors("Achievement header, dragging, and toast cards")
end

-- Statistics panel skin, tab label centering, and Reputation/Currency headers
do
	local SK = ns.Skins
	-- Statistics panel: strips parchment/borders and styles header + zebra stat rows
	local statsFrame = MOCK.NewObj("Frame", "AchievementFrameStats", UIParent)
	statsFrame.Background = MOCK.NewObj("Texture", nil, statsFrame)
	local statRow = MOCK.NewObj("Button", nil, statsFrame)
	statRow.Background = MOCK.NewObj("Texture", nil, statRow)
	statRow.Left = MOCK.NewObj("Texture", nil, statRow)
	statRow.Middle = MOCK.NewObj("Texture", nil, statRow)
	statRow.Right = MOCK.NewObj("Texture", nil, statRow)
	statRow.Title = MOCK.NewObj("FontString", nil, statRow)
	statRow.Text = MOCK.NewObj("FontString", nil, statRow)
	statRow.Value = MOCK.NewObj("FontString", nil, statRow)
	statRow.Value:SetText("1943")
	statRow.isHeader = true
	statRow.Init = function(self, d)
		self.isHeader = d and d.header or false
		self.Background:SetAlpha(1)
	end
	statsFrame.ScrollBox = MOCK.NewObj("Frame", nil, statsFrame)
	statsFrame.ScrollBox.ForEachFrame = function(_, fn) fn(statRow) end
	statsFrame.ScrollBox.Update = function() end
	_G.AchievementFrameStats = statsFrame
	SK.SkinAchievementStats()
	check("Statistics panel strips parchment and hides stat row Blizzard textures",
		statsFrame.Background._alpha == 0 and statRow.Background._alpha == 0 and statRow.Left._alpha == 0)
	statRow:Init({ header = false, colorIndex = 1 })
	check("Statistics row Init post-hook keeps Blizzard Background hidden", statRow.Background._alpha == 0)
	_G.AchievementFrameStats = nil

	-- Tab label stays locked at CENTER of flat tab box on both selected and unselected states
	local tabBtn = MOCK.NewObj("Button", nil, UIParent)
	tabBtn.Text = MOCK.NewObj("FontString", nil, tabBtn)
	local tabPt, tabRel, tabX, tabY
	tabBtn.Text.SetPoint = function(_, p, rel, _, x, y) tabPt, tabRel, tabX, tabY = p, rel, x, y end
	tabBtn.SUIFlat = MOCK.NewObj("Frame", nil, tabBtn)
	tabBtn.SUIFlat.tex = MOCK.NewObj("Texture", nil, tabBtn.SUIFlat)
	SK.PaintTab(tabBtn, true)
	local selOk = (tabPt == "CENTER" and tabRel == tabBtn.SUIFlat and tabX == 0 and tabY == 0)
	SK.PaintTab(tabBtn, false)
	local unselOk = (tabPt == "CENTER" and tabRel == tabBtn.SUIFlat and tabX == 0 and tabY == 0)
	check("PaintTab centers label identically in selected and unselected states", selOk and unselOk)

	-- CharacterFrame Reputation/Currency header band shows only when PaperDollFrame is hidden and centers TitleText
	local oldCF, oldPD = _G.CharacterFrame, _G.PaperDollFrame
	local cf = MOCK.NewObj("Frame", "CharacterFrame", UIParent)
	cf.Inset = MOCK.NewObj("Frame", nil, cf)
	cf.SUIFlat = MOCK.NewObj("Frame", nil, cf)
	cf.SUIFlat:SetWidth(360)
	cf.TitleContainer = MOCK.NewObj("Frame", nil, cf)
	cf.TitleContainer.TitleText = MOCK.NewObj("FontString", nil, cf.TitleContainer)
	local tPt, tRel
	cf.TitleContainer.TitleText.SetPoint = function(_, p, rel) tPt, tRel = p, rel end
	local pd = MOCK.NewObj("Frame", "PaperDollFrame", cf)
	pd:Hide()
	_G.CharacterFrame, _G.PaperDollFrame = cf, pd
	ns.CharacterSheet.CenterHeader()
	check("Reputation/Currency tab shows plum header band and centers title on it",
		cf.SUISubHeader ~= nil and cf.SUISubHeader:IsShown() and tPt == "CENTER" and tRel == cf.SUISubHeader)
	pd:Show()
	ns.CharacterSheet.CenterHeader()
	check("Main Character tab hides sub-tab header band (keeps Character page styling untouched)",
		not cf.SUISubHeader:IsShown())
	_G.CharacterFrame, _G.PaperDollFrame = oldCF, oldPD

	flushErrors("Statistics skin, tab centering, and Rep/Currency headers")
end

-- Adventure Guide tabs, Achievement tab text re-centering, Game Menu, and SettingsPanel (Options)
do
	local SK = ns.Skins

	-- Achievement tab label re-centered after AchievementFrame_UpdateTabs shifts it down (keeps native tab font size)
	local achTab1 = MOCK.NewObj("Button", "AchievementFrameTab1", _G.AchievementFrame)
	achTab1.Text = MOCK.NewObj("FontString", nil, achTab1)
	achTab1.SUIFlat = MOCK.NewObj("Frame", nil, achTab1)
	achTab1.SUIFlat.tex = MOCK.NewObj("Texture", nil, achTab1.SUIFlat)
	local atPt, atRel, atY, atFontSize
	achTab1.Text.SetPoint = function(_, p, rel, _, _, y) atPt, atRel, atY = p, rel, y end
	achTab1.Text.SetFont = function(_, _, sz) atFontSize = sz end
	_G.AchievementFrameTab1 = achTab1
	SK.AchievementTitleForTab()
	check("AchievementTitleForTab centers AchievementFrameTab1 label without inflating font size",
		atPt == "CENTER" and atRel == achTab1.SUIFlat and atY == 0 and atFontSize == nil)
	_G.AchievementFrameTab1 = nil

	-- Adventure Guide (EncounterJournal) skins all 7 bottom tabs
	local ej = MOCK.NewObj("Frame", "EncounterJournal", UIParent)
	ej.JourneysTab = MOCK.NewObj("Button", nil, ej)
	ej.MonthlyActivitiesTab = MOCK.NewObj("Button", nil, ej)
	ej.suggestTab = MOCK.NewObj("Button", nil, ej)
	ej.dungeonsTab = MOCK.NewObj("Button", nil, ej)
	ej.raidsTab = MOCK.NewObj("Button", nil, ej)
	ej.LootJournalTab = MOCK.NewObj("Button", nil, ej)
	ej.TutorialsTab = MOCK.NewObj("Button", nil, ej)
	ej.JourneysTab.LeftDisabled = MOCK.NewObj("Texture", nil, ej.JourneysTab)
	_G.EncounterJournal = ej
	local ejDef
	for _, d in ipairs(SK.WINDOWS) do if d.frame == "EncounterJournal" then ejDef = d end end
	SK.SkinWindow(ejDef)
	check("EncounterJournal skins all bottom tabs and hides disabled tab art",
		ej.JourneysTab.SUIFlat ~= nil and ej.MonthlyActivitiesTab.SUIFlat ~= nil
		and ej.suggestTab.SUIFlat ~= nil and ej.dungeonsTab.SUIFlat ~= nil
		and ej.raidsTab.SUIFlat ~= nil and ej.LootJournalTab.SUIFlat ~= nil
		and ej.TutorialsTab.SUIFlat ~= nil and ej.JourneysTab.LeftDisabled._alpha == 0)
	_G.EncounterJournal = nil

	-- GameMenuFrame: safe full skin (header band + pooled flat buttons, zero fields written on frame)
	local gm = MOCK.NewObj("Frame", "GameMenuFrame", UIParent)
	gm.Border = MOCK.NewObj("Frame", nil, gm)
	gm.Header = MOCK.NewObj("Frame", nil, gm)
	gm.Header.CenterBG = MOCK.NewObj("Texture", nil, gm.Header)
	gm.Header.Text = MOCK.NewObj("FontString", nil, gm.Header)
	local gmBtn = MOCK.NewObj("Button", nil, gm)
	gmBtn.Left = MOCK.NewObj("Texture", nil, gmBtn)
	gmBtn.Center = MOCK.NewObj("Texture", nil, gmBtn)
	gmBtn.Right = MOCK.NewObj("Texture", nil, gmBtn)
	gmBtn.Text = MOCK.NewObj("FontString", nil, gmBtn)
	gm.buttonPool = {
		EnumerateActive = function()
			local done
			return function() if not done then done = true; return gmBtn end end
		end,
	}
	gm.InitButtons = function()
		gmBtn.Left:SetAlpha(1)
		gmBtn.Center:SetAlpha(1)
		gmBtn:SetScript("OnEnter", nil)
	end
	_G.GameMenuFrame = gm
	local gmDef
	for _, d in ipairs(SK.WINDOWS) do if d.frame == "GameMenuFrame" then gmDef = d end end
	SK.SkinWindow(gmDef)
	check("GameMenuFrame skinned safely with plum header and flat buttons (Center slice hidden, no fields written)",
		SK.GetBackdrop(gm) ~= nil and SK.GetBackdrop(gm).band ~= nil and SK.GetBackdrop(gm).ignoreInLayout == true
		and gm.Border._alpha == 0 and gm.Header.CenterBG._alpha == 0
		and gmBtn.Left._alpha == 0 and gmBtn.Center._alpha == 0 and gmBtn.Right._alpha == 0
		and rawget(gm, "SUISkin") == nil and rawget(gm, "SUISkinned") == nil)
	gm:InitButtons()
	check("GameMenuFrame InitButtons post-hook keeps ThreeSlice Center hidden and re-attaches hover hook",
		gmBtn.Left._alpha == 0 and gmBtn.Center._alpha == 0 and gmBtn:GetScript("OnEnter") ~= nil)
	_G.GameMenuFrame = nil

	-- SettingsPanel (Options): safe skin with header, Game/AddOns tabs, buttons, and inset panels
	local sp = MOCK.NewObj("Frame", "SettingsPanel", UIParent)
	sp.Bg = MOCK.NewObj("Frame", nil, sp)
	sp.NineSlice = MOCK.NewObj("Frame", nil, sp)
	sp.NineSlice.TopEdge = MOCK.NewObj("Texture", nil, sp.NineSlice)
	sp.NineSlice.Text = MOCK.NewObj("FontString", nil, sp.NineSlice)
	sp.GameTab = MOCK.NewObj("Button", nil, sp)
	sp.GameTab.Left = MOCK.NewObj("Texture", nil, sp.GameTab)
	sp.GameTab.Text = MOCK.NewObj("FontString", nil, sp.GameTab)
	sp.GameTab.SetSelected = function() end
	local spTabY
	sp.GameTab.SetPoint = function(_, _, _, _, _, y) spTabY = y end
	sp.AddOnsTab = MOCK.NewObj("Button", nil, sp)
	sp.AddOnsTab.Left = MOCK.NewObj("Texture", nil, sp.AddOnsTab)
	sp.AddOnsTab.Text = MOCK.NewObj("FontString", nil, sp.AddOnsTab)
	sp.CloseButton = MOCK.NewObj("Button", nil, sp)
	sp.CloseButton.Left = MOCK.NewObj("Texture", nil, sp.CloseButton)
	sp.ApplyButton = MOCK.NewObj("Button", nil, sp)
	sp.CategoryList = MOCK.NewObj("Frame", nil, sp)
	sp.Container = MOCK.NewObj("Frame", nil, sp)
	sp.Container.SettingsList = { Header = { DefaultsButton = MOCK.NewObj("Button", nil, sp.Container) } }
	sp.Container.SettingsList.Header.DefaultsButton.Left = MOCK.NewObj("Texture", nil, sp.Container.SettingsList.Header.DefaultsButton)
	_G.SettingsPanel = sp
	local spDef
	for _, d in ipairs(SK.WINDOWS) do if d.frame == "SettingsPanel" then spDef = d end end
	SK.SkinWindow(spDef)
	check("SettingsPanel skinned safely with header, tabs below accent line, flat buttons, and zero frame fields",
		SK.GetBackdrop(sp) ~= nil and SK.GetBackdrop(sp).band ~= nil
		and sp.Bg._alpha == 0 and sp.NineSlice.TopEdge._alpha == 0
		and sp.GameTab.Left._alpha == 0 and sp.AddOnsTab.Left._alpha == 0
		and spTabY == -33 and sp.GameTab:GetHeight() == 28 and sp.AddOnsTab:GetHeight() == 28
		and sp.CloseButton.Left._alpha == 0
		and sp.Container.SettingsList.Header.DefaultsButton.Left._alpha == 0
		and rawget(sp, "SUISkin") == nil and rawget(sp, "SUISkinned") == nil)
	_G.SettingsPanel = nil

	flushErrors("Adventure Guide tabs, Game Menu, and Options skin")
end

-- Character Sheet right sidebar panes (Titles & Equipment Sets) + AddOns & Support window skins
do
	local CS = ns.CharacterSheet
	local SK = ns.Skins

	-- Titles and Equipment Sets stretch to the bottom of CharacterFrameInsetRight
	local origPdf, origIr = _G.PaperDollFrame, _G.CharacterFrameInsetRight
	local ir = MOCK.NewObj("Frame", "CharacterFrameInsetRight", UIParent)
	local pdf = MOCK.NewObj("Frame", "PaperDollFrame", UIParent)
	pdf.TitleManagerPane = MOCK.NewObj("Frame", nil, pdf)
	pdf.TitleManagerPane.ScrollBox = MOCK.NewObj("Frame", nil, pdf.TitleManagerPane)
	pdf.EquipmentManagerPane = MOCK.NewObj("Frame", nil, pdf)
	pdf.EquipmentManagerPane.ScrollBox = MOCK.NewObj("Frame", nil, pdf.EquipmentManagerPane)
	pdf.EquipmentManagerPane.ScrollBar = MOCK.NewObj("Frame", nil, pdf.EquipmentManagerPane)
	local tmBottom, emBottom, emBarBottom
	pdf.TitleManagerPane.ScrollBox.SetPoint = function(_, p, rel, rp, _, y)
		if p == "BOTTOMLEFT" then tmBottom = { rel = rel, rp = rp, y = y } end
	end
	pdf.EquipmentManagerPane.ScrollBox.SetPoint = function(_, p, rel, rp, _, y)
		if p == "BOTTOMLEFT" then emBottom = { rel = rel, rp = rp, y = y } end
	end
	pdf.EquipmentManagerPane.ScrollBar.SetPoint = function(_, p, rel, rp, _, y)
		if p == "BOTTOMLEFT" then emBarBottom = { rel = rel, rp = rp, y = y } end
	end
	_G.PaperDollFrame, _G.CharacterFrameInsetRight = pdf, ir
	CS.LayoutSidebarPanes()
	local _, eh = CS.Extra()
	check("TitleManagerPane & ScrollBox stretch to bottom of CharacterFrameInsetRight",
		pdf.TitleManagerPane:GetHeight() == 354 + eh
		and tmBottom and tmBottom.rel == ir and tmBottom.rp == "BOTTOMLEFT" and tmBottom.y == 4)
	check("EquipmentManagerPane ScrollBox & ScrollBar stretch to bottom of CharacterFrameInsetRight",
		pdf.EquipmentManagerPane:GetHeight() == 331 + eh
		and emBottom and emBottom.rel == ir and emBottom.rp == "BOTTOMLEFT" and emBottom.y == 4
		and emBarBottom and emBarBottom.rel == pdf.EquipmentManagerPane.ScrollBox and emBarBottom.y == 4)
	_G.PaperDollFrame, _G.CharacterFrameInsetRight = origPdf, origIr

	-- AddonList: safe skin with plum header, flat buttons, ScrollBox inset, zero fields written
	local al = MOCK.NewObj("Frame", "AddonList", UIParent)
	al.NineSlice = MOCK.NewObj("Frame", nil, al)
	al.Bg = MOCK.NewObj("Frame", nil, al)
	al.TitleContainer = MOCK.NewObj("Frame", nil, al)
	al.TitleContainer.TitleText = MOCK.NewObj("FontString", nil, al.TitleContainer)
	al.EnableAllButton = MOCK.NewObj("Button", nil, al)
	al.EnableAllButton.Center = MOCK.NewObj("Texture", nil, al.EnableAllButton)
	al.DisableAllButton = MOCK.NewObj("Button", nil, al)
	al.OkayButton = MOCK.NewObj("Button", nil, al)
	al.CancelButton = MOCK.NewObj("Button", nil, al)
	al.ScrollBox = MOCK.NewObj("Frame", nil, al)
	_G.AddonList = al
	local alDef
	for _, d in ipairs(SK.WINDOWS) do if d.frame == "AddonList" then alDef = d end end
	SK.SkinWindow(alDef)
	check("AddonList skinned safely with header, flat buttons (Center hidden), and zero fields",
		SK.GetBackdrop(al) ~= nil and SK.GetBackdrop(al).band ~= nil
		and al.NineSlice._alpha == 0 and al.Bg._alpha == 0
		and al.EnableAllButton.Center._alpha == 0
		and rawget(al, "SUISkin") == nil and rawget(al, "SUISkinned") == nil)
	_G.AddonList = nil

	-- HelpFrame (Support): safe outer frame skin + Browser inset cleanly below plum header
	local hf = MOCK.NewObj("Frame", "HelpFrame", UIParent)
	hf.NineSlice = MOCK.NewObj("Frame", nil, hf)
	hf.Bg = MOCK.NewObj("Frame", nil, hf)
	hf.TitleContainer = MOCK.NewObj("Frame", nil, hf)
	hf.TitleContainer.TitleText = MOCK.NewObj("FontString", nil, hf.TitleContainer)
	hf.Browser = MOCK.NewObj("Frame", nil, hf)
	hf.Browser.BrowserInset = MOCK.NewObj("Frame", nil, hf.Browser)
	hf.Browser.BrowserInset.NineSlice = MOCK.NewObj("Frame", nil, hf.Browser.BrowserInset)
	local hfBrowserTopY
	hf.Browser.SetPoint = function(_, p, _, _, _, y)
		if p == "TOPLEFT" then hfBrowserTopY = y end
	end
	_G.HelpFrame = hf
	local hfDef
	for _, d in ipairs(SK.WINDOWS) do if d.frame == "HelpFrame" then hfDef = d end end
	SK.SkinWindow(hfDef)
	check("HelpFrame skinned safely with header, Browser offset below header, and zero fields",
		SK.GetBackdrop(hf) ~= nil and SK.GetBackdrop(hf).band ~= nil
		and hf.NineSlice._alpha == 0 and hf.Browser.BrowserInset.NineSlice._alpha == 0
		and hfBrowserTopY == -28
		and rawget(hf, "SUISkin") == nil and rawget(hf, "SUISkinned") == nil)
	_G.HelpFrame = nil

	flushErrors("Sidebar panes, AddonList, and HelpFrame skin")
end

-- Achievement card borders stay >=1 physical pixel across window scales (no sub-pixel drop-out)
do
	local SK = ns.Skins
	local origPhys = rawget(_G, "GetPhysicalScreenSize")
	_G.GetPhysicalScreenSize = function() return 2560, 1440 end

	local cardBtn = MOCK.NewObj("Button", nil, UIParent)
	local effScale = 1.0
	cardBtn.GetEffectiveScale = function() return effScale end
	cardBtn.completed = true
	cardBtn.id = 99999
	cardBtn.Label = MOCK.NewObj("FontString", nil, cardBtn)
	cardBtn.Shield = MOCK.NewObj("Frame", nil, cardBtn)
	cardBtn.Shield.Points = MOCK.NewObj("FontString", nil, cardBtn.Shield)
	cardBtn.Shield.Points:SetText("10")

	local snapped, bias
	local origCreateTex = cardBtn.CreateTexture
	local capturedBorders = {}
	cardBtn.CreateTexture = function(self, name, layer, tmpl, sub)
		local t = origCreateTex(self, name, layer, tmpl, sub)
		t.SetSnapToPixelGrid = function(_, v) snapped = v end
		t.SetTexelSnappingBias = function(_, v) bias = v end
		if layer == "ARTWORK" and sub == 2 then capturedBorders[#capturedBorders + 1] = t end
		return t
	end

	SK.StyleAchievementCard(cardBtn)
	local hAt1 = capturedBorders[2] and capturedBorders[2]:GetHeight() or 0
	effScale = 0.75
	SK.SyncAchievementBorderScales()
	local hAt075 = capturedBorders[2] and capturedBorders[2]:GetHeight() or 0

	check("Achievement card borders disable pixel grid snapping to avoid sub-pixel drop-out",
		snapped == false and bias == 0)
	check("Achievement card bottom border grows in UI units when scaled down to stay >1 physical px",
		hAt1 > 0 and hAt075 > hAt1 * 1.25 and (hAt075 * 0.75 * 1440 / 768) > 1.0)

	_G.GetPhysicalScreenSize = origPhys
	flushErrors("Achievement card border scaling")
end

-- Flat Stinkie close buttons across skinned windows (Options, Character, Bags, WorldMap, etc.)
do
	local SK = ns.Skins

	-- SettingsPanel uses ClosePanelButton for the top-right X (leaves bottom-right CloseButton text button intact)
	local sp = MOCK.NewObj("Frame", "SettingsPanel", UIParent)
	sp.Bg = MOCK.NewObj("Frame", nil, sp)
	sp.NineSlice = MOCK.NewObj("Frame", nil, sp)
	sp.ClosePanelButton = MOCK.NewObj("Button", nil, sp)
	local spXNorm = MOCK.NewObj("Texture", nil, sp.ClosePanelButton)
	sp.ClosePanelButton.GetNormalTexture = function() return spXNorm end
	sp.CloseButton = MOCK.NewObj("Button", nil, sp)
	sp.CloseButton.Left = MOCK.NewObj("Texture", nil, sp.CloseButton)
	_G.SettingsPanel = sp
	local spDef
	for _, d in ipairs(SK.WINDOWS) do if d.frame == "SettingsPanel" then spDef = d end end
	SK.SkinWindow(spDef)
	check("SettingsPanel skins ClosePanelButton with flat Stinkie X without touching CloseButton as X",
		ns.GetCloseButtonSkin(sp.ClosePanelButton) ~= nil
		and spXNorm._alpha == 0
		and ns.GetCloseButtonSkin(sp.CloseButton) == nil
		and rawget(sp.ClosePanelButton, "SUIBorder") == nil)
	_G.SettingsPanel = nil

	-- Bags (ContainerFrameCombinedBags) skins CloseButton cleanly without writing fields
	local bag = MOCK.NewObj("Frame", "ContainerFrameCombinedBags", UIParent)
	bag.CloseButton = MOCK.NewObj("Button", nil, bag)
	local bagNorm = MOCK.NewObj("Texture", nil, bag.CloseButton)
	bag.CloseButton.GetNormalTexture = function() return bagNorm end
	_G.ContainerFrameCombinedBags = bag
	local bagDef
	for _, d in ipairs(SK.WINDOWS) do if d.frame == "ContainerFrameCombinedBags" then bagDef = d end end
	SK.SkinWindow(bagDef)
	check("Bags CloseButton gets flat Stinkie X skin safely (no fields written on button)",
		ns.GetCloseButtonSkin(bag.CloseButton) ~= nil
		and bagNorm._alpha == 0
		and rawget(bag.CloseButton, "SUISkin") == nil)
	_G.ContainerFrameCombinedBags = nil

	-- WorldMapFrame finds BorderFrame.CloseButton
	local wm = MOCK.NewObj("Frame", "WorldMapFrame", UIParent)
	wm.BorderFrame = MOCK.NewObj("Frame", nil, wm)
	wm.BorderFrame.CloseButton = MOCK.NewObj("Button", nil, wm.BorderFrame)
	SK.SkinFrameCloseButton(wm, "WorldMapFrame")
	check("WorldMapFrame skins BorderFrame.CloseButton",
		ns.GetCloseButtonSkin(wm.BorderFrame.CloseButton) ~= nil)

	flushErrors("Flat Stinkie close buttons")
end

-- CharacterFrame UpdateSize preserves extra inset width when stats sidebar is collapsed + minimap icon
do
	local CS = ns.CharacterSheet
	local cf = _G.CharacterFrame
	local origCollapsed = ns.db.character.collapsed
	local origRoomy = ns.db.character.roomy
	local origExtraW = ns.db.character.extraWidth
	ns.db.character.collapsed = true
	ns.db.character.roomy = true
	ns.db.character.extraWidth = 100
	if cf and cf.UpdateSize and cf.Inset then
		local origSetPt = cf.Inset.SetPoint
		local lastX
		cf.Inset.SetPoint = function(self, pt, rel, rp, x, y)
			if pt == "BOTTOMRIGHT" then lastX = x end
			return origSetPt(self, pt, rel, rp, x, y)
		end
		cf.activeSubframe = "PaperDollFrame"
		cf:UpdateSize()
		cf.Inset.SetPoint = origSetPt
		local panelW = tonumber(PANEL_DEFAULT_WIDTH) or 338
		local offR = tonumber(PANEL_INSET_RIGHT_OFFSET) or -6
		check("CharacterFrame UpdateSize preserves extraWidth on Inset when collapsed",
			lastX == panelW + offR + 100 and cf:GetWidth() == panelW + 100)
	end
	ns.db.character.collapsed = origCollapsed
	ns.db.character.roomy = origRoomy
	ns.db.character.extraWidth = origExtraW
	CS.ApplyCollapse()
	CS.ApplyLayout()

	check("Minimap button uses Stinkie face logo texture with circular mask and ring",
		ns.MinimapButton and ns.MinimapButton.button
		and ns.MinimapButton.button.icon:GetTexture() == ns.MEDIA.logo
		and ns.MinimapButton.button.mask ~= nil
		and ns.MinimapButton.button.ring ~= nil)

	-- Collapse button gets initial "<" label immediately on creation (even before clicking)
	if CS.collapseButton and CS.collapseButton.text then
		local t = CS.collapseButton.text:GetText()
		check("CharacterSheet collapse button has initial arrow text", t == "<" or t == ">")
	end

	-- SkinCloseButton calls SetFont before SetText so WoW never throws "Font not set"
	local cbBtn = MOCK.NewObj("Button", nil, UIParent)
	local origNewFS = nil
	local fontBeforeText = true
	local box = ns.SkinCloseButton(cbBtn)
	check("SkinCloseButton creates box without error", box ~= nil)
	local cbBtn2 = MOCK.NewObj("Button", nil, UIParent)
	local origCreateFrame = _G.CreateFrame
	_G.CreateFrame = function(...)
		local f = origCreateFrame(...)
		local origCFS = f.CreateFontString
		f.CreateFontString = function(self, ...)
			local fs = origCFS(self, ...)
			local hasFont = false
			local origSF, origST = fs.SetFont, fs.SetText
			fs.SetFont = function(s, ...) hasFont = true; return origSF(s, ...) end
			fs.SetText = function(s, ...)
				if not hasFont then fontBeforeText = false end
				return origST(s, ...)
			end
			return fs
		end
		return f
	end
	ns.SkinCloseButton(cbBtn2)
	_G.CreateFrame = origCreateFrame
	check("SkinCloseButton sets Font before SetText (avoids WoW 'Font not set' error)", fontBeforeText)
	flushErrors("Collapsed CharacterFrame inset, collapse arrow, close button font order, and round minimap icon")
end

-- WorldMap coords centered on ScrollContainer, Stinkie arrow button on Map, M+ Current Season rotation, and Current Streak card
do
	local QA = ns.QuestArrow
	local SK = ns.Skins
	local D = StinkieUI_History and StinkieUI_History.Data

	-- WorldMap coords anchor to WorldMapFrame.ScrollContainer so they stay centered when Quest Log is open
	local origMap = _G.WorldMapFrame
	local origCoords = QA.mapCoords
	local map = MOCK.NewObj("Frame", "WorldMapFrame", UIParent)
	map.ScrollContainer = MOCK.NewObj("Frame", nil, map)
	map.BorderFrame = MOCK.NewObj("Frame", nil, map)
	map.BorderFrame.MaximizeMinimizeFrame = MOCK.NewObj("Frame", nil, map.BorderFrame)
	map.BorderFrame.MaximizeMinimizeFrame.MaximizeButton = MOCK.NewObj("Button", nil, map.BorderFrame.MaximizeMinimizeFrame)
	map.BorderFrame.MaximizeMinimizeFrame.MinimizeButton = MOCK.NewObj("Button", nil, map.BorderFrame.MaximizeMinimizeFrame)
	local maxNorm = MOCK.NewObj("Texture", nil, map.BorderFrame.MaximizeMinimizeFrame.MaximizeButton)
	map.BorderFrame.MaximizeMinimizeFrame.MaximizeButton.GetNormalTexture = function() return maxNorm end
	_G.WorldMapFrame = map
	QA.mapCoords = nil
	local origCoordCfg = ns.db.misc.questArrow.worldMapCoords
	ns.db.misc.questArrow.worldMapCoords = true
	QA.ApplyMapCoords()
	local coordAnchor
	QA.mapCoords.SetPoint = function(_, pt, rel) if pt == "BOTTOM" then coordAnchor = rel end end
	QA.AnchorMapCoords()
	check("WorldMap coords bar anchors to ScrollContainer (stays centered when Quest Log is shown)",
		coordAnchor == map.ScrollContainer)
	ns.db.misc.questArrow.worldMapCoords = origCoordCfg
	QA.mapCoords = origCoords

	-- Map Maximize/Minimize arrow buttons get Stinkie flat arrow skin safely
	local mapDef
	for _, d in ipairs(SK.WINDOWS) do if d.frame == "WorldMapFrame" then mapDef = d end end
	SK.SkinWindow(mapDef)
	check("WorldMapFrame Maximize and Minimize buttons get flat Stinkie arrow skins (no fields written)",
		ns.GetArrowButtonSkin(map.BorderFrame.MaximizeMinimizeFrame.MaximizeButton) ~= nil
		and ns.GetArrowButtonSkin(map.BorderFrame.MaximizeMinimizeFrame.MinimizeButton) ~= nil
		and maxNorm._alpha == 0
		and rawget(map.BorderFrame.MaximizeMinimizeFrame.MaximizeButton, "SUIBorder") == nil)
	_G.WorldMapFrame = origMap

	-- All 8 Midnight S2 M+ rotation dungeons match Current Season even if s.season was nil
	if D then
		D.ResetMPlusRotationCache()
		local s2Dungeons = {
			"The Blinding Vale", "Temple of Sethraliss", "Voidscar Arena", "Kings' Rest",
			"Ruby Life Pools", "Murder Row", "Den of Nalorakk", "Altar of Fangs",
		}
		local allIn = true
		for _, name in ipairs(s2Dungeons) do
			local run = { mode = "mplus", bracket = "mplus", map = name, season = nil, t = 1000000 }
			if not D.Match(run, { mode = "mplus", season = 17, seasonIsCurrent = true, currentSeasonMinT = 900000 }) then
				allIn = false
			end
		end
		check("All 8 Midnight S2 M+ dungeons match Current Season even without a season tag", allIn)
		local oldDungeon = { mode = "mplus", bracket = "mplus", map = "The Dawnbreaker", season = 14, t = 500000 }
		check("Old rotation dungeon from previous season stays excluded from Current Season",
			not D.Match(oldDungeon, { mode = "mplus", season = 17, seasonIsCurrent = true, currentSeasonMinT = 900000 }))
	end

	flushErrors("Map coords centering, map arrow button, and M+ Current Season rotation")
end

-- Minimap toggle hides/shows PlayerCoords cleanly
do
	local MM = ns.MinimapSkin
	local origCluster = _G.MinimapCluster
	local coords = MOCK.NewObj("Frame", nil, Minimap)
	_G.MinimapCluster = { MinimapContainer = { PlayerCoords = coords } }
	local origCoordsCfg = ns.db.minimap.coords
	ns.db.minimap.coords = true
	Minimap:Hide()
	MM.SyncCoordsVisibility()
	check("Minimap toggle off hides PlayerCoords via alpha", coords:GetAlpha() == 0)
	Minimap:Show()
	MM.SyncCoordsVisibility()
	check("Minimap toggle on restores PlayerCoords when coords enabled", coords:GetAlpha() == 1)
	ns.db.minimap.coords = false
	MM.SyncCoordsVisibility()
	check("Minimap toggle on keeps PlayerCoords hidden when coords disabled", coords:GetAlpha() == 0)
	ns.db.minimap.coords = origCoordsCfg
	_G.MinimapCluster = origCluster
	flushErrors("Minimap toggle coords visibility")
end

-- Options flat header (no glow/sparkle, omits profile) & About mouseover toast card
do
	ns:ToggleOptions()
	local w = ns.Options and ns.Options.window
	local subText = w and w.subtitle and w.subtitle:GetText() or ""
	check("Options header subtitle omits profile name and has no header sparkle",
		subText ~= "" and not subText:find("profile:", 1, true) and w.headerSparkle == nil)
	check("Options sidebar has About button and selectable About page",
		ns.Options.aboutButton ~= nil and ns.Options.SelectPageByName("About") == true)
	local hero = ns.Options.aboutHero
	check("About hero box omits version and has mouseover achievement-toast flash (no stars)",
		hero and hero.titleText and not (hero.titleText:GetText() or ""):find(tostring(ns.version), 1, true)
		and hero.toastAnim and hero.toastAnim.glowAG and hero.toastAnim.flashAG and hero.toastAnim.shineAG and hero.toastAnim.sparkleAGs == nil
		and hero:GetScript("OnEnter") ~= nil and hero:GetScript("OnLeave") ~= nil)
	if hero and hero.toastAnim then
		hero.toastAnim.play()
		hero.toastAnim.stop()
	end
	if w and w:IsShown() then w:Hide() end
	flushErrors("Options flat header & About toast")
end

-- Visual theme system (Stinkie Flat / WoW Plus), secret-size backdrop safety & toast inner glow
do
	check("Three themes registered: flat, wowPlus, blizzardTools (unknown falls back to flat)",
		ns.THEMES and #ns.THEMES == 3 and ns.Theme("flat").name == "Stinkie Flat"
		and ns.Theme("wowPlus").name == "WoW Plus"
		and ns.Theme("blizzardTools").name == "WoW Default (Tools Only)"
		and ns.Theme("wowDefault").id == "flat")

	local origTheme = ns.db.theme
	local origFont = ns.db.font

	-- WoW Plus
	ns.db.theme = "wowPlus"
	ns.InvalidateFont()
	check("WoW Plus uses Blizzard statusbar texture", ns.GetBarTexture():find("UI%-StatusBar") ~= nil)
	local fPlus = CreateFrame("Frame", nil, UIParent)
	fPlus:SetSize(180, 40)
	local bdPlus = ns.CreateBackdrop(fPlus)
	local barPlus = ns.CreateBar(fPlus)
	check("WoW Plus adds curved gold backdrop, panel gloss, and glossy bars",
		bdPlus and bdPlus.backdrop ~= nil and bdPlus.backdrop:IsShown() and bdPlus.gloss ~= nil
		and barPlus and barPlus.SUIGloss ~= nil and barPlus.SUIShade ~= nil)
	-- flatOnly & secret-sized frames must NEVER spawn BackdropTemplate (avoids Midnight Backdrop.lua secret width crash)
	local fFlat = CreateFrame("Frame", nil, UIParent)
	fFlat:SetSize(180, 20)
	local bdFlat = ns.CreateBackdrop(fFlat, 0, true)
	local fSecret = CreateFrame("Frame", nil, UIParent)
	fSecret.GetWidth = function() return { __secret = true } end
	fSecret.GetHeight = function() return { __secret = true } end
	local bdSecret = ns.CreateBackdrop(fSecret, 0)
	check("flatOnly and secret-sized frames skip BackdropTemplate safely",
		bdFlat and bdFlat.backdrop == nil and bdSecret and bdSecret.backdrop == nil)
	local pf = ns.UF and ns.UF.frames and ns.UF.frames.player
	if pf then
		ns.UF.Layout(pf, ns.db.units.player)
		check("WoW Plus shows circular portrait frame on player unit frame",
			pf.PortraitFrame ~= nil and pf.PortraitFrame:IsShown()
			and pf.PortraitFrame.tex._portraitUnit == "player")
	end
	local plusClose = CreateFrame("Button", nil, UIParent)
	check("WoW Plus skins close button in obsidian-gold", ns.SkinCloseButton(plusClose) ~= nil)

	-- Restore flat theme and verify default portrait stays square 2D on player/target/pet/party
	ns.db.theme = origTheme
	ns.db.font = origFont
	ns.InvalidateFont()
	check("Portrait defaults: enabled square flat 2D on player, target, pet, party; off on focus",
		ns.defaults.units.player.portrait == true and ns.defaults.units.player.portraitShape == "square"
		and ns.defaults.units.player.portraitStyle == "flat"
		and ns.defaults.units.target.portrait == true and ns.defaults.units.pet.portrait == true
		and ns.defaults.party.portrait == true and ns.defaults.party.portraitShape == "square"
		and ns.defaults.units.focus.portrait == false)

	-- Rebuilt gilded achievement toast has corner brackets, crisp icon flash, continuous gliding rails (no breathing/halo)
	local pToast = ns.Skins and ns.Skins.PreviewToast("achievement")
	check("Gilded achievement toast has corner brackets, icon flash, racing & gliding rails, no breathing/halo",
		pToast and pToast.card.corners and #pToast.card.corners == 8
		and pToast.card.iconHalo == nil and pToast.card.burstHolder == nil and pToast.card.crownHolder == nil
		and pToast.card.iconFlash and pToast.card.iconFlash:IsShown()
		and pToast.card.topGlide and pToast.card.topGlide:IsShown()
		and pToast.card.botGlide and pToast.card.botGlide:IsShown()
		and pToast.card.topRail and pToast.card.topRail:IsShown()
		and pToast.card.botRail and pToast.card.botRail:IsShown()
		and pToast.card.shineAG2 == nil)
	if pToast and pToast:IsShown() and pToast:GetScript("OnClick") then pToast:GetScript("OnClick")(pToast) end

	-- Portrait options (enable/disable, round/square flush height, left/right side, border/no border, flat 2D / 3D with 2D fallback)
	do
		local UF = ns.UF
		local origP = ns.db.units.player.portrait
		local origShape = ns.db.units.player.portraitShape
		local origBorder = ns.db.units.player.portraitBorder
		local origStyle = ns.db.units.player.portraitStyle
		local origSide = ns.db.units.player.portraitSide

		-- Enable square borderless 3D animated portrait on right side of player
		ns.db.units.player.portrait = true
		ns.db.units.player.portraitShape = "square"
		ns.db.units.player.portraitBorder = false
		ns.db.units.player.portraitStyle = "animated"
		ns.db.units.player.portraitSide = "RIGHT"
		local pf = UF.frames.player
		UF.Layout(pf, ns.db.units.player)
		check("Player square borderless animated portrait works on RIGHT side and matches frame height",
			pf.PortraitFrame and pf.PortraitFrame:IsShown()
			and pf.PortraitFrame.sqBg:IsShown() and not pf.PortraitFrame.roundBg:IsShown()
			and not pf.PortraitFrame.ring:IsShown() and not pf.PortraitFrame.sqEdges[1]:IsShown()
			and pf.PortraitFrame.model ~= nil and pf.PortraitFrame.model:IsShown()
			and pf.PortraitFrame:GetWidth() == pf:GetHeight()
			and UF.PortraitSide("player", ns.db.units.player) == "RIGHT")

		-- When 3D model is already loaded for the same unit & GUID, UpdatePortrait(pf) skips ClearModel/SetUnit reload
		local reloadCount = 0
		local origClear = pf.PortraitFrame.model.ClearModel
		pf.PortraitFrame.model.ClearModel = function(self) reloadCount = reloadCount + 1; origClear(self) end
		UF.UpdatePortrait(pf)
		check("3D portrait skips redundant ClearModel/SetUnit for unchanged unit GUID", reloadCount == 0)
		UF.UpdatePortrait(pf, true)
		check("3D portrait reloads when forced (e.g. UNIT_PORTRAIT_UPDATE)", reloadCount == 1)
		pf.PortraitFrame.model.ClearModel = origClear

		-- When 3D model is unavailable (GetModelFileID == 0), automatically fall back to 2D portrait
		MOCK.no3DUnits = { player = true }
		UF.UpdatePortrait(pf, true)
		check("Unavailable 3D portrait falls back cleanly to 2D texture",
			pf.PortraitFrame.tex:IsShown() and pf.PortraitFrame.model:GetAlpha() == 0)
		MOCK.no3DUnits = nil

		-- Switch to round bordered 2D flat portrait on pet
		local petf = UF.frames.pet
		local origPetP = ns.db.units.pet.portrait
		local origPetShape = ns.db.units.pet.portraitShape
		ns.db.units.pet.portrait = true
		ns.db.units.pet.portraitShape = "round"
		ns.db.units.pet.portraitBorder = true
		ns.db.units.pet.portraitStyle = "flat"
		if petf then
			UF.Layout(petf, ns.db.units.pet)
			check("Pet round bordered 2D flat portrait works",
				petf.PortraitFrame and petf.PortraitFrame:IsShown()
				and petf.PortraitFrame.roundBg:IsShown() and petf.PortraitFrame.ring:IsShown()
				and petf.PortraitFrame.tex:IsShown())
		end

		-- Disable explicitly even under WoW Plus
		ns.db.theme = "wowPlus"
		ns.db.units.player.portrait = false
		UF.Layout(pf, ns.db.units.player)
		check("Explicitly disabling portrait hides it even in WoW Plus",
			not pf.PortraitFrame:IsShown() and not pf.PortraitFrame.model:IsShown())
		ns.db.theme = origTheme

		-- Party portrait support (including RIGHT side) & offset padding
		local origPartyP = ns.db.party.portrait
		local origPartySide = ns.db.party.portraitSide
		ns.db.party.portrait = true
		ns.db.party.portraitShape = "square"
		ns.db.party.portraitBorder = true
		ns.db.party.portraitStyle = "flat"
		ns.db.party.portraitSide = "RIGHT"
		if ns.Party and ns.Party.Refresh then ns.Party:Refresh() end
		local p1 = ns.Party and ns.Party.frames and ns.Party.frames[1]
		if p1 then
			check("Party frame shows square bordered portrait on RIGHT and reports PortraitWidth",
				p1.PortraitFrame and p1.PortraitFrame:IsShown()
				and p1.PortraitFrame.sqEdges[1]:IsShown()
				and UF.PortraitSide(p1.unit, ns.db.party) == "RIGHT"
				and UF.PortraitWidth(p1, ns.db.party) > 0)
		end

		-- Restore defaults
		ns.db.units.player.portrait = origP
		ns.db.units.player.portraitShape = origShape
		ns.db.units.player.portraitBorder = origBorder
		ns.db.units.player.portraitStyle = origStyle
		ns.db.units.player.portraitSide = origSide
		ns.db.units.pet.portrait = origPetP
		ns.db.units.pet.portraitShape = origPetShape
		ns.db.party.portrait = origPartyP
		ns.db.party.portraitSide = origPartySide
		UF.Layout(pf, ns.db.units.player)
		if petf then UF.Layout(petf, ns.db.units.pet) end
		if ns.Party and ns.Party.Refresh then ns.Party:Refresh() end
	end

	flushErrors("Visual themes & toast inner glow")
end

-- Audit fixes, M+/Raid History party specs, DK Runes, Boss Frame upgrades, Consumables, M+ Timer HUD & Utility Bar
do
	-- 1. Tooltip.GetAHPrice preserves all 3 returns (price, day, detailed) for realm AH items and compares safely
	local T = ns.Tooltip
	local oldAH = StinkieUIDB.ahPrices
	local today = math.floor(time() / 86400)
	local realm = (GetRealmName and GetRealmName()) or "Default"
	StinkieUIDB.ahPrices = {
		c = { [55555] = T.PackAHEntry(10000, today - 2, true) },
		r = { [realm] = {
			[55555] = T.PackAHEntry(25000, today - 1, true),
			[55556] = T.PackAHEntry(42000, today - 3, false),
		} },
	}
	local p1, d1, det1 = T.GetAHPrice(55555)
	check("GetAHPrice picks newer realm entry without nil-compare crash", p1 == 25000 and d1 == (today - 1) and det1 == true)
	local p2, d2, det2 = T.GetAHPrice(55556)
	check("GetAHPrice preserves day & detailed flag on realm-only AH items", p2 == 42000 and d2 == (today - 3) and det2 == false)
	StinkieUIDB.ahPrices = oldAH

	-- 2. M+ & Raid History: D.Summarize populates allyComp & infers missing tank spec; Roles.GetSpecID caches specID
	local D = _G.StinkieUI_HistoryData
	if D then
		local oldCSpec, oldSpecForClass = _G.C_SpecializationInfo, _G.GetSpecializationInfoForClassID
		_G.C_SpecializationInfo = { GetNumSpecializationsForClassID = function(cid) return cid == 1 and 3 or 0 end }
		_G.GetSpecializationInfoForClassID = function(cid, idx)
			if cid == 1 then
				local s = { { 71, "Arms", "", 1, "DAMAGER" }, { 72, "Fury", "", 2, "DAMAGER" }, { 73, "Protection", "", 3, "TANK" } }
				local row = s[idx]
				if row then return row[1], row[2], row[3], row[4], row[5] end
			end
		end
		local sampleMPlus = {
			t = time(), char = "Stinkie-Realm", bracket = "mplus", map = "Murder Row",
			dur = 1800, result = "W", spec = 266, me = 1, keyLevel = 18, upgrade = 1, par = 2040,
			players = {
				{ name = "Stinkie-Realm", class = 9, spec = 266, team = 0, role = 8, dmg = 1000 },
				{ name = "Tank-Realm", class = 1, spec = 0, team = 0, role = 1, dmg = 500 },
				{ name = "Ret-Realm", class = 2, spec = 70, team = 0, role = 8, dmg = 900 },
				{ name = "Mage-Realm", class = 8, spec = 0, team = 0, role = 8, dmg = 950 },
			},
		}
		local sum = D.Summarize(sampleMPlus, 1)
		check("M+ Summarize populates allyComp, infers Warrior Tank -> 73, and falls back to -classID for multi-spec Mage",
			sum.allyComp ~= nil and sum.allyComp:find("73", 1, true) ~= nil and sum.allyComp:find("70", 1, true) ~= nil
			and sum.allyComp:find("-8", 1, true) ~= nil,
			tostring(sum.allyComp))
		_G.C_SpecializationInfo, _G.GetSpecializationInfoForClassID = oldCSpec, oldSpecForClass
	end

	-- 3. ClassPower Death Knight Runes + Runic Power
	(function()
		local CP = ns.ClassPower
		local oldUC, oldRC = UnitClass, rawget(_G, "GetRuneCooldown")
		local oldUP, oldUPM = _G.UnitPower, _G.UnitPowerMax
		local oldCPEn, oldDKRP = ns.db.classPower.enabled, ns.db.classPower.dkShowRunicPower
		ns.db.classPower.enabled = true
		ns.db.classPower.dkShowRunicPower = true
		UnitClass = function() return "Death Knight", "DEATHKNIGHT", 6 end
		_G.UnitPower = function(_, pt) if pt == Enum.PowerType.RunicPower then return 75 end return oldUP and oldUP("player", pt) or 0 end
		_G.UnitPowerMax = function(_, pt) if pt == Enum.PowerType.RunicPower then return 100 end return oldUPM and oldUPM("player", pt) or 100 end
		local runeState = {
			{ 0, 0, true }, { 0, 0, true }, { 0, 0, true },
			{ GetTime() - 4, 10, false }, { GetTime() - 2, 10, false }, { GetTime() - 1, 10, false },
		}
		rawset(_G, "GetRuneCooldown", function(i) local r = runeState[i]; return r[1], r[2], r[3] end)
		CP:UpdateResource()
		check("Death Knight Class Resource detects RUNES, builds 6 rune bars, and shows Runic Power underneath",
			CP.powerType == "RUNES" and CP.bar.runes ~= nil and #CP.bar.runes == 6
			and tostring(CP.bar.Text._text) == "3" and CP.runeDriver:IsShown()
			and CP.rpBar ~= nil and CP.rpBar:IsShown() and tostring(CP.rpBar.Text._text) == "75")
		-- Secret Runic Power value passes straight through without error
		_G.UnitPower = function(_, pt) if pt == Enum.PowerType.RunicPower then return { __secret = true } end return 0 end
		CP:Update()
		check("Death Knight Runic Power handles secret combat power values safely", CP.rpBar:IsShown())
		-- Disabling dkShowRunicPower hides Runic Power while keeping Runes visible
		ns.db.classPower.dkShowRunicPower = false
		CP:Refresh()
		check("Disabling dkShowRunicPower hides Runic Power bar while keeping Runes",
			CP.bar:IsShown() and not CP.rpBar:IsShown())
		ns.db.classPower.dkShowRunicPower = true
		for i = 1, 6 do runeState[i] = { 0, 0, true } end
		CP:Update()
		check("DK rune animation driver sleeps (0 CPU) once all 6 runes are ready",
			tostring(CP.bar.Text._text) == "6" and not CP.runeDriver:IsShown())
		UnitClass = oldUC
		_G.UnitPower, _G.UnitPowerMax = oldUP, oldUPM
		rawset(_G, "GetRuneCooldown", oldRC)
		ns.db.classPower.enabled = oldCPEn
		ns.db.classPower.dkShowRunicPower = oldDKRP
		CP:UpdateResource()
		check("Non-DK classes keep Runic Power bar hidden", not CP.rpBar:IsShown())
	end)();

	-- 4. Boss Frames: raid icon, debuff/buff aura containers, right-click focus attribute
	local BF = ns.BossFrames
	if BF and BF.frames and BF.frames[1] then
		local b1 = BF.frames[1]
		check("Boss frames have RaidIcon, Debuffs, Buffs, and right-click focus attribute",
			b1.RaidIcon ~= nil and b1.Debuffs ~= nil and b1.Buffs ~= nil and b1:GetAttribute("*type2") == "focus")
	end

	-- 5. Pre-Pull Consumables Reminder (off by default; detects missing food/flask/weapon oil/lust OOC in M+)
	local REM = ns.Reminders
	local rc = ns.db.misc.reminders
	check("Consumables reminder starts off by default (preset rule)", ns.defaults.misc.reminders.consumables == false)
	local oldCons, oldLust = rc.consumables, rc.checkLust
	local oldInstInfo, oldCM = GetInstanceInfo, rawget(_G, "C_ChallengeMode")
	local oldWeap = C_Item.GetWeaponEnchantInfo
	rc.consumables, rc.checkLust = true, true
	GetInstanceInfo = function() return "Den of Nalorakk", "party", 8, "Mythic+", 5, 0, false, 2825 end
	rawset(_G, "C_ChallengeMode", { IsChallengeModeActive = function() return true end })
	C_Item.GetWeaponEnchantInfo = function() return false, 0, 0, 0, false, 0, 0, 0 end
	local missCons = REM.MissingConsumables()
	check("MissingConsumables flags missing food, flask, weapon oil, and no Bloodlust",
		#missCons >= 4, #missCons)
	C_Item.GetWeaponEnchantInfo = function() return true, 600000, 0, 0, false, 0, 0, 0 end
	local missWithOil = REM.MissingConsumables()
	check("MissingConsumables clears weapon oil once mainhand enchant is present",
		#missWithOil == #missCons - 1)
	rc.consumables, rc.checkLust = oldCons, oldLust
	GetInstanceInfo = oldInstInfo
	rawset(_G, "C_ChallengeMode", oldCM)
	C_Item.GetWeaponEnchantInfo = oldWeap
	REM.Update()

	-- 6. Flat Mythic+ Timer & Forces HUD (off by default; renders sample & splits/forces/bosses in test mode)
	local MT = ns.MPlusTimer
	local mtc = ns.db.misc.mplusTimer
	check("Mythic+ Timer HUD starts off by default (preset rule)", ns.defaults.misc.mplusTimer.enabled == false)
	mtc.enabled = true
	MT.SetTestMode(true)
	check("M+ Timer HUD renders key, splits, forces bar, and boss lines in test mode",
		MT.frame ~= nil and MT.frame:IsShown()
		and MT.frame.keyText._text:find("+18 Den of Nalorakk", 1, true) ~= nil
		and MT.frame.forcesBar.text._text:find("68.4%", 1, true) ~= nil
		and MT.frame.bossLines[1]:IsShown())
	MT.SetTestMode(false)
	mtc.enabled = false
	MT.Refresh()

	-- 7. Pull Timer & Raid/M+ Utility Bar (off by default; secure /wm & /cwm attributes)
	local UB = ns.UtilityBar
	local ubc = ns.db.misc.utilityBar
	check("PvE Utility Bar starts off by default (preset rule)", ns.defaults.misc.utilityBar.enabled == false)
	ubc.enabled = true
	UB.SetTestMode(true)
	check("PvE Utility Bar builds Ready, Pull, 8 Target Markers, and 8 secure World Markers + Clear",
		UB.frame ~= nil and UB.frame:IsShown()
		and UB.frame.readyBtn ~= nil and UB.frame.pullBtn ~= nil
		and #UB.frame.targetBtns == 8 and #UB.frame.worldBtns == 8
		and UB.frame.worldBtns[1]:GetAttribute("macrotext") == "/wm 1"
		and UB.frame.clearWorldBtn:GetAttribute("macrotext") == "/cwm 0")
	UB.SetTestMode(false)
	ubc.enabled = false
	UB.Refresh()

	-- 8. Live AlertFrame subsystem toast hooking (captured setUpFunction + AddAlertFrame + glow/shine silencing)
	do
		local SK = ns.Skins
		local oldAF = rawget(_G, "AlertFrame")
		local oldAAS = rawget(_G, "AchievementAlertSystem")
		local oldMAS = rawget(_G, "MonthlyActivityAlertSystem")
		local oldGAI = rawget(_G, "GetAchievementInfo")

		local origAchSetUp = function(f, id) f.id = id end
		local origMonSetUp = function(f) f.Name:SetText("Final Surge") end
		local fakeAchSys = { alertFrameTemplate = "AchievementAlertFrameTemplate", setUpFunction = origAchSetUp }
		local fakeMonSys = { alertFrameTemplate = "MonthlyActivityAlertFrameTemplate", setUpFunction = origMonSetUp }
		local fakeAF = {
			alertFrameSubSystems = { fakeAchSys, fakeMonSys },
			AddAlertFrame = function(self, f)
				if f.glow and f.glow.animIn then f.glow:Show(); f.glow.animIn:Play() end
				if f.shine and f.shine.animIn then f.shine:Show(); f.shine.animIn:Play() end
			end,
			AddQueuedAlertFrameSubSystem = function() end,
			AddSimpleAlertFrameSubSystem = function() end,
		}
		rawset(_G, "AlertFrame", fakeAF)
		rawset(_G, "AchievementAlertSystem", fakeAchSys)
		rawset(_G, "MonthlyActivityAlertSystem", fakeMonSys)
		rawset(_G, "GetAchievementInfo", function(id)
			return id, "Midnight Keystone Myth: Season 2", 0, true, 12, 31, 2026, "Reach 3000 rating", 0, 135884, "", false
		end)

		local oldSkEn, oldAchT, oldOthT = ns.db.skins.enabled, ns.db.skins.achievementToasts, ns.db.skins.otherToasts
		ns.db.skins.enabled, ns.db.skins.achievementToasts, ns.db.skins.otherToasts = true, true, true
		SK.InitToastHooks()

		-- Simulate Blizzard calling subSystem.setUpFunction directly (NOT _G.AchievementAlertFrame_SetUp)
		local achFrame = CreateFrame("Button", nil, UIParent)
		achFrame:SetSize(300, 88)
		achFrame.Background = achFrame:CreateTexture()
		achFrame.glow = achFrame:CreateTexture()
		achFrame.glow.animIn = achFrame.glow:CreateAnimationGroup()
		achFrame.shine = achFrame:CreateTexture()
		achFrame.shine.animIn = achFrame.shine:CreateAnimationGroup()
		achFrame.Unlocked = achFrame:CreateFontString()
		achFrame.Name = achFrame:CreateFontString()
		achFrame.Shield = CreateFrame("Frame", nil, achFrame)
		achFrame.Icon = CreateFrame("Frame", nil, achFrame)

		fakeAchSys.setUpFunction(achFrame, 62999, false)
		fakeAF:AddAlertFrame(achFrame)

		local skinnedChild = SK.toastCards and SK.toastCards[achFrame]
		check("AchievementAlertSystem.setUpFunction hook skins live FoS achievement toast and silences Blizzard glow/shine",
			skinnedChild ~= nil and skinnedChild:IsShown()
			and skinnedChild.kicker._text == "FEAT OF STRENGTH"
			and skinnedChild.title._text == "Midnight Keystone Myth: Season 2"
			and not achFrame.glow:IsShown() and not achFrame.shine:IsShown()
			and achFrame.Background:GetAlpha() == 0)

		local monFrame = CreateFrame("Button", nil, UIParent)
		monFrame:SetSize(300, 68)
		monFrame.Background = monFrame:CreateTexture()
		monFrame.Name = monFrame:CreateFontString()
		fakeMonSys.setUpFunction(monFrame)
		fakeAF:AddAlertFrame(monFrame)
		local monCard = SK.otherToastCards and SK.otherToastCards[monFrame]
		check("MonthlyActivityAlertSystem.setUpFunction hook skins Traveler's Log Progress toast",
			monFrame.Background:GetAlpha() == 0 and monCard ~= nil and monCard:IsShown())

		ns.db.skins.enabled, ns.db.skins.achievementToasts, ns.db.skins.otherToasts = oldSkEn, oldAchT, oldOthT
		rawset(_G, "AlertFrame", oldAF)
		rawset(_G, "AchievementAlertSystem", oldAAS)
		rawset(_G, "MonthlyActivityAlertSystem", oldMAS)
		rawset(_G, "GetAchievementInfo", oldGAI)
	end

	-- 9. Minimap auto-hide hides inner Minimap (player arrow) while keeping MinimapCluster shown (alpha 0)
	do
		local MM = ns.MinimapSkin
		local oldInst, oldHideArena = MOCK.instanceType, ns.db.minimap.hideArena
		ns.db.minimap.hideArena = true
		MOCK.instanceType = "arena"
		Minimap:Show()
		MM:UpdateVisibility()
		check("Minimap hideArena hides inner Minimap (player arrow) and fades MinimapCluster to alpha 0",
			MinimapCluster:GetAlpha() == 0 and not Minimap:IsShown() and MM.hiddenByRule == true)
		MOCK.instanceType = "none"
		MM:UpdateVisibility()
		check("Leaving arena restores inner Minimap and MinimapCluster alpha 1",
			MinimapCluster:GetAlpha() == 1 and Minimap:IsShown() and not MM.hiddenByRule)
		ns.db.minimap.hideArena = oldHideArena
		MOCK.instanceType = oldInst
		MM:UpdateVisibility()
	end

	-- 10. Audit regression checks: APM sparse-tail, DK queued runes, Party rangeDriver, M+ forces fallback & mover
	do
		-- APM: adding, expiring past midpoint, and adding again must never hit Lua 5.1 #t collapse or nil compare
		local APM = ns.Misc.APM
		local oldTimes, oldHead, oldTail = APM.times, APM.head, APM.tail
		APM.times = {}
		local baseT = 5000
		for i = 1, 20 do APM.Add(nil, baseT + i) end
		APM.Current(baseT + 15 + ns.db.misc.apm.window) -- expires first 15, leaving leading nil holes past midpoint
		APM.Add(nil, baseT + 16 + ns.db.misc.apm.window)
		APM.Add(nil, baseT + 17 + ns.db.misc.apm.window)
		local apmVal = APM.Current(baseT + 17 + ns.db.misc.apm.window)
		check("APM handles sparse leading expirations + new adds without nil-compare crash or dropped events",
			type(apmVal) == "number" and apmVal > 0 and (APM.tail - APM.head + 1) == 6)
		APM.times, APM.head, APM.tail = oldTimes, oldHead, oldTail

		-- DK queued runes (ready=false, start=0, dur=0) count as NOT ready (0 ready when all 6 spent)
		local CP = ns.ClassPower
		local oldUC, oldRC, oldCPEn = UnitClass, rawget(_G, "GetRuneCooldown"), ns.db.classPower.enabled
		ns.db.classPower.enabled = true
		UnitClass = function() return "Death Knight", "DEATHKNIGHT", 6 end
		local now = GetTime()
		local queuedRunes = {
			{ now - 2, 10, false }, { now - 1, 10, false }, { now - 0.5, 10, false },
			{ 0, 0, false }, { 0, 0, false }, { 0, 0, false },
		}
		rawset(_G, "GetRuneCooldown", function(i) local r = queuedRunes[i]; return r[1], r[2], r[3] end)
		CP:UpdateResource()
		check("DK queued spent runes (start=0, ready=false) are never falsely counted as ready",
			tostring(CP.bar.Text._text) == "0" and CP.runeDriver:IsShown())
		UnitClass = oldUC
		rawset(_G, "GetRuneCooldown", oldRC)
		ns.db.classPower.enabled = oldCPEn
		CP:UpdateResource()

		-- MPlusTimer: SUIActive stays true when enabled outside an active key (so /st unlock shows mover)
		local MT = ns.MPlusTimer
		local oldMTEn = ns.db.misc.mplusTimer.enabled
		ns.db.misc.mplusTimer.enabled = true
		MT.Render()
		check("MPlusTimer registers mover and stays SUIActive=true outside active key when enabled",
			MT.frame ~= nil and MT.frame.SUIActive == true and not MT.frame:IsShown())
		ns.db.misc.mplusTimer.enabled = oldMTEn
		MT.Render()

		-- Nameplates: IsTargetPlate handles explicit false without falling back and ignores non-plate true
		local NP = ns.Nameplates
		local fakePlate = { nameplate = {} }
		check("Nameplates IsTargetPlate respects explicit false and compares real plates accurately",
			NP.IsTargetPlate(fakePlate, fakePlate.nameplate) == true
			and NP.IsTargetPlate(fakePlate, false) ~= true)

		-- CharacterSheet ApplyTitleStyle with classColor = true uses ns.GetUnitClassColor (no nil crash)
		local CS = ns.CharacterSheet
		if CS and CS.ApplyTitleStyle and _G.CharacterFrame then
			local oldTS = ns.db.character.titleStyle
			ns.db.character.titleStyle = { size = 15, outline = "OUTLINE", color = { 1, 1, 1 }, classColor = true }
			local okT = pcall(CS.ApplyTitleStyle, _G.CharacterFrame, "player")
			check("CharacterSheet ApplyTitleStyle with classColor=true runs without error", okT == true)
			ns.db.character.titleStyle = oldTS
		end

		-- Widgets.GetHealthColor honors explicit forceClass = false even when global classColorHealth is true
		local oldCCH = ns.db.classColorHealth
		ns.db.classColorHealth = true
		local fc = ns.GetHealthColor("player", false)
		local hc = ns.db.colors.health
		check("GetHealthColor respects explicit forceClass=false over global classColorHealth",
			fc and math.abs(fc.r - hc[1]) < 0.01 and math.abs(fc.g - hc[2]) < 0.01 and math.abs(fc.b - hc[3]) < 0.01)
		ns.db.classColorHealth = oldCCH

		-- Core.RunOOC isolates errors so one failing OOC task never drops remaining combat-end tasks
		local oldInCombat, oldErr = _G.InCombatLockdown, ns.Error
		local ranSecond = false
		_G.InCombatLockdown = function() return true end
		ns.Error = function() end
		ns:RunOOC(function() error("boom") end)
		ns:RunOOC(function() ranSecond = true end)
		_G.InCombatLockdown = function() return false end
		MOCK.Fire("PLAYER_REGEN_ENABLED")
		ns.Error = oldErr
		_G.InCombatLockdown = oldInCombat
		check("RunOOC isolates callback errors so subsequent combat-end tasks still run", ranSecond == true)
	end

	do
		-- Party dispel & buff containers sit above Health and TextLayer so HEALTH/ON positions are never covered
		local pf = ns.Party and ns.Party.frames and ns.Party.frames[1]
		check("Party DispelIcons and BuffIcons render above Health and TextLayer",
			pf and pf.DispelIcons and pf.BuffIcons and pf.Health and pf.TextLayer
			and pf.DispelIcons:GetFrameLevel() > pf.TextLayer:GetFrameLevel()
			and pf.BuffIcons:GetFrameLevel() > pf.TextLayer:GetFrameLevel()
			and pf.DispelIcons:GetFrameLevel() > pf.Health:GetFrameLevel())

		-- Party teammate major cooldowns (defensives + offensives)
		check("Party major CD defaults: defensives on, offensives on, where=always",
			ns.defaults.party.defensiveIcon == true
			and ns.defaults.party.offensiveIcon == true
			and ns.defaults.party.majorCDWhere == "always"
			and ns.defaults.party.majorCDDefMax == 2
			and ns.defaults.party.majorCDOffMax == 2)
		check("Party DefIcons has 3 groups: bigDefensive, externalDefensive, importantOffensive",
			pf and pf.DefIcons and pf.DefIcons.SUIFilter
			and pf.DefIcons.SUIFilter[1] == ns.AuraFilters.bigDefensive
			and pf.DefIcons.SUIFilter[2] == ns.AuraFilters.externalDefensive
			and pf.DefIcons.SUIFilter[3] == ns.AuraFilters.importantOffensive)
		check("Party.MajorCDAllowed matches always / pvp / pvpMplus / mplus across instance types",
			ns.Party.MajorCDAllowed("always", "none") == true
			and ns.Party.MajorCDAllowed("pvp", "arena") == true
			and ns.Party.MajorCDAllowed("pvp", "pvp") == true
			and ns.Party.MajorCDAllowed("pvp", "party") == false
			and ns.Party.MajorCDAllowed("pvpMplus", "arena") == true
			and ns.Party.MajorCDAllowed("pvpMplus", "party") == true
			and ns.Party.MajorCDAllowed("pvpMplus", "raid") == false
			and ns.Party.MajorCDAllowed("mplus", "party") == true
			and ns.Party.MajorCDAllowed("mplus", "arena") == false)
		check("Party.MajorCDSize falls back to frame height when 0 and honors explicit size",
			ns.Party.MajorCDSize({ height = 44, majorCDSize = 0 }) == 44
			and ns.Party.MajorCDSize({ height = 44, majorCDSize = 24 }) == 24)
		local oldOff = ns.db.party.offensiveIcon
		ns.db.party.offensiveIcon = true
		ns.Party:SetTestMode(true, "arena")
		local p2 = ns.Party.frames[2]
		check("Party test mode renders both defensive and offensive preview icons when enabled",
			p2 and p2.SUIPreview and p2.SUIPreview.def and p2.SUIPreview.def:IsShown()
			and p2.SUIPreview.off and p2.SUIPreview.off:IsShown())
		ns.Party:SetTestMode(false)
		ns.db.party.offensiveIcon = oldOff
		ns.Party:Refresh()
	end

	do
		-- Audit round 3 regression tests:
		-- 1. WindowMover WM.Apply restores saved scale/position using weak-keyed hookedFrames (not stale frame.SUIMove)
		local WM = ns.WindowMover
		local wf = _G.FriendsFrame or _G.CharacterFrame
		local wName = _G.FriendsFrame and "FriendsFrame" or "CharacterFrame"
		local oldWmRem, oldWmEn = ns.db.windowMover.remember, ns.db.windowMover.enabled
		ns.db.windowMover.remember, ns.db.windowMover.enabled = true, true
		ns.db.windowMover.frames = ns.db.windowMover.frames or {}
		local oldWmEntry = ns.db.windowMover.frames[wName]
		local oldWmSetScale, oldWmGetScale, oldWmSetPt = wf.SetScale, wf.GetScale, wf.SetPoint
		local wmSetScale, wmSetPt = nil, nil
		wf.SetScale = function(self, s) wmSetScale = s; self._scale = s end
		wf.GetScale = function(self) return self._scale or 1 end
		wf.SetPoint = function(self, p, rel, rp, x, y) wmSetPt = { p, x, y } end
		WM:Refresh()
		ns.db.windowMover.frames[wName] = { scale = 1.25, point = { "CENTER", 42, -18 } }
		WM.Apply(wName)
		check("WindowMover WM.Apply restores saved scale and point via weak-keyed hookedFrames",
			wmSetScale == 1.25 and wmSetPt and wmSetPt[2] == 42 and wmSetPt[3] == -18 and rawget(wf, "SUIMove") == nil)
		wf.SetScale, wf.GetScale, wf.SetPoint = oldWmSetScale, oldWmGetScale, oldWmSetPt
		ns.db.windowMover.frames[wName] = oldWmEntry
		ns.db.windowMover.remember, ns.db.windowMover.enabled = oldWmRem, oldWmEn

		-- 2. Target CC icon clears Portrait width on the same side and sits above TextLayer
		local tf = ns.UF.frames.target
		check("Target CCIcon sits above TextLayer", tf and tf.CCIcon and tf.CCIcon:GetFrameLevel() > tf.TextLayer:GetFrameLevel())
		local ccOff
		local oldCCPt = tf.CCIcon.SetPoint
		tf.CCIcon.SetPoint = function(_, _, _, _, x) ccOff = x end
		ns.UF:Refresh()
		tf.CCIcon.SetPoint = oldCCPt
		check("Target CCIcon offsets past right-side Portrait by default",
			type(ccOff) == "number" and ccOff > 10)

		-- 3. DispelTint container sits at healthBar+1 (so child buttons sit below TextLayer at healthBar+3)
		local pf = ns.Party.frames[1]
		check("DispelTint container sits at healthBar+1 so child buttons draw under TextLayer",
			pf and pf.DispelTint and pf.Health and pf.DispelTint:GetFrameLevel() == pf.Health:GetFrameLevel() + 1)

		-- 4. Editing an option while unlocked keeps testFromUnlock intact so locking exits test mode cleanly
		ns:SetLocked(false)
		ns:Refresh()
		ns:SetLocked(true)
		check("Editing an option while unlocked still exits Party/Arena/BG test mode on lock",
			not ns.Party.testMode and not ns.Arena.testMode and not ns.BGEnemies.testMode)

		-- 5. StyleDispel does not double-multiply alpha before any button has been created
		local dummyTint = ns.CreateDispelTint(pf, pf.Health, 120, 30, 0.55)
		ns.StyleDispel(dummyTint, nil, 120, 30, 0.20)
		check("StyleDispel keeps container alpha=1 before first button is created (no double-alpha)",
			dummyTint:GetAlpha() == 1 and dummyTint.SUIOpts.tintAlpha == 0.20 and dummyTint.SUIOpts.initAlpha == 0.20)

		-- 6. Reminders suppress aura-based false alarms while ns.AurasLocked() is true (active M+)
		local oldLocked = ns.AurasLocked
		ns.AurasLocked = function() return true end
		local oldMB, oldCons = ns.db.misc.reminders.missingBuffs, ns.db.misc.reminders.consumables
		ns.db.misc.reminders.missingBuffs, ns.db.misc.reminders.consumables = true, true
		check("Reminders suppress missing group buffs while auras are secret (active M+)",
			#ns.Reminders.MissingGroupBuffs() == 0)
		ns.db.misc.reminders.missingBuffs, ns.db.misc.reminders.consumables = oldMB, oldCons
		ns.AurasLocked = oldLocked

		-- 7. QueueInfo disables ticker when disabled while queued
		ns.QueueInfo.ticker:Show()
		local oldQEn = ns.db.queueInfo.enabled
		ns.db.queueInfo.enabled = false
		ns.QueueInfo:Update()
		check("QueueInfo hides its ticker when disabled while queued", not ns.QueueInfo.ticker:IsShown())
		ns.db.queueInfo.enabled = oldQEn
		ns.QueueInfo:Update()

		-- 8. Castbar ignores live events while in preview mode
		local pcb = ns.UF.frames.target and ns.UF.frames.target.Castbar
		if pcb then
			pcb.preview = true
			pcb:Show()
			local onEv = pcb:GetScript("OnEvent")
			if onEv then onEv(pcb, "PLAYER_TARGET_CHANGED") end
			check("Castbar OnEvent does not hide preview bar on PLAYER_TARGET_CHANGED", pcb:IsShown())
			pcb.preview = nil
			pcb:Hide()
		end
	end

	do
		-- 9. Parchment toasts (e.g. Housing Endeavor Task Completed) brighten dark-ink FontStrings on dark cards
		local ef = MOCK.NewObj("Frame", nil, UIParent)
		local eTitle = ef:CreateFontString(nil, "OVERLAY")
		local eBody = ef:CreateFontString(nil, "OVERLAY")
		local eTitleCol, eBodyCol = { 0.15, 0.10, 0.05, 1 }, { 0.18, 0.12, 0.08, 1 }
		eTitle.GetTextColor = function() return eTitleCol[1], eTitleCol[2], eTitleCol[3], eTitleCol[4] end
		eTitle.SetTextColor = function(_, r, g, b, a) eTitleCol = { r, g, b, a } end
		eBody.GetTextColor = function() return eBodyCol[1], eBodyCol[2], eBodyCol[3], eBodyCol[4] end
		eBody.SetTextColor = function(_, r, g, b, a) eBodyCol = { r, g, b, a } end
		ef.Title = eTitle
		ef.TaskName = eBody
		ns.Skins.SkinOtherToast(ef, { 0.92, 0.72, 0.24 }, true)
		check("SkinOtherToast brightens dark parchment-ink text on Housing Endeavor toasts",
			eTitleCol[1] > 0.7 and eBodyCol[1] > 0.8 and eBodyCol[2] > 0.8 and eBodyCol[3] > 0.8)
	end

	do
		-- 10. Trading Post / Traveler's Log toast hides wide Blizzard background textures while keeping icons
		local tp = MOCK.NewObj("Frame", nil, UIParent)
		local bgTex = tp:CreateTexture(nil, "BACKGROUND")
		bgTex:SetSize(300, 72)
		local iconTex = tp:CreateTexture(nil, "ARTWORK")
		iconTex:SetSize(44, 44)
		local tpTitle = tp:CreateFontString(nil, "OVERLAY")
		local tpCol = { 0.12, 0.08, 0.04, 1 }
		tpTitle.GetTextColor = function() return tpCol[1], tpCol[2], tpCol[3], tpCol[4] end
		tpTitle.SetTextColor = function(_, r, g, b, a) tpCol = { r, g, b, a } end
		tp.Title = tpTitle
		tp.GetRegions = function() return bgTex, iconTex, tpTitle end
		ns.Skins.SkinOtherToast(tp, { 0.92, 0.72, 0.24 }, true)
		check("SkinOtherToast hides wide Trading Post background texture but preserves small icon",
			(bgTex:GetAlpha() == 0 or not bgTex:IsShown()) and iconTex:GetAlpha() > 0)
		check("SkinOtherToast brightens dark ink on Trading Post toast", tpCol[1] > 0.7)

		-- 10b. SkinOtherToast locks its card strictly BEHIND Blizzard's toast (even at lvl=1 on HIGH/DIALOG)
		local lowToast = MOCK.NewObj("Frame", nil, UIParent)
		lowToast:SetFrameStrata("HIGH")
		lowToast:SetFrameLevel(1)
		local hiToast = MOCK.NewObj("Frame", nil, UIParent)
		hiToast:SetFrameStrata("DIALOG")
		hiToast:SetFrameLevel(5)
		local captured = {}
		local origCreate = _G.CreateFrame
		_G.CreateFrame = function(kind, name, parent, tpl)
			local f = origCreate(kind, name, parent, tpl)
			if parent == lowToast or parent == hiToast then captured[parent] = captured[parent] or f end
			return f
		end
		ns.Skins.SkinOtherToast(lowToast, { 0.92, 0.72, 0.24 }, true)
		ns.Skins.SkinOtherToast(hiToast, { 0.92, 0.72, 0.24 }, true)
		_G.CreateFrame = origCreate
		for i = #MOCK.timers, 1, -1 do
			local t = MOCK.timers[i]
			if t and t.fn then table.remove(MOCK.timers, i); t.fn() end
		end
		local lowCard, hiCard = captured[lowToast], captured[hiToast]
		check("SkinOtherToast places lvl=1 HIGH toast card on fixed MEDIUM strata behind Blizzard text",
			lowCard and lowCard._fixedStrata == true and lowCard._fixedLevel == true and lowCard:GetFrameStrata() == "MEDIUM")
		check("SkinOtherToast places lvl=5 DIALOG toast card on fixed DIALOG lvl 4 behind Blizzard text",
			hiCard and hiCard._fixedStrata == true and hiCard._fixedLevel == true
				and hiCard:GetFrameStrata() == "DIALOG" and hiCard:GetFrameLevel() == 4)

		-- 11. Preview Mode toast sample card & directly draggable preview toast
		local SK = ns.Skins
		local sc = ns.db.skins
		sc.toastMove, sc.toastPoint = false, { "BOTTOM", 0, 145 }
		SK:Refresh()
		ns:SetLocked(false)
		check("Toast mover shows sample preview card in Preview Mode",
			SK.toastAnchor and SK.toastAnchor.sampleCard and SK.toastAnchor.sampleCard:IsShown())
		ns:SetLocked(true)
		check("Toast mover hides sample preview card when locked",
			SK.toastAnchor and SK.toastAnchor.sampleCard and not SK.toastAnchor.sampleCard:IsShown())
		local pv = SK.PreviewToast("achievement")
		check("Preview toast is directly draggable", pv and pv:GetScript("OnDragStart") ~= nil and pv:GetScript("OnDragStop") ~= nil)
		if pv and pv:GetScript("OnDragStop") then
			pv.GetCenter = function() return 960, 820 end
			pv:GetScript("OnDragStart")(pv)
			pv:GetScript("OnDragStop")(pv)
			check("Dragging a preview toast auto-enables toastMove and updates toastPoint",
				sc.toastMove == true and sc.toastPoint ~= nil)
			if pv:GetScript("OnClick") then pv:GetScript("OnClick")(pv) end
		end
		sc.toastMove, sc.toastPoint = false, { "BOTTOM", 0, 145 }
		SK:Refresh()

		-- 11b. Minor/loot toast scale is separate from achievement toast scale
		check("minorToastScale defaults to 1.00", sc.minorToastScale == 1.00)
		local oldToastScale, oldMinorScale = sc.toastScale, sc.minorToastScale
		sc.toastScale, sc.minorToastScale = 1.30, 0.75
		local minorToast = MOCK.NewObj("Frame", nil, UIParent)
		local majorToast = MOCK.NewObj("Frame", nil, UIParent)
		SK.SkinOtherToast(minorToast, { 0.75, 0.35, 1.00 }, true)
		SK.SkinOtherToast(majorToast, { 1.00, 0.55, 0.15 }, false)
		check("SkinOtherToast uses minorToastScale for subdued/loot toasts and toastScale for major toasts",
			minorToast:GetScale() == 0.75 and majorToast:GetScale() == 1.30)
		local pvAch = SK.PreviewToast("achievement")
		local pvLoot = SK.PreviewToast("loot")
		local uiScale = ns.db.scale or 1
		check("PreviewToast applies separate scales to achievement vs loot previews",
			pvAch and pvLoot and math.abs(pvAch:GetScale() - 1.30 * uiScale) < 0.001
				and math.abs(pvLoot:GetScale() - 0.75 * uiScale) < 0.001)
		sc.minorToastScale = 0.65
		SK:Refresh()
		check("Updating minorToastScale live-updates open loot preview toast scale",
			math.abs(pvLoot:GetScale() - 0.65 * uiScale) < 0.001)
		if pvAch and pvAch:GetScript("OnClick") then pvAch:GetScript("OnClick")(pvAch) end
		if pvLoot and pvLoot:GetScript("OnClick") then pvLoot:GetScript("OnClick")(pvLoot) end
		sc.toastScale, sc.minorToastScale = oldToastScale, oldMinorScale
		SK:Refresh()
	end

	do
		-- 12. Nameplates M+ priority colors (Boss / Lieutenant via native Midnight flags)
		local NP = ns.Nameplates
		local npCfg = ns.db.nameplates
		local oldBoss, oldLt, oldClass, oldLvl = _G.UnitIsBossMob, _G.UnitIsLieutenant, _G.UnitClassification, _G.UnitLevel
		check("M+ priority boss and lieutenant colors default off",
			npCfg.mplusPriority.boss == false and npCfg.mplusPriority.lieutenant == false)
		_G.UnitIsBossMob = function(u) return u == "nameplate1" end
		_G.UnitIsLieutenant = function(u) return u == "nameplate2" end
		_G.UnitClassification = function(u) return u == "nameplate3" and "rareelite" or "elite" end
		_G.UnitLevel = function() return 90 end
		check("NP.IsBoss returns false when disabled", NP.IsBoss("nameplate1") == false)
		check("NP.IsLieutenant returns false when disabled", NP.IsLieutenant("nameplate2") == false)
		npCfg.mplusPriority.boss = true
		npCfg.mplusPriority.lieutenant = true
		check("NP.IsBoss detects UnitIsBossMob non-player NPC", NP.IsBoss("nameplate1") == true and NP.IsBoss("player") == false)
		check("NP.IsLieutenant detects UnitIsLieutenant and rareelite fallback",
			NP.IsLieutenant("nameplate2") == true and NP.IsLieutenant("nameplate3") == true and NP.IsLieutenant("player") == false)
		npCfg.mplusPriority.boss, npCfg.mplusPriority.lieutenant = false, false
		_G.UnitIsBossMob, _G.UnitIsLieutenant, _G.UnitClassification, _G.UnitLevel = oldBoss, oldLt, oldClass, oldLvl
	end

	do
		-- 13. Spec & Talent Loadout Reminder (Rated PvP and Dungeons, OOC)
		local REM = ns.Reminders
		local rc = ns.db.misc.reminders
		local oldCombat = _G.UnitAffectingCombat
		local oldInst = _G.IsInInstance
		local oldInstInfo = _G.GetInstanceInfo
		local oldRated = C_PvP.IsRatedMap
		local oldCM = C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive
		local oldSpec = C_SpecializationInfo.GetSpecialization
		local oldSpecInfo = C_SpecializationInfo.GetSpecializationInfo
		local oldLastCfg = C_ClassTalents.GetLastSelectedSavedConfigID
		local oldCfgInfo = C_Traits.GetConfigInfo
		local oldBeforeGates = REM.BeforePvPGates

		local curSpec, curCfg, curLoadout = 266, 101, "M+ Demo"
		_G.UnitAffectingCombat = function() return false end
		_G.IsInInstance = function() return true, "party" end
		_G.GetInstanceInfo = function() return "Altar of Fangs", "party" end
		C_PvP.IsRatedMap = function() return false end
		if C_ChallengeMode then C_ChallengeMode.IsChallengeModeActive = function() return false end end
		C_SpecializationInfo.GetSpecialization = function() return 2 end
		C_SpecializationInfo.GetSpecializationInfo = function()
			return curSpec, (curSpec == 266 and "Demonology" or "Destruction"), "", 136172
		end
		C_ClassTalents.GetLastSelectedSavedConfigID = function() return curCfg end
		C_Traits.GetConfigInfo = function(id) return id == curCfg and { name = curLoadout } or nil end
		REM.BeforePvPGates = function() return false end

		check("Loadout reminder defaults off", rc.loadoutReminder == false)
		check("LoadoutReminderState returns nil when disabled", REM.LoadoutReminderState() == nil)
		rc.loadoutReminder = true
		REM.ClearExpectedLoadout("dungeon")
		REM.ClearExpectedLoadout("pvp")
		REM.dismissedLoadoutKey = nil

		local st1 = REM.LoadoutReminderState()
		check("Dungeon pre-key shows SPEC reminder without spec name when no preferred loadout is saved",
			st1 ~= nil and st1.mode == "dungeon" and st1.mismatch == false
				and st1.text == "SPEC: M+ Demo" and not st1.text:find("Demonology", 1, true))

		REM.SetExpectedLoadout("dungeon")
		check("Matching saved dungeon spec+loadout hides reminder", REM.LoadoutReminderState() == nil)

		curLoadout = "Raid Single Target"; curCfg = 102
		local st2 = REM.LoadoutReminderState()
		check("Mismatched dungeon loadout shows SPEC expected warning without spec name",
			st2 ~= nil and st2.mode == "dungeon" and st2.mismatch == true
				and st2.text:find("^SPEC: Raid Single Target") and st2.text:find("expected M%+ Demo")
				and not st2.text:find("Demonology", 1, true))

		-- Clicking dismiss hides for this dungeon context
		REM.dismissedLoadoutKey = st2.ctxKey
		check("Dismissed loadout reminder stays hidden for same context", REM.LoadoutReminderState() == nil)
		REM.dismissedLoadoutKey = nil

		-- Active M+ hides reminder
		if C_ChallengeMode then
			C_ChallengeMode.IsChallengeModeActive = function() return true end
			check("Active M+ key hides loadout reminder", REM.LoadoutReminderState() == nil)
			C_ChallengeMode.IsChallengeModeActive = function() return false end
		end

		-- Rated PvP before gates
		_G.IsInInstance = function() return true, "arena" end
		_G.GetInstanceInfo = function() return "Nagrand Arena", "arena" end
		REM.pvpGatesOpened = false; REM.pvpSawPrep = false
		REM.BeforePvPGates = function() return true end
		C_PvP.IsRatedMap = function() return true end
		local st3 = REM.LoadoutReminderState()
		check("Rated PvP before gates shows SPEC reminder without spec name",
			st3 ~= nil and st3.mode == "pvp" and st3.mismatch == false and st3.text == "SPEC: Raid Single Target")
		REM.SetExpectedLoadout("pvp")
		check("Matching saved PvP loadout hides reminder", REM.LoadoutReminderState() == nil)
		curCfg = 199; curLoadout = "M+ AoE"
		local st4 = REM.LoadoutReminderState()
		check("Wrong loadout in Rated PvP shows SPEC expected warning",
			st4 ~= nil and st4.mode == "pvp" and st4.mismatch == true
				and st4.text:find("^SPEC: M%+ AoE") and st4.text:find("expected Raid Single Target"))

		-- Cleanup
		REM.ClearExpectedLoadout("dungeon")
		REM.ClearExpectedLoadout("pvp")
		REM.dismissedLoadoutKey = nil
		rc.loadoutReminder = false
		_G.UnitAffectingCombat = oldCombat
		_G.IsInInstance = oldInst
		_G.GetInstanceInfo = oldInstInfo
		C_PvP.IsRatedMap = oldRated
		if C_ChallengeMode then C_ChallengeMode.IsChallengeModeActive = oldCM end
		C_SpecializationInfo.GetSpecialization = oldSpec
		C_SpecializationInfo.GetSpecializationInfo = oldSpecInfo
		C_ClassTalents.GetLastSelectedSavedConfigID = oldLastCfg
		C_Traits.GetConfigInfo = oldCfgInfo
		REM.BeforePvPGates = oldBeforeGates
		REM.Update()
	end

	do
		-- 14. Arena / Party target border fix: ApplyTargetBorder must NEVER force Highlight alpha to 1
		local hl = MOCK.NewObj("Frame", nil, UIParent)
		hl.edges = {}
		for i = 1, 4 do hl.edges[i] = hl:CreateTexture(nil, "OVERLAY") end
		hl:SetAlpha(0)
		ns.ApplyTargetBorder(hl, UIParent, { 1, 1, 1 }, 2, 1, "none")
		check("ApplyTargetBorder keeps non-targeted highlight at alpha 0", hl:GetAlpha() == 0)
		ns.ApplyTargetBorder(hl, UIParent, { 1, 1, 1 }, 2, 1, "pulse")
		check("ApplyTargetBorder with pulse glow keeps parent highlight alpha 0", hl:GetAlpha() == 0)
		-- Party Refresh with no target leaves all non-targeted party frames at Highlight alpha 0
		local oldUIS = _G.UnitIsUnit
		_G.UnitIsUnit = function() return false end
		ns.Party:Refresh()
		local allZero = true
		for _, pf in ipairs(ns.Party.frames or {}) do
			if pf.Highlight and pf.Highlight:GetAlpha() ~= 0 then allZero = false end
		end
		check("Party:Refresh does not show target border on non-targeted party frames", allZero)
		_G.UnitIsUnit = oldUIS
	end

	do
		-- 15. Per-reminder pulsing glow option
		local REM = ns.Reminders
		local rc = ns.db.misc.reminders
		check("Reminder glow options default off",
			rc.missingPetGlow == false and rc.loadoutGlow == false and rc.missingBuffsGlow == false
				and rc.soulstoneGlow == false and rc.consumablesGlow == false)
		local oldPet, oldPetGlow = rc.missingPet, rc.missingPetGlow
		rc.missingPet, rc.missingPetGlow = true, true
		REM.SetTestMode(true)
		check("Enabling missingPetGlow shows pulsing glow overlay when pet reminder is visible",
			REM.petFrame and REM.petFrame.SUIRemGlow and REM.petFrame.SUIRemGlow:IsShown())
		rc.missingPetGlow = false
		REM.Update()
		check("Disabling missingPetGlow hides glow overlay",
			REM.petFrame and REM.petFrame.SUIRemGlow and not REM.petFrame.SUIRemGlow:IsShown())
		REM.SetTestMode(false)
		rc.missingPet, rc.missingPetGlow = oldPet, oldPetGlow
		REM.Update()
	end

	do
		-- 16. Per-spec loadout dropdown rules (Rated PvP & Dungeon / M+)
		local REM = ns.Reminders
		local rc = ns.db.misc.reminders
		local oldCombat = _G.UnitAffectingCombat
		local oldInst, oldInstInfo = _G.IsInInstance, _G.GetInstanceInfo
		local oldSpec, oldSpecInfo = C_SpecializationInfo.GetSpecialization, C_SpecializationInfo.GetSpecializationInfo
		local oldLastCfg, oldBySpec = C_ClassTalents.GetLastSelectedSavedConfigID, C_ClassTalents.GetConfigIDsBySpecID
		local oldCfgInfo = C_Traits.GetConfigInfo
		local oldCM = C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive

		local specs = REM.CharacterSpecs()
		check("REM.CharacterSpecs returns all Warlock specs in mock", #specs == 3 and specs[1].specID == 265 and specs[2].specID == 266)
		C_ClassTalents.GetConfigIDsBySpecID = function(sid) return sid == 266 and { 201, 202 } or { 301 } end
		C_Traits.GetConfigInfo = function(cid)
			local names = { [201] = "M+ Demo", [202] = "Raid Demo", [301] = "Arena Destro" }
			return names[cid] and { name = names[cid] } or nil
		end
		local items266 = REM.DropdownItemsForSpec("dungeon", 266)
		check("DropdownItemsForSpec includes default choices plus saved Blizzard loadouts", #items266 == 5)

		_G.UnitAffectingCombat = function() return false end
		_G.IsInInstance = function() return true, "party" end
		_G.GetInstanceInfo = function() return "Murder Row", "party" end
		if C_ChallengeMode then C_ChallengeMode.IsChallengeModeActive = function() return false end end
		local activeSpec, activeCfg = 266, 201
		C_SpecializationInfo.GetSpecialization = function() return 2 end
		C_SpecializationInfo.GetSpecializationInfo = function()
			return activeSpec, (activeSpec == 266 and "Demonology" or "Destruction"), "", 136172
		end
		C_ClassTalents.GetLastSelectedSavedConfigID = function() return activeCfg end
		rc.loadoutReminder = true
		REM.ClearExpectedLoadout("dungeon")
		REM.SetSpecRule("dungeon", 266, "cfg:201")
		REM.SetSpecRule("dungeon", 267, "wrong_spec")
		REM.SetSpecRule("dungeon", 265, "off")
		check("Per-spec dungeon loadout hides reminder when matching", REM.LoadoutReminderState() == nil)
		activeCfg = 202
		local stBad = REM.LoadoutReminderState()
		check("Per-spec dungeon loadout warns on mismatched loadout", stBad ~= nil and stBad.mismatch == true and stBad.text:find("M%+ Demo"))
		activeSpec, activeCfg = 267, 301
		local stWrong = REM.LoadoutReminderState()
		check("Per-spec wrong_spec rule warns when entering on disallowed spec",
			stWrong ~= nil and stWrong.mismatch == true and stWrong.text:find("SPEC: WRONG"))
		activeSpec = 265
		check("Per-spec off rule suppresses reminder for that spec", REM.LoadoutReminderState() == nil)

		REM.ClearExpectedLoadout("dungeon")
		rc.loadoutReminder = false
		_G.UnitAffectingCombat = oldCombat
		_G.IsInInstance, _G.GetInstanceInfo = oldInst, oldInstInfo
		C_SpecializationInfo.GetSpecialization, C_SpecializationInfo.GetSpecializationInfo = oldSpec, oldSpecInfo
		C_ClassTalents.GetLastSelectedSavedConfigID, C_ClassTalents.GetConfigIDsBySpecID = oldLastCfg, oldBySpec
		C_Traits.GetConfigInfo = oldCfgInfo
		if C_ChallengeMode then C_ChallengeMode.IsChallengeModeActive = oldCM end
		REM.Update()
	end

	do
		-- 17. "WoW Default (Tools Only)" theme disables visual/frame/skin modules and keeps PvP/M+/QoL tools
		local oldTheme = ns.db.theme
		local oldGlobalFont = ns.db.globalFont
		local oldMods = {}
		for k, v in pairs(ns.db.modules) do oldMods[k] = v end
		check("blizzardTools theme is registered", ns.THEMES_BY_ID.blizzardTools ~= nil)
		ns.ApplyTheme("blizzardTools")
		check("WoW Default (Tools Only) turns off unit frames, nameplates, skins, chat, actionBars, gameFonts",
			ns.db.modules.unitFrames == false and ns.db.modules.party == false and ns.db.modules.raid == false
				and ns.db.modules.nameplates == false and ns.db.modules.skins == false and ns.db.modules.chat == false
				and ns.db.modules.actionBars == false and ns.db.modules.gameFonts == false and ns.db.globalFont == false)
		check("WoW Default (Tools Only) keeps PvP, M+, History, and QoL tools on",
			ns.db.modules.misc == true and ns.db.modules.matchHistory == true and ns.db.modules.pvpAssist == true
				and ns.db.modules.bgTimers == true and ns.db.modules.queueInfo == true and ns.db.modules.windowMover == true
				and ns.db.modules.combatLog == true and ns.db.modules.errors == true)
		ns.ApplyTheme("flat")
		check("Switching back from blizzardTools to flat restores full UI modules",
			ns.db.modules.unitFrames == true and ns.db.modules.skins == true and ns.db.modules.nameplates == true)
		ns.db.theme = oldTheme
		ns.db.globalFont = oldGlobalFont
		ns.db.modules = oldMods
	end

	do
		-- 18. Enemy healer indicator hardening (no Warrior / unloaded false positives, no stale arena town inspects)
		local oldClass, oldPlayer, oldRole, oldInst, oldAttack =
			_G.UnitClass, _G.UnitIsPlayer, _G.UnitGroupRolesAssigned, _G.IsInInstance, _G.UnitCanAttack
		_G.UnitIsPlayer = function() return true end
		_G.UnitClass = function() return "Warrior", "WARRIOR", 1 end
		check("Warrior can never heal", ns.CanHeal("nameplate1") == false)
		_G.UnitGroupRolesAssigned = function() return "HEALER" end
		_G.IsInInstance = function() return false, "none" end
		_G.UnitCanAttack = function() return true end
		check("Roles.GetRole refuses to mark a Warrior as HEALER", ns.Roles.GetRole("nameplate1") ~= "HEALER")
		_G.UnitClass = function() return nil, nil, nil end
		check("Unloaded nil class lets authoritative role sources decide (stealthed Druid safety)", ns.CanHeal("nameplate1") == true)
		_G.UnitClass = function() return "Priest", "PRIEST", 5 end
		_G.IsInInstance = function() return true, "arena" end
		check("Roles.GetRole returns nil for hostile units in Arena so live arena specs take precedence",
			ns.Roles.GetRole("nameplate1") == nil)
		_G.UnitClass, _G.UnitIsPlayer, _G.UnitGroupRolesAssigned, _G.IsInInstance, _G.UnitCanAttack =
			oldClass, oldPlayer, oldRole, oldInst, oldAttack

		-- 19. Party DefIcons frame level & SetAuraGroupEnabled live refresh
		local pf = ns.Party and ns.Party.frames and ns.Party.frames[1]
		check("Party DefIcons sits above TextLayer",
			pf and pf.DefIcons and pf.TextLayer and pf.DefIcons:GetFrameLevel() > pf.TextLayer:GetFrameLevel())
		local refreshed = 0
		local fakeCont = {
			SUIGroupKeys = { "SUIGroup1" },
			SetAuraGroupEnabled = function() end,
			GetUnit = function() return "party1" end,
			UpdateAllAuras = function() refreshed = refreshed + 1 end,
		}
		ns.SetAuraGroupEnabled(fakeCont, 1, true)
		ns.SetAuraGroupEnabled(fakeCont, 1, true) -- unchanged: no extra refresh
		ns.SetAuraGroupEnabled(fakeCont, 1, false)
		check("SetAuraGroupEnabled refreshes auras only when group state changes", refreshed == 2)

		-- 20. Party / Raid Control Bar (CompactRaidFrameManager) skin & zero-taint hide option
		local sc = ns.db.skins
		check("Party / Raid Control Bar defaults: skin on, hide off",
			sc.raidManager == true and sc.hideRaidManager == false)
		local foundRM = false
		for _, w in ipairs(ns.Skins.WINDOWS) do
			if w.key == "raidManager" and w.frame == "CompactRaidFrameManager" then foundRM = true; break end
		end
		check("CompactRaidFrameManager registered in Skins.WINDOWS", foundRM)
		local oldMgr = _G.CompactRaidFrameManager
		local mgr = MOCK.NewObj("Frame", "CompactRaidFrameManager", UIParent)
		mgr.toggleButton = MOCK.NewObj("Button", "CompactRaidFrameManagerToggleButton", mgr)
		mgr.displayFrame = MOCK.NewObj("Frame", "CompactRaidFrameManagerDisplayFrame", mgr)
		mgr.collapsed = true
		mgr:SetAlpha(1); mgr:EnableMouse(true)
		mgr.toggleButton:SetAlpha(1); mgr.toggleButton:EnableMouse(true)
		local hiddenCalled = false
		mgr.Hide = function() hiddenCalled = true end
		_G.CompactRaidFrameManager = mgr
		sc.hideRaidManager = true
		ns.Skins:Refresh()
		check("hideRaidManager hides CompactRaidFrameManager via alpha & mouse without calling :Hide()",
			mgr:GetAlpha() == 0 and mgr:IsMouseEnabled() == false
				and mgr.toggleButton:GetAlpha() == 0 and mgr.toggleButton:IsMouseEnabled() == false
				and hiddenCalled == false)
		sc.hideRaidManager = false
		ns.Skins:Refresh()
		check("Unchecking hideRaidManager restores CompactRaidFrameManager alpha & mouse live",
			mgr:GetAlpha() == 1 and mgr:IsMouseEnabled() == true
				and mgr.toggleButton:GetAlpha() == 1 and mgr.toggleButton:IsMouseEnabled() == true)
		_G.CompactRaidFrameManager = oldMgr
	end

	do
		-- 21. Named Profile Snapshots (save multiple named presets, list, load, delete)
		local origScale = ns.db.scale
		local ok1, snap1, name1 = ns:SaveProfileSnapshot("Arena Layout")
		ns.db.scale = 1.45
		local ok2, snap2, name2 = ns:SaveProfileSnapshot("Mythic+ Push")
		local names = ns:GetSnapshotNames()
		check("SaveProfileSnapshot stores multiple named snapshots",
			ok1 and ok2 and name1 == "Arena Layout" and name2 == "Mythic+ Push"
				and #names == 2 and names[1] == "Arena Layout" and names[2] == "Mythic+ Push")
		ns.db.scale = 1.75
		local okRest1, needReload1 = ns:RestoreProfileSnapshot("Arena Layout")
		check("RestoreProfileSnapshot loads first named snapshot",
			okRest1 == true and needReload1 == false and ns.db.scale == origScale)
		local okRest2 = ns:RestoreProfileSnapshot("Mythic+ Push")
		check("RestoreProfileSnapshot loads second named snapshot",
			okRest2 == true and ns.db.scale == 1.45)
		ns:RestoreProfileSnapshot("Arena Layout")
		ns:DeleteProfileSnapshot("Arena Layout")
		ns:DeleteProfileSnapshot("Mythic+ Push")
		check("DeleteProfileSnapshot removes named snapshots cleanly", #ns:GetSnapshotNames() == 0)
	end

	do
		-- 22. World name font applies and restores cleanly even when globalFont is off
		local oldGF, oldWN = ns.db.globalFont, ns.db.worldNameFont
		local oldSysNP = _G.SystemFont_NamePlate
		local fakeNPFont = MOCK.NewObj("FontString", nil, UIParent)
		fakeNPFont:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
		_G.SystemFont_NamePlate = fakeNPFont
		ns.db.globalFont = false
		ns.db.worldNameFont = true
		ns.GlobalFont:Apply()
		check("GF.ApplyWorldNameFont sets SystemFont_NamePlate when worldNameFont is on",
			fakeNPFont:GetFont() == ns.GetFontPath())
		ns.db.worldNameFont = false
		ns.GlobalFont:Apply()
		check("GF.ApplyWorldNameFont restores SystemFont_NamePlate when worldNameFont is turned off",
			fakeNPFont:GetFont() ~= ns.GetFontPath())
		_G.SystemFont_NamePlate = oldSysNP
		ns.db.globalFont, ns.db.worldNameFont = oldGF, oldWN
		ns.GlobalFont:Apply()

		-- 23. RestyleToastFontString keeps Rare blue & Epic purple item colors intact
		local lootF = MOCK.NewObj("Frame", nil, UIParent)
		local rareFS = lootF:CreateFontString(nil, "OVERLAY")
		local rareCol = { 0.00, 0.44, 0.87, 1 }
		rareFS.GetTextColor = function() return rareCol[1], rareCol[2], rareCol[3], rareCol[4] end
		rareFS.SetTextColor = function(_, r, g, b, a) rareCol = { r, g, b, a } end
		lootF.ItemName = rareFS
		ns.Skins.SkinOtherToast(lootF, { 0.00, 0.44, 0.87 }, true)
		check("SkinOtherToast preserves Rare blue item quality text color",
			rareCol[1] < 0.05 and rareCol[3] > 0.80)

		-- 24. Switching blizzardTools -> flat preserves previous raid.enabled=false and restores worldNameFont
		local oldTheme, oldRaidEn, oldWN2 = ns.db.theme, ns.db.raid.enabled, ns.db.worldNameFont
		local oldMods = {}
		for k, v in pairs(ns.db.modules) do oldMods[k] = v end
		ns.db.raid.enabled = false
		ns.db.worldNameFont = true
		ns.ApplyTheme("blizzardTools")
		ns.ApplyTheme("flat")
		check("Switching blizzardTools back to flat preserves raid.enabled=false and restores worldNameFont",
			ns.db.raid.enabled == false and ns.db.worldNameFont == true)
		ns.db.theme, ns.db.raid.enabled, ns.db.worldNameFont, ns.db.modules = oldTheme, oldRaidEn, oldWN2, oldMods
	end

	do
		-- 25. M+ Timer HUD resize, font options, ReadyCheck-Ready checkmark, and +3/+2 split lines
		local mt = ns.db.misc.mplusTimer
		local oldEn, oldSc, oldW, oldBH, oldTS = mt.enabled, mt.scale, mt.width, mt.barHeight, mt.timerSize
		mt.enabled, mt.scale, mt.width, mt.barHeight, mt.timerSize = true, 1.25, 300, 16, 22
		ns.MPlusTimer.SetTestMode(true)
		local f = ns.MPlusTimer.frame
		check("M+ Timer applies scale, width, barHeight, and clock font size",
			f and f:IsShown() and f:GetScale() == 1.25 and f:GetWidth() == 300
				and f.timerBar:GetHeight() == 16 and select(2, f.clockText:GetFont()) == 22)
		check("M+ Timer shows raised +3 and +2 split tick lines on timer bar",
			f.timerBar.tick3 and f.timerBar.tick3:IsShown() and f.timerBar.tick2 and f.timerBar.tick2:IsShown())
		check("M+ Timer uses ReadyCheck-Ready green checkmark texture for completed bosses (no missing-glyph box)",
			f.bossLines[1] and (f.bossLines[1]:GetText() or ""):find("ReadyCheck%-Ready") ~= nil)
		ns.MPlusTimer.SetTestMode(false)
		mt.enabled, mt.scale, mt.width, mt.barHeight, mt.timerSize = oldEn, oldSc, oldW, oldBH, oldTS
		ns.MPlusTimer.Render()

		-- 26. Utility Bar: never-show dropdown option & vertical orientation
		local ub = ns.db.misc.utilityBar
		local oldUbEn, oldWhere, oldOri = ub.enabled, ub.where, ub.orientation
		check("UtilityBar InWhere('never') always returns false", ns.UtilityBar.InWhere("never") == false)
		ub.enabled, ub.where, ub.orientation = true, "always", "HORIZONTAL"
		ns.UtilityBar.Refresh()
		local uf = ns.UtilityBar.frame
		local hW, hH = uf:GetWidth(), uf:GetHeight()
		ub.orientation = "VERTICAL"
		ns.UtilityBar.Refresh()
		local vW, vH = uf:GetWidth(), uf:GetHeight()
		check("UtilityBar VERTICAL orientation produces tall narrow layout", vH > vW and vH > hH and vW < hW)
		ub.where = "never"
		ns.UtilityBar.Refresh()
		check("UtilityBar hidden when where='never'", not uf:IsShown() and uf.SUIActive == false)
		ub.enabled, ub.where, ub.orientation = oldUbEn, oldWhere, oldOri
		ns.UtilityBar.Refresh()
	end

	do
		-- 27. Snapshot restore reload safety: no Refresh before reload, secure /reload button on RELOAD_BLOCKED, combat deferral
		local origTheme = ns.db.theme
		ns:SaveProfileSnapshot("ThemeSnap")
		ns.db.theme = (origTheme == "wowplus") and "flat" or "wowplus"
		local refreshed = 0
		local oldRefresh = ns.Refresh
		ns.Refresh = function(self) refreshed = refreshed + 1; return oldRefresh(self) end
		local okR, needR = ns:RestoreProfileSnapshot("ThemeSnap")
		ns.Refresh = oldRefresh
		check("RestoreProfileSnapshot skips ns:Refresh when reload is required", okR == true and needR == true and refreshed == 0 and ns.db.theme == origTheme)
		ns:DeleteProfileSnapshot("ThemeSnap")

		-- RELOAD_BLOCKED offers a SecureActionButtonTemplate /reload button OOC
		ns.ShowDialog("RELOAD_BLOCKED")
		local dlg = ns.dialog
		check("RELOAD_BLOCKED shows secure /reload macro button",
			dlg and dlg:IsShown() and dlg.secureYes and dlg.secureYes:IsShown()
				and dlg.secureYes:GetAttribute("type") == "macro"
				and dlg.secureYes:GetAttribute("macrotext") == "/reload"
				and not dlg.yes:IsShown())
		dlg:Hide()
		check("Hiding dialog hides secure /reload button", not dlg.secureYes:IsShown())

		-- In combat, ns.Reload() does not call ReloadUI() and queues RELOAD_BLOCKED for OOC
		local reloads, printed = 0, {}
		local oldReload, oldPrint, oldCombat = ReloadUI, ns.Print, InCombatLockdown
		ReloadUI = function() reloads = reloads + 1 end
		ns.Print = function(_, m) printed[#printed + 1] = m end
		InCombatLockdown = function() return true end
		ns.Reload()
		check("ns.Reload() in combat skips ReloadUI and tells user", reloads == 0 and #printed == 1 and printed[1]:find("/reload", 1, true) ~= nil)
		InCombatLockdown = oldCombat
		MOCK.Fire("PLAYER_REGEN_ENABLED")
		check("Leaving combat opens RELOAD_BLOCKED dialog", ns.dialog and ns.dialog:IsShown() and ns.dialog.info == ns.Dialogs.RELOAD_BLOCKED)
		if ns.dialog then ns.dialog:Hide() end

		-- Handled Reload() refusal right after ns.Reload() is not logged as a crash in Error Catcher
		local E = ns.Errors
		local beforeErrs = E and E.Store and #E.Store().list or 0
		ns.Reload()
		if E and E.OnBlocked then E.OnBlocked("ADDON_ACTION_BLOCKED", "StinkieUI", "Reload()") end
		local afterErrs = E and E.Store and #E.Store().list or 0
		check("Error Catcher does not log handled Reload() refusal", afterErrs == beforeErrs)
		ns.reloading = nil
		ReloadUI, ns.Print = oldReload, oldPrint
	end

	(function()
		-- 28. Spec reminder auto-dismiss in Raid (first pull -> hidden until respec), M+ (start), and PvP/Shuffle (gates open -> hidden rest of match)
		local REM, rc = ns.Reminders, ns.db.misc.reminders
		local oldEn = rc.loadoutReminder
		local oldCombat = _G.UnitAffectingCombat
		local oldInst, oldInstInfo = _G.IsInInstance, _G.GetInstanceInfo
		local oldSpec, oldSpecInfo = C_SpecializationInfo.GetSpecialization, C_SpecializationInfo.GetSpecializationInfo
		local oldLastCfg, oldCfgInfo = C_ClassTalents.GetLastSelectedSavedConfigID, C_Traits.GetConfigInfo
		local oldBefore, oldRated, oldState = REM.BeforePvPGates, C_PvP.IsRatedMap, C_PvP.GetActiveMatchState
		local oldCM = C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive

		local curSpec, curCfg, curLoadout = 266, 401, "Raid ST"
		local curKind, curInstName, curInstID = "raid", "Voidspire", 2901
		local curBefore, curMatchState = false, Enum.PvPMatchState.StartUp
		_G.UnitAffectingCombat = function() return false end
		_G.IsInInstance = function() return true, curKind end
		_G.GetInstanceInfo = function() return curInstName, curKind, 15, "Heroic", 20, 0, false, curInstID end
		C_SpecializationInfo.GetSpecialization = function() return 2 end
		C_SpecializationInfo.GetSpecializationInfo = function()
			return curSpec, (curSpec == 266 and "Demonology" or "Affliction"), "", 136172
		end
		C_ClassTalents.GetLastSelectedSavedConfigID = function() return curCfg end
		C_Traits.GetConfigInfo = function() return { name = curLoadout } end
		REM.BeforePvPGates = function() return curBefore end
		C_PvP.IsRatedMap = function() return true end
		C_PvP.GetActiveMatchState = function() return curMatchState end
		if C_ChallengeMode then C_ChallengeMode.IsChallengeModeActive = function() return false end end

		rc.loadoutReminder = true
		REM.ClearExpectedLoadout("raid")
		REM.ClearExpectedLoadout("dungeon")
		REM.ClearExpectedLoadout("pvp")
		REM.TrackLoadoutAutoDismiss("PLAYER_ENTERING_WORLD")

		-- Raid: shows before first pull
		local sr1 = REM.LoadoutReminderState()
		check("Raid before first pull shows SPEC reminder without spec name",
			sr1 ~= nil and sr1.mode == "raid" and sr1.text == "SPEC: Raid ST")
		-- First pull starts -> auto-dismisses and stays hidden after combat ends
		REM.TrackLoadoutAutoDismiss("ENCOUNTER_START")
		check("Raid auto-dismisses after first pull starts", REM.LoadoutReminderState() == nil)
		-- Releasing / zoning back into same raid keeps it dismissed
		REM.TrackLoadoutAutoDismiss("PLAYER_ENTERING_WORLD")
		check("Raid stays dismissed for rest of raid on same spec", REM.LoadoutReminderState() == nil)
		-- Respec inside raid brings reminder back
		curSpec = 265; curLoadout = "Aff Raid"
		REM.TrackLoadoutAutoDismiss("PLAYER_SPECIALIZATION_CHANGED")
		local sr2 = REM.LoadoutReminderState()
		check("Raid reminder reappears after respec", sr2 ~= nil and sr2.mode == "raid" and sr2.text == "SPEC: Aff Raid")
		-- Next pull after respec auto-dismisses again
		REM.TrackLoadoutAutoDismiss("PLAYER_REGEN_DISABLED")
		check("Raid auto-dismisses again on next pull after respec", REM.LoadoutReminderState() == nil)

		-- M+: shows before run, auto-dismisses on CHALLENGE_MODE_START and stays hidden for that run
		curKind, curInstName, curInstID = "party", "Murder Row", 2813
		REM.TrackLoadoutAutoDismiss("PLAYER_ENTERING_WORLD")
		check("M+ shows before run starts", REM.LoadoutReminderState() ~= nil)
		REM.TrackLoadoutAutoDismiss("CHALLENGE_MODE_START")
		check("M+ auto-dismisses after run starts", REM.LoadoutReminderState() == nil)
		REM.TrackLoadoutAutoDismiss("CHALLENGE_MODE_RESET")
		check("M+ reset re-enables pre-key reminder", REM.LoadoutReminderState() ~= nil)

		-- PvP / Solo Shuffle: shows before round 1 gates, stays hidden in round 2+ after gates open
		curKind, curInstName, curInstID = "arena", "Nagrand Arena", 1505
		curBefore, curMatchState = true, Enum.PvPMatchState.StartUp
		REM.TrackLoadoutAutoDismiss("PLAYER_ENTERING_WORLD")
		local sp1 = REM.LoadoutReminderState()
		check("PvP Shuffle shows before round 1 gates open", sp1 ~= nil and sp1.mode == "pvp" and sp1.text == "SPEC: Aff Raid")
		-- Round 1 gates open
		curBefore, curMatchState = false, Enum.PvPMatchState.Engaged
		REM.TrackLoadoutAutoDismiss("PVP_MATCH_STATE_CHANGED")
		check("PvP auto-dismisses when gates open", REM.LoadoutReminderState() == nil)
		-- Round 2 prep starts (BeforePvPGates returns true again) -> must stay hidden rest of Shuffle!
		curBefore, curMatchState = true, Enum.PvPMatchState.StartUp
		REM.TrackLoadoutAutoDismiss("PVP_MATCH_STATE_CHANGED")
		check("Solo Shuffle stays hidden in round 2+ after round 1 gates opened", REM.LoadoutReminderState() == nil)
		-- New match resets it
		REM.TrackLoadoutAutoDismiss("PLAYER_ENTERING_WORLD")
		check("New PvP match shows reminder again before gates", REM.LoadoutReminderState() ~= nil)

		-- Cleanup
		rc.loadoutReminder = oldEn
		REM.pvpGatesOpened, REM.pvpSawPrep, REM.mplusStarted = false, false, nil
		REM.raidPulledInst, REM.raidPulledSpec, REM.dismissedLoadoutKey = nil, nil, nil
		_G.UnitAffectingCombat = oldCombat
		_G.IsInInstance, _G.GetInstanceInfo = oldInst, oldInstInfo
		C_SpecializationInfo.GetSpecialization, C_SpecializationInfo.GetSpecializationInfo = oldSpec, oldSpecInfo
		C_ClassTalents.GetLastSelectedSavedConfigID, C_Traits.GetConfigInfo = oldLastCfg, oldCfgInfo
		REM.BeforePvPGates, C_PvP.IsRatedMap, C_PvP.GetActiveMatchState = oldBefore, oldRated, oldState
		if C_ChallengeMode then C_ChallengeMode.IsChallengeModeActive = oldCM end
	end)();

	(function()
		-- 29. PvP Assist test mode ("arena" preset) hides party targets for hidden party slots
		local P, PT = ns.Party, ns.PartyTargets
		if P and P.holder and PT and PT.holder then
			P:SetTestMode(true, "arena")
			check("Party arena test preset reports PreviewCount == 2", P.PreviewCount() == 2)
			local shownPT = 0
			for i, f in ipairs(PT.frames) do
				if f:IsShown() then shownPT = shownPT + 1 end
			end
			check("PvP Assist test mode only shows 2 party targets matching the 2 shown party frames",
				shownPT == 2 and PT.frames[1]:IsShown() and PT.frames[2]:IsShown()
					and (not PT.frames[3] or not PT.frames[3]:IsShown())
					and (not PT.frames[4] or not PT.frames[4]:IsShown()))
			P:SetTestMode(false)
		end

		-- 30. Arena castbars: Left, Right, and Detached (movable holder)
		local A = ns.Arena
		if A and A.active and A.frames[1] and A.frames[1].Castbar then
			local cb = ns.db.arena.castbar
			local oldPos, oldW, oldSp = cb.position, cb.width, cb.spacing
			local f1 = A.frames[1]
			local captured = {}
			local oldSP = f1.Castbar.SetPoint
			f1.Castbar.SetPoint = function(self, pt, rel, relPt, x, y)
				captured[#captured + 1] = { pt = pt, rel = rel, relPt = relPt, x = x, y = y }
				return oldSP(self, pt, rel, relPt, x, y)
			end

			cb.position, cb.width = "LEFT", 132
			captured = {}
			A:Refresh()
			check("Arena castbar LEFT attaches RIGHT edge to left side with configured width",
				#captured >= 1 and captured[1].pt == "RIGHT" and captured[1].relPt == "LEFT"
					and f1.Castbar:GetWidth() == 132 and A.castbarHolder.SUIActive == false)

			cb.position = "RIGHT"
			captured = {}
			A:Refresh()
			check("Arena castbar RIGHT attaches LEFT edge to right side",
				#captured >= 1 and captured[1].pt == "LEFT" and captured[1].relPt == "RIGHT"
					and A.castbarHolder.SUIActive == false)

			cb.position, cb.width, cb.spacing = "DETACHED", 164, 10
			captured = {}
			A:Refresh()
			check("Arena castbar DETACHED activates castbarHolder mover and anchors to it",
				A.castbarHolder ~= nil and A.castbarHolder.SUIActive == true
					and #captured >= 1 and captured[1].rel == A.castbarHolder
					and f1.Castbar:GetWidth() == 164)

			A:SetTestMode(true)
			check("Arena test mode in DETACHED shows all 3 preview castbars",
				A.frames[1].Castbar:IsShown() and A.frames[2].Castbar:IsShown() and A.frames[3].Castbar:IsShown())
			A:SetTestMode(false)

			f1.Castbar.SetPoint = oldSP
			cb.position, cb.width, cb.spacing = oldPos, oldW, oldSp
			A:Refresh()
		end
	end)();

	(function()
		-- 31. Audit regressions: UF.UpdateAll buffs on Target/Raid, Arena Castbar preview clear,
		--     secure reload useOnKeyDown, UtilityBar never+unlock, Fonts worldNameFont=false,
		--     Castbar empty interruptedBy, MatchRecorder RecordRaid zone-out snapState
		local UF = ns.UF
		local tf = UF and UF.frames and UF.frames.target
		if tf and tf.Buffs then
			local tc = ns.db.units.target.auras
			local oldBuffs = tc.buffs
			tc.buffs = true
			local oldExists = UnitExists
			UnitExists = function() return true end
			UF.UpdateAll(tf)
			check("UF.UpdateAll enables Target f.Buffs from uc.auras.buffs", tf.Buffs._unit == "target")
			-- Raid/Boss frame (no ns.db.units entry): UF.UpdateAll must not clobber f.Buffs set by PostUpdate
			local fakeRaid = {
				unit = "raid1",
				Health = tf.Health, HealthText = tf.HealthText, Power = tf.Power, Name = tf.Name,
				Level = tf.Level, Leader = tf.Leader, Marker = tf.Marker, Absorb = tf.Absorb,
				OverAbsorb = tf.OverAbsorb, HealPred = tf.HealPred, HealAbsorb = tf.HealAbsorb,
				Buffs = { _unit = "raid1", GetUnit = function(self) return self._unit end,
					SetUnit = function(self, u) self._unit = u end,
					SetEnabled = function(self, on) if not on then self._unit = nil end end,
					UpdateAllAuras = function() end },
			}
			UF.UpdateAll(fakeRaid)
			check("UF.UpdateAll does not wipe f.Buffs on Raid/Boss frames", fakeRaid.Buffs._unit == "raid1")
			UnitExists = oldExists
			tc.buffs = oldBuffs
		end

		local A = ns.Arena
		if A and A.active and A.frames[3] and A.frames[3].Castbar then
			A:SetTestMode(true)
			check("Arena test mode sets Castbar.preview", A.frames[3].Castbar.preview == true)
			A:SetTestMode(false)
			check("Exiting Arena test mode clears Castbar.preview on all frames",
				not A.frames[1].Castbar.preview and not A.frames[2].Castbar.preview and not A.frames[3].Castbar.preview)
		end

		ns.ShowDialog("RELOAD_BLOCKED")
		local sb = ns.dialog and ns.dialog.secureYes
		check("RELOAD_BLOCKED secure button uses LeftButtonUp with useOnKeyDown=false",
			sb ~= nil and sb:GetAttribute("useOnKeyDown") == false and sb:GetAttribute("macrotext") == "/reload")
		if ns.dialog then ns.dialog:Hide() end

		local ub = ns.db.misc.utilityBar
		local oldUbEn, oldUbW = ub.enabled, ub.where
		ub.enabled, ub.where = true, "never"
		ns.UtilityBar.Refresh()
		for _, fn in ipairs(ns.lockCallbacks) do pcall(fn, true) end
		check("UtilityBar where='never' stays hidden during global Unlock/Preview",
			not (ns.UtilityBar.frame and ns.UtilityBar.frame:IsShown()))
		for _, fn in ipairs(ns.lockCallbacks) do pcall(fn, false) end
		ub.enabled, ub.where = oldUbEn, oldUbW
		ns.UtilityBar.Refresh()

		-- Castbar empty interruptedBy must not flash INTERRUPTED
		local pcb = UF and UF.frames and UF.frames.player and UF.frames.player.Castbar
		if pcb then
			pcb.unit = "player"
			pcb.castID = 777
			pcb.holdTime = 0
			pcb:Show()
			pcb:GetScript("OnEvent")(pcb, "UNIT_SPELLCAST_CHANNEL_STOP", "player", nil, nil, "", 777)
			check("Castbar empty interruptedBy string does not trigger INTERRUPTED",
				not pcb:IsShown() and pcb.holdTime == 0)
		end

		-- Fonts: worldNameFont=false stays restored even while globalFont=true
		local oldGF, oldWN = ns.db.globalFont, ns.db.worldNameFont
		local oldNPF, oldGetFonts = _G.SystemFont_NamePlate, _G.GetFonts
		local fakeF = MOCK.NewObj("FontString", nil, UIParent)
		fakeF:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
		_G.SystemFont_NamePlate = fakeF
		_G.GetFonts = function() return { "SystemFont_NamePlate" } end
		ns.db.globalFont, ns.db.worldNameFont = true, true
		ns.GlobalFont:Apply()
		ns.db.worldNameFont = false
		ns.GlobalFont:Apply()
		check("Fonts: turning off worldNameFont stays restored even while globalFont is on",
			fakeF:GetFont() ~= ns.GetFontPath())
		_G.SystemFont_NamePlate, _G.GetFonts = oldNPF, oldGetFonts
		ns.db.globalFont, ns.db.worldNameFont = oldGF, oldWN
		ns.GlobalFont:Apply()
	end)();

	-- 7-item feature batch: FlagCap drop/return/cap, BG Timer Shift-click, Queue pop countdown,
	-- PvP trinket reminder, Arena 1/2/3 badges, Bag gold/currency bar, Raid/Delve combat logging,
	-- Post-run spell recaps, M+ affix filter & 8-dungeon matrix, Delves & ? / ?? boss tracker.
	(function()
		-- 1) FlagCap: DROPPED countdown, RETURNED (5s) and CAPPED! (5s) banners
		do
			local FC = ns.FlagCap
			local L = FC.Logic
			check("FlagCap Logic.Status returns DROPPED when not carried even inside cap radius",
				L.Status(5, 25, false) == "DROPPED" and L.Status(5, 25, true) == "ONCAP")
			local oldInstFC = _G.GetInstanceInfo
			local oldIsInFC = _G.IsInInstance
			_G.IsInInstance = function() return true, "pvp" end
			_G.GetInstanceInfo = function() return "Warsong Gulch", "pvp", 0, "", 10, 0, false, 2106 end
			MOCK.mapID = 1339
			MOCK.flags = { { tex = 137200 }, { tex = 137218 } }
			MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
			MOCK.Advance(1.2)
			-- Pick up Alliance flag and drop it mid-field -> disappears -> RETURNED banner for 5s
			MOCK.flags[1].x, MOCK.flags[1].y = 0.50, 0.50
			MOCK.Advance(0.3)
			MOCK.Advance(2.0) -- stationary with no carrier -> dropped
			local sawDrop = false
			for _, o in ipairs(MOCK.frames) do
				if o._kind == "FontString" and type(o._text) == "string"
					and (o._text:find("^DROPPED %d+s$") or o._text:find("^DROP %d+s$")) then
					sawDrop = true
				end
			end
			check("FlagCap shows DROPPED countdown timer when flag is on ground", sawDrop)
			MOCK.flags[1].x, MOCK.flags[1].y = nil, nil -- returned to base
			MOCK.Advance(0.3)
			check("FlagCap records 5s RETURNED banner when dropped flag disappears",
				FC.recent and FC.recent.Alliance and FC.recent.Alliance.status == "RETURNED" and FC.holder:IsShown())
			-- Advance past 5s hold -> banner expires
			MOCK.Advance(5.5)
			check("FlagCap RETURNED banner clears after 5 seconds", not (FC.recent and FC.recent.Alliance))

			-- Disappearing near cap spot WITHOUT a score increase must NOT falsely report CAPPED!
			local origWM = rawget(_G, "C_UIWidgetManager")
			local scoreA, scoreH = 0, 0
			rawset(_G, "C_UIWidgetManager", {
				GetTopCenterWidgetSetID = function() return 99 end,
				GetAllWidgetsBySetID = function() return { { widgetID = 1, widgetType = Enum.UIWidgetVisualizationType.DoubleStatusBar, orderIndex = 1 } } end,
				GetDoubleStatusBarWidgetVisualizationInfo = function() return { leftBarValue = scoreA, rightBarValue = scoreH, leftBarMax = 3 } end,
			})
			MOCK.flags[1].x, MOCK.flags[1].y = 0.530, 0.930 -- right on Horde cap spot
			MOCK.Advance(0.3)
			MOCK.flags[1].x, MOCK.flags[1].y = nil, nil -- returned on cap (score stays 0-0)
			MOCK.Advance(0.3)
			check("FlagCap does NOT falsely say CAPPED! when flag vanishes near cap without score increase",
				FC.recent and FC.recent.Alliance and FC.recent.Alliance.status == "RETURNED")
			MOCK.Advance(5.5)

			-- Confirmed score increase (Horde caps Alliance flag: scoreH 0 -> 1) triggers 5s CAPPED! banner
			MOCK.flags[1].x, MOCK.flags[1].y = 0.50, 0.20
			MOCK.Advance(0.3)
			MOCK.flags[1].x, MOCK.flags[1].y = 0.530, 0.930
			MOCK.Advance(0.3)
			scoreH = 1
			MOCK.flags[1].x, MOCK.flags[1].y = nil, nil
			MOCK.Advance(0.3)
			check("FlagCap records 5s CAPPED banner when carrying team score actually increases",
				FC.recent and FC.recent.Alliance and FC.recent.Alliance.status == "CAPPED" and FC.holder:IsShown())
			MOCK.Advance(5.5)
			check("FlagCap CAPPED banner clears after 5 seconds", not (FC.recent and FC.recent.Alliance))

			-- Blitz cross-faction carrier scan: mercenary Horde player (Alliance race) still resolves
			-- Horde team, splits ally vs enemy arena1/arena2 carriers, and class-colors enemy FC
			local origUFG, origGBAF, origUE, origUIF, origUN, origUC, origUPC = _G.UnitFactionGroup, _G.GetBattlefieldArenaFaction,
				_G.UnitExists, _G.UnitIsFriend, _G.UnitName, _G.UnitClass, _G.UnitPvpClassification
			_G.UnitFactionGroup = function() return "Alliance" end
			_G.GetBattlefieldArenaFaction = function() return 0 end -- Horde team in Blitz
			_G.UnitExists = function(u) return u == "arena1" or u == "arena2" end
			_G.UnitIsFriend = function(_, u) return u == "arena1" end -- arena1 = ally FC, arena2 = enemy FC
			_G.UnitPvpClassification = function() return nil end
			_G.UnitName = function(u) if u == "arena1" then return "AllyMonk" elseif u == "arena2" then return "EnemyMonk" end end
			_G.UnitClass = function(u) if u == "arena1" or u == "arena2" then return "Monk", "MONK", 10 end end
			FC.myFaction = "Alliance" -- stale race faction from load screen
			FC.ScanCarriers()
			check("Blitz ScanCarriers resolves mercenary Horde team, assigns ally/enemy arena carriers, and keeps enemy class",
				FC.myFaction == "Horde"
				and FC.carriers.Alliance and FC.carriers.Alliance.name == "AllyMonk" and FC.carriers.Alliance.class == "MONK"
				and FC.carriers.Horde and FC.carriers.Horde.name == "EnemyMonk" and FC.carriers.Horde.class == "MONK")
			_G.UnitFactionGroup, _G.GetBattlefieldArenaFaction, _G.UnitExists, _G.UnitIsFriend, _G.UnitName, _G.UnitClass, _G.UnitPvpClassification =
				origUFG, origGBAF, origUE, origUIF, origUN, origUC, origUPC
			rawset(_G, "C_UIWidgetManager", origWM)
			_G.GetInstanceInfo = oldInstFC
			_G.IsInInstance = oldIsInFC
		end

		-- 2) BG Timers: Shift-click callout formatting & chat routing
		do
			local T = ns.BGTimers
			local msgBase = T.FormatCallout({ label = "Blacksmith", kind = "base", team = "Alliance", endTime = 145 }, 100)
			check("BGTimers FormatCallout formats base timer with team and remaining clock",
				msgBase and msgBase:find("Blacksmith", 1, true) ~= nil and msgBase:find("Alliance", 1, true) ~= nil and msgBase:find("0:45", 1, true) ~= nil)
			local msgRes = T.FormatCallout({ label = "Res Wave", kind = "res", endTime = 112 }, 100)
			check("BGTimers FormatCallout formats res wave countdown",
				msgRes and msgRes:find("Res Wave", 1, true) ~= nil and msgRes:find("0:12", 1, true) ~= nil)
			local sentMsg, sentChan
			local oldCI = rawget(_G, "C_ChatInfo")
			local oldGrp = _G.IsInGroup
			rawset(_G, "C_ChatInfo", { SendChatMessage = function(m, c) sentMsg, sentChan = m, c end })
			_G.IsInGroup = function(cat) return cat == LE_PARTY_CATEGORY_INSTANCE end
			check("BGTimers SendCallout sends to INSTANCE_CHAT in instance group",
				T.SendCallout("Blacksmith: 0:30") == true and sentChan == "INSTANCE_CHAT" and sentMsg == "Blacksmith: 0:30")
			rawset(_G, "C_ChatInfo", oldCI)
			_G.IsInGroup = oldGrp
		end

		-- 3) QueueInfo: queue pop expiration countdown & progress strip
		do
			local Q = ns.QueueInfo
			local oldGetStatus = _G.GetBattlefieldStatus
			local oldGetExp = _G.GetBattlefieldPortExpiration
			local oldGetWait = _G.GetBattlefieldTimeWaited
			local oldGetEst = _G.GetBattlefieldEstimatedWaitTime
			local oldMax = _G.GetMaxBattlefieldID
			local oldHidePvP = ns.db.queueInfo.hideInPvP
			ns.db.queueInfo.hideInPvP = false
			_G.GetMaxBattlefieldID = function() return 1 end
			_G.GetBattlefieldStatus = function() return "confirm", "Rated Battleground Blitz", nil, nil, nil, nil, nil, nil, nil, "BLITZ" end
			_G.GetBattlefieldPortExpiration = function() return 12 end
			_G.GetBattlefieldTimeWaited = function() return 90000 end
			_G.GetBattlefieldEstimatedWaitTime = function() return 120000 end
			local qs = Q.Read()
			check("QueueInfo.Read captures GetBattlefieldPortExpiration on confirm queue",
				#qs == 1 and qs[1].status == "confirm" and qs[1].expires == 12)
			Q:Update()
			local row = Q.rows and Q.rows[1]
			check("QueueInfo renders countdown text and popBar strip when queue pops",
				row and row:IsShown() and row.cells and row.cells[1]:GetText():find("Ready! 12s", 1, true) ~= nil and row.popBar and row.popBar:IsShown())
			ns.db.queueInfo.hideInPvP = oldHidePvP
			_G.GetBattlefieldStatus = oldGetStatus
			_G.GetBattlefieldPortExpiration = oldGetExp
			_G.GetBattlefieldTimeWaited = oldGetWait
			_G.GetBattlefieldEstimatedWaitTime = oldGetEst
			_G.GetMaxBattlefieldID = oldMax
			Q:Update()
		end

		-- 4) Missing PvP Medallion / CC-breaker trinket reminder (default off, before gates open)
		do
			local REM = ns.Reminders
			check("PvP trinket reminder defaults to off", ns.defaults.misc.reminders.pvpTrinket == false)
			local oldGetSpell = _G.GetItemSpell
			local oldCItem = rawget(_G, "C_Item")
			local oldGetInvID = _G.GetInventoryItemID
			local oldIsInInst = _G.IsInInstance
			local oldPVPMatch = rawget(_G, "C_PvP")
			_G.GetInventoryItemID = function(_, slot) return slot == 13 and 200001 or nil end
			rawset(_G, "C_Item", { GetItemSpell = function() return "Mastery Surge", 999999 end, GetItemNameByID = function() return "PvE Stat Stick" end })
			_G.GetItemSpell = function() return "Mastery Surge", 999999 end
			check("HasPvPTrinket returns false when only PvE trinkets are equipped", not REM.HasPvPTrinket())
			rawset(_G, "C_Item", { GetItemSpell = function() return "Gladiator's Medallion", 336126 end })
			_G.GetItemSpell = function() return "Gladiator's Medallion", 336126 end
			check("HasPvPTrinket detects Gladiator's Medallion by spell ID", REM.HasPvPTrinket() == true)

			-- MissingPvPTrinket fires only in PvP before gates open when enabled
			local oldOpt = ns.db.misc.reminders.pvpTrinket
			ns.db.misc.reminders.pvpTrinket = true
			rawset(_G, "C_Item", { GetItemSpell = function() return "Mastery Surge", 999999 end, GetItemNameByID = function() return "PvE Stat Stick" end })
			_G.GetItemSpell = function() return "Mastery Surge", 999999 end
			_G.IsInInstance = function() return true, "arena" end
			REM.pvpGatesOpened = nil
			rawset(_G, "C_PvP", { GetActiveMatchState = function() return Enum.PvPMatchState.StartUp end })
			check("MissingPvPTrinket triggers in arena before gates open without PvP trinket", REM.MissingPvPTrinket() == true)
			rawset(_G, "C_PvP", { GetActiveMatchState = function() return Enum.PvPMatchState.Engaged end })
			check("MissingPvPTrinket auto-dismisses once PvP gates open", not REM.MissingPvPTrinket())
			ns.db.misc.reminders.pvpTrinket = oldOpt
			_G.GetItemSpell = oldGetSpell
			rawset(_G, "C_Item", oldCItem)
			_G.GetInventoryItemID = oldGetInvID
			_G.IsInInstance = oldIsInInst
			rawset(_G, "C_PvP", oldPVPMatch)
		end

		-- 5) Optional Arena 1 / 2 / 3 badges on Arena frames & Nameplates (default off)
		do
			check("Arena 1/2/3 badges default off on Arena frames and Nameplates",
				ns.defaults.arena.arenaNumbers == false and ns.defaults.nameplates.arenaNumbers == false)
			local A = ns.Arena
			if A and A.frames and A.frames[1] then
				local oldAN = ns.db.arena.arenaNumbers
				A:SetTestMode(true)
				ns.db.arena.arenaNumbers = false
				A:Refresh()
				check("Arena frame shows player name when arenaNumbers is false",
					A.frames[1].Name:GetText() == "Stinkie" and A.frames[3].Name:GetText() == "Hunkie")
				ns.db.arena.arenaNumbers = true
				A:Refresh()
				check("Arena frame replaces player names with 1 / 2 / 3 when arenaNumbers is true",
					A.frames[1].Name:GetText() == "1" and A.frames[2].Name:GetText() == "2" and A.frames[3].Name:GetText() == "3")
				ns.db.arena.arenaNumbers = oldAN
				A:SetTestMode(false)
				A:Refresh()
			end
			local NP = ns.Nameplates
			if NP and NP.UpdateArenaNumber then
				local plate = MOCK.NewObj("Frame", nil, UIParent)
				local oldGet = C_NamePlate.GetNamePlateForUnit
				local oldInst = _G.IsInInstance
				local oldUIU = _G.UnitIsUnit
				local oldFriend = _G.UnitIsFriend
				_G.IsInInstance = function() return true, "arena" end
				_G.UnitIsFriend = function() return false end
				_G.UnitIsUnit = function(u, other) return u == "nameplate88" and other == "arena2" end
				rawset(C_NamePlate, "GetNamePlateForUnit", function(u) if u == "nameplate88" then return plate end end)
				NP.SetupPlate("nameplate88")
				local pf = plate.SUIFrame
				pf.friendly = false
				local oldNPA = ns.db.nameplates.arenaNumbers
				ns.db.nameplates.arenaNumbers = false
				NP.UpdateArenaNumber(pf)
				check("Nameplate Arena 1/2/3 badge hidden when disabled", not pf.ArenaNum:IsShown())
				ns.db.nameplates.arenaNumbers = true
				NP.UpdateArenaNumber(pf)
				check("Nameplate Arena 1/2/3 badge shows matching arena index via secret-safe alpha",
					pf.ArenaNum:IsShown() and pf.ArenaNum.slots[2]:GetAlpha() == 1 and pf.ArenaNum.slots[1]:GetAlpha() == 0)
				ns.db.nameplates.arenaNumbers = oldNPA
				rawset(C_NamePlate, "GetNamePlateForUnit", oldGet)
				_G.IsInInstance = oldInst
				_G.UnitIsUnit = oldUIU
				_G.UnitIsFriend = oldFriend
			end
		end

		-- 6) Bag Gold & Currency Info bar + Bag Gold / Currency font size controls
		do
			local SK = ns.Skins
			check("Bag gold/currency info defaults exist with font sizes",
				ns.defaults.skins.bagInfo == true and ns.defaults.skins.bagGoldSize == 13 and ns.defaults.skins.bagCurrencySize == 12)
			local fmtFull = SK.FormatGold(2657619691)
			check("SK.FormatGold shows gold, silver, and copper with coin icons even above 1,000g",
				fmtFull:find("265,761", 1, true) ~= nil and fmtFull:find("UI-GoldIcon", 1, true) ~= nil
				and fmtFull:find("96", 1, true) ~= nil and fmtFull:find("UI-SilverIcon", 1, true) ~= nil
				and fmtFull:find("91", 1, true) ~= nil and fmtFull:find("UI-CopperIcon", 1, true) ~= nil
				and SK.FormatGold(0):find("0", 1, true) ~= nil)
			local fakeBag = MOCK.NewObj("Frame", "ContainerFrameCombinedBags", UIParent)
			fakeBag:SetWidth(380)
			fakeBag:Show()
			fakeBag.MoneyFrame = MOCK.NewObj("Frame", nil, fakeBag)
			fakeBag.MoneyFrame:Show()
			fakeBag.MoneyFrame.GoldButton = MOCK.NewObj("Button", nil, fakeBag.MoneyFrame)
			fakeBag.MoneyFrame.GoldButton.Text = fakeBag.MoneyFrame.GoldButton:CreateFontString(nil, "OVERLAY")
			fakeBag.TokenFrame = MOCK.NewObj("Frame", nil, fakeBag)
			fakeBag.TokenFrame:Show()
			local oldBag = rawget(_G, "ContainerFrameCombinedBags")
			local oldMoney = _G.GetMoney
			local oldBank = rawget(_G, "C_Bank")
			local oldCurr = rawget(_G, "C_CurrencyInfo")
			rawset(_G, "ContainerFrameCombinedBags", fakeBag)
			_G.GetMoney = function() return 543219691 end
			rawset(_G, "C_Bank", { FetchDepositedMoney = function() return 2500000000 end })
			local tracked = {
				{ name = "Honor", quantity = 9562, iconFileID = 101 },
				{ name = "Conquest", quantity = 7259, iconFileID = 102 },
				{ name = "Valorstones", quantity = 1450, iconFileID = 103 },
				{ name = "Spark", quantity = 75, iconFileID = 104 },
				{ name = "Crest", quantity = 42, iconFileID = 105 },
			}
			rawset(_G, "C_CurrencyInfo", {
				GetBackpackCurrencyInfo = function(idx) return tracked[idx] end,
			})
			local oldGoldSz, oldCurrSz, oldBagInfo = ns.db.skins.bagGoldSize, ns.db.skins.bagCurrencySize, ns.db.skins.bagInfo
			ns.db.skins.bagInfo = true
			ns.db.skins.bagGoldSize, ns.db.skins.bagCurrencySize = 15, 13
			SK.RefreshBagInfo()
			local bar = SK.BagInfoBarFor(fakeBag)
			check("Bag info bar shows gold/silver/copper, Warband gold, all 5 tracked currencies right-to-left inside frame bounds, and hides default Money/Token frames",
				bar and bar:IsShown()
				and bar.gold:GetText():find("54,321", 1, true) ~= nil
				and bar.gold:GetText():find("96", 1, true) ~= nil
				and bar.gold:GetText():find("91", 1, true) ~= nil
				and bar.wbGold:GetText():find("WB", 1, true) ~= nil
				and bar.currSlots and #bar.currSlots == 5
				and bar.currSlots[1].text:GetText() == "9,562" and bar.currSlots[1].xOff == -8
				and bar.currSlots[5].text:GetText() == "42" and bar.currSlots[5].xOff < bar.currSlots[1].xOff
				and fakeBag.MoneyFrame:GetAlpha() == 0 and fakeBag.TokenFrame:GetAlpha() == 0)
			local _, gSz = bar.gold:GetFont()
			local _, cSz = bar.currSlots[1].text:GetFont()
			local _, natSz = fakeBag.MoneyFrame.GoldButton.Text:GetFont()
			check("Bag gold & currency font sizes apply to both info bar and native bag MoneyFrame",
				gSz == 15 and cSz == 13 and natSz == 15)
			ns.db.skins.bagInfo = false
			SK.RefreshBagInfo()
			check("Disabling bag info bar hides Stinkie bar and restores default MoneyFrame/TokenFrame",
				not bar:IsShown() and fakeBag.MoneyFrame:GetAlpha() == 1 and fakeBag.TokenFrame:GetAlpha() == 1)
			ns.db.skins.bagInfo = oldBagInfo
			ns.db.skins.bagGoldSize, ns.db.skins.bagCurrencySize = oldGoldSz, oldCurrSz

			-- Individual bag title centers across header excluding X area (6px left, -26px right; no portrait gap)
			local indivBag = MOCK.NewObj("Frame", "ContainerFrame2", UIParent)
			indivBag.TitleContainer = MOCK.NewObj("Frame", nil, indivBag)
			indivBag.TitleContainer.TitleText = indivBag.TitleContainer:CreateFontString(nil, "OVERLAY")
			local tcL, tcR
			local origTCSP = indivBag.TitleContainer.SetPoint
			indivBag.TitleContainer.SetPoint = function(self, pt, rel, rpt, x, y)
				if pt == "TOPLEFT" then tcL = x elseif pt == "TOPRIGHT" then tcR = x end
				return origTCSP(self, pt, rel, rpt, x, y)
			end
			SK.CenterBagTitle(indivBag)
			check("Individual bag title centers without left portrait gap (6px left, -26px right for X)",
				tcL == 6 and tcR == -26)

			rawset(_G, "ContainerFrameCombinedBags", oldBag)
			_G.GetMoney = oldMoney
			rawset(_G, "C_Bank", oldBank)
			rawset(_G, "C_CurrencyInfo", oldCurr)
		end

		-- 7) Per-difficulty Raid & Delve auto-logging
		do
			local CL = ns.CombatLog
			local d = ns.defaults.combatLog
			check("CombatLog defaults: LFR & Delves off, Normal/Heroic/Mythic raid on",
				d.raidLFR == false and d.raidNormal == true and d.raidHeroic == true and d.raidMythic == true and d.delves == false)
			local raidOn = { raid = true, raidLFR = d.raidLFR, raidNormal = d.raidNormal, raidHeroic = d.raidHeroic, raidMythic = d.raidMythic }
			check("RaidDifficultyWanted respects per-difficulty checkboxes",
				CL.RaidDifficultyWanted(raidOn, 17) == false
				and CL.RaidDifficultyWanted(raidOn, 14) == true
				and CL.RaidDifficultyWanted(raidOn, 15) == true
				and CL.RaidDifficultyWanted(raidOn, 16) == true)
			local oldInst = _G.GetInstanceInfo
			local oldIsIn = _G.IsInInstance
			local oldDelvesUI = rawget(_G, "C_DelvesUI")
			_G.IsInInstance = function() return true, "scenario" end
			_G.GetInstanceInfo = function() return "Fungal Folly", "scenario", 208, "Delves", 5, 0, false, 2664 end
			rawset(_G, "C_DelvesUI", { HasActiveDelve = function() return true end })
			check("CombatLog.MatchType detects Delves scenario", CL.MatchType() == "delves")
			_G.GetInstanceInfo = oldInst
			_G.IsInInstance = oldIsIn
			rawset(_G, "C_DelvesUI", oldDelvesUI)
		end

		-- 8) Post-run personal spell recaps, M+ affix filter & 8-dungeon matrix, Delves & ? / ?? boss tracker
		do
			local R = ns.MatchRecorder
			local H = StinkieUI_History
			local D = H and H.Data
			local oldDM = rawget(_G, "C_DamageMeter")
			local oldSpell = rawget(_G, "C_Spell")
			local oldGUID = _G.UnitGUID
			local oldDMT, oldDMST = Enum.DamageMeterType, Enum.DamageMeterSessionType
			Enum.DamageMeterType = { DamageDone = 0, HealingDone = 1, Interrupts = 2, Dispels = 3, DamageTaken = 4, Deaths = 5 }
			Enum.DamageMeterSessionType = { Overall = 0, Current = 1 }
			_G.UnitGUID = function(u) return u == "player" and "Player-1234-ABCDEF" or nil end
			rawset(_G, "C_Spell", {
				GetSpellName = function(id)
					local names = { [105174] = "Hand of Gul'dan", [264178] = "Demonbolt", [108416] = "Dark Pact" }
					return names[id]
				end,
				GetSpellTexture = function() return 136197 end,
			})
			rawset(_G, "C_DamageMeter", {
				GetCombatSessionSourceFromType = function(_, metric, guid)
					if guid ~= "Player-1234-ABCDEF" then return nil end
					if metric == Enum.DamageMeterType.DamageDone then
						return { combatSpells = {
							{ spellID = 105174, totalAmount = 6000000 },
							{ spellID = 264178, totalAmount = 4000000 },
						} }
					elseif metric == Enum.DamageMeterType.HealingDone then
						return { combatSpells = { { spellID = 108416, totalAmount = 1500000 } } }
					end
				end,
			})
			local rec = R.CapturePersonalRecap(nil, Enum.DamageMeterSessionType.Overall)
			check("CapturePersonalRecap extracts top Damage and Healing abilities with percentages",
				rec and rec.d and #rec.d == 2 and rec.d[1].n == "Hand of Gul'dan" and rec.d[1].p == 60.0
				and rec.h and #rec.h == 1 and rec.h[1].n == "Dark Pact" and rec.h[1].p == 100.0)
			rawset(_G, "C_DamageMeter", oldDM)
			rawset(_G, "C_Spell", oldSpell)
			_G.UnitGUID = oldGUID
			Enum.DamageMeterType, Enum.DamageMeterSessionType = oldDMT, oldDMST

			-- Save into archive + test M+ Affix filter, 8-Dungeon Matrix, Recap display, and Delves ? / ?? progression
			local savedArch = D.Archive()
			D.SetArchive({})
			local oldCM = rawget(_G, "C_ChallengeMode")
			rawset(_G, "C_ChallengeMode", {
				GetAffixInfo = function(id)
					local m = { [9] = "Tyrannical", [10] = "Fortified", [148] = "Xal'atath's Bargain: Ascendant" }
					return m[id]
				end,
			})
			local m1 = { t = 1791000100, char = "Stinkie-Realm", bracket = "mplus", map = "Murder Row", dur = 1700, par = 1920,
				result = "W", keyLevel = 18, upgrade = 2, rating = 3500, ratingAfter = 3520, season = 17, pveDeaths = 2,
				affixes = "9+148", spec = 266, me = 1, team = 0, players = { { name = "Stinkie-Realm", class = 9, spec = 266, team = 0, dmg = 90000000, heal = 12000000 } } }
			local m2 = { t = 1791000200, char = "Stinkie-Realm", bracket = "mplus", map = "Altar of Fangs", dur = 1900, par = 1800,
				result = "L", keyLevel = 18, upgrade = 0, rating = 3520, ratingAfter = 3520, season = 17, pveDeaths = 9,
				affixes = "10+148", spec = 266, me = 1, team = 0, players = { { name = "Stinkie-Realm", class = 9, spec = 266, team = 0, dmg = 70000000, heal = 10000000 } } }
			local d1 = { t = 1791001000, char = "Stinkie-Realm", bracket = "delve", map = "Fungal Folly", boss = "Spinshroom", dur = 640,
				result = "W", keyLevel = 11, season = 2, pveDeaths = 0, spec = 266, me = 1, team = 0,
				players = { { name = "Stinkie-Realm", class = 9, spec = 266, team = 0, dmg = 25000000, heal = 4000000 } } }
			local d2 = { t = 1791002000, char = "Stinkie-Realm", bracket = "delve-qq", map = "Zekvir's Lair", boss = "Zekvir", dur = 140,
				result = "L", keyLevel = 2, season = 2, pveDeaths = 1, spec = 266, me = 1, team = 0,
				players = { { name = "Stinkie-Realm", class = 9, spec = 266, team = 0, dmg = 18000000, heal = 3000000 } } }
			local d3 = { t = 1791002300, char = "Stinkie-Realm", bracket = "delve-qq", map = "Zekvir's Lair", boss = "Zekvir", dur = 265,
				result = "W", keyLevel = 2, season = 2, pveDeaths = 0, spec = 266, me = 1, team = 0,
				players = { { name = "Stinkie-Realm", class = 9, spec = 266, team = 0, dmg = 42000000, heal = 6500000 } } }
			D.AddMatch(m1); D.AddMatch(m2); D.AddMatch(d1); D.AddMatch(d2); D.AddMatch(d3)
			D.SetRecap(D.MatchKey(m1), rec)
			D.SetRecap(D.MatchKey(d3), rec)
			local sums = D.BuildSummaries()

			-- Affix filtering & grouping
			local mplusOnly = D.Filter(sums, { mode = "mplus" })
			local tyrOnly = D.Filter(sums, { mode = "mplus", affix = 9 })
			check("M+ affix filter narrows runs to matching affix ID", #mplusOnly == 2 and #tyrOnly == 1 and tyrOnly[1].map == "Murder Row")
			local affList = D.Affixes(mplusOnly)
			check("D.Affixes enumerates unique affixes with names", #affList == 3 and affList[1].id == 148 and affList[1].count == 2)

			-- 8-Dungeon Season Matrix
			local matrix = D.MPlusDungeonMatrix(mplusOnly, true)
			local mrRow, afRow, unrunLowest
			for _, r in ipairs(matrix) do
				if r.map == "Murder Row" then mrRow = r end
				if r.map == "Altar of Fangs" then afRow = r end
				if r.runs == 0 and r.isLowest then unrunLowest = true end
			end
			check("MPlusDungeonMatrix returns all 8 season dungeons with best timed, best depleted, and PUSH flag",
				#matrix == 8 and mrRow and mrRow.bestTimed and mrRow.bestTimed.level == 18 and mrRow.bestTimed.upgrade == 2
				and afRow and afRow.bestDepleted and afRow.bestDepleted.level == 18 and unrunLowest == true)

			-- Delves mode & ? / ?? Nemesis boss attempt tracking
			local delveOnly = D.Filter(sums, { mode = "delves" })
			check("Delves mode collects standard Delves and ? / ?? boss attempts", #delveOnly == 3)
			local bp = D.DelveBossProgress(delveOnly)
			check("DelveBossProgress tracks attempts, wipes, kills, and pullsToFirstKill for ?? boss",
				#bp == 1 and bp[1].boss == "Zekvir" and bp[1].bracket == "delve-qq"
				and bp[1].attempts == 2 and bp[1].wipes == 1 and bp[1].kills == 1
				and bp[1].pullsToFirstKill == 2 and bp[1].fastestKill == 265 and bp[1].longestWipe == 140)
			local attIdx, attTot = D.DelveAttemptInfo(delveOnly, delveOnly[1])
			check("DelveAttemptInfo resolves attempt #2 of 2 on kill pull", attIdx == 2 and attTot == 2)
			local dRecs = D.PersonalRecords(delveOnly, tostring, "delves")
			check("PersonalRecords generates Delves Hall of Fame cards (?? kill, highest tier, boss attempts)", #dRecs >= 4)

			-- Delve context detection (standard Delve, Labyrinth of Kindo'jan mega-delve, and ? / ?? Lair)
			local oldInst2 = _G.GetInstanceInfo
			local oldDelves2 = rawget(_G, "C_DelvesUI")
			_G.GetInstanceInfo = function() return "Zekvir's Lair", "scenario", 208, "Tier ??", 1, 0, false, 2682 end
			rawset(_G, "C_DelvesUI", { IsInLair = function() return true end, GetActiveDelveTier = function() return 2 end, GetCurrentDelvesSeasonNumber = function() return 2 end })
			local ctxQQ = R.DetectDelveContext()
			check("DetectDelveContext detects ?? Nemesis boss lair", ctxQQ and ctxQQ.isLair and ctxQQ.bracket == "delve-qq")

			-- Labyrinth of Kindo'jan detection & Kindo'jan boss pull tracking
			_G.GetInstanceInfo = function() return "Labyrinth of Kindo'jan", "scenario", 208, "Tier 11", 1, 0, false, 2901 end
			rawset(_G, "C_DelvesUI", { HasActiveDelve = function() return true end, GetActiveDelveTier = function() return 11 end, GetCurrentDelvesSeasonNumber = function() return 2 end })
			local ctxLab = R.DetectDelveContext()
			check("DetectDelveContext detects Labyrinth of Kindo'jan mega-delve",
				ctxLab and ctxLab.isLabyrinth and ctxLab.bracket == "delve" and ctxLab.tier == 11)
			local oldIsInLab = _G.IsInInstance
			_G.IsInInstance = function() return true, "scenario" end
			check("CombatLog.MatchType detects Labyrinth of Kindo'jan as delves", ns.CombatLog.MatchType() == "delves")
			_G.IsInInstance = oldIsInLab
			R.OnDelveEnter()
			R.OnEncounterStart(3199, "Kindo'jan", 208, 1)
			check("OnEncounterStart tracks Kindo'jan boss attempts as delve-qq on Tier 11",
				R.pve.delveBoss and R.pve.delveBoss.boss == "Kindo'jan" and R.pve.delveBoss.bracket == "delve-qq" and R.pve.delveBoss.isLabyrinth)
			R.pve.delve, R.pve.delveBoss = nil, nil
			_G.GetInstanceInfo = oldInst2
			rawset(_G, "C_DelvesUI", oldDelves2)

			-- GroupLootFrame right-aligned roll buttons (Pass / Greed / Need on right side)
			local glf = MOCK.NewObj("Frame", nil, UIParent)
			glf:Show()
			glf.IconFrame = MOCK.NewObj("Frame", nil, glf)
			glf.Name = glf:CreateFontString(nil, "OVERLAY")
			glf.PassButton = MOCK.NewObj("Button", nil, glf); glf.PassButton:Show()
			glf.GreedButton = MOCK.NewObj("Button", nil, glf); glf.GreedButton:Show()
			glf.NeedButton = MOCK.NewObj("Button", nil, glf); glf.NeedButton:Show()
			local passPt, passRel, needRel
			local oldPassSP, oldNeedSP = glf.PassButton.SetPoint, glf.NeedButton.SetPoint
			glf.PassButton.SetPoint = function(self, pt, rel, ...) passPt, passRel = pt, rel; return oldPassSP(self, pt, rel, ...) end
			glf.NeedButton.SetPoint = function(self, pt, rel, ...) needRel = rel; return oldNeedSP(self, pt, rel, ...) end
			ns.Skins.LayoutGroupLoot(glf)
			check("LayoutGroupLoot anchors Pass/Greed/Need roll buttons on right side of toast",
				passPt == "RIGHT" and passRel == glf and needRel == glf.GreedButton)

			-- Utility Bar where='never' also hides Blizzard's left-side CompactRaidFrameManager
			local oldMgr = rawget(_G, "CompactRaidFrameManager")
			local fakeMgr = MOCK.NewObj("Frame", "CompactRaidFrameManager", UIParent)
			fakeMgr.toggleButton = MOCK.NewObj("Button", nil, fakeMgr)
			fakeMgr.displayFrame = MOCK.NewObj("Frame", nil, fakeMgr)
			rawset(_G, "CompactRaidFrameManager", fakeMgr)
			local oldHideRM = ns.db.skins.hideRaidManager
			local oldUbWhere = ns.db.misc.utilityBar.where
			ns.db.skins.hideRaidManager = false
			ns.db.misc.utilityBar.where = "never"
			ns.UtilityBar.Refresh()
			check("Utility Bar where='never' hides Blizzard left-side Party/Raid control bar",
				fakeMgr:GetAlpha() == 0 and fakeMgr.toggleButton:GetAlpha() == 0)
			ns.db.misc.utilityBar.where = "pve"
			ns.UtilityBar.Refresh()
			check("Switching Utility Bar away from 'never' restores left-side Party/Raid control bar",
				fakeMgr:GetAlpha() == 1 and fakeMgr.toggleButton:GetAlpha() == 1)
			ns.db.skins.hideRaidManager = oldHideRM
			ns.db.misc.utilityBar.where = oldUbWhere
			rawset(_G, "CompactRaidFrameManager", oldMgr)

			-- Subdued/minor loot & mount toasts use sleek compact height (~54px) with re-anchored 40x40 icon & text
			local tallLoot = MOCK.NewObj("Frame", nil, UIParent)
			tallLoot:SetSize(280, 88)
			tallLoot.lootItem = MOCK.NewObj("Frame", nil, tallLoot)
			tallLoot.lootItem:SetSize(52, 52)
			tallLoot.lootItem.Icon = tallLoot.lootItem:CreateTexture(nil, "ARTWORK")
			tallLoot.Label = tallLoot:CreateFontString(nil, "OVERLAY")
			tallLoot.ItemName = tallLoot:CreateFontString(nil, "OVERLAY")
			local liPt, nameTopRel
			local origLISP, origNameSP = tallLoot.lootItem.SetPoint, tallLoot.ItemName.SetPoint
			tallLoot.lootItem.SetPoint = function(self, pt, rel, ...) liPt = pt; return origLISP(self, pt, rel, ...) end
			tallLoot.ItemName.SetPoint = function(self, pt, rel, ...) if pt == "TOPLEFT" then nameTopRel = rel end; return origNameSP(self, pt, rel, ...) end
			ns.Skins.SkinOtherToast(tallLoot, { 0.0, 0.44, 0.87 }, true)
			check("SkinOtherToast compacts tall loot/mount frames vertically and re-centers 40x40 icon & ItemName inside card",
				tallLoot:GetHeight() == 58 and ns.Skins.otherToastCards[tallLoot]:GetHeight() == 54
				and tallLoot.lootItem:GetWidth() == 40 and tallLoot.lootItem:GetHeight() == 40
				and liPt == "LEFT" and nameTopRel == tallLoot.Label)

			-- Masked icon textures (e.g. NewRecipeLearnedAlertFrame.Icon) must not error on ZoomIcon/SetTexCoord
			local recipeToast = MOCK.NewObj("Frame", nil, UIParent)
			recipeToast:SetSize(280, 68)
			recipeToast.Icon = recipeToast:CreateTexture(nil, "ARTWORK")
			recipeToast.Icon.GetNumMaskTextures = function() return 1 end
			recipeToast.Icon.SetTexCoord = function() error("Texture:SetTexCoord(): Cannot set tex coords when texture has mask.") end
			recipeToast.Title = recipeToast:CreateFontString(nil, "OVERLAY")
			recipeToast.Name = recipeToast:CreateFontString(nil, "OVERLAY")
			ns.Skins.SkinOtherToast(recipeToast, { 0.64, 0.21, 0.93 }, true)
			check("NewRecipeLearned toast with masked icon renders card cleanly without SetTexCoord error",
				ns.Skins.otherToastCards[recipeToast] ~= nil and ns.Skins.otherToastCards[recipeToast]:IsShown())
			local lp = ns.Skins.PreviewToast("loot")
			check("Loot preview toast uses compact 54px height at default 1.0 scale",
				lp and lp:GetHeight() == 54 and ns.defaults.skins.minorToastScale == 1.00)
			if lp then lp:Hide() end

			-- BGWidgets CenterWidget re-centers off-center "[X] 0/6 Players Ready" widget including its icon
			local readyW = MOCK.NewObj("Frame", nil, UIParent)
			readyW:SetPoint("TOP", UIParent, "TOP", 0, -20)
			readyW.GetNumPoints = function() return 1 end
			readyW.GetPoint = function() return "TOP", UIParent, "TOP", 0, -20 end
			local readyIcon = readyW:CreateTexture(nil, "ARTWORK")
			readyIcon.IsVisible = function() return true end
			readyIcon.GetAlpha = function() return 1 end
			readyIcon.GetLeft = function() return 950 end
			readyIcon.GetRight = function() return 974 end
			readyIcon.GetEffectiveScale = function() return 1 end
			local readyTxt = readyW:CreateFontString(nil, "OVERLAY")
			readyTxt:SetText("0/6 Players Ready")
			readyTxt.IsVisible = function() return true end
			readyTxt.GetLeft = function() return 978 end
			readyTxt.GetRight = function() return 1090 end
			readyTxt.GetStringWidth = function() return 112 end
			readyTxt.GetEffectiveScale = function() return 1 end
			readyW.GetRegions = function() return readyIcon, readyTxt end
			local nudgedX
			local oldRWSP = readyW.SetPoint
			readyW.SetPoint = function(self, pt, rel, rpt, x, y) nudgedX = x; return oldRWSP(self, pt, rel, rpt, x, y) end
			ns.BGWidgets.CenterWidget(readyW, 960) -- visual span 950..1090 has center 1020 -> should nudge -60px
			check("BGWidgets.CenterWidget nudges off-center ready-check widget (icon + text) back to centerline",
				nudgedX ~= nil and math.abs(nudgedX - (-60)) < 1e-6)

			-- UI rendering for Delves mode, M+ Matrix, Affix dropdown, and Detail Recap panel
			H.Toggle("matches", "delves")
			local win = _G.StinkieUI_MatchHistory
			if win and win.clearFilters then
				win.clearFilters:GetScript("OnClick")(win.clearFilters)
			end
			check("History window Delves mode shows Delves / Delve Stats tabs and boss rows",
				win and win:IsShown() and win.tabMatches.text:GetText() == "Delves"
				and win.tabStats.text:GetText() == "Delve Stats" and win.matches.rows[1]:IsShown())
			win.matches.rows[1]:GetScript("OnClick")(win.matches.rows[1])
			check("Detail view shows Attempt # and post-run personal spell recap panel",
				win.detail:IsShown() and win.detail.line1:GetText():find("Attempt #2 of 2", 1, true) ~= nil
				and win.detail.recapPanel and win.detail.recapPanel:IsShown()
				and win.detail.recapPanel.dmgRows[1]:IsShown()
				and win.detail.recapPanel.dmgRows[1].name:GetText():find("Hand of Gul'dan", 1, true) ~= nil)
			win.tabCharts:GetScript("OnClick")(win.tabCharts)
			win.charts.dist.btnMaps:GetScript("OnClick")(win.charts.dist.btnMaps)
			check("Delves Charts Nemesis Bosses panel renders ?? boss progression row",
				win.charts.dist.maps:IsShown() and win.charts.dist.maps.rows[1]:IsShown()
				and win.charts.dist.maps.rows[1].meta:GetText() == "Pull #2")
			H.SetMode("mplus")
			check("M+ mode shows Affix dropdown alongside Hide abandoned",
				win.affixDropdown and win.affixDropdown:IsShown())
			win:Hide()
			rawset(_G, "C_ChallengeMode", oldCM)
			D.SetArchive(savedArch)
		end
	end)();

	-- Comprehensive regression tests for 3-way audit fixes
	(function()
		-- 1. BGEnemies: Horde mercenary playing Alliance (myTeam == 1) uses Alliance flag style (not Horde)
		if ns.BGEnemies and ns.BGEnemies.sides and ns.BGEnemies.sides.enemies then
			local en = ns.BGEnemies.sides.enemies
			local origTeam, origRows, origUFG, origUE, origUClass = en.team, en.rows, _G.UnitFactionGroup, _G.UnitExists, _G.UnitClassification
			local fakeRow = {
				unit = "arena1",
				Carrier = MOCK.NewObj("Texture", nil, UIParent),
				preview = false,
			}
			fakeRow.Carrier.SetAtlas = function(self, a) self._atlas = a end
			local origFind = en.FindRowLoose
			en.team = 0 -- enemy team is Horde (0), so myTeam = 1 (Alliance) even if player is Horde race
			en.rows = { fakeRow }
			en.FindRowLoose = function() return fakeRow end
			_G.UnitFactionGroup = function() return "Horde" end
			_G.UnitExists = function(u) return u == "arena1" end
			_G.UnitClassification = function() return "normal" end
			en:UpdateCarriers()
			local allyStyle = ns.CARRIER_STYLE and ns.CARRIER_STYLE.FlagCarrierAlliance
			check("BGEnemies UpdateCarriers uses Alliance flag when Horde mercenary plays Alliance (myTeam == 1)",
				allyStyle and fakeRow.Carrier._atlas == allyStyle.atlas)
			en.team, en.rows, en.FindRowLoose = origTeam, origRows, origFind
			_G.UnitFactionGroup, _G.UnitExists, _G.UnitClassification = origUFG, origUE, origUClass
		end

		-- 2. BGWidgets: CenterWidget guards secret anchors and prevents double-shift on chained vertical widgets
		local BW = ns.BGWidgets
		local secretW = MOCK.NewObj("Frame", nil, UIParent)
		secretW.GetNumPoints = function() return 1 end
		secretW.GetPoint = function() return "TOP", UIParent, "TOP", { __secret = true }, -20 end
		check("BGWidgets.CenterWidget safely ignores secret anchor coordinates", BW.CenterWidget(secretW, 960) == 0)

		local pW = MOCK.NewObj("Frame", nil, UIParent)
		pW.GetNumPoints = function() return 1 end
		pW.GetPoint = function() return "TOP", UIParent, "TOP", 0, -10 end
		local pTxt = pW:CreateFontString(nil, "OVERLAY")
		pTxt:SetText("0/6 Players Ready")
		pTxt.IsVisible = function() return true end
		pTxt.GetLeft = function() return 980 end
		pTxt.GetRight = function() return 1020 end -- center 1000 vs 960 -> shift -40
		pTxt.GetStringWidth = function() return 40 end
		pTxt.GetEffectiveScale = function() return 1 end
		pW.GetRegions = function() return pTxt end
		local cW = MOCK.NewObj("Frame", nil, UIParent)
		cW.GetNumPoints = function() return 1 end
		cW.GetPoint = function() return "TOP", pW, "BOTTOM", 0, -4 end
		local cTxt = cW:CreateFontString(nil, "OVERLAY")
		cTxt:SetText("Round: 1/6")
		cTxt.IsVisible = function() return true end
		cTxt.GetLeft = function() return 980 end
		cTxt.GetRight = function() return 1020 end -- also visually at 1000 before parent shifts -40
		cTxt.GetStringWidth = function() return 40 end
		cTxt.GetEffectiveScale = function() return 1 end
		cW.GetRegions = function() return cTxt end
		local pShiftX, cShiftX
		local origPSP, origCSP = pW.SetPoint, cW.SetPoint
		pW.SetPoint = function(self, pt, rel, rpt, x, y) pShiftX = x; return origPSP(self, pt, rel, rpt, x, y) end
		cW.SetPoint = function(self, pt, rel, rpt, x, y) cShiftX = x; return origCSP(self, pt, rel, rpt, x, y) end
		local shifts = {}
		local dxP = BW.CenterWidget(pW, 960, shifts)
		if dxP ~= 0 then shifts[pW] = dxP end
		local dxC = BW.CenterWidget(cW, 960, shifts)
		check("BGWidgets.CenterWidget subtracts parentShift so chained vertical widgets do not double-shift",
			dxP ~= 0 and math.abs(pShiftX - (-40)) < 1e-6 and math.abs(dxC - (-40)) < 1e-6 and cShiftX == nil)

		-- 3. BGTimers: ShowPreview does not wipe active live timers
		local BT = ns.BGTimers
		if BT and BT.ShowPreview and BT.active then
			table.insert(BT.active, { key = "live_farm", kind = "node", label = "Farm", endTime = GetTime() + 45, total = 60, team = "Alliance" })
			local beforeCnt = #BT.active
			BT:ShowPreview()
			local afterCnt = #BT.active
			check("BGTimers ShowPreview does not wipe live active timers",
				beforeCnt >= 1 and afterCnt == beforeCnt and BT.active[1] and BT.active[1].key == "live_farm")
			wipe(BT.active)
			BT.previewing = nil
			BT.holder:Hide()
		end

		-- 4. Skins: pooled minor toast reuse preserves 54px height (does not shrink to 48px) & GroupLootFrame Name y == 0
		local SK = ns.Skins
		local pooledToast = MOCK.NewObj("Frame", nil, UIParent)
		pooledToast:SetSize(280, 88)
		SK.SkinOtherToast(pooledToast, { 0.0, 0.44, 0.87 }, true)
		local h1, ch1 = pooledToast:GetHeight(), SK.otherToastCards[pooledToast]:GetHeight()
		SK.SkinOtherToast(pooledToast, { 0.64, 0.21, 0.93 }, true) -- reuse pooled frame
		local h2, ch2 = pooledToast:GetHeight(), SK.otherToastCards[pooledToast]:GetHeight()
		check("Pooled minor toast reuse preserves 58px frame / 54px card height (no shrink on reuse)",
			h1 == 58 and ch1 == 54 and h2 == 58 and ch2 == 54)

		local glf2 = MOCK.NewObj("Frame", nil, UIParent)
		glf2:Show()
		glf2.IconFrame = MOCK.NewObj("Frame", nil, glf2)
		glf2.Name = glf2:CreateFontString(nil, "OVERLAY")
		glf2.PassButton = MOCK.NewObj("Button", nil, glf2); glf2.PassButton:Show()
		local nameLeftY
		local origNSP = glf2.Name.SetPoint
		glf2.Name.SetPoint = function(self, pt, rel, rpt, x, y)
			if pt == "LEFT" then nameLeftY = y end
			return origNSP(self, pt, rel, rpt, x, y)
		end
		SK.LayoutGroupLoot(glf2)
		check("LayoutGroupLoot aligns Name LEFT centered with IconFrame (y == 0, no double offset)", nameLeftY == 0)

		-- 5. CombatLog: RaidDifficultyWanted rejects 0 / nil / secret difficultyID
		local CL = ns.CombatLog
		local clCfg = { raid = true, raidLFR = true, raidNormal = true, raidHeroic = true, raidMythic = true }
		check("CombatLog.RaidDifficultyWanted returns false for transient 0, nil, or secret difficultyID",
			CL.RaidDifficultyWanted(clCfg, 0) == false
			and CL.RaidDifficultyWanted(clCfg, nil) == false
			and CL.RaidDifficultyWanted(clCfg, { __secret = true }) == false
			and CL.RaidDifficultyWanted(clCfg, 16) == true)

		-- 6. MatchRecorder: Delve detection rejects non-scenario dungeons (Shadow Labyrinth) and '?' in scenario name;
		--    and ENCOUNTER_END in a Raid is never hijacked by an active LFG lair
		local R = ns.MatchRecorder
		local oldGII = _G.GetInstanceInfo
		local oldDUI = rawget(_G, "C_DelvesUI")
		local oldCSI = rawget(_G, "C_ScenarioInfo")
		_G.GetInstanceInfo = function() return "Shadow Labyrinth", "party", 2, "Heroic", 5, 0, false, 555 end
		rawset(_G, "C_DelvesUI", { HasActiveLFGLair = function() return true end })
		check("DetectDelveContext rejects non-scenario dungeons (e.g. Shadow Labyrinth)", R.DetectDelveContext() == nil)

		_G.GetInstanceInfo = function() return "Earthcrawl Mines", "scenario", 208, "Tier 8", 1, 0, false, 2680 end
		rawset(_G, "C_DelvesUI", { HasActiveDelve = function() return true end, GetActiveDelveTier = function() return 8 end })
		rawset(_G, "C_ScenarioInfo", { GetScenarioInfo = function() return { name = "Who Are You?" } end })
		local ctxQ = R.DetectDelveContext()
		check("DetectDelveContext ignores '?' in scenario story name (only checks diffName)",
			ctxQ ~= nil and not ctxQ.isLair and ctxQ.bracket == "delve")

		-- RecordDelve allows Labyrinth of Kindo'jan completion even if isLair were flagged
		local oldDelveCfg, oldEnCfg = ns.db.matchHistory.delves, ns.db.matchHistory.enabled
		ns.db.matchHistory.enabled, ns.db.matchHistory.delves = true, true
		local origSave = R.Save
		local savedLab
		R.Save = function(m) savedLab = m end
		_G.GetInstanceInfo = function() return "Labyrinth of Kindo'jan", "scenario", 208, "Tier 11", 1, 0, false, 2901 end
		R.RecordDelve({ map = "Labyrinth of Kindo'jan", mapID = 2901, tier = 11, isLair = true, isLabyrinth = true, startT = GetTime() - 600, season = 2 })
		check("RecordDelve still saves full Labyrinth of Kindo'jan completion even when isLair is true",
			savedLab ~= nil and savedLab.bracket == "delve" and savedLab.map == "Labyrinth of Kindo'jan")
		R.Save = origSave
		ns.db.matchHistory.enabled, ns.db.matchHistory.delves = oldEnCfg, oldDelveCfg
		_G.GetInstanceInfo = oldGII
		rawset(_G, "C_DelvesUI", oldDUI)
		rawset(_G, "C_ScenarioInfo", oldCSI)

		-- 7. Data.lua: D.Delete removes orphaned recaps/meta; MPlusDungeonMatrix marks isLowest when includeRotation == false
		local D = StinkieUI_History and StinkieUI_History.Data
		if D then
			local savedA = D.Archive()
			D.SetArchive({ version = 1, dict = {}, records = {}, meta = {}, recaps = {} })
			local m1 = { t = 2000000001, char = "Stinkie-Realm", bracket = "mplus", map = "Murder Row", dur = 1600, result = "W", keyLevel = 18, upgrade = 1, par = 2040, season = 17, me = 1, players = { { name = "Stinkie-Realm", class = 9, spec = 266, team = 0, dmg = 100 } } }
			local key1 = D.MatchKey(m1)
			D.Add(R.Codec.Encode(m1), nil, nil, key1, { d = { { 105174, 100 } }, h = {} })
			D.ToggleStar(m1)
			check("Before D.Delete, recap and meta exist for match", D.GetRecap(m1) ~= nil and D.IsStarred(m1) == true)
			D.Delete(1)
			check("D.Delete cleans up orphaned recaps and meta entries", D.GetRecap(m1) == nil and D.IsStarred(m1) == false)

			local explicitRows = D.MPlusDungeonMatrix({
				{ mode = "mplus", bracket = "mplus", map = "Murder Row", result = "W", keyLevel = 19, upgrade = 1, dur = 1700, par = 2040 },
				{ mode = "mplus", bracket = "mplus", map = "Altar of Fangs", result = "W", keyLevel = 17, upgrade = 1, dur = 1600, par = 1800 },
			}, false)
			local afPush = false
			for _, r in ipairs(explicitRows) do if r.map == "Altar of Fangs" and r.isLowest then afPush = true end end
			check("MPlusDungeonMatrix still marks PUSH (isLowest) when includeRotation == false", afPush)
			D.SetArchive(savedA)
		end

		-- 8. Misc: TP.Show restores alpha after combat hide; REM.HasPvPTrinket does not false-alarm on uncached item;
		--    REM.MissingPvPTrinket checks Solo Shuffle round 2+
		local TP = ns.DungeonTeleporter
		if TP and TP.Show and TP.Hide then
			local origICL = _G.InCombatLockdown
			_G.InCombatLockdown = function() return false end
			TP.Show(1286807, "Den of Nalorakk")
			_G.InCombatLockdown = function() return true end
			TP.Hide() -- in combat: sets alpha to 0
			local alphaAfterCombatHide = TP.frame and TP.frame:GetAlpha()
			_G.InCombatLockdown = function() return false end
			TP.Show(1286807, "Den of Nalorakk")
			check("DungeonTeleporter TP.Show restores alpha=1 after combat TP.Hide",
				alphaAfterCombatHide == 0 and TP.frame and TP.frame:GetAlpha() == 1)
			TP.Hide()
			_G.InCombatLockdown = origICL
		end

		local REM = ns.Reminders
		if REM then
			local origGIID, origGII_item, origGIS, origReq = _G.GetInventoryItemID, C_Item.GetItemInfo, C_Item.GetItemSpell, C_Item.RequestLoadItemDataByID
			local requestedID
			_G.GetInventoryItemID = function(_, slot) return slot == 13 and 999888 or nil end
			C_Item.GetItemInfo = function() return nil end -- uncached item
			C_Item.GetItemSpell = function() return nil, nil end
			C_Item.RequestLoadItemDataByID = function(id) requestedID = id end
			check("REM.HasPvPTrinket requests load and avoids false alarm while trinket item data is uncached",
				REM.HasPvPTrinket() == true and requestedID == 999888)
			_G.GetInventoryItemID, C_Item.GetItemInfo, C_Item.GetItemSpell, C_Item.RequestLoadItemDataByID = origGIID, origGII_item, origGIS, origReq
		end

		-- 9. MatchRecorder: PvP recap backfill when C_DamageMeter was secret at PVP_MATCH_COMPLETE
		--    and becomes readable after zoning out (PLAYER_ENTERING_WORLD)
		if D then
			local savedA = D.Archive()
			D.SetArchive({ version = 1, dict = {}, records = {}, meta = {}, recaps = {} })
			local origDM, origICL = rawget(_G, "C_DamageMeter"), _G.InCombatLockdown
			local dmSecret = true
			rawset(_G, "C_DamageMeter", {
				GetAvailableCombatSessions = function() return { { sessionID = 77 } } end,
				GetCombatSessionSourceFromID = function()
					if dmSecret then return { combatSpells = { { spellID = { __secret = true }, totalAmount = { __secret = true } } } } end
					return { combatSpells = { { spellID = 105174, name = "Unstable Affliction", totalAmount = 22000000 } } }
				end,
				GetCombatSessionSourceFromType = function()
					if dmSecret then return nil end
					return { combatSpells = { { spellID = 105174, name = "Unstable Affliction", totalAmount = 22000000 } } }
				end,
			})
			_G.InCombatLockdown = function() return false end
			local blitzM = {
				t = 2000000099, char = "Stinkie-Realm", bracket = "blitz", map = "Silvershard Mines",
				dur = 688, result = "W", spec = 265, me = 1, team = 0, winner = 0,
				players = { { name = "Stinkie-Realm", class = 9, spec = 265, team = 0, dmg = 56600000, heal = 15700000 } },
			}
			R.state.matchDmBefore = {}
			R.Finish(blitzM) -- saves with nil recap while dmSecret == true -> queues pendingRecap
			check("Blitz match saved while DamageMeter is secret has no recap yet", D.GetRecap(blitzM) == nil)
			dmSecret = false -- after leaving BG to city, DamageMeter is readable again
			local okBackfill = R.TryBackfillRecap()
			local rec = D.GetRecap(blitzM)
			check("TryBackfillRecap populates Blitz spell recap once DamageMeter becomes readable out of PvP",
				okBackfill == true and rec and rec.d and rec.d[1] and rec.d[1].n == "Unstable Affliction")
			rawset(_G, "C_DamageMeter", origDM)
			_G.InCombatLockdown = origICL
			D.SetArchive(savedA)
		end

		-- 10. Fonts: CombatTextFont, CombatTextFontOutline, and pooled CombatText1..20 get Stinkie font
		--     immediately when Blizzard_CombatText loads (even if globalFont is off and combatTextFont is on)
		do
			local origCTF, origCTFO, origCT1 = rawget(_G, "CombatTextFont"), rawget(_G, "CombatTextFontOutline"), rawget(_G, "CombatText1")
			local fakeCTF = MOCK.NewObj("FontString", "CombatTextFont", UIParent)
			fakeCTF:SetFont("Fonts\\FRIZQT__.TTF", 25, "OUTLINE")
			local fakeCTFO = MOCK.NewObj("FontString", "CombatTextFontOutline", UIParent)
			fakeCTFO:SetFont("Fonts\\FRIZQT__.TTF", 25, "OUTLINE")
			local fakeCT1 = MOCK.NewObj("FontString", "CombatText1", UIParent)
			fakeCT1:SetFont("Fonts\\FRIZQT__.TTF", 25, "OUTLINE")
			rawset(_G, "CombatTextFont", fakeCTF)
			rawset(_G, "CombatTextFontOutline", fakeCTFO)
			rawset(_G, "CombatText1", fakeCT1)
			local origGF, origCTFont = ns.db.globalFont, ns.db.combatTextFont
			ns.db.globalFont, ns.db.combatTextFont = false, true
			MOCK.Fire("ADDON_LOADED", "Blizzard_CombatText")
			check("Blizzard_CombatText load applies Stinkie font to CombatTextFont, CombatTextFontOutline, and CombatText1",
				fakeCTF:GetFont() == ns.GetFontPath() and fakeCTFO:GetFont() == ns.GetFontPath() and fakeCT1:GetFont() == ns.GetFontPath())
			ns.db.globalFont, ns.db.combatTextFont = origGF, origCTFont
			rawset(_G, "CombatTextFont", origCTF)
			rawset(_G, "CombatTextFontOutline", origCTFO)
			rawset(_G, "CombatText1", origCT1)
		end
	end)();

	flushErrors("Audit fixes, DK runes, and new PvE features")
end

-- Focused Blitz & Flag Cap audit regression tests
(function()
	-- 1. FlagCap: secret UnitName doesn't abort ScanCarriers or FillBanner; BGEnemies fallback reads row.entry;
	--    dead arena units skipped; noCarrierSince resets on movement; scoreUp 1 tick before GONE -> CAPPED!;
	--    (0,0) ignored; ParseFlagScoreNum rejects timers; two-pass texture matching; disabling mid-match clears state.
	do
		local FC = ns.FlagCap
		local L = FC.Logic
		-- ParseFlagScoreNum rejects timers like "9:45" but accepts "2" and "2/3"
		check("FlagCap.ParseFlagScoreNum accepts plain and fraction scores, rejects timers",
			FC.ParseFlagScoreNum("2") == 2 and FC.ParseFlagScoreNum("1/3") == 1
			and FC.ParseFlagScoreNum("9:45") == nil and FC.ParseFlagScoreNum("Time: 4:10") == nil)

		-- Moving carrier with unknown carrier unit resets noCarrierSince so drop countdown starts fresh
		local fl = L.NewFlag("Alliance")
		L.Step(fl, 0, nil)
		L.Step(fl, 10, 0.50, 0.20, 1000, 600, false) -- pickup at t=10
		for t = 11, 25 do
			L.Step(fl, t, 0.50, 0.20 + (t - 10) * 0.02, 1000, 600, false) -- moving for 15s
		end
		L.Step(fl, 25.2, 0.50, 0.50, 1000, 600, false) -- stops at t=25.2
		L.Step(fl, 26.5, 0.50, 0.50, 1000, 600, false) -- 1.5s stationary -> DROPPED
		check("FlagCap long carry followed by drop has fresh noCarrierSince (not pickup time)",
			not fl.carried and fl.noCarrierSince == 25 and (26.5 - fl.noCarrierSince) < 2)

		-- Secret UnitName + BGEnemies fallback + dead arena unit skipping + ResolveMyFaction reading bg.allies.team
		local origSec = ns.issecret
		local secretTag = "__SECRET_CARRIER__"
		local origUE, origUD, origUN, origUC, origUIF, origUPC, origGBAF = _G.UnitExists, _G.UnitIsDeadOrGhost,
			_G.UnitName, _G.UnitClass, _G.UnitIsFriend, _G.UnitPvpClassification, _G.GetBattlefieldArenaFaction
		local origBG = ns.BGEnemies
		local secretErr = false
		-- Simulate Midnight secret string via ns.issecret
		local fakeAllies = { team = 0, rowByUnit = {}, rows = {} }
		local fakeEnemies = {
			team = 1,
			rowByUnit = { arena1 = { entry = { classToken = "MONK", baseName = "EnemyMonk", fullName = "EnemyMonk-TestRealm" } } },
			rows = {},
		}
		ns.BGEnemies = { allies = fakeAllies, enemies = fakeEnemies, sides = { fakeEnemies, fakeAllies } }
		_G.GetBattlefieldArenaFaction = function() return nil end
		_G.UnitExists = function(u) return u == "arena1" or u == "arena2" end
		_G.UnitIsDeadOrGhost = function(u) return u == "arena2" end -- dead unit must be skipped
		_G.UnitIsFriend = function(_, u) return false end
		_G.UnitPvpClassification = function() return nil end
		_G.UnitName = function(u) if u == "arena1" then return secretTag end end
		_G.UnitClass = function() return nil, nil end
		ns.issecret = function(v) return v == secretTag or (origSec and origSec(v)) end
		-- Update FlagCap's cached local issecret? No, test via ScanCarriers with mock secret (issecretvalue)
		local origISV = rawget(_G, "issecretvalue")
		local okScan, errScan = pcall(FC.ScanCarriers)
		check("FlagCap ResolveMyFaction reads ns.BGEnemies.allies.team (not nonexistent bg.sides.allies)",
			okScan and FC.myFaction == "Horde")
		check("FlagCap ScanCarriers skips dead arena2 and falls back to BGEnemies.enemies.rowByUnit entry.classToken",
			FC.carriers.Horde and FC.carriers.Horde.class == "MONK" and not FC.carriers.Alliance)
		ns.issecret = origSec
		ns.BGEnemies = origBG
		_G.UnitExists, _G.UnitIsDeadOrGhost, _G.UnitName, _G.UnitClass, _G.UnitIsFriend, _G.UnitPvpClassification, _G.GetBattlefieldArenaFaction =
			origUE, origUD, origUN, origUC, origUIF, origUPC, origGBAF
		rawset(_G, "issecretvalue", origISV)

		-- Score-up arriving 1 tick BEFORE flag disappears still records CAPPED! (not RETURNED) + (0,0) ignored
		local origInst, origIsIn, origWM = _G.GetInstanceInfo, _G.IsInInstance, rawget(_G, "C_UIWidgetManager")
		_G.IsInInstance = function() return true, "pvp" end
		_G.GetInstanceInfo = function() return "Warsong Gulch", "pvp", 0, "", 10, 0, false, 2106 end
		MOCK.mapID = 1339
		local sA, sH = 0, 0
		rawset(_G, "C_UIWidgetManager", {
			GetTopCenterWidgetSetID = function() return 99 end,
			GetAllWidgetsBySetID = function() return { { widgetID = 1, widgetType = Enum.UIWidgetVisualizationType.DoubleStatusBar, orderIndex = 1 } } end,
			GetDoubleStatusBarWidgetVisualizationInfo = function() return { leftBarValue = sA, rightBarValue = sH, leftBarMax = 3, shownState = 1 } end,
		})
		MOCK.flags = { { tex = 137200 }, { tex = 137218 } }
		MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
		MOCK.Advance(1.2)
		-- (0, 0) flag position must be treated as absent
		MOCK.flags[1].x, MOCK.flags[1].y = 0, 0
		MOCK.Advance(0.3)
		check("FlagCap ignores (0, 0) flag coordinates", not FC.holder:IsShown())
		-- Pick up Alliance flag, carry to Horde cap, score increases on tick T while flag is still present,
		-- then flag vanishes on tick T+1 -> must record CAPPED! (not RETURNED)
		MOCK.flags[1].x, MOCK.flags[1].y = 0.530, 0.930
		MOCK.Advance(0.3)
		sH = 1 -- score ticks up BEFORE flag disappears
		MOCK.Advance(0.3)
		MOCK.flags[1].x, MOCK.flags[1].y = nil, nil -- flag disappears next tick
		MOCK.Advance(0.3)
		check("FlagCap records CAPPED! even when score ticks up 1 poll before flag disappears",
			FC.recent and FC.recent.Alliance and FC.recent.Alliance.status == "CAPPED")
		-- Disabling flagCap mid-match wipes stale state
		ns.db.flagCap.enabled = false
		FC:Refresh()
		check("FlagCap:Refresh clears stale recent/flagMap state when disabled mid-match",
			not FC.flagMap and not (FC.recent and FC.recent.Alliance))
		ns.db.flagCap.enabled = true
		FC:Refresh()
		_G.GetInstanceInfo, _G.IsInInstance = origInst, origIsIn
		rawset(_G, "C_UIWidgetManager", origWM)
	end

	-- 2. BGWidgets: SkinBar unskins when texture switches to blizzard or leaving BG; HideRaidNow sets raidHidden;
	--    bgCapture restores origPoint on unpin.
	do
		local W = ns.BGWidgets
		local origIsIn = _G.IsInInstance
		local origTop = rawget(_G, "UIWidgetTopCenterContainerFrame")
		local origTex = ns.db.bgWidgets.texture
		local fakeBar = CreateFrame("StatusBar", nil, UIParent)
		fakeBar.BG = fakeBar:CreateTexture(nil, "BACKGROUND")
		fakeBar.BG:SetAlpha(1)
		local fakeContainer = CreateFrame("Frame", "UIWidgetTopCenterContainerFrame", UIParent)
		fakeContainer.widgetFrames = { [1] = { LeftBar = fakeBar, RightBar = CreateFrame("StatusBar", nil, UIParent) } }
		rawset(_G, "UIWidgetTopCenterContainerFrame", fakeContainer)
		_G.IsInInstance = function() return true, "pvp" end
		ns.db.bgWidgets.texture = "flat"
		W:SkinScore()
		check("BGWidgets SkinBar hides Blizzard bar art in BG when flat texture is on", fakeBar.BG:GetAlpha() == 0)
		_G.IsInInstance = function() return false, "none" end
		W:SkinScore()
		check("BGWidgets SkinScore unskins pooled bar when leaving BG", fakeBar.BG:GetAlpha() == 1)
		ns.db.bgWidgets.texture = origTex
		rawset(_G, "UIWidgetTopCenterContainerFrame", origTop)
		_G.IsInInstance = origIsIn
	end

	-- 3. BlitzMap: empty atlasName "" falls back to textureIndex; Refresh updates frame scale
	do
		local BM = ns.BlitzMap
		local origPOI = rawget(_G, "C_AreaPoiInfo")
		rawset(_G, "C_AreaPoiInfo", {
			GetAreaPOIForMap = function() return { 42 } end,
			GetAreaPOIInfo = function()
				return { name = "Blacksmith", atlasName = "", textureIndex = 26, position = { x = 0.5, y = 0.5 } }
			end,
		})
		local objs = BM.ReadObjectives(1366)
		check("BlitzMap ReadObjectives ignores empty atlasName and preserves poiIndex",
			objs[1] and objs[1].atlas == nil and objs[1].poiIndex == 26)
		rawset(_G, "C_AreaPoiInfo", origPOI)
		local origScale = ns.db.scale
		ns.db.scale = 1.25
		BM:Refresh()
		check("BlitzMap:Refresh applies ns.db.scale to BM.frame", BM.frame and math.abs(BM.frame:GetScale() - 1.25) < 1e-6)
		ns.db.scale = origScale
		BM:Refresh()
	end

	-- 4. BGTimers: "The Battle for Gilneas" resolves 60s in regular BG and 30s in Blitz
	do
		local BT = ns.BGTimers
		local origInst = _G.GetInstanceInfo
		local origMT = ns.CombatLog and ns.CombatLog.MatchType
		_G.GetInstanceInfo = function() return "The Battle for Gilneas", "pvp", 0, "", 10, 0, false, 761 end
		check("BGTimers MapDuration matches 'The Battle for Gilneas' against 'Battle for Gilneas = 60'",
			BT.MapDuration() == 60)
		if ns.CombatLog then
			ns.CombatLog.MatchType = function() return "blitz" end
			check("BGTimers EffectiveDuration halves non-cycle base timer to 30s in Blitz",
				BT.EffectiveDuration(false) == 30)
			ns.CombatLog.MatchType = function() return "bg" end
			check("BGTimers EffectiveDuration keeps 60s in normal BG",
				BT.EffectiveDuration(false) == 60)
			ns.CombatLog.MatchType = origMT
		end
		_G.GetInstanceInfo = origInst
	end

	-- 5. BGEnemies: mouseover/target never overwrites active nameplate binding; single-faction scoreboard filter preserves other side
	do
		local BG = ns.BGEnemies
		local E = BG.enemies
		if E and E.rows and E.rows[1] then
			local origUE, origUIP, origUIE, origUN = _G.UnitExists, _G.UnitIsPlayer, _G.UnitIsEnemy, _G.UnitName
			local r1 = E.rows[1]
			local oldEntry, oldUnit = r1.entry, r1.unit
			local oldRBN = E.rowByName["TestEnemy-TestRealm"]
			r1.entry = { fullName = "TestEnemy-TestRealm", baseName = "TestEnemy", classToken = "MAGE", race = "Human" }
			E.rowByName["TestEnemy-TestRealm"] = r1
			_G.UnitExists = function(u) return u == "nameplate1" or u == "mouseover" or u == "target" end
			_G.UnitIsPlayer = function() return true end
			_G.UnitIsEnemy = function() return true end
			_G.UnitName = function() return "TestEnemy", "TestRealm" end
			E:Unbind(r1)
			E:TryBind("nameplate1")
			E:TryBind("mouseover")
			E:TryBind("target")
			check("BGEnemies does not downgrade nameplate1 binding to transient mouseover/target",
				r1.unit == "nameplate1" and E.rowByUnit["nameplate1"] == r1)
			E:Unbind(r1)
			r1.entry, r1.unit = oldEntry, oldUnit
			E.rowByName["TestEnemy-TestRealm"] = oldRBN
			_G.UnitExists, _G.UnitIsPlayer, _G.UnitIsEnemy, _G.UnitName = origUE, origUIP, origUIE, origUN
		end
		-- Single-faction scoreboard tab preserves enemy roster instead of wiping it
		if E then
			local origScores, origGetScore, origBAF = _G.GetNumBattlefieldScores, C_PvP.GetScoreInfo, _G.GetBattlefieldArenaFaction
			_G.GetBattlefieldArenaFaction = function() return 0 end -- Horde
			E.roster = { { fullName = "KeepEnemy-TestRealm", baseName = "KeepEnemy", classToken = "WARRIOR" } }
			_G.GetNumBattlefieldScores = function() return 1 end
			C_PvP.GetScoreInfo = function() return { name = "OnlyAlly-TestRealm", faction = 0, classToken = "PRIEST" } end
			E:ReadRoster()
			check("BGEnemies preserves enemy roster when Blizzard scoreboard is filtered to ally faction tab",
				#E.roster == 1 and E.roster[1].fullName == "KeepEnemy-TestRealm")
			_G.GetNumBattlefieldScores, C_PvP.GetScoreInfo, _G.GetBattlefieldArenaFaction = origScores, origGetScore, origBAF
		end
	end

	-- 6. MatchRecorder: cross-realm namesake with different GUID doesn't hijack me; ReadScore skips shownState == 0
	do
		local R = ns.MatchRecorder
		local origWM = rawget(_G, "C_UIWidgetManager")
		rawset(_G, "C_UIWidgetManager", {
			GetTopCenterWidgetSetID = function() return 99 end,
			GetAllWidgetsBySetID = function()
				return {
					{ widgetID = 1, widgetType = Enum.UIWidgetVisualizationType.DoubleStatusBar, orderIndex = 1 },
					{ widgetID = 2, widgetType = Enum.UIWidgetVisualizationType.DoubleStatusBar, orderIndex = 2 },
				}
			end,
			GetDoubleStatusBarWidgetVisualizationInfo = function(id)
				if id == 1 then return { leftBarValue = 999, rightBarValue = 999, shownState = 0 } end
				return { leftBarValue = 1500, rightBarValue = 1200, shownState = 1 }
			end,
		})
		local aS, hS = R.ReadScore()
		check("MatchRecorder.ReadScore skips hidden shownState == 0 DoubleStatusBar widgets",
			aS == 1500 and hS == 1200)
		rawset(_G, "C_UIWidgetManager", origWM)

		local origBr, origNum, origGet, origGUID, origUN, origRN, origWinner, origBAF =
			R.Bracket, _G.GetNumBattlefieldScores, C_PvP.GetScoreInfo, _G.UnitGUID, _G.UnitName,
			_G.GetNormalizedRealmName, C_PvP.GetActiveMatchWinner, _G.GetBattlefieldArenaFaction
		R.Bracket = function() return "blitz" end
		_G.UnitGUID = function() return "Player-1-ME" end
		_G.UnitName = function() return "Stinkie" end
		_G.GetNormalizedRealmName = function() return "HomeRealm" end
		_G.GetBattlefieldArenaFaction = function() return 0 end
		C_PvP.GetActiveMatchWinner = function() return 0 end
		_G.GetNumBattlefieldScores = function() return 2 end
		C_PvP.GetScoreInfo = function(i)
			if i == 1 then
				return { name = "Stinkie-OtherRealm", guid = "Player-2-OTHER", faction = 1, classToken = "MAGE", damageDone = 100 }
			end
			return { name = "Stinkie-HomeRealm", guid = "Player-1-ME", faction = 0, classToken = "WARLOCK", damageDone = 500 }
		end
		local m = R.Read({}, {})
		check("MatchRecorder.Read does not let cross-realm namesake hijack me when GUIDs are readable",
			m and m.me == 2 and m.players[m.me].name == "Stinkie-HomeRealm")
		-- Single-faction filtered BG scoreboard returns retryable error instead of recording broken half-match
		_G.GetNumBattlefieldScores = function() return 1 end
		C_PvP.GetScoreInfo = function()
			return { name = "Stinkie-HomeRealm", guid = "Player-1-ME", faction = 0, classToken = "WARLOCK", damageDone = 500 }
		end
		local mHalf, whyHalf = R.Read({}, {})
		check("MatchRecorder.Read rejects single-faction filtered BG scoreboard so TryRecord retries",
			mHalf == nil and whyHalf == "scoreboard filtered to one team")
		R.Bracket, _G.GetNumBattlefieldScores, C_PvP.GetScoreInfo, _G.UnitGUID, _G.UnitName,
			_G.GetNormalizedRealmName, C_PvP.GetActiveMatchWinner, _G.GetBattlefieldArenaFaction =
			origBr, origNum, origGet, origGUID, origUN, origRN, origWinner, origBAF
	end

	flushErrors("Blitz & Flag Cap audit regression tests")
end)();

-- calls to names the mock doesn't know: any that match one of our own local functions means a
-- function used before (or outside) its definition, which is a real error in the game
local locals = {}
for line in io.lines(LOCALFUNCS_PATH) do locals[line] = true end
local unknown = {}
for name, n in pairs(MOCK.unknownCalls) do
	unknown[#unknown + 1] = name
	check("not an out-of-scope local: " .. name, not locals[name])
end
table.sort(unknown)
print("unknown globals called (mocked as no-ops): " .. table.concat(unknown, ", "))

-- run.py adds these to the module scenarios and prints the total
RESULT = { passed = passed, failed = failed }
