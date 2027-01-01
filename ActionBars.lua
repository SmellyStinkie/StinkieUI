-- StinkieUI: action bar skin. Restyles Blizzard's own bars (layout, size and position stay in
-- Edit Mode), so keybinds, paging, vehicle bars and secure behaviour are untouched.
-- Look matches the Cooldown Manager skin: zoomed icon, 1px black edge, square swipe.
local _, ns = ...

local AB = {}
ns.ActionBars = AB
local issecret = ns.issecret

AB.BARS = {
	{ "MainActionBar", "Action Bar 1" },
	{ "MultiBarBottomLeft", "Action Bar 2" },
	{ "MultiBarBottomRight", "Action Bar 3" },
	{ "MultiBarRight", "Action Bar 4" },
	{ "MultiBarLeft", "Action Bar 5" },
	{ "MultiBar5", "Action Bar 6" },
	{ "MultiBar6", "Action Bar 7" },
	{ "MultiBar7", "Action Bar 8" },
	{ "StanceBar", "Stance Bar" },
	{ "PetActionBar", "Pet Bar" },
	{ "BagsBar", "Bag Bar", true },             -- fade only, not restyled
	{ "MicroMenuContainer", "Menu Icons", true },
	{ "MainStatusTrackingBarContainer", "XP / Honor Bar", true },
	{ "SecondaryStatusTrackingBarContainer", "Second Status Bar (rep / honor)", true },
}

local skinned = setmetatable({}, { __mode = "k" })

local function GetBar(name)
	local bar = _G[name]
	if not bar and name == "MainActionBar" then bar = _G.MainMenuBar end
	return bar
end

local function Hide(region)
	if region then region:SetAlpha(0) end
end

-- Blizzard re-applies its frame atlases whenever the bar layout changes; this re-strips them.
local function StripArt(b)
	Hide(b.NormalTexture or b:GetNormalTexture())
	Hide(b.SlotArt)
	Hide(b.SlotBackground)
	Hide(b.Border)
	Hide(b.NewActionTexture)
	local pushed = b:GetPushedTexture()
	if pushed then
		pushed:SetColorTexture(1, 1, 1, 0.25)
		pushed:ClearAllPoints()
		pushed:SetAllPoints(b)
	end
end

local function ApplyBarText(fs, style, cfg)
	ns.ApplyText(fs, style)
	if cfg.font and cfg.font ~= "" then
		local path = ns.GetFontPath(cfg.font)
		local flags = ns.OutlineFlags(style.outline)
		pcall(fs.SetFont, fs, path, style.size or 12, flags)
	end
end

-- Blizzard puts RANGE_INDICATOR ("●", U+25CF) in HotKey on unbound buttons; most bundled
-- fonts lack that glyph and render a missing-glyph rectangle. Hide that placeholder via alpha
-- (never change its text, which Blizzard's range updater compares against RANGE_INDICATOR).
local hotkeysShown = setmetatable({}, { __mode = "k" })

local function SyncHotkeyAlpha(b, shown)
	local hk = b and b.HotKey
	if not hk then return end
	local t = hk:GetText()
	if RANGE_INDICATOR and not issecret(t) and t == RANGE_INDICATOR then
		hk:SetAlpha(0)
		return
	end
	if shown ~= nil then
		hk:SetAlpha(shown and 1 or 0)
		return
	end
	local cfg = ns.db.actionBars
	if cfg.hotkeys then
		hk:SetAlpha(1)
	elseif cfg.hotkeysHover then
		local bar = b:GetParent()
		hk:SetAlpha((bar and hotkeysShown[bar]) and 1 or 0)
	else
		hk:SetAlpha(0)
	end
end
AB.SyncHotkeyAlpha = SyncHotkeyAlpha

local function StyleText(b)
	local cfg = ns.db.actionBars
	if b.HotKey then
		ApplyBarText(b.HotKey, cfg.hotkeyStyle, cfg)
		b.HotKey:ClearAllPoints()
		b.HotKey:SetPoint("TOPRIGHT", b, "TOPRIGHT", cfg.hotkeyX or -2, cfg.hotkeyY or -2)
		SyncHotkeyAlpha(b, cfg.hotkeys)
	end
	if b.Count then
		ApplyBarText(b.Count, cfg.countStyle, cfg)
		b.Count:ClearAllPoints()
		b.Count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", cfg.countX or -2, cfg.countY or 2)
	end
	if b.Name then
		ApplyBarText(b.Name, cfg.macroStyle, cfg)
		b.Name:ClearAllPoints()
		b.Name:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 2, cfg.macroY or 2)
		b.Name:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, cfg.macroY or 2)
		b.Name:SetAlpha(cfg.macroText and 1 or 0)
	end
end

function AB.SkinButton(b)
	if not b then return end
	local icon = b.icon or b.Icon
	if not skinned[b] then
		skinned[b] = true
		if icon and b.IconMask then
			icon:RemoveMaskTexture(b.IconMask)
			b.IconMask:Hide()
		end
		if icon then
			icon:ClearAllPoints()
			icon:SetAllPoints(b)
		end
		-- hover, checked (active stance / pet mode) and flash are outlines, never fills,
		-- so they can't darken or hide the icon
		local hl = b:GetHighlightTexture()
		if hl then
			hl:SetTexture(ns.MEDIA.edge)
			hl:SetVertexColor(1, 1, 1, 0.6)
			hl:SetTexCoord(0, 1, 0, 1)
			hl:ClearAllPoints()
			hl:SetAllPoints(b)
		end
		local checked = b.GetCheckedTexture and b:GetCheckedTexture()
		if checked then
			checked:SetTexture(ns.MEDIA.edge)
			checked:SetVertexColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 1)
			checked:SetTexCoord(0, 1, 0, 1)
			checked:ClearAllPoints()
			checked:SetAllPoints(b)
		end
		if b.SpellHighlightTexture then
			b.SpellHighlightTexture:ClearAllPoints()
			b.SpellHighlightTexture:SetAllPoints(b)
		end
		if b.Flash then
			b.Flash:SetTexture(ns.MEDIA.edge)
			b.Flash:SetVertexColor(1, 0.2, 0.2, 1)
			b.Flash:SetTexCoord(0, 1, 0, 1)
			b.Flash:ClearAllPoints()
			b.Flash:SetAllPoints(b)
		end
		-- pet buttons: the autocast swirl is sized for Blizzard's frame; fit it to the icon
		if b.AutoCastOverlay then
			b.AutoCastOverlay:ClearAllPoints()
			b.AutoCastOverlay:SetAllPoints(b)
		end
		for _, cd in ipairs({ b.cooldown, b.chargeCooldown, b.lossOfControlCooldown }) do
			if cd then
				cd:ClearAllPoints()
				cd:SetAllPoints(b)
				if cd.SetSwipeTexture then cd:SetSwipeTexture(ns.TEXTURE) end
			end
		end
		ns.IconBorder(b)
		if b.UpdateButtonArt then
			hooksecurefunc(b, "UpdateButtonArt", StripArt)
		end
		if b.UpdateHotkeys then
			hooksecurefunc(b, "UpdateHotkeys", function(self) pcall(SyncHotkeyAlpha, self) end)
		end
		if b.SetHotkeys then
			hooksecurefunc(b, "SetHotkeys", function(self) pcall(SyncHotkeyAlpha, self) end)
		end
	end
	if icon then ns.ZoomIcon(icon) end
	ns.IconBorder(b, ns.db.actionBars.borderSize)
	AB.StyleCooldownNumbers(b)
	StripArt(b)
	StyleText(b)
end

-- Countdown numbers: shown or hidden by our setting (Blizzard's "countdownForCooldowns" is
-- re-applied by its own code, so the post-hook below has the last word), sized to the button.
function AB.StyleCooldownNumbers(b)
	local cd = b and b.cooldown
	if not cd then return end
	local cfg = ns.db.actionBars
	if cd.SetCountdownFont then
		local w = b:GetWidth()
		if issecret(w) or type(w) ~= "number" or w <= 0 then w = 36 end
		cd:SetCountdownFont(ns.GetCountdownFont(math.max(8, w * 0.4 * (cfg.cooldownScale or 1))))
	end
	if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(not cfg.cooldownNumbers) end
end

local function StripBarArt(bar)
	if not ns.db.actionBars.hideArt then return end
	Hide(bar.BorderArt)
	Hide(bar.EndCaps)
	Hide(bar.ActionBarPageNumber)
	Hide(bar.Background)
end

function AB.SkinBar(bar)
	if not bar then return end
	StripBarArt(bar)
	for _, b in ipairs(bar.actionButtons or {}) do AB.SkinButton(b) end
	hotkeysShown[bar] = nil
end

local function SkinAll()
	for _, def in ipairs(AB.BARS) do
		if not def[3] then AB.SkinBar(GetBar(def[1])) end
	end
end

---------------------------------------------------------------------------
-- Mouseover fade. SetAlpha is allowed on secure frames in combat, so this works everywhere.
---------------------------------------------------------------------------
local function BarHovered(bar)
	local over = bar:IsMouseOver()
	if not issecret(over) and over then return true end
	-- keep the bar up while one of its flyouts is open or something is being dragged onto it
	local flyout = _G.SpellFlyout
	if flyout then
		local shown = flyout:IsShown()
		if not issecret(shown) and shown then
			local parent = flyout:GetParent()
			if parent and parent.bar == bar then return true end
		end
	end
	if GetCursorInfo() then return true end
	return false
end

-- Per-bar visibility and fade conditions. Legacy cfg.mouseover[name] maps to mode = "mouseover".
function AB.BarMode(name, cfg)
	cfg = cfg or ns.db.actionBars
	local b = cfg.bars and cfg.bars[name]
	if b and b.mode then return b.mode end
	if cfg.mouseover and cfg.mouseover[name] then return "mouseover" end
	return "show"
end

function AB.EnsureBar(name, cfg)
	cfg = cfg or ns.db.actionBars
	cfg.bars = cfg.bars or {}
	local b = cfg.bars[name]
	if not b then
		b = { mode = (cfg.mouseover and cfg.mouseover[name]) and "mouseover" or "show" }
		cfg.bars[name] = b
	end
	return b
end

function AB.ShouldFadeNow(src)
	src = src or ns.db.actionBars
	if src.fadeWhen ~= "conditions" then return true end
	local inCombat = UnitAffectingCombat("player")
	if src.fadeCombat and inCombat then return true end
	if src.fadeOutOfCombat and not inCombat then return true end
	local _, kind = IsInInstance()
	if src.fadeArena and kind == "arena" then return true end
	if src.fadeBG and kind == "pvp" then return true end
	if src.fadeDungeon and kind == "party" then return true end
	if src.fadeRaid and kind == "raid" then return true end
	return false
end

function AB.ShouldFadeBar(name, cfg)
	cfg = cfg or ns.db.actionBars
	local mode = AB.BarMode(name, cfg)
	if mode == "show" then return false end
	local b = cfg.bars and cfg.bars[name]
	local condSrc = (b and b.fadeWhen ~= nil) and b or cfg
	return AB.ShouldFadeNow(condSrc)
end

local origScale = setmetatable({}, { __mode = "k" })
local function ApplyScales()
	local editing = EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive()
	if editing then return end
	local cfg = ns.db.actionBars
	ns:RunOOC(function()
		for _, def in ipairs(AB.BARS) do
			local bar = GetBar(def[1])
			local b = cfg.bars and cfg.bars[def[1]]
			local s = b and b.scale
			if bar and s and math.abs(s - 1) > 0.001 then
				if origScale[bar] == nil then origScale[bar] = bar:GetScale() or 1 end
				if math.abs((bar:GetScale() or 1) - s) > 0.001 then bar:SetScale(s) end
			elseif bar and origScale[bar] ~= nil then
				bar:SetScale(origScale[bar])
				origScale[bar] = nil
			end
		end
	end)
end
AB.ApplyScales = ApplyScales

local function UpdateFade()
	local cfg = ns.db.actionBars
	local anyManaged = false
	for _, def in ipairs(AB.BARS) do
		if AB.BarMode(def[1], cfg) ~= "show" then anyManaged = true break end
	end
	if not anyManaged and not AB.anyFaded then return end
	AB.anyFaded = anyManaged
	local editing = EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive()
	for _, def in ipairs(AB.BARS) do
		local name = def[1]
		local bar = GetBar(name)
		if bar then
			local mode = AB.BarMode(name, cfg)
			local alpha = 1
			if mode ~= "show" and not editing and not ns.unlocked and AB.ShouldFadeBar(name, cfg) then
				if mode == "hide" then
					alpha = 0
				elseif not BarHovered(bar) then
					local b = cfg.bars and cfg.bars[name]
					alpha = (b and b.fadeAlpha ~= nil) and b.fadeAlpha or (cfg.fadeAlpha or 0)
				end
			end
			local curA = bar:GetAlpha()
			if issecret(curA) or curA ~= alpha then bar:SetAlpha(alpha) end
		end
	end
end

-- Keybinds off, but shown on the bar under the mouse. StyleText puts them back to hidden, so a
-- skinned bar forgets what was last painted here. Kept in a weak table (zero fields on Blizzard bars).
local function UpdateHotkeyHover()
	local cfg = ns.db.actionBars
	if cfg.hotkeys or not cfg.hotkeysHover then return end
	for _, def in ipairs(AB.BARS) do
		local bar = not def[3] and GetBar(def[1])
		if bar then
			local over = BarHovered(bar)
			if over ~= (hotkeysShown[bar] or false) then
				hotkeysShown[bar] = over
				local buttons = bar.actionButtons
				if buttons then
					for i = 1, #buttons do SyncHotkeyAlpha(buttons[i], over) end
				end
			end
		end
	end
end
AB.UpdateHotkeyHover = UpdateHotkeyHover

local function OnTick()
	UpdateFade()
	UpdateHotkeyHover()
end

local function NeedsTicker()
	local cfg = ns.db.actionBars
	if not cfg.hotkeys and cfg.hotkeysHover then return true end
	for _, def in ipairs(AB.BARS) do
		if AB.BarMode(def[1], cfg) == "mouseover" then return true end
	end
	return false
end

local function SyncTicker()
	if NeedsTicker() then
		if not AB.ticker then
			AB.ticker = C_Timer.NewTicker(0.1, ns.Timed("Action bar fade", OnTick))
		end
	elseif AB.ticker then
		AB.ticker:Cancel()
		AB.ticker = nil
	end
end

AB.CONFLICTS = { "Bartender4", "Dominos", "ElvUI" } -- also shown in the module list

function AB:Init()
	if not ns.db.actionBars.enabled then return end
	if C_AddOns and C_AddOns.IsAddOnLoaded then
		for _, other in ipairs(AB.CONFLICTS) do
			if C_AddOns.IsAddOnLoaded(other) then
				ns:Print("Action bar skin is off because " .. other .. " is loaded.")
				return
			end
		end
	end
	AB.active = true
	SkinAll()
	ApplyScales()
	-- bars and buttons Blizzard builds or re-lays out later
	for _, def in ipairs(AB.BARS) do
		local bar = not def[3] and GetBar(def[1])
		if bar and bar.UpdateGridLayout then
			hooksecurefunc(bar, "UpdateGridLayout", function(self)
				if InCombatLockdown() then
					ns:RunOOC("abSkin:" .. tostring(def[1]), function() pcall(AB.SkinBar, self) end)
				else
					pcall(AB.SkinBar, self)
				end
			end)
		end
		if bar and bar.UpdateEndCaps then
			hooksecurefunc(bar, "UpdateEndCaps", function(self) pcall(StripBarArt, self) end)
		end
	end
	if type(ActionButton_UpdateCooldownNumberHidden) == "function" then
		hooksecurefunc("ActionButton_UpdateCooldownNumberHidden", function(b)
			if skinned[b] then pcall(AB.StyleCooldownNumbers, b) end
		end)
	end
	if type(ActionButton_UpdateRangeIndicator) == "function" then
		hooksecurefunc("ActionButton_UpdateRangeIndicator", function(b)
			if skinned[b] then pcall(SyncHotkeyAlpha, b) end
		end)
	end
	ns:On("PLAYER_ENTERING_WORLD", function()
		if not AB.worldSkinned then
			AB.worldSkinned = true
			C_Timer.After(0, function() ns:RunOOC(SkinAll); UpdateFade() end)
		else
			UpdateFade()
		end
	end)
	ns:On("ZONE_CHANGED_NEW_AREA", UpdateFade)
	ns:On("PLAYER_REGEN_DISABLED", function() UpdateFade(); C_Timer.After(0, UpdateFade) end)
	ns:On("PLAYER_REGEN_ENABLED", function() UpdateFade(); C_Timer.After(0, UpdateFade) end)
	if EditModeManagerFrame and EditModeManagerFrame.HookScript then
		EditModeManagerFrame:HookScript("OnShow", UpdateFade)
		EditModeManagerFrame:HookScript("OnHide", UpdateFade)
	end
	table.insert(ns.lockCallbacks, UpdateFade)
	ns:On("UPDATE_BINDINGS", function() C_Timer.After(0, function() ns:RunOOC(SkinAll) end) end)
	UpdateFade()
	SyncTicker()
	AB.KeepVehicleExit()
end

-- The vehicle / taxi exit button lives on Action Bar 1, so fading that bar used to hide it.
-- It ignores the bar's fade and shows whenever Blizzard shows it.
function AB.KeepVehicleExit()
	local b = _G.MainMenuBarVehicleLeaveButton or (_G.MainActionBar and _G.MainActionBar.VehicleLeaveButton)
	if not (b and b.SetIgnoreParentAlpha) then return end
	ns:RunOOC(function()
		b:SetIgnoreParentAlpha(true)
		b:SetAlpha(1)
	end)
end

-- Blizzard's own "Lock Action Bars" setting, so this and the game's options always agree. It works
-- with or without the skin. The pick-up key (Shift by default) still moves buttons while locked.
function AB.ButtonsLocked()
	return GetCVarBool("lockActionBars") and true or false
end

function AB.SetButtonsLocked(locked)
	ns:RunOOC(function() SetCVar("lockActionBars", locked and "1" or "0") end)
end

function AB:Refresh()
	if not AB.active then return end
	SkinAll()
	ApplyScales()
	UpdateFade()
	SyncTicker()
end

ns:RegisterModule("ActionBars", AB)
