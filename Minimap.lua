-- StinkieUI: minimap styling. Square or round, flat border, fonts for the zone name, clock and
-- coordinates, button hiding, and auto-hide in arena / battlegrounds / Mythic+.
-- Position and size stay in Edit Mode.
local _, ns = ...

local MM = {}
ns.MinimapSkin = MM
local issecret = ns.issecret

local function cfg() return ns.db.minimap end

local SQUARE_MASK = [[Interface\Buttons\WHITE8X8]]
local ROUND_MASK = [[Textures\MinimapMask]]

-- Buttons that "Hide buttons" covers. The mail / crafting-order indicator stays, and so does the
-- Omnium Folio while its own option is on.
local function BlizzardButtons()
	local list = {}
	local cluster = MinimapCluster
	local function add(f) if f then table.insert(list, f) end end
	add(cluster and cluster.Tracking)
	add(_G.AddonCompartmentFrame)
	if not cfg().folio then add(_G.ExpansionLandingPageMinimapButton) end
	add(_G.MinimapBackdrop and _G.MinimapBackdrop.ExternalEventURLButton)
	add(Minimap and Minimap.ZoomIn)
	add(Minimap and Minimap.ZoomOut)
	return list
end

-- Addon buttons made with LibDBIcon (the usual minimap buttons) are named LibDBIcon10_<addon>.
local collectedOrig = setmetatable({}, { __mode = "k" })

local function AddonButtons()
	local list = {}
	for _, child in ipairs({ Minimap:GetChildren() }) do
		local name = child.GetName and child:GetName()
		if name and name:find("^LibDBIcon10_") and not collectedOrig[child] then table.insert(list, child) end
	end
	return list
end

local function SetButtonVisible(f, visible)
	f:SetAlpha(visible and 1 or 0)
	if not InCombatLockdown() and f.EnableMouse and not (f.IsProtected and f:IsProtected()) then
		f:EnableMouse(visible)
	end
end

function MM:UpdateButtons()
	local c = cfg()
	local mode = c.buttons or "show"
	local over = mode == "mouseover" and MinimapCluster and MinimapCluster:IsMouseOver()
	local visible = mode == "show" or over
	for _, f in ipairs(BlizzardButtons()) do
		-- the zoom buttons manage their own hover visibility; just don't force them on
		if f == Minimap.ZoomIn or f == Minimap.ZoomOut then
			if not visible then f:SetAlpha(0) else f:SetAlpha(1) end
		else
			SetButtonVisible(f, visible)
		end
	end
	for _, f in ipairs(AddonButtons()) do SetButtonVisible(f, visible) end
	-- the Omnium Folio follows its own option, not the button mode
	if c.folio and _G.ExpansionLandingPageMinimapButton then SetButtonVisible(_G.ExpansionLandingPageMinimapButton, true) end
	if _G.GameTimeFrame then
		_G.GameTimeFrame:SetAlpha(c.calendar and 1 or 0)
		_G.GameTimeFrame:SetScale(c.calendarScale or 1)
	end
end

---------------------------------------------------------------------------
-- Square layout: zone bar + calendar centered right on top of the map (no gap), mail and the
-- Omnium Folio (expansion button) tucked into corners. Round hands everything back to Blizzard.
---------------------------------------------------------------------------
local CORNER = {
	TOPLEFT = { 1, -1 }, TOPRIGHT = { -1, -1 }, BOTTOMLEFT = { 1, 1 }, BOTTOMRIGHT = { -1, 1 },
}

-- The zone bar: its own frame on retail. On WoW Forever it's the zone button itself, which the
-- calendar and tracking button hang off, so they come along.
local function HeaderBar()
	local cluster = MinimapCluster
	return cluster and (cluster.BorderTop or cluster.ZoneTextButton)
end

local function HeaderUnderneath()
	local top = HeaderBar()
	if MM.headerUnder ~= nil then return MM.headerUnder end
	if not top or not top.GetPoint then return false end
	local point, rel = top:GetPoint(1)
	-- Blizzard anchors it to the cluster's bottom when the header is underneath
	return point == "BOTTOM" and rel == MinimapCluster
end

-- WoW Forever's day / night icon. Blizzard places it on the round map's ring, which leaves it
-- floating inside a square map, so there it goes into a corner like the mail icon.
function MM.PinDiel(square)
	local diel = MinimapCluster and MinimapCluster.DielFrame
	if not diel then return end
	local where = cfg().dielCorner or "TOPLEFT"
	local moved = square and CORNER[where] ~= nil
	diel:SetAlpha((square and where == "HIDE") and 0 or 1)
	if moved then
		if not MM.dielPoint then MM.dielPoint = { diel:GetPoint(1) } end
		local o = CORNER[where]
		diel:ClearAllPoints()
		diel:SetPoint(where, Minimap, where, o[1] * 2, o[2] * 2)
		diel:SetFrameLevel(Minimap:GetFrameLevel() + 6)
	elseif MM.dielPoint then
		diel:ClearAllPoints()
		diel:SetPoint(unpack(MM.dielPoint))
		MM.dielPoint = nil
	end
end

function MM.PinSquare()
	if not MM.active or MM.pinning then return end
	local c = cfg()
	local square = c.shape == "SQUARE"
	local cluster = MinimapCluster
	if not cluster then return end
	if InCombatLockdown() then
		ns:RunOOC("minimapPinSquare", function() MM.PinSquare(square) end)
		return
	end
	MM.pinning = true
	local ok, err = pcall(function()
		local top = HeaderBar()
		local cal = _G.GameTimeFrame
		if square and top then
			-- the calendar sits to the right of the bar; shift so bar + calendar are centered together
			local rawW = cal and cal:GetWidth()
			local calW = (cal and c.calendar and not issecret(rawW) and type(rawW) == "number" and (rawW * (c.calendarScale or 1) + 1)) or 0
			local dx = -calW / 2
			local gap = (c.headerGap or 2) + (c.border and (c.borderSize or 1) or 0)
			top:ClearAllPoints()
			if HeaderUnderneath() then
				top:SetPoint("TOP", Minimap, "BOTTOM", dx, -gap)
			else
				top:SetPoint("BOTTOM", Minimap, "TOP", dx, gap)
			end
			MM.pinnedHeader = true
		elseif MM.pinnedHeader and top then
			MM.pinnedHeader = nil
			if cluster.SetHeaderUnderneath and (MM.headerUnder or not cluster.BorderTop) then
				pcall(cluster.SetHeaderUnderneath, cluster, MM.headerUnder and true or false)
			end
		end
		-- mail / crafting-order indicator
		local ind = cluster.IndicatorFrame
		if ind then
			if square and c.mailCorner ~= "DEFAULT" then
				local corner = c.mailCorner or "TOPRIGHT"
				local o = CORNER[corner] or CORNER.TOPRIGHT
				ind:ClearAllPoints()
				ind:SetPoint(corner, Minimap, corner, o[1] * 3, o[2] * 3)
				ind:SetFrameLevel(Minimap:GetFrameLevel() + 6)
				MM.pinnedMail = true
			elseif MM.pinnedMail then
				MM.pinnedMail = nil
				ind:ClearAllPoints()
				if _G.MiniMapIndicatorFrame_UpdatePosition then pcall(_G.MiniMapIndicatorFrame_UpdatePosition) end
			end
		end
		-- Omnium Folio (Blizzard's expansion button)
		local folio = _G.ExpansionLandingPageMinimapButton
		if folio then
			if c.folio and square then
				-- The button's frame is much bigger than its art (room for glows), so its corner can't
				-- be used. Instead the icon's center goes just inside the map corner.
				local corner = c.folioCorner or "BOTTOMLEFT"
				local o = CORNER[corner] or CORNER.BOTTOMLEFT
				local scale = c.folioScale or 0.7
				folio:SetScale(scale)
				folio:ClearAllPoints()
				local inset = (c.folioInset or 14) -- screen pixels from the corner to the icon's center
				folio:SetPoint("CENTER", Minimap, corner, (o[1] * inset + (c.folioX or 0)) / scale, (o[2] * inset + (c.folioY or 0)) / scale)
				MM.pinnedFolio = true
			elseif MM.pinnedFolio then
				MM.pinnedFolio = nil
				folio:SetScale(1)
				if folio.UpdateIcon then pcall(folio.UpdateIcon, folio) end
			end
		end
		MM.PinDiel(square)
	end)
	MM.pinning = nil
	if not ok then ns.Error(err) end
end

-- The bar behind the zone name. Up to 12.1.5 retail put BorderTop on the cluster; 12.1.7 moved it
-- onto ZoneTextButton. WoW Forever draws it on ZoneTextButton.StateTexture and relights AddTexture
-- on hover, so that's put back after each update.
local headerHooked = setmetatable({}, { __mode = "k" })
function MM.ApplyHeaderArt()
	local cluster = MinimapCluster
	if not cluster then return end
	local alpha = cfg().hideHeaderArt and 0 or 1
	local zone = cluster.ZoneTextButton
	local border = cluster.BorderTop or (zone and zone.BorderTop)
	if border then border:SetAlpha(alpha) end
	if not (zone and zone.StateTexture) then return end
	zone.StateTexture:SetAlpha(alpha)
	if zone.OnButtonStateChanged and not headerHooked[zone] then
		headerHooked[zone] = true
		hooksecurefunc(zone, "OnButtonStateChanged", function(self)
			if cfg().hideHeaderArt and self.AddTexture then self.AddTexture:SetAlpha(0) end
		end)
	end
end

local function ApplyShape()
	local c = cfg()
	local square = c.shape == "SQUARE"
	if square then
		Minimap:SetMaskTexture(SQUARE_MASK)
		MM.changedMask = true
	elseif MM.changedMask then
		Minimap:SetMaskTexture(ROUND_MASK)
		MM.changedMask = nil
	end
	-- LibDBIcon and other addons ask this to place their buttons
	function _G.GetMinimapShape() return square and "SQUARE" or "ROUND" end
	if MinimapCompassTexture then
		MinimapCompassTexture:SetShown(not square and c.border)
	end
	MM.edge:SetShown(square and c.border)
	if square and c.border then
		local col = c.borderColor or { 0, 0, 0 }
		local t = math.max(1, c.borderSize or 1) * ns.Pixel(Minimap)
		local e = MM.edge.edges
		for i = 1, 4 do e[i]:SetColorTexture(col[1], col[2], col[3], 1) end
		e[1]:ClearAllPoints(); e[1]:SetPoint("BOTTOMLEFT", Minimap, "TOPLEFT", -t, 0); e[1]:SetPoint("BOTTOMRIGHT", Minimap, "TOPRIGHT", t, 0); e[1]:SetHeight(t)
		e[2]:ClearAllPoints(); e[2]:SetPoint("TOPLEFT", Minimap, "BOTTOMLEFT", -t, 0); e[2]:SetPoint("TOPRIGHT", Minimap, "BOTTOMRIGHT", t, 0); e[2]:SetHeight(t)
		e[3]:ClearAllPoints(); e[3]:SetPoint("TOPRIGHT", Minimap, "TOPLEFT"); e[3]:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMLEFT"); e[3]:SetWidth(t)
		e[4]:ClearAllPoints(); e[4]:SetPoint("TOPLEFT", Minimap, "TOPRIGHT"); e[4]:SetPoint("BOTTOMLEFT", Minimap, "BOTTOMRIGHT"); e[4]:SetWidth(t)
	end
	-- the zone-map overlay Blizzard uses in some places has its own round mask
	local hybrid = _G.HybridMinimap
	if hybrid and hybrid.CircleMask then
		hybrid.CircleMask:SetTexture(square and SQUARE_MASK or ROUND_MASK)
	end
	MM.ApplyHeaderArt()
	MM.PinSquare()
	if ns.MinimapButton and ns.MinimapButton.Place then ns.MinimapButton.Place() end
end

local function ApplyFonts()
	local c = cfg()
	-- size and outline only: Blizzard colors the zone name by PvP status
	local function font(fs, style)
		if fs and style then ns.SetFont(fs, style.size or 12, ns.OutlineFlags(style.outline or "OUTLINE")) end
	end
	if _G.MinimapZoneText then
		font(_G.MinimapZoneText, c.zoneStyle)
		if MinimapCluster.ZoneTextButton then MinimapCluster.ZoneTextButton:SetShown(c.zoneText) end
	end
	if _G.TimeManagerClockTicker then
		ns.ApplyText(_G.TimeManagerClockTicker, c.clockStyle)
		_G.TimeManagerClockButton:SetShown(c.clock)
	end
	local coords = MinimapCluster and MinimapCluster.MinimapContainer and MinimapCluster.MinimapContainer.PlayerCoords
	if coords then
		ns.ApplyText(coords.CoordText, c.coordStyle)
		MM.PlaceCoords()
	end
end

-- Coordinates: Blizzard's own (the "minimapShowPlayerCoords" setting), restyled and moved.
local COORD_POINTS = {
	BOTTOM = { "BOTTOM", "BOTTOM", 1 },  -- inside, bottom edge
	TOP = { "TOP", "TOP", -1 },          -- inside, top edge
	BELOW = { "TOP", "BOTTOM", -1 },     -- under the minimap
	ABOVE = { "BOTTOM", "TOP", 1 },      -- over the minimap
}
function MM.SyncCoordsVisibility()
	local coords = MinimapCluster and MinimapCluster.MinimapContainer and MinimapCluster.MinimapContainer.PlayerCoords
	if not coords then return end
	local show = (not MM.hiddenByRule) and Minimap and Minimap:IsShown() and (cfg().coords ~= false)
	coords:SetAlpha(show and 1 or 0)
end

function MM.PlaceCoords()
	local coords = MinimapCluster and MinimapCluster.MinimapContainer and MinimapCluster.MinimapContainer.PlayerCoords
	if not coords then return end
	local c = cfg()
	local p = COORD_POINTS[c.coordPosition] or COORD_POINTS.BOTTOM
	MM.placing = true
	coords:ClearAllPoints()
	coords:SetPoint(p[1], Minimap, p[2], c.coordX or 0, p[3] * 4 + (c.coordY or 0))
	coords:SetSize(120, (c.coordStyle.size or 11) + 4)
	MM.placing = nil
end

---------------------------------------------------------------------------
-- Minimap button collector: gathers third-party addon minimap buttons into
-- a flat collapsible tray on a corner of the minimap. Automatically steps
-- aside if MinimapButtonButton is loaded. No fields are written onto
-- collected buttons; original anchors are saved in a weak-keyed table so
-- turning the collector off puts every button right back.
---------------------------------------------------------------------------
MM.trayButtons = {}

function MM.HasExternalCollector()
	return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("MinimapButtonButton") and true or false
end

local SKIP_NAMES = {
	StinkieUI_MinimapButton = true,
	StinkieUI_MinimapTray = true,
	StinkieUI_MinimapTrayToggle = true,
	GameTimeFrame = true,
	ExpansionLandingPageMinimapButton = true,
	AddonCompartmentFrame = true,
	TimeManagerClockButton = true,
	QueueStatusButton = true,
	HybridMinimap = true,
	MinimapBackdrop = true,
	MinimapCompassTexture = true,
	MinimapCluster = true,
}

function MM.IsCollectable(child)
	if not child or child == MM.edge or child == MM.tray or child == MM.trayToggle then return false end
	if child == (Minimap and Minimap.ZoomIn) or child == (Minimap and Minimap.ZoomOut) then return false end
	if child.IsForbidden and child:IsForbidden() then return false end
	if child.IsProtected and child:IsProtected() then return false end
	local name = child.GetName and child:GetName()
	if not name or issecret(name) or SKIP_NAMES[name] then return false end
	if name:find("^LibDBIcon10_") then return true end
	if name:find("^Minimap") or name:find("^MiniMap") or name:find("^TimeManager") then return false end
	if not (child.GetObjectType and child:GetObjectType() == "Button") then return false end
	local shown = child.IsShown and child:IsShown()
	if issecret(shown) or not shown then return false end
	local clickable = child.HasScript and (child:HasScript("OnClick") or child:HasScript("OnMouseUp"))
	if not clickable then return false end
	local w = child.GetWidth and child:GetWidth() or 0
	local h = child.GetHeight and child:GetHeight() or 0
	if issecret(w) or issecret(h) then return false end
	return w >= 16 and w <= 48 and h >= 16 and h <= 48
end

local function CreateTray()
	if MM.trayToggle then return end
	local t = CreateFrame("Button", "StinkieUI_MinimapTrayToggle", Minimap)
	t:SetSize(20, 20)
	t:SetFrameStrata("MEDIUM")
	t:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 12)
	ns.CreateBackdrop(t)
	-- 2x2 grid of tiny flat squares as the drawer icon
	local accent = ns.ACCENT or { 0.75, 0.80, 0.16 }
	local offsets = { { -3, 3 }, { 3, 3 }, { -3, -3 }, { 3, -3 } }
	t.dots = {}
	for i, o in ipairs(offsets) do
		local d = t:CreateTexture(nil, "ARTWORK")
		d:SetSize(4, 4)
		d:SetPoint("CENTER", t, "CENTER", o[1], o[2])
		d:SetColorTexture(accent[1], accent[2], accent[3], 0.9)
		t.dots[i] = d
	end
	t:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("Addon Buttons (" .. #MM.trayButtons .. ")", 1, 1, 1)
		GameTooltip:AddLine("Click to show or hide collected minimap buttons.", 0.8, 0.8, 0.8)
		GameTooltip:Show()
	end)
	t:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local tray = CreateFrame("Frame", "StinkieUI_MinimapTray", Minimap)
	tray:SetFrameStrata("HIGH")
	tray:SetClampedToScreen(true)
	ns.CreateBackdrop(tray)
	tray:Hide()

	t:SetScript("OnClick", function()
		if tray:IsShown() then
			tray:Hide()
		else
			MM.CollectButtons()
			if #MM.trayButtons > 0 then tray:Show() end
		end
	end)

	MM.trayToggle = t
	MM.tray = tray
end

function MM.RestoreButtons()
	for _, btn in ipairs(MM.trayButtons) do
		local orig = collectedOrig[btn]
		if orig then
			pcall(function()
				btn:SetParent(orig.parent or Minimap)
				if orig.scale then btn:SetScale(orig.scale) end
				btn:ClearAllPoints()
				if orig.point and orig.point[1] then
					btn:SetPoint(unpack(orig.point))
				else
					btn:SetPoint("CENTER", Minimap, "CENTER")
				end
			end)
			collectedOrig[btn] = nil
		end
	end
	wipe(MM.trayButtons)
	if MM.tray then MM.tray:Hide() end
	if MM.trayToggle then MM.trayToggle:Hide() end
end

function MM.CollectButtons()
	local c = cfg()
	if not (MM.active and c.buttonCollector) or MM.HasExternalCollector() or not Minimap then
		MM.RestoreButtons()
		return 0
	end
	CreateTray()
	local seen = {}
	local list = {}
	local function consider(child)
		if not seen[child] and MM.IsCollectable(child) then
			seen[child] = true
			list[#list + 1] = child
		end
	end
	for _, child in ipairs({ Minimap:GetChildren() }) do consider(child) end
	for _, child in ipairs(MM.trayButtons) do consider(child) end
	table.sort(list, function(a, b)
		return (a.GetName and a:GetName() or "") < (b.GetName and b:GetName() or "")
	end)
	MM.trayButtons = list

	-- place the toggle button in the chosen corner
	local corner = c.collectorCorner or "BOTTOMRIGHT"
	local o = CORNER[corner] or CORNER.BOTTOMRIGHT
	MM.trayToggle:ClearAllPoints()
	MM.trayToggle:SetPoint(corner, Minimap, corner, o[1] * 2, o[2] * 2)
	MM.trayToggle:SetShown(#list > 0)

	if #list == 0 then
		MM.tray:Hide()
		return 0
	end

	local cols = math.min(4, #list)
	local rows = math.ceil(#list / cols)
	local cell, pad = 32, 4
	MM.tray:SetSize(cols * cell + pad * 2, rows * cell + pad * 2)
	MM.tray:ClearAllPoints()
	if corner:find("^BOTTOM") then
		local hAlign = corner:find("RIGHT$") and "RIGHT" or "LEFT"
		MM.tray:SetPoint("TOP" .. hAlign, MM.trayToggle, "BOTTOM" .. hAlign, 0, -4)
	else
		local hAlign = corner:find("RIGHT$") and "RIGHT" or "LEFT"
		MM.tray:SetPoint("BOTTOM" .. hAlign, MM.trayToggle, "TOP" .. hAlign, 0, 4)
	end

	for i, btn in ipairs(list) do
		if not collectedOrig[btn] then
			local pt = btn.GetPoint and { btn:GetPoint(1) } or {}
			collectedOrig[btn] = {
				parent = btn.GetParent and btn:GetParent() or Minimap,
				point = pt,
				scale = btn.GetScale and btn:GetScale() or 1,
			}
		end
		local col = (i - 1) % cols
		local row = math.floor((i - 1) / cols)
		pcall(function()
			btn:SetParent(MM.tray)
			btn:SetScale(1)
			btn:ClearAllPoints()
			btn:SetPoint("CENTER", MM.tray, "TOPLEFT", pad + col * cell + cell / 2, -(pad + row * cell + cell / 2))
			btn:SetAlpha(1)
			if not InCombatLockdown() and btn.EnableMouse then btn:EnableMouse(true) end
		end)
	end
	return #list
end

function MM:UpdateVisibility()
	local c = cfg()
	if not MinimapCluster then return end
	local _, t = IsInInstance()
	local mplus = C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive and C_ChallengeMode.IsChallengeModeActive()
	local hide = (c.hideArena and t == "arena") or (c.hidePvP and t == "pvp") or (c.hideMPlus and mplus)
		or (c.hideRaid and t == "raid")
	if ns.unlocked then hide = false end
	-- Keep MinimapCluster shown (alpha + mouse) to avoid Edit Mode taint, while hiding the inner
	-- Minimap widget itself so its native 3D player arrow, pings, and quest blobs disappear too.
	MinimapCluster:SetAlpha(hide and 0 or 1)
	ns:RunOOC("minimapVis", function()
		if MinimapCluster.EnableMouse then MinimapCluster:EnableMouse(not hide) end
		if Minimap then
			if Minimap.EnableMouse then Minimap:EnableMouse(not hide) end
			if hide then
				if Minimap:IsShown() then
					MM.hiddenByRule = true
					Minimap:Hide()
				end
			elseif MM.hiddenByRule then
				MM.hiddenByRule = nil
				Minimap:Show()
			end
		end
		MM.SyncCoordsVisibility()
	end)
	MM.SyncCoordsVisibility()
end

function MM:Init()
	local c = cfg()
	if not c.enabled or not Minimap then return end
	MM.active = true
	local edge = CreateFrame("Frame", nil, Minimap)
	edge:SetAllPoints()
	edge:SetFrameLevel(Minimap:GetFrameLevel() + 5)
	edge.edges = {}
	for i = 1, 4 do edge.edges[i] = edge:CreateTexture(nil, "OVERLAY") end
	MM.edge = edge

	-- keep our coordinate spot when Blizzard re-lays out the cluster, and hide/show coords with Minimap toggle
	local coords = MinimapCluster and MinimapCluster.MinimapContainer and MinimapCluster.MinimapContainer.PlayerCoords
	if coords then
		hooksecurefunc(coords, "SetPoint", function()
			if not MM.placing and MM.active then MM.PlaceCoords() end
		end)
	end
	if Minimap.HookScript then
		Minimap:HookScript("OnShow", function() MM.SyncCoordsVisibility() end)
		Minimap:HookScript("OnHide", function() MM.SyncCoordsVisibility() end)
	end

	-- learn the Edit Mode header position before we move the bar
	if MM.headerUnder == nil then MM.headerUnder = HeaderUnderneath() end
	-- Blizzard re-anchors these (Edit Mode header position, mail / landing page updates): pin again
	local function repin() if not MM.pinning then MM.PinSquare() end end
	if MinimapCluster then
		if HeaderBar() then hooksecurefunc(HeaderBar(), "SetPoint", repin) end
		if MinimapCluster.IndicatorFrame then hooksecurefunc(MinimapCluster.IndicatorFrame, "SetPoint", repin) end
		if MinimapCluster.DielFrame then hooksecurefunc(MinimapCluster.DielFrame, "SetPoint", repin) end
		if MinimapCluster.SetHeaderUnderneath then
			hooksecurefunc(MinimapCluster, "SetHeaderUnderneath", function(_, under)
				MM.headerUnder = under and true or false
				repin()
			end)
		end
	end
	if _G.ExpansionLandingPageMinimapButton then
		hooksecurefunc(_G.ExpansionLandingPageMinimapButton, "SetPoint", repin)
	end

	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED",
		"CHALLENGE_MODE_RESET", "ADDON_LOADED" }) do
		ev:RegisterEvent(e)
	end
	local didFirstWorld = false
	ev:SetScript("OnEvent", function(_, event, name)
		if event == "ADDON_LOADED" then
			if name == "Blizzard_TimeManager" or name == "Blizzard_HybridMinimap" then MM:Refresh() end
			if cfg().buttonCollector then C_Timer.After(0.5, function() MM.CollectButtons() end) end
			return
		end
		MM:UpdateVisibility()
		if event == "PLAYER_ENTERING_WORLD" and not didFirstWorld then
			didFirstWorld = true
			C_Timer.After(0, function() MM:Refresh() end)
			C_Timer.After(2, function() MM:Refresh() end)
		end
	end)
	-- button fade polling runs only in mouseover mode (its own frame, hidden otherwise)
	local elapsed = 0
	MM.poll = CreateFrame("Frame")
	MM.poll:SetScript("OnUpdate", ns.Timed("Minimap buttons", function(_, dt)
		elapsed = elapsed + dt
		if elapsed < 0.2 then return end
		elapsed = 0
		MM:UpdateButtons()
	end))
	MM.poll:SetShown(cfg().buttons == "mouseover")
	table.insert(ns.lockCallbacks, function() MM:UpdateVisibility() end)
	MM:Refresh()
end

function MM:Refresh()
	if not MM.active then return end
	local c = cfg()
	if MM.poll then MM.poll:SetShown(c.buttons == "mouseover") end
	if c.coords ~= nil and C_CVar and C_CVar.SetCVar then
		pcall(C_CVar.SetCVar, "minimapShowPlayerCoords", c.coords and "1" or "0")
	end
	ApplyShape()
	ApplyFonts()
	MM.SyncCoordsVisibility()
	MM.CollectButtons()
	MM:UpdateButtons()
	MM:UpdateVisibility()
end

ns:RegisterModule("Minimap", MM)
