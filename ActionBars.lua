-- StinkieUI: action bar skin. Restyles Blizzard's own bars (layout, size and position stay in
-- Edit Mode), so keybinds, paging, vehicle bars and secure behaviour are untouched.
-- Look matches the Cooldown Manager skin: zoomed icon, 1px black edge, square swipe.
local _, ns = ...

local AB = {}
ns.ActionBars = AB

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

local function StyleText(b)
	local cfg = ns.db.actionBars
	if b.HotKey then
		local st = cfg.hotkeyStyle
		ns.ApplyText(b.HotKey, st)
		b.HotKey:ClearAllPoints()
		b.HotKey:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
		b.HotKey:SetAlpha(cfg.hotkeys and 1 or 0)
	end
	if b.Count then
		ns.ApplyText(b.Count, cfg.countStyle)
		b.Count:ClearAllPoints()
		b.Count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
	end
	if b.Name then
		ns.ApplyText(b.Name, cfg.macroStyle)
		b.Name:ClearAllPoints()
		b.Name:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 2, 2)
		b.Name:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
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
	end
	if icon then ns.ZoomIcon(icon) end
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
		if type(w) ~= "number" or w <= 0 then w = 36 end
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
	bar.SUIHotkeysShown = nil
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
	if bar:IsMouseOver() then return true end
	-- keep the bar up while one of its flyouts is open or something is being dragged onto it
	local flyout = _G.SpellFlyout
	if flyout and flyout:IsShown() then
		local parent = flyout:GetParent()
		if parent and parent.bar == bar then return true end
	end
	if GetCursorInfo() then return true end
	return false
end

-- Whether ticked mouseover bars should hide right now (always, or only under chosen conditions).
function AB.ShouldFadeNow(cfg)
	cfg = cfg or ns.db.actionBars
	if cfg.fadeWhen ~= "conditions" then return true end
	if cfg.fadeCombat and UnitAffectingCombat("player") then return true end
	local _, kind = IsInInstance()
	if cfg.fadeArena and kind == "arena" then return true end
	if cfg.fadeBG and kind == "pvp" then return true end
	if cfg.fadeDungeon and kind == "party" then return true end
	if cfg.fadeRaid and kind == "raid" then return true end
	return false
end

local function UpdateFade()
	local cfg = ns.db.actionBars
	-- no bar set to mouseover and none left faded: nothing to do
	if not next(cfg.mouseover) and not AB.anyFaded then return end
	local anyMouseover = false
	for _, v in pairs(cfg.mouseover) do if v then anyMouseover = true break end end
	if not anyMouseover and not AB.anyFaded then return end
	AB.anyFaded = anyMouseover
	local shouldFade = AB.ShouldFadeNow(cfg)
	local editing = EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive()
	for _, def in ipairs(AB.BARS) do
		local bar = GetBar(def[1])
		if bar then
			local alpha = 1
			if cfg.mouseover[def[1]] and shouldFade and not editing and not ns.unlocked and not BarHovered(bar) then
				alpha = cfg.fadeAlpha or 0
			end
			if bar:GetAlpha() ~= alpha then bar:SetAlpha(alpha) end
		end
	end
end

-- Keybinds off, but shown on the bar under the mouse. StyleText puts them back to hidden, so a
-- skinned bar forgets what was last painted here.
local function UpdateHotkeyHover()
	local cfg = ns.db.actionBars
	if cfg.hotkeys or not cfg.hotkeysHover then return end
	for _, def in ipairs(AB.BARS) do
		local bar = not def[3] and GetBar(def[1])
		if bar then
			local over = BarHovered(bar)
			if over ~= (bar.SUIHotkeysShown or false) then
				bar.SUIHotkeysShown = over
				for _, b in ipairs(bar.actionButtons or {}) do
					if b.HotKey then b.HotKey:SetAlpha(over and 1 or 0) end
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
	-- bars and buttons Blizzard builds or re-lays out later
	for _, def in ipairs(AB.BARS) do
		local bar = not def[3] and GetBar(def[1])
		if bar and bar.UpdateGridLayout then
			hooksecurefunc(bar, "UpdateGridLayout", function(self) AB.SkinBar(self) end)
		end
		if bar and bar.UpdateEndCaps then
			hooksecurefunc(bar, "UpdateEndCaps", StripBarArt)
		end
	end
	if type(ActionButton_UpdateCooldownNumberHidden) == "function" then
		hooksecurefunc("ActionButton_UpdateCooldownNumberHidden", function(b)
			if skinned[b] then AB.StyleCooldownNumbers(b) end
		end)
	end
	ns:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(0, function() ns:RunOOC(SkinAll) end) end)
	ns:On("UPDATE_BINDINGS", function() C_Timer.After(0, function() ns:RunOOC(SkinAll) end) end)
	AB.ticker = C_Timer.NewTicker(0.1, ns.Timed("Action bar fade", OnTick))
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
	UpdateFade()
end

ns:RegisterModule("ActionBars", AB)
