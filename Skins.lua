-- StinkieUI: Window Skins. Blizzard's other windows in the Character Sheet's flat look: frame art,
-- portrait and marble background hidden, a flat background with a 1px border, flat tabs.
-- Done once per window when it first opens (no ongoing cost). Only decoration is touched:
-- textures are made transparent and our own frames are added; Blizzard's code, buttons and
-- layout are left alone. Protected windows (bags, talents / spellbook, map / quest log) are
-- skinned out of combat using weak-keyed tables only (zero fields written onto Blizzard frames,
-- and item / spell / talent buttons and map pins are never touched).
local _, ns = ...
local issecret = ns.issecret

local SK = {}
ns.Skins = SK

local function cfg() return ns.db.skins end

-- Weak-keyed storage for protected windows (bags, world map, talents) so zero fields are ever
-- written onto those Blizzard frames or their tabs.
local safeBackdrops = setmetatable({}, { __mode = "k" })
local safeTabFlats = setmetatable({}, { __mode = "k" })
local safeHooked = setmetatable({}, { __mode = "k" })
local safeSkinned = setmetatable({}, { __mode = "k" })

local BAG_EXTRAS = {}
for i = 1, 13 do BAG_EXTRAS[i] = { frame = "ContainerFrame" .. i } end
local LOOT_EXTRAS = { { frame = "GroupLootFrame2" }, { frame = "GroupLootFrame3" }, { frame = "GroupLootFrame4" } }
local POPUP_EXTRAS = {
	{ frame = "StaticPopup2" }, { frame = "StaticPopup3" }, { frame = "StaticPopup4" },
	{ frame = "ReadyCheckFrame" },
}

-- key -> { frame name, addon that creates it (nil = always there), tab name pattern, background only, safe (protected) }
SK.WINDOWS = {
	{ key = "friends", label = "Friends / Social", frame = "FriendsFrame", tabs = "FriendsFrameTab%d" },
	{ key = "groupFinder", label = "Group Finder and PvP", frame = "PVEFrame", tabs = "PVEFrameTab%d" },
	{ key = "adventure", label = "Adventure Guide", frame = "EncounterJournal", addon = "Blizzard_EncounterJournal" },
	{ key = "collections", label = "Warband Collections", frame = "CollectionsJournal", addon = "Blizzard_Collections", tabs = "CollectionsJournalTab%d" },
	{ key = "achievements", label = "Achievements", frame = "AchievementFrame", addon = "Blizzard_AchievementUI", tabs = "AchievementFrameTab%d" },
	{ key = "guild", label = "Guild and Communities", frame = "CommunitiesFrame", addon = "Blizzard_Communities" },
	{ key = "professions", label = "Professions", frame = "ProfessionsFrame", addon = "Blizzard_Professions",
		extra = { { frame = "ProfessionsBookFrame", addon = "Blizzard_ProfessionsBook" } } },
	{ key = "craftingOrders", label = "Crafting Orders", frame = "ProfessionsCustomerOrdersFrame", addon = "Blizzard_ProfessionsCustomerOrders", safe = true, kind = "craftingOrders" },
	{ key = "housing", label = "Housing Dashboard", frame = "HousingDashboardFrame", addon = "Blizzard_HousingDashboard" },
	{ key = "transmog", label = "Transmogrify", frame = "TransmogFrame", addon = "Blizzard_Transmog", safe = true, kind = "transmog",
		extra = { { frame = "WardrobeFrame", addon = "Blizzard_Collections" } } },
	{ key = "dressingRoom", label = "Dressing Room", frame = "DressUpFrame", safe = true, kind = "dressingRoom" },
	{ key = "itemUpgrade", label = "Item Upgrade & Catalyst", frame = "ItemUpgradeFrame", addon = "Blizzard_ItemUpgradeUI", safe = true, kind = "panel",
		extra = { { frame = "ItemInteractionFrame", addon = "Blizzard_ItemInteractionUI" } } },
	{ key = "merchant", label = "Vendors", frame = "MerchantFrame", tabs = "MerchantFrameTab%d" },
	{ key = "bags", label = "Bags", frame = "ContainerFrameCombinedBags", safe = true, kind = "bag", extra = BAG_EXTRAS },
	{ key = "bank", label = "Bank and Warband", frame = "BankFrame", safe = true, kind = "bank" },
	{ key = "mail", label = "Mail", frame = "MailFrame", tabs = "MailFrameTab%d",
		extra = { { frame = "OpenMailFrame" } } },
	{ key = "auctionHouse", label = "Auction House", frame = "AuctionHouseFrame", addon = "Blizzard_AuctionHouseUI", safe = true, kind = "auctionHouse" },
	{ key = "gossip", label = "NPC Gossip", frame = "GossipFrame", safe = true, kind = "gossip" },
	{ key = "trade", label = "Trade", frame = "TradeFrame", safe = true, kind = "trade" },
	{ key = "groupLoot", label = "Group Loot Roll", frame = "GroupLootFrame1", safe = true, kind = "groupLoot", extra = LOOT_EXTRAS },
	{ key = "worldMap", label = "Map & Quest Log", frame = "WorldMapFrame", safe = true, kind = "map" },
	{ key = "flightMap", label = "Flight Map & Taxi", frame = "FlightMapFrame", addon = "Blizzard_FlightMap", safe = true, kind = "flightMap",
		extra = { { frame = "TaxiFrame" } } },
	{ key = "talents", label = "Talents & Spellbook", frame = "PlayerSpellsFrame", addon = "Blizzard_PlayerSpells", safe = true, kind = "talents",
		extra = {
			{ frame = "SpellBookFrame" },
			{ frame = "HeroTalentsSelectionDialog", addon = "Blizzard_PlayerSpells" },
		} },
	{ key = "calendar", label = "Calendar", frame = "CalendarFrame", addon = "Blizzard_Calendar", safe = true, kind = "calendar" },
	{ key = "macros", label = "Macros", frame = "MacroFrame", addon = "Blizzard_MacroUI", safe = true, kind = "macros" },
	{ key = "popups", label = "Ready Check & Popups", frame = "StaticPopup1", safe = true, kind = "popup", extra = POPUP_EXTRAS },
	{ key = "gameMenu", label = "Game Menu", frame = "GameMenuFrame", safe = true, kind = "gameMenu" },
	{ key = "settings", label = "Game Options", frame = "SettingsPanel", safe = true, kind = "settings" },
	{ key = "addonList", label = "AddOns List", frame = "AddonList", safe = true, kind = "addonList" },
	{ key = "helpFrame", label = "Support", frame = "HelpFrame", safe = true, kind = "helpFrame" },
	{ key = "raidManager", label = "Party / Raid Control Bar", frame = "CompactRaidFrameManager", safe = true, kind = "raidManager" },
}

local function Hide(region)
	if region and region.SetAlpha then region:SetAlpha(0) end
end

local hiddenTex = setmetatable({}, { __mode = "k" })

local function KeepHidden(tex)
	if not (tex and tex.SetAlpha) then return end
	tex:SetAlpha(0)
	if not hiddenTex[tex] then
		hiddenTex[tex] = true
		hooksecurefunc(tex, "SetAlpha", function(self, a)
			if not issecret(a) and type(a) == "number" and a > 0 then self:SetAlpha(0) end
		end)
	end
end

local NINE_SLICE_PIECES = {
	"TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
	"TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "Center",
}

local function KeepHiddenRegions(frame)
	if not (frame and frame.GetRegions) then return end
	for _, r in ipairs({ frame:GetRegions() }) do
		if r:IsObjectType("Texture") then KeepHidden(r) end
	end
end

local function Strip(frame)
	if not (frame and frame.GetRegions) then return end
	for _, r in ipairs({ frame:GetRegions() }) do
		if r:IsObjectType("Texture") then r:SetAlpha(0) end
	end
end

local function Color()
	local ch = ns.db.character
	return ch.frameColor or { 0.05, 0.05, 0.06 }
end

local function Backdrop(frame, alpha, safe, anchorTo)
	local existing = safe and safeBackdrops[frame] or (not safe and frame.SUISkin)
	local th = ns.Theme and ns.Theme() or nil
	if not existing then
		local parent = anchorTo or frame
		local f = CreateFrame("Frame", nil, parent)
		f:SetAllPoints(parent)
		f:SetFrameLevel(math.max(0, (parent:GetFrameLevel() or 1) - 1))
		f.tex = f:CreateTexture(nil, "BACKGROUND", nil, -8)
		f.tex:SetAllPoints()
		if th and th.windowSkins == "curved" then
			local g = f:CreateTexture(nil, "BACKGROUND", nil, -6)
			g:SetPoint("TOPLEFT"); g:SetPoint("TOPRIGHT"); g:SetHeight(32)
			if g.SetGradient and CreateColor then
				g:SetColorTexture(1, 1, 1, 1)
				g:SetGradient("VERTICAL", CreateColor(0.82, 0.66, 0.30, 0), CreateColor(0.82, 0.66, 0.30, 0.14))
			else
				g:SetColorTexture(0.82, 0.66, 0.30, 0.08)
			end
			f.plusGloss = g
		end
		ns.CreateBackdrop(f, 0)
		if safe then safeBackdrops[frame] = f else frame.SUISkin = f end
		existing = f
	end
	local col = Color()
	if th and th.windowSkins == "curved" and th.panelBg then
		existing.tex:SetColorTexture(th.panelBg[1], th.panelBg[2], th.panelBg[3], alpha)
	else
		existing.tex:SetColorTexture(col[1], col[2], col[3], alpha)
	end
	existing:Show()
	return existing
end
SK.GetBackdrop = function(frame) return frame and (safeBackdrops[frame] or frame.SUISkin) or nil end

-- tabs: flat fill, plum when selected (painted by the Character Sheet's tab hook for old-style
-- tabs, and here for tab-system tabs). Keep the label dead-center inside our flat tab box so
-- selecting a tab never shifts its text up or down.
local function CenterTabText(tab, f)
	if not (tab and f) then return end
	if tab.Icon and tab.SelectedTexture then return end -- side icon tabs have no text
	local fs = tab.Text or (tab.GetFontString and tab:GetFontString())
	if fs then
		fs:ClearAllPoints()
		fs:SetPoint("CENTER", f, "CENTER", 0, 0)
		if f.fontSize then ns.SetFont(fs, f.fontSize) end
	end
	if tab.SetPushedTextOffset then tab:SetPushedTextOffset(0, 0) end
end

local function PaintTab(tab, selected)
	if ns.CharacterSheet and ns.CharacterSheet.IsTab and ns.CharacterSheet.IsTab(tab) then return end
	local f = tab and (safeTabFlats[tab] or tab.SUIFlat)
	if not f then return end
	local th = ns.Theme and ns.Theme() or nil
	if selected then
		if th and th.windowSkins == "curved" then
			f.tex:SetColorTexture(0.32, 0.24, 0.13, 1)
		else
			local p = ns.BRAND.plum
			f.tex:SetColorTexture(p[1], p[2], p[3], 1)
		end
	else
		local col = Color()
		f.tex:SetColorTexture(col[1], col[2], col[3], ns.db.character.tabAlpha or 0.9)
	end
	CenterTabText(tab, f)
end
SK.PaintTab = PaintTab

local function SkinTab(tab, safe, fontSize)
	if not tab then return end
	if safe and safeTabFlats[tab] then return end
	if not safe and tab.SUIFlat then return end
	Strip(tab)
	for _, k in ipairs({
		"Left", "Middle", "Right",
		"LeftActive", "MiddleActive", "RightActive",
		"LeftDisabled", "MiddleDisabled", "RightDisabled",
		"LeftHighlight", "MiddleHighlight", "RightHighlight",
	}) do KeepHidden(tab[k]) end
	local hl = tab.GetHighlightTexture and tab:GetHighlightTexture()
	if hl then KeepHidden(hl) end
	-- side tabs (WoW Forever's Collections) have no text: the icon is the tab
	local sideTab = tab.Icon and tab.SelectedTexture
	if sideTab then tab.Icon:SetAlpha(1) end
	local f = CreateFrame("Frame", nil, tab)
	f:SetPoint("TOPLEFT", 3, -2)
	f:SetPoint("BOTTOMRIGHT", -3, 4)
	f:SetFrameLevel(math.max(0, tab:GetFrameLevel() - 1))
	f.fontSize = fontSize
	f.tex = f:CreateTexture(nil, "BACKGROUND", nil, -8)
	f.tex:SetAllPoints()
	ns.CreateBackdrop(f, 0)
	if safe then safeTabFlats[tab] = f else tab.SUIFlat = f end
	-- tab-system tabs (Professions, Housing, Talents) report selection through SetTabSelected
	if tab.SetTabSelected then hooksecurefunc(tab, "SetTabSelected", function(self, selected) PaintTab(self, selected) end) end
	-- minimal tabs (SettingsPanel Game / AddOns) report selection through SetSelected
	if tab.SetSelected then hooksecurefunc(tab, "SetSelected", function(self, selected) PaintTab(self, selected) end) end
	-- side tabs report it through SetChecked
	if sideTab and tab.SetChecked then hooksecurefunc(tab, "SetChecked", function(self, checked) PaintTab(self, checked) end) end
	local selected = tab.isSelected
		or (tab.IsSelected and tab:IsSelected())
		or (tab.GetID and PanelTemplates_GetSelectedTab and tab:GetParent()
			and PanelTemplates_GetSelectedTab(tab:GetParent()) == tab:GetID())
	PaintTab(tab, selected and true or false)
end

---------------------------------------------------------------------------
-- Title bars: a slightly darker band across the top with a thin accent line under it, and the
-- window name in the Stinkie UI font, centered on the whole window (Blizzard leaves room for the
-- portrait, which is hidden here, so its title sat off center).
---------------------------------------------------------------------------
local BAND_H = 26

local function TitleBand(frame, height, top, safe)
	local skin = safe and safeBackdrops[frame] or (not safe and frame.SUISkin)
	if not skin then return end
	if not skin.band then
		skin.band = skin:CreateTexture(nil, "BACKGROUND", nil, -7)
		skin.line = skin:CreateTexture(nil, "BACKGROUND", nil, -6)
	end
	skin.band:ClearAllPoints()
	skin.band:SetPoint("TOPLEFT", skin, "TOPLEFT", 0, top or 0)
	skin.band:SetPoint("TOPRIGHT", skin, "TOPRIGHT", 0, top or 0)
	skin.band:SetHeight(height)
	local pd = ns.BRAND.plumDark
	skin.band:SetColorTexture(pd[1], pd[2], pd[3], 0.94)
	skin.line:ClearAllPoints()
	skin.line:SetPoint("TOPLEFT", skin.band, "BOTTOMLEFT")
	skin.line:SetPoint("TOPRIGHT", skin.band, "BOTTOMRIGHT")
	skin.line:SetHeight(1)
	skin.line:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.85)
end

local function StyleTitle(fs, size)
	if not fs then return end
	ns.SetFont(fs, size or 15, "OUTLINE")
	local c = ns.BRAND.cream
	fs:SetTextColor(c[1], c[2], c[3])
	fs:SetShadowOffset(0, 0)
end

local function SkinTitle(frame, safe, centerTitle)
	local tc = frame.TitleContainer
	if not tc then return end
	if not safe or centerTitle then
		tc:ClearAllPoints()
		tc:SetPoint("TOPLEFT", frame, "TOPLEFT", 28, -1)
		tc:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -28, -1)
		tc:SetHeight(24)
		if tc.TitleText and tc.TitleText.SetJustifyH then tc.TitleText:SetJustifyH("CENTER") end
	end
	StyleTitle(tc.TitleText, 15)
	TitleBand(frame, BAND_H, 0, safe)
end

-- Achievements: sleek single-row Stinkie header band (title left, gold points pill + close
-- button right). Re-anchors AchievementFrame.Header to the exact header band so dragging works
-- across the entire bar and never hangs into empty air above the window.
-- On the Statistics tab it shows "Statistics" and hides the points pill.
local ACH_RISE, ACH_BAND = 34, 34
local SkinAchievementCards

local function AchievementTitleForTab()
	local frame = _G.AchievementFrame
	local h = frame and frame.Header
	if not (h and h.Title and frame.SUISkin) then return end
	local tab = PanelTemplates_GetSelectedTab and PanelTemplates_GetSelectedTab(frame)
	local stats = tab == 3
	if stats then
		h.SUIBlizzTitle = h.SUIBlizzTitle or h.Title:GetText()
		h.Title:SetText(STATISTICS or "Statistics")
	elseif h.SUIStatsShown and h.SUIBlizzTitle then
		h.Title:SetText(h.SUIBlizzTitle)
	end
	if not stats then h.SUIBlizzTitle = nil end
	h.SUIStatsShown = stats
	if h.Points then h.Points:SetShown(not stats) end
	if h.Shield then h.Shield:SetShown(not stats) end
	local pill = frame.SUISkin.achPill
	if pill then
		pill:SetShown(not stats)
		if not stats and h.Points then
			local w = (h.Points.GetStringWidth and h.Points:GetStringWidth() or 48)
			if issecret(w) or type(w) ~= "number" or w <= 0 then w = 48 end
			pill:SetWidth(math.max(76, math.floor(w + 34)))
		end
	end
	-- AchievementFrame_UpdateTabs shifts tab.Text down (-5 / -3) after PanelTemplates_Tab_OnClick;
	-- snap all three tab labels back to the center of our flat tab boxes.
	for i = 1, 3 do
		local tab = _G["AchievementFrameTab" .. i]
		if tab and tab.SUIFlat then CenterTabText(tab, tab.SUIFlat) end
	end
end
SK.AchievementTitleForTab = AchievementTitleForTab

local function HideBackdropEdges(f)
	if not f then return end
	Hide(f.NineSlice)
	for _, k in ipairs({
		"TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
		"TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "Center",
	}) do
		Hide(f[k])
	end
end

local function SkinAchievementHeader(frame)
	local h = frame.Header
	if not h then return end
	for _, k in ipairs({ "Left", "Right", "PointBorder", "RightDDLInset" }) do Hide(h[k]) end
	if h.Shield then h.Shield:SetAlpha(1) end
	local skin = frame.SUISkin
	skin:ClearAllPoints()
	skin:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, ACH_RISE)
	skin:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	TitleBand(frame, ACH_BAND)

	-- Match Header's hitbox to the exact header band so dragging works everywhere on the bar
	h:ClearAllPoints()
	h:SetPoint("TOPLEFT", skin, "TOPLEFT", 0, 0)
	h:SetPoint("BOTTOMRIGHT", skin, "TOPRIGHT", 0, -ACH_BAND)
	h:SetFrameLevel(frame:GetFrameLevel() + 2)
	h:EnableMouse(true)

	-- Move the close button neatly into the top-right corner of the header band
	local close = _G.AchievementFrameCloseButton
	if close then
		close:ClearAllPoints()
		close:SetPoint("RIGHT", h, "RIGHT", -4, 0)
		close:SetFrameLevel(h:GetFrameLevel() + 4)
	end

	if h.Title then
		h.Title:ClearAllPoints()
		h.Title:SetPoint("CENTER", h, "CENTER", 0, 0)
		h.Title:SetWidth(420)
		h.Title:SetJustifyH("CENTER")
		if h.Title.SetMaxLines then h.Title:SetMaxLines(1) end
		StyleTitle(h.Title, 15)
	end

	-- Flat gold-bordered points pill badge tucked beside the close button
	local pill = skin.achPill
	if not pill then
		pill = CreateFrame("Frame", nil, h)
		pill:SetHeight(22)
		pill.bg = pill:CreateTexture(nil, "BACKGROUND", nil, -1)
		pill.bg:SetAllPoints()
		pill.bg:SetColorTexture(1.00, 0.80, 0.22, 0.13)
		local px = ns.Pixel and ns.Pixel(pill) or 1
		pill.edges = {}
		for i = 1, 4 do pill.edges[i] = pill:CreateTexture(nil, "BORDER") end
		pill.edges[1]:SetPoint("TOPLEFT"); pill.edges[1]:SetPoint("TOPRIGHT"); pill.edges[1]:SetHeight(px)
		pill.edges[2]:SetPoint("BOTTOMLEFT"); pill.edges[2]:SetPoint("BOTTOMRIGHT"); pill.edges[2]:SetHeight(px)
		pill.edges[3]:SetPoint("TOPLEFT"); pill.edges[3]:SetPoint("BOTTOMLEFT"); pill.edges[3]:SetWidth(px)
		pill.edges[4]:SetPoint("TOPRIGHT"); pill.edges[4]:SetPoint("BOTTOMRIGHT"); pill.edges[4]:SetWidth(px)
		for i = 1, 4 do pill.edges[i]:SetColorTexture(1.00, 0.80, 0.22, 0.72) end
		skin.achPill = pill
	end
	pill:ClearAllPoints()
	if close then
		pill:SetPoint("RIGHT", close, "LEFT", -8, 0)
	else
		pill:SetPoint("RIGHT", h, "RIGHT", -14, 0)
	end
	if h.Shield then
		h.Shield:SetSize(16, 16)
		h.Shield:ClearAllPoints()
		h.Shield:SetPoint("RIGHT", pill, "RIGHT", -7, 0)
	end
	if h.Points then
		h.Points:ClearAllPoints()
		if h.Shield then
			h.Points:SetPoint("RIGHT", h.Shield, "LEFT", -5, 0)
		else
			h.Points:SetPoint("CENTER", pill, "CENTER", 0, 0)
		end
		StyleTitle(h.Points, 13)
		h.Points:SetTextColor(1.00, 0.86, 0.35)
	end

	-- Clean up inner chrome (filter strip streaks, medieval panel borders)
	if frame.HeaderDetails then Hide(frame.HeaderDetails.TopTileStreaks) end
	if frame.Categories then HideBackdropEdges(frame.Categories) end
	local achList = _G.AchievementFrameAchievements
	if achList then
		Hide(achList.Background)
		HideBackdropEdges(achList)
	end

	-- Wire WindowMover onto Header and HeaderDetails so the whole header bar drags smoothly
	if ns.WindowMover and ns.WindowMover.HookHandle then
		pcall(ns.WindowMover.HookHandle, h, frame, "AchievementFrame")
		if frame.HeaderDetails then pcall(ns.WindowMover.HookHandle, frame.HeaderDetails, frame, "AchievementFrame") end
	end

	if SkinAchievementCards then pcall(SkinAchievementCards, frame) end

	if not SK.achHooked then
		SK.achHooked = true
		if AchievementFrame_UpdateTabs then hooksecurefunc("AchievementFrame_UpdateTabs", function() AchievementTitleForTab() end) end
		if AchievementFrame_RefreshView then hooksecurefunc("AchievementFrame_RefreshView", function() AchievementTitleForTab() end) end
	end
	AchievementTitleForTab()
end

local safeFlatBtns = setmetatable({}, { __mode = "k" })
local safeInsetPanels = setmetatable({}, { __mode = "k" })
local gameMenuHooked = setmetatable({}, { __mode = "k" })

local function SkinFlatButton(b, fontSize, padY)
	if not b then return end
	for _, k in ipairs({ "Left", "Middle", "Center", "Right", "LeftActive", "MiddleActive", "CenterActive", "RightActive" }) do
		KeepHidden(b[k])
	end
	if b.GetNormalTexture then KeepHidden(b:GetNormalTexture()) end
	if b.GetPushedTexture then KeepHidden(b:GetPushedTexture()) end
	if b.GetHighlightTexture then KeepHidden(b:GetHighlightTexture()) end
	if b.GetDisabledTexture then KeepHidden(b:GetDisabledTexture()) end
	local st = safeFlatBtns[b]
	if not st then
		local py = padY or 0
		local fill = b:CreateTexture(nil, "BACKGROUND", nil, -6)
		fill:SetPoint("TOPLEFT", 1, -(1 + py))
		fill:SetPoint("BOTTOMRIGHT", -1, 1 + py)
		local px = ns.Pixel and ns.Pixel(b) or 1
		local edges = {}
		for i = 1, 4 do edges[i] = b:CreateTexture(nil, "BORDER") end
		edges[1]:SetPoint("TOPLEFT", 0, -py); edges[1]:SetPoint("TOPRIGHT", 0, -py); edges[1]:SetHeight(px)
		edges[2]:SetPoint("BOTTOMLEFT", 0, py); edges[2]:SetPoint("BOTTOMRIGHT", 0, py); edges[2]:SetHeight(px)
		edges[3]:SetPoint("TOPLEFT", 0, -py); edges[3]:SetPoint("BOTTOMLEFT", 0, py); edges[3]:SetWidth(px)
		edges[4]:SetPoint("TOPRIGHT", 0, -py); edges[4]:SetPoint("BOTTOMRIGHT", 0, py); edges[4]:SetWidth(px)
		local function paint(self, over)
			local s = safeFlatBtns[self]
			if not s then return end
			local enabled = not self.IsEnabled or self:IsEnabled()
			if not enabled then
				s.fill:SetColorTexture(0.10, 0.09, 0.08, 0.78)
				for i = 1, 4 do s.edges[i]:SetColorTexture(0.24, 0.22, 0.20, 0.75) end
			elseif over then
				local p = ns.BRAND.plum
				s.fill:SetColorTexture(p[1], p[2], p[3], 0.96)
				for i = 1, 4 do s.edges[i]:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.90) end
			else
				s.fill:SetColorTexture(0.14, 0.12, 0.11, 0.94)
				for i = 1, 4 do s.edges[i]:SetColorTexture(0.32, 0.30, 0.28, 0.92) end
			end
		end
		st = { fill = fill, edges = edges, paint = paint }
		safeFlatBtns[b] = st
		pcall(b.HookScript, b, "OnEnable", function(self) paint(self, false) end)
		pcall(b.HookScript, b, "OnDisable", function(self) paint(self, false) end)
	end
	-- MainMenuFrameMixin:AddButton calls SetScript("OnEnter", nil) on every InitButtons,
	-- so re-attach our hover hook whenever Blizzard replaced or cleared the handler.
	if b.HookScript then
		local curEnter = b.GetScript and b:GetScript("OnEnter") or false
		if not st.enterHooked or curEnter ~= st.lastEnter then
			b:HookScript("OnEnter", function(self) st.paint(self, true) end)
			st.enterHooked = true
			st.lastEnter = b.GetScript and b:GetScript("OnEnter") or false
		end
		local curLeave = b.GetScript and b:GetScript("OnLeave") or false
		if not st.leaveHooked or curLeave ~= st.lastLeave then
			b:HookScript("OnLeave", function(self) st.paint(self, false) end)
			st.leaveHooked = true
			st.lastLeave = b.GetScript and b:GetScript("OnLeave") or false
		end
	end
	st.paint(b, false)
	local fs = b.Text or (b.GetFontString and b:GetFontString())
	if fs then
		ns.SetFont(fs, fontSize or 13)
		local cr = ns.BRAND.cream
		fs:SetTextColor(cr[1], cr[2], cr[3])
	end
	if b.SetPushedTextOffset then b:SetPushedTextOffset(0, 0) end
end

local function SkinInsetPanel(sub)
	if not sub or safeInsetPanels[sub] then return end
	local bg = CreateFrame("Frame", nil, sub)
	bg:SetPoint("TOPLEFT", -4, 4)
	bg:SetPoint("BOTTOMRIGHT", 4, -4)
	bg:SetFrameLevel(math.max(0, (sub:GetFrameLevel() or 1) - 1))
	local tex = bg:CreateTexture(nil, "BACKGROUND", nil, -8)
	tex:SetAllPoints()
	tex:SetColorTexture(0.06, 0.06, 0.07, 0.55)
	ns.CreateBackdrop(bg, 0)
	ns.SetBorderColor(bg, 0.26, 0.24, 0.22, 0.85)
	safeInsetPanels[sub] = bg
end

local groupLootHooked = setmetatable({}, { __mode = "k" })

-- Keeps Group Loot Roll buttons (Need dice, Transmog, Disenchant, Greed, Pass) cleanly
-- right-aligned on the right side of the toast, with the item name between the icon and buttons.
function SK.LayoutGroupLoot(frame)
	if not frame then return end
	if frame.IconFrame then
		frame.IconFrame:ClearAllPoints()
		frame.IconFrame:SetPoint("LEFT", frame, "LEFT", 8, 4)
		if frame.IconFrame.Icon then ns.ZoomIcon(frame.IconFrame.Icon) end
		if frame.IconFrame.Border then Hide(frame.IconFrame.Border) end
	end
	local checkShown = frame.IsShown and frame:IsShown()
	local btns = {}
	for _, k in ipairs({ "PassButton", "GreedButton", "DisenchantButton", "TransmogButton", "NeedButton" }) do
		local b = frame[k]
		if b and (not checkShown or not b.IsShown or b:IsShown()) then
			btns[#btns + 1] = b
		end
	end
	local leftmost
	for i, b in ipairs(btns) do
		b:SetSize(24, 24)
		b:ClearAllPoints()
		if i == 1 then
			b:SetPoint("RIGHT", frame, "RIGHT", -8, 4)
		else
			b:SetPoint("RIGHT", btns[i - 1], "LEFT", -3, 0)
		end
		leftmost = b
	end
	if frame.Name then
		frame.Name:ClearAllPoints()
		if frame.IconFrame then
			frame.Name:SetPoint("LEFT", frame.IconFrame, "RIGHT", 8, 0)
		else
			frame.Name:SetPoint("LEFT", frame, "LEFT", 52, 4)
		end
		if leftmost then
			frame.Name:SetPoint("RIGHT", leftmost, "LEFT", -8, 0)
		else
			frame.Name:SetPoint("RIGHT", frame, "RIGHT", -8, 4)
		end
		if frame.Name.SetJustifyH then frame.Name:SetJustifyH("LEFT") end
		if frame.Name.SetWordWrap then frame.Name:SetWordWrap(false) end
	end
	if frame.Timer then
		frame.Timer:ClearAllPoints()
		frame.Timer:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 6, 4)
		frame.Timer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 4)
		frame.Timer:SetHeight(6)
		if frame.Timer.SetStatusBarTexture then frame.Timer:SetStatusBarTexture(ns.TEXTURE) end
		if frame.Timer.Background then Hide(frame.Timer.Background) end
	end
end

local function SkinGameMenuButtons(frame)
	if frame.buttonPool and frame.buttonPool.EnumerateActive then
		for b in frame.buttonPool:EnumerateActive() do
			pcall(SkinFlatButton, b, 13, 3)
		end
	end
	for _, n in ipairs({
		"GameMenuButtonHelp", "GameMenuButtonStore", "GameMenuButtonWhatsNew",
		"GameMenuButtonOptions", "GameMenuButtonSettings", "GameMenuButtonUIOptions",
		"GameMenuButtonKeybindings", "GameMenuButtonMacros", "GameMenuButtonAddons",
		"GameMenuButtonLogout", "GameMenuButtonQuit", "GameMenuButtonContinue",
		"GameMenuButtonEditMode", "GameMenuButtonSupport",
	}) do
		if _G[n] then pcall(SkinFlatButton, _G[n], 13, 3) end
	end
end

-- Protected window skins (bags, world map, talents & spellbook, game menu, options).
-- Never writes any field onto Blizzard frames, never re-anchors protected containers,
-- and never touches item / spell / talent buttons or map pins. Runs out of combat.
local function CenterBagTitle(frame)
	local tc = frame and frame.TitleContainer
	if not tc then return end
	local isCombined = (frame == _G.ContainerFrameCombinedBags)
	local leftPad = isCombined and 26 or 6
	local rightPad = -26 -- reserve the close X button area on the right
	tc:ClearAllPoints()
	tc:SetPoint("TOPLEFT", frame, "TOPLEFT", leftPad, -1)
	tc:SetPoint("TOPRIGHT", frame, "TOPRIGHT", rightPad, -1)
	tc:SetHeight(24)
	if tc.TitleText then
		tc.TitleText:ClearAllPoints()
		tc.TitleText:SetPoint("LEFT", tc, "LEFT", 0, 0)
		tc.TitleText:SetPoint("RIGHT", tc, "RIGHT", 0, 0)
		if tc.TitleText.SetJustifyH then tc.TitleText:SetJustifyH("CENTER") end
		if tc.TitleText.SetWordWrap then tc.TitleText:SetWordWrap(false) end
	end
end
SK.CenterBagTitle = CenterBagTitle

local function SkinSafeFrame(frame, kind, alpha)
	if not frame then return false end
	if kind == "bag" then
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		if frame.Bg then
			Hide(frame.Bg.TopSection)
			Hide(frame.Bg.BottomLeft)
			Hide(frame.Bg.BottomRight)
			Hide(frame.Bg.BottomEdge)
			Strip(frame.Bg)
		end
		Hide(frame.TopTileStreaks)
		Hide(frame.Background)
		Hide(frame.PortraitContainer)
		Hide(frame.PortraitButton)
		Hide(frame.portrait)
		Hide(frame.FilterIcon)
		Backdrop(frame, alpha, true)
		SkinTitle(frame, true)
		CenterBagTitle(frame)
		if SK.UpdateBagInfo then pcall(SK.UpdateBagInfo, frame) end
		safeSkinned[frame] = true
		return true
	elseif kind == "map" then
		local bf = frame.BorderFrame
		if bf then
			Hide(bf.NineSlice)
			Hide(bf.Bg)
			Hide(bf.TopTileStreaks)
			Hide(bf.TitleBg)
			Hide(bf.PortraitContainer)
			Hide(bf.portrait)
			Strip(bf)
		end
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		Hide(frame.TopTileStreaks)
		if frame.NavBar then
			Hide(frame.NavBar.overlay)
			for _, k in ipairs({ "InsetBorderBottom", "InsetBorderLeft", "InsetBorderRight", "InsetBorderBottomLeft", "InsetBorderBottomRight" }) do
				Hide(frame.NavBar[k])
			end
		end
		local qm = frame.QuestLog or _G.QuestMapFrame
		if qm then
			Hide(qm.Background)
			if qm.BorderFrame then Hide(qm.BorderFrame.NineSlice); Hide(qm.BorderFrame.Bg) end
		end
		-- Parent to WorldMapFrame itself (not BorderFrame, which sits above the map canvas)
		-- and keep it at level 0 so the map canvas always renders brightly on top.
		local bd = Backdrop(frame, alpha, true, frame)
		bd:SetFrameLevel(0)
		local tc = (bf and bf.TitleContainer) or frame.TitleContainer
		if tc and tc.TitleText then StyleTitle(tc.TitleText, 15) end
		if bf and bf.TitleText then StyleTitle(bf.TitleText, 15) end
		TitleBand(frame, BAND_H, 0, true)
		local mmf = (bf and bf.MaximizeMinimizeFrame) or frame.MaximizeMinimizeFrame
		if mmf and ns.SkinArrowButton then
			if mmf.MaximizeButton then
				local ok, err = pcall(ns.SkinArrowButton, mmf.MaximizeButton, "upright")
				if not ok then ns.Error(err) end
			end
			if mmf.MinimizeButton then
				local ok, err = pcall(ns.SkinArrowButton, mmf.MinimizeButton, "downleft")
				if not ok then ns.Error(err) end
			end
		end
		safeSkinned[frame] = true
		return true
	elseif kind == "talents" then
		if frame == _G.HeroTalentsSelectionDialog then
			KeepHidden(frame.Border)
			if frame.Border then
				KeepHidden(frame.Border.Bg)
				KeepHidden(frame.Border.Center)
				KeepHidden(frame.Border.NineSlice)
				KeepHiddenRegions(frame.Border)
			end
			KeepHidden(frame.NineSlice)
			if frame.NineSlice then KeepHiddenRegions(frame.NineSlice) end
			KeepHidden(frame.Bg)
			KeepHidden(frame.BG)
			KeepHidden(frame.Background)
			KeepHidden(frame.Shadow)
			Hide(frame.TopTileStreaks)
			Hide(frame.PortraitContainer)
			Hide(frame.portrait)
			for _, piece in ipairs(NINE_SLICE_PIECES) do KeepHidden(frame[piece]) end
			local bd = Backdrop(frame, alpha, true)
			ns.SetBorderColor(bd, 0.30, 0.28, 0.26, 0.95)
			if frame.TitleContainer then
				SkinTitle(frame, true)
			else
				TitleBand(frame, 2, 0, true)
			end
			safeSkinned[frame] = true
			return true
		end
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		Hide(frame.TopTileStreaks)
		Hide(frame.Background)
		Hide(frame.PortraitContainer)
		Hide(frame.portrait)
		Backdrop(frame, alpha, true)
		SkinTitle(frame, true)
		if frame.TabSystem and frame.TabSystem.tabs then
			for _, tab in ipairs(frame.TabSystem.tabs) do SkinTab(tab, true, 12) end
		end
		safeSkinned[frame] = true
		return true
	elseif kind == "bank" then
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		Hide(frame.TopTileStreaks)
		Hide(frame.Background)
		Hide(frame.PortraitContainer)
		Hide(frame.portrait)
		Hide(_G.BankFrameMoneyFrameInset)
		if _G.BankFrameMoneyFrameInset then Hide(_G.BankFrameMoneyFrameInset.NineSlice); Hide(_G.BankFrameMoneyFrameInset.Bg) end
		local bp = frame.BankPanel or _G.BankPanel
		if bp then
			Hide(bp.NineSlice)
			Hide(bp.Bg)
			Hide(bp.Background)
			Hide(bp.EdgeShadows)
			if bp.MoneyFrame then Hide(bp.MoneyFrame.Border) end
		end
		Backdrop(frame, alpha, true)
		SkinTitle(frame, true)
		if frame.TabSystem and frame.TabSystem.tabs then
			for _, tab in ipairs(frame.TabSystem.tabs) do SkinTab(tab, true) end
		end
		for i = 1, 4 do
			local tab = _G["BankFrameTab" .. i]
			if tab then SkinTab(tab, true) end
		end
		safeSkinned[frame] = true
		return true
	elseif kind == "transmog" then
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		Hide(frame.TopTileStreaks)
		Hide(frame.Background)
		Hide(frame.PortraitContainer)
		Hide(frame.portrait)
		for _, key in ipairs({ "Inset", "LeftInset", "RightInset" }) do
			local inset = frame[key]
			if inset then Hide(inset.NineSlice); Hide(inset.Bg) end
		end
		Backdrop(frame, alpha, true)
		SkinTitle(frame, true)
		if frame.TabSystem and frame.TabSystem.tabs then
			for _, tab in ipairs(frame.TabSystem.tabs) do SkinTab(tab, true) end
		end
		safeSkinned[frame] = true
		return true
	elseif kind == "auctionHouse" or kind == "craftingOrders" then
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		Hide(frame.TopTileStreaks)
		Hide(frame.Background)
		Hide(frame.PortraitContainer)
		Hide(frame.portrait)
		Hide(frame.MoneyFrameBorder)
		if frame.MoneyFrameInset then Hide(frame.MoneyFrameInset.NineSlice); Hide(frame.MoneyFrameInset.Bg) end
		if frame.CategoriesList then Hide(frame.CategoriesList.Background) end
		if frame.BrowseResultsFrame and frame.BrowseResultsFrame.ItemList then
			Hide(frame.BrowseResultsFrame.ItemList.NineSlice)
			Hide(frame.BrowseResultsFrame.ItemList.Background)
		end
		if frame.ItemSellFrame then Hide(frame.ItemSellFrame.NineSlice) end
		if frame.CommoditiesSellFrame then Hide(frame.CommoditiesSellFrame.NineSlice) end
		if frame.AuctionsFrame and frame.AuctionsFrame.SummaryList then Hide(frame.AuctionsFrame.SummaryList.NineSlice) end
		Backdrop(frame, alpha, true)
		SkinTitle(frame, true)
		if frame.Tabs then
			for _, tab in ipairs(frame.Tabs) do SkinTab(tab, true) end
		end
		if frame.TabSystem and frame.TabSystem.tabs then
			for _, tab in ipairs(frame.TabSystem.tabs) do SkinTab(tab, true) end
		end
		safeSkinned[frame] = true
		return true
	elseif kind == "panel" or kind == "dressingRoom" then
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		Hide(frame.TopTileStreaks)
		Hide(frame.Background)
		Hide(frame.PortraitContainer)
		Hide(frame.portrait)
		for _, key in ipairs({ "Inset", "LeftInset", "RightInset" }) do
			local inset = frame[key]
			if inset then Hide(inset.NineSlice); Hide(inset.Bg) end
		end
		local bd = Backdrop(frame, alpha, true)
		if kind == "dressingRoom" then bd:SetFrameLevel(0) end
		SkinTitle(frame, true, true)
		safeSkinned[frame] = true
		return true
	elseif kind == "gossip" then
		-- Skin outer frame & title bar while leaving the inner parchment readable for dark NPC text
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		Hide(frame.TopTileStreaks)
		Hide(frame.PortraitContainer)
		Hide(frame.portrait)
		Backdrop(frame, alpha, true)
		SkinTitle(frame, true, true)
		safeSkinned[frame] = true
		return true
	elseif kind == "trade" then
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		Hide(frame.TopTileStreaks)
		Hide(frame.Background)
		Hide(frame.PortraitContainer)
		Hide(frame.portrait)
		Hide(_G.TradeFramePlayerPortrait)
		Hide(_G.TradeFrameRecipientPortrait)
		for _, n in ipairs({ "TradeRecipientItemsInset", "TradePlayerItemsInset", "TradePlayerInputMoneyInset",
			"TradeRecipientMoneyInset", "TradePlayerEnchantInset", "TradeRecipientEnchantInset" }) do
			local f = _G[n]
			if f then Hide(f.NineSlice); Hide(f.Bg) end
		end
		Backdrop(frame, alpha, true)
		SkinTitle(frame, true, true)
		safeSkinned[frame] = true
		return true
	elseif kind == "groupLoot" then
		Hide(frame.Border)
		Hide(frame.Background)
		Hide(frame.NameFrame)
		Hide(frame.Decoration)
		Hide(frame.Corner)
		local bd = Backdrop(frame, alpha, true)
		bd:SetFrameLevel(math.max(0, (frame:GetFrameLevel() or 1) - 1))
		TitleBand(frame, 2, 0, true)
		SK.LayoutGroupLoot(frame)
		if not groupLootHooked[frame] then
			groupLootHooked[frame] = true
			if frame.HookScript then
				frame:HookScript("OnShow", function(self)
					if not (cfg().enabled and cfg().groupLoot) then return end
					pcall(SK.LayoutGroupLoot, self)
					if C_Timer and C_Timer.After then
						C_Timer.After(0, function()
							if self:IsShown() and cfg().enabled and cfg().groupLoot then pcall(SK.LayoutGroupLoot, self) end
						end)
					end
				end)
			end
		end
		safeSkinned[frame] = true
		return true
	elseif kind == "flightMap" then
		local bf = frame.BorderFrame
		if bf then
			Hide(bf.NineSlice)
			Hide(bf.Bg)
			Hide(bf.TopTileStreaks)
			Hide(bf.TitleBg)
			Hide(bf.PortraitContainer)
			Hide(bf.portrait)
			Strip(bf)
		end
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		Hide(frame.TopTileStreaks)
		Hide(frame.PortraitContainer)
		Hide(frame.portrait)
		-- Level 0 on frame itself so the flight map / taxi canvas renders brightly on top
		local bd = Backdrop(frame, alpha, true, frame)
		bd:SetFrameLevel(0)
		local tc = (bf and bf.TitleContainer) or frame.TitleContainer
		if tc and tc.TitleText then StyleTitle(tc.TitleText, 15) end
		if bf and bf.TitleText then StyleTitle(bf.TitleText, 15) end
		TitleBand(frame, BAND_H, 0, true)
		local mmf = (bf and bf.MaximizeMinimizeFrame) or frame.MaximizeMinimizeFrame
		if mmf and ns.SkinArrowButton then
			if mmf.MaximizeButton then
				local ok, err = pcall(ns.SkinArrowButton, mmf.MaximizeButton, "upright")
				if not ok then ns.Error(err) end
			end
			if mmf.MinimizeButton then
				local ok, err = pcall(ns.SkinArrowButton, mmf.MinimizeButton, "downleft")
				if not ok then ns.Error(err) end
			end
		end
		safeSkinned[frame] = true
		return true
	elseif kind == "calendar" then
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		Hide(frame.TopTileStreaks)
		Hide(frame.Background)
		for _, part in ipairs({ "TopLeftTexture", "TopMiddleTexture", "TopRightTexture",
			"LeftTopTexture", "LeftMiddleTexture", "LeftBottomTexture",
			"RightTopTexture", "RightMiddleTexture", "RightBottomTexture",
			"BottomLeftTexture", "BottomMiddleTexture", "BottomRightTexture" }) do
			Hide(_G["CalendarFrame" .. part])
		end
		local bd = Backdrop(frame, alpha, true, frame)
		bd:SetFrameLevel(0)
		TitleBand(frame, BAND_H, 0, true)
		safeSkinned[frame] = true
		return true
	elseif kind == "macros" then
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		Hide(frame.TopTileStreaks)
		Hide(frame.Background)
		KeepHidden(frame.PortraitContainer)
		KeepHidden(frame.portrait)
		KeepHidden(_G.MacroFramePortrait)
		if frame.Inset then Hide(frame.Inset.NineSlice); Hide(frame.Inset.Bg) end
		if _G.MacroFrameTextBackground then Hide(_G.MacroFrameTextBackground.NineSlice); Hide(_G.MacroFrameTextBackground.Bg) end
		Backdrop(frame, alpha, true)
		SkinTitle(frame, true, true)
		for i = 1, 2 do
			local tab = _G["MacroFrameTab" .. i]
			if tab then
				SkinTab(tab, true)
				if not safeHooked[tab] and tab.HookScript then
					safeHooked[tab] = true
					tab:HookScript("OnClick", function()
						C_Timer.After(0, function()
							local sel = (PanelTemplates_GetSelectedTab and PanelTemplates_GetSelectedTab(frame)) or frame.selectedTab or i
							for j = 1, 2 do
								local t = _G["MacroFrameTab" .. j]
								if t then PaintTab(t, sel == j) end
							end
						end)
					end)
				end
			end
		end
		safeSkinned[frame] = true
		return true
	elseif kind == "popup" then
		local target = frame
		if frame == _G.ReadyCheckFrame then
			Hide(_G.ReadyCheckPortrait)
			local lf = _G.ReadyCheckListenerFrame
			if lf then
				Hide(lf.NineSlice)
				Hide(lf.Bg)
				Hide(lf.Background)
				Strip(lf)
				-- Without the left portrait, Blizzard's title, message, and buttons sit ~18px right of center.
				if lf.TitleContainer then
					lf.TitleContainer:ClearAllPoints()
					lf.TitleContainer:SetPoint("TOPLEFT", lf, "TOPLEFT", 12, -1)
					lf.TitleContainer:SetPoint("TOPRIGHT", lf, "TOPRIGHT", -12, -1)
				end
				if _G.ReadyCheckFrameText then
					_G.ReadyCheckFrameText:ClearAllPoints()
					_G.ReadyCheckFrameText:SetPoint("TOP", lf, "TOP", 0, -37)
				end
				if _G.ReadyCheckFrameYesButton then
					_G.ReadyCheckFrameYesButton:ClearAllPoints()
					_G.ReadyCheckFrameYesButton:SetPoint("BOTTOMRIGHT", lf, "BOTTOM", -6, 16)
				end
				if _G.ReadyCheckFrameNoButton then
					_G.ReadyCheckFrameNoButton:ClearAllPoints()
					_G.ReadyCheckFrameNoButton:SetPoint("BOTTOMLEFT", lf, "BOTTOM", 6, 16)
				end
				target = lf
			end
		else
			Hide(frame.Border)
			Hide(frame.BG)
			Hide(frame.Bg)
			Hide(frame.NineSlice)
		end
		Backdrop(frame, alpha, true, target)
		TitleBand(frame, 2, 0, true)
		safeSkinned[frame] = true
		return true
	elseif kind == "gameMenu" then
		KeepHidden(frame.Border)
		HideBackdropEdges(frame.Border)
		KeepHidden(frame.Bg)
		KeepHidden(frame.NineSlice)
		HideBackdropEdges(frame.NineSlice)
		if frame.Header then
			for _, k in ipairs({ "LeftBG", "CenterBG", "RightBG" }) do KeepHidden(frame.Header[k]) end
			for _, r in ipairs({ frame.Header:GetRegions() }) do
				if r:IsObjectType("Texture") then KeepHidden(r) end
			end
			if frame.Header.Text then
				frame.Header.Text:ClearAllPoints()
				frame.Header.Text:SetPoint("TOP", frame, "TOP", 0, -7)
				StyleTitle(frame.Header.Text, 15)
			end
		end
		local bd = Backdrop(frame, alpha, true)
		bd.ignoreInLayout = true
		ns.SetBorderColor(bd, 0.30, 0.28, 0.26, 0.95)
		TitleBand(frame, 30, 0, true)
		SkinGameMenuButtons(frame)
		if not gameMenuHooked[frame] then
			gameMenuHooked[frame] = true
			if frame.InitButtons then
				hooksecurefunc(frame, "InitButtons", function(self) pcall(SkinGameMenuButtons, self) end)
			end
		end
		safeSkinned[frame] = true
		return true
	elseif kind == "settings" then
		KeepHidden(frame.Bg)
		if frame.NineSlice then
			for _, k in ipairs({
				"TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
				"TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "Center",
			}) do KeepHidden(frame.NineSlice[k]) end
			if frame.NineSlice.Text then
				frame.NineSlice.Text:ClearAllPoints()
				frame.NineSlice.Text:SetPoint("TOP", frame, "TOP", 0, -5)
				StyleTitle(frame.NineSlice.Text, 15)
			end
		end
		for _, r in ipairs({ frame:GetRegions() }) do
			if r:IsObjectType("Texture") then KeepHidden(r) end
		end
		local bd = Backdrop(frame, alpha, true)
		ns.SetBorderColor(bd, 0.30, 0.28, 0.26, 0.95)
		TitleBand(frame, BAND_H, 0, true)
		if frame.GameTab then
			frame.GameTab:ClearAllPoints()
			frame.GameTab:SetPoint("TOPLEFT", frame, "TOPLEFT", 32, -33)
			frame.GameTab:SetHeight(28)
			SkinTab(frame.GameTab, true)
		end
		if frame.AddOnsTab then
			frame.AddOnsTab:SetHeight(28)
			SkinTab(frame.AddOnsTab, true)
		end
		if frame.CloseButton then SkinFlatButton(frame.CloseButton, 12) end
		if frame.ApplyButton then SkinFlatButton(frame.ApplyButton, 12) end
		local defBtn = frame.Container and frame.Container.SettingsList
			and frame.Container.SettingsList.Header and frame.Container.SettingsList.Header.DefaultsButton
		if defBtn then SkinFlatButton(defBtn, 12) end
		if frame.CategoryList then SkinInsetPanel(frame.CategoryList) end
		if frame.Container then SkinInsetPanel(frame.Container) end
		safeSkinned[frame] = true
		return true
	elseif kind == "addonList" then
		KeepHidden(frame.NineSlice)
		HideBackdropEdges(frame.NineSlice)
		KeepHidden(frame.Bg)
		KeepHidden(frame.TopTileStreaks)
		KeepHidden(frame.PortraitContainer)
		KeepHidden(frame.portrait)
		if frame.Inset then
			KeepHidden(frame.Inset.NineSlice)
			KeepHidden(frame.Inset.Bg)
		end
		KeepHiddenRegions(frame)
		local bd = Backdrop(frame, alpha, true)
		ns.SetBorderColor(bd, 0.30, 0.28, 0.26, 0.95)
		SkinTitle(frame, true, true)
		for _, k in ipairs({ "EnableAllButton", "DisableAllButton", "OkayButton", "CancelButton" }) do
			local b = frame[k] or _G["AddonList" .. k]
			if b then SkinFlatButton(b, 12) end
		end
		if frame.ScrollBox then SkinInsetPanel(frame.ScrollBox) end
		safeSkinned[frame] = true
		return true
	elseif kind == "helpFrame" then
		KeepHidden(frame.NineSlice)
		HideBackdropEdges(frame.NineSlice)
		KeepHidden(frame.Bg)
		KeepHidden(frame.TopTileStreaks)
		KeepHidden(frame.PortraitContainer)
		KeepHidden(frame.portrait)
		if frame.Browser then
			if frame.Browser.BrowserInset then
				KeepHidden(frame.Browser.BrowserInset.NineSlice)
				KeepHidden(frame.Browser.BrowserInset.Bg)
			end
			frame.Browser:ClearAllPoints()
			frame.Browser:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -(BAND_H + 2))
			frame.Browser:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 6)
		end
		local bd = Backdrop(frame, alpha, true)
		ns.SetBorderColor(bd, 0.30, 0.28, 0.26, 0.95)
		SkinTitle(frame, true, true)
		safeSkinned[frame] = true
		return true
	elseif kind == "raidManager" then
		KeepHidden(frame.NineSlice)
		HideBackdropEdges(frame.NineSlice)
		KeepHidden(frame.Bg)
		KeepHidden(frame.Background)
		for _, k in ipairs({
			"BorderTopLeft", "BorderTop", "BorderTopRight",
			"BorderBottomLeft", "BorderBottom", "BorderBottomRight", "BorderRight",
		}) do
			KeepHidden(frame[k] or _G["CompactRaidFrameManager" .. k])
		end
		KeepHiddenRegions(frame)
		local bd = Backdrop(frame, alpha, true)
		ns.SetBorderColor(bd, 0.30, 0.28, 0.26, 0.95)
		TitleBand(frame, 20, 0, true)
		local df = frame.displayFrame or _G.CompactRaidFrameManagerDisplayFrame
		if df then
			KeepHidden(df.Background)
			KeepHidden(df.Border)
			KeepHidden(df.HeaderBackground)
			KeepHidden(df.HeaderDoodad)
			KeepHiddenRegions(df)
			local hdrLabel = df.label or _G.CompactRaidFrameManagerDisplayFrameHeaderLabel
			if hdrLabel and hdrLabel.SetFont then StyleTitle(hdrLabel, 12) end
			local btnNames = {
				"ReadyCheckButton", "RolePollButton", "CountdownButton", "ConvertToRaid",
				"HiddenModeToggle", "LockedModeToggle", "RestrictPingsButton",
			}
			for _, bn in ipairs(btnNames) do
				local b = df[bn] or _G["CompactRaidFrameManagerDisplayFrame" .. bn]
					or (df.leaderOptions and (df.leaderOptions[bn] or _G["CompactRaidFrameManagerDisplayFrameLeaderOptions" .. bn]))
					or (df.filterOptions and df.filterOptions[bn])
				if b and not (b.IsProtected and b:IsProtected() and InCombatLockdown()) then
					pcall(SkinFlatButton, b, 11)
				end
			end
			if df.leaderOptions then
				KeepHiddenRegions(df.leaderOptions)
				for _, bn in ipairs({ "InitiateReadyCheck", "InitiateRolePoll", "Countdown", "RaidWorldMarkerButton" }) do
					local b = df.leaderOptions[bn] or _G["CompactRaidFrameManagerDisplayFrameLeaderOptions" .. bn]
					if b and not (b.IsProtected and b:IsProtected() and InCombatLockdown()) then
						pcall(SkinFlatButton, b, 11)
					end
				end
			end
			if df.filterOptions then
				KeepHiddenRegions(df.filterOptions)
				for i = 1, 8 do
					local gb = _G["CompactRaidFrameManagerDisplayFrameFilterOptionsFilterGroup" .. i]
					if gb and not (gb.IsProtected and gb:IsProtected() and InCombatLockdown()) then
						pcall(SkinFlatButton, gb, 10)
					end
				end
				for _, rk in ipairs({ "Tank", "Healer", "Damager" }) do
					local rb = _G["CompactRaidFrameManagerDisplayFrameFilterOptionsFilterRole" .. rk]
					if rb and not (rb.IsProtected and rb:IsProtected() and InCombatLockdown()) then
						pcall(SkinFlatButton, rb, 10)
					end
				end
			end
		end
		local tb = frame.toggleButton or _G.CompactRaidFrameManagerToggleButton
		if tb then
			KeepHidden(tb.GetNormalTexture and tb:GetNormalTexture())
			KeepHidden(tb.GetPushedTexture and tb:GetPushedTexture())
			KeepHidden(tb.GetHighlightTexture and tb:GetHighlightTexture())
			KeepHidden(tb.GetDisabledTexture and tb:GetDisabledTexture())
			KeepHiddenRegions(tb)
			if not safeTabFlats[tb] then
				local tab = CreateFrame("Frame", nil, tb)
				tab:SetAllPoints()
				tab:SetFrameLevel(math.max(0, (tb:GetFrameLevel() or 1) + 1))
				local bg = tab:CreateTexture(nil, "BACKGROUND")
				bg:SetAllPoints()
				bg:SetColorTexture(0.11, 0.08, 0.10, 0.96)
				ns.CreateBackdrop(tab, 0)
				ns.SetBorderColor(tab, 0.43, 0.20, 0.26, 1)
				local arrow = tab:CreateFontString(nil, "OVERLAY")
				arrow:SetPoint("CENTER", 0, 0)
				ns.SetFont(arrow, 11, "OUTLINE")
				arrow:SetTextColor(0.95, 0.92, 0.84)
				arrow:SetText(frame.collapsed and ">" or "<")
				tab.bg, tab.arrow = bg, arrow
				safeTabFlats[tb] = tab
				tb:HookScript("OnEnter", function()
					bg:SetColorTexture(0.22, 0.12, 0.16, 0.98)
					ns.SetBorderColor(tab, 0.75, 0.80, 0.16, 1)
				end)
				tb:HookScript("OnLeave", function()
					bg:SetColorTexture(0.11, 0.08, 0.10, 0.96)
					ns.SetBorderColor(tab, 0.43, 0.20, 0.26, 1)
				end)
			end
			local tab = safeTabFlats[tb]
			if tab and tab.arrow then tab.arrow:SetText(frame.collapsed and ">" or "<") end
		end
		if not SK.raidMgrArrowHooked then
			SK.raidMgrArrowHooked = true
			local function SyncArrow(mgr)
				local b = mgr and (mgr.toggleButton or _G.CompactRaidFrameManagerToggleButton)
				local tab = b and safeTabFlats[b]
				if tab and tab.arrow then tab.arrow:SetText(mgr.collapsed and ">" or "<") end
			end
			if _G.CompactRaidFrameManager_Expand then
				hooksecurefunc("CompactRaidFrameManager_Expand", function(mgr) pcall(SyncArrow, mgr) end)
			end
			if _G.CompactRaidFrameManager_Collapse then
				hooksecurefunc("CompactRaidFrameManager_Collapse", function(mgr) pcall(SyncArrow, mgr) end)
			end
		end
		safeSkinned[frame] = true
		return true
	end
	return false
end

-- Professions Book (K): flat bordered cards per profession row, an accent divider between
-- Primary and Secondary professions, and crisp full-color flat icons for primary professions
-- (with a clean empty-slot placeholder when a primary slot isn't learned yet), replacing
-- Blizzard's grey parchment-embossed circles.
local function HasStatusBarChild(f)
	if not (f and f.GetChildren) then return false end
	for _, ch in ipairs({ f:GetChildren() }) do
		if ch.IsObjectType and ch:IsObjectType("StatusBar") then return true end
	end
	return false
end

local function RowTopOffset(frame, row)
	local fTop = frame and frame.GetTop and frame:GetTop()
	local rTop = row and row.GetTop and row:GetTop()
	if not (fTop and rTop) then return nil end
	local fScale = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
	local rScale = row.GetEffectiveScale and row:GetEffectiveScale() or fScale
	local dy = (rTop * rScale - fTop * fScale) / (fScale > 0 and fScale or 1)
	if dy <= -15 and dy >= -560 then return dy end
	return nil
end

local function FindProfessionRows(frame)
	local primaries, secondaries = {}, {}
	local seen = {}
	local function addPrimary(f)
		if f and not seen[f] then seen[f] = true; primaries[#primaries + 1] = f end
	end
	local function addSecondary(f)
		if f and not seen[f] then seen[f] = true; secondaries[#secondaries + 1] = f end
	end
	for i = 1, 2 do
		local n = "PrimaryProfession" .. i
		addPrimary((frame and frame[n]) or _G[n])
	end
	for i = 1, 4 do
		local n = "SecondaryProfession" .. i
		addSecondary((frame and frame[n]) or _G[n])
	end
	-- Dynamic scan: walks descendants (up to depth 5) looking for any frame that holds a
	-- profession StatusBar or missing-profession prompt, regardless of Blizzard's internal naming.
	if #primaries == 0 or #secondaries == 0 then
		local found = {}
		local skip = {
			[frame.SUISkin or false] = true,
			[frame.SUIProfCards or false] = true,
			[frame.NineSlice or false] = true,
			[frame.TitleContainer or false] = true,
			[frame.CloseButton or false] = true,
		}
		local function scan(parent, depth)
			if not (parent and parent.GetChildren) or depth > 5 then return end
			for _, child in ipairs({ parent:GetChildren() }) do
				if not seen[child] and not skip[child] then
					local cn = child.GetName and child:GetName() or ""
					local isRow = cn:find("PrimaryProfession", 1, true)
						or cn:find("SecondaryProfession", 1, true)
						or HasStatusBarChild(child)
						or child.missingHeader ~= nil
						or child.missingText ~= nil
					if isRow then
						seen[child] = true
						found[#found + 1] = child
					else
						scan(child, depth + 1)
					end
				end
			end
		end
		scan(frame, 0)
		table.sort(found, function(a, b)
			local ay = RowTopOffset(frame, a) or -999
			local by = RowTopOffset(frame, b) or -999
			return ay > by
		end)
		for _, child in ipairs(found) do
			local cn = child.GetName and child:GetName() or ""
			local dy = RowTopOffset(frame, child)
			-- Secondary rows also carry missingHeader/missingText, so never use those to detect
			-- Primary rows. Use explicit Primary markers or vertical position (top 2 rows), capped at 2.
			local isPri = #primaries < 2 and (
				cn:find("PrimaryProfession", 1, true)
				or child.unlearn ~= nil or child.UnlearnButton ~= nil or child.unlearnButton ~= nil
				or child.iconBorder ~= nil
				or (dy ~= nil and dy > -225)
			)
			if isPri then
				primaries[#primaries + 1] = child
			else
				secondaries[#secondaries + 1] = child
			end
		end
	end
	return primaries, secondaries
end

local function UpdatePrimaryIcon(frame, row, slotIndex, card)
	local rowName = row.GetName and row:GetName() or ("PrimaryProfession" .. slotIndex)
	local anchor
	local fLeft = frame and frame.GetLeft and frame:GetLeft()
	local fScale = frame and frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
	local function IsLeftEmblem(tex)
		local w, h = tex.GetWidth and tex:GetWidth() or 0, tex.GetHeight and tex:GetHeight() or 0
		if w < 34 or h < 34 or w > 120 or h > 120 then return false end
		if fLeft and tex.GetLeft and tex:GetLeft() then
			local tScale = tex.GetEffectiveScale and tex:GetEffectiveScale() or fScale
			local dx = (tex:GetLeft() * tScale - fLeft * fScale) / (fScale > 0 and fScale or 1)
			if dx > 140 then return false end -- leave spell buttons on the right half untouched
		end
		return true
	end
	local function hidePortrait(obj)
		if not obj then return end
		if obj.IsObjectType and obj:IsObjectType("Texture") then
			KeepHidden(obj)
			anchor = anchor or obj
		end
	end
	hidePortrait(row.icon)
	hidePortrait(row.Icon)
	hidePortrait(row.iconBorder)
	hidePortrait(row.iconTexture)
	hidePortrait(_G[rowName .. "IconTexture"])
	hidePortrait(_G[rowName .. "IconBorder"])
	-- Scan regions on row and left-side non-StatusBar children so we catch Blizzard's grey circle
	-- and brass ring regardless of key name.
	local function scanPortrait(parent, depth)
		if not parent or depth > 2 then return end
		if parent.IsObjectType and parent:IsObjectType("StatusBar") then return end
		if parent.GetRegions then
			for _, r in ipairs({ parent:GetRegions() }) do
				if r.IsObjectType and r:IsObjectType("Texture") and IsLeftEmblem(r) then
					KeepHidden(r)
					anchor = anchor or r
				end
			end
		end
		if parent.GetChildren then
			for _, ch in ipairs({ parent:GetChildren() }) do
				if ch ~= row.SUIIconBox and ch ~= row.SUICard and not (ch.IsObjectType and ch:IsObjectType("StatusBar")) then
					scanPortrait(ch, depth + 1)
				end
			end
		end
	end
	scanPortrait(row, 0)

	if not row.SUIIconBox then
		local box = CreateFrame("Frame", nil, row)
		box:SetSize(56, 56)
		box:SetFrameLevel((row:GetFrameLevel() or 3) + 4)
		box.bg = box:CreateTexture(nil, "BACKGROUND")
		box.bg:SetAllPoints()
		box.bg:SetColorTexture(0.07, 0.06, 0.06, 0.96)
		box.tex = box:CreateTexture(nil, "ARTWORK")
		box.tex:SetPoint("TOPLEFT", 1, -1)
		box.tex:SetPoint("BOTTOMRIGHT", -1, 1)
		box.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		box.empty = ns.CreateText(box, 22, "CENTER")
		box.empty:SetPoint("CENTER", 0, 1)
		box.empty:SetText("+")
		box.empty:SetTextColor(0.45, 0.43, 0.40, 0.9)
		ns.CreateBackdrop(box, 0)
		row.SUIIconBox = box
	end
	local box = row.SUIIconBox
	box:SetFrameLevel((row:GetFrameLevel() or 3) + 4)
	box:ClearAllPoints()
	if anchor then
		box:SetPoint("CENTER", anchor, "CENTER", 0, 0)
	elseif card then
		box:SetPoint("LEFT", card, "LEFT", 18, 0)
	else
		box:SetPoint("TOPLEFT", row, "TOPLEFT", 12, -12)
	end

	-- Do NOT use `GetProfessions and GetProfessions()` — binary `and` truncates multiple returns to 1!
	local prof1, prof2
	if GetProfessions then prof1, prof2 = GetProfessions() end
	local idx = slotIndex == 1 and prof1 or prof2
	local iconTex
	if idx and GetProfessionInfo then
		local _, ic = GetProfessionInfo(idx)
		iconTex = ic
	end
	if iconTex then
		box.tex:SetTexture(iconTex)
		box.tex:Show()
		box.empty:Hide()
		ns.SetBorderColor(box, ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.85)
	else
		box.tex:Hide()
		box.empty:Show()
		ns.SetBorderColor(box, 0.30, 0.28, 0.26, 0.85)
	end
	box:Show()
end
SK.UpdatePrimaryProfessionIcon = UpdatePrimaryIcon

local function LayoutProfessionsBook(frame)
	if not (frame and frame.SUIProfCards) then return end
	local holder = frame.SUIProfCards
	local baseLevel = frame:GetFrameLevel() or 1
	if frame.SUISkin then frame.SUISkin:SetFrameLevel(math.max(0, baseLevel)) end
	holder:SetFrameLevel(baseLevel + 1)

	local primaries, secondaries = FindProfessionRows(frame)

	local function StyleRowCard(row, index, isPrimary, fallbackY)
		if not row then return nil end
		if (row:GetFrameLevel() or 0) < baseLevel + 3 then row:SetFrameLevel(baseLevel + 3) end
		if not row.SUICard then
			local card = CreateFrame("Frame", nil, holder)
			card:SetFrameLevel(baseLevel + 1)
			card.bg = card:CreateTexture(nil, "BACKGROUND", nil, 1)
			card.bg:SetAllPoints()
			card.bg:SetColorTexture(0.11, 0.10, 0.09, isPrimary and 0.92 or 0.82)
			ns.CreateBackdrop(card, 0)
			if isPrimary then
				ns.SetBorderColor(card, 0.42, 0.36, 0.44, 0.95)
				local bar = card:CreateTexture(nil, "BORDER")
				bar:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
				bar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
				bar:SetWidth(2)
				bar:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.85)
				card.accentBar = bar
			else
				ns.SetBorderColor(card, 0.30, 0.28, 0.26, 0.92)
			end
			row:HookScript("OnShow", function() card:Show() end)
			row:HookScript("OnHide", function() card:Hide() end)
			row.SUICard = card
		end
		local card = row.SUICard
		card:SetFrameLevel(baseLevel + 1)
		local h = math.max(isPrimary and 84 or 62, (row.GetHeight and row:GetHeight() or 0) + (isPrimary and 6 or 4))
		local y = (RowTopOffset(frame, row) or fallbackY) + (isPrimary and 5 or 4)
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, y)
		card:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -14, y)
		card:SetHeight(h)
		card:SetShown(row:IsShown())
		if isPrimary then UpdatePrimaryIcon(frame, row, index, card) end
		return y - h
	end

	local priBottom = -224
	local primaryFallbacks = { -45, -138 }
	for i, row in ipairs(primaries) do
		local b = StyleRowCard(row, i, true, primaryFallbacks[i] or (-45 - (i - 1) * 93))
		if b and b < priBottom then priBottom = b end
	end
	local secondaryFallbacks = { -266, -340, -414, -488 }
	for i, row in ipairs(secondaries) do
		StyleRowCard(row, i, false, secondaryFallbacks[i] or (-266 - (i - 1) * 74))
	end

	-- Crisp section divider + label cleanly between Primary 2 and Secondary 1 (no overlap)
	local sec1 = secondaries[1]
	if not holder.profSep then
		local sep = holder:CreateTexture(nil, "ARTWORK")
		sep:SetHeight(1)
		holder.profSep = sep
		local lbl = ns.CreateText(holder, 11, "LEFT")
		lbl:SetText("SECONDARY PROFESSIONS")
		lbl:SetTextColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.9)
		holder.profSepLabel = lbl
	end
	local secTop = (sec1 and RowTopOffset(frame, sec1)) or -266
	local sepY = math.min(priBottom - 18, secTop + 8)
	holder.profSep:ClearAllPoints()
	holder.profSep:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, sepY)
	holder.profSep:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -14, sepY)
	holder.profSep:SetHeight(1)
	holder.profSep:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.6)
	holder.profSepLabel:ClearAllPoints()
	holder.profSepLabel:SetPoint("BOTTOMLEFT", holder.profSep, "TOPLEFT", 2, 2)
end

local function SkinProfessionsBook(frame)
	Hide(_G.ProfessionsBookPage1)
	Hide(_G.ProfessionsBookPage2)
	Hide(frame.TutorialButton)
	Hide(_G.ProfessionsBookFrameTutorialButton)
	if not frame.SUIProfCards then
		local holder = CreateFrame("Frame", nil, frame)
		holder:SetAllPoints(frame)
		frame.SUIProfCards = holder
		ns:On("SKILL_LINES_CHANGED", function()
			if frame:IsShown() then pcall(LayoutProfessionsBook, frame) end
		end)
	end
	LayoutProfessionsBook(frame)
	C_Timer.After(0, function() if frame:IsShown() then pcall(LayoutProfessionsBook, frame) end end)
end

local function SkinMerchantExtras()
	Hide(_G.MerchantFramePortrait)
	Hide(_G.MerchantFrameBottomLeftBorder)
	Hide(_G.MerchantFrameBottomRightBorder)
	Hide(_G.MerchantMoneyBg)
	Hide(_G.MerchantExtraCurrencyBg)
	for _, name in ipairs({ "MerchantFrameInset", "MerchantMoneyInset", "MerchantExtraCurrencyInset" }) do
		local f = _G[name]
		if f then Hide(f.NineSlice); Hide(f.Bg); Strip(f) end
	end
end

local function SkinMailExtras(frameName)
	if frameName == "MailFrame" then
		Hide(_G.SendMailMoneyBg)
		for _, name in ipairs({ "MailFrameInset", "SendMailMoneyInset" }) do
			local f = _G[name]
			if f then Hide(f.NineSlice); Hide(f.Bg); Strip(f) end
		end
	elseif frameName == "OpenMailFrame" then
		local f = _G.OpenMailFrameInset
		if f then Hide(f.NineSlice); Hide(f.Bg); Strip(f) end
	end
end

local function SkinFrameCloseButton(frame, frameName)
	if not (frame and ns.SkinCloseButton) then return end
	local btn = frame.ClosePanelButton
		or (frame.BorderFrame and frame.BorderFrame.CloseButton)
		or (frameName == "CalendarFrame" and _G.CalendarCloseButton)
		or (frameName ~= "SettingsPanel" and frame.CloseButton)
		or (frameName and _G[frameName .. "CloseButton"])
		or (frameName == "TaxiFrame" and _G.TaxiCloseButton)
	if btn then
		local ok, err = pcall(ns.SkinCloseButton, btn)
		if not ok then ns.Error(err) end
	end
end
SK.SkinFrameCloseButton = SkinFrameCloseButton

local function SkinOneFrame(frameName, def)
	local frame = _G[frameName]
	if not frame then return false end
	local c = cfg()
	if def.safe then
		if InCombatLockdown and InCombatLockdown() then
			ns:RunOOC("skinSafe_" .. tostring(frameName), function()
				if cfg().enabled and cfg()[def.key] then
					local ok, done = pcall(SkinSafeFrame, frame, def.kind, cfg().alpha)
					if ok and done then SkinFrameCloseButton(frame, frameName) end
				end
			end)
			return false
		end
		local done = SkinSafeFrame(frame, def.kind, c.alpha)
		if done then SkinFrameCloseButton(frame, frameName) end
		return done
	end
	if def.backgroundOnly then
		Hide(frame.Border)
		Hide(frame.NineSlice)
		Backdrop(frame, c.alpha)
		-- Game Menu: the header plaque becomes a flat band with the name
		local hd = frame.Header
		if hd then
			Strip(hd)
			for _, child in ipairs({ hd:GetRegions() }) do
				if child:IsObjectType("FontString") then StyleTitle(child, 15) end
			end
			if hd.Text then StyleTitle(hd.Text, 15) end
		end
		frame.SUISkinned = true
		return true
	end
	Hide(frame.NineSlice)
	Hide(frame.Bg)
	Hide(frame.TopTileStreaks)
	Hide(frame.Background)
	if frame.PortraitContainer then frame.PortraitContainer:SetAlpha(0) end
	if frame.portrait then frame.portrait:SetAlpha(0) end
	if frame.SetBackdrop and frame.backdropInfo then pcall(frame.SetBackdrop, frame, nil) end
	Strip(frame)
	if frame.Header then Strip(frame.Header) end
	for _, key in ipairs({ "Inset", "LeftInset", "RightInset" }) do
		local inset = frame[key]
		if inset then Hide(inset.NineSlice); Hide(inset.Bg); Strip(inset) end
	end
	Backdrop(frame, c.alpha)
	if frameName == "AchievementFrame" then
		SkinAchievementHeader(frame)
	else
		SkinTitle(frame)
	end
	SkinFrameCloseButton(frame, frameName)
	if frameName == "ProfessionsBookFrame" then SkinProfessionsBook(frame) end
	if frameName == "MerchantFrame" then SkinMerchantExtras() end
	if frameName == "MailFrame" or frameName == "OpenMailFrame" then SkinMailExtras(frameName) end
	if frameName == "EncounterJournal" then
		for _, k in ipairs({ "JourneysTab", "MonthlyActivitiesTab", "suggestTab", "dungeonsTab", "raidsTab", "LootJournalTab", "TutorialsTab" }) do
			if frame[k] then SkinTab(frame[k]) end
		end
	end
	if def.tabs and frameName == def.frame then
		for i = 1, 12 do
			local tab = _G[def.tabs:format(i)]
			if not tab then break end
			SkinTab(tab)
		end
	end
	if frame.TabSystem and frame.TabSystem.tabs then
		for _, tab in ipairs(frame.TabSystem.tabs) do SkinTab(tab) end
	end
	frame.SUISkinned = true
	return true
end

function SK.SkinWindow(def)
	local ok = SkinOneFrame(def.frame, def)
	if def.extra then
		for _, ex in ipairs(def.extra) do
			if SkinOneFrame(ex.frame, def) then ok = true end
		end
	end
	return ok
end

-- skin when the window first opens (and colors again on later opens)
local function HookFrame(frameName, def)
	local frame = _G[frameName]
	if not frame then return end
	if def.safe then
		if safeHooked[frame] then return end
		safeHooked[frame] = true
	else
		if frame.SUISkinHook then return end
		frame.SUISkinHook = true
	end
	frame:HookScript("OnShow", function()
		local c = cfg()
		if not (c.enabled and c[def.key]) then return end
		if def.safe and safeSkinned[frame] then
			local bd = safeBackdrops[frame]
			if bd then
				local th = ns.Theme and ns.Theme() or nil
				local col = (th and th.windowSkins == "curved" and th.panelBg) or Color()
				bd.tex:SetColorTexture(col[1], col[2], col[3], c.alpha)
				bd:Show()
			end
			if def.kind == "bag" then
				pcall(CenterBagTitle, frame)
				if SK.UpdateBagInfo then pcall(SK.UpdateBagInfo, frame) end
			end
			return
		end
		local ok, err = pcall(SkinOneFrame, frameName, def)
		if not ok then ns.Error(err) end
	end)
	if frame:IsShown() and cfg().enabled and cfg()[def.key] then pcall(SkinOneFrame, frameName, def) end
end

local function Hook(def)
	HookFrame(def.frame, def)
	if def.extra then
		for _, ex in ipairs(def.extra) do HookFrame(ex.frame, def) end
	end
end

---------------------------------------------------------------------------
-- Achievement & Alert Toasts (flat Stinkie card with shine sweep & sparkles)
-- Uses weak-keyed tables only (zero fields written onto Blizzard alert frames),
-- preserves Blizzard's own glow/shine animations and click-to-open behavior,
-- and provides standalone stackable previews so each toast style can be tested.
---------------------------------------------------------------------------
local toastCards = setmetatable({}, { __mode = "k" })
local otherToastCards = setmetatable({}, { __mode = "k" })
local toastHooked = {}
local toastSubHooked = setmetatable({}, { __mode = "k" })
local toastEffectHooked = setmetatable({}, { __mode = "k" })
local toastLastAt = setmetatable({}, { __mode = "k" })
local alertFrameHooked = setmetatable({}, { __mode = "k" })
SK.toastCards = toastCards
SK.otherToastCards = otherToastCards

local TOAST_COLORS = {
	achievement = { 1.00, 0.80, 0.22 }, -- classic achievement gold
	fos         = { 1.00, 0.50, 0.00 }, -- legendary orange for Feats of Strength
	legacy      = { 0.80, 0.45, 1.00 }, -- royal purple for Legacy achievements
	guild       = { 0.75, 0.80, 0.16 }, -- Stinkie fel green for Guild achievements
	criteria    = { 0.92, 0.78, 0.36 }, -- warm gold for criteria
	loot        = { 0.64, 0.21, 0.93 }, -- epic purple default
	legendary   = { 1.00, 0.50, 0.00 }, -- legendary orange
	honor       = { 0.80, 0.45, 1.00 }, -- royal violet for Honor awards
	collection  = { 0.30, 0.82, 1.00 }, -- bright cyan for mounts/pets/toys/cosmetics
	worldquest  = { 1.00, 0.82, 0.25 }, -- gold for world quests
}

local function ItemQualityRGB(quality, fallback)
	if type(quality) == "number" and C_Item and C_Item.GetItemQualityColor then
		local ok, r, g, b = pcall(C_Item.GetItemQualityColor, quality)
		if ok and type(r) == "number" and not issecret(r) then return { r, g, b } end
	end
	if type(quality) == "number" and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] then
		local q = ITEM_QUALITY_COLORS[quality]
		if q.r then return { q.r, q.g, q.b } end
	end
	return fallback or TOAST_COLORS.loot
end

local function AchievementRootCategory(achievementID)
	if not (achievementID and GetAchievementCategory) then return nil, nil end
	local ok, cat = pcall(GetAchievementCategory, achievementID)
	if not (ok and type(cat) == "number" and not issecret(cat)) then return nil, nil end
	local name
	if GetCategoryInfo then
		local guard = 0
		while cat and cat ~= -1 and guard < 6 do
			guard = guard + 1
			local okI, n, parent = pcall(GetCategoryInfo, cat)
			if not okI then break end
			name = n
			if not parent or parent == -1 or parent == 15076 then break end
			cat = parent
		end
	end
	return cat, name
end

function SK.IsLegacyAchievement(achievementID)
	local root, name = AchievementRootCategory(achievementID)
	return root == 15234 or name == "Legacy"
end

function SK.IsFeatOfStrength(achievementID, points)
	local root, name = AchievementRootCategory(achievementID)
	if root == 15234 or name == "Legacy" then return false end
	if root == 81 or root == 15093 or root == 15270 then return true end
	return points == 0
end

local function ApplyToastColors(card, accent, subdued)
	local a = accent or TOAST_COLORS.achievement
	local r, g, b = a[1], a[2], a[3]
	local br, bgC, bb = math.min(1, r * 0.55 + 0.45), math.min(1, g * 0.55 + 0.45), math.min(1, b * 0.55 + 0.45)
	local bgCol = Color()
	local alpha = math.max(0.88, cfg().alpha or 0.92)
	card.bg:SetColorTexture(bgCol[1], bgCol[2], bgCol[3], alpha)
	if card.bgGrad then
		local ga = subdued and 0.10 or 0.18
		if card.bgGrad.SetGradient and CreateColor then
			card.bgGrad:SetColorTexture(1, 1, 1, 1)
			card.bgGrad:SetGradient("VERTICAL", CreateColor(r, g, b, ga), CreateColor(r, g, b, 0.02))
		else
			card.bgGrad:SetColorTexture(r, g, b, ga * 0.45)
		end
	end
	if card.sheen then
		local topA = subdued and 0.12 or 0.22
		if card.sheen.SetGradient and CreateColor then
			card.sheen:SetColorTexture(1, 1, 1, 1)
			card.sheen:SetGradient("VERTICAL", CreateColor(r, g, b, 0.00), CreateColor(br, bgC, bb, topA))
		else
			card.sheen:SetColorTexture(br, bgC, bb, topA * 0.55)
		end
	end
	if card.stripe then card.stripe:SetColorTexture(r, g, b, 1) end
	if card.borders then
		for i = 1, 4 do card.borders[i]:SetColorTexture(r, g, b, 0.95) end
	end
	if card.innerBorders then
		for i = 1, 4 do card.innerBorders[i]:SetColorTexture(br, bgC, bb, subdued and 0.18 or 0.34) end
	end
	if card.corners then
		for i = 1, #card.corners do card.corners[i]:SetColorTexture(br, bgC, bb, subdued and 0.55 or 0.98) end
	end
	if card.glowEdges then
		local ga = subdued and 0.42 or 0.90
		for i = 1, 4 do card.glowEdges[i]:SetColorTexture(br, bgC, bb, ga) end
	end
	if card.glowTop and card.glowBot then
		local ia = subdued and 0.16 or 0.42
		if card.glowTop.SetGradient and CreateColor then
			card.glowTop:SetColorTexture(1, 1, 1, 1)
			card.glowTop:SetGradient("VERTICAL", CreateColor(r, g, b, 0), CreateColor(r, g, b, ia))
			card.glowBot:SetColorTexture(1, 1, 1, 1)
			card.glowBot:SetGradient("VERTICAL", CreateColor(r, g, b, ia), CreateColor(r, g, b, 0))
		else
			card.glowTop:SetColorTexture(r, g, b, ia * 0.5)
			card.glowBot:SetColorTexture(r, g, b, ia * 0.5)
		end
	end
	if card.iconFlashTex then
		card.iconFlashTex:SetColorTexture(br, bgC, bb, 0.72)
	end
	if card.topGlideTex and card.botGlideTex then
		for _, gt in ipairs({ card.topGlideTex, card.botGlideTex }) do
			if gt.l and gt.l.SetGradient and CreateColor then
				gt.l:SetColorTexture(1, 1, 1, 1); gt.l:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0), CreateColor(1, 0.97, 0.84, 0.72))
				gt.r:SetColorTexture(1, 1, 1, 1); gt.r:SetGradient("HORIZONTAL", CreateColor(1, 0.97, 0.84, 0.72), CreateColor(r, g, b, 0))
			else
				gt.l:SetColorTexture(1, 0.97, 0.84, 0.45); gt.r:SetColorTexture(1, 0.97, 0.84, 0.45)
			end
		end
	end
	if card.flashTex then
		local fa = subdued and 0.18 or 0.38
		if card.flashTex.SetGradient and CreateColor then
			card.flashTex:SetColorTexture(1, 1, 1, 1)
			card.flashTex:SetGradient("VERTICAL", CreateColor(r, g, b, fa * 0.55), CreateColor(br, bgC, bb, fa))
		else
			card.flashTex:SetColorTexture(br, bgC, bb, fa * 0.75)
		end
	end
	if card.shineCore then
		local ca = subdued and 0.30 or 0.62
		card.shineCore:SetColorTexture(br, bgC, bb, ca)
	end
	if card.shineHot then
		card.shineHot:SetColorTexture(1, 0.98, 0.88, subdued and 0.20 or 0.42)
	end
	if card.shineL and card.shineL.SetGradient and CreateColor then
		local ea = subdued and 0.20 or 0.42
		card.shineL:SetColorTexture(1, 1, 1, 1)
		card.shineL:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0), CreateColor(br, bgC, bb, ea))
	end
	if card.shineR and card.shineR.SetGradient and CreateColor then
		local ea = subdued and 0.20 or 0.42
		card.shineR:SetColorTexture(1, 1, 1, 1)
		card.shineR:SetGradient("HORIZONTAL", CreateColor(br, bgC, bb, ea), CreateColor(r, g, b, 0))
	end
	if card.topRailTex and card.botRailTex then
		local ra = subdued and 0.50 or 0.95
		for _, rt in ipairs({ card.topRailTex, card.botRailTex }) do
			if rt.l and rt.l.SetGradient and CreateColor then
				rt.l:SetColorTexture(1, 1, 1, 1); rt.l:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0), CreateColor(1, 0.98, 0.88, ra))
				rt.r:SetColorTexture(1, 1, 1, 1); rt.r:SetGradient("HORIZONTAL", CreateColor(1, 0.98, 0.88, ra), CreateColor(r, g, b, 0))
			else
				rt.l:SetColorTexture(1, 0.98, 0.88, ra * 0.6)
				rt.r:SetColorTexture(1, 0.98, 0.88, ra * 0.6)
			end
		end
	end
	if card.iconBorder then
		for i = 1, 4 do card.iconBorder[i]:SetColorTexture(br, bgC, bb, 0.98) end
	end
	if card.kicker then card.kicker:SetTextColor(br, bgC, bb) end
	if card.kickerRule then
		if card.kickerRule.SetGradient and CreateColor then
			card.kickerRule:SetColorTexture(1, 1, 1, 1)
			card.kickerRule:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0.55), CreateColor(r, g, b, 0))
		else
			card.kickerRule:SetColorTexture(r, g, b, 0.35)
		end
	end
	if card.badgeBorders then
		for i = 1, 4 do card.badgeBorders[i]:SetColorTexture(br, bgC, bb, 0.90) end
	end
	if card.badgeFill then
		if card.badgeFill.SetGradient and CreateColor then
			card.badgeFill:SetColorTexture(1, 1, 1, 1)
			card.badgeFill:SetGradient("VERTICAL", CreateColor(r, g, b, 0.08), CreateColor(r, g, b, 0.28))
		else
			card.badgeFill:SetColorTexture(r, g, b, 0.18)
		end
	end
	if card.badgeText then card.badgeText:SetTextColor(math.min(1, r + 0.20), math.min(1, g + 0.20), math.min(1, b + 0.20)) end
end

local function MakeEdgeSet(parent, layer, sublevel, thickness, inset)
	local edges = {}
	local ins = inset or 0
	for i = 1, 4 do edges[i] = parent:CreateTexture(nil, layer, nil, sublevel) end
	edges[1]:SetPoint("TOPLEFT", -ins, ins); edges[1]:SetPoint("TOPRIGHT", ins, ins); edges[1]:SetHeight(thickness)
	edges[2]:SetPoint("BOTTOMLEFT", -ins, -ins); edges[2]:SetPoint("BOTTOMRIGHT", ins, -ins); edges[2]:SetHeight(thickness)
	edges[3]:SetPoint("TOPLEFT", -ins, ins); edges[3]:SetPoint("BOTTOMLEFT", -ins, -ins); edges[3]:SetWidth(thickness)
	edges[4]:SetPoint("TOPRIGHT", ins, ins); edges[4]:SetPoint("BOTTOMRIGHT", ins, -ins); edges[4]:SetWidth(thickness)
	return edges
end

local function MakeCornerBrackets(parent, layer, sublevel, arm, thick, inset)
	local list = {}
	local ins = inset or 0
	local function pair(pt, dx, dy)
		local h = parent:CreateTexture(nil, layer, nil, sublevel)
		h:SetPoint(pt, dx, dy); h:SetSize(arm, thick)
		local v = parent:CreateTexture(nil, layer, nil, sublevel)
		v:SetPoint(pt, dx, dy); v:SetSize(thick, arm)
		list[#list + 1] = h; list[#list + 1] = v
	end
	pair("TOPLEFT", ins, -ins)
	pair("TOPRIGHT", -ins, -ins)
	pair("BOTTOMLEFT", ins, ins)
	pair("BOTTOMRIGHT", -ins, ins)
	return list
end

local function MakeRailGlint(parent, width, height, yPoint, startX, travelX, delay, dur)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, height)
	f:SetPoint(yPoint, parent, yPoint, startX, 0)
	f:SetFrameLevel((parent:GetFrameLevel() or 1) + 5)
	f:Hide()
	local half = math.floor(width * 0.5)
	local l = f:CreateTexture(nil, "OVERLAY", nil, 7)
	l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(half); l:SetBlendMode("ADD")
	local r = f:CreateTexture(nil, "OVERLAY", nil, 7)
	r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT"); r:SetWidth(half); r:SetBlendMode("ADD")
	local ag = f:CreateAnimationGroup()
	local mv = ag:CreateAnimation("Translation")
	mv:SetOrder(1); mv:SetStartDelay(delay); mv:SetOffset(travelX, 0); mv:SetDuration(dur); mv:SetSmoothing("IN_OUT")
	local al = ag:CreateAnimation("Alpha")
	al:SetOrder(1); al:SetStartDelay(delay + dur * 0.55); al:SetFromAlpha(1.0); al:SetToAlpha(0.0); al:SetDuration(dur * 0.45)
	ag:SetScript("OnFinished", function() f:Hide() end)
	return f, { l = l, r = r }, ag
end

local function MakeRailGlide(parent, width, height, pt, startX, travelX, startDelay, dur)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, height)
	f:SetPoint(pt, parent, pt, startX, 0)
	f:SetFrameLevel((parent:GetFrameLevel() or 1) + 4)
	f:Hide()
	local half = math.floor(width * 0.5)
	local l = f:CreateTexture(nil, "OVERLAY", nil, 6)
	l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(half); l:SetBlendMode("ADD")
	local r = f:CreateTexture(nil, "OVERLAY", nil, 6)
	r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT"); r:SetWidth(half); r:SetBlendMode("ADD")
	local ag = f:CreateAnimationGroup()
	ag:SetLooping("REPEAT")
	local mv = ag:CreateAnimation("Translation")
	mv:SetOrder(1); mv:SetStartDelay(startDelay); mv:SetOffset(travelX, 0); mv:SetDuration(dur); mv:SetSmoothing("NONE")
	local back = ag:CreateAnimation("Translation")
	back:SetOrder(2); back:SetStartDelay(0.45); back:SetOffset(-travelX, 0); back:SetDuration(0.01)
	return f, { l = l, r = r }, ag
end

-- Builds the reusable gilded Stinkie toast card with choreographed 3-beat fanfare animation:
--   1. Chime impact: crisp icon square flare, icon & badge micro-punch, warm accent rim bloom
--   2. Trumpet swell: sculpted metallic light blade + opposing fast top & bottom border rail glints
--   3. Resonance: slow, continuous counter-gliding specular light drifting along top & bottom rails (no breathing)
local function StopToastAnim(card)
	if not card then return end
	if card.glowAG then card.glowAG:Stop() end
	if card.flashAG then card.flashAG:Stop() end
	if card.flashHolder then card.flashHolder:Hide() end
	if card.iconFlashAG then card.iconFlashAG:Stop() end
	if card.iconFlash then card.iconFlash:Hide() end
	if card.shineAG then card.shineAG:Stop() end
	if card.shine then card.shine:Hide() end
	if card.topRailAG then card.topRailAG:Stop() end
	if card.topRail then card.topRail:Hide() end
	if card.botRailAG then card.botRailAG:Stop() end
	if card.botRail then card.botRail:Hide() end
	if card.iconPopAG then card.iconPopAG:Stop() end
	if card.badgePopAG then card.badgePopAG:Stop() end
	if card.topGlideAG then card.topGlideAG:Stop() end
	if card.topGlide then card.topGlide:Hide() end
	if card.botGlideAG then card.botGlideAG:Stop() end
	if card.botGlide then card.botGlide:Hide() end
end

local function CreateToastCard(parent, width, height, fullLayout)
	local card = CreateFrame("Frame", nil, parent)
	card:SetSize(width, height)
	card:SetClipsChildren(true)

	local bg = card:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetAllPoints()
	card.bg = bg

	local bgGrad = card:CreateTexture(nil, "BACKGROUND", nil, -7)
	bgGrad:SetAllPoints()
	card.bgGrad = bgGrad

	local sheen = card:CreateTexture(nil, "BACKGROUND", nil, -6)
	sheen:SetPoint("TOPLEFT", 0, 0)
	sheen:SetPoint("TOPRIGHT", 0, 0)
	sheen:SetHeight(math.floor(height * 0.56))
	card.sheen = sheen

	local stripe = card:CreateTexture(nil, "ARTWORK", nil, 1)
	stripe:SetPoint("TOPLEFT", 0, 0)
	stripe:SetPoint("BOTTOMLEFT", 0, 0)
	stripe:SetWidth(3)
	card.stripe = stripe

	local px = ns.Pixel and ns.Pixel(card) or 1
	card.borders = MakeEdgeSet(card, "OVERLAY", 5, px, 0)
	card.innerBorders = MakeEdgeSet(card, "OVERLAY", 4, px, -3)
	card.corners = MakeCornerBrackets(card, "OVERLAY", 6, 9, math.max(2, px * 2), 0)

	-- Beat 1a: Non-expanding rim + inner edge glow aura (flares warmly on impact, settles to a living halo)
	local glowHolder = CreateFrame("Frame", nil, card)
	glowHolder:SetAllPoints()
	glowHolder:SetFrameLevel((card:GetFrameLevel() or 1) + 2)
	local glowEdges = MakeEdgeSet(glowHolder, "OVERLAY", 6, px * 2, 0)
	for i = 1, 4 do glowEdges[i]:SetBlendMode("ADD") end
	local glowTop = glowHolder:CreateTexture(nil, "OVERLAY", nil, 5)
	glowTop:SetPoint("TOPLEFT"); glowTop:SetPoint("TOPRIGHT"); glowTop:SetHeight(12); glowTop:SetBlendMode("ADD")
	local glowBot = glowHolder:CreateTexture(nil, "OVERLAY", nil, 5)
	glowBot:SetPoint("BOTTOMLEFT"); glowBot:SetPoint("BOTTOMRIGHT"); glowBot:SetHeight(12); glowBot:SetBlendMode("ADD")
	card.glowEdges = glowEdges
	card.glowTop = glowTop
	card.glowBot = glowBot
	local glowAG = glowHolder:CreateAnimationGroup()
	local gIn = glowAG:CreateAnimation("Alpha")
	gIn:SetOrder(1); gIn:SetFromAlpha(0.96); gIn:SetToAlpha(0.30); gIn:SetDuration(0.55); gIn:SetSmoothing("OUT")
	card.glowHolder = glowHolder
	card.glowAG = glowAG

	-- Beat 1b: Warm accent full-card impact flare (rich accent color, never washed-out white)
	local flashHolder = CreateFrame("Frame", nil, card)
	flashHolder:SetAllPoints()
	flashHolder:SetFrameLevel((card:GetFrameLevel() or 1) + 3)
	flashHolder:Hide()
	local flashTex = flashHolder:CreateTexture(nil, "OVERLAY", nil, 5)
	flashTex:SetAllPoints()
	flashTex:SetBlendMode("ADD")
	local flashAG = flashHolder:CreateAnimationGroup()
	local fIn = flashAG:CreateAnimation("Alpha")
	fIn:SetOrder(1); fIn:SetFromAlpha(0.0); fIn:SetToAlpha(1.0); fIn:SetDuration(0.08); fIn:SetSmoothing("OUT")
	local fOut = flashAG:CreateAnimation("Alpha")
	fOut:SetOrder(2); fOut:SetFromAlpha(1.0); fOut:SetToAlpha(0.0); fOut:SetDuration(0.52); fOut:SetSmoothing("IN_OUT")
	flashAG:SetScript("OnFinished", function() flashHolder:Hide() end)
	card.flashHolder = flashHolder
	card.flashTex = flashTex
	card.flashAG = flashAG

	-- Beat 2a: Sculpted metallic light blade sweeping swiftly across the banner (single bold pass)
	local shine = CreateFrame("Frame", nil, card)
	shine:SetSize(124, height + 8)
	shine:SetPoint("RIGHT", card, "LEFT", -8, 0)
	shine:SetFrameLevel((card:GetFrameLevel() or 1) + 4)
	shine:Hide()
	local sL = shine:CreateTexture(nil, "OVERLAY", nil, 6)
	sL:SetPoint("TOPLEFT"); sL:SetPoint("BOTTOMLEFT"); sL:SetWidth(42); sL:SetBlendMode("ADD")
	local sC = shine:CreateTexture(nil, "OVERLAY", nil, 6)
	sC:SetPoint("TOPLEFT", sL, "TOPRIGHT"); sC:SetPoint("BOTTOMLEFT", sL, "BOTTOMRIGHT"); sC:SetWidth(40); sC:SetBlendMode("ADD")
	local sR = shine:CreateTexture(nil, "OVERLAY", nil, 6)
	sR:SetPoint("TOPLEFT", sC, "TOPRIGHT"); sR:SetPoint("BOTTOMLEFT", sC, "BOTTOMRIGHT"); sR:SetWidth(42); sR:SetBlendMode("ADD")
	local sHot = shine:CreateTexture(nil, "OVERLAY", nil, 7)
	sHot:SetPoint("TOP", sC, "TOP"); sHot:SetPoint("BOTTOM", sC, "BOTTOM"); sHot:SetWidth(12); sHot:SetBlendMode("ADD")
	card.shineL, card.shineCore, card.shineR, card.shineHot = sL, sC, sR, sHot

	local travel = width + 150
	local shineAG = shine:CreateAnimationGroup()
	local shMove = shineAG:CreateAnimation("Translation")
	shMove:SetOrder(1); shMove:SetStartDelay(0.05); shMove:SetOffset(travel, 0); shMove:SetDuration(0.55); shMove:SetSmoothing("IN_OUT")
	local shFade = shineAG:CreateAnimation("Alpha")
	shFade:SetOrder(1); shFade:SetFromAlpha(0.98); shFade:SetToAlpha(0.0); shFade:SetStartDelay(0.36); shFade:SetDuration(0.24)
	shineAG:SetScript("OnFinished", function() shine:Hide() end)
	card.shine = shine
	card.shineAG = shineAG

	-- Beat 2b: Counter-racing gilded border rail glints (top races left->right, bottom races right->left)
	local railW = 92
	local railSpan = width + railW
	local topRail, topRailTex, topRailAG = MakeRailGlint(card, railW, 2, "TOPLEFT", -railW, railSpan, 0.04, 0.58)
	local botRail, botRailTex, botRailAG = MakeRailGlint(card, railW, 2, "BOTTOMRIGHT", railW, -railSpan, 0.08, 0.58)
	card.topRail, card.topRailTex, card.topRailAG = topRail, topRailTex, topRailAG
	card.botRail, card.botRailTex, card.botRailAG = botRail, botRailTex, botRailAG

	-- Beat 3: Slow, continuous counter-gliding specular light along top & bottom gilded rails (no breathing)
	local glideW = 108
	local glideSpan = width + glideW
	local topGlide, topGlideTex, topGlideAG = MakeRailGlide(card, glideW, 2, "TOPLEFT", -glideW, glideSpan, 0.70, 2.60)
	local botGlide, botGlideTex, botGlideAG = MakeRailGlide(card, glideW, 2, "BOTTOMRIGHT", glideW, -glideSpan, 0.90, 2.60)
	card.topGlide, card.topGlideTex, card.topGlideAG = topGlide, topGlideTex, topGlideAG
	card.botGlide, card.botGlideTex, card.botGlideAG = botGlide, botGlideTex, botGlideAG

	if fullLayout then
		local iconSize = math.min(48, height - 18)
		local iconBox = CreateFrame("Frame", nil, card)
		iconBox:SetSize(iconSize, iconSize)
		iconBox:SetPoint("LEFT", 14, 0)
		iconBox:SetFrameLevel((card:GetFrameLevel() or 1) + 1)

		local icon = iconBox:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		ns.ZoomIcon(icon)
		card.iconBox = iconBox
		card.icon = icon
		card.iconBorder = MakeEdgeSet(iconBox, "OVERLAY", 5, px, 0)

		-- Beat 1c: Crisp square impact flash right on the icon medallion (zero pixelation)
		local iconFlash = CreateFrame("Frame", nil, iconBox)
		iconFlash:SetAllPoints()
		iconFlash:SetFrameLevel((iconBox:GetFrameLevel() or 1) + 2)
		iconFlash:Hide()
		local iconFlashTex = iconFlash:CreateTexture(nil, "OVERLAY", nil, 6)
		iconFlashTex:SetAllPoints()
		iconFlashTex:SetBlendMode("ADD")
		local iconFlashAG = iconFlash:CreateAnimationGroup()
		local ifIn = iconFlashAG:CreateAnimation("Alpha")
		ifIn:SetOrder(1); ifIn:SetFromAlpha(0.0); ifIn:SetToAlpha(0.90); ifIn:SetDuration(0.08); ifIn:SetSmoothing("OUT")
		local ifOut = iconFlashAG:CreateAnimation("Alpha")
		ifOut:SetOrder(2); ifOut:SetFromAlpha(0.90); ifOut:SetToAlpha(0.0); ifOut:SetDuration(0.40); ifOut:SetSmoothing("IN_OUT")
		iconFlashAG:SetScript("OnFinished", function() iconFlash:Hide() end)
		card.iconFlash = iconFlash
		card.iconFlashTex = iconFlashTex
		card.iconFlashAG = iconFlashAG

		local iconPopAG = iconBox:CreateAnimationGroup()
		local ipUp = iconPopAG:CreateAnimation("Scale")
		ipUp:SetOrder(1); ipUp:SetOrigin("CENTER", 0, 0); ipUp:SetScaleFrom(0.82, 0.82); ipUp:SetScaleTo(1.10, 1.10); ipUp:SetDuration(0.14); ipUp:SetSmoothing("OUT")
		local ipDn = iconPopAG:CreateAnimation("Scale")
		ipDn:SetOrder(2); ipDn:SetOrigin("CENTER", 0, 0); ipDn:SetScaleFrom(1.10, 1.10); ipDn:SetScaleTo(1.00, 1.00); ipDn:SetDuration(0.14); ipDn:SetSmoothing("IN_OUT")
		card.iconPopAG = iconPopAG

		-- Gilded Points / Feat of Strength crest medallion on the right
		local badge = CreateFrame("Frame", nil, card)
		badge:SetSize(40, 30)
		badge:SetPoint("RIGHT", -12, 0)
		badge:SetFrameLevel((card:GetFrameLevel() or 1) + 1)
		local bFill = badge:CreateTexture(nil, "BACKGROUND")
		bFill:SetAllPoints()
		card.badge = badge
		card.badgeFill = bFill
		card.badgeBorders = MakeEdgeSet(badge, "OVERLAY", 5, px, 0)
		local bText = ns.CreateText(badge, 13, "CENTER")
		bText:SetPoint("CENTER", 0, 0)
		card.badgeText = bText
		local bIcon = badge:CreateTexture(nil, "ARTWORK")
		bIcon:SetSize(24, 24)
		bIcon:SetPoint("CENTER", 0, 0)
		bIcon:Hide()
		card.badgeIcon = bIcon
		local badgePopAG = badge:CreateAnimationGroup()
		local bpUp = badgePopAG:CreateAnimation("Scale")
		bpUp:SetOrder(1); bpUp:SetStartDelay(0.06); bpUp:SetOrigin("CENTER", 0, 0); bpUp:SetScaleFrom(0.80, 0.80); bpUp:SetScaleTo(1.12, 1.12); bpUp:SetDuration(0.14); bpUp:SetSmoothing("OUT")
		local bpDn = badgePopAG:CreateAnimation("Scale")
		bpDn:SetOrder(2); bpDn:SetOrigin("CENTER", 0, 0); bpDn:SetScaleFrom(1.12, 1.12); bpDn:SetScaleTo(1.00, 1.00); bpDn:SetDuration(0.14); bpDn:SetSmoothing("IN_OUT")
		card.badgePopAG = badgePopAG

		local textLeft = 14 + iconSize + 12
		local kicker = ns.CreateText(card, 10, "LEFT")
		kicker:SetPoint("TOPLEFT", textLeft, -10)
		kicker:SetPoint("TOPRIGHT", badge, "TOPLEFT", -10, 0)
		kicker:SetWordWrap(false)
		card.kicker = kicker

		local kickerRule = card:CreateTexture(nil, "ARTWORK", nil, 2)
		kickerRule:SetPoint("TOPLEFT", kicker, "BOTTOMLEFT", 0, -2)
		kickerRule:SetPoint("TOPRIGHT", badge, "TOPLEFT", -18, 0)
		kickerRule:SetHeight(1)
		card.kickerRule = kickerRule

		local title = ns.CreateText(card, 15, "LEFT")
		title:SetPoint("TOPLEFT", kickerRule, "BOTTOMLEFT", 0, -3)
		title:SetPoint("TOPRIGHT", badge, "TOPLEFT", -10, 0)
		title:SetTextColor(1, 1, 1)
		title:SetShadowOffset(1, -1)
		title:SetWordWrap(false)
		card.title = title

		local sub = ns.CreateText(card, 10, "LEFT")
		sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
		sub:SetPoint("TOPRIGHT", badge, "TOPLEFT", -10, 0)
		sub:SetTextColor(0.84, 0.82, 0.76)
		sub:SetWordWrap(false)
		card.sub = sub
	end

	card:HookScript("OnHide", function() StopToastAnim(card) end)
	return card
end

local function SetFoSBadgeIcon(card)
	if not (card and card.badgeIcon) then return end
	if card.badgeText then card.badgeText:Hide() end
	local icon = card.badgeIcon
	local usedAtlas = false
	if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("UI-Achievement-Shield-NoPoints") then
		icon:SetAtlas("UI-Achievement-Shield-NoPoints", false)
		icon:SetTexCoord(0, 1, 0, 1)
		icon:SetVertexColor(1, 1, 1, 1)
		usedAtlas = true
	end
	if not usedAtlas then
		icon:SetTexture(ns.MEDIA.star)
		icon:SetVertexColor(0.88, 0.58, 1.00, 1)
	end
	icon:Show()
end

local function SetBadgeText(card, txt)
	if card.badgeIcon then card.badgeIcon:Hide() end
	if card.badgeText then
		card.badgeText:SetText(txt)
		card.badgeText:Show()
	end
end

local function PlayToastAnim(card, subdued)
	if not card then return end
	if card.glowAG then card.glowAG:Stop(); card.glowAG:Play() end
	if card.flashHolder and card.flashAG then
		card.flashHolder:Show()
		card.flashAG:Stop()
		card.flashAG:Play()
	end
	if card.shineAG then
		card.shineAG:Stop()
		if card.shine then card.shine:Show() end
		card.shineAG:Play()
	end
	if card.topRailAG then
		card.topRailAG:Stop()
		if card.topRail then card.topRail:Show() end
		card.topRailAG:Play()
	end
	if card.botRailAG then
		card.botRailAG:Stop()
		if subdued then
			if card.botRail then card.botRail:Hide() end
		else
			if card.botRail then card.botRail:Show() end
			card.botRailAG:Play()
		end
	end
	if card.iconFlash and card.iconFlashAG then
		card.iconFlashAG:Stop()
		if subdued then
			card.iconFlash:Hide()
		else
			card.iconFlash:Show()
			card.iconFlashAG:Play()
		end
	end
	if card.iconPopAG then
		card.iconPopAG:Stop()
		if not subdued then card.iconPopAG:Play() end
	end
	if card.badgePopAG then
		card.badgePopAG:Stop()
		if not subdued and card.badge and card.badge:IsShown() then card.badgePopAG:Play() end
	end
	if card.topGlide and card.topGlideAG then
		card.topGlideAG:Stop()
		if subdued then card.topGlide:Hide() else card.topGlide:Show(); card.topGlideAG:Play() end
	end
	if card.botGlide and card.botGlideAG then
		card.botGlideAG:Stop()
		if subdued then card.botGlide:Hide() else card.botGlide:Show(); card.botGlideAG:Play() end
	end
end

local function ToastScale()
	local s = tonumber(cfg().toastScale)
	return (s and s > 0) and s or 1.25
end

local function MinorToastScale()
	local s = tonumber(cfg().minorToastScale)
	return (s and s > 0) and s or ToastScale()
end

local function SilenceBlizzardToastEffects(frame)
	if not frame then return end
	for _, k in ipairs({ "glow", "Glow", "shine", "Shine" }) do
		local r = frame[k]
		if r then
			if r.animIn then
				if not toastEffectHooked[r.animIn] then
					toastEffectHooked[r.animIn] = true
					r.animIn:HookScript("OnPlay", function(ag)
						if (toastCards[frame] and toastCards[frame]:IsShown())
							or (otherToastCards[frame] and otherToastCards[frame]:IsShown()) then
							if ag.Stop then pcall(ag.Stop, ag) end
							if r.SetAlpha then r:SetAlpha(0) end
							if r.Hide then r:Hide() end
						end
					end)
				end
				if r.animIn.Stop then pcall(r.animIn.Stop, r.animIn) end
			end
			if r.SetAlpha then r:SetAlpha(0) end
			if r.Hide then r:Hide() end
		end
	end
end

local function HideToastRegions(frame, hideAllRegions)
	local keys = { "Background", "BGAtlas", "PvPBackground", "RatedPvPBackground",
		"GuildBorder", "GuildBanner", "dungeonArt", "raidArt", "Border", "Banner", "IconBorder",
		"OldAchievement", "Glow", "glow", "Shine", "shine", "Background2",
		"BaseQualityBorder", "UpgradeQualityBorder", "IconBackground",
		"BackgroundTexture", "ToastBackground", "Frame", "BannerTexture", "Ribbon",
		"RewardBackground", "Highlight", "TopBorder", "BottomBorder", "LeftBorder", "RightBorder" }
	for i = 1, #keys do
		local r = frame[keys[i]]
		if r and r.SetAlpha then r:SetAlpha(0) end
	end
	if frame.GetRegions then
		local keepIcon = frame.Icon
		local keepIconTex = (type(keepIcon) == "table" and keepIcon.Texture) or nil
		local keepLoot = (type(frame.lootItem) == "table" and frame.lootItem.Icon) or nil
		local keepCheck = frame.Checkmark
		for _, r in ipairs({ frame:GetRegions() }) do
			if r and r.SetAlpha then
				if hideAllRegions then
					r:SetAlpha(0)
				elseif r.IsObjectType and r:IsObjectType("Texture")
					and r ~= keepIcon and r ~= keepIconTex and r ~= keepLoot and r ~= keepCheck then
					-- Hide wide Blizzard parchment/banner textures (Trading Post / Traveler's Log,
					-- Housing Endeavor, etc.) even when anonymous or renamed, while keeping small icons.
					local rw = r.GetWidth and r:GetWidth()
					if type(rw) == "number" and not issecret(rw) and rw >= 120 then
						r:SetAlpha(0)
					end
				end
			end
		end
	end
	if frame.Icon then
		if hideAllRegions and frame.Icon.SetAlpha then
			frame.Icon:SetAlpha(0)
		else
			if frame.Icon.Overlay and frame.Icon.Overlay.SetAlpha then frame.Icon.Overlay:SetAlpha(0) end
			if frame.Icon.Bling and frame.Icon.Bling.SetAlpha then frame.Icon.Bling:SetAlpha(0) end
			if frame.Icon.Border and frame.Icon.Border.SetAlpha then frame.Icon.Border:SetAlpha(0) end
		end
	end
	if frame.Shield then
		if hideAllRegions and frame.Shield.SetAlpha then
			frame.Shield:SetAlpha(0)
		elseif frame.Shield.Icon and frame.Shield.Icon.SetAlpha then
			frame.Shield.Icon:SetAlpha(0)
		end
	end
end

function SK.SkinAchievementToast(frame, achievementID, alreadyEarned)
	local c = cfg()
	if not (c.enabled and c.achievementToasts and frame) then
		local existing = frame and toastCards[frame]
		if existing then existing:Hide() end
		return
	end
	local name, points, description, icon, rewardText, isGuildAch
	if achievementID and GetAchievementInfo then
		local ok, _, n, pts, _, _, _, _, desc, _, ic, rew, guild = pcall(GetAchievementInfo, achievementID)
		if ok then
			name, points, description, icon, rewardText, isGuildAch = n, pts, desc, ic, rew, guild
		end
	end
	HideToastRegions(frame, true)
	-- Hide Blizzard's text/points (we render them crisp inside our card)
	for _, k in ipairs({ "Unlocked", "Name", "GuildName" }) do
		if frame[k] and frame[k].SetAlpha then frame[k]:SetAlpha(0) end
	end
	if frame.Shield and frame.Shield.Points and frame.Shield.Points.SetAlpha then frame.Shield.Points:SetAlpha(0) end
	if frame.Icon and frame.Icon.Texture and frame.Icon.Texture.SetAlpha then frame.Icon.Texture:SetAlpha(0) end

	local card = toastCards[frame]
	if not card then
		card = CreateToastCard(frame, 316, 70, true)
		card:SetPoint("CENTER", frame, "CENTER", 0, 0)
		card:SetFrameLevel((frame:GetFrameLevel() or 1) + 5)
		card:HookScript("OnHide", function() toastLastAt[frame] = nil end)
		toastCards[frame] = card
	end
	local isLegacy = (not isGuildAch) and SK.IsLegacyAchievement(achievementID)
	local isFoS = (not isGuildAch) and (not isLegacy) and SK.IsFeatOfStrength(achievementID, points)
	local accent = isGuildAch and TOAST_COLORS.guild
		or (isLegacy and TOAST_COLORS.legacy)
		or (isFoS and TOAST_COLORS.fos)
		or TOAST_COLORS.achievement
	ApplyToastColors(card, accent, false)
	card:SetScale(ToastScale())
	card.icon:SetTexture(icon or 236681)
	ns.ZoomIcon(card.icon)
	local kickerText = isGuildAch and "GUILD ACHIEVEMENT" or (isFoS and "FEAT OF STRENGTH" or "ACHIEVEMENT EARNED")
	card.kicker:SetText(kickerText)
	card.title:SetText(type(name) == "string" and name or "Achievement")

	local subText = ""
	if c.achievementReward ~= false then
		if type(rewardText) == "string" and rewardText ~= "" then
			subText = rewardText
			card.sub:SetTextColor(1.00, 0.86, 0.35)
		elseif type(description) == "string" and description ~= "" then
			subText = description
			card.sub:SetTextColor(0.82, 0.80, 0.74)
		end
	end
	card.sub:SetText(subText)
	card.sub:SetShown(subText ~= "")

	if alreadyEarned then
		card.badge:Hide()
	elseif isFoS then
		card.badge:Show()
		SetFoSBadgeIcon(card)
	else
		card.badge:Show()
		SetBadgeText(card, tostring(tonumber(points) or 0))
	end
	card:Show()
	SilenceBlizzardToastEffects(frame)
	PlayToastAnim(card, false)
end

function SK.SkinCriteriaToast(frame, achievementID, criteriaString)
	local c = cfg()
	if not (c.enabled and c.achievementToasts and frame) then
		local existing = frame and toastCards[frame]
		if existing then existing:Hide() end
		return
	end
	local name, icon
	if achievementID and GetAchievementInfo then
		local ok, _, n, _, _, _, _, _, _, _, ic = pcall(GetAchievementInfo, achievementID)
		if ok then name, icon = n, ic end
	end
	HideToastRegions(frame, true)
	for _, k in ipairs({ "Unlocked", "Name" }) do
		if frame[k] and frame[k].SetAlpha then frame[k]:SetAlpha(0) end
	end
	if frame.Icon and frame.Icon.Texture and frame.Icon.Texture.SetAlpha then frame.Icon.Texture:SetAlpha(0) end

	local card = toastCards[frame]
	if not card then
		card = CreateToastCard(frame, 300, 62, true)
		card:SetPoint("CENTER", frame, "CENTER", 0, 0)
		card:SetFrameLevel((frame:GetFrameLevel() or 1) + 5)
		card:HookScript("OnHide", function() toastLastAt[frame] = nil end)
		toastCards[frame] = card
	end
	ApplyToastColors(card, TOAST_COLORS.criteria, true)
	card:SetScale(MinorToastScale())
	card.icon:SetTexture(icon or 236681)
	ns.ZoomIcon(card.icon)
	card.kicker:SetText("ACHIEVEMENT PROGRESS")
	card.title:SetText(type(criteriaString) == "string" and criteriaString ~= "" and criteriaString or (name or "Criteria"))
	card.sub:SetText(type(name) == "string" and name or "")
	card.sub:SetShown(type(name) == "string" and name ~= "")
	card.badge:Hide()
	if card.kicker then card.kicker:ClearAllPoints(); card.kicker:SetPoint("TOPLEFT", 68, -7); card.kicker:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, 0) end
	if card.kickerRule then card.kickerRule:ClearAllPoints(); card.kickerRule:SetPoint("TOPLEFT", card.kicker, "BOTTOMLEFT", 0, -2); card.kickerRule:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, 0) end
	if card.title then ns.SetFont(card.title, 13, "OUTLINE"); card.title:ClearAllPoints(); card.title:SetPoint("TOPLEFT", card.kickerRule, "BOTTOMLEFT", 0, -2); card.title:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, 0) end
	if card.sub then card.sub:ClearAllPoints(); card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -2); card.sub:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, 0) end
	card:Show()
	SilenceBlizzardToastEffects(frame)
	PlayToastAnim(card, true)
end

local function RestyleToastFontString(fs, isHeader, accent)
	if not (fs and fs.GetFont and fs.SetFont) then return end
	local _, sz = fs:GetFont()
	local fsz = (not issecret(sz) and type(sz) == "number" and sz > 0) and sz or 12
	ns.SetFont(fs, fsz, "OUTLINE")
	if fs.GetTextColor and fs.SetTextColor then
		local ok, r, g, b, a = pcall(fs.GetTextColor, fs)
		if ok and type(r) == "number" and type(g) == "number" and type(b) == "number"
			and not issecret(r) and not issecret(g) and not issecret(b) then
			-- Parchment-backed toasts (e.g. Housing Endeavor Task Completed) use dark low-saturation ink
			-- that becomes unreadable on our dark card; keep Rare blue / Epic purple loot colors intact!
			local lum = 0.299 * r + 0.587 * g + 0.114 * b
			local hi = math.max(r, g, b)
			if lum < 0.30 and hi < 0.45 then
				local alpha = (type(a) == "number" and not issecret(a) and a > 0) and a or 1
				if isHeader and accent then
					fs:SetTextColor(accent[1] * 0.45 + 0.55, accent[2] * 0.45 + 0.55, accent[3] * 0.45 + 0.55, alpha)
				else
					fs:SetTextColor(0.95, 0.94, 0.90, alpha)
				end
			end
		end
	end
end

local TOAST_HEADER_KEYS = { Title = true, HeaderText = true, Label = true, Unlocked = true }

local function RestyleToastFonts(frame, accent)
	local card, achCard = otherToastCards[frame], toastCards[frame]
	local seen = {}
	for _, k in ipairs({ "Label", "Name", "ItemName", "Title", "Type", "Count", "QuestName", "instanceName", "Amount", "HeaderText", "SubText", "TaskName", "Description" }) do
		local fs = frame[k]
		if fs and not seen[fs] then
			seen[fs] = true
			RestyleToastFontString(fs, TOAST_HEADER_KEYS[k], accent)
		end
	end
	local function scan(obj, depth)
		if not (obj and obj ~= card and obj ~= achCard) then return end
		if obj.GetRegions then
			local ok, regs = pcall(function() return { obj:GetRegions() } end)
			if ok and type(regs) == "table" then
				for _, r in ipairs(regs) do
					if r and not seen[r] and r.IsObjectType and r:IsObjectType("FontString") then
						seen[r] = true
						local isHdr = (r == frame.Title or r == frame.HeaderText or r == frame.Label or r == frame.Unlocked)
						RestyleToastFontString(r, isHdr, accent)
					end
				end
			end
		end
		if (depth or 0) < 3 and obj.GetChildren then
			local okC, kids = pcall(function() return { obj:GetChildren() } end)
			if okC and type(kids) == "table" then
				for _, kid in ipairs(kids) do scan(kid, (depth or 0) + 1) end
			end
		end
	end
	scan(frame, 0)
end

local LOWER_STRATA = {
	TOOLTIP = "FULLSCREEN_DIALOG",
	FULLSCREEN_DIALOG = "FULLSCREEN",
	FULLSCREEN = "DIALOG",
	DIALOG = "HIGH",
	HIGH = "MEDIUM",
	MEDIUM = "LOW",
	LOW = "BACKGROUND",
}

-- Keep the flat toast card strictly BEHIND Blizzard's toast frame and all its text/icons.
-- AlertFrame:AddAlertFrame runs AFTER setUpFunction and updates frame strata/level, which
-- bumps non-fixed child frames to parentLevel + 1 (drawing card.bg over the toast's text!).
local function SyncOtherToastLayer(frame, card)
	if not (frame and card) then return end
	local strata = (frame.GetFrameStrata and frame:GetFrameStrata()) or "DIALOG"
	local lvl = (frame.GetFrameLevel and frame:GetFrameLevel()) or 1
	local cStrata, cLevel
	if lvl >= 2 then
		cStrata, cLevel = strata, lvl - 1
	else
		cStrata = LOWER_STRATA[strata] or "BACKGROUND"
		cLevel = (cStrata == strata) and 0 or 999
	end
	if card.SetFixedFrameStrata then card:SetFixedFrameStrata(true) end
	if card.SetFixedFrameLevel then card:SetFixedFrameLevel(true) end
	if card.SetFrameStrata then card:SetFrameStrata(cStrata) end
	if card.SetFrameLevel then card:SetFrameLevel(cLevel) end
	for _, sub in ipairs({ card.glowHolder, card.flashHolder, card.shine, card.topRail, card.botRail, card.topGlide, card.botGlide }) do
		if sub then
			if sub.SetFixedFrameStrata then sub:SetFixedFrameStrata(true) end
			if sub.SetFixedFrameLevel then sub:SetFixedFrameLevel(true) end
			if sub.SetFrameStrata then sub:SetFrameStrata(cStrata) end
			if sub.SetFrameLevel then sub:SetFrameLevel(cLevel) end
		end
	end
end

local toastOrigH = setmetatable({}, { __mode = "k" })

-- Re-lays out internal icon and text of tall subdued toasts (LootWonAlertFrame, Mount/Pet/Toy,
-- LootUpgrade, etc.) after compacting the frame to 58px / card to 54px so the icon and item name
-- stay cleanly centered inside the card instead of overflowing the bottom border.
local function LayoutCompactToast(frame, card)
	if not (frame and card) then return end
	local iconAnchor
	if frame.lootItem then
		local li = frame.lootItem
		if li.SetSize then li:SetSize(40, 40) end
		if li.ClearAllPoints and li.SetPoint then
			li:ClearAllPoints()
			li:SetPoint("LEFT", card, "LEFT", 10, 0)
		end
		if li.Icon and li.Icon.ClearAllPoints and li.Icon.SetAllPoints then
			li.Icon:ClearAllPoints()
			li.Icon:SetAllPoints(li)
		end
		for _, k in ipairs({ "IconOverlay", "IconOverlay2" }) do
			if li[k] and li[k].ClearAllPoints and li[k].SetAllPoints then
				li[k]:ClearAllPoints()
				li[k]:SetAllPoints(li)
			end
		end
		iconAnchor = li
	elseif frame.Icon and frame.Icon.ClearAllPoints and frame.Icon.SetPoint then
		if frame.Icon.SetSize then frame.Icon:SetSize(40, 40) end
		frame.Icon:ClearAllPoints()
		frame.Icon:SetPoint("LEFT", card, "LEFT", 10, 0)
		if frame.Icon.Texture and frame.Icon.Texture.ClearAllPoints and frame.Icon.Texture.SetAllPoints then
			frame.Icon.Texture:ClearAllPoints()
			frame.Icon.Texture:SetAllPoints(frame.Icon)
		end
		iconAnchor = frame.Icon
	elseif frame.IconTexture and frame.IconTexture.ClearAllPoints and frame.IconTexture.SetPoint then
		if frame.IconTexture.SetSize then frame.IconTexture:SetSize(40, 40) end
		frame.IconTexture:ClearAllPoints()
		frame.IconTexture:SetPoint("LEFT", card, "LEFT", 10, 0)
		iconAnchor = frame.IconTexture
	end

	local leftX = iconAnchor and 58 or 12
	local lbl = frame.Label or frame.Title or frame.Unlocked
	local nameFS = frame.ItemName or frame.Name
	if lbl and nameFS and lbl ~= nameFS and lbl.ClearAllPoints and nameFS.ClearAllPoints then
		lbl:ClearAllPoints()
		lbl:SetPoint("TOPLEFT", card, "TOPLEFT", leftX, -8)
		lbl:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -8)
		if lbl.SetJustifyH then lbl:SetJustifyH("LEFT") end
		if lbl.SetWordWrap then lbl:SetWordWrap(false) end
		ns.SetFont(lbl, 11, "OUTLINE")

		nameFS:ClearAllPoints()
		nameFS:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", 0, -2)
		nameFS:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -10, 6)
		if nameFS.SetJustifyH then nameFS:SetJustifyH("LEFT") end
		if nameFS.SetJustifyV then nameFS:SetJustifyV("MIDDLE") end
		if nameFS.SetWordWrap then nameFS:SetWordWrap(true) end
		if nameFS.SetMaxLines then nameFS:SetMaxLines(2) end
		ns.SetFont(nameFS, 12, "OUTLINE")
	elseif nameFS and nameFS.ClearAllPoints then
		nameFS:ClearAllPoints()
		nameFS:SetPoint("LEFT", card, "LEFT", leftX, 0)
		nameFS:SetPoint("RIGHT", card, "RIGHT", -10, 0)
		if nameFS.SetJustifyH then nameFS:SetJustifyH("LEFT") end
		if nameFS.SetJustifyV then nameFS:SetJustifyV("MIDDLE") end
		if nameFS.SetWordWrap then nameFS:SetWordWrap(true) end
		if nameFS.SetMaxLines then nameFS:SetMaxLines(2) end
	end

	if frame.RollTypeIcon and frame.RollTypeIcon.ClearAllPoints then
		frame.RollTypeIcon:ClearAllPoints()
		frame.RollTypeIcon:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -7)
		if frame.RollValue and frame.RollValue.ClearAllPoints then
			frame.RollValue:ClearAllPoints()
			frame.RollValue:SetPoint("RIGHT", frame.RollTypeIcon, "LEFT", -2, 0)
		end
	end
end
SK.LayoutCompactToast = LayoutCompactToast

function SK.SkinOtherToast(frame, accent, subdued)
	local c = cfg()
	if not (c.enabled and c.otherToasts and frame) then
		local existing = frame and otherToastCards[frame]
		if existing then existing:Hide() end
		return
	end
	local col = accent or TOAST_COLORS.loot
	HideToastRegions(frame, false)
	-- Restyle icon border if present on lootItem / Icon
	if frame.lootItem then
		if frame.lootItem.IconBorder and frame.lootItem.IconBorder.SetAlpha then frame.lootItem.IconBorder:SetAlpha(0) end
		if frame.lootItem.Icon then ns.ZoomIcon(frame.lootItem.Icon) end
	end
	if frame.Icon and frame.Icon.IsObjectType and frame.Icon:IsObjectType("Texture") then
		ns.ZoomIcon(frame.Icon)
	end
	-- Restyle Blizzard toast fonts (and brighten dark parchment-ink text so it reads cleanly)
	RestyleToastFonts(frame, col)
	local fw = (frame.GetWidth and frame:GetWidth()) or 280
	local fh = (frame.GetHeight and frame:GetHeight()) or 64
	if issecret(fw) or type(fw) ~= "number" or fw < 180 then fw = 280 end
	if issecret(fh) or type(fh) ~= "number" or fh < 48 then fh = 64 end
	if not toastOrigH[frame] then toastOrigH[frame] = fh end
	local origH = toastOrigH[frame]
	local cw = math.min(340, math.max(250, fw - 12))
	local ch = subdued and 54 or math.min(80, math.max(58, origH - 10))
	local compact = subdued and origH > 60
	local card = otherToastCards[frame]
	if not card then
		card = CreateToastCard(frame, cw, ch, false)
		card:SetPoint("CENTER", frame, "CENTER", 0, 0)
		card:HookScript("OnHide", function() toastLastAt[frame] = nil end)
		if frame.HookScript then
			frame:HookScript("OnShow", function(f)
				local oc = otherToastCards[f]
				if oc and oc:IsShown() then SyncOtherToastLayer(f, oc) end
			end)
		end
		otherToastCards[frame] = card
	else
		card:SetSize(cw, ch)
		if card.sheen then card.sheen:SetHeight(math.floor(ch * 0.45)) end
	end
	if compact and not (InCombatLockdown and InCombatLockdown()) and frame.SetHeight then
		pcall(frame.SetHeight, frame, 58)
	end
	if compact then pcall(LayoutCompactToast, frame, card) end
	SyncOtherToastLayer(frame, card)
	if not (InCombatLockdown and InCombatLockdown()) and frame.SetScale then
		pcall(frame.SetScale, frame, subdued and MinorToastScale() or ToastScale())
	end
	ApplyToastColors(card, col, subdued)
	card:Show()
	SilenceBlizzardToastEffects(frame)
	PlayToastAnim(card, subdued)
	-- Re-sync layer and fonts one tick later after AlertFrame:AddAlertFrame finishes positioning & showing the toast.
	if C_Timer and C_Timer.After then
		C_Timer.After(0, function()
			if card:IsShown() and frame:IsShown() then
				SyncOtherToastLayer(frame, card)
				HideToastRegions(frame, false)
				RestyleToastFonts(frame, col)
				if compact then pcall(LayoutCompactToast, frame, card) end
			end
		end)
	end
end

local function QualityFromLink(link, fallback)
	if type(link) == "string" and not issecret(link) and C_Item and C_Item.GetItemInfo then
		local ok, _, _, q = pcall(C_Item.GetItemInfo, link)
		if ok and type(q) == "number" and not issecret(q) then return ItemQualityRGB(q, fallback) end
	end
	return fallback
end

-- Per-frame dedupe so hooking both subSystem.setUpFunction and _G[fnName] never double-runs animations.
local function RunToastHandler(handler, frame, ...)
	if frame then
		local now = GetTime and GetTime() or 0
		if toastLastAt[frame] and (now - toastLastAt[frame]) < 0.05 then return end
		toastLastAt[frame] = now
	end
	local ok, err = pcall(handler, frame, ...)
	if not ok then ns.Error(err) end
end

local TOAST_SPECS = {
	{ fn = "AchievementAlertFrame_SetUp", sys = "AchievementAlertSystem", tpl = "AchievementAlertFrameTemplate",
		handler = function(frame, achievementID, alreadyEarned) SK.SkinAchievementToast(frame, achievementID, alreadyEarned) end },
	{ fn = "CriteriaAlertFrame_SetUp", sys = "CriteriaAlertSystem", tpl = "CriteriaAlertFrameTemplate",
		handler = function(frame, achievementID, criteriaString) SK.SkinCriteriaToast(frame, achievementID, criteriaString) end },
	{ fn = "LootWonAlertFrame_SetUp", sys = "LootAlertSystem", tpl = "LootWonAlertFrameTemplate",
		handler = function(frame, link) SK.SkinOtherToast(frame, QualityFromLink(link, TOAST_COLORS.loot), true) end },
	{ fn = "LootUpgradeFrame_SetUp", sys = "LootUpgradeAlertSystem", tpl = "LootUpgradeAlertFrameTemplate",
		handler = function(frame, link) SK.SkinOtherToast(frame, QualityFromLink(link, TOAST_COLORS.loot), true) end },
	{ fn = "LegendaryItemAlertFrame_SetUp", sys = "LegendaryItemAlertSystem", tpl = "LegendaryItemAlertFrameTemplate",
		handler = function(frame) SK.SkinOtherToast(frame, TOAST_COLORS.legendary, false) end },
	{ fn = "MoneyWonAlertFrame_SetUp", sys = "MoneyWonAlertSystem", tpl = "MoneyWonAlertFrameTemplate",
		handler = function(frame) SK.SkinOtherToast(frame, TOAST_COLORS.achievement, true) end },
	{ fn = "HonorAwardedAlertFrame_SetUp", sys = "HonorAwardedAlertSystem", tpl = "HonorAwardedAlertFrameTemplate",
		handler = function(frame) SK.SkinOtherToast(frame, TOAST_COLORS.honor, true) end },
	{ fn = "MonthlyActivityAlertFrame_SetUp", sys = "MonthlyActivityAlertSystem", tpl = "MonthlyActivityAlertFrameTemplate",
		handler = function(frame) SK.SkinOtherToast(frame, TOAST_COLORS.achievement, true) end },
	{ fn = "WorldQuestCompleteAlertFrame_SetUp", sys = "WorldQuestCompleteAlertSystem", tpl = "WorldQuestCompleteAlertFrameTemplate",
		handler = function(frame) SK.SkinOtherToast(frame, TOAST_COLORS.worldquest, true) end },
	{ fn = "GuildChallengeAlertFrame_SetUp", sys = "GuildChallengeAlertSystem", tpl = "GuildChallengeAlertFrameTemplate",
		handler = function(frame) SK.SkinOtherToast(frame, TOAST_COLORS.guild, false) end },
	{ fn = "DungeonCompletionAlertFrame_SetUp", sys = "DungeonCompletionAlertSystem", tpl = "DungeonCompletionAlertFrameTemplate",
		handler = function(frame) SK.SkinOtherToast(frame, TOAST_COLORS.achievement, true) end },
	{ fn = "ScenarioAlertFrame_SetUp", sys = "ScenarioAlertSystem", tpl = "ScenarioAlertFrameTemplate",
		handler = function(frame) SK.SkinOtherToast(frame, TOAST_COLORS.achievement, true) end },
	{ fn = "InitiativeTaskCompleteAlertFrameSystem_SetUp", tpl = "InitiativeTaskCompleteAlertFrameTemplate",
		handler = function(frame) SK.SkinOtherToast(frame, TOAST_COLORS.achievement, true) end },
}
for _, item in ipairs({
	{ fn = "NewMountAlertFrame_SetUp", tpl = "NewMountAlertFrameTemplate" },
	{ fn = "NewPetAlertFrame_SetUp", tpl = "NewPetAlertFrameTemplate" },
	{ fn = "NewToyAlertFrame_SetUp", tpl = "NewToyAlertFrameTemplate" },
	{ fn = "NewCosmeticAlertFrameSystem_SetUp", tpl = "NewCosmeticAlertFrameTemplate" },
	{ fn = "NewWarbandSceneAlertFrame_SetUp", tpl = "NewWarbandSceneAlertFrameTemplate" },
	{ fn = "HousingItemEarnedAlertFrameSystem_SetUp", tpl = "HousingItemEarnedAlertFrameTemplate" },
	{ fn = "NewRecipeLearnedAlertFrame_SetUp", sys = "NewRecipeLearnedAlertSystem", tpl = "NewRecipeLearnedAlertFrameTemplate" },
}) do
	item.handler = function(frame) SK.SkinOtherToast(frame, TOAST_COLORS.collection, true) end
	TOAST_SPECS[#TOAST_SPECS + 1] = item
end

local function HookToastSubSystem(sub, handler)
	if not (type(sub) == "table" and type(sub.setUpFunction) == "function") then return end
	if toastSubHooked[sub] then return end
	toastSubHooked[sub] = true
	hooksecurefunc(sub, "setUpFunction", function(...)
		RunToastHandler(handler, ...)
	end)
end

-- Blizzard captures each *_SetUp function reference inside subSystem.setUpFunction when
-- AlertFrameSystems.lua loads (before addons), so hooksecurefunc("_G_SetUp") alone never fires
-- on live alerts. Hook each subsystem's setUpFunction directly, scan AlertFrame.alertFrameSubSystems,
-- and also keep the global hook + AlertFrame:AddAlertFrame fallback.
local function ScanAlertSubSystems()
	local af = _G.AlertFrame
	if not (af and type(af.alertFrameSubSystems) == "table") then return end
	for _, sub in ipairs(af.alertFrameSubSystems) do
		if type(sub) == "table" and not toastSubHooked[sub] and type(sub.setUpFunction) == "function" then
			local tpl = sub.alertFrameTemplate or (sub.alertFramePool and sub.alertFramePool.frameTemplate)
			for _, spec in ipairs(TOAST_SPECS) do
				local fnRef = spec.fn and _G[spec.fn]
				if (fnRef and sub.setUpFunction == fnRef) or (tpl and spec.tpl and tpl == spec.tpl) then
					HookToastSubSystem(sub, spec.handler)
					break
				end
			end
		end
	end
end

local function InitToastHooks()
	-- 1. Hook each subsystem table directly (both named globals and AlertFrame.alertFrameSubSystems)
	for _, spec in ipairs(TOAST_SPECS) do
		if spec.sys and type(_G[spec.sys]) == "table" then
			HookToastSubSystem(_G[spec.sys], spec.handler)
		end
	end
	ScanAlertSubSystems()

	-- 2. Keep global *_SetUp post-hooks as fallback for direct callers and tests
	for _, spec in ipairs(TOAST_SPECS) do
		if spec.fn and not toastHooked[spec.fn] and type(_G[spec.fn]) == "function" then
			toastHooked[spec.fn] = true
			local h = spec.handler
			hooksecurefunc(spec.fn, function(...)
				RunToastHandler(h, ...)
			end)
		end
	end

	-- 3. Catch any subsystem registered later + silence Blizzard glow/shine after AddAlertFrame
	local af = _G.AlertFrame
	if af and not alertFrameHooked[af] then
		alertFrameHooked[af] = true
		if af.AddQueuedAlertFrameSubSystem then
			hooksecurefunc(af, "AddQueuedAlertFrameSubSystem", function() pcall(ScanAlertSubSystems) end)
		end
		if af.AddSimpleAlertFrameSubSystem then
			hooksecurefunc(af, "AddSimpleAlertFrameSubSystem", function() pcall(ScanAlertSubSystems) end)
		end
		if af.AddAlertFrame then
			hooksecurefunc(af, "AddAlertFrame", function(_, frame)
				if not frame then return end
				-- Fallback if a late-loaded toast frame reached AddAlertFrame without setUpFunction hook
				if not toastLastAt[frame] then
					if frame.id and frame.Unlocked then
						if frame.Shield then
							local already = frame.OldAchievement and frame.OldAchievement.IsShown and frame.OldAchievement:IsShown() or false
							RunToastHandler(SK.SkinAchievementToast, frame, frame.id, already)
						elseif frame.Name then
							local crit = frame.Name.GetText and frame.Name:GetText() or ""
							RunToastHandler(SK.SkinCriteriaToast, frame, frame.id, crit)
						end
					elseif frame.perksActivityID or (frame.HeaderText and frame.Name and frame.Icon) then
						RunToastHandler(function(f) SK.SkinOtherToast(f, TOAST_COLORS.achievement, true) end, frame)
					end
				end
				if (toastCards[frame] and toastCards[frame]:IsShown())
					or (otherToastCards[frame] and otherToastCards[frame]:IsShown()) then
					SilenceBlizzardToastEffects(frame)
				end
			end)
		end
	end
end

-- Auto-screenshot on newly earned achievements (off by default).
local lastShotAt = 0
function SK.OnAchievementEarned(achievementID, alreadyEarned)
	local c = cfg()
	if not c.achievementScreenshot or alreadyEarned then return false end
	if c.achievementScreenshotFoSOnly then
		local pts
		if achievementID and GetAchievementInfo then
			local ok, _, _, p = pcall(GetAchievementInfo, achievementID)
			if ok then pts = p end
		end
		if not SK.IsFeatOfStrength(achievementID, pts) then return false end
	end
	local now = GetTime and GetTime() or 0
	if now - lastShotAt < 2.5 then return false end
	lastShotAt = now
	if C_Timer and C_Timer.After then
		C_Timer.After(0.65, function()
			if Screenshot then pcall(Screenshot) end
		end)
	elseif Screenshot then
		pcall(Screenshot)
	end
	return true
end

-- Stackable interactive preview toasts (click a preview button in Options to compare styles live).
local PREVIEW_TOASTS = {
	achievement = {
		kicker = "ACHIEVEMENT EARNED",
		title  = "Accomplished Angler",
		sub    = "Reward: Title: Salty",
		badge  = "25",
		achievementID = 1516,
		icon   = 136245,
		color  = TOAST_COLORS.achievement,
		subCol = { 1.00, 0.86, 0.35 },
		soundID = 12891, -- classic Achievement Earned fanfare
	},
	fos = {
		kicker = "FEAT OF STRENGTH",
		title  = "Strategist: Midnight Season 2",
		sub    = "Reward: Title: Strategist & Pennant",
		badge  = "fosIcon",
		achievementID = 62950,
		icon   = 135884,
		color  = TOAST_COLORS.fos,
		subCol = { 1.00, 0.72, 0.35 },
		soundID = 12891,
	},
	guild = {
		kicker = "GUILD ACHIEVEMENT",
		title  = "Guild Glory of the Midnight Raider",
		sub    = "Guild Perk · Complete the guild raid meta",
		badge  = "10",
		icon   = 135026,
		color  = TOAST_COLORS.guild,
		subCol = { 0.84, 0.90, 0.45 },
		soundID = 12891,
	},
	loot = {
		kicker = "YOU RECEIVED LOOT",
		title  = "[Jan'thrazet, the Soul Fang]",
		sub    = "Myth 8/8 · Dagger · Item Level 341",
		badge  = nil,
		subdued = true,
		itemID = 271092,
		icon   = 135641,
		color  = TOAST_COLORS.loot,
		titleCol = { 0.78, 0.40, 1.00 },
		subCol = { 0.82, 0.80, 0.74 },
		soundKey = "UI_EPICLOOT_TOAST", soundID = 31578,
	},
	mount = {
		kicker = "NEW MOUNT COLLECTED",
		title  = "Ashes of Al'ar",
		sub    = "Added to your Warband Mount Collection",
		badge  = nil,
		subdued = true,
		itemID = 32458,
		icon   = [[Interface\Icons\INV_Misc_SummerFest_BrazierOrange]],
		color  = TOAST_COLORS.collection,
		titleCol = { 0.65, 0.90, 1.00 },
		subCol = { 0.82, 0.80, 0.74 },
		soundKey = "UI_COSMETIC_ITEM_TOAST_SHOW", soundID = 187694,
	},
}
SK.PREVIEW_TOASTS = PREVIEW_TOASTS

local previewPool = {}
local activePreviews = {}
local movingAlert = false
local alertAnchorHooked = false

local function EnsureToastAnchor()
	if SK.toastAnchor then return SK.toastAnchor end
	local a = CreateFrame("Frame", "StinkieUI_ToastAnchor", UIParent)
	a:SetSize(328, 72)
	a:SetFrameStrata("DIALOG")
	-- Subtle sample card shown while Preview Mode (unlock) is active so the toast spot is unmistakable
	local sample = CreateToastCard(a, 328, 72, true)
	sample:SetAllPoints()
	ApplyToastColors(sample, TOAST_COLORS.achievement, true)
	sample.icon:SetTexture(136245)
	ns.ZoomIcon(sample.icon)
	sample.kicker:SetText("ACHIEVEMENT & ALERT TOASTS")
	sample.title:SetText("Drag to move toast position")
	sample.sub:SetText("Toasts stack from here")
	sample.sub:SetTextColor(1.00, 0.86, 0.35)
	sample.sub:Show()
	SetBadgeText(sample, "25")
	sample:Hide()
	a.sampleCard = sample
	ns:RegisterMover("toasts", a, "Achievement & Alert Toasts",
		function() return cfg().toastPoint end,
		function(p)
			cfg().toastPoint = p
			cfg().toastMove = true
			if SK.ApplyToastAnchor then SK.ApplyToastAnchor() end
			if ns.Options and ns.Options.SyncCurrentPage then ns.Options.SyncCurrentPage() end
		end)
	table.insert(ns.lockCallbacks, function(unlocked)
		if a.sampleCard then
			local c = cfg()
			a.sampleCard:SetShown(unlocked and c.enabled and (c.achievementToasts or c.otherToasts) and true or false)
		end
	end)
	SK.toastAnchor = a
	return a
end

local savedAlertPoint
local function ApplyAlertFramePoint()
	local c = cfg()
	if not (c and c.toastMove and SK.toastAnchor and _G.AlertFrame) then return end
	if InCombatLockdown and InCombatLockdown() then return end
	if EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive() then return end
	if movingAlert then return end
	if not savedAlertPoint and _G.AlertFrame.GetPoint then
		local ok, p, rel, rp, x, y = pcall(_G.AlertFrame.GetPoint, _G.AlertFrame, 1)
		if ok and p and rel ~= SK.toastAnchor then
			savedAlertPoint = { p, rel, rp, x or 0, y or 0 }
		end
	end
	movingAlert = true
	local pt = (c.toastGrowth == "DOWN") and "TOP" or "BOTTOM"
	pcall(_G.AlertFrame.ClearAllPoints, _G.AlertFrame)
	pcall(_G.AlertFrame.SetPoint, _G.AlertFrame, pt, SK.toastAnchor, pt, 0, 0)
	movingAlert = false
end

local function RestoreAlertFramePoint()
	if not (savedAlertPoint and _G.AlertFrame) then return end
	local pt = savedAlertPoint
	savedAlertPoint = nil
	ns:RunOOC("restoreAlertAnchor", function()
		if cfg() and cfg().enabled and cfg().toastMove then return end
		if not _G.AlertFrame or movingAlert then return end
		movingAlert = true
		pcall(_G.AlertFrame.ClearAllPoints, _G.AlertFrame)
		pcall(_G.AlertFrame.SetPoint, _G.AlertFrame, pt[1], pt[2], pt[3], pt[4], pt[5])
		movingAlert = false
	end)
end

local function LayoutPreviewToasts()
	local c = cfg()
	local down = c and c.toastGrowth == "DOWN"
	local uiScale = ns.db.scale or 1
	local anchorScale = ToastScale() * uiScale
	local a = EnsureToastAnchor()
	local useAnchor = c and c.toastMove and a
	if useAnchor then
		a:SetScale(anchorScale)
		ns:ApplyPoint(a, c.toastPoint or { "BOTTOM", 0, 145 })
	end
	for i, p in ipairs(activePreviews) do
		local pScale = (p.isMinor and MinorToastScale() or ToastScale()) * uiScale
		p:SetScale(pScale)
		p:ClearAllPoints()
		if i == 1 then
			if useAnchor then
				local pt = down and "TOP" or "BOTTOM"
				p:SetPoint(pt, a, pt, 0, 0)
			else
				p:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, math.floor(130 / (pScale > 0 and pScale or 1) + 0.5))
			end
		else
			local prev = activePreviews[i - 1]
			if down then
				p:SetPoint("TOP", prev, "BOTTOM", 0, -8)
			else
				p:SetPoint("BOTTOM", prev, "TOP", 0, 8)
			end
		end
	end
end

function SK.ApplyToastAnchor()
	local a = EnsureToastAnchor()
	local c = cfg()
	a:SetScale(ToastScale() * (ns.db.scale or 1))
	ns:ApplyPoint(a, c.toastPoint or { "BOTTOM", 0, 145 })
	-- Always available in Preview Mode whenever toast skins are enabled (dragging auto-enables toastMove)
	a.SUIActive = (c.enabled and (c.achievementToasts or c.otherToasts)) and true or false
	if a.sampleCard then a.sampleCard:SetShown(ns.unlocked and a.SUIActive) end
	if c.toastMove then
		if _G.AlertFrame and not alertAnchorHooked then
			alertAnchorHooked = true
			if _G.AlertFrame.UpdateAnchors then
				hooksecurefunc(_G.AlertFrame, "UpdateAnchors", ApplyAlertFramePoint)
			end
			if _G.AlertFrame.SetPoint then
				hooksecurefunc(_G.AlertFrame, "SetPoint", function()
					if not movingAlert and cfg().toastMove then ApplyAlertFramePoint() end
				end)
			end
		end
		ApplyAlertFramePoint()
	else
		RestoreAlertFramePoint()
	end
	if #activePreviews > 0 then LayoutPreviewToasts() end
end

local function DismissPreviewToast(p)
	for i = #activePreviews, 1, -1 do
		if activePreviews[i] == p then table.remove(activePreviews, i) end
	end
	if p.fadeOutAG then p.fadeOutAG:Stop() end
	p:Hide()
	LayoutPreviewToasts()
end

local function ResolvePreviewIcon(spec)
	if spec.achievementID and GetAchievementInfo then
		local ok, _, _, _, _, _, _, _, _, _, icon = pcall(GetAchievementInfo, spec.achievementID)
		if ok and icon and not issecret(icon) and icon ~= 0 then return icon end
	end
	if spec.itemID then
		if C_Item and C_Item.GetItemIconByID then
			local ok, icon = pcall(C_Item.GetItemIconByID, spec.itemID)
			if ok and icon and not issecret(icon) and icon ~= 0 then return icon end
		elseif GetItemIcon then
			local ok, icon = pcall(GetItemIcon, spec.itemID)
			if ok and icon and not issecret(icon) and icon ~= 0 then return icon end
		end
	end
	return spec.icon
end

function SK.PreviewToast(kind)
	local spec = PREVIEW_TOASTS[kind or "achievement"] or PREVIEW_TOASTS.achievement
	local p
	for _, item in ipairs(previewPool) do
		if not item:IsShown() then p = item; break end
	end
	if not p then
		p = CreateFrame("Button", nil, UIParent)
		p:SetSize(328, 72)
		p:SetFrameStrata("DIALOG")
		p:SetMovable(true)
		p:SetClampedToScreen(true)
		p:RegisterForDrag("LeftButton")
		p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		p.card = CreateToastCard(p, 328, 72, true)
		p.card:SetAllPoints()
		p:SetScript("OnDragStart", function(self)
			self.dragging = true
			if self.fadeOutAG then self.fadeOutAG:Stop() end
			self:SetAlpha(1)
			self:StartMoving()
		end)
		p:SetScript("OnDragStop", function(self)
			if not self.dragging then return end
			self.dragging = nil
			self:StopMovingOrSizing()
			-- Compute the saved point against toastAnchor's own scale (and move dragged toast to slot 1)
			-- so minor-scale or stacked preview toasts never jump on drop.
			local a = EnsureToastAnchor()
			local cx, cy = self:GetCenter()
			local sSelf = (self.GetEffectiveScale and self:GetEffectiveScale()) or 1
			local sAnchor = (a and a.GetEffectiveScale and a:GetEffectiveScale()) or 1
			local pt
			if a and cx and cy and sAnchor > 0 then
				a:ClearAllPoints()
				a:SetPoint("CENTER", UIParent, "BOTTOMLEFT", (cx * sSelf) / sAnchor, (cy * sSelf) / sAnchor)
				pt = ns.CalculatePoint and ns.CalculatePoint(a)
			else
				pt = ns.CalculatePoint and ns.CalculatePoint(self)
			end
			-- Promote dragged preview to slot 1 so it stays right where dropped
			for i = #activePreviews, 1, -1 do
				if activePreviews[i] == self then table.remove(activePreviews, i); break end
			end
			table.insert(activePreviews, 1, self)
			if pt then
				cfg().toastPoint = pt
				cfg().toastMove = true
				if SK.ApplyToastAnchor then SK.ApplyToastAnchor() end
				if ns.Options and ns.Options.SyncCurrentPage then ns.Options.SyncCurrentPage() end
			end
		end)
		p:SetScript("OnEnter", function(self)
			self.hovered = true
			if self.fadeOutAG then self.fadeOutAG:Stop() end
			self:SetAlpha(1)
			if GameTooltip then
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:SetText("Toast Preview", 1, 0.85, 0.30)
				GameTooltip:AddLine("Drag to move where toasts appear. Right-click to dismiss.", 0.9, 0.9, 0.9)
				GameTooltip:Show()
			end
		end)
		p:SetScript("OnLeave", function(self)
			self.hovered = nil
			if GameTooltip then GameTooltip:Hide() end
			local tok = self.token
			if C_Timer and C_Timer.After then
				C_Timer.After(4.0, function()
					if self.token == tok and self:IsShown() and not self.hovered and not self.dragging then
						if self.fadeOutAG then self.fadeOutAG:Play() else DismissPreviewToast(self) end
					end
				end)
			end
		end)
		p:SetScript("OnClick", function(self, btn)
			if self.dragging then return end
			if btn == "RightButton" or btn == nil then DismissPreviewToast(self) end
		end)
		local ag = p:CreateAnimationGroup()
		local fadeIn = ag:CreateAnimation("Alpha")
		fadeIn:SetOrder(1); fadeIn:SetFromAlpha(0); fadeIn:SetToAlpha(1); fadeIn:SetDuration(0.15); fadeIn:SetSmoothing("OUT")
		p.showAG = ag
		local outAG = p:CreateAnimationGroup()
		local fadeOut = outAG:CreateAnimation("Alpha")
		fadeOut:SetOrder(1); fadeOut:SetFromAlpha(1); fadeOut:SetToAlpha(0); fadeOut:SetDuration(0.55); fadeOut:SetSmoothing("IN")
		outAG:SetScript("OnFinished", function() DismissPreviewToast(p) end)
		p.fadeOutAG = outAG
		previewPool[#previewPool + 1] = p
	end

	p.token = (p.token or 0) + 1
	local tok = p.token
	if p.fadeOutAG then p.fadeOutAG:Stop() end
	p:SetAlpha(1)
	local card = p.card
	local rightAnchor = spec.badge and card.badge or card
	local rightPt = spec.badge and "TOPLEFT" or "TOPRIGHT"
	local rightOff = spec.badge and -10 or -12
	if spec.subdued then
		p:SetSize(312, 54)
		if card.sheen then card.sheen:SetHeight(math.floor(54 * 0.45)) end
		if card.iconBox then card.iconBox:SetSize(36, 36) end
		if card.kicker then
			card.kicker:ClearAllPoints()
			card.kicker:SetPoint("TOPLEFT", 14 + 36 + 10, -6)
			card.kicker:SetPoint("TOPRIGHT", rightAnchor, rightPt, rightOff, 0)
		end
		if card.kickerRule then
			card.kickerRule:ClearAllPoints()
			card.kickerRule:SetPoint("TOPLEFT", card.kicker, "BOTTOMLEFT", 0, -2)
			card.kickerRule:SetPoint("TOPRIGHT", rightAnchor, rightPt, rightOff - 6, 0)
		end
		if card.title then
			ns.SetFont(card.title, 13, "OUTLINE")
			card.title:ClearAllPoints()
			card.title:SetPoint("TOPLEFT", card.kickerRule, "BOTTOMLEFT", 0, -2)
			card.title:SetPoint("TOPRIGHT", rightAnchor, rightPt, rightOff, 0)
		end
		if card.sub then
			card.sub:ClearAllPoints()
			card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -2)
			card.sub:SetPoint("TOPRIGHT", rightAnchor, rightPt, rightOff, 0)
		end
	else
		p:SetSize(328, 72)
		if card.sheen then card.sheen:SetHeight(math.floor(72 * 0.45)) end
		if card.iconBox then card.iconBox:SetSize(46, 46) end
		if card.kicker then
			card.kicker:ClearAllPoints()
			card.kicker:SetPoint("TOPLEFT", 14 + 46 + 12, -10)
			card.kicker:SetPoint("TOPRIGHT", rightAnchor, rightPt, rightOff, 0)
		end
		if card.kickerRule then
			card.kickerRule:ClearAllPoints()
			card.kickerRule:SetPoint("TOPLEFT", card.kicker, "BOTTOMLEFT", 0, -2)
			card.kickerRule:SetPoint("TOPRIGHT", rightAnchor, rightPt, rightOff - 8, 0)
		end
		if card.title then
			ns.SetFont(card.title, 15, "OUTLINE")
			card.title:ClearAllPoints()
			card.title:SetPoint("TOPLEFT", card.kickerRule, "BOTTOMLEFT", 0, -3)
			card.title:SetPoint("TOPRIGHT", rightAnchor, rightPt, rightOff, 0)
		end
		if card.sub then
			card.sub:ClearAllPoints()
			card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
			card.sub:SetPoint("TOPRIGHT", rightAnchor, rightPt, rightOff, 0)
		end
	end
	ApplyToastColors(card, spec.color, spec.subdued)
	card.icon:SetTexture(ResolvePreviewIcon(spec))
	ns.ZoomIcon(card.icon)
	card.kicker:SetText(spec.kicker)
	card.title:SetText(spec.title)
	if spec.titleCol then
		card.title:SetTextColor(spec.titleCol[1], spec.titleCol[2], spec.titleCol[3])
	else
		card.title:SetTextColor(1, 1, 1)
	end
	card.sub:SetText(spec.sub or "")
	card.sub:SetShown(spec.sub ~= nil and spec.sub ~= "")
	if spec.subCol then card.sub:SetTextColor(spec.subCol[1], spec.subCol[2], spec.subCol[3]) end
	if spec.badge == "fosIcon" then
		card.badge:Show()
		SetFoSBadgeIcon(card)
	elseif spec.badge then
		card.badge:Show()
		SetBadgeText(card, spec.badge)
	else
		card.badge:Hide()
	end
	p.isMinor = spec.subdued and true or false
	table.insert(activePreviews, p)
	while #activePreviews > 4 do DismissPreviewToast(activePreviews[1]) end
	LayoutPreviewToasts()
	p:Show()
	if p.showAG then p.showAG:Stop(); p.showAG:Play() end
	PlayToastAnim(card, spec.subdued)
	if PlaySound then
		local kit = (spec.soundKey and SOUNDKIT and SOUNDKIT[spec.soundKey]) or spec.soundID
		if kit then pcall(PlaySound, kit, "Master") end
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(7.2, function()
			if p.token == tok and p:IsShown() and not p.hovered and not p.dragging then
				if p.fadeOutAG then p.fadeOutAG:Play() else DismissPreviewToast(p) end
			end
		end)
	end
	return p
end

---------------------------------------------------------------------------
-- Achievement Window Cards (flat Stinkie toast-matching style)
-- Weak-keyed tables only (zero fields written onto Blizzard's ScrollBox
-- buttons), preserves all Blizzard height/expand/criteria/tooltip mechanics.
---------------------------------------------------------------------------
local achCards = setmetatable({}, { __mode = "k" })
local achScrollHooked = setmetatable({}, { __mode = "k" })
local achSummaryStyled = setmetatable({}, { __mode = "k" })
local achStatRows = setmetatable({}, { __mode = "k" })
local achCriteriaHooked = false
local achSummaryHooked = false
local achScaleHooked = false

local ACH_CARD_COLORS = {
	incomplete = { 0.38, 0.38, 0.42 }, -- muted slate for unearned
}

local ACH_HIDE_TEXTURES = {
	"Background", "TitleBar", "Glow",
	"BottomLeftTsunami", "BottomRightTsunami", "TopLeftTsunami", "TopRightTsunami",
	"BottomTsunami1", "TopTsunami1", "GuildCornerL", "GuildCornerR", "RewardBackground",
}

-- Physical 1-pixel thickness in region's current coordinate space, nudged slightly above 1.0
-- physical px so thin borders never collapse to 0px at non-1.0 window scales or fractional scroll offsets.
local function CardPixel(region)
	local eff = region and region.GetEffectiveScale and region:GetEffectiveScale()
	local ph
	if GetPhysicalScreenSize then
		local _, h = GetPhysicalScreenSize()
		ph = h
	end
	if type(eff) == "number" and eff > 0 and type(ph) == "number" and ph > 0 then
		return (768 / ph / eff) * 1.08
	end
	return (ns.Pixel and region and ns.Pixel(region) or 1) * 1.08
end

local function ResizeEdgeSet(edges, thickness, target, ins)
	if not edges then return end
	local d = ins or 0
	if target then
		edges[1]:ClearAllPoints()
		edges[1]:SetPoint("TOPLEFT", target, "TOPLEFT", d, -d)
		edges[1]:SetPoint("TOPRIGHT", target, "TOPRIGHT", -d, -d)
		edges[2]:ClearAllPoints()
		edges[2]:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", d, d)
		edges[2]:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", -d, d)
		edges[3]:ClearAllPoints()
		edges[3]:SetPoint("TOPLEFT", target, "TOPLEFT", d, -d)
		edges[3]:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", d, d)
		edges[4]:ClearAllPoints()
		edges[4]:SetPoint("TOPRIGHT", target, "TOPRIGHT", -d, -d)
		edges[4]:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", -d, d)
	end
	edges[1]:SetHeight(thickness)
	edges[2]:SetHeight(thickness)
	edges[3]:SetWidth(thickness)
	edges[4]:SetWidth(thickness)
end

local function MakeEdgeSetAnchored(parent, target, layer, sublevel, thickness, ins)
	local edges = {}
	for i = 1, 4 do
		local t = parent:CreateTexture(nil, layer, nil, sublevel)
		if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
		if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
		edges[i] = t
	end
	ResizeEdgeSet(edges, thickness, target, ins)
	return edges
end

local function SyncCardBorderScale(btn)
	local card = achCards[btn]
	if not card then return end
	local eff = (btn.GetEffectiveScale and btn:GetEffectiveScale()) or 1
	if card.lastScale == eff then return end
	card.lastScale = eff
	local px = CardPixel(btn)
	ResizeEdgeSet(card.borders, px, card.bg, 0)
	if card.iconBorder and btn.Icon and btn.Icon.texture then
		ResizeEdgeSet(card.iconBorder, px, btn.Icon.texture, -px)
	end
	if card.badgeBorders and card.badgeBg then
		ResizeEdgeSet(card.badgeBorders, px, card.badgeBg, 0)
	end
	if card.hlEdges then
		ResizeEdgeSet(card.hlEdges, px * 2, card.bg, 0)
	end
end

local function SyncAchievementBorderScales()
	for btn in pairs(achCards) do pcall(SyncCardBorderScale, btn) end
	for bar, info in pairs(achSummaryStyled) do
		if type(info) == "table" and info.edges then
			local eff = (bar.GetEffectiveScale and bar:GetEffectiveScale()) or 1
			if info.lastScale ~= eff then
				info.lastScale = eff
				local px = CardPixel(bar)
				ResizeEdgeSet(info.edges, px, bar, 0)
				if info.hlEdges then ResizeEdgeSet(info.hlEdges, px, bar, 0) end
			end
		end
	end
	local af = _G.AchievementFrame
	if af and af.SUISkin then ns.UpdateBackdrop(af.SUISkin) end
	if ns.RefreshCloseButtons then ns.RefreshCloseButtons() end
end
SK.SyncAchievementBorderScales = SyncAchievementBorderScales

local function AchievementCardAccent(btn)
	local completed = btn.completed or (btn.isSummary and btn.saturatedStyle ~= nil)
	if not completed then return ACH_CARD_COLORS.incomplete, false end
	if btn.saturatedStyle == "guild" then return TOAST_COLORS.guild, true end
	if SK.IsLegacyAchievement(btn.id) then
		return TOAST_COLORS.legacy, true
	end
	local pts = btn.Shield and btn.Shield.Points and btn.Shield.Points:GetText()
	local numPts = tonumber(pts)
	if SK.IsFeatOfStrength(btn.id, numPts == nil and 0 or numPts) then
		return TOAST_COLORS.fos, true
	end
	return TOAST_COLORS.achievement, true
end

local function PaintAchievementCard(btn)
	local card = achCards[btn]
	if not card then return end
	SyncCardBorderScale(btn)
	-- Re-hide Blizzard textures that Init / Saturate / Desaturate / Expand re-show or re-alpha
	for _, k in ipairs(ACH_HIDE_TEXTURES) do Hide(btn[k]) end
	HideBackdropEdges(btn)
	if btn.Icon then
		Hide(btn.Icon.frame)
		Hide(btn.Icon.bling)
		if btn.Icon.texture then ns.ZoomIcon(btn.Icon.texture) end
	end
	if btn.Shield then Hide(btn.Shield.Icon) end

	local accent, completed = AchievementCardAccent(btn)
	local r, g, b = accent[1], accent[2], accent[3]
	local bgCol = Color()
	local bgAlpha = completed and 0.94 or 0.78
	card.bg:SetColorTexture(bgCol[1], bgCol[2], bgCol[3], bgAlpha)

	local sheenTop = completed and 0.16 or 0.06
	if card.sheen.SetGradient and CreateColor then
		card.sheen:SetColorTexture(1, 1, 1, 1)
		card.sheen:SetGradient("VERTICAL", CreateColor(r, g, b, 0.00), CreateColor(r, g, b, sheenTop))
	else
		card.sheen:SetColorTexture(r, g, b, sheenTop * 0.5)
	end

	card.stripe:SetColorTexture(r, g, b, completed and 0.95 or 0.45)
	local bAlpha = completed and 0.80 or 0.42
	for i = 1, 4 do card.borders[i]:SetColorTexture(r, g, b, bAlpha) end
	if card.iconBorder then
		for i = 1, 4 do card.iconBorder[i]:SetColorTexture(r, g, b, completed and 0.90 or 0.45) end
	end

	-- Reward footer strip mirrors Blizzard's Reward visibility without touching its anchors
	local hasReward = btn.Reward and btn.Reward:IsShown() and true or false
	card.rewardBar:SetShown(hasReward)
	if hasReward then
		card.rewardBar:SetColorTexture(r, g, b, completed and 0.11 or 0.05)
	end

	-- Clean flat points badge behind Shield.Points (hidden for 0-point / empty points)
	if card.badgeBg and btn.Shield and btn.Shield.Points then
		local txt = btn.Shield.Points:GetText()
		local hasPts = txt ~= nil and txt ~= ""
		card.badgeBg:SetShown(hasPts)
		for i = 1, 4 do card.badgeBorders[i]:SetShown(hasPts) end
		if hasPts then
			card.badgeBg:SetColorTexture(r, g, b, completed and 0.14 or 0.07)
			for i = 1, 4 do card.badgeBorders[i]:SetColorTexture(r, g, b, completed and 0.78 or 0.40) end
			if completed then
				btn.Shield.Points:SetTextColor(math.min(1, r + 0.18), math.min(1, g + 0.18), math.min(1, b + 0.18))
			else
				btn.Shield.Points:SetTextColor(0.68, 0.68, 0.70)
			end
		end
	end

	-- Readable light text on our dark card (overrides Blizzard's black text on completed parchment).
	-- Apply SetFont only once per pooled button (or after a global font change) to avoid glyph relayout on scroll.
	local curFont = ns.GetFontPath and ns.GetFontPath() or true
	local needFont = card.fontPath ~= curFont
	if needFont then card.fontPath = curFont end
	if btn.Label then
		if needFont then
			ns.SetFont(btn.Label, 13, "OUTLINE")
			btn.Label:SetShadowOffset(0, 0)
		end
		if completed then
			btn.Label:SetTextColor(1.00, 0.98, 0.92)
		else
			btn.Label:SetTextColor(0.72, 0.72, 0.75)
		end
	end
	for _, k in ipairs({ "Description", "HiddenDescription" }) do
		local fs = btn[k]
		if fs then
			if needFont then
				ns.SetFont(fs, 11, "")
				fs:SetShadowOffset(1, -1)
			end
			if completed then
				fs:SetTextColor(0.86, 0.84, 0.80)
			else
				fs:SetTextColor(0.66, 0.66, 0.70)
			end
		end
	end
	if btn.Reward then
		if needFont then
			ns.SetFont(btn.Reward, 10, "OUTLINE")
			btn.Reward:SetShadowOffset(0, 0)
		end
		if completed then
			btn.Reward:SetTextColor(1.00, 0.84, 0.30)
		else
			btn.Reward:SetTextColor(0.72, 0.65, 0.44)
		end
	end
	if needFont then
		if btn.DateCompleted then
			ns.SetFont(btn.DateCompleted, 10, "OUTLINE")
			btn.DateCompleted:SetTextColor(0.78, 0.74, 0.66)
		end
		if btn.Shield and btn.Shield.DateCompleted then
			ns.SetFont(btn.Shield.DateCompleted, 10, "OUTLINE")
			btn.Shield.DateCompleted:SetTextColor(0.78, 0.74, 0.66)
		end
	end
	if card.hlEdges then
		for i = 1, 4 do card.hlEdges[i]:SetColorTexture(math.min(1, r + 0.18), math.min(1, g + 0.18), math.min(1, b + 0.18), 0.95) end
		if card.hlWash then card.hlWash:SetColorTexture(r, g, b, 0.08) end
	end
end

local function StyleAchievementCard(btn)
	if not btn then return end
	if not achCards[btn] then
		local px = CardPixel(btn)
		local eff = (btn.GetEffectiveScale and btn:GetEffectiveScale()) or 1
		-- Draw directly on btn's BACKGROUND/ARTWORK layers so Blizzard's OVERLAY text & child frames stay on top
		local bg = btn:CreateTexture(nil, "BACKGROUND", nil, -8)
		bg:SetPoint("TOPLEFT", 2, -2)
		bg:SetPoint("BOTTOMRIGHT", -2, 2)

		local sheen = btn:CreateTexture(nil, "BACKGROUND", nil, -6)
		sheen:SetPoint("TOPLEFT", bg, "TOPLEFT", 0, 0)
		sheen:SetPoint("TOPRIGHT", bg, "TOPRIGHT", 0, 0)
		sheen:SetHeight(btn.isSummary and 26 or 48)

		local rewardBar = btn:CreateTexture(nil, "BACKGROUND", nil, -5)
		rewardBar:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT", 3, 0)
		rewardBar:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT", 0, 0)
		rewardBar:SetHeight(20)
		rewardBar:Hide()

		local stripe = btn:CreateTexture(nil, "ARTWORK", nil, 1)
		stripe:SetPoint("TOPLEFT", bg, "TOPLEFT", 0, 0)
		stripe:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT", 0, 0)
		stripe:SetWidth(3)

		local borders = MakeEdgeSetAnchored(btn, bg, "ARTWORK", 2, px, 0)

		local iconBorder
		if btn.Icon and btn.Icon.texture then
			iconBorder = MakeEdgeSetAnchored(btn.Icon, btn.Icon.texture, "OVERLAY", 2, px, -px)
		end

		local badgeBg, badgeBorders
		if btn.Shield and btn.Shield.Points then
			ns.SetFont(btn.Shield.Points, btn.isSummary and 12 or 13, "OUTLINE")
			badgeBg = btn.Shield:CreateTexture(nil, "BACKGROUND", nil, -1)
			badgeBg:SetSize(btn.isSummary and 34 or 38, btn.isSummary and 24 or 28)
			badgeBg:SetPoint("CENTER", btn.Shield.Points, "CENTER", 0, 0)
			badgeBorders = MakeEdgeSetAnchored(btn.Shield, badgeBg, "BORDER", 1, px, 0)
		end

		local hlEdges, hlWash
		if btn.Highlight then
			for _, k in ipairs({ "TopLeft", "BottomLeft", "TopRight", "BottomRight", "Top", "Bottom", "Left", "Right" }) do
				Hide(btn.Highlight[k])
			end
			hlWash = btn.Highlight:CreateTexture(nil, "BACKGROUND", nil, -1)
			hlWash:SetPoint("TOPLEFT", btn, "TOPLEFT", 3, -3)
			hlWash:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -3, 3)
			hlEdges = MakeEdgeSetAnchored(btn.Highlight, bg, "OVERLAY", 3, px * 2, 0)
		end

		achCards[btn] = {
			bg = bg, sheen = sheen, rewardBar = rewardBar, stripe = stripe, borders = borders,
			iconBorder = iconBorder, badgeBg = badgeBg, badgeBorders = badgeBorders,
			hlEdges = hlEdges, hlWash = hlWash, lastScale = eff,
		}

		for _, method in ipairs({ "Init", "Saturate", "Desaturate", "Expand", "Collapse" }) do
			if btn[method] then
				hooksecurefunc(btn, method, function(self) pcall(PaintAchievementCard, self) end)
			end
		end
	end
	PaintAchievementCard(btn)
end
SK.StyleAchievementCard = StyleAchievementCard

local function FixAchievementCriteriaColors(objectivesFrame)
	if not objectivesFrame then return end
	if objectivesFrame.criterias then
		for _, crit in ipairs(objectivesFrame.criterias) do
			if crit and crit.Name and crit:IsShown() then
				if objectivesFrame.completed and (not crit.Check or crit.Check:IsShown()) then
					crit.Name:SetTextColor(0.55, 0.92, 0.55, 1)
					crit.Name:SetShadowOffset(1, -1)
				end
			end
		end
	end
	if objectivesFrame.metas then
		for _, meta in ipairs(objectivesFrame.metas) do
			if meta and meta.Label and meta:IsShown() then
				if objectivesFrame.completed and (not meta.Check or meta.Check:IsShown()) then
					meta.Label:SetTextColor(0.55, 0.92, 0.55, 1)
					meta.Label:SetShadowOffset(1, -1)
				end
			end
		end
	end
end
SK.FixAchievementCriteriaColors = FixAchievementCriteriaColors

local function SkinSummaryHeader(hdr, bgTex, titleFS)
	if not hdr then return end
	Hide(bgTex)
	if not achSummaryStyled[hdr] then
		achSummaryStyled[hdr] = true
		local bg = hdr:CreateTexture(nil, "BACKGROUND", nil, -6)
		bg:SetPoint("TOPLEFT", hdr, "TOPLEFT", 14, 0)
		bg:SetPoint("BOTTOMRIGHT", hdr, "BOTTOMRIGHT", -14, 0)
		local pd = ns.BRAND.plumDark
		bg:SetColorTexture(pd[1], pd[2], pd[3], 0.85)
		local line = hdr:CreateTexture(nil, "ARTWORK", nil, 1)
		line:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT")
		line:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT")
		line:SetHeight(1)
		line:SetColorTexture(1.00, 0.80, 0.22, 0.60)
	end
	if titleFS then
		ns.SetFont(titleFS, 13, "OUTLINE")
		titleFS:SetShadowOffset(0, 0)
		titleFS:SetTextColor(1.00, 0.86, 0.35)
	end
end

local function SkinSummaryBar(bar, isTotal)
	if not bar then return end
	local name = bar.GetName and bar:GetName()
	if name then
		for _, s in ipairs({ "Left", "Right", "Middle", "FillBar" }) do Hide(_G[name .. s]) end
	end
	if bar.SetStatusBarTexture then bar:SetStatusBarTexture(ns.TEXTURE) end
	if bar.SetStatusBarColor then
		if isTotal then
			bar:SetStatusBarColor(0.58, 0.43, 0.11, 0.90)
		else
			bar:SetStatusBarColor(0.14, 0.44, 0.22, 0.88)
		end
	end
	if not achSummaryStyled[bar] then
		local px = CardPixel(bar)
		local eff = (bar.GetEffectiveScale and bar:GetEffectiveScale()) or 1
		local track = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
		track:SetAllPoints()
		local bgCol = Color()
		track:SetColorTexture(bgCol[1], bgCol[2], bgCol[3], 0.92)
		local edges = MakeEdgeSetAnchored(bar, bar, "ARTWORK", 2, px, 0)
		for i = 1, 4 do
			if isTotal then
				edges[i]:SetColorTexture(1.00, 0.80, 0.22, 0.65)
			else
				edges[i]:SetColorTexture(0.32, 0.30, 0.28, 0.90)
			end
		end
		local hlEdges
		local hl = name and _G[name .. "ButtonHighlight"]
		if hl then
			for _, s in ipairs({ "Left", "Right", "Middle" }) do Hide(_G[name .. "ButtonHighlight" .. s]) end
			local wash = hl:CreateTexture(nil, "BACKGROUND", nil, -1)
			wash:SetAllPoints()
			wash:SetColorTexture(1.00, 0.80, 0.22, 0.12)
			hlEdges = MakeEdgeSetAnchored(hl, bar, "OVERLAY", 3, px, 0)
			for i = 1, 4 do hlEdges[i]:SetColorTexture(1.00, 0.80, 0.22, 0.85) end
		end
		achSummaryStyled[bar] = { edges = edges, hlEdges = hlEdges, lastScale = eff }
	end
	local label = bar.Label or (name and _G[name .. "Title"])
	if label then
		label:ClearAllPoints()
		label:SetPoint("LEFT", bar, "LEFT", 8, 0)
		ns.SetFont(label, 11, "OUTLINE")
		label:SetShadowOffset(0, 0)
		local c = ns.BRAND.cream
		label:SetTextColor(c[1], c[2], c[3])
	end
	local text = bar.Text or (name and _G[name .. "Text"])
	if text then
		text:ClearAllPoints()
		text:SetPoint("RIGHT", bar, "RIGHT", -8, 0)
		ns.SetFont(text, 11, "OUTLINE")
		text:SetShadowOffset(0, 0)
		text:SetTextColor(1, 1, 1)
	end
end

local function StyleSummaryRecentCards()
	for i = 1, 6 do
		local btn = _G["AchievementFrameSummaryAchievement" .. i]
		if btn then pcall(StyleAchievementCard, btn) end
	end
end

local function SkinAchievementSummary()
	local summary = _G.AchievementFrameSummary
	if not summary then return end
	Hide(summary.Background)
	if summary.GetChildren then
		for _, child in ipairs({ summary:GetChildren() }) do
			if child and (child.TopLeftCorner or child.NineSlice) then HideBackdropEdges(child) end
		end
	end
	SkinSummaryHeader(_G.AchievementFrameSummaryAchievementsHeader,
		_G.AchievementFrameSummaryAchievementsHeaderHeader,
		_G.AchievementFrameSummaryAchievementsHeaderTitle)
	SkinSummaryHeader(_G.AchievementFrameSummaryCategoriesHeader,
		_G.AchievementFrameSummaryCategoriesHeaderTexture,
		_G.AchievementFrameSummaryCategoriesHeaderTitle)
	SkinSummaryBar(_G.AchievementFrameSummaryCategoriesStatusBar, true)
	for i = 1, 12 do
		SkinSummaryBar(_G["AchievementFrameSummaryCategoriesCategory" .. i], false)
	end
	StyleSummaryRecentCards()
	if not achSummaryHooked and _G.AchievementFrameSummary_UpdateAchievements then
		achSummaryHooked = true
		hooksecurefunc("AchievementFrameSummary_UpdateAchievements", function()
			StyleSummaryRecentCards()
		end)
	end
end
SK.SkinAchievementSummary = SkinAchievementSummary

local function PaintAchievementStatRow(row, elementData)
	local st = achStatRows[row]
	if not st then return end
	for _, k in ipairs({ "Background", "Left", "Middle", "Right" }) do Hide(row[k]) end
	local curFont = ns.GetFontPath and ns.GetFontPath() or true
	local needFont = st.fontPath ~= curFont
	if needFont then st.fontPath = curFont end
	if row.isHeader then
		local pd = ns.BRAND.plumDark
		st.bg:SetColorTexture(pd[1], pd[2], pd[3], 0.90)
		st.line:SetColorTexture(1.00, 0.80, 0.22, 0.65)
		st.line:Show()
		if row.Title then
			if needFont then
				ns.SetFont(row.Title, 13, "OUTLINE")
				row.Title:SetShadowOffset(0, 0)
			end
			row.Title:SetTextColor(1.00, 0.86, 0.35)
		end
	else
		local alt = elementData and elementData.colorIndex == 1
		if alt then
			st.bg:SetColorTexture(1, 1, 1, 0.05)
		else
			st.bg:SetColorTexture(0, 0, 0, 0.20)
		end
		st.line:Hide()
		local fs = row.Text or (row.GetFontString and row:GetFontString())
		if fs then
			if needFont then
				ns.SetFont(fs, 11, "")
				fs:SetShadowOffset(1, -1)
			end
			fs:SetTextColor(0.88, 0.86, 0.82)
		end
		if row.Value then
			if needFont then
				ns.SetFont(row.Value, 11, "OUTLINE")
				row.Value:SetShadowOffset(0, 0)
			end
			local txt = row.Value:GetText()
			if not txt or txt == "" or txt == "--" then
				row.Value:SetTextColor(0.48, 0.48, 0.52)
			else
				row.Value:SetTextColor(1.00, 0.86, 0.35)
			end
		end
	end
end

local function StyleAchievementStatRow(row, elementData)
	if not row then return end
	if not achStatRows[row] then
		local bg = row:CreateTexture(nil, "BACKGROUND", nil, -6)
		bg:SetPoint("TOPLEFT", 1, -1)
		bg:SetPoint("BOTTOMRIGHT", -1, 1)
		local line = row:CreateTexture(nil, "ARTWORK", nil, 1)
		line:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT")
		line:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT")
		line:SetHeight(1)
		line:Hide()
		achStatRows[row] = { bg = bg, line = line }
		if row.Init then
			hooksecurefunc(row, "Init", function(self, data) pcall(PaintAchievementStatRow, self, data) end)
		end
	end
	PaintAchievementStatRow(row, elementData)
end
SK.StyleAchievementStatRow = StyleAchievementStatRow

local function SkinAchievementStats()
	local stats = _G.AchievementFrameStats
	if not stats then return end
	Hide(stats.Background)
	HideBackdropEdges(stats)
	if stats.GetChildren then
		for _, child in ipairs({ stats:GetChildren() }) do
			if child and child ~= stats.ScrollBox and child ~= stats.ScrollBar then
				HideBackdropEdges(child)
				Strip(child)
			end
		end
	end
	local sb = stats.ScrollBox
	if sb then
		if sb.ForEachFrame then
			sb:ForEachFrame(function(row) pcall(StyleAchievementStatRow, row) end)
		end
		if not achScrollHooked[sb] then
			achScrollHooked[sb] = true
			if sb.Update then
				hooksecurefunc(sb, "Update", function(self)
					if self.ForEachFrame then
						self:ForEachFrame(function(row)
							if not achStatRows[row] then pcall(StyleAchievementStatRow, row) end
						end)
					end
				end)
			end
		end
	end
end
SK.SkinAchievementStats = SkinAchievementStats

SkinAchievementCards = function()
	local achList = _G.AchievementFrameAchievements
	local sb = achList and achList.ScrollBox
	if sb then
		if sb.ForEachFrame then
			sb:ForEachFrame(function(btn) pcall(StyleAchievementCard, btn) end)
		end
		if not achScrollHooked[sb] then
			achScrollHooked[sb] = true
			if sb.Update then
				hooksecurefunc(sb, "Update", function(self)
					if self.ForEachFrame then
						self:ForEachFrame(function(btn)
							if not achCards[btn] then pcall(StyleAchievementCard, btn) end
						end)
					end
				end)
			end
		end
	end
	if not achCriteriaHooked and _G.AchievementObjectives_DisplayCriteria then
		achCriteriaHooked = true
		hooksecurefunc("AchievementObjectives_DisplayCriteria", function(objectivesFrame)
			pcall(FixAchievementCriteriaColors, objectivesFrame)
		end)
	end
	if not achScaleHooked and _G.AchievementFrame and _G.AchievementFrame.SetScale then
		achScaleHooked = true
		hooksecurefunc(_G.AchievementFrame, "SetScale", function()
			pcall(SyncAchievementBorderScales)
		end)
	end
	pcall(SkinAchievementSummary)
	pcall(SkinAchievementStats)
end

---------------------------------------------------------------------------
-- Overlay Player Castbar (Changing Talents / Activating Specialization / Crafting)
-- Weak-keyed storage only (zero fields written onto Blizzard's statusbar).
-- Restyles Blizzard's OverlayPlayerCastingBarFrame to match the flat Stinkie player castbar.
---------------------------------------------------------------------------
local overlayBarSkins = setmetatable({}, { __mode = "k" })
local OVERLAY_CAST_HIDE = {
	"Border", "TextBorder", "Background", "DropShadow", "Spark", "Flash", "ChargeFlash",
	"StandardGlow", "CraftGlow", "ChannelShadow", "InterruptGlow", "ChargeGlow",
	"EnergyGlow", "Flakes01", "Flakes02", "Flakes03", "BaseGlow", "WispGlow",
	"Sparkles01", "Sparkles02", "Shine", "BorderShield",
}

local function ApplyOverlayCastbar(bar)
	if not bar then return end
	local st = overlayBarSkins[bar]
	if not st then return end
	for _, k in ipairs(OVERLAY_CAST_HIDE) do Hide(bar[k]) end
	bar:SetStatusBarTexture(ns.TEXTURE)
	local tex = bar:GetStatusBarTexture()
	local col = ns.db.colors and ns.db.colors.castInterruptible or { 0.85, 0.68, 0.16 }
	if tex then tex:SetVertexColor(col[1], col[2], col[3], 1) end
	local pcfg = ns.db.units and ns.db.units.player and ns.db.units.player.castbar
	local h = math.max(18, math.min(28, tonumber(pcfg and pcfg.height) or 20))
	local w = math.max(208, math.min(280, tonumber(pcfg and pcfg.width) or 220))
	if not (InCombatLockdown() and bar.IsProtected and bar:IsProtected()) then
		bar:SetSize(w, h)
	end
	local bgc = ns.db.colors and ns.db.colors.healthBackground or { 0.08, 0.08, 0.09, 0.92 }
	st.bg:SetColorTexture(bgc[1], bgc[2], bgc[3], bgc[4] or 0.92)
	if bar.Text then
		bar.Text:ClearAllPoints()
		bar.Text:SetPoint("CENTER", bar, "CENTER", 0, 0)
		bar.Text:SetJustifyH("CENTER")
		ns.ApplyText(bar.Text, (pcfg and pcfg.textStyle) or ns.TextDefaults(11))
	end
end

local function SkinOverlayCastbar()
	local bar = _G.OverlayPlayerCastingBarFrame
	if not bar then return end
	if not overlayBarSkins[bar] then
		local px = ns.Pixel and ns.Pixel(bar) or 1
		local bg = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
		bg:SetAllPoints()
		local borders = MakeEdgeSetAnchored(bar, bar, "OVERLAY", 6, px, -px)
		for i = 1, 4 do borders[i]:SetColorTexture(0, 0, 0, 1) end
		overlayBarSkins[bar] = { bg = bg, borders = borders }
		if bar.StartReplacingPlayerBarAt then
			hooksecurefunc(bar, "StartReplacingPlayerBarAt", function(self) pcall(ApplyOverlayCastbar, self) end)
		end
		if bar.SetLook then
			hooksecurefunc(bar, "SetLook", function(self) pcall(ApplyOverlayCastbar, self) end)
		end
		bar:HookScript("OnShow", function(self) pcall(ApplyOverlayCastbar, self) end)
		bar:HookScript("OnEvent", function(self, ev)
			if ev == "UNIT_SPELLCAST_START" or ev == "UNIT_SPELLCAST_CHANNEL_START" or ev == "UNIT_SPELLCAST_EMPOWER_START" then
				pcall(function()
					local shown = self:IsShown()
					if not issecret(shown) and shown then ApplyOverlayCastbar(self) end
				end)
			end
		end)
	end
	pcall(ApplyOverlayCastbar, bar)
end
SK.InitToastHooks = InitToastHooks
SK.SkinOverlayCastbar = SkinOverlayCastbar

-- Hide Blizzard's left-side Party / Raid Control Bar zero-taint via alpha + click-through (never :Hide()).
-- Tracks SK.raidMgrHidden so Blizzard's frame is never touched when hideRaidManager is off, and records
-- which children originally had mouse enabled so un-hiding never makes non-interactive overlays clickable.
local raidMgrMouseWasOn = setmetatable({}, { __mode = "k" })
local function SetFrameTreeMouse(obj, enabled, depth)
	if not obj then return end
	if obj.EnableMouse and not (obj.IsProtected and obj:IsProtected() and InCombatLockdown()) then
		if not enabled then
			if obj.IsMouseEnabled then
				local ok, wasOn = pcall(obj.IsMouseEnabled, obj)
				if ok and not issecret(wasOn) and wasOn then raidMgrMouseWasOn[obj] = true end
			else
				raidMgrMouseWasOn[obj] = true
			end
			pcall(obj.EnableMouse, obj, false)
		elseif raidMgrMouseWasOn[obj] then
			raidMgrMouseWasOn[obj] = nil
			pcall(obj.EnableMouse, obj, true)
		end
	end
	if (depth or 0) < 3 and obj.GetChildren then
		local ok, kids = pcall(function() return { obj:GetChildren() } end)
		if ok and type(kids) == "table" then
			for _, kid in ipairs(kids) do SetFrameTreeMouse(kid, enabled, (depth or 0) + 1) end
		end
	end
end

local function ShouldHideRaidManager()
	local c = cfg()
	if c and c.hideRaidManager then return true end
	if ns.Modules and ns.Modules.Loaded and not ns.Modules.Loaded("misc") then return false end
	local ub = ns.db and ns.db.misc and ns.db.misc.utilityBar
	if ub and ub.where == "never" then return true end
	return false
end

local function ApplyRaidManagerVisibilityNow()
	local mgr = _G.CompactRaidFrameManager
	if not mgr then return end
	local hide = ShouldHideRaidManager()
	local tb = mgr.toggleButton or _G.CompactRaidFrameManagerToggleButton
	local df = mgr.displayFrame or _G.CompactRaidFrameManagerDisplayFrame
	if hide then
		local wasHidden = SK.raidMgrHidden
		SK.raidMgrHidden = true
		if mgr.SetAlpha then mgr:SetAlpha(0) end
		if tb and tb.SetAlpha then tb:SetAlpha(0) end
		if df and df.SetAlpha then df:SetAlpha(0) end
		if not wasHidden then
			ns:RunOOC("hideRaidManagerMouse", function()
				if not (ShouldHideRaidManager() and _G.CompactRaidFrameManager) then return end
				local m = _G.CompactRaidFrameManager
				if m.EnableMouse then m:EnableMouse(false) end
				local t = m.toggleButton or _G.CompactRaidFrameManagerToggleButton
				if t and t.EnableMouse then t:EnableMouse(false) end
				local d = m.displayFrame or _G.CompactRaidFrameManagerDisplayFrame
				if d then SetFrameTreeMouse(d, false, 0) end
			end)
		end
	elseif SK.raidMgrHidden then
		SK.raidMgrHidden = nil
		if mgr.SetAlpha then mgr:SetAlpha(1) end
		if tb and tb.SetAlpha then tb:SetAlpha(1) end
		if df and df.SetAlpha then df:SetAlpha(1) end
		ns:RunOOC("showRaidManagerMouse", function()
			if ShouldHideRaidManager() or not _G.CompactRaidFrameManager then return end
			local m = _G.CompactRaidFrameManager
			if m.EnableMouse then m:EnableMouse(true) end
			local t = m.toggleButton or _G.CompactRaidFrameManagerToggleButton
			if t and t.EnableMouse then t:EnableMouse(true) end
			local d = m.displayFrame or _G.CompactRaidFrameManagerDisplayFrame
			if d then SetFrameTreeMouse(d, true, 0) end
		end)
	end
end

function SK.ApplyRaidManagerVisibility()
	local mgr = _G.CompactRaidFrameManager
	if mgr and not SK.raidMgrVisHooked then
		SK.raidMgrVisHooked = true
		if mgr.HookScript then
			mgr:HookScript("OnShow", function()
				if ShouldHideRaidManager() then pcall(ApplyRaidManagerVisibilityNow) end
			end)
		end
		if _G.CompactRaidFrameManager_UpdateShown then
			hooksecurefunc("CompactRaidFrameManager_UpdateShown", function()
				if ShouldHideRaidManager() then pcall(ApplyRaidManagerVisibilityNow) end
			end)
		end
		if _G.CompactRaidFrameManager_Expand then
			hooksecurefunc("CompactRaidFrameManager_Expand", function()
				if ShouldHideRaidManager() then pcall(ApplyRaidManagerVisibilityNow) end
			end)
		end
		if _G.CompactRaidFrameManager_Collapse then
			hooksecurefunc("CompactRaidFrameManager_Collapse", function()
				if ShouldHideRaidManager() then pcall(ApplyRaidManagerVisibilityNow) end
			end)
		end
	end
	pcall(ApplyRaidManagerVisibilityNow)
end

local bagInfoBars = setmetatable({}, { __mode = "k" })
local bagFooterHidden = setmetatable({}, { __mode = "k" })
local tokenFrameHooked = setmetatable({}, { __mode = "k" })

local function CommaNum(n)
	local s = tostring(math.floor(n or 0))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return out:gsub("^,", "")
end

function SK.FormatGold(copper, compact, iconSize)
	local sz = math.max(10, math.min(24, math.floor((iconSize or 13) * 0.92 + 0.5)))
	local gIcon = string.format("|TInterface\\MoneyFrame\\UI-GoldIcon:%d:%d:0:0|t", sz, sz)
	local sIcon = string.format("|TInterface\\MoneyFrame\\UI-SilverIcon:%d:%d:0:0|t", sz, sz)
	local cIcon = string.format("|TInterface\\MoneyFrame\\UI-CopperIcon:%d:%d:0:0|t", sz, sz)
	if type(copper) ~= "number" or issecret(copper) or copper < 0 then return "0" .. gIcon end
	local g = math.floor(copper / 10000)
	local s = math.floor((copper % 10000) / 100)
	local c = math.floor(copper % 100)
	if compact and g >= 1000 then
		return CommaNum(g) .. gIcon
	elseif g > 0 then
		return string.format("%s%s %d%s %d%s", CommaNum(g), gIcon, s, sIcon, c, cIcon)
	elseif s > 0 then
		return string.format("%d%s %d%s", s, sIcon, c, cIcon)
	end
	return string.format("%d%s", c, cIcon)
end

local function WarbandCopper()
	if not (C_Bank and C_Bank.FetchDepositedMoney) then return 0 end
	local bt = (Enum and Enum.BankType and Enum.BankType.Account) or 2
	local ok, v = pcall(C_Bank.FetchDepositedMoney, bt)
	if ok and not issecret(v) and type(v) == "number" and v > 0 then return v end
	return 0
end

local function FreeBagSlots()
	if not (C_Container and C_Container.GetContainerNumFreeSlots and C_Container.GetContainerNumSlots) then return nil, nil end
	local free, total = 0, 0
	for bag = 0, 4 do
		local okT, slots = pcall(C_Container.GetContainerNumSlots, bag)
		if okT and not issecret(slots) and type(slots) == "number" and slots > 0 then
			total = total + slots
			local okF, f = pcall(C_Container.GetContainerNumFreeSlots, bag)
			if okF and not issecret(f) and type(f) == "number" then free = free + f end
		end
	end
	return free, total
end

local function GetBagFooterFrames(frame)
	if not frame then return nil, nil end
	local mf = frame.MoneyFrame or (frame == _G.ContainerFrame1 and _G.ContainerFrame1MoneyFrame) or nil
	local tf = frame.TokenFrame or nil
	local btf = _G.BackpackTokenFrame
	if not tf and btf then
		if frame == _G.ContainerFrameCombinedBags or frame == _G.ContainerFrame1 then tf = btf end
	end
	return mf, tf, (btf and btf ~= tf and (frame == _G.ContainerFrameCombinedBags or frame == _G.ContainerFrame1)) and btf or nil
end

local function SetFooterPieceHidden(obj, hide)
	if not obj then return end
	if hide then
		bagFooterHidden[obj] = true
		if obj.SetAlpha then obj:SetAlpha(0) end
		if obj.EnableMouse and not (obj.IsProtected and obj:IsProtected() and InCombatLockdown()) then
			pcall(obj.EnableMouse, obj, false)
		end
		for _, k in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do
			local btn = obj[k] or (obj.GetName and obj:GetName() and _G[obj:GetName() .. k])
			if btn and btn.EnableMouse and not (btn.IsProtected and btn:IsProtected() and InCombatLockdown()) then
				pcall(btn.EnableMouse, btn, false)
			end
		end
		if type(obj.Tokens) == "table" then
			for _, tok in ipairs(obj.Tokens) do
				if tok and tok.EnableMouse and not (tok.IsProtected and tok:IsProtected() and InCombatLockdown()) then
					pcall(tok.EnableMouse, tok, false)
				end
			end
		end
	elseif bagFooterHidden[obj] then
		bagFooterHidden[obj] = nil
		if obj.SetAlpha then obj:SetAlpha(1) end
		if obj.EnableMouse and not (obj.IsProtected and obj:IsProtected() and InCombatLockdown()) then
			pcall(obj.EnableMouse, obj, true)
		end
		for _, k in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do
			local btn = obj[k] or (obj.GetName and obj:GetName() and _G[obj:GetName() .. k])
			if btn and btn.EnableMouse and not (btn.IsProtected and btn:IsProtected() and InCombatLockdown()) then
				pcall(btn.EnableMouse, btn, true)
			end
		end
		if type(obj.Tokens) == "table" then
			for _, tok in ipairs(obj.Tokens) do
				if tok and tok.EnableMouse and not (tok.IsProtected and tok:IsProtected() and InCombatLockdown()) then
					pcall(tok.EnableMouse, tok, true)
				end
			end
		end
	end
end

local function SetDefaultBagFooterHidden(frame, hide)
	local mf, tf, btf = GetBagFooterFrames(frame)
	SetFooterPieceHidden(mf, hide)
	SetFooterPieceHidden(tf, hide)
	SetFooterPieceHidden(btf, hide)
	if hide then
		for _, t in ipairs({ tf, btf }) do
			if t and t.HookScript and not tokenFrameHooked[t] then
				tokenFrameHooked[t] = true
				t:HookScript("OnShow", function()
					local c = cfg()
					if c.enabled and c.bags and c.bagInfo then SK.RefreshBagInfo() end
				end)
			end
		end
	end
end

function SK.StyleBagFonts(frame)
	if not frame then return end
	local c = cfg()
	if not (c.enabled and c.bags) then return end
	local gSz = math.min(16, c.bagGoldSize or 13)
	local cSz = math.min(16, c.bagCurrencySize or 12)
	local mf, tf = GetBagFooterFrames(frame)
	if mf then
		for _, k in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do
			local btn = mf[k] or (mf.GetName and mf:GetName() and _G[mf:GetName() .. k])
			local fs = btn and ((btn.GetFontString and btn:GetFontString()) or btn.Text)
			if fs then ns.SetFont(fs, gSz, "OUTLINE") end
		end
	end
	if tf then
		local list = tf.Tokens
		if type(list) == "table" then
			for _, tok in ipairs(list) do
				if tok and tok.Count then ns.SetFont(tok.Count, cSz, "OUTLINE") end
			end
		end
		if tf.GetChildren then
			for _, ch in ipairs({ tf:GetChildren() }) do
				if ch and ch.Count then ns.SetFont(ch.Count, cSz, "OUTLINE") end
			end
		end
	end
end

local function IsPrimaryBagFrame(frame)
	if frame == _G.ContainerFrameCombinedBags then return true end
	if frame == _G.ContainerFrame1 and not (_G.ContainerFrameCombinedBags and _G.ContainerFrameCombinedBags:IsShown()) then return true end
	return false
end

function SK.UpdateBagInfo(frame)
	if not frame then return end
	local c = cfg()
	local bar = bagInfoBars[frame]
	if not (c.enabled and c.bags and c.bagInfo and IsPrimaryBagFrame(frame)) then
		if bar then bar:Hide() end
		SetDefaultBagFooterHidden(frame, false)
		if c.enabled and c.bags then SK.StyleBagFonts(frame) end
		return
	end
	SK.StyleBagFonts(frame)
	SetDefaultBagFooterHidden(frame, true)
	if not bar then
		if InCombatLockdown and InCombatLockdown() then
			ns:RunOOC("bagInfoCreate", function()
				if frame and frame.IsShown and frame:IsShown() then pcall(SK.UpdateBagInfo, frame) end
			end)
			return
		end
		bar = CreateFrame("Frame", nil, frame)
		bar:EnableMouse(true)
		bar.bg = bar:CreateTexture(nil, "BACKGROUND")
		bar.bg:SetAllPoints()
		ns.CreateBackdrop(bar, 0, true)
		bar.gold = ns.CreateText(bar, 13, "RIGHT")
		bar.gold:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -10, -4)
		bar.gold:SetWordWrap(false)
		bar.wbGold = ns.CreateText(bar, 12, "LEFT")
		bar.wbGold:SetPoint("TOPLEFT", bar, "TOPLEFT", 8, -4)
		bar.wbGold:SetPoint("RIGHT", bar.gold, "LEFT", -6, 0)
		bar.wbGold:SetWordWrap(false)
		bar.sep = bar:CreateTexture(nil, "BORDER")
		bar.sep:SetHeight(1)
		bar.sep:SetColorTexture(1, 1, 1, 0.08)
		bar.currSlots = {}
		bar.curr = ns.CreateText(bar, 12, "RIGHT")
		bar.curr:Hide()
		bar:SetScript("OnEnter", function(self)
			if not GameTooltip then return end
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:SetText("Gold & Currencies", 1, 0.82, 0.25)
			local myG = GetMoney and GetMoney() or 0
			local myGNum = (not issecret(myG) and type(myG) == "number") and myG or nil
			local wbG = WarbandCopper()
			GameTooltip:AddDoubleLine("Character", SK.FormatGold(myG), 0.9, 0.9, 0.9, 1, 1, 1)
			if wbG > 0 then
				GameTooltip:AddDoubleLine("Warband Bank", SK.FormatGold(wbG), 0.65, 0.82, 1.0, 1, 1, 1)
				if myGNum then
					GameTooltip:AddDoubleLine("Total", SK.FormatGold(myGNum + wbG), 1, 0.82, 0.25, 1, 1, 1)
				end
			end
			local free, total = FreeBagSlots()
			if free and total then
				GameTooltip:AddDoubleLine("Free bag slots", string.format("%d / %d", free, total), 0.8, 0.8, 0.8, 1, 1, 1)
			end
			if C_CurrencyInfo and C_CurrencyInfo.GetBackpackCurrencyInfo then
				local addedHeader = false
				for i = 1, 20 do
					local ok, info = pcall(C_CurrencyInfo.GetBackpackCurrencyInfo, i)
					if not (ok and ns.istable(info)) then break end
					if not issecret(info.name) and info.name and not issecret(info.quantity) then
						if not addedHeader then
							GameTooltip:AddLine(" ")
							GameTooltip:AddLine("Tracked Currencies", 1, 0.82, 0.25)
							addedHeader = true
						end
						local iconStr = (info.iconFileID and not issecret(info.iconFileID)) and ("|T" .. tostring(info.iconFileID) .. ":14:14:0:0|t ") or ""
						GameTooltip:AddDoubleLine(iconStr .. info.name, CommaNum(info.quantity), 0.9, 0.9, 0.9, 1, 1, 1)
					end
				end
			end
			GameTooltip:Show()
		end)
		bar:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
		bagInfoBars[frame] = bar
	end

	local mf = GetBagFooterFrames(frame)
	local anchorTop = (mf and mf.IsShown and mf:IsShown()) and mf or nil
	bar:ClearAllPoints()
	if anchorTop then
		bar:SetPoint("TOP", anchorTop, "TOP", 0, 2)
		bar:SetPoint("LEFT", frame, "LEFT", 0, 0)
		bar:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
		local lvl = (anchorTop.GetFrameLevel and anchorTop:GetFrameLevel()) or (frame.GetFrameLevel and frame:GetFrameLevel()) or 1
		bar:SetFrameLevel(lvl + 5)
	else
		bar:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -1)
		bar:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 0, -1)
	end

	local frameW = (frame.GetWidth and frame:GetWidth()) or 320
	if issecret(frameW) or type(frameW) ~= "number" or frameW < 120 then frameW = 320 end
	local gSz = c.bagGoldSize or 13
	local cSz = c.bagCurrencySize or 12
	local col = Color()
	bar.bg:SetColorTexture(col[1], col[2], col[3], math.max(0.92, c.alpha or 0.92))
	ns.SetFont(bar.gold, gSz, "OUTLINE")
	ns.SetFont(bar.wbGold, math.max(10, gSz - 1), "OUTLINE")
	ns.SetFont(bar.curr, cSz, "OUTLINE")

	local myG = GetMoney and GetMoney() or 0
	bar.gold:SetText(SK.FormatGold(myG, false, gSz))
	local wbG = (c.bagWarbandGold ~= false) and WarbandCopper() or 0

	local items = {}
	if C_CurrencyInfo and C_CurrencyInfo.GetBackpackCurrencyInfo then
		for i = 1, 20 do
			local ok, info = pcall(C_CurrencyInfo.GetBackpackCurrencyInfo, i)
			if not (ok and ns.istable(info)) then break end
			if not issecret(info.quantity) and info.quantity ~= nil then
				local iconID = (info.iconFileID and not issecret(info.iconFileID)) and info.iconFileID or nil
				items[#items + 1] = { count = CommaNum(info.quantity), icon = iconID }
			end
		end
	end

	local gRowH = math.max(18, gSz + 5)
	local footerH = 26
	if anchorTop and anchorTop.GetTop and frame.GetBottom then
		local mt, fb = anchorTop:GetTop(), frame:GetBottom()
		if type(mt) == "number" and type(fb) == "number" and not issecret(mt) and not issecret(fb) then
			local span = mt - fb + 2
			if span >= 20 and span <= 90 then footerH = math.ceil(span) end
		end
	end

	if wbG > 0 and frameW >= 260 then
		bar.wbGold:SetText("|cff88bbffWB|r " .. SK.FormatGold(wbG, true, math.max(10, gSz - 1)))
		bar.wbGold:Show()
	elseif #items == 0 and frameW >= 260 then
		local free, total = FreeBagSlots()
		bar.wbGold:SetText((free and total) and string.format("|cffaaaaaaFree: %d/%d|r", free, total) or "")
		bar.wbGold:SetShown(free ~= nil)
	else
		bar.wbGold:SetText("")
		bar.wbGold:Hide()
	end

	local slots = bar.currSlots
	if not slots then slots = {}; bar.currSlots = slots end
	if #items > 0 then
		local wide = frameW >= 260
		local rightPad, leftPad = 8, 8
		local gap = wide and 10 or 7
		local iconSz = math.max(12, math.min(22, cSz + 1))
		local cLineH = math.max(iconSz + 2, cSz + 4)
		local availW = math.max(80, frameW - leftPad - rightPad)
		local row, cursor = 0, 0
		-- Place tracked currencies right-to-left: index 1 (oldest/first tracked) on the far right,
		-- most recently tracked on the left, using real Texture + FontString slots so icons never
		-- bleed outside the bag border.
		for i, it in ipairs(items) do
			local s = slots[i]
			if not s then
				s = {
					icon = bar:CreateTexture(nil, "ARTWORK"),
					text = ns.CreateText(bar, cSz, "RIGHT"),
				}
				s.text:SetWordWrap(false)
				slots[i] = s
			end
			ns.SetFont(s.text, cSz, "OUTLINE")
			s.text:SetText(it.count)
			local hasIcon = it.icon ~= nil
			if hasIcon then
				s.icon:SetSize(iconSz, iconSz)
				s.icon:SetTexture(it.icon)
				ns.ZoomIcon(s.icon)
				s.icon:Show()
			else
				s.icon:Hide()
			end
			local tw = s.text.GetStringWidth and s.text:GetStringWidth() or 0
			if issecret(tw) or type(tw) ~= "number" or tw <= 0 then
				tw = #it.count * (cSz * 0.62)
			end
			local slotW = math.ceil(tw) + (hasIcon and (iconSz + 3) or 0)
			if cursor > 0 and (cursor + gap + slotW) > availW then
				row = row + 1
				cursor = 0
			end
			local xOff = -(rightPad + cursor + (cursor > 0 and gap or 0))
			local yOff = -(gRowH + 6 + row * (cLineH + 2))
			local iconY = yOff - math.floor(math.max(0, cLineH - iconSz) / 2)
			if hasIcon then
				s.icon:ClearAllPoints()
				s.icon:SetPoint("TOPRIGHT", bar, "TOPRIGHT", xOff, iconY)
				s.text:ClearAllPoints()
				s.text:SetPoint("RIGHT", s.icon, "LEFT", -3, 0)
			else
				s.text:ClearAllPoints()
				s.text:SetPoint("TOPRIGHT", bar, "TOPRIGHT", xOff, yOff)
			end
			s.xOff = xOff
			s.row = row
			s.text:Show()
			cursor = (cursor > 0 and (cursor + gap) or 0) + slotW
		end
		for i = #items + 1, #slots do
			slots[i].icon:Hide()
			slots[i].text:Hide()
		end
		local numRows = row + 1
		local cRowH = numRows * cLineH + (numRows > 1 and (numRows - 1) * 2 or 0)
		bar.sep:ClearAllPoints()
		bar.sep:SetPoint("TOPLEFT", bar, "TOPLEFT", 6, -(gRowH + 3))
		bar.sep:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -6, -(gRowH + 3))
		bar.sep:Show()
		bar:SetHeight(math.max(footerH, gRowH + cRowH + 10))
	else
		for i = 1, #slots do
			slots[i].icon:Hide()
			slots[i].text:Hide()
		end
		bar.sep:Hide()
		bar:SetHeight(math.max(footerH, gRowH + 8))
	end
	bar:Show()
end

function SK.RefreshBagInfo()
	local c = cfg()
	for _, name in ipairs({ "ContainerFrameCombinedBags", "ContainerFrame1" }) do
		local f = _G[name]
		if f then
			if c.enabled and c.bags and f.IsShown and f:IsShown() then
				pcall(SK.UpdateBagInfo, f)
			elseif not (c.enabled and c.bags and c.bagInfo) then
				if bagInfoBars[f] then bagInfoBars[f]:Hide() end
				SetDefaultBagFooterHidden(f, false)
			end
		end
	end
end
SK.BagInfoBarFor = function(f) return bagInfoBars[f] end

function SK:Init()
	ns:On("ACHIEVEMENT_EARNED", function(_, id, alreadyEarned)
		SK.OnAchievementEarned(id, alreadyEarned)
	end)
	for _, ev in ipairs({ "PLAYER_MONEY", "ACCOUNT_MONEY", "CURRENCY_DISPLAY_UPDATE", "BAG_UPDATE_DELAYED" }) do
		ns:On(ev, function() SK.RefreshBagInfo() end)
	end
	SK.ApplyRaidManagerVisibility()
	if not cfg().enabled then return end
	if not SK.panelTabsHooked then
		SK.panelTabsHooked = true
		if _G.PanelTemplates_SelectTab then
			hooksecurefunc("PanelTemplates_SelectTab", function(tab) PaintTab(tab, true) end)
		end
		if _G.PanelTemplates_DeselectTab then
			hooksecurefunc("PanelTemplates_DeselectTab", function(tab) PaintTab(tab, false) end)
		end
	end
	InitToastHooks()
	SK.ApplyToastAnchor()
	SkinOverlayCastbar()
	for _, def in ipairs(SK.WINDOWS) do Hook(def) end
	-- windows from load-on-demand addons appear later
	ns:On("ADDON_LOADED", function(_, name)
		if cfg().enabled then InitToastHooks() end
		for _, def in ipairs(SK.WINDOWS) do
			if def.addon == name or _G[def.frame] then HookFrame(def.frame, def) end
			if def.extra then
				for _, ex in ipairs(def.extra) do
					if ex.addon == name or _G[ex.frame] then HookFrame(ex.frame, def) end
				end
			end
		end
	end)
end

local function RefreshOne(frameName, def)
	local frame = _G[frameName]
	if not frame then return end
	local bd = def.safe and safeBackdrops[frame] or (not def.safe and frame.SUISkin)
	if bd then
		local c = cfg()
		local th = ns.Theme and ns.Theme() or nil
		local col = (th and th.windowSkins == "curved" and th.panelBg) or Color()
		bd.tex:SetColorTexture(col[1], col[2], col[3], c.alpha)
		bd:SetShown(c.enabled and c[def.key] and true or false)
	end
end

function SK:Refresh()
	for _, def in ipairs(SK.WINDOWS) do
		RefreshOne(def.frame, def)
		if def.extra then
			for _, ex in ipairs(def.extra) do RefreshOne(ex.frame, def) end
		end
	end
	if cfg().enabled then
		InitToastHooks()
		SK.ApplyToastAnchor()
		SkinOverlayCastbar()
	elseif SK.toastAnchor then
		SK.toastAnchor.SUIActive = false
		if SK.toastAnchor.sampleCard then SK.toastAnchor.sampleCard:Hide() end
		RestoreAlertFramePoint()
	end
	if ns.RefreshCloseButtons then ns.RefreshCloseButtons() end
	SK.ApplyRaidManagerVisibility()
	SK.RefreshBagInfo()
end

ns:RegisterModule("Skins", SK)
