-- StinkieUI: Window Skins. Blizzard's other windows in the Character Sheet's flat look: frame art,
-- portrait and marble background hidden, a flat background with a 1px border, flat tabs.
-- Done once per window when it first opens (no ongoing cost). Only decoration is touched:
-- textures are made transparent and our own frames are added; Blizzard's code, buttons and
-- layout are left alone. Protected windows (bags, talents / spellbook, map / quest log) are
-- skinned out of combat using weak-keyed tables only (zero fields written onto Blizzard frames,
-- and item / spell / talent buttons and map pins are never touched).
local _, ns = ...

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
		extra = { { frame = "SpellBookFrame" } } },
	{ key = "calendar", label = "Calendar", frame = "CalendarFrame", addon = "Blizzard_Calendar", safe = true, kind = "calendar" },
	{ key = "macros", label = "Macros", frame = "MacroFrame", addon = "Blizzard_MacroUI", safe = true, kind = "macros" },
	{ key = "popups", label = "Ready Check & Popups", frame = "StaticPopup1", safe = true, kind = "popup", extra = POPUP_EXTRAS },
	{ key = "gameMenu", label = "Game Menu (background only)", frame = "GameMenuFrame", backgroundOnly = true },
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
			if a and a > 0 then self:SetAlpha(0) end
		end)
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
	if not existing then
		local parent = anchorTo or frame
		local f = CreateFrame("Frame", nil, parent)
		f:SetAllPoints(parent)
		f:SetFrameLevel(math.max(0, (parent:GetFrameLevel() or 1) - 1))
		f.tex = f:CreateTexture(nil, "BACKGROUND", nil, -8)
		f.tex:SetAllPoints()
		ns.CreateBackdrop(f, 0)
		if safe then safeBackdrops[frame] = f else frame.SUISkin = f end
		existing = f
	end
	local col = Color()
	existing.tex:SetColorTexture(col[1], col[2], col[3], alpha)
	existing:Show()
	return existing
end
SK.GetBackdrop = function(frame) return frame and (safeBackdrops[frame] or frame.SUISkin) or nil end

-- tabs: flat fill, plum when selected (painted by the Character Sheet's tab hook for old-style
-- tabs, and here for tab-system tabs)
local function PaintTab(tab, selected)
	local f = tab and (safeTabFlats[tab] or tab.SUIFlat)
	if not f then return end
	if selected then
		local p = ns.BRAND.plum
		f.tex:SetColorTexture(p[1], p[2], p[3], 1)
	else
		local col = Color()
		f.tex:SetColorTexture(col[1], col[2], col[3], ns.db.character.tabAlpha or 0.9)
	end
end
SK.PaintTab = PaintTab

local function SkinTab(tab, safe)
	if not tab then return end
	if safe and safeTabFlats[tab] then return end
	if not safe and tab.SUIFlat then return end
	Strip(tab)
	for _, k in ipairs({ "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive", "LeftHighlight", "MiddleHighlight", "RightHighlight" }) do Hide(tab[k]) end
	local hl = tab.GetHighlightTexture and tab:GetHighlightTexture()
	if hl then hl:SetAlpha(0) end
	-- side tabs (WoW Forever's Collections) have no text: the icon is the tab
	local sideTab = tab.Icon and tab.SelectedTexture
	if sideTab then tab.Icon:SetAlpha(1) end
	local f = CreateFrame("Frame", nil, tab)
	f:SetPoint("TOPLEFT", 3, -2)
	f:SetPoint("BOTTOMRIGHT", -3, 4)
	f:SetFrameLevel(math.max(0, tab:GetFrameLevel() - 1))
	f.tex = f:CreateTexture(nil, "BACKGROUND", nil, -8)
	f.tex:SetAllPoints()
	ns.CreateBackdrop(f, 0)
	if safe then safeTabFlats[tab] = f else tab.SUIFlat = f end
	-- tab-system tabs (Professions, Housing, Talents) report selection through SetTabSelected
	if tab.SetTabSelected then hooksecurefunc(tab, "SetTabSelected", function(self, selected) PaintTab(self, selected) end) end
	-- side tabs report it through SetChecked
	if sideTab and tab.SetChecked then hooksecurefunc(tab, "SetChecked", function(self, checked) PaintTab(self, checked) end) end
	local selected = tab.isSelected or (tab.GetID and PanelTemplates_GetSelectedTab and tab:GetParent()
		and PanelTemplates_GetSelectedTab(tab:GetParent()) == tab:GetID())
	PaintTab(tab, selected and true or false)
end

---------------------------------------------------------------------------
-- Title bars: a slightly darker band across the top with a thin accent line under it, and the
-- window name in the Stinkie UI font, centered on the whole window (Blizzard leaves room for the
-- portrait, which is hidden here, so its title sat off center).
---------------------------------------------------------------------------
local BAND_H = 24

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
	skin.band:SetColorTexture(0, 0, 0, 0.35)
	skin.line:ClearAllPoints()
	skin.line:SetPoint("TOPLEFT", skin.band, "BOTTOMLEFT")
	skin.line:SetPoint("TOPRIGHT", skin.band, "BOTTOMRIGHT")
	skin.line:SetHeight(1)
	skin.line:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.6)
end

local function StyleTitle(fs, size)
	if not fs then return end
	ns.SetFont(fs, size or 14, "OUTLINE")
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
		tc:SetHeight(20)
		if tc.TitleText and tc.TitleText.SetJustifyH then tc.TitleText:SetJustifyH("CENTER") end
	end
	StyleTitle(tc.TitleText, 14)
	TitleBand(frame, BAND_H, 0, safe)
end

-- Achievements: its name and points sit on a big banner above the window. The banner art is
-- gone, so the window's background reaches up to make a two-line title bar, centered:
-- the name on top ("Warband Achievement Points"), the points and shield under it.
-- On the Statistics tab it just says "Statistics" (points don't apply there).
local ACH_RISE, ACH_BAND = 40, 44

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
end
SK.AchievementTitleForTab = AchievementTitleForTab

local function SkinAchievementHeader(frame)
	local h = frame.Header
	if not h then return end
	for _, k in ipairs({ "Left", "Right", "PointBorder", "RightDDLInset" }) do Hide(h[k]) end
	if h.Shield then h.Shield:SetAlpha(1) end
	local skin = frame.SUISkin
	skin:ClearAllPoints()
	skin:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, ACH_RISE)
	skin:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	if h.Title then
		h.Title:ClearAllPoints()
		h.Title:SetPoint("TOP", skin, "TOP", 0, -6)
		h.Title:SetWidth(420)
		h.Title:SetJustifyH("CENTER")
		if h.Title.SetMaxLines then h.Title:SetMaxLines(1) end
		StyleTitle(h.Title, 15)
	end
	if h.Points then
		h.Points:ClearAllPoints()
		-- centered under the name; the shield hangs off its right side, so shift left by half of it
		h.Points:SetPoint("TOP", h.Title or skin, "BOTTOM", -11, -4)
		StyleTitle(h.Points, 14)
	end
	TitleBand(frame, ACH_BAND)
	if not SK.achHooked then
		SK.achHooked = true
		if AchievementFrame_UpdateTabs then hooksecurefunc("AchievementFrame_UpdateTabs", function() AchievementTitleForTab() end) end
		if AchievementFrame_RefreshView then hooksecurefunc("AchievementFrame_RefreshView", function() AchievementTitleForTab() end) end
	end
	AchievementTitleForTab()
end

-- Protected window skins (bags, world map, talents & spellbook).
-- Never writes any field onto Blizzard frames, never re-anchors protected containers,
-- and never touches item / spell / talent buttons or map pins. Runs out of combat.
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
		if tc and tc.TitleText then StyleTitle(tc.TitleText, 14) end
		if bf and bf.TitleText then StyleTitle(bf.TitleText, 14) end
		TitleBand(frame, BAND_H, 0, true)
		safeSkinned[frame] = true
		return true
	elseif kind == "talents" then
		Hide(frame.NineSlice)
		Hide(frame.Bg)
		Hide(frame.TopTileStreaks)
		Hide(frame.Background)
		Hide(frame.PortraitContainer)
		Hide(frame.portrait)
		Backdrop(frame, alpha, true)
		SkinTitle(frame, true)
		if frame.TabSystem and frame.TabSystem.tabs then
			for _, tab in ipairs(frame.TabSystem.tabs) do SkinTab(tab, true) end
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
		if tc and tc.TitleText then StyleTitle(tc.TitleText, 14) end
		if bf and bf.TitleText then StyleTitle(bf.TitleText, 14) end
		TitleBand(frame, BAND_H, 0, true)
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

local function SkinOneFrame(frameName, def)
	local frame = _G[frameName]
	if not frame then return false end
	local c = cfg()
	if def.safe then
		if InCombatLockdown and InCombatLockdown() then
			ns:RunOOC(function()
				if cfg().enabled and cfg()[def.key] then pcall(SkinSafeFrame, frame, def.kind, cfg().alpha) end
			end)
			return false
		end
		return SkinSafeFrame(frame, def.kind, c.alpha)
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
				if child:IsObjectType("FontString") then StyleTitle(child, 14) end
			end
			if hd.Text then StyleTitle(hd.Text, 14) end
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
	if frameName == "ProfessionsBookFrame" then SkinProfessionsBook(frame) end
	if frameName == "MerchantFrame" then SkinMerchantExtras() end
	if frameName == "MailFrame" or frameName == "OpenMailFrame" then SkinMailExtras(frameName) end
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
				local col = Color()
				bd.tex:SetColorTexture(col[1], col[2], col[3], c.alpha)
				bd:Show()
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

function SK:Init()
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
	for _, def in ipairs(SK.WINDOWS) do Hook(def) end
	-- windows from load-on-demand addons appear later
	ns:On("ADDON_LOADED", function(_, name)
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
		local col = Color()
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
end

ns:RegisterModule("Skins", SK)
