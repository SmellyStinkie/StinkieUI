-- StinkieUI: quest marker, /way waypoints and World Map coordinates. A small nameplate in the world
-- on the quest, map pin, user waypoint or corpse you're actively tracking, with the distance in
-- yards. When the spot is off screen it becomes an arrow at the edge of the screen, pointing the
-- way. The marker follows Blizzard's navigation frame, not its SuperTrackedFrame: that one jumps to
-- a small oval around the middle of the screen as the spot goes off screen, which would drag the
-- plate there for a moment. Blizzard's own diamond is hidden while the marker shows.
-- No Blizzard tables or frame fields are written; coordinates sit on our own child frame.
local _, ns = ...
local issecret = ns.issecret

local QA = {}
ns.QuestArrow = QA

local TICK = 0.05
local SETTLE = 0.4 -- how long a change has to hold before the marker or Blizzard's diamond switches
local CORPSE = "corpse" -- what the marker follows while you're dead, in place of a quest ID
local WAYPOINT = "waypoint" -- user map pin / /way waypoint
local PIN = "pin" -- Blizzard map pin, vignette or content marker
local PLATE_WIDTH, PLATE_WIDTH_NO_NAME = 200, 64
local PLATE_PAD, LINE_GAP = 4, 2 -- above the name and under the distance; between the two lines
local NEAR_YARDS, FAR_YARDS, FAR_SCALE = 50, 1000, 0.6 -- full size up to NEAR, smallest from FAR

local function cfg() return ns.db.misc.questArrow end

-- Which way the arrow points when the spot is off screen. Textures rotate counter-clockwise.
function QA.EdgeRotation(x, y, centerX, centerY)
	return math.atan2(centerX - x, y - centerY)
end

-- Blizzard keeps an off-screen spot on a small oval around the screen center. This goes the same
-- way from the center, out to a box just inside the screen edge.
function QA.EdgePosition(dx, dy, halfWidth, halfHeight)
	if dx == 0 and dy == 0 then return 0, 0 end
	local toSide = dx ~= 0 and halfWidth / math.abs(dx) or math.huge
	local toTop = dy ~= 0 and halfHeight / math.abs(dy) or math.huge
	local reach = math.min(toSide, toTop)
	return dx * reach, dy * reach
end

-- Smaller the further away, like a distant nameplate. A straight line between the two sizes.
function QA.DistanceScale(yards)
	if not yards or issecret(yards) then return 1 end
	local t = math.max(0, math.min(1, (yards - NEAR_YARDS) / (FAR_YARDS - NEAR_YARDS)))
	return 1 - t * (1 - FAR_SCALE)
end

-- What Blizzard is navigating to, if it's something the marker shows.
function QA.TrackedTarget()
	if not (C_SuperTrack and C_Navigation and C_Navigation.GetFrame()) then return end
	local kind = C_SuperTrack.GetHighestPrioritySuperTrackingType()
	local ST = Enum and Enum.SuperTrackingType
	if not (kind and ST) then return end
	if kind == ST.Corpse then return CORPSE end
	if kind == ST.Quest then
		local questID = C_SuperTrack.GetSuperTrackedQuestID()
		if questID and questID ~= 0 then return questID end
		return nil
	end
	if not cfg().trackPins then return nil end
	if ST.UserWaypoint and kind == ST.UserWaypoint then return WAYPOINT end
	if ST.None and kind ~= ST.None then return PIN end
	if (ST.MapPin and kind == ST.MapPin) or (ST.Content and kind == ST.Content) or (ST.Vignette and kind == ST.Vignette) then
		return PIN
	end
end

function QA.TargetLabel(target)
	if target == CORPSE then return "Your corpse" end
	if type(target) == "number" then
		local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(target)
		return (not issecret(title) and title) or ""
	end
	if target == WAYPOINT then
		if C_Map and C_Map.HasUserWaypoint and not C_Map.HasUserWaypoint() then QA.waypointLabel = nil end
		if QA.waypointLabel and QA.waypointLabel ~= "" then return QA.waypointLabel end
		return "Waypoint"
	end
	if target == PIN then
		local name = C_SuperTrack and C_SuperTrack.GetSuperTrackedItemName and C_SuperTrack.GetSuperTrackedItemName()
		if name and not issecret(name) and type(name) == "string" and name ~= "" then return name end
		return "Map pin"
	end
	return ""
end

-- With objectives left there's no one spot to point at once you're there: inside the quest's shaded
-- map area the things to find are spread around, and close to it Blizzard's point swings about as
-- you move. A finished quest, corpse or map pin still points right at its spot.
function QA.InQuestArea(target)
	if type(target) ~= "number" or (C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(target)) then return false end
	local yards = C_Navigation.GetDistance()
	if yards and not issecret(yards) and yards < cfg().hideYards then return true end
	local M = C_Minimap
	return (M and M.IsInsideQuestBlob and M.IsInsideQuestBlob(target)) and true or false
end

local function ShowBlizzardMarker(show)
	local f = _G.SuperTrackedFrame
	if not f or QA.blizzardShown == show then return end
	QA.blizzardShown = show
	local alpha = show and 1 or 0
	f.Icon:SetAlpha(alpha)
	if f.IconBorder then f.IconBorder:SetAlpha(alpha) end
	f.Arrow:SetAlpha(alpha)
	f.DistanceText:SetAlpha(alpha)
end

-- On screen: plate above an arrow pointing down at the spot, raised by the height setting. The
-- plate has the quest's name with the distance centered on a line of its own under it, so the two
-- never run together. Off screen: the arrow on the spot, with the distance under it.
local function LayoutMarker(clamped)
	local h = QA.holder
	local c = cfg()
	h:ClearAllPoints()
	if not clamped then h:SetPoint("CENTER", C_Navigation.GetFrame(), "CENTER", 0, c.height) end
	h.Plate:SetShown(not clamped)
	h.Name:SetShown(c.showName)
	local line = c.textStyle.size
	h.Plate:SetSize(c.showName and PLATE_WIDTH or PLATE_WIDTH_NO_NAME, c.showName and line * 2 + PLATE_PAD * 2 + LINE_GAP or line + 8)
	h.Arrow:ClearAllPoints()
	h.Distance:ClearAllPoints()
	h.Plate:ClearAllPoints()
	if clamped then
		h.Arrow:SetPoint("CENTER", h, "CENTER", 0, 0)
		h.Distance:SetPoint("TOP", h.Arrow, "BOTTOM", 0, -2)
	else
		h.Arrow:SetRotation(math.pi)
		h.Arrow:SetPoint("BOTTOM", h, "CENTER", 0, 0)
		h.Plate:SetPoint("BOTTOM", h.Arrow, "TOP", 0, 2)
		if c.showName then
			h.Distance:SetPoint("BOTTOM", h.Plate, "BOTTOM", 0, PLATE_PAD)
		else
			h.Distance:SetPoint("CENTER", h.Plate, "CENTER", 0, 0)
		end
	end
end

-- Blizzard's frame also fades near the mouse and in the "Invalid" state, so its alpha can't be
-- borrowed. Invalid doesn't mean there's no target: WoW Forever reported it at both 618 and 10
-- yards with a real distance and screen position, so only the screen position decides.
function QA.MarkerAlpha(clamped)
	if not C_Navigation.HasValidScreenPosition() then return 0 end
	local state, N = C_Navigation.GetTargetState(), Enum.NavigationState
	if state == N.Disabled then return 0 end
	return (state == N.Occluded and not clamped) and 0.6 or 1
end

-- Off screen: the marker's place and the arrow's direction. Runs every frame, as nothing else moves
-- it here.
function QA.UpdateEdge()
	local h, f = QA.holder, _G.SuperTrackedFrame
	local x, y = f:GetCenter()
	local worldX, worldY = WorldFrame:GetCenter()
	if not (x and worldX) then return end
	local scale = UIParent:GetEffectiveScale()
	local centerX, centerY = worldX / scale, worldY / scale
	local margin = cfg().edgeMargin
	-- dead center tells nothing about direction: stay put rather than sit in the middle of the screen
	if math.abs(x - centerX) < 1 and math.abs(y - centerY) < 1 then return end
	local px, py = QA.EdgePosition(x - centerX, y - centerY,
		UIParent:GetWidth() / 2 - margin, UIParent:GetHeight() / 2 - margin)
	h:ClearAllPoints()
	h:SetPoint("CENTER", UIParent, "CENTER", px, py)
	h.Arrow:SetRotation(QA.EdgeRotation(x, y, centerX, centerY))
end

-- The game can report nothing tracked, or the edge of a quest area, for a moment (a quest update,
-- walking along the edge). Reacting at once would flash the marker or Blizzard's diamond for a
-- frame, so a new state only counts once it has held for a moment. Returns the state to act on.
function QA.Settled(state, now)
	if state == QA.state or QA.state == nil then
		QA.state, QA.pending = state, nil
		return state
	end
	if state ~= QA.pending then QA.pending, QA.pendingAt = state, now end
	if now - QA.pendingAt < SETTLE then return nil end -- still waiting: nothing changes
	QA.state, QA.pending = state, nil
	return state
end

-- settle: from the regular ticks. Other callers (a setting changed) want the answer now.
function QA.Update(settle)
	local h, f = QA.holder, _G.SuperTrackedFrame
	if not (h and f and f.Icon and f.Arrow and f.DistanceText) then return end
	local target = cfg().enabled and QA.TrackedTarget()
	local state = not target and "none" or QA.InQuestArea(target) and "hidden" or "shown"
	if settle then
		state = QA.Settled(state, GetTime())
		if not state then return end
	else
		QA.state, QA.pending = state, nil
	end
	ShowBlizzardMarker(state == "none")
	if state ~= "shown" then
		h:Hide()
		if state == "none" and QA.driver and not (C_Navigation and C_Navigation.GetFrame and C_Navigation.GetFrame()) then
			QA.driver:Hide()
		end
		return
	end
	local clamped = C_Navigation.WasClampedToScreen() and true or false
	h:SetAlpha(QA.MarkerAlpha(clamped))
	-- Blizzard can replace the navigation frame, and an anchor to the old one goes nowhere
	local nav = C_Navigation.GetFrame()
	if clamped ~= QA.clamped or nav ~= QA.nav then
		QA.clamped, QA.nav = clamped, nav
		LayoutMarker(clamped)
	end
	local yards = C_Navigation.GetDistance()
	if yards and not issecret(yards) then
		h.Distance:SetText(math.floor(yards + 0.5) .. " yd")
		h:SetScale(clamped and 1 or QA.DistanceScale(yards)) -- the edge arrow stays easy to see
	else
		h.Distance:SetText("")
		h:SetScale(1)
	end
	if clamped then QA.UpdateEdge() end
	local label = QA.TargetLabel(target)
	if target ~= QA.target or label ~= QA.lastLabel then
		QA.target = target
		QA.lastLabel = label
		h.Name:SetText(label)
	end
	h:Show()
end

---------------------------------------------------------------------------
-- /way waypoints: uses Blizzard's native map pin + super-tracking, so the
-- Quest Marker & Arrow automatically point straight to it.
---------------------------------------------------------------------------
function QA.ParseWaypoint(msg)
	local s = strtrim(msg or "")
	if s == "" or s:lower() == "help" then return "help" end
	local low = s:lower()
	if low == "clear" or low == "off" or low == "reset" then return "clear" end
	local mapID
	local mid, rest = s:match("^#(%d+)%s+(.+)$")
	if mid then
		mapID = tonumber(mid)
		s = rest
	end
	local xs, ys, label = s:match("^([%d%.]+)[%s,]+([%d%.]+)%s*(.*)$")
	local x, y = tonumber(xs), tonumber(ys)
	if not (x and y) or x < 0 or x > 100 or y < 0 or y > 100 then return "invalid" end
	label = strtrim(label or "")
	if label == "" then label = nil end
	return "set", mapID, x, y, label
end

function QA.SetWaypoint(msg)
	local action, mapID, x, y, label = QA.ParseWaypoint(msg)
	if action == "help" then
		ns:Print("Usage: /way 45.2 61.8 [label], /way #mapID 45.2 61.8 [label], or /way clear")
		return false
	end
	if action == "invalid" then
		ns:Print("Could not read coordinates. Example: /way 45.2 61.8 Rare Boss")
		return false
	end
	if not (C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then
		ns:Print("Map waypoints aren't available in this game version.")
		return false
	end
	if action == "clear" then
		QA.waypointLabel = nil
		if C_Map.ClearUserWaypoint then C_Map.ClearUserWaypoint() end
		ns:Print("Waypoint cleared.")
		QA.Update()
		return true
	end
	mapID = mapID or (C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
	if not mapID then
		ns:Print("Could not find a map for your current zone.")
		return false
	end
	local ok, pt = pcall(UiMapPoint.CreateFromCoordinates, mapID, x / 100, y / 100)
	if not (ok and pt) then
		ns:Print("Could not place a waypoint on map " .. tostring(mapID) .. ".")
		return false
	end
	local okSet = pcall(C_Map.SetUserWaypoint, pt)
	if not okSet then
		ns:Print("Could not place a waypoint here (map pins may be blocked in this zone).")
		return false
	end
	if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
		pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
	end
	QA.waypointLabel = label
	ns:Print(string.format("Waypoint set: %.1f, %.1f%s", x, y, label and (" — " .. label) or ""))
	QA.Update()
	return true
end

---------------------------------------------------------------------------
-- World Map coordinates: Player and Cursor coordinates at the bottom of the
-- World Map. Updates only while WorldMapFrame is open (zero idle cost).
---------------------------------------------------------------------------
function QA.FormatCoords(px, py, cx, cy)
	local pStr = (px and py) and string.format("%.1f, %.1f", px * 100, py * 100) or "--"
	local cStr = (cx and cy) and string.format("%.1f, %.1f", cx * 100, cy * 100) or "--"
	return "Player: " .. pStr .. "    Cursor: " .. cStr
end

function QA.UpdateMapCoords()
	local bar = QA.mapCoords
	if not (bar and bar:IsShown()) then return end
	local map = _G.WorldMapFrame
	local px, py
	local playerMap = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	if playerMap and C_Map.GetPlayerMapPosition then
		local ok, pos = pcall(C_Map.GetPlayerMapPosition, playerMap, "player")
		if ok and pos and pos.GetXY then
			local x, y = pos:GetXY()
			if x and y and not issecret(x) and not issecret(y) and (x > 0 or y > 0) then
				px, py = x, y
			end
		end
	end
	local cx, cy
	local sc = map and map.ScrollContainer
	if sc and sc.GetNormalizedCursorPosition and (not sc.IsMouseOver or sc:IsMouseOver()) then
		local ok, x, y = pcall(sc.GetNormalizedCursorPosition, sc)
		if ok and type(x) == "number" and type(y) == "number" and not issecret(x) and not issecret(y)
			and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
			cx, cy = x, y
		end
	end
	bar.text:SetText(QA.FormatCoords(px, py, cx, cy))
end

-- Hide Blizzard's (or another map overlay's) duplicate bottom-left coordinate readout while
-- our World Map coordinates bar is shown, using alpha only (zero taint).
local hiddenMapCoords = setmetatable({}, { __mode = "k" })

local function IsCoordsOverlay(f)
	if not f or f == QA.mapCoords then return false end
	if f.SetShowPlayerCoords or f.PlayerCoords or f.CursorCoords then return true end
	local w = f.GetWidth and f:GetWidth() or 999
	local h = f.GetHeight and f:GetHeight() or 999
	if issecret(w) or issecret(h) or w > 320 or h > 90 then return false end
	if f.GetRegions then
		for _, r in ipairs({ f:GetRegions() }) do
			if r.IsObjectType and r:IsObjectType("FontString") and r.GetText then
				local txt = r:GetText()
				if type(txt) == "string" and not issecret(txt) and (txt:find("Player:", 1, true) or txt:find("Cursor:", 1, true)) then
					return true
				end
			end
		end
	end
	return false
end

function QA.SetDuplicateCoordsHidden(hide)
	local map = _G.WorldMapFrame
	if not map then return end
	if not hide then
		for f in pairs(hiddenMapCoords) do
			if f.SetAlpha then f:SetAlpha(1) end
			hiddenMapCoords[f] = nil
		end
		return
	end
	local containers = {}
	containers[#containers + 1] = map
	if map.BorderFrame then containers[#containers + 1] = map.BorderFrame end
	if map.ScrollContainer then containers[#containers + 1] = map.ScrollContainer end
	for _, parent in ipairs(containers) do
		if parent and parent.GetChildren then
			for _, child in ipairs({ parent:GetChildren() }) do
				if IsCoordsOverlay(child) then
					hiddenMapCoords[child] = true
					if child.SetAlpha then child:SetAlpha(0) end
				end
			end
		end
	end
end

local function AnchorMapCoords()
	local bar, map = QA.mapCoords, _G.WorldMapFrame
	if not (bar and map) then return end
	local target = map.ScrollContainer or map
	bar:ClearAllPoints()
	bar:SetPoint("BOTTOM", target, "BOTTOM", 0, 6)
end
QA.AnchorMapCoords = AnchorMapCoords

function QA.ApplyMapCoords()
	local map = _G.WorldMapFrame
	if not map then return end
	local show = cfg().worldMapCoords and true or false
	if not QA.mapCoords then
		if not show then return end
		local bar = CreateFrame("Frame", "StinkieUI_WorldMapCoords", map)
		bar:SetSize(250, 20)
		bar:SetFrameStrata("HIGH")
		ns.CreateBackdrop(bar)
		bar.text = ns.CreateText(bar, 12, "CENTER")
		bar.text:SetPoint("CENTER")
		local acc = 0
		bar:SetScript("OnUpdate", function(_, dt)
			acc = acc + dt
			if acc < 0.1 then return end
			acc = 0
			QA.UpdateMapCoords()
		end)
		if map.HookScript then
			map:HookScript("OnShow", function()
				AnchorMapCoords()
				if cfg().worldMapCoords then
					QA.SetDuplicateCoordsHidden(true)
					C_Timer.After(0, function() AnchorMapCoords(); if cfg().worldMapCoords then QA.SetDuplicateCoordsHidden(true) end end)
				end
			end)
			map:HookScript("OnSizeChanged", function()
				AnchorMapCoords()
			end)
		end
		QA.mapCoords = bar
	end
	AnchorMapCoords()
	ns.SetFont(QA.mapCoords.text, 12, "OUTLINE")
	QA.mapCoords:SetShown(show)
	QA.SetDuplicateCoordsHidden(show)
	if show then QA.UpdateMapCoords() end
end

-- /stinkie quest: each thing the marker needs, in order, as the game reports it
function QA.Debug()
	local function show(label, v)
		if issecret(v) then v = "<secret>" end
		ns:Print(label .. ": " .. tostring(v))
	end
	local f, N, S = _G.SuperTrackedFrame, C_Navigation, C_SuperTrack
	show("marker enabled", cfg().enabled)
	show("Blizzard's marker frame", f ~= nil)
	show("its parts", f and f.Icon ~= nil and f.Arrow ~= nil and f.DistanceText ~= nil)
	if not (N and S) then
		show("navigation API", false)
		return
	end
	local kind = S.GetHighestPrioritySuperTrackingType()
	show("tracking type (quest = " .. tostring(Enum.SuperTrackingType.Quest)
		.. ", corpse = " .. tostring(Enum.SuperTrackingType.Corpse) .. ")", kind)
	local questID = S.GetSuperTrackedQuestID()
	show("tracked quest", questID)
	if questID and questID ~= 0 and C_QuestLog then
		show("quest name", C_QuestLog.GetTitleForQuestID(questID))
		show("quest complete", C_QuestLog.IsComplete and C_QuestLog.IsComplete(questID))
		show("inside the quest area", C_Minimap and C_Minimap.IsInsideQuestBlob and C_Minimap.IsInsideQuestBlob(questID))
	end
	show("navigation frame", N.GetFrame() ~= nil)
	show("valid screen position", N.HasValidScreenPosition())
	show("target state", N.GetTargetState())
	show("off screen", N.WasClampedToScreen())
	show("distance", N.GetDistance())
	local h = QA.holder
	if h then
		show("marker shown", h:IsShown())
		show("marker alpha", h:GetAlpha())
	end
end

-- Every frame while it's up: anything that moves it must not wait for the next tick, or it's seen
-- in the wrong place for a moment.
local function EveryFrame()
	local clamped = C_Navigation.WasClampedToScreen() and true or false
	if clamped ~= QA.clamped then
		QA.clamped = clamped
		LayoutMarker(clamped)
	end
	QA.holder:SetAlpha(QA.MarkerAlpha(clamped))
	if clamped then QA.UpdateEdge() end
end

local function OnUpdate(_, elapsed)
	if QA.holder:IsShown() and C_Navigation.GetFrame() then EveryFrame() end
	QA.sinceUpdate = QA.sinceUpdate + elapsed
	if QA.sinceUpdate < TICK then return end
	QA.sinceUpdate = 0
	QA.Update(true)
end

function QA.SyncDriver()
	if not QA.driver then return end
	if not cfg().enabled then
		QA.driver:SetScript("OnUpdate", nil)
		QA.driver:Hide()
		return
	end
	QA.driver:SetScript("OnUpdate", QA.onUpdate)
	-- Only run the 20Hz / per-frame OnUpdate while a navigation target exists or is super-tracked.
	local active = (C_Navigation and C_Navigation.GetFrame and C_Navigation.GetFrame() ~= nil)
	if not active and C_SuperTrack and C_SuperTrack.GetHighestPrioritySuperTrackingType then
		local kind = C_SuperTrack.GetHighestPrioritySuperTrackingType()
		local none = Enum and Enum.SuperTrackingType and Enum.SuperTrackingType.None
		if kind ~= nil and kind ~= none then active = true end
	end
	QA.driver:SetShown(active or (QA.holder and QA.holder:IsShown()) or false)
end

function QA:Init()
	local h = CreateFrame("Frame", "StinkieUI_QuestMarker", UIParent)
	QA.holder = h
	QA.sinceUpdate = 0
	h:SetSize(1, 1)
	h:SetFrameStrata("BACKGROUND")
	h:Hide()
	h.Arrow = h:CreateTexture(nil, "ARTWORK")
	h.Arrow:SetTexture(ns.MEDIA.arrow, "CLAMP", "CLAMP", "TRILINEAR")
	h.Plate = CreateFrame("Frame", nil, h)
	ns.CreateBackdrop(h.Plate)
	h.Name = ns.CreateText(h.Plate, 13, "CENTER")
	-- on its own layer: the plate is a child frame, so it would draw over text on the holder
	h.TextLayer = CreateFrame("Frame", nil, h)
	h.TextLayer:SetFrameLevel(h.Plate:GetFrameLevel() + 2)
	h.Distance = ns.CreateText(h.TextLayer, 13, "CENTER")
	QA.driver = CreateFrame("Frame")
	QA.driver:Hide()
	QA.onUpdate = ns.Timed("Quest marker", OnUpdate)
	local function Wake() QA.SyncDriver(); QA.Update() end
	for _, ev in ipairs({ "NAVIGATION_FRAME_CREATED", "NAVIGATION_FRAME_DESTROYED", "SUPER_TRACKING_CHANGED",
		"USER_WAYPOINT_UPDATED", "QUEST_WATCH_LIST_CHANGED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
		"PLAYER_DEAD", "PLAYER_UNGHOST" }) do
		ns:On(ev, Wake)
	end
	local hasTomTom = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("TomTom")
	if not hasTomTom and not SlashCmdList.TOMTOM_WAY then
		SLASH_STINKIEWAY1 = "/way"
		SLASH_STINKIEWAY2 = "/waypoint"
		SlashCmdList.STINKIEWAY = function(msg) QA.SetWaypoint(msg) end
	end
	QA:Refresh()
end

function QA:Refresh()
	local h = QA.holder
	if not h then return end
	local c = cfg()
	h.Arrow:SetSize(c.size, c.size)
	h.Arrow:SetVertexColor(c.color[1], c.color[2], c.color[3], 1)
	ns.ApplyText(h.Name, c.textStyle)
	ns.ApplyText(h.Distance, c.textStyle)
	h.Name:ClearAllPoints()
	h.Name:SetPoint("TOPLEFT", h.Plate, "TOPLEFT", 6, -PLATE_PAD)
	h.Name:SetPoint("TOPRIGHT", h.Plate, "TOPRIGHT", -6, -PLATE_PAD)
	h.Name:SetJustifyH("CENTER")
	h.Name:SetWordWrap(false) -- a long name is cut off, not wrapped onto the distance
	h.Distance:SetJustifyH("CENTER")
	QA.clamped = nil -- lay it out again on the next update
	QA.SyncDriver()
	QA.ApplyMapCoords()
	QA.Update()
end

ns:RegisterModule("QuestArrow", QA)
