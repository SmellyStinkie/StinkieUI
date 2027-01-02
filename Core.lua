-- StinkieUI: core, saved variables, fonts and text styles, events, movers, Blizzard frame hiding.
local addonName, ns = ...

ns.name = addonName
-- The version lives in one place: the TOC's "## Version:" line.
do
	local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	local v = getMeta and getMeta(addonName, "Version")
	ns.version = (type(v) == "string" and v ~= "" and not v:find("^@")) and v or "dev"
end
-- Caught errors go here. Report.lua replaces this to also keep them for /stinkie report; this
-- one is the fallback, so a catch can never itself fail.
function ns.Error(err) geterrorhandler()(err) end
ns.TEXTURE = [[Interface\Buttons\WHITE8X8]]
ns.MEDIA = {
	cross = [[Interface\AddOns\StinkieUI\Media\cross]],
	logo = [[Interface\AddOns\StinkieUI\Media\logo]],
	logoIcon = [[Interface\AddOns\StinkieUI\Media\logo_icon]], -- addon list and compartment icon
	ringThin = [[Interface\AddOns\StinkieUI\Media\ring_thin]], -- circular border ring
	arrow = [[Interface\AddOns\StinkieUI\Media\arrow]], -- white arrowhead pointing up with a black outline (tinted)
	star = [[Interface\AddOns\StinkieUI\Media\star]],   -- white star with a black outline (tinted gold/silver)
	edge = [[Interface\AddOns\StinkieUI\Media\edge]],   -- square outline
	blank = [[Interface\AddOns\StinkieUI\Media\blank]],
	flag = [[Interface\AddOns\StinkieUI\Media\flag]], -- white flag, tinted per team
	dot = [[Interface\AddOns\StinkieUI\Media\dot]],   -- white disc with a black outline (tinted)
	roleHealer = [[Interface\AddOns\StinkieUI\Media\role_healer]], -- role icons (white, tinted)
	roleTank = [[Interface\AddOns\StinkieUI\Media\role_tank]],
	roleDamage = [[Interface\AddOns\StinkieUI\Media\role_damage]],
	damageFont = [[Interface\AddOns\StinkieUI\Media\StinkieRoleDamage.ttf]],
	orb = [[Interface\AddOns\StinkieUI\Media\orb]],   -- grey Kotmogu-style ball, tinted per orb
	magicGlow = [[Interface\AddOns\StinkieUI\Media\magic_glow]], -- blue glow ring for Magic (dispellable) debuffs
	-- role fonts: show a role icon from a (possibly secret) scoreboard role number, display-only.
	-- "4" (healer) draws a cross in the first, "1" (tank) draws a shield in the second; every
	-- other character is empty. See Media/README-fonts.txt.
	healerFont = [[Interface\AddOns\StinkieUI\Media\StinkieRoleHealer.ttf]],
	tankFont = [[Interface\AddOns\StinkieUI\Media\StinkieRoleTank.ttf]],
}
ns.TANK_COLOR = { 0.55, 0.75, 1.00 }
-- battleground role icons: healers are green on both teams
ns.ROLE_COLORS = { HEALER = { 0.15, 0.95, 0.25 }, TANK = { 0.55, 0.75, 1.00 }, DAMAGER = { 1.00, 0.40, 0.35 } }

-- Objective carriers (Enum.PvPUnitClassification) -> our own crisp icon + color, or a Blizzard atlas.
local HORDE_RED, ALLIANCE_BLUE = { 1.00, 0.18, 0.18 }, { 0.20, 0.55, 1.00 }
ns.CARRIER_STYLE = {
	FlagCarrierHorde = { tex = "flag", color = HORDE_RED },
	FlagCarrierAlliance = { tex = "flag", color = ALLIANCE_BLUE },
	FlagCarrierNeutral = { tex = "flag", color = { 1.00, 1.00, 1.00 } },
	OrbCarrierBlue = { tex = "orb", color = { 0.20, 0.60, 1.00 } },
	OrbCarrierGreen = { tex = "orb", color = { 0.20, 1.00, 0.30 } },
	OrbCarrierOrange = { tex = "orb", color = { 1.00, 0.60, 0.10 } },
	OrbCarrierPurple = { tex = "orb", color = { 0.75, 0.30, 1.00 } },
	CartRunnerHorde = { atlas = "nameplates-icon-cart-horde" },
	CartRunnerAlliance = { atlas = "nameplates-icon-cart-alliance" },
	AssassinHorde = { atlas = "nameplates-icon-bounty-horde" },
	AssassinAlliance = { atlas = "nameplates-icon-bounty-alliance" },
}
local carrierByValue
-- style for a readable classification value, or nil
function ns.CarrierStyle(value)
	if ns.issecret(value) or value == nil then return nil end
	if not carrierByValue then
		carrierByValue = {}
		local E = Enum and Enum.PvPUnitClassification
		if E then
			for key, style in pairs(ns.CARRIER_STYLE) do
				if E[key] ~= nil then carrierByValue[E[key]] = style end
			end
		end
	end
	return carrierByValue[value]
end

-- Puts a carrier style on a texture.
function ns.ApplyCarrierStyle(tex, style)
	if style.atlas then
		tex:SetAtlas(style.atlas)
		tex:SetVertexColor(1, 1, 1, 1)
	else
		tex:SetTexture(ns.MEDIA[style.tex], "CLAMP", "CLAMP", "TRILINEAR")
		tex:SetVertexColor(style.color[1], style.color[2], style.color[3], 1)
	end
end

-- Puts a role number (readable or secret) on a role-font string. Readable roles may also be
-- the strings "HEALER"/"TANK". Never compares or branches on a secret.
function ns.SetRoleText(fs, role)
	if ns.issecret(role) then
		fs:SetText(string.format("%d", role))
		return
	end
	if role == nil then fs:SetText("") return end
	if type(role) == "string" then
		fs:SetText(role == "HEALER" and "4" or role == "TANK" and "1" or role == "DAMAGER" and "2" or "")
		return
	end
	fs:SetText(string.format("%d", role))
end
-- WoW Forever (Classic+) runs the same 12.1.5 interface but has no arena
ns.IS_FOREVER = type(WOW_PROJECT_ID) == "number" and type(WOW_PROJECT_CAMELOT) == "number" and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
-- fallback if the project constants aren't there: Forever's interface number is 1xxxx (16001)
if not ns.IS_FOREVER and GetBuildInfo then
	local toc = select(4, GetBuildInfo())
	if type(toc) == "number" and toc >= 10000 and toc < 20000 then ns.IS_FOREVER = true end
end
ns.HAS_ARENA = not ns.IS_FOREVER
ns.HAS_FOLIO = not ns.IS_FOREVER -- Omnium Folio (expansion button)
ns.HEALER_GREEN = { 0.15, 0.95, 0.25 }
ns.HEALER_RED = { 0.95, 0.15, 0.15 }
-- Brand colors, taken from the Stinkie logo (Media/logo.tga)
ns.BRAND = {
	bg = { 0.055, 0.050, 0.035 },      -- logo background (warm black)
	green = { 0.75, 0.80, 0.16 },      -- skull / fel flame
	plum = { 0.43, 0.20, 0.26 },       -- hood
	plumDark = { 0.17, 0.08, 0.11 },
	orange = { 0.93, 0.55, 0.12 },     -- trim
	cream = { 1.00, 0.98, 0.70 },      -- wordmark
}
ns.ACCENT = ns.BRAND.green
ns.ACCENT_HEX = "bfcc29"

---------------------------------------------------------------------------
-- Visual themes (extensible registry; add a table here to ship a new look)
---------------------------------------------------------------------------
-- borderStyle: "flat" (1px edges) | "curved" (polished obsidian-gold curved borders)
-- windowSkins: "flat" (Stinkie flat dark) | "curved" (obsidian-gold rounded)
-- closeButtons: "flat" | "curved"
ns.THEMES = {
	{
		id = "flat",
		name = "Stinkie Flat",
		desc = "Flat bars, crisp 1px borders, zoomed icons, and flat dark Blizzard windows.",
		borderStyle = "flat",
		barTexture = nil, -- nil = solid flat bar (ns.TEXTURE)
		barGloss = false,
		zoomIcons = true,
		portraits = false,
		windowSkins = "flat",
		closeButtons = "flat",
		defaultFont = nil,
		panelBg = { 0.055, 0.050, 0.035, 0.97 },
		headerBg = { 0.17, 0.08, 0.11, 1 },
		headerLine = { 0.43, 0.20, 0.26, 1 },
		borderColor = { 0, 0, 0, 1 },
		accent = { 0.75, 0.80, 0.16 },
	},
	{
		id = "wowPlus",
		name = "WoW Plus",
		desc = "Elevated WoW style: curved metallic gold borders, glossy shaded bars, circular unit portraits, and refined obsidian-gold windows.",
		borderStyle = "curved",
		edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
		edgeSize = 14,
		barTexture = [[Interface\TargetingFrame\UI-StatusBar]],
		barGloss = true,
		zoomIcons = true,
		portraits = true,
		windowSkins = "curved",
		closeButtons = "curved",
		defaultFont = nil,
		panelBg = { 0.06, 0.055, 0.075, 0.96 },
		headerBg = { 0.15, 0.10, 0.15, 1 },
		headerLine = { 0.82, 0.65, 0.26, 1 },
		borderColor = { 0.82, 0.66, 0.30, 0.98 },
		accent = { 0.94, 0.78, 0.32 },
	},
	{
		id = "blizzardTools",
		name = "WoW Default (Tools Only)",
		desc = "Keeps WoW's own unit frames, menus, bars, chat, and fonts untouched. Turns off visual/skin modules and keeps only PvP, Mythic+, History, and Quality of Life tools (reload to apply).",
		toolsOnly = true,
		borderStyle = "curved",
		edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
		edgeSize = 14,
		barTexture = [[Interface\TargetingFrame\UI-StatusBar]],
		barGloss = true,
		zoomIcons = false,
		portraits = false,
		windowSkins = "none",
		closeButtons = "none",
		defaultFont = nil,
		panelBg = { 0.06, 0.055, 0.075, 0.96 },
		headerBg = { 0.15, 0.10, 0.15, 1 },
		headerLine = { 0.82, 0.65, 0.26, 1 },
		borderColor = { 0.82, 0.66, 0.30, 0.98 },
		accent = { 0.94, 0.78, 0.32 },
	},
}
ns.THEMES_BY_ID = {}
for _, t in ipairs(ns.THEMES) do ns.THEMES_BY_ID[t.id] = t end

function ns.ThemeId()
	local id = ns.db and ns.db.theme
	return (id and ns.THEMES_BY_ID[id]) and id or "flat"
end

function ns.Theme(id)
	return ns.THEMES_BY_ID[id or ns.ThemeId()] or ns.THEMES[1]
end

-- Switches the active theme. Choosing "blizzardTools" saves your previous module/font choices and
-- disables all visual/frame/skin modules while keeping PvP, Mythic+, History, and QoL tools;
-- switching back restores your previous module choices without forcing Raid/Boss frames on.
function ns.ApplyTheme(id)
	if not (ns.db and ns.THEMES_BY_ID[id]) then return false end
	local prev = ns.ThemeId()
	ns.db.theme = id
	ns.InvalidateFont()
	if ns.Modules then
		if id == "blizzardTools" then
			if prev ~= "blizzardTools" then
				local savedMods = {}
				for k, v in pairs(ns.db.modules or {}) do savedMods[k] = v end
				ns.db.preToolsState = {
					modules = savedMods,
					globalFont = ns.db.globalFont,
					worldNameFont = ns.db.worldNameFont,
					combatTextFont = ns.db.combatTextFont,
				}
			end
			ns.Modules.Apply(ns.Modules.ToolsOnlyChoices())
			ns.db.globalFont = false
			ns.db.worldNameFont = false
			ns.db.combatTextFont = false
		elseif prev == "blizzardTools" then
			local st = ns.db.preToolsState
			if type(st) == "table" and type(st.modules) == "table" then
				ns.db.modules = ns.db.modules or {}
				for _, m in ipairs(ns.Modules.LIST) do
					if st.modules[m.id] ~= nil then
						ns.db.modules[m.id] = st.modules[m.id]
					else
						ns.db.modules[m.id] = ns.Modules.Available(m.id) and not ns.Modules.Conflict(m.id)
					end
				end
				ns.db.globalFont = st.globalFont ~= false
				ns.db.worldNameFont = st.worldNameFont ~= false
				ns.db.combatTextFont = st.combatTextFont == true
				ns.db.preToolsState = nil
			else
				-- Fallback when no snapshot exists: re-enable module flags without forcing off-by-default sub-toggles (like raid.enabled).
				ns.db.modules = ns.db.modules or {}
				for idKey, on in pairs(ns.Modules.FullChoices()) do ns.db.modules[idKey] = on end
				ns.db.globalFont = true
				ns.db.worldNameFont = true
			end
		end
	end
	return true
end

function ns.GetBarTexture()
	local t = ns.Theme()
	return (t and t.barTexture) or ns.TEXTURE
end

---------------------------------------------------------------------------
-- Fonts
---------------------------------------------------------------------------
ns.FONTS = {
	-- Condensed & Display Sans-serif (bundled, SIL OFL 1.1)
	{ "PT Sans Narrow Bold", [[Interface\AddOns\StinkieUI\Media\PTSansNarrow-Bold.ttf]] },
	{ "Barlow Condensed Bold", [[Interface\AddOns\StinkieUI\Media\BarlowCondensed-Bold.ttf]] },
	{ "Bebas Neue", [[Interface\AddOns\StinkieUI\Media\BebasNeue-Regular.ttf]] },
	{ "Anton", [[Interface\AddOns\StinkieUI\Media\Anton-Regular.ttf]] },
	{ "Fjalla One", [[Interface\AddOns\StinkieUI\Media\FjallaOne-Regular.ttf]] },
	-- Modern Sans-serif (bundled, SIL OFL 1.1)
	{ "Poppins Bold", [[Interface\AddOns\StinkieUI\Media\Poppins-Bold.ttf]] },
	{ "Lato Bold", [[Interface\AddOns\StinkieUI\Media\Lato-Bold.ttf]] },
	{ "Fira Sans Bold", [[Interface\AddOns\StinkieUI\Media\FiraSans-Bold.ttf]] },
	-- Serif & Fantasy (bundled, SIL OFL 1.1)
	{ "PT Serif Bold", [[Interface\AddOns\StinkieUI\Media\PTSerif-Bold.ttf]] },
	{ "Spectral Bold", [[Interface\AddOns\StinkieUI\Media\Spectral-Bold.ttf]] },
	{ "Crimson Text Bold", [[Interface\AddOns\StinkieUI\Media\CrimsonText-Bold.ttf]] },
	{ "Cardo Bold", [[Interface\AddOns\StinkieUI\Media\Cardo-Bold.ttf]] },
	{ "Arvo Bold", [[Interface\AddOns\StinkieUI\Media\Arvo-Bold.ttf]] },
	{ "Caudex Bold", [[Interface\AddOns\StinkieUI\Media\Caudex-Bold.ttf]] },
	{ "MedievalSharp", [[Interface\AddOns\StinkieUI\Media\MedievalSharp.ttf]] },
	-- Monospace (bundled, SIL OFL 1.1)
	{ "IBM Plex Mono Bold", [[Interface\AddOns\StinkieUI\Media\IBMPlexMono-Bold.ttf]] },
	{ "Share Tech Mono", [[Interface\AddOns\StinkieUI\Media\ShareTechMono-Regular.ttf]] },
	-- Game built-ins
	{ "Friz Quadrata", [[Fonts\FRIZQT__.TTF]] },
	{ "Arial Narrow", [[Fonts\ARIALN.TTF]] },
	{ "Morpheus", [[Fonts\MORPHEUS.ttf]] },
	{ "Skurri", [[Fonts\skurri.ttf]] },
	{ "2002", [[Fonts\2002.TTF]] },
	{ "2002 Bold", [[Fonts\2002B.TTF]] },
}
ns.DEFAULT_FONT = "PT Sans Narrow Bold"
ns.GAME_FONT = STANDARD_TEXT_FONT -- captured before anything can change it

local fontPathCache

function ns.GetFontPath(wanted)
	if wanted and wanted ~= "" then
		for _, f in ipairs(ns.FONTS) do
			if f[1] == wanted then return f[2] end
		end
	end
	if not fontPathCache then
		local name = ns.db and ns.db.font or ns.DEFAULT_FONT
		if name == ns.DEFAULT_FONT then
			local th = ns.Theme()
			if th and th.defaultFont then name = th.defaultFont end
		end
		for _, f in ipairs(ns.FONTS) do
			if f[1] == name then fontPathCache = f[2] end
		end
		fontPathCache = fontPathCache or ns.FONTS[1][2]
	end
	return fontPathCache
end

-- Every text Stinkie UI styles is remembered (weakly) with its size and flags, so it can be
-- set again later. At a cold login the font file can be refused for a few seconds, and text set
-- before the UI scale is applied renders at the wrong size; re-setting fixes both.
local fontRegistry = setmetatable({}, { __mode = "k" })
local fontFailed = setmetatable({}, { __mode = "k" })
local fontWarned = false

-- Warm bundled font files on persistent off-screen FontStrings.
-- During load screens (activeOnly = true), warm ONLY the currently chosen font(s) plus the 3 tiny
-- 1 KB role symbol fonts so unused .ttf files never slow down login or zone transitions.
-- The remaining optional bundled fonts are staggered gently in the background after entering the
-- world (or finished on demand if the player opens a font picker first).
local fontWarmFrame
local fontWarmers = {}
local fontStaggerDone = false

local function EnsureWarmFrame()
	if not fontWarmFrame then
		fontWarmFrame = CreateFrame("Frame", nil, UIParent)
		fontWarmFrame:SetSize(1, 1)
		fontWarmFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -100, 100)
		fontWarmFrame:SetAlpha(0)
	end
end

local function WarmOneFont(p)
	if type(p) ~= "string" or p == "" then return false end
	EnsureWarmFrame()
	local entry = fontWarmers[p]
	if not entry then
		local fs = fontWarmFrame:CreateFontString(nil, "BACKGROUND")
		fs:SetPoint("CENTER")
		entry = { fs = fs, loaded = false }
		fontWarmers[p] = entry
	end
	if not entry.loaded then
		local ok = entry.fs:SetFont(p, 12, "OUTLINE")
		if ok ~= false and entry.fs:GetFont() ~= nil then
			entry.fs:SetText(" ")
			entry.loaded = true
		end
	end
	return entry.loaded
end

local function ActiveBundledPaths()
	local paths, seen = {}, {}
	local function add(p)
		if type(p) == "string" and p:find("StinkieUI\\Media\\", 1, true) and not seen[p] then
			seen[p] = true
			paths[#paths + 1] = p
		end
	end
	add(ns.GetFontPath())
	local abFont = ns.db and ns.db.actionBars and ns.db.actionBars.font
	if abFont and abFont ~= "" then add(ns.GetFontPath(abFont)) end
	for _, key in ipairs({ "healerFont", "tankFont", "damageFont" }) do
		add(ns.MEDIA[key])
	end
	return paths
end

local function AllBundledPaths()
	local paths, seen = {}, {}
	local function add(p)
		if type(p) == "string" and p:find("StinkieUI\\Media\\", 1, true) and not seen[p] then
			seen[p] = true
			paths[#paths + 1] = p
		end
	end
	for _, f in ipairs(ns.FONTS) do add(f[2]) end
	for _, key in ipairs({ "healerFont", "tankFont", "damageFont" }) do add(ns.MEDIA[key]) end
	return paths
end

local function WarmBundledFonts(activeOnly)
	local paths = activeOnly and ActiveBundledPaths() or AllBundledPaths()
	for _, p in ipairs(paths) do WarmOneFont(p) end
end
ns.WarmBundledFonts = WarmBundledFonts

local function StaggerWarmUnusedFonts()
	if fontStaggerDone then return end
	fontStaggerDone = true
	local queue = {}
	for _, p in ipairs(AllBundledPaths()) do
		if not (fontWarmers[p] and fontWarmers[p].loaded) then queue[#queue + 1] = p end
	end
	local i = 0
	local function step()
		i = i + 1
		if i > #queue then return end
		WarmOneFont(queue[i])
		if i < #queue then C_Timer.After(0.15, step) end
	end
	if #queue > 0 then C_Timer.After(3, step) end
end

local function RetryFonts(final, force)
	WarmBundledFonts(true)
	local path = ns.GetFontPath()
	-- text inside aura buttons is locked while auras are secret: skip it then, and never let one
	-- refused object stop the rest
	local locked = ns.AurasLocked and ns.AurasLocked()
	for obj, args in pairs(fontRegistry) do
		if not (args[3] and locked) then
			if force or fontFailed[obj] then
				pcall(ns.SetFont, obj, args[1], args[2], force)
			else
				local curPath, curSize, curFlags = obj:GetFont()
				local wantSize, wantFlags = args[1] or 12, args[2] or ""
				if curPath ~= path or not curSize or math.abs(curSize - wantSize) > 0.25 or (curFlags or "") ~= wantFlags then
					pcall(ns.SetFont, obj, args[1], args[2])
				end
			end
		end
	end
	if final and next(fontFailed) and not fontWarned then
		fontWarned = true
		ns:Print("Couldn't load font " .. path .. ". Using the game font. Type /stinkie fontcheck and send me the output.")
	end
end
ns.RetryFonts = RetryFonts
ns.ReapplyFonts = function(final) RetryFonts(final, true) end

-- outline setting -> font flags. Midnight takes "THICKOUTLINE" for the heavy outline.
local OUTLINE_FLAGS = { NONE = nil, OUTLINE = "OUTLINE", THICKOUTLINE = "THICKOUTLINE" }
function ns.OutlineFlags(outline)
	if outline == nil then return "OUTLINE" end
	return OUTLINE_FLAGS[outline]
end

-- Sets the chosen font on any font-bearing object. Falls back to the game font for that one
-- object only if the chosen file is refused, so a bad font can never blank or freeze the UI.
function ns.SetFont(obj, size, flags, force)
	local path = ns.GetFontPath()
	if flags == nil and not obj:IsObjectType("FontString") then flags = "" end -- EditBox/Font need a flags string
	local args = fontRegistry[obj]
	if args then args[1], args[2] = size, flags else fontRegistry[obj] = { size, flags, ns.inAuraInit or nil } end
	-- Skip redundant SetFont calls when the object already uses this exact font, size, and flags
	if not force and not fontFailed[obj] and obj.GetFont then
		local curPath, curSize, curFlags = obj:GetFont()
		if curPath == path and curSize and math.abs(curSize - size) < 0.01 and (curFlags or "") == (flags or "") then
			return true
		end
	end
	local ok = obj:SetFont(path, size, flags)
	if ok == false or obj:GetFont() == nil then
		obj:SetFont(ns.GAME_FONT, size, flags or "")
		fontFailed[obj] = true
		return false
	end
	fontFailed[obj] = nil
	return true
end

-- true if the client accepts this font file right now
function ns.FontLoads(path)
	ns.fontProbe = ns.fontProbe or UIParent:CreateFontString(nil, "BACKGROUND")
	return ns.fontProbe:SetFont(path, 12, "OUTLINE") ~= false
end

function ns.InvalidateFont()
	fontPathCache = nil
	fontWarned = false
	for size, name in pairs(ns.countdownFonts) do
		ns.SetFont(_G[name], size, "OUTLINE")
	end
end

-- Prints exactly what the client does with each font, for troubleshooting.
function ns:FontCheck()
	local fs = UIParent:CreateFontString(nil, "BACKGROUND")
	ns:Print("Selected font: " .. tostring(ns.db.font) .. " -> " .. ns.GetFontPath())
	for _, f in ipairs(ns.FONTS) do
		for _, flags in ipairs({ "OUTLINE", "" }) do
			local ok = fs:SetFont(f[2], 12, flags)
			local got = fs:GetFont()
			print(string.format("  %s [%s]: SetFont=%s GetFont=%s", f[1], flags == "" and "none" or flags, tostring(ok), tostring(got)))
		end
	end
	for _, key in ipairs({ "healerFont", "tankFont", "damageFont" }) do
		local ok = fs:SetFont(ns.MEDIA[key], 12, "OUTLINE")
		print(string.format("  role %s: SetFont=%s", key, tostring(ok)))
	end
	for _, flags in ipairs({ "OUTLINE", "THICKOUTLINE", "OUTLINE, THICK" }) do
		local ok = fs:SetFont(ns.GetFontPath(), 12, flags)
		local _, _, got = fs:GetFont()
		print(string.format("  flags %q: SetFont=%s, client reports %q", flags, tostring(ok), tostring(got)))
	end
	local _, build, _, toc = GetBuildInfo()
	print("  worldNameFont=" .. tostring(ns.db.worldNameFont) .. " UNIT_NAME_FONT=" .. tostring(UNIT_NAME_FONT)
		.. " WorldTextMinSize=" .. tostring(C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("WorldTextMinSize")))
	print("  client " .. tostring(build) .. " / " .. tostring(toc))
end

-- Font objects for cooldown countdown numbers (Cooldown:SetCountdownFont takes a font object name).
ns.countdownFonts = {}
function ns.GetCountdownFont(size)
	size = math.max(8, math.floor(size + 0.5))
	local name = ns.countdownFonts[size]
	if not name then
		name = "StinkieUI_CountdownFont" .. size
		local font = CreateFont(name)
		ns.SetFont(font, size, "OUTLINE")
		ns.countdownFonts[size] = name
	end
	return name
end

-- Text style: { size, outline = "NONE"|"OUTLINE"|"THICKOUTLINE", color = {r,g,b}, classColor }
function ns.ApplyText(fs, style, r, g, b)
	local flags = ns.OutlineFlags(style.outline or "OUTLINE")
	ns.SetFont(fs, style.size or 12, flags)
	if not flags then
		fs:SetShadowOffset(1, -1)
		fs:SetShadowColor(0, 0, 0, 1)
	else
		fs:SetShadowOffset(0, 0)
	end
	if r then
		fs:SetTextColor(r, g, b)
	else
		local c = style.color or { 1, 1, 1 }
		fs:SetTextColor(c[1], c[2], c[3])
	end
end

---------------------------------------------------------------------------
-- Defaults. Points are { anchorPoint, x, y } relative to the same point on UIParent.
---------------------------------------------------------------------------
local function text(size, classColor)
	return { size = size, outline = "OUTLINE", color = { 1, 1, 1 }, classColor = classColor or false }
end
ns.TextDefaults = text

local function castbar(enabled, width, height, point, textSize)
	return {
		enabled = enabled,
		attached = false, -- true: sits under the unit frame and matches its width
		width = width,
		height = height,
		showText = true,
		showTime = true,
		textStyle = text(textSize or 11),
		point = point,
	}
end

local function unit(t)
	t.enabled = true
	t.showName = t.showName ~= false
	t.nameFormat = "full" -- full | first | last
	t.showLevel = false
	t.showLevelNPCOnly = false
	t.leaderIcon = false -- crown on the group leader
	t.marker = false -- raid icon (star, skull...) on the frame's top edge unless moved
	t.markerSize = 18
	t.markerAnchor = "TOP" -- TOP | BOTTOM | LEFT | RIGHT | CENTER, then moved by X / Y
	t.markerX = 0
	t.markerY = 0
	t.oocIcon = false -- out-of-combat (Sap) icon when unit is not in combat (off by default)
	t.oocIconSize = 20
	t.oocIconAnchor = "TOPRIGHT" -- TOPLEFT | TOPRIGHT | BOTTOMLEFT | BOTTOMRIGHT | TOP | BOTTOM | LEFT | RIGHT | CENTER
	t.oocIconX = 0
	t.oocIconY = 0
	if t.portrait == nil then t.portrait = false end
	t.portraitShape = t.portraitShape or "square" -- "round" | "square"
	if t.portraitBorder == nil then t.portraitBorder = true end
	t.portraitStyle = t.portraitStyle or "flat"   -- "flat" (2D) | "animated" (3D PlayerModel)
	t.portraitSide = t.portraitSide or "LEFT"     -- "LEFT" | "RIGHT"
	t.nameAbove = false
	t.healthText = "percent"
	t.healthPrecision = "short" -- short (1M) | decimal (1.2M) | exact (1,245,678)
	t.shields = true -- absorb shield and overshield on the health bar
	t.nameStyle = text(t.textSize or 12)
	t.healthStyle = text(t.textSize or 12)
	t.textSize = nil
	return t
end

ns.DB_VERSION = 19
ns.defaults = {
	version = ns.DB_VERSION,
	theme = "flat", -- flat (Stinkie Flat) | wowPlus (WoW Plus)
	scale = 1,
	font = ns.DEFAULT_FONT,
	globalFont = true,      -- also apply the font to Blizzard's UI (tooltips, buffs, meters, settings, ...)
	combatTextFont = false, -- floating combat text (needs relog)
	worldNameFont = true,   -- names and guild names above characters, yours included (needs relog)
	worldNameMinSize = 0,   -- minimum pixel size of floating 3D world names (0 = game default, controls WorldTextMinSize)
	classColorHealth = true,
	castEmpowerRanks = true, -- castbars: a line and number where each empower rank is reached
	colors = {
		background = { 0.06, 0.06, 0.07, 0.85 },
		health = { 0.30, 0.30, 0.32 },      -- used when class colors are off
		castInterruptible = { 1.00, 0.70, 0.10 },
		castNotInterruptible = { 0.55, 0.55, 0.60 },
		castFailed = { 0.85, 0.20, 0.20 },
		healthBackground = { 0.17, 0.17, 0.18, 1 }, -- empty part of health bars
		absorb = { 1.00, 0.82, 0.25, 0.55 },     -- shield, drawn after current health
		overAbsorb = { 1.00, 0.88, 0.40, 0.85 }, -- shield larger than missing health, drawn backwards over the top half
	},
	units = {
		player = unit({
			width = 150, height = 24, showPower = true, powerHeight = 6,
			portrait = true,
			powerOnlyMana = false, -- only show the power bar when your current resource is Mana (e.g. hide on Shadow, show on Holy)
			healPrediction = true, -- incoming heals and heal absorbs on the health bar
			druidMana = false, druidManaHeight = 5, -- Druids: show a mana bar under the frame while shifted (or always if power bar is off)
			dispelColor = false, dispelBorder = false, -- highlight when you have a debuff you can dispel
			dispelAlpha = 0.55, dispelBorderThickness = 2, dispelGlow = "none",
			auras = { enabled = true, size = 20, max = 8, position = "ABOVE", showSmall = true,
				debuffs = true, debuffFilter = "all", debuffX = 0, debuffY = 0,
				ccIcon = false, ccIconSize = 0, ccIconSide = "RIGHT",
				buffs = true, buffFilter = "all", buffSize = 20, buffMax = 8,
				buffPosition = "BELOW", buffX = 0, buffY = 0 },
			point = { "BOTTOM", -230, 240 },
			castbar = castbar(true, 220, 18, { "BOTTOM", 0, 190 }, 12),
		}),
		target = unit({
			width = 150, height = 24, showPower = true, powerHeight = 6,
			portrait = true, portraitSide = "RIGHT",
			point = { "BOTTOM", 230, 240 },
			dispelColor = false, dispelBorder = false, -- highlight when target has a dispellable debuff or purgeable buff
			dispelAlpha = 0.55, dispelBorderThickness = 2, dispelGlow = "none",
			eliteIcon = true, eliteSize = 16, eliteCorner = "TOPLEFT", -- gold star: elite / boss, silver: rare
			auras = { enabled = true, size = 24, max = 8, position = "BELOW", showSmall = true,
				debuffs = true, debuffFilter = "all", debuffX = 0, debuffY = 0,
				ccIcon = true, ccIconSize = 0, ccIconSide = "RIGHT",
				buffs = true, buffFilter = "all", buffSize = 20, buffMax = 8, -- buffFilter: all | mine (the ones you cast)
				buffPosition = "AUTO", buffX = 0, buffY = 0 }, -- AUTO (the other side from the icons) | ABOVE | BELOW
			castbar = castbar(true, 180, 16, { "BOTTOM", 230, 300 }),
		}),
		targettarget = unit({
			width = 80, height = 16, showPower = false, powerHeight = 4, textSize = 10,
			point = { "BOTTOM", -400, 290 },
		}),
		focus = unit({
			width = 120, height = 18, showPower = true, powerHeight = 4, textSize = 11,
			point = { "BOTTOM", 230, 400 },
			dispelColor = false, dispelBorder = false, -- highlight when focus has a dispellable debuff or purgeable buff
			dispelAlpha = 0.55, dispelBorderThickness = 2, dispelGlow = "none",
			eliteIcon = true, eliteSize = 14, eliteCorner = "TOPLEFT",
			auras = { enabled = true, size = 20, max = 6, position = "BELOW", showSmall = true,
				debuffs = true, debuffFilter = "mine", debuffX = 0, debuffY = 0,
				ccIcon = true, ccIconSize = 0, ccIconSide = "RIGHT",
				buffs = false, buffFilter = "all", buffSize = 18, buffMax = 6,
				buffPosition = "AUTO", buffX = 0, buffY = 0 },
			castbar = castbar(true, 160, 14, { "BOTTOM", 230, 365 }),
		}),
		pet = unit({
			width = 80, height = 12, showPower = false, powerHeight = 3, textSize = 9,
			portrait = true,
			showName = false,
			auras = { enabled = false, size = 16, max = 6, position = "ABOVE", showSmall = true,
				debuffs = true, debuffFilter = "all", debuffX = 0, debuffY = 0,
				ccIcon = false, ccIconSize = 0, ccIconSide = "RIGHT",
				buffs = false, buffFilter = "mine", buffSize = 16, buffMax = 6,
				buffPosition = "BELOW", buffX = 0, buffY = 0 },
			point = { "BOTTOM", -265, 212 },
		}),
	},
	party = {
		enabled = true, width = 130, height = 34,
		targetThickness = 1, targetColor = { 1, 1, 1 }, targetAlpha = 1, targetGlow = "none", -- the outline on the party member you have targeted
		power = "all", -- all | healer | none
		powerHeight = 5,
		spacing = 10,
		growth = "DOWN", -- DOWN | UP
		showPlayer = false,
		trinketSide = "LEFT", -- trinket + major cooldowns side; crowd control sits on the other side
		ccIcon = true, defensiveIcon = true, offensiveIcon = true, dispelIcons = true,
		majorCDWhere = "always", -- always | pvpMplus (PvP + M+/Dungeons) | pvp (Arena + BGs) | mplus (M+/Dungeons)
		majorCDSize = 0, -- 0 = frame height
		majorCDPerRow = 4, -- icons before wrapping to a second row
		majorCDDefMax = 2, -- max big / external defensive icons per kind
		majorCDOffMax = 2, -- max major offensive icons
		dispelColor = false, dispelBorder = false, -- highlight the frame in the dispel color when a dispellable debuff is on them
		dispelAlpha = 0.55, dispelBorderThickness = 2, dispelGlow = "none",
		ccSize = 0, -- 0 = frame height
		ccMax = 2,
		dispelPosition = "BELOW", -- BELOW (row under the frame) | SIDE (after the CC icons) | HEALTH (the health bar's bottom left corner)
		dispelSize = 0, -- 0 = 60% of the frame height
		dispelX = 0, dispelY = 0, -- moved from that spot, e.g. up onto the health bar
		buffs = true, buffFilter = "all", -- mine | all
		buffPosition = "ON", -- ON (the frame's bottom right corner) | BELOW (the row under the frame)
		buffSize = 16, buffMax = 3,
		healthText = "percent", healthPrecision = "short",
		nameFormat = "full", showLevel = false,
		marker = false, markerSize = 16, -- raid icon (target marker): on the frame's top edge unless moved
		markerAnchor = "TOP", markerX = 0, markerY = 0, -- TOP | BOTTOM | LEFT | RIGHT | CENTER, then moved by X / Y
		portrait = true, portraitShape = "square", portraitBorder = true, portraitStyle = "flat", portraitSide = "LEFT",
		leaderIcon = false, -- crown on the group leader
		rangeFade = true,
		healerIcon = true, healerSize = 12,
		tankIcon = false, tankSize = 14, -- a shield on tanks
		readyCheck = true, -- ready check answers in the middle of the frame
		statusIcons = true, statusIconSize = 24, -- a summon or resurrection on its way, in the middle of the health bar
		nameStyle = text(12),
		healthStyle = text(12),
		castbar = { enabled = false, height = 10, textStyle = text(10) },
		trinket = true, trinketSize = 26,
		hideInBattlegrounds = true,
		hideInRaid = true, -- hidden while you're in a raid group
		point = { "LEFT", 330, 120 },
	},
	minimapButton = {
		enabled = true,
		angle = 225, -- degrees around the minimap (225 = bottom-left)
		size = 30,
		locked = false,
	},
	minimap = {
		enabled = true,
		shape = "ROUND", -- ROUND | SQUARE
		border = true, borderColor = { 0, 0, 0 }, borderSize = 1,
		hideHeaderArt = false,
		buttons = "show", -- show | mouseover | hide (tracking, addon list, expansion button, zoom, addon buttons)
		calendar = true, calendarScale = 1,
		zoneText = true, zoneStyle = text(13),
		clock = true, clockStyle = text(12),
		-- coords = nil leaves Blizzard's "show coordinates" setting as it is
		coordStyle = text(11), coordPosition = "BOTTOM", coordX = 0, coordY = 0,
		hideArena = false, hidePvP = false, hideMPlus = false, hideRaid = false,
		headerGap = 2, -- square: space between the zone bar and the map
		mailCorner = "TOPRIGHT", -- square: TOPLEFT / TOPRIGHT / BOTTOMLEFT / BOTTOMRIGHT / DEFAULT
		dielCorner = "TOPLEFT", -- WoW Forever's day / night icon on a square map: a corner | HIDE | DEFAULT
		folio = true, folioCorner = "BOTTOMLEFT", folioScale = 0.7, folioInset = 14, folioX = 0, folioY = 0, -- Omnium Folio (expansion button)
		buttonCollector = false, collectorCorner = "BOTTOMRIGHT", -- gather third-party addon minimap buttons into a flat tray
	},
	arenaAssist = {
		countdownScale = 1.3, -- timer numbers on PvP Assist and party CC / trinket icons
		conquestProgress = true, -- Legend / Strategist / Gladiator progress beside ratings on the PvP Rated tab
		-- party frame extras
		ccGlow = "pulse", ccGlowColor = { 1.00, 0.25, 0.25 }, ccGlowThickness = 2,
		magicGlow = true, -- party CC and healer-in-CC icons glow blue when the CC is Magic (Singe Magic can remove it)
		trinketGlow = "none", trinketGlowColor = { 0.75, 0.80, 0.16 }, trinketGlowThickness = 2,
		partyDefGlow = "none", partyDefGlowColor = { 0.25, 0.75, 1.00 }, partyDefGlowThickness = 2,
		partyOffGlow = "static", partyOffGlowColor = { 1.00, 0.45, 0.15 }, partyOffGlowThickness = 2,
		-- "Healer in CC" warning
		healerCC = true,
		healerWhere = "pvp", -- arena | pvp (arena + battlegrounds) | always
		healerText = "Healer in CC!",
		healerTextStyle = { size = 40, outline = "THICKOUTLINE", color = { 1.00, 0.20, 0.20 } },
		healerIcons = true, healerIconSize = 44,
		healerGlow = "pulse", healerGlowColor = { 1.00, 0.20, 0.20 }, healerGlowThickness = 2,
		healerSound = false,
		healerPoint = { "CENTER", 0, 230 },
		-- Precognition (and any other buffs listed) on you
		precog = true,
		precogSpells = { "377362 Precognition" },
		precogSize = 44,
		precogGlow = "pulse", precogGlowColor = { 0.75, 0.80, 0.16 }, precogGlowThickness = 2,
		precogWhere = "pvp",
		precogPoint = { "CENTER", 0, -110 },
		-- enemy interrupts
		kicks = true,
		kickSize = 36, kickMax = 3,
		kickNames = true, kickNameStyle = text(10),
		kickGrowth = "RIGHT",
		kickGlow = "none", kickGlowColor = { 1.00, 0.55, 0.12 }, kickGlowThickness = 2,
		kickPoint = { "CENTER", 0, -170 },
		-- Big Debuffs: crowd control, defensives and offensive cooldowns, big, right of enemy nameplates
		bigAuras = true,
		bigWhere = "always", -- arena | pvp | always
		bigCC = true, bigCCMax = 2,
		bigDef = true, bigDefMax = 1,
		bigOff = true, bigOffMax = 1,
		bigSize = 36, bigX = 4, bigY = 0,
		bigCCSide = "RIGHT", bigBuffSide = "LEFT", -- which side of the nameplate each row sits on
		bigHideSmall = true, -- don't repeat CC / defensives in the small row above the plate
		bigGlow = "pulse", bigGlowColor = { 1.00, 0.25, 0.25 }, bigGlowThickness = 2,
	},
	nameplates = {
		enabled = true,
		width = 130, height = 12, castHeight = 10,
		showLevel = true, showLevelNPCOnly = false, showHealthText = false,
		healthTextMode = "percent", healthPrecision = "short",
		nameInBar = false,
		minionScale = 1, -- width of pet / guardian / totem plates relative to normal
		shrinkMinions = false, -- let the game scale those plates down ("simplified" nameplates)
		auraSize = 22, maxAuras = 6,
		auraMode = "all", -- all | important | whitelist
		auraOnlyMine = true,
		auraWhitelist = {},
		auraBlacklist = {},
		showCC = true, showDefensives = true,
		highlight = { thickness = 1, outset = 0, color = { 1, 1, 1 }, arrows = false, arrowSize = 16 },
		unitTypes = { pets = true, guardians = false, totems = true, minor = false }, -- applied to Blizzard's settings
		important = {
			enabled = true,
			color = { 1.00, 0.40, 0.80 },
			clickPad = 14,
			widthScale = 1.45, heightScale = 1.65, border = true, -- size vs a normal enemy plate
			-- where the game hides names and NPC IDs (rated PvP): highlight enemy totems while
			-- Guardians are off, and show a big glowing icon for units carrying a listed self-aura
			secretTotems = true,
			auraMarker = true, auraSize = 34, auraIDs = { "8178" },
			units = {
				"Grounding Totem", "Tremor Totem", "Spirit Link Totem", "Capacitor Totem",
				"Healing Tide Totem", "Earthgrab Totem", "Static Field Totem", "Counterstrike Totem",
				"Skyfury Totem", "Poison Cleansing Totem", "Windfury Totem", "Earthen Wall Totem",
				"Ancestral Protection Totem", "Psyfiend", "War Banner",
				"5925", "5913", "53006", "61245", "59764", "60561", "179867", "105451", "101398",
			},
		},
		-- Priority bar colors for enemy nameplates: M+ boss/lieutenant, casters (mana-using mobs) and custom NPC list
		mplusPriority = {
			boss = false,
			bossColor = { 0.92, 0.25, 0.72 }, -- magenta/pink for bosses
			lieutenant = false,
			lieutenantColor = { 0.62, 0.36, 0.96 }, -- purple for M+ minibosses / lieutenants
		},
		casterColor = {
			enabled = false,
			color = { 0.35, 0.78, 1.00 }, -- light blue
			players = false, -- NPCs only by default so PvP enemy players keep class colors
		},
		customColors = {
			enabled = false,
			color = { 1.00, 0.55, 0.15 }, -- orange
			units = {}, -- NPC IDs or names
		},
		clickPadX = 10, clickPadY = 6,
		friendlyWidth = 60, friendlyHeight = 3,
		friendlyClickThrough = true,
		friendlyTargetFull = true, -- your friendly target gets the full-size plate and target border
		-- how plates push each other apart. enemies / friendly are seeded from the game's setting.
		-- boxHeight 0 = auto (bar + castbar + 24). spacing / speed / topInset 0 = game default.
		stacking = { enemies = false, friendly = false, boxHeight = 0, spacing = 0, speed = 0, topInset = 0 }, -- plates don't push each other apart
		healerIcon = true,
		enemyHealerIcon = true,
		healerSize = 20,
		inspectHealers = true, -- inspect nearby players outside groups to find healers
		friendlyNameInBar = false,
		eliteIcon = true, eliteSize = 14,
		carrierIcon = true, carrierSize = 40, -- flag / orb carrier icon (battlegrounds)
		carrierAnchor = "ABOVE", carrierX = 0, carrierY = 0, -- ABOVE (just over the name) | LEFT (left of the bar) | TOP (above the icon slot)
		specIcons = false, specIconsFriendly = false, specIconSize = 20,
		specAnchor = "LEFT", -- LEFT / RIGHT of the cross, CENTER (cross to its right) or ABOVE (centered, cross on top)
		nameMaxChars = 0, nameEllipsis = true, -- 0 = full names
		nameFormat = "full", -- full | first | last
		marker = true, markerSize = 28, -- raid target marker above the plate
		questIcon = true, questIconSize = 20, -- a quest mark on enemy plates your quests want
		questIconAnchor = "LEFT", questIconX = 6, questIconY = 0, -- LEFT | RIGHT | TOP | BOTTOM of the health bar, then moved
		oocIcon = false, oocIconSize = 20, -- out-of-combat (Sap) icon on enemy plates (off by default)
		arenaNumbers = false, arenaNumberSize = 18, -- 1 / 2 / 3 badge above enemy plates in Arena (off by default)
		oocIconAnchor = "RIGHT", oocIconX = 4, oocIconY = 0, -- LEFT | RIGHT | TOP | BOTTOM of the health bar, then moved
		oocIconPlayersOnly = false, -- true: only show on enemy players
		-- friendly plates have their own of each of these
		friendlyNameMaxChars = 0, friendlyNameFormat = "full",
		friendlyMarker = true, friendlyMarkerSize = 28,
		friendlyHealerSize = 20,
		friendlyShowLevel = false, friendlyHealthText = false,
		friendlyHealthTextMode = "percent", friendlyHealthPrecision = "short",
		-- threat % just above your target's health bar: LEFT | CENTER | RIGHT
		threatText = false, threatSide = "RIGHT", threatStyle = text(14),
		threatYellow = 30, threatOrange = 70, -- % where the color steps up
		specX = 0, specY = 0,
		softIconScale = 1.5, softIconY = 4, -- Blizzard's soft-target (quest / interact) icon
		friendlyLower = 0, -- push friendly plates down to make room above them
		nameStyle = text(11),
		healthStyle = text(9),
		castStyle = text(9),
		friendlyNameStyle = text(10, true),
		friendlyHealthStyle = text(9),
	},
	classPower = {
		enabled = true,
		attached = false, -- true: sits above the player frame and matches its width
		width = 180, height = 12,
		separators = true,
		separatorSize = 1, -- 1 thin, 2 thick, 3 extra thick (physical pixels)
		showText = true,
		useCustomColor = false,
		color = { 0.64, 0.36, 0.98 },
		catResource = "combo", -- Druids in Cat Form: combo | energy
		dkShowRunicPower = true, -- Death Knights: show Runic Power bar under Runes
		dkRunicPowerHeight = 12,
		textStyle = text(12),
		point = { "BOTTOM", 0, 270 },
	},
	arena = {
		enabled = true,
		width = 170, height = 32,
		spacing = 22,
		growth = "DOWN",
		power = "healer", -- all | healer | none
		powerHeight = 5,
		healthText = "percent", healthPrecision = "short",
		nameFormat = "full", showLevel = false,
		nameStyle = text(12),
		healthStyle = text(12),
		castbar = { enabled = true, height = 12, width = 140, position = "BELOW", reserveSpace = true,
			gap = 4, offsetX = 0, offsetY = 0, spacing = 6, point = { "CENTER", 0, 140 }, textStyle = text(10) },
		specIcon = true,
		arenaNumbers = false, arenaNumberSize = 16, -- 1 / 2 / 3 index badge on arena frames (off by default)
		healerIcon = true,
		trinket = true, trinketSize = 34,
		dr = true, drSize = 26, drSide = "RIGHT", drOnlyMine = false,
		drCategories = { Stun = true, Incapacitate = true, Disorient = true, Silence = true, Root = true, Disarm = true, Taunt = false, AoEKnockback = false },
		deadText = true, deadSize = 0.6, -- big DEAD / FEIGN across the frame (size = share of frame height)
		targetBorder = 3, targetColor = { 1, 1, 1, 1 }, -- border around the frame you have targeted (pixels)
		targetDots = true, dotSize = 7,
		dotColor = { 0.20, 1.00, 0.20 }, dotClassColor = false, -- bright green squares by default
		healerSize = 14, healerAnchor = "BOTTOMRIGHT", -- TOPLEFT | TOPRIGHT | BOTTOMLEFT | BOTTOMRIGHT
		oocIcon = false, oocIconSize = 20, oocIconAnchor = "TOPRIGHT", oocIconX = 0, oocIconY = 0, -- Sap icon when out of combat
		rightClick = "focus", -- focus | target | menu | none
		point = { "RIGHT", -260, 120 },
	},
	bgEnemies = {
		enabled = true,
		width = 150, height = 20, spacing = 3,
		columns = 1, maxRows = 15,
		power = "healers", -- none | healers | all: mana strip along the bottom of the row
		powerHeight = 3,
		powerManaFallback = false, -- role hidden: treat mana users as healers
		specIcon = true,
		showHealthText = true, shortNames = true,
		oorAlpha = 0.4,
		iconMode = "role", -- role | spec (the icon left of each row)
		specText = true, specStyle = text(9),
		carrier = true, carrierSide = "LEFT",
		stacks = true, stackSize = 20, -- flag / orb debuff with its stack count
		oocIcon = false, oocIconSize = 20, oocIconAnchor = "RIGHT", oocIconX = 0, oocIconY = 0, -- Sap icon when out of combat (LEFT | CENTER | RIGHT)
		header = true,
		rightClick = "focus", -- focus | target | none
		targetHighlight = true, targetThickness = 2, targetColor = { 1, 1, 1 }, targetAlpha = 1, targetGlow = "none",
		nameStyle = text(11),
		healthStyle = text(10),
		headerStyle = text(13),
		point = { "LEFT", 30, 60 },
	},
	bgAllies = {
		enabled = true,
		width = 150, height = 20, spacing = 3,
		columns = 1, maxRows = 15,
		power = "healers", -- none | healers | all: mana strip along the bottom of the row
		powerHeight = 3,
		powerManaFallback = false, -- role hidden: treat mana users as healers
		specIcon = true,
		showHealthText = true, shortNames = true,
		oorAlpha = 0.4,
		iconMode = "role", -- role | spec (the icon left of each row)
		specText = true, specStyle = text(9),
		carrier = true, carrierSide = "LEFT",
		stacks = true, stackSize = 20,
		buffs = false, buffsMine = false, -- buffs beside each ally; only the ones you cast
		buffMax = 4, buffSize = 18, buffSide = "RIGHT",
		dispelColor = false, dispelBorder = false, -- highlight the row in the dispel color when a dispellable debuff is on them
		dispelAlpha = 0.55, dispelBorderThickness = 2, dispelGlow = "none",
		atonement = true, atonementSize = 0, -- your Atonement on the row (Priests only); 0 = fits the row
		atonementAnchor = "CENTER", atonementX = 0, atonementY = 0, -- LEFT | CENTER | RIGHT inside the row
		oocIcon = false, oocIconSize = 20, oocIconAnchor = "RIGHT", oocIconX = 0, oocIconY = 0, -- Sap icon when out of combat (LEFT | CENTER | RIGHT)
		header = true,
		targetHighlight = true, targetThickness = 2, targetColor = { 1, 1, 1 }, targetAlpha = 1, targetGlow = "none",
		rightClick = "focus",
		nameStyle = text(11),
		healthStyle = text(10),
		headerStyle = text(13),
		point = { "LEFT", 30, 340 },
	},
	combat = {
		enabled = true,
		icon = true,
		size = 22,
		attached = true, -- on the player frame
		attachPoint = "TOPRIGHT", attachX = 0, attachY = 0,
		point = { "BOTTOM", -150, 275 },
		text = true,
		textStyle = text(22),
		textDuration = 1.2,
		enterColor = { 1.00, 0.25, 0.25 },
		leaveColor = { 0.35, 1.00, 0.45 },
		textPoint = { "CENTER", 0, 160 },
	},
	-- flat look for Blizzard's swing timers, on clients that have them
	swingTimers = {
		enabled = true,
		mainColor = { 0.75, 0.80, 0.16 },
		offColor = { 0.55, 0.36, 0.70 },
		rangedColor = { 0.30, 0.65, 0.90 },
		showLabel = true, showTime = true,
		hideIdle = false, -- hidden unless you're auto attacking or a swing is under way
		textStyle = text(11),
	},
	actionBars = {
		enabled = true,
		hideArt = true,
		macroText = false,
		hotkeys = true,
		hotkeysHover = false, -- keybinds off: they still show on the bar under the mouse
		font = "", -- "" = global font, or a chosen font name just for action bars
		borderSize = 1, -- button border thickness in pixels (0 = off)
		hotkeyStyle = text(11), hotkeyX = -2, hotkeyY = -2,
		countStyle = text(12), countX = -2, countY = 2,
		macroStyle = text(10), macroY = 2,
		mouseover = {}, -- legacy bar name -> true: hidden until the mouse is over it
		bars = {}, -- bar name -> { mode = "show"|"mouseover"|"hide", fadeWhen, fadeCombat, fadeOutOfCombat, fadeArena, fadeBG, fadeDungeon, fadeRaid, fadeAlpha, scale }
		fadeWhen = "always", -- always | conditions (fallback for legacy mouseover bars)
		fadeCombat = false,
		fadeOutOfCombat = false,
		fadeArena = false,
		fadeBG = false,
		fadeDungeon = false,
		fadeRaid = false,
		fadeAlpha = 0,
		cooldownNumbers = true, -- countdown numbers on the buttons (overrides the game's own setting)
		cooldownScale = 1,      -- size of those numbers relative to the button
	},
	chat = {
		enabled = true,
		-- window
		bgColor = { 0.04, 0.04, 0.05 }, bgAlpha = 0.45, border = true,
		tabColor = { 0.10, 0.09, 0.08 }, tabAlpha = 0.7, tabInactiveAlpha = 0.55,
		tabStyle = text(12),
		mouseover = false, fadeAlpha = 0, showOnMessage = false, showOnMessageTime = 5,
		buttons = "show", -- side buttons: show | hide
		socialByTabs = true, -- social button level with the chat tabs, on top of the side buttons
		copyButton = true, dragCopy = false,
		-- text
		fontSize = 0, -- 0: each window keeps its size from Blizzard's chat settings
		tabFontSizes = {}, -- chat window ID -> font size override (0 / nil = use fontSize)
		outline = "NONE", spacing = 1, indent = true,
		timestamps = "hm", -- none | hm | hms
		clock24 = true,
		timestampMode = "inline", -- inline | column
		timestampColor = { 0.55, 0.55, 0.55 },
		columnGap = 8,
		-- history
		history = "session", -- session (this and the previous login) | reload (reloads only) | off
		historyLines = 300, maxLines = 500, restoreDivider = true,
		restoreWhispers = true, -- a whisper tab gets its earlier conversation back when it reopens
		-- formatting
		classColors = true, showLevel = false, levelHideMax = true,
		channelStyle = "short", -- full | short | name
		removeBrackets = false, hideRealms = false, shortWhispers = false,
		whisperDisplay = "both", -- both (own tab and main tab) | main | tab
		flashTabs = true, flashPlayerOnly = true,
		tabCycle = true, -- Tab in the chat box goes to the next chat type
		colors = {}, -- chat type -> { r, g, b }, only the ones changed here
	},
	-- Error Catcher (Report.lua)
	errors = {
		chat = "stinkie", -- none | stinkie (only Stinkie UI's errors) | all
		popup = false,    -- open the window when an error is caught
		sound = false,
		soundName = "whisper", -- which one (ns.Errors.SOUNDS)
		volume = 100,     -- percent of the game's volume while it plays
		blizzard = false, -- also hand the error to the game's own error window
		fontSize = 12,
		keep = 50,        -- errors kept, over all sessions
	},
	misc = {
		gcd = {
			enabled = false,
			size = 34, count = 6, spacing = 4,
			direction = "RIGHT", -- the way older icons move: RIGHT | LEFT | UP | DOWN
			duration = 10, -- seconds an icon stays
			where = "always", -- always | combat | pvp
			showInterrupted = true,
			ignore = { 6603, 75 }, -- Auto Attack, Auto Shot
			point = { "BOTTOM", 0, 330 },
		},
		-- your casts per minute
		apm = {
			enabled = false,
			count = "casts", -- casts | keys
			window = 30, -- seconds counted for the number, scaled to a minute
			where = "always", -- always | combat | pvp
			label = true, -- "APM 42" or just "42"
			showFight = true, -- the current (or last) fight's average next to it
			textStyle = text(18),
			point = { "BOTTOM", 0, 290 },
		},
		decor = {
			enabled = false,
			maxGold = 0, -- 0: no limit
			announce = true,
		},
		-- Shift + right click on a vendor item: a box to buy any number of it
		quickBuy = {
			enabled = true,
			skipConfirm = false, -- ordinary purchases skip the game's "are you sure" popup too
			bankRefund = false,  -- putting a refundable item in the warband bank: answer the "can't be refunded" popup
			announce = true,
		},
		-- a small nameplate in the world on the quest you're actively tracking
		questArrow = {
			enabled = false,
			trackPins = true, -- also replace Blizzard's diamond for map pins, waypoints and vignettes
			worldMapCoords = true, -- show player and cursor coordinates on the World Map
			size = 24, color = { 0.75, 0.80, 0.16 },
			height = 60, -- raised off the spot, so it clears the target's own nameplate
			edgeMargin = 60, -- how far the off-screen arrow stays from the edge of the screen
			hideYards = 30, -- up close to an unfinished objective it swings around, so it hides
			showName = true,
			textStyle = text(13),
		},
		-- errands done for you; each one is off until it's asked for
		auto = {
			questAccept = false, questTurnIn = false,
			repair = false, repairGuild = false,
			sellJunk = false,
			fastLoot = false, -- grab every loot slot as soon as the loot window is ready
			autoFillDelete = false, -- pre-fill DELETE on destroy-item popups (never clicks confirm)
			hideBagSort = false, -- hide and disable the "Clean Up Bags" button on your backpack
			cameraZoom = 0, -- 0 = game default, 1.0..2.6 = max camera distance factor
			skipCinematics = false, -- auto-skip cutscenes and movies (hold Shift to watch)
			blockDuels = false, -- auto-decline duel requests
			autoAcceptInvites = false, -- auto-accept group invites from friends and guildmates
			releasePvP = false,
			blitzAssist = false, -- give everyone raid assist when you're the leader in Battleground Blitz
			autoKeystone = false, -- slot your Mythic+ keystone automatically at the Font of Power
			keysResponder = false, -- reply to !keys in party and guild chat with your keystone link
			hideErrors = false, -- red messages like "Not enough mana"
			announce = true,
		},
		-- copy talent loadouts between characters of the same class
		talentSync = {
			overwrite = true, -- update an existing loadout if it already has the same name
		},
		-- Mythic+ dungeon teleport popup when joining a dungeon group (off until enabled)
		mplusTeleport = {
			enabled = false,
			point = { "CENTER", 0, 140 },
		},
		-- Flat Mythic+ key timer & enemy forces HUD (off until enabled)
		mplusTimer = {
			enabled = false,
			width = 236,
			scale = 1.0,
			barHeight = 12,
			headerSize = 13,
			timerSize = 16,
			textSize = 11,
			outline = "OUTLINE",
			showSplits = true,
			showDeaths = true,
			showBosses = true,
			point = { "RIGHT", -24, 140 },
		},
		-- Pull Timer, Ready Check, Target Markers & World Markers bar (off until enabled)
		utilityBar = {
			enabled = false,
			where = "pve", -- never | pve (Dungeons & Raids) | mplusRaid (Mythic+ & Raids) | group (Any party or raid) | always
			orientation = "HORIZONTAL", -- HORIZONTAL | VERTICAL
			mouseover = false,
			fadeAlpha = 0.2,
			pullSeconds = 10,
			buttonSize = 22,
			showTargets = true,
			showWorldMarkers = true,
			point = { "TOP", 0, -48 },
		},
		-- Standalone Battle Res icon/button (off until enabled)
		battleRes = {
			enabled = false,
			size = 44,
			where = "pve", -- pve (Dungeons & Raids) | mplusRaid (Mythic+ & Raids) | always
			onlyInCombat = false,
			onlyWhenDead = false,
			clickable = true,
			showTooltip = true,
			showRefillSwipe = true,
			timerSize = 0, -- 0 = auto (scaled to icon size)
			countStyle = { size = 16, outline = "THICKOUTLINE", color = { 1, 1, 1 } },
			point = { "CENTER", 0, -180 },
		},
		-- Out-of-combat reminders (all off until enabled)
		reminders = {
			missingPet = false,
			missingPetText = "PET MISSING!",
			missingPetSacText = "SAC A PET!",
			missingPetSize = 40,
			missingPetTextStyle = { size = 18, outline = "THICKOUTLINE", color = { 1.00, 0.25, 0.25 } },
			missingPetPoint = { "CENTER", 0, 120 },
			missingBuffs = false, -- M+ and Raid only (never arena or PvP)
			missingBuffsSize = 36,
			missingBuffsPoint = { "CENTER", 0, 180 },
			soulstoneRaid = false, -- Raid only, Warlocks only
			soulstoneText = "SOULSTONE A HEALER!",
			soulstoneSize = 36,
			soulstoneTextStyle = { size = 16, outline = "THICKOUTLINE", color = { 0.72, 0.45, 1.00 } },
			soulstonePoint = { "CENTER", 0, 70 },
			consumables = false, -- Pre-pull personal consumables & lust check (M+ and Raid only, OOC)
			checkFood = true,
			checkFlask = true,
			checkWeaponOil = true,
			checkHealthstone = true,
			checkLust = false,
			consumablesSize = 36,
			consumablesPoint = { "CENTER", 0, 130 },
			loadoutReminder = false, -- Pre-match / pre-key / pre-pull spec & talent loadout check (Rated PvP, Dungeons & Raids, OOC)
			loadoutPvP = true,
			loadoutDungeon = true,
			loadoutRaid = true,
			loadoutSize = 36,
			loadoutTextStyle = { size = 16, outline = "THICKOUTLINE", color = { 1.00, 0.78, 0.22 } },
			loadoutPoint = { "CENTER", 0, 220 },
			pvpTrinket = false, -- Pre-match reminder when no PvP Medallion / CC-breaker trinket is equipped
			pvpTrinketSize = 36,
			pvpTrinketTextStyle = { size = 16, outline = "THICKOUTLINE", color = { 1.00, 0.35, 0.25 } },
			pvpTrinketPoint = { "CENTER", 0, 270 },
			missingPetGlow = false,
			loadoutGlow = false,
			pvpTrinketGlow = false,
			missingBuffsGlow = false,
			soulstoneGlow = false,
			consumablesGlow = false,
		},
	},
	cursor = {
		-- size: cursorSizePreferred (-1 default, 0..4 = 32/48/64/96/128); read from the game on first load
		ring = false,
		ringSize = 48,
		ringThickness = "thin", -- thin | thick
		ringColor = { 0.61, 0.36, 1.00 },
		ringAlpha = 0.8,
		ringCombatOnly = true, -- only in combat (it follows the mouse every frame while shown)
	},
	bgWidgets = {
		enabled = true,
		moveScore = true, scorePoint = { "TOP", 0, -15 }, scoreScale = 1,
		moveCapture = true, capturePoint = { "TOP", 0, -70 }, captureScale = 1,
		moveGhost = true, ghostPoint = { "TOP", 0, -130 }, ghostScale = 1, -- "Return to Graveyard" button
		-- arenas and Solo Shuffle: Blizzard's top-center info (round 3 of 6, match timer)
		moveArena = true, arenaPoint = { "TOP", 0, -15 }, arenaScale = 1.15, arenaText = true, arenaTextSize = 16,
		texture = "flat", -- blizzard | flat | any LibSharedMedia statusbar
		hideRaidFrames = true, -- Blizzard raid frames off in Blitz / battlegrounds up to 15 players
		leftColor = { 0.25, 0.55, 1.00 },  -- Alliance side of the score bar
		rightColor = { 0.95, 0.25, 0.25 }, -- Horde side
	},
	damageMeter = {
		enabled = true,
		texture = "flat", -- flat | any LibSharedMedia statusbar
		barBackgroundAlpha = 0.35,
		barBorder = true,
		windowBorder = true,
		hideScrollBar = false,
		headerColor = { 0.06, 0.06, 0.07, 0.95 },
		backgroundColor = { 0.06, 0.06, 0.07 },
		nameStyle = text(12),
		valueStyle = text(12),
		titleStyle = text(12),
	},
	combatLog = {
		enabled = false,
		arena = true, shuffle = true, blitz = true, battleground = false,
		mplus = false, dungeon = false, raid = false,
		raidLFR = false, raidNormal = true, raidHeroic = true, raidMythic = true,
		delves = false,
		advanced = true,
		singleFile = false, -- once started, keep logging until logout (one file for the session)
		quiet = false,
		startedByUs = false,
	},
	-- Raid frames: what Blizzard's show, on our own buttons. Off until switched on.
	raid = {
		enabled = false,
		width = 80, height = 44, spacing = 2, groupSpacing = 6,
		layout = "COLUMNS",   -- COLUMNS (each group top to bottom, groups side by side) | ROWS
		keepGroups = true,    -- each raid group on its own; off = one list, sorted
		sort = "GROUP",       -- GROUP | ROLE (tanks, healers, damage) | NAME; ROLE and NAME also order inside groups
		perColumn = 5,        -- the one list: how many before a new column / row
		maxColumns = 8,       -- the one list: columns / rows at most
		groups = 8,           -- raid groups shown
		compact = true,       -- close the gaps empty groups leave (when out of combat)
		showParty = false,    -- also in a 5-player party (raid-style party frames)
		pets = false, petHeight = 20,
		mainTanks = false,    -- a block for main tanks and main assists
		classColor = true,
		power = "healer", powerHeight = 4, -- all | healer | none
		showName = true, nameFormat = "full", namePosition = "TOPLEFT", -- TOPLEFT | TOP
		nameMaxChars = 0,     -- 0 = whole names
		healthText = "none", healthPrecision = "short", healthPosition = "CENTER", -- CENTER | BOTTOM | TOPRIGHT ("Dead" and "Offline" always show)
		nameStyle = text(11), healthStyle = text(11),
		roleIcon = "all", roleSize = 11, -- all | tankHealer | none
		marker = true, markerSize = 14, leaderIcon = false,
		rangeFade = true, rangeAlpha = 0.45,
		shields = true, healPrediction = true,
		aggro = true, targetHighlight = true, targetThickness = 1, targetColor = { 1, 1, 1 }, targetAlpha = 1, targetGlow = "none",
		readyCheck = true, centerIcons = true, statusIconSize = 18, -- summon / resurrect / phased / other group
		debuffs = "all", debuffSize = 16, debuffMax = 3, -- all | dispellable | none
		dispelSize = 0, -- the ones you can dispel; 0 = the debuff size
		debuffX = 0, debuffY = 0, -- the row of debuffs, moved from the health bar's bottom left corner
		buffs = true, buffFilter = "all", buffSize = 14, buffMax = 3, -- all | mine
		defensiveIcon = true, defensiveSize = 20,
		dispelHighlight = true,
		dispelColor = false, -- tint the health bar in the dispel color when a dispellable debuff is on them
		dispelAlpha = 0.55, dispelBorderThickness = 2, dispelGlow = "none",
		privateAuras = true, privateSize = 18, privateMax = 2, -- boss debuffs the game draws itself
		auraTooltips = false, -- on: icons show tooltips but take clicks meant for the player
		vehicles = true,
		hideBlizzard = true, hideInArena = true, hideInBattlegrounds = false,
		previewSize = 20,
		point = { "TOPLEFT", 20, -220 },
	},
	-- party members' targets: a small frame beside each party frame. Blank in arenas and
	-- battlegrounds (Blizzard refuses compound unit tokens there), so hidden there by default.
	bossFrames = {
		enabled = true,
		width = 170, height = 28, spacing = 18,
		growth = "DOWN",
		showPower = true, powerHeight = 4,
		shields = true,
		healthText = "percent", healthPrecision = "short",
		showName = true, nameFormat = "full", showLevel = false,
		nameStyle = text(12),
		healthStyle = text(12),
		castbar = { enabled = true, height = 12, textStyle = text(10) },
		highlight = true, -- outline on your current target
		raidIcon = true, raidIconSize = 16,
		rightClick = "focus", -- focus | menu | none
		debuffs = true, debuffsOnlyMine = true, buffs = false,
		auraSize = 18, maxAuras = 6, auraSide = "LEFT", -- LEFT | RIGHT | ABOVE
		point = { "RIGHT", -240, 120 },
	},
	partyTargets = {
		enabled = false,
		width = 90, height = 18, showPower = false, powerHeight = 3,
		showName = true, nameAbove = false, healthText = "percent", healthPrecision = "short", shields = false,
		nameFormat = "full", showLevel = false,
		nameStyle = text(10, true), healthStyle = text(10),
		hideInPvP = true,
		hideInRaid = true, -- hidden while you're in a raid group
		attachAbove = false, attachGap = 3, -- each row on top of its own party frame
		point = { "LEFT", 560, 120 },
	},
	-- Flag Cap Indicator (Warsong Gulch, Twin Peaks): who carries each flag, yards to their cap
	-- spot, ON CAP / NOT ON CAP / DROPPED. Sits under the battleground score by default.
	flagCap = {
		enabled = true,
		attach = true, attachX = 0, attachY = -4, -- under the score display
		point = { "TOP", 0, -80 },               -- when not attached
		scale = 1,
		width = 240, height = 22, spacing = 2,
		layout = "STACK", -- STACK (one under the other) | SIDE (side by side)
		swapSides = false, -- side by side: each flag under the carrying team's score (Alliance left; true = Horde left)
		names = true, classColors = true, realms = false,
		distance = true, onlyYardsWhenNotOnCap = false, eta = true,
		radius = 8, -- yards from the cap spot that count as on cap
		textStyle = text(13),
		statusStyle = { size = 13, outline = "THICKOUTLINE", color = { 1, 1, 1 }, classColor = false },
		bgAlpha = 0.75,
		onCapColor = { 0.95, 0.20, 0.15 },
		notOnCapColor = { 0.25, 0.25, 0.28 },
		droppedColor = { 0.95, 0.75, 0.15 },
		returnedColor = { 0.20, 0.72, 0.95 },
		cappedColor = { 1.00, 0.80, 0.18 },
		flashOnCap = true,
	},
	-- BG Timers: base captures, predicted winner, resurrection wave
	bgTimers = {
		enabled = true,
		nodes = true, win = true, respawn = true,
		width = 200, height = 18, spacing = 3,
		growth = "DOWN",
		textStyle = text(12),
		allianceColor = { 0.25, 0.55, 1.00 }, hordeColor = { 0.95, 0.25, 0.25 }, neutralColor = { 0.75, 0.70, 0.55 },
		bgAlpha = 0.7,
		-- seconds an assaulted base takes to turn, per map name. Maps not listed get no base timers.
		durations = { "Arathi Basin = 60", "Battle for Gilneas = 60", "Deepwind Gorge = 60" },
		point = { "TOP", 330, -20 },
	},
	-- Blitz Map: the zone map in a window, with your team and the flags or orbs on it
	blitzMap = {
		enabled = false,
		width = 340, dotSize = 12, iconSize = 22, nodeSize = 22,
		names = true, nameStyle = text(10),
		nodes = true, -- bases and objectives
		views = {}, -- map id -> { zoom, u, v }: how you left each map
		point = { "LEFT", 30, 120 },
	},
	-- History (PvP, Mythic+ and Raid): every match, M+ run and raid pull is saved at the end.
	-- The browser, stats and charts (/mh) live in StinkieUI_History, which only loads when opened.
	matchHistory = {
		enabled = true,
		arena = true, shuffle = true, blitz = true, rbg = true,
		skirmish = false, battleground = false, brawl = false, unrated = false, -- unrated PvP isn't saved by default
		mplus = true, mplusAbandoned = true, -- Mythic+ keystone runs (and passed abandon votes)
		raid = true, raidWipes = true, -- Raid boss kills and wipes
		delves = true, -- Delve completions and ? / ?? Nemesis final boss attempts
		talents = true, -- save your talent loadout string with each match / run
		announce = true, -- one chat line after each match / run with clickable [View] link
		loadMonths = 12, -- the window loads this many months back (0 = everything); "Load all" for more
	},
	-- Character Sheet: additions to Blizzard's character and inspect frames
	character = {
		enabled = true,
		inspect = true, -- same look when inspecting others
		background = "dark", -- dark | custom | warband:<id>
		customTexture = "", ownedOnly = false,
		dim = 0.65, -- darkening over the background in the character area
		durability = true, durabilityWidth = 2, durabilityText = false, -- thin line beside each item: green (repaired) -> yellow -> red, optional %
		collapsed = false, collapseButton = true, -- arrow under the trinkets hides / shows the stats side
		centerHeader = true, -- name and level centered over the character
		wideBackground = true, outerDim = 0.65, -- background across the whole window, darker outside the character
		line1 = "name", -- name | track ("Mythic 6/6") | none
		track = true, ilvl = true, pvp = true, gems = true, gemSize = 14,
		enchants = true, enchantNames = true, missing = true,
		-- compact (less busy): set prefix dropped from names ("Gladiator's Amulet" -> "Amulet"),
		-- names capped at nameChars, short track ("C1/6"), "P344" for PvP item level, enchants as a
		-- check / red cross icon instead of their own line, weapon text under the weapons
		compact = true, nameChars = 16, enchantIcons = true, hideShirt = true,
		statHighlight = true, highlightColor = { 0.75, 0.80, 0.16 },
		hideZeroStats = false, -- false: every secondary / tertiary stat shows, even at 0
		moveSpeed = true,      -- movement speed row in the stat list
		ilvlDecimals = true,
		textWidth = 140, -- with the roomier layout the model area is ~320 px wide
		flat = true, frameColor = { 0.05, 0.05, 0.06 }, frameAlpha = 1, tabAlpha = 0.9,
		roomy = true, extraWidth = 90, extraHeight = 70, weaponGap = 40, -- more room around the character
		scale = 1.2, inspectScale = 1.2, resizer = true,
		titleStyle = { size = 15, outline = "OUTLINE", color = { 1, 1, 1 }, classColor = false },
		nameStyle = text(11),
		infoStyle = text(10),
	},
	-- Objectives (quest / objective tracker)
	objectives = {
		enabled = true,
		lineSize = 12, headerSize = 14, outline = "OUTLINE",
		scale = 1,
		background = true, bgColor = { 0.04, 0.04, 0.05 }, bgAlpha = 0.5, border = false, padding = 4,
		hideBlizzardBg = true,
		flat = true, -- flat headers, progress bars and quest item buttons (no gradients)
		hideArena = true, hideBG = true, hideRaid = true, hideMPlus = false, hideDungeon = false,
		zoneGroups = false, -- our own quest list, grouped by zone, in place of Blizzard's quest sections
		focusSize = 14, -- the focus box in front of each quest in that list
		clickOpensLog = true, -- left click on a quest opens it on the map (out of combat)
		readyBox = true, preyBox = true, -- yellow box on a quest a click completes, red on the prey hunt
		collapsedZones = {}, -- zone name -> true
		questsCollapsed = false, -- in dungeons: the whole list folded under its Quests header
		-- the yellow quest progress messages ("Boars slain: 3/10") in our own movable frame
		questText = { enabled = false, duration = 3, point = { "TOP", 0, -170 },
			bgAnnounce = true, -- battleground announcements come to this box too
			textStyle = { size = 20, outline = "OUTLINE", color = { 1, 0.82, 0 }, classColor = false } },
	},
	-- Boss Warnings: the look of the game's own warning text (sizes: 0 = the game's size)
	bossWarnings = { font = true, outline = "OUTLINE", critical = 0, medium = 0, minor = 0,
		noCut = true, wrapWidth = 700 }, -- long warnings: never shrunk or cut; wrapWidth 0 = always one line
	-- Damage Numbers: floating combat text over targets (0 = the game's default for each)
	damageText = { scroll = { enabled = true, size = 22, critSize = 32, critPop = false, outline = "OUTLINE", spacing = 10,
			split = "same" }, -- same | healsUp | healsDown: heals and damage scrolling opposite ways
		healing = true, enabled = true, size = 0, height = 0, screenY = 0, critScreenY = 0, critSize = 0, spread = 0, gravity = 0, directional = 0 },
	-- Window Skins: the Character Sheet's flat look on other Blizzard windows (safe set only)
	skins = {
		enabled = true,
		alpha = 0.9, -- window background opacity (color = the Character Sheet's)
		friends = true, groupFinder = true, adventure = true, collections = true, achievements = true,
		guild = true, professions = true, craftingOrders = true, housing = true, gameMenu = true, settings = true,
		addonList = true, helpFrame = true, raidManager = true, hideRaidManager = false,
		bagInfo = true, bagWarbandGold = true, bagGoldSize = 13, bagCurrencySize = 12,
		bags = true, bank = true, merchant = true, mail = true, transmog = true,
		auctionHouse = true, itemUpgrade = true, gossip = true, trade = true,
		groupLoot = true, calendar = true, macros = true, popups = true,
		flightMap = true, dressingRoom = true,
		worldMap = true, talents = true,
		achievementToasts = true, achievementReward = true, otherToasts = true, toastScale = 1.25, minorToastScale = 1.00,
		toastMove = false, toastPoint = { "BOTTOM", 0, 145 }, toastGrowth = "UP",
		achievementScreenshot = false, achievementScreenshotFoSOnly = false,
	},
	-- Tooltip: flat look, size, position, combat hiding, health bar, target line, guild ranks
	tooltip = {
		enabled = true,
		skin = true, -- flat Stinkie look (1px border, no thick NineSlice border, flat health bar)
		bgAlpha = 0.96, -- tooltip background opacity when Flat look is on
		scale = 1,
		anchor = "mouse", -- mouse | fixed | blizzard
		offsetX = 128, offsetY = 25, -- from the mouse
		point = { "BOTTOMRIGHT", -40, 120 }, fixedPoint = "BOTTOMRIGHT", -- the fixed spot (drag it when unlocked)
		combat = "show", -- show | units (hide unit tooltips in combat) | all
		combatShift = true, -- hold Shift to see them anyway
		healthBar = true,
		target = true, -- "Target: <name>" (class colored), YOU in red
		rankOwn = true, rankOther = true, -- guild rank after the guild name
		classNames = true, -- player names in class color
		mplusScore = true, -- current-season Mythic+ score on player tooltips
		mplusRuns = true, -- best run for every current-season dungeon on player tooltips
		mplusShift = false, -- hold Shift to expand dungeon runs
		mplusLFG = true, -- Mythic+ score & best key in Premade Groups (listings & applicants)
		mplusLFGSelf = true, -- side tooltip with your own M+ score & dungeon keys when hovering Premade Groups > Dungeons
		pvpRatings = true, -- current-season PvP ratings on player tooltips
		pvpWLShift = true, -- only show PvP win-loss record while holding Shift
		pvpLFG = true, -- PvP rating in Premade Groups (listings & applicants)
		lfgBadges = true, -- inline M+ / PvP rating badge on Premade Group rows
		ahPrice = true, -- passively remember Auction House prices (with bait filtering) on item tooltips
		ids = false, -- spell and item IDs
	},
	-- Buff frame: Blizzard's buff / debuff icons, flat look and auto hide (layout stays in Edit Mode)
	buffs = {
		enabled = true,
		skin = true, zoom = true, border = true,
		durationStyle = { size = 11, outline = "OUTLINE", color = { 1.00, 0.82, 0.00 }, classColor = false },
		countStyle = text(12),
		hideArena = true, hideBG = true, hideDungeon = false, hideRaid = false, hideAlways = false, hideCombat = false,
		debuffs = false,  -- also hide debuffs (off: debuffs always show)
		mouseover = true, -- mouse over the spot to see them while hidden
	},
	-- Window Mover (replaces BlizzMove): drag Blizzard windows, Ctrl + wheel to resize
	windowMover = {
		enabled = true,
		wheel = true,       -- Ctrl + mouse wheel over a window changes its size
		modifier = "none",  -- none | alt | shift | ctrl: key to hold while dragging
		remember = true,    -- keep positions and sizes across sessions
		frames = {},        -- window name -> { point, scale }
		extra = {},         -- more window names to make movable
	},
	-- Queue Time & MMR: while you're queued, each queue's bracket, time waited, Blizzard's estimate
	-- and your MMR there (from your last match in that bracket on this character)
	queueInfo = {
		enabled = true,
		estimate = true, mmr = true, mmrChange = true, rating = false,
		specIcon = true, header = true, hideInPvP = true, -- queued spec icon per row, column names on top
		popSound = false, popVolume = 1, -- master volume while the queue pop sound plays
		popSoundName = "default", -- default (the game's own) | a key of ns.SOUNDS, played in its place
		eyeShow = "always", -- the game's queue eye: always | menu (fades with the menu icons) | hidden
		eyeMove = false, eyeScale = 1, eyePoint = { "BOTTOMRIGHT", -330, 40 }, -- your own spot and size for it
		width = 440, height = 22, spacing = 2, scale = 1,
		background = true, bgColor = { 0.04, 0.04, 0.05 }, bgAlpha = 0.65, border = true,
		textStyle = text(14),
		labelStyle = { size = 14, outline = "OUTLINE", color = { 0.75, 0.80, 0.16 }, classColor = false },
		point = { "TOP", 0, -200 },
		-- Current PvP ratings overlay (all specs / selected brackets, great for stream viewers; off until enabled)
		ratings = {
			enabled = false,
			onlyWhileQueued = true, -- only show while queued for PvP (off = always visible)
			showAllSpecs = true, -- show each spec's rating for Blitz & Solo Shuffle (off = current spec only)
			showAlts = false,    -- show other characters' best ratings below in matching columns
			maxAlts = 5,         -- max alts listed when showAlts is on
			hideUnrated = true,  -- hide specs / alts with 0 rating
			hideInPvP = false,   -- keep showing during matches by default for stream viewers
			blitz = true, shuffle = true, arena3v3 = true, arena2v2 = false, rbg = false,
			specIcon = true, header = true, tierColors = true, rankHighlights = true, showRank = false,
			width = 240, height = 22, spacing = 2, scale = 1,
			background = true, bgColor = { 0.04, 0.04, 0.05 }, bgAlpha = 0.75, border = true,
			labelStyle = { size = 13, outline = "OUTLINE", color = { 0.75, 0.80, 0.16 }, classColor = false },
			textStyle = text(13),
			point = { "TOPRIGHT", -20, -260 },
		},
	},
	cooldowns = {
		centerEssential = true, centerUtility = true, centerBuffs = true,
		skinBlizzard = true,
		grayUnusable = false, -- gray out abilities you can't use right now (Execute above 20% health)
		iconZoom = 0.08, -- fraction cropped from each icon edge (custom bars and skinned Blizzard icons)
		bars = {
			{
				enabled = false, size = 36, spacing = 4, perRow = 12, showCount = true,
				countStyle = text(12),
				entries = { "slot:13", "slot:14", "racial", "item:5512" },
				point = { "BOTTOM", 0, 140 },
			},
			{
				enabled = false, size = 32, spacing = 4, perRow = 12, showCount = true,
				countStyle = text(12),
				entries = {},
				point = { "BOTTOM", 0, 100 },
			},
		},
	},
}

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------
local function CopyDefaults(src, dst)
	if type(dst) ~= "table" then dst = {} end
	for k, v in pairs(src) do
		if type(v) == "table" then
			if dst[k] == nil then
				dst[k] = CopyDefaults(v, {})
			elseif type(dst[k]) == "table" then
				if #v == 0 then
					CopyDefaults(v, dst[k]) -- record: merge new keys
				elseif type(v[1]) == "table" then
					-- list of records (custom bars): merge each existing record
					for i = 1, #v do
						dst[k][i] = CopyDefaults(v[i], dst[k][i])
					end
				end
				-- lists of plain values (points, colors, entries) are kept as saved
			end
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
	return dst
end
ns.CopyDefaults = CopyDefaults

-- One-time changes for people upgrading from an older version.
local function Migrate(db)
	local v = db.version or 1
	if v < 2 then
		for _, cfg in pairs(db.units or {}) do
			if cfg.nameAbove == true then cfg.nameAbove = false end
			if cfg.healthText == "none" then cfg.healthText = "percent" end
		end
		db.fontSize = nil
	end
	-- v3: nothing to convert; "THICKOUTLINE" styles are mapped to "OUTLINE, THICK" when applied
	if v < 4 then
		-- shields switch from the old white default to yellow
		local a = db.colors and db.colors.absorb
		if a and a[1] == 1 and a[2] == 1 and a[3] == 1 then db.colors.absorb = { 1.00, 0.82, 0.25, 0.55 } end
	end
	if v < 5 then
		-- battleground blocks: 15 rows by default (was 10)
		for _, key in ipairs({ "bgEnemies", "bgAllies" }) do
			if db[key] and db[key].maxRows == 10 then db[key].maxRows = 15 end
		end
	end
	if v < 6 then
		-- objectives background: new default is 0% opacity (0.27 started at 50%)
		if db.objectives and db.objectives.bgAlpha == 0.5 then db.objectives.bgAlpha = 0 end
	end
	if v < 7 then
		-- Match History: unrated games (skirmish, brawls, unrated battlegrounds) are no longer saved
		local mh = db.matchHistory
		if mh then mh.skirmish, mh.battleground, mh.brawl, mh.unrated = false, false, false, false end
	end
	if v < 8 then
		-- Character Sheet: 55% window opacity and wider item text (roomier layout), if still at 0.28's values
		local ch = db.character
		if ch then
			if ch.frameAlpha == 0.95 then ch.frameAlpha = 0.55 end
			if ch.textWidth == 110 then ch.textWidth = 140 end
		end
	end
	if v < 9 then
		-- Queue display: wider for the spec icon and "MMR unknown"; the personal DR timers are gone
		local qi = db.queueInfo
		if qi and qi.width == 300 then qi.width = 360 end
		local aa = db.arenaAssist
		if aa then
			for k in pairs(aa) do if k == "dr" or (k:match("^dr%u")) then aa[k] = nil end end
		end
	end
	if v < 10 then
		-- Queue display: four equal columns need a little more width
		local qi = db.queueInfo
		if qi and (qi.width == 300 or qi.width == 360) then qi.width = 440 end
	end
	if v < 11 then
		-- Character Sheet: smaller text (feedback: too busy) if still on the old sizes
		local ch = db.character
		if ch then
			if ch.nameStyle and ch.nameStyle.size == 12 then ch.nameStyle.size = 11 end
			if ch.infoStyle and ch.infoStyle.size == 11 then ch.infoStyle.size = 10 end
		end
	end
	if v < 12 then
		-- Character Sheet: window opacity 90% (0.30-0.35 had 55%)
		local ch = db.character
		if ch and ch.frameAlpha == 0.55 then ch.frameAlpha = 0.9 end
	end
	if v < 13 then
		-- Nameplates: stacking off for enemies and friendlies (it used to copy the game's setting)
		local st = db.nameplates and db.nameplates.stacking
		if st then st.enemies, st.friendly = false, false end
	end
	if v < 14 then
		-- Chat: whispers in their own tab (on / off) became a choice. The tab no longer means losing
		-- the main tab's copy, so tab users move to Both.
		local ch = db.chat
		if ch then
			if ch.whisperTabs == false then ch.whisperDisplay = "main" end
			ch.whisperTabs = nil
		end
	end
	if v < 17 then
		-- Modules: every module starts on (the defaults fill db.modules). Game settings changed
		-- before 0.43.0 weren't recorded, so turning a module off later puts back Blizzard's default.
		if StinkieUIDB then StinkieUIDB.cvarLegacy = true end
	end
	if v < 16 then
		-- Character Sheet: Blizzard's race background was removed, it doesn't fit the roomier window
		local ch = db.character
		if ch and ch.background == "blizzard" then ch.background = "dark" end
	end
	if v < 15 then
		-- Nameplates: settings enemy and friendly plates used to share are separate now. Friendly
		-- plates start from the shared value, so nothing looks different.
		local np = db.nameplates
		if np then
			np.friendlyNameFormat, np.friendlyNameMaxChars = np.nameFormat, np.nameMaxChars
			np.friendlyMarker, np.friendlyMarkerSize = np.marker, np.markerSize
			np.friendlyHealerSize = np.healerSize
			local hs = np.healthStyle
			if type(hs) == "table" then
				np.friendlyHealthStyle = { size = hs.size, outline = hs.outline, classColor = hs.classColor, color = hs.color }
			end
		end
	end
	if v < 18 then
		-- Cooldowns: older installs seeded Custom Bar 1 enabled (either Stinkie's Warlock preset
		-- or the default trinket/racial bar), leaving a stray trinket icon behind Blizzard's
		-- Cooldown Manager for most players. Turn it off if it is still untouched (entries and
		-- position unchanged); customized or moved bars stay on, and entries stay intact.
		local b1 = db.cooldowns and db.cooldowns.bars and db.cooldowns.bars[1]
		if b1 and b1.enabled and type(b1.entries) == "table" and type(b1.point) == "table" then
			local function sameList(a, b)
				if #a ~= #b then return false end
				for i = 1, #a do if a[i] ~= b[i] then return false end end
				return true
			end
			local p = b1.point
			local presetUntouched = p[1] == "BOTTOM" and p[2] == 0 and p[3] == 275
				and sameList(b1.entries, { "spell:1276452", "spell:119898", "spell:6789", "item:224464", "item:235895", "spell:5484", "slot:14" })
			local defaultUntouched = p[1] == "BOTTOM" and p[2] == 0 and p[3] == 140
				and sameList(b1.entries, { "slot:13", "slot:14", "racial", "item:5512" })
			if presetUntouched or defaultUntouched then b1.enabled = false end
		end
	end
	if v < 19 then
		-- Cooldowns: older Preset.lua also shipped Custom Bar 2 enabled with 6 Warlock spells at
		-- BOTTOM 0, 234 (invisible on non-Warlocks, overlapping Blizzard's Cooldown Manager on
		-- Warlocks). Disable it if untouched; customized or moved bars stay on, entries stay intact.
		local b2 = db.cooldowns and db.cooldowns.bars and db.cooldowns.bars[2]
		if b2 and b2.enabled and type(b2.entries) == "table" and type(b2.point) == "table" then
			local want = { "spell:333889", "spell:353753", "spell:256948", "spell:212295", "spell:104773", "spell:48020" }
			local same = #b2.entries == #want
			if same then
				for i = 1, #want do if b2.entries[i] ~= want[i] then same = false; break end end
			end
			local p = b2.point
			if same and p[1] == "BOTTOM" and p[2] == 0 and p[3] == 234 then b2.enabled = false end
		end
	end
	db.version = ns.DB_VERSION
end
ns.Migrate = Migrate

---------------------------------------------------------------------------
-- Export / import (C_EncodingUtil: CBOR -> deflate -> base64)
---------------------------------------------------------------------------
local EXPORT_PREFIX = "STINKIEUI1:"

local function DeepCopy(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in pairs(t) do c[k] = DeepCopy(v) end
	return c
end

function ns:ExportProfile()
	local E = C_EncodingUtil
	if not (E and E.SerializeCBOR) then return nil, "This client has no encoding API." end
	local copy = DeepCopy(ns.db)
	if copy.combatLog then copy.combatLog.startedByUs = nil end
	local ok, out = pcall(function()
		return E.EncodeBase64(E.CompressString(E.SerializeCBOR(copy)))
	end)
	if not ok then return nil, tostring(out) end
	return EXPORT_PREFIX .. out
end

-- Returns the decoded profile table, or nil and an error message. Does not apply it.
function ns:DecodeProfile(text)
	local E = C_EncodingUtil
	if not (E and E.DeserializeCBOR) then return nil, "This client has no encoding API." end
	text = strtrim(text or ""):gsub("%s+", "")
	if text:sub(1, #EXPORT_PREFIX) ~= EXPORT_PREFIX then
		return nil, "That isn't a Stinkie UI export string."
	end
	local ok, t = pcall(function()
		return E.DeserializeCBOR(E.DecompressString(E.DecodeBase64(text:sub(#EXPORT_PREFIX + 1))))
	end)
	if not ok or type(t) ~= "table" or type(t.units) ~= "table" then
		return nil, "The string is damaged or incomplete. Copy the whole thing and try again."
	end
	return t
end

---------------------------------------------------------------------------
-- Profiles. StinkieUIDB = { profiles = { [name] = settings }, chars = { ["Name - Realm"] = name } }
-- Every character uses "Default" until it is given its own profile. ns.db is the active profile.
---------------------------------------------------------------------------
ns.DEFAULT_PROFILE = "Default"

local function Store() return StinkieUIDB end

function ns.CharKey()
	local name = UnitName("player") or "?"
	local realm = GetRealmName and GetRealmName() or ""
	return name .. " - " .. realm
end

function ns:CurrentProfileName()
	return ns.profileName or ns.DEFAULT_PROFILE
end

function ns:GetProfileNames()
	local list = {}
	for name in pairs(Store().profiles) do table.insert(list, name) end
	table.sort(list, function(a, b)
		if a == ns.DEFAULT_PROFILE then return true end
		if b == ns.DEFAULT_PROFILE then return false end
		return a < b
	end)
	return list
end

-- Points this character at a profile (created as a copy of the current one if new).
-- Takes effect after a reload.
function ns:SetProfile(name, copyCurrent)
	name = strtrim(name or "")
	if name == "" then return false, "Give the profile a name." end
	local store = Store()
	if not store.profiles[name] then
		local base = copyCurrent and DeepCopy(ns.db) or {}
		if base.combatLog then base.combatLog.startedByUs = false end
		store.profiles[name] = CopyDefaults(ns.defaults, base)
		store.profiles[name].version = ns.DB_VERSION
	end
	local spec = ns.CurrentSpec()
	local sp = ns.SpecStore() -- defined further down
	if sp and sp.enabled and spec and sp[spec] then
		sp[spec] = name
	else
		store.chars[ns.CharKey()] = name
	end
	return true
end

function ns:DeleteProfile(name)
	local store = Store()
	if name == ns.DEFAULT_PROFILE then return false, "The Default profile can't be deleted." end
	if name == ns:CurrentProfileName() then return false, "That profile is in use on this character." end
	if not store.profiles[name] then return false, "No profile called " .. tostring(name) .. "." end
	store.profiles[name] = nil
	if store.snapshots then store.snapshots[name] = nil end
	for char, p in pairs(store.chars) do
		if p == name then store.chars[char] = nil end -- falls back to Default
	end
	for _, sp in pairs(store.specProfiles or {}) do
		for spec, p in pairs(sp) do
			if p == name then sp[spec] = nil end -- falls back to the character's profile
		end
	end
	return true
end

-- Copies another profile's settings over the active one. Takes effect after a reload.
function ns:CopyProfile(from)
	local src = Store().profiles[from]
	if not src or from == ns:CurrentProfileName() then return false end
	local t = CopyDefaults(ns.defaults, DeepCopy(src))
	if t.combatLog then t.combatLog.startedByUs = false end
	Store().profiles[ns:CurrentProfileName()] = t
	ns.db = t
	return true
end

function ns:ImportProfile(text)
	local t, err = ns:DecodeProfile(text)
	if not t then return false, err end
	t.version = t.version or 1
	t = CopyDefaults(ns.defaults, t)
	ns.Migrate(t)
	if t.combatLog then t.combatLog.startedByUs = false end
	Store().profiles[ns:CurrentProfileName()] = t
	ns.db = t
	return true
end

function ns:ResetProfile()
	local t = CopyDefaults(ns.defaults, {})
	Store().profiles[ns:CurrentProfileName()] = t
	ns.db = t
end

-- Named profile snapshots: save multiple named backups of your settings so you can try out
-- different layouts/themes and load any saved snapshot back into your active profile anytime.
local function SnapshotStore(create)
	local store = Store()
	if not store then return nil end
	if not store.namedSnapshots then
		if store.snapshots and next(store.snapshots) then
			store.namedSnapshots = {}
			for prof, old in pairs(store.snapshots) do
				if type(old) == "table" and type(old.data) == "table" then
					local n = prof .. " (Backup)"
					store.namedSnapshots[n] = { name = n, data = old.data, savedAt = old.savedAt or "", fromProfile = prof }
				end
			end
			store.snapshots = nil
		elseif create then
			store.namedSnapshots = {}
		end
	end
	return store.namedSnapshots
end

function ns:SaveProfileSnapshot(name)
	if not ns.db then return false end
	local snaps = SnapshotStore(true)
	if not snaps then return false end
	local prof = ns:CurrentProfileName()
	local stamp = (date and date("%Y-%m-%d %H:%M")) or ""
	name = strtrim(tostring(name or ""))
	if name == "" then
		local shortStamp = (date and date("%m-%d %H:%M")) or "backup"
		name = prof .. " " .. shortStamp
	end
	local copy = DeepCopy(ns.db)
	if copy.combatLog then copy.combatLog.startedByUs = false end
	snaps[name] = { name = name, data = copy, savedAt = stamp, fromProfile = prof }
	return true, snaps[name], name
end

function ns:GetSnapshotNames()
	local snaps = SnapshotStore(false)
	local out = {}
	if snaps then
		for k, v in pairs(snaps) do
			if type(v) == "table" and type(v.data) == "table" then out[#out + 1] = k end
		end
	end
	table.sort(out)
	return out
end

function ns:GetProfileSnapshot(name)
	local snaps = SnapshotStore(false)
	if not snaps then return nil end
	local snap = name and snaps[name] or nil
	return (type(snap) == "table" and type(snap.data) == "table") and snap or nil
end

function ns:RestoreProfileSnapshot(name)
	local snap = ns:GetProfileSnapshot(name)
	if not snap then return false, "No saved snapshot named \"" .. tostring(name or "") .. "\"." end
	local store = Store()
	local prof = ns:CurrentProfileName()
	local oldTheme = ns.db and ns.db.theme
	local oldMods = ns.db and ns.db.modules
	local restored = CopyDefaults(ns.defaults, DeepCopy(snap.data))
	if restored.version ~= ns.DB_VERSION then Migrate(restored) end
	if restored.combatLog then restored.combatLog.startedByUs = false end
	local needReload = (restored.theme ~= oldTheme)
	if not needReload and type(oldMods) == "table" and type(restored.modules) == "table" then
		for k, v in pairs(restored.modules) do
			if oldMods[k] ~= v then needReload = true; break end
		end
		if not needReload then
			for k, v in pairs(oldMods) do
				if restored.modules[k] ~= v then needReload = true; break end
			end
		end
	end
	store.profiles[prof] = restored
	ns.db = restored
	if not needReload then
		ns.InvalidateFont()
		ns:Refresh()
	end
	return true, needReload
end

function ns:DeleteProfileSnapshot(name)
	local snaps = SnapshotStore(false)
	if snaps and name and snaps[name] then
		snaps[name] = nil
		return true
	end
	return false
end
ns.ClearProfileSnapshot = ns.DeleteProfileSnapshot

-- Resets one or more top-level (or nested path like { "units", "player" }) settings sections back
-- to ns.defaults without touching the rest of the profile.
function ns.ResetSection(paths)
	if not (ns.db and paths) then return false end
	local list = type(paths[1]) == "table" and paths or { paths }
	for _, path in ipairs(list) do
		if type(path) == "string" then
			if ns.defaults[path] ~= nil then
				ns.db[path] = type(ns.defaults[path]) == "table" and CopyDefaults(ns.defaults[path], {}) or ns.defaults[path]
			end
		elseif type(path) == "table" and #path >= 1 then
			local src, dst = ns.defaults, ns.db
			for i = 1, #path - 1 do
				src = src and src[path[i]]
				dst = dst and dst[path[i]]
			end
			local k = path[#path]
			if src and dst and src[k] ~= nil then
				dst[k] = type(src[k]) == "table" and CopyDefaults(src[k], {}) or src[k]
			end
		end
	end
	ns:Refresh()
	return true
end

-- One-click healer-friendly setup: enables Raid frames, dispel color/border highlights,
-- larger dispellable debuffs, healer power bars, incoming heals and ready checks.
function ns.ApplyHealerStarter()
	local db = ns.db
	if not db then return false end
	db.modules = db.modules or {}
	local needReload = not (ns.Modules and ns.Modules.Loaded and ns.Modules.Loaded("raid") and ns.Modules.Loaded("party"))
	db.modules.raid = true
	db.modules.party = true
	if db.raid then
		db.raid.enabled = true
		db.raid.dispelHighlight = true
		db.raid.dispelColor = true
		db.raid.dispelSize = 22
		db.raid.readyCheck = true
		db.raid.healPrediction = true
		db.raid.power = "healer"
	end
	if db.party then
		db.party.enabled = true
		db.party.power = "all"
		db.party.dispelIcons = true
		db.party.dispelColor = true
		db.party.dispelBorder = true
		db.party.dispelSize = 24
		db.party.readyCheck = true
	end
	if db.bgAllies then
		db.bgAllies.dispelColor = true
		db.bgAllies.dispelBorder = true
		db.bgAllies.power = "healers"
	end
	if db.units and db.units.player then
		db.units.player.healPrediction = true
	end
	ns:Refresh()
	return needReload
end

---------------------------------------------------------------------------
-- Profile per specialization (optional, per character).
-- StinkieUIDB.specProfiles[character] = { enabled = true, [spec index] = profile name }
-- StinkieUIDB.lastSpec[character] = the spec at the last check, for a cold login where the game
-- doesn't know the spec yet when settings load.
---------------------------------------------------------------------------
local function SpecAPI(name)
	local C = C_SpecializationInfo
	return (C and C[name]) or _G[name]
end

-- the active spec's index, or nil (Forever has none; a cold login may not know it yet)
function ns.CurrentSpec()
	local get = SpecAPI("GetSpecialization")
	if not get then return nil end
	local ok, s = pcall(get)
	if ok and type(s) == "number" and not ns.issecret(s) and s > 0 then return s end
	return nil
end

-- { { index, name, icon }, ... } for this character's class
function ns.SpecList()
	local out = {}
	local num, info = SpecAPI("GetNumSpecializations"), SpecAPI("GetSpecializationInfo")
	if not (num and info) then return out end
	local ok, n = pcall(num)
	if not ok or type(n) ~= "number" then return out end
	for i = 1, n do
		local ok2, _, name, _, icon = pcall(info, i)
		if ok2 and type(name) == "string" then out[#out + 1] = { i, name, icon } end
	end
	return out
end

local function SpecStore(create)
	local store = Store()
	if not store then return nil end
	if create then store.specProfiles = store.specProfiles or {} end
	local all = store.specProfiles
	if not all then return nil end
	local key = ns.CharKey()
	if create then all[key] = all[key] or {} end
	return all[key]
end
ns.SpecStore = SpecStore

function ns.SpecProfilesOn()
	local sp = SpecStore()
	return sp ~= nil and sp.enabled == true
end

-- the profile this character should use in this spec: the spec's own, else the character's, else Default
function ns.WantedProfile(spec)
	local store = Store()
	local sp = SpecStore()
	if sp and sp.enabled and spec and sp[spec] and store.profiles[sp[spec]] then return sp[spec], true end
	local name = store.chars[ns.CharKey()]
	if name and store.profiles[name] then return name, false end
	return ns.DEFAULT_PROFILE, false
end

local function LastSpec()
	local store = Store()
	return store and store.lastSpec and store.lastSpec[ns.CharKey()]
end

---------------------------------------------------------------------------
-- Sounds to pick from (the Error Catcher's sound, the queue pop sound).
-- key, label, the game's name for the sound, its number if the name is gone
---------------------------------------------------------------------------
ns.SOUNDS = {
	{ "whisper", "Whisper", "TELL_MESSAGE", 3081 },
	{ "ping", "Map ping", "MAP_PING", 3175 },
	{ "invite", "Group invite", "IG_PLAYER_INVITE", 880 },
	{ "questFailed", "Quest failed", "IG_QUEST_FAILED", 847 },
	{ "readyCheck", "Ready check", "READY_CHECK", 8960 },
	{ "alarm", "Alarm clock", "ALARM_CLOCK_WARNING_3", 12889 },
	{ "raidWarning", "Raid warning", "RAID_WARNING", 8959 },
	{ "pvpHorn", "PvP war horn", "PVP_THROUGH_QUEUE", 8459 },
	{ "pvpGong", "PvP gong", "IG_PVP_UPDATE", 4574 },
	{ "bgHorn", "Battleground horn", "UI_BATTLEGROUND_COUNTDOWN_FINISHED", 25478 },
	{ "levelUp", "Level up fanfare", "LEVELUP", 888 },
	{ "coins", "Cash / coins", "LOOT_WINDOW_COIN_SOUND", 120 },
	{ "bell", "Bell ding", "AUCTION_WINDOW_OPEN", 5274 },
	{ "epicLoot", "Epic loot fanfare", "UI_EPICLOOT_TOAST", 31578 },
	{ "legendary", "Legendary fanfare", "UI_LEGENDARY_LOOT_TOAST", 63971 },
	{ "victoryChime", "Victory chime", "UI_BONUS_LOOT_ROLL_END", 31581 },
	{ "bossAlert", "Boss alert", "UI_RAID_BOSS_WHISPER_WARNING", 37666 },
	{ "missionHorn", "Victory horn", "UI_GARRISON_TOAST_MISSION_COMPLETE", 44294 },
}

-- the number to hand PlaySound for a choice; an unknown choice gets the first sound
function ns.SoundKit(key)
	local s = ns.SOUNDS[1]
	for _, entry in ipairs(ns.SOUNDS) do if entry[1] == key then s = entry end end
	return (type(SOUNDKIT) == "table" and tonumber(SOUNDKIT[s[3]])) or s[4]
end

---------------------------------------------------------------------------
-- Stinkie UI's own yes / no box. Blizzard's popups aren't used: one opened by an addon sits in
-- Blizzard's list of shown popups carrying the addon's mark, and Blizzard walks that list every
-- frame in the same pass that fades the chat windows. While it's up, chat fading runs as Stinkie
-- UI, and in a match (hidden values) that's a "tainted by StinkieUI" error.
---------------------------------------------------------------------------
ns.Dialogs = {}

local function DialogButton(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(120, 24)
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.bg:SetColorTexture(0.15, 0.13, 0.11, 1)
	ns.CreateBackdrop(b, 0)
	b.text = ns.CreateText(b, 13, "CENTER")
	b.text:SetPoint("CENTER")
	b:SetScript("OnEnter", function(self) self.text:SetTextColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3]) end)
	b:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 1, 1) end)
	return b
end
ns.DialogButton = DialogButton

local function CreateDialog()
	local f = CreateFrame("Frame", "StinkieUIDialog", UIParent)
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetPoint("TOP", UIParent, "TOP", 0, -140)
	f:SetWidth(380)
	f:EnableMouse(true)
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	f.bg:SetColorTexture(0.08, 0.07, 0.06, 0.96)
	ns.CreateBackdrop(f, 0)
	f.text = ns.CreateText(f, 13, "CENTER")
	f.text:SetWordWrap(true)
	f.text:SetPoint("TOP", 0, -16)
	f.text:SetWidth(340)
	f.yes, f.no = DialogButton(f), DialogButton(f)
	f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 14)
	f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 14)
	f.yes:SetScript("OnClick", function()
		local info, data = f.info, f.data
		f:Hide()
		if info and info.OnAccept then
			local ok, err = pcall(info.OnAccept, data)
			if not ok then ns.Error(err) end
		end
	end)
	f.no:SetScript("OnClick", function() f:Hide() end)
	f:HookScript("OnHide", function()
		if f.secureYes then
			f.secureYes:SetAlpha(0)
			ns:RunOOC("dialogSecureHide", function()
				if f.secureYes and not (f:IsShown() and f.info and f.info.secureReload) then
					if UnregisterStateDriver then UnregisterStateDriver(f.secureYes, "visibility") end
					f.secureYes:Hide()
				end
			end)
		end
	end)
	f:Hide()
	ns.dialog = f
	return f
end

local function EnsureSecureReloadButton(f)
	if f.secureYes then return f.secureYes end
	if InCombatLockdown and InCombatLockdown() then return nil end
	local sb = CreateFrame("Button", "StinkieUIDialogReloadBtn", UIParent, "SecureActionButtonTemplate")
	sb:SetSize(120, 24)
	sb:SetFrameStrata("FULLSCREEN_DIALOG")
	sb.bg = sb:CreateTexture(nil, "BACKGROUND")
	sb.bg:SetAllPoints()
	sb.bg:SetColorTexture(0.15, 0.13, 0.11, 1)
	ns.CreateBackdrop(sb, 0)
	sb.text = ns.CreateText(sb, 13, "CENTER")
	sb.text:SetPoint("CENTER")
	sb:RegisterForClicks("LeftButtonUp")
	sb:SetAttribute("useOnKeyDown", false)
	sb:SetAttribute("type", "macro")
	sb:SetAttribute("macrotext", "/reload")
	sb:SetScript("OnEnter", function(self) self.text:SetTextColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3]) end)
	sb:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 1, 1) end)
	sb:SetScript("PreClick", function()
		ns.reloadRetry = true
		ns.reloading = (GetTime and GetTime()) or 1
	end)
	sb:SetScript("PostClick", function() f:Hide() end)
	sb:Hide()
	f.secureYes = sb
	return sb
end

-- Shows the box for ns.Dialogs[key]; a and b fill the %s in its text, data goes to OnAccept.
-- One box: a new question replaces the one that was up.
function ns.ShowDialog(key, a, b, data)
	local info = ns.Dialogs[key]
	if not info then return end
	local f = ns.dialog or CreateDialog()
	f.info, f.data = info, data
	f.text:SetText(info.text:format(tostring(a or ""), tostring(b or "")))
	local yesLabel = info.button1 or YES or "Yes"
	f.yes.text:SetText(yesLabel)
	f.no.text:SetText(info.button2 or NO or "No")
	local h = math.max(f.text:GetStringHeight() or 0, 14) + 70
	f:SetHeight(h)
	f:Show()
	if info.secureReload and not (InCombatLockdown and InCombatLockdown()) then
		local sb = EnsureSecureReloadButton(f)
		if sb then
			sb:SetFrameLevel((f:GetFrameLevel() or 1) + 5)
			sb:ClearAllPoints()
			-- Anchor to UIParent (never to f.yes) so protected sb never propagates combat lock onto StinkieUIDialog.
			sb:SetPoint("BOTTOMRIGHT", UIParent, "TOP", -6, -140 - h + 14)
			sb.text:SetText(yesLabel)
			sb:SetAlpha(1)
			f.yes:Hide()
			if RegisterStateDriver then RegisterStateDriver(sb, "visibility", "[combat] hide; show") end
			sb:Show()
		else
			f.yes:Show()
		end
	else
		f.yes:Show()
		if f.secureYes then
			f.secureYes:SetAlpha(0)
			if InCombatLockdown and InCombatLockdown() and f.secureYes:IsShown() then
				f:SetFrameLevel((f.secureYes:GetFrameLevel() or 1) + 2)
			end
			ns:RunOOC("dialogSecureHide", function()
				if f.secureYes and not (f:IsShown() and f.info and f.info.secureReload) then
					if UnregisterStateDriver then UnregisterStateDriver(f.secureYes, "visibility") end
					f.secureYes:Hide()
				end
			end)
		end
	end
	return f
end

ns.Dialogs.SPEC_PROFILE = {
	text = "You're now %s. Load its Stinkie UI profile \"%s\"? This reloads the UI.",
	button1 = RELOADUI or "Reload", button2 = "Not now",
	OnAccept = function() ns.Reload() end,
}

ns.Dialogs.RESET_PAGE = {
	text = "Reset %s settings back to their defaults? The rest of your profile stays untouched.",
	button1 = "Reset to Defaults", button2 = CANCEL or "Cancel",
	OnAccept = function(data)
		if data and data.paths then
			ns.ResetSection(data.paths)
			if data.sync then data.sync() end
			ns:Print((data.label or "Page") .. " settings reset to defaults.")
		end
	end,
}

ns.Dialogs.HEALER_STARTER = {
	text = "Apply Healer Starter? Turns on Raid frames, dispel color/border highlights on Party, Raid and BG Allies, larger dispellable debuffs, ready checks and incoming heals.",
	button1 = "Apply", button2 = CANCEL or "Cancel",
	OnAccept = function()
		local needReload = ns.ApplyHealerStarter()
		if needReload then
			ns:Print("Healer Starter applied. Reload the UI to load Raid frames.")
			ns.Reload()
		else
			ns:Print("Healer Starter applied.")
		end
	end,
}

ns.Dialogs.RESTORE_SNAPSHOT = {
	text = "Load saved snapshot \"%s\" (%s) into your current profile? Current unsaved changes will be replaced.",
	button1 = "Load", button2 = CANCEL or "Cancel",
	OnAccept = function(name)
		local ok, needReload = ns:RestoreProfileSnapshot(name)
		if not ok then
			ns:Print(tostring(needReload or "No saved snapshot found."))
			return
		end
		if needReload then
			if ns.Options and ns.Options.MarkReload then ns.Options.MarkReload() end
			ns:Print("Loaded snapshot \"" .. tostring(name) .. "\". Reloading UI...")
			ns.Reload()
		else
			if ns.Options and ns.Options.SyncCurrentPage then ns.Options.SyncCurrentPage() end
			ns:Print("Loaded snapshot \"" .. tostring(name) .. "\".")
		end
	end,
}

ns.Dialogs.DELETE_SNAPSHOT = {
	text = "Delete saved snapshot \"%s\"?",
	button1 = DELETE or "Delete", button2 = CANCEL or "Cancel",
	OnAccept = function(name)
		if ns:DeleteProfileSnapshot(name) then
			ns:Print("Deleted snapshot \"" .. tostring(name) .. "\".")
			if ns.Options and ns.Options.SyncCurrentPage then ns.Options.SyncCurrentPage() end
		end
	end,
}

local declined = {}
-- After a spec change (or a login where the spec wasn't known yet): offer to load its profile.
function ns.CheckSpecProfile(force)
	local spec = ns.CurrentSpec()
	if not spec then return end
	local store = Store()
	store.lastSpec = store.lastSpec or {}
	store.lastSpec[ns.CharKey()] = spec
	local want = ns.WantedProfile(spec)
	if want == ns:CurrentProfileName() or (declined[spec .. want] and not force) then return end
	ns:RunOOC(function()
		if ns.WantedProfile(ns.CurrentSpec()) ~= want then return end
		local specName = "this spec"
		for _, s in ipairs(ns.SpecList()) do if s[1] == spec then specName = s[2] end end
		declined[spec .. want] = true -- asked once per spec and profile each session
		ns.ShowDialog("SPEC_PROFILE", specName, want)
	end)
end

-- Loads the store, converting the pre-0.9 single-profile layout into profiles.Default.
local function LoadStore()
	local raw = StinkieUIDB
	local store
	if type(raw) == "table" and type(raw.profiles) == "table" then
		store = raw
	else
		store = { profiles = {}, chars = {} }
		if type(raw) == "table" and next(raw) ~= nil then
			if raw.version == nil then raw.version = 1 end
			store.profiles[ns.DEFAULT_PROFILE] = raw
		end
	end
	store.chars = store.chars or {}
	StinkieUIDB = store
	local name = ns.WantedProfile(ns.CurrentSpec() or LastSpec())
	local db = CopyDefaults(ns.defaults, store.profiles[name])
	if db.version ~= ns.DB_VERSION then Migrate(db) end
	store.profiles[name] = db
	ns.profileName = name
	return db
end
ns.LoadStore = LoadStore

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}

function ns:On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		eventFrame:RegisterEvent(event)
	end
	table.insert(handlers[event], fn)
end

---------------------------------------------------------------------------
-- Profiler (/stinkie cpu): off unless asked for; when off each timed spot costs one test.
---------------------------------------------------------------------------
ns.profile = { on = false, ms = {}, calls = {} }
local profile = ns.profile
local function Account(key, start)
	local dt = debugprofilestop() - start
	profile.ms[key] = (profile.ms[key] or 0) + dt
	profile.calls[key] = (profile.calls[key] or 0) + 1
end
ns.ProfileAccount = Account

-- wraps a function so its time counts under key while profiling
function ns.Timed(key, fn)
	return function(...)
		if not profile.on then return fn(...) end
		local start = debugprofilestop()
		local a, b, c, d = fn(...)
		Account(key, start)
		return a, b, c, d
	end
end

-- Each handler runs on its own: an error in one module's handler is reported (with its stack, as
-- it's raised inside the handler) and the other modules still get the event. Before this, the
-- first error stopped every handler after it for that event.
local function HandlerError(err) ns.Error(err) end

eventFrame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if list then
		if profile.on then
			local start = debugprofilestop()
			for i = 1, #list do xpcall(list[i], HandlerError, event, ...) end
			Account("events: " .. event, start)
			return
		end
		for i = 1, #list do xpcall(list[i], HandlerError, event, ...) end
	end
end)

function ns.StartProfile(seconds)
	seconds = seconds or 30
	wipe(profile.ms); wipe(profile.calls)
	profile.on = true
	profile.started = GetTime()
	ns:Print(string.format("Measuring CPU for %d seconds. Play normally (or do the thing that feels slow).", seconds))
	C_Timer.After(seconds, function() ns.StopProfile() end)
end

function ns.StopProfile()
	if not profile.on then return end
	profile.on = false
	local elapsed = math.max(0.001, GetTime() - (profile.started or GetTime()))
	local list, total = {}, 0
	for key, ms in pairs(profile.ms) do
		list[#list + 1] = { key = key, ms = ms, calls = profile.calls[key] or 0 }
		total = total + ms
	end
	table.sort(list, function(a, b) return a.ms > b.ms end)
	ns:Print(string.format("CPU over %.0f s: %.1f ms per second measured in total (%.2f%% of one core).", elapsed, total / elapsed, total / elapsed / 10))
	for i = 1, math.min(12, #list) do
		local e = list[i]
		ns:Print(string.format("  %5.2f ms/s  %6d calls  %s", e.ms / elapsed, e.calls, e.key))
	end
	local P, M = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
	if P and P.GetAddOnMetric and M and M.RecentAverageTime then
		local ok, v = pcall(P.GetAddOnMetric, "StinkieUI", M.RecentAverageTime)
		if ok and type(v) == "number" then ns:Print(string.format("Game's own figure for Stinkie UI (recent average): %.3f ms per frame.", v)) end
	end
end

-- Run protected work now, or as soon as combat ends.
-- Optional key coalesces repeated calls in combat so combat-end runs each job once.
local combatQueue, combatKeyed = {}, {}
function ns:RunOOC(a, b)
	local key, fn
	if type(a) == "function" then fn = a else key, fn = a, b end
	if not fn then return end
	if InCombatLockdown() then
		if key ~= nil then
			if not combatKeyed[key] then combatQueue[#combatQueue + 1] = key end
			combatKeyed[key] = fn
		else
			combatQueue[#combatQueue + 1] = fn
		end
	else
		fn()
	end
end
ns:On("PLAYER_REGEN_ENABLED", function()
	if #combatQueue == 0 then return end
	local q, k = combatQueue, combatKeyed
	combatQueue, combatKeyed = {}, {}
	for i = 1, #q do
		local entry = q[i]
		local fn = type(entry) == "function" and entry or k[entry]
		if fn then
			local ok, err = pcall(fn)
			if not ok then ns.Error(err) end
		end
	end
end)

-- profile per spec: offer the spec's profile after a spec change or a login that didn't know it
ns:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(1, ns.CheckSpecProfile) end)
ns:On("PLAYER_SPECIALIZATION_CHANGED", function(_, unit) if unit == "player" then ns.CheckSpecProfile() end end)
ns:On("ACTIVE_PLAYER_SPECIALIZATION_CHANGED", function() ns.CheckSpecProfile() end)

function ns:Print(msg)
	print("|cff" .. ns.ACCENT_HEX .. "Stinkie UI|r: " .. tostring(msg))
end

-- Reloading the interface. The game can refuse an addon's reload (in combat, on WoW Forever, or
-- after a heavy setting change). The settings are already saved by then, so in combat or on a
-- refused reload we show a box whose Reload button is a SecureActionButtonTemplate running
-- "/reload" in Blizzard's secure context. If that is refused too, the player is told to type /reload.
function ns.Reload()
	if InCombatLockdown and InCombatLockdown() then
		ns:Print("Your changes are saved. Leave combat to reload, or type /reload.")
		ns:RunOOC("reloadBlocked", function() ns.ShowDialog("RELOAD_BLOCKED") end)
		return
	end
	ns.reloading = (GetTime and GetTime()) or 1
	ReloadUI()
end

ns.Dialogs.RELOAD_BLOCKED = {
	text = "Your changes are saved. Reload now to apply them?",
	button1 = RELOADUI or "Reload", button2 = "Later",
	secureReload = true,
	OnAccept = function()
		ns.reloadRetry = true
		ns.reloading = (GetTime and GetTime()) or 1
		ReloadUI()
	end,
}

function ns.OnReloadBlocked(_, addon, func)
	if addon ~= "StinkieUI" or type(func) ~= "string" or not func:find("Reload", 1, true) then return end
	if ns.reloadRetry then
		ns.reloadRetry = nil
		ns:Print("The game didn't allow the reload. Your changes are saved: type /reload to apply them.")
		return
	end
	if InCombatLockdown and InCombatLockdown() then
		ns:Print("Your changes are saved. Leave combat to reload, or type /reload.")
		ns:RunOOC("reloadBlocked", function() ns.ShowDialog("RELOAD_BLOCKED") end)
		return
	end
	ns.ShowDialog("RELOAD_BLOCKED")
end
ns:On("ADDON_ACTION_BLOCKED", ns.OnReloadBlocked)
ns:On("ADDON_ACTION_FORBIDDEN", ns.OnReloadBlocked)

-- Secret-value helpers (Midnight). Never compare, branch on, or index a secret.
local issecretvalue = issecretvalue or function() return false end
local issecrettable = issecrettable or function() return false end
local canaccesstable = canaccesstable or function() return true end
ns.issecret = issecretvalue
function ns.istable(t)
	return type(t) == "table" and not issecretvalue(t) and not issecrettable(t) and canaccesstable(t)
end
function ns.IsUsable(v)
	return not issecretvalue(v)
end

---------------------------------------------------------------------------
-- Positioning and movers
---------------------------------------------------------------------------
function ns:ApplyPoint(frame, p)
	frame:ClearAllPoints()
	frame:SetPoint(p[1], UIParent, p[1], p[2], p[3])
end

ns.ANCHORS = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }

-- Expresses a frame's current position relative to an anchor. With no anchor given, picks the
-- nearest screen edge or corner (thirds) so layouts survive resolution and aspect changes.
function ns.CalculatePoint(frame, forced)
	local cx, cy = frame:GetCenter()
	if not cx then return nil end
	local s = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	cx, cy = cx * s, cy * s
	local W, H = UIParent:GetSize()
	local fw, fh = frame:GetWidth() * s, frame:GetHeight() * s

	local hp, vp
	if forced then
		hp = forced:find("LEFT") and "LEFT" or forced:find("RIGHT") and "RIGHT" or ""
		vp = forced:find("TOP") and "TOP" or forced:find("BOTTOM") and "BOTTOM" or ""
	else
		hp = (cx < W / 3 and "LEFT") or (cx > W * 2 / 3 and "RIGHT") or ""
		vp = (cy > H * 2 / 3 and "TOP") or (cy < H / 3 and "BOTTOM") or ""
	end
	local x = (hp == "LEFT" and cx - fw / 2) or (hp == "RIGHT" and cx + fw / 2 - W) or (cx - W / 2)
	local y = (vp == "TOP" and cy + fh / 2 - H) or (vp == "BOTTOM" and cy - fh / 2) or (cy - H / 2)
	local point = vp .. hp
	if point == "" then point = "CENTER" end
	return { point, math.floor(x / s + 0.5), math.floor(y / s + 0.5) }
end

ns.movers = {}
ns.moverOrder = {}

-- frame: the thing to move. getPoint/setPoint read and write the saved table.
function ns:RegisterMover(key, frame, label, getPoint, setPoint)
	local m = ns.movers[key]
	if not m then
		m = { key = key }
		ns.movers[key] = m
		table.insert(ns.moverOrder, key)
	end
	m.frame, m.label, m.getPoint, m.setPoint = frame, label, getPoint, setPoint
	return m
end

function ns:IsMoverActive(key)
	local m = ns.movers[key]
	return m and m.frame and m.frame.SUIActive ~= false
end

-- Sets a mover's saved point and moves the frame (out of combat).
function ns:SetMoverPoint(key, p)
	local m = ns.movers[key]
	if not m then return end
	m.setPoint(p)
	ns:RunOOC(function() ns:ApplyPoint(m.frame, p) end)
	if ns.nudgePanel and ns.selectedMover == m then ns.nudgePanel:Sync() end
end

function ns:NudgeMover(key, dx, dy)
	local m = ns.movers[key]
	if not m then return end
	local p = m.getPoint()
	ns:SetMoverPoint(key, { p[1], p[2] + dx, p[3] + dy })
end

-- Re-expresses the same screen position relative to a different anchor.
function ns:SetMoverAnchor(key, anchor)
	local m = ns.movers[key]
	if not m then return end
	local p = ns.CalculatePoint(m.frame, anchor) or { anchor, 0, 0 }
	ns:SetMoverPoint(key, p)
end

local function UpdateOverlayColor(m)
	local o = m.overlay
	if not o then return end
	local a = (ns.selectedMover == m) and 0.75 or 0.4
	o.tex:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], a)
end

local function CreateNudgePanel()
	local p = CreateFrame("Frame", "StinkieUINudge", UIParent)
	p:SetSize(250, 74)
	p:SetPoint("TOP", 0, -120)
	p:SetFrameStrata("FULLSCREEN_DIALOG")
	p:EnableMouse(true)
	p:SetMovable(true)
	p:RegisterForDrag("LeftButton")
	p:SetScript("OnDragStart", p.StartMoving)
	p:SetScript("OnDragStop", p.StopMovingOrSizing)
	local bg = p:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.07, 0.07, 0.08, 0.95)

	local title = p:CreateFontString(nil, "OVERLAY")
	ns.SetFont(title, 13, "OUTLINE")
	title:SetPoint("TOPLEFT", 8, -6)
	p.title = title
	local hint = p:CreateFontString(nil, "OVERLAY")
	ns.SetFont(hint, 10)
	hint:SetTextColor(0.6, 0.6, 0.65)
	hint:SetPoint("BOTTOMLEFT", 8, 6)
	hint:SetText("Arrow keys nudge 1, Shift+arrow 10")

	local function box(label, x, idx)
		local l = p:CreateFontString(nil, "OVERLAY")
		ns.SetFont(l, 12)
		l:SetPoint("TOPLEFT", x, -30)
		l:SetText(label)
		local eb = CreateFrame("EditBox", nil, p)
		eb:SetSize(60, 18)
		eb:SetPoint("LEFT", l, "RIGHT", 6, 0)
		eb:SetAutoFocus(false)
		ns.SetFont(eb, 12)
		eb:SetJustifyH("CENTER")
		local t = eb:CreateTexture(nil, "BACKGROUND")
		t:SetAllPoints()
		t:SetColorTexture(0.15, 0.15, 0.17, 1)
		eb:SetScript("OnEnterPressed", function(self)
			local m = ns.selectedMover
			local v = tonumber(self:GetText())
			if m and v then
				local pt = m.getPoint()
				local np = { pt[1], pt[2], pt[3] }
				np[idx] = math.floor(v + 0.5)
				ns:SetMoverPoint(m.key, np)
			end
			self:ClearFocus()
			p:Sync()
		end)
		eb:SetScript("OnEscapePressed", function(self) self:ClearFocus(); p:Sync() end)
		return eb
	end
	p.x = box("X", 8, 2)
	p.y = box("Y", 100, 3)
	local anchor = p:CreateFontString(nil, "OVERLAY")
	ns.SetFont(anchor, 11)
	anchor:SetTextColor(0.7, 0.7, 0.75)
	anchor:SetPoint("TOPRIGHT", -8, -8)
	p.anchor = anchor

	function p:Sync()
		local m = ns.selectedMover
		if not m then self:Hide() return end
		local pt = m.getPoint()
		self.title:SetText(m.label)
		self.anchor:SetText(pt[1])
		if not self.x:HasFocus() then self.x:SetText(pt[2]) end
		if not self.y:HasFocus() then self.y:SetText(pt[3]) end
	end

	-- arrow-key nudging while unlocked
	p:EnableKeyboard(true)
	p:SetScript("OnKeyDown", function(self, key)
		local m = ns.selectedMover
		local step = IsShiftKeyDown() and 10 or 1
		local dx, dy = 0, 0
		if key == "UP" then dy = step elseif key == "DOWN" then dy = -step
		elseif key == "LEFT" then dx = -step elseif key == "RIGHT" then dx = step end
		if m and (dx ~= 0 or dy ~= 0) and not InCombatLockdown() then
			self:SetPropagateKeyboardInput(false)
			ns:NudgeMover(m.key, dx, dy)
		elseif not InCombatLockdown() then
			self:SetPropagateKeyboardInput(true)
		end
	end)
	p:Hide()
	return p
end

-- Maps each mover key to its Options leaf page (used when right-clicking an unlocked box).
ns.MOVER_PAGE = {
	player = "Unit Frames > Player",
	target = "Unit Frames > Target",
	targettarget = "Unit Frames > Target of Target",
	focus = "Unit Frames > Focus",
	pet = "Unit Frames > Pet",
	playerCastbar = "Unit Frames > Castbars",
	targetCastbar = "Unit Frames > Castbars",
	focusCastbar = "Unit Frames > Castbars",
	party = "Unit Frames > Party",
	partyTargets = "Unit Frames > Party Targets",
	raid = "Unit Frames > Raid Frames",
	bossFrames = "Unit Frames > Boss Frames",
	classPower = "Unit Frames > Class Resource",
	combatIcon = "Quality of Life > Combat Indicator",
	combatText = "Quality of Life > Combat Indicator",
	arena = "PvP > Arena Frames",
	arenaCastbars = "PvP > Arena Frames",
	healerCC = "PvP > PvP Assist",
	precog = "PvP > PvP Assist",
	enemyKicks = "PvP > PvP Assist",
	bgEnemies = "PvP > Battleground Frames",
	bgAllies = "PvP > Battleground Frames",
	bgScore = "PvP > BG Score",
	bgCapture = "PvP > BG Score",
	bgGhost = "PvP > BG Score",
	arenaInfo = "PvP > BG Score",
	flagCap = "PvP > BG Score",
	bgTimers = "PvP > BG Timers",
	blitzMap = "PvP > Blitz Map",
	queueInfo = "PvP > Queue Time & MMR",
	toasts = "Interface > Window Skins",
	queueEye = "PvP > Queue Time & MMR",
	pvpRatings = "PvP > Queue Time & MMR",
	cdbar1 = "Interface > Cooldowns",
	cdbar2 = "Interface > Cooldowns",
	tooltip = "Interface > Tooltip",
	questText = "Interface > Objectives",
	gcdHistory = "Quality of Life > GCD History & APM",
	apm = "Quality of Life > GCD History & APM",
	mplusTeleport = "PvE > Mythic+",
	mplusTimer = "PvE > Mythic+",
	utilityBar = "PvE > Utility Bar",
	battleRes = "PvE > Battle Res",
	missingPet = "Quality of Life > Reminders",
	missingBuffs = "Quality of Life > Reminders",
	soulstoneRaid = "Quality of Life > Reminders",
	consumables = "Quality of Life > Reminders",
	loadoutReminder = "Quality of Life > Reminders",
	pvpTrinket = "Quality of Life > Reminders",
}

local function MoverDefaultPoint(key)
	local d = ns.defaults
	local u = d.units
	if u and u[key] and u[key].point then return u[key].point end
	local cb = key:match("^(.-)Castbar$")
	if cb and u and u[cb] and u[cb].castbar and u[cb].castbar.point then return u[cb].castbar.point end
	local direct = {
		party = d.party.point, partyTargets = d.partyTargets.point, raid = d.raid.point,
		bossFrames = d.bossFrames.point, classPower = d.classPower.point,
		combatIcon = d.combat.point, combatText = d.combat.textPoint,
		arena = d.arena.point, arenaCastbars = d.arena.castbar.point, healerCC = d.arenaAssist.healerPoint,
		precog = d.arenaAssist.precogPoint, enemyKicks = d.arenaAssist.kickPoint,
		bgEnemies = d.bgEnemies.point, bgAllies = d.bgAllies.point,
		bgScore = d.bgWidgets.scorePoint, bgCapture = d.bgWidgets.capturePoint,
		bgGhost = d.bgWidgets.ghostPoint, arenaInfo = d.bgWidgets.arenaPoint,
		flagCap = d.flagCap.point, bgTimers = d.bgTimers.point, blitzMap = d.blitzMap.point,
		queueInfo = d.queueInfo.point, queueEye = d.queueInfo.eyePoint,
		pvpRatings = d.queueInfo.ratings.point,
		cdbar1 = d.cooldowns.bars[1].point, cdbar2 = d.cooldowns.bars[2].point,
		tooltip = d.tooltip.point, questText = d.objectives.questText.point,
		toasts = d.skins.toastPoint,
		gcdHistory = d.misc.gcd.point, apm = d.misc.apm.point,
		mplusTeleport = d.misc.mplusTeleport.point,
		mplusTimer = d.misc.mplusTimer.point,
		utilityBar = d.misc.utilityBar.point,
		battleRes = d.misc.battleRes.point,
		missingPet = d.misc.reminders.missingPetPoint,
		missingBuffs = d.misc.reminders.missingBuffsPoint,
		soulstoneRaid = d.misc.reminders.soulstonePoint,
		consumables = d.misc.reminders.consumablesPoint,
		loadoutReminder = d.misc.reminders.loadoutPoint,
		pvpTrinket = d.misc.reminders.pvpTrinketPoint,
	}
	return direct[key]
end

-- Centers a mover horizontally ("X") or vertically ("Y") on screen.
function ns:CenterMover(key, axis)
	local m = ns.movers[key]
	if not m then return end
	local pt = m.getPoint()
	local cx, cy = m.frame:GetCenter()
	local ux, uy = UIParent:GetCenter()
	local uScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
	local fScale = (m.frame.GetEffectiveScale and m.frame:GetEffectiveScale()) or uScale
	local ratio = (uScale > 0 and fScale > 0) and (fScale / uScale) or 1
	local curX = (cx and ux) and math.floor(cx - ux / ratio + 0.5) or (pt and pt[2] or 0)
	local curY = (cy and uy) and math.floor(cy - uy / ratio + 0.5) or (pt and pt[3] or 0)
	if axis == "X" then
		ns:SetMoverPoint(key, { "CENTER", 0, curY })
	else
		ns:SetMoverPoint(key, { "CENTER", curX, 0 })
	end
end

function ns:ResetMover(key)
	local def = MoverDefaultPoint(key)
	if not def then return false end
	ns:SetMoverPoint(key, { def[1], def[2], def[3] })
	return true
end

-- Alignment grid & center crosshair shown on demand while unlocking/previewing frames.
local function BuildGrid()
	local g = CreateFrame("Frame", "StinkieUI_Grid", UIParent)
	g:SetAllPoints()
	g:SetFrameStrata("BACKGROUND")
	g:EnableMouse(false)
	g.lines = {}
	function g:Draw()
		for _, l in ipairs(self.lines) do l:Hide() end
		local w = UIParent:GetWidth() or 1920
		local h = UIParent:GetHeight() or 1080
		local step = 64
		local idx = 0
		local function line(vertical, pos, center)
			idx = idx + 1
			local t = self.lines[idx]
			if not t then
				t = self:CreateTexture(nil, "OVERLAY")
				self.lines[idx] = t
			end
			t:ClearAllPoints()
			if center then
				t:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.65)
			else
				t:SetColorTexture(1, 1, 1, 0.14)
			end
			if vertical then
				t:SetSize(center and 2 or 1, h)
				t:SetPoint("CENTER", self, "CENTER", pos, 0)
			else
				t:SetSize(w, center and 2 or 1)
				t:SetPoint("CENTER", self, "CENTER", 0, pos)
			end
			t:Show()
		end
		line(true, 0, true)
		line(false, 0, true)
		for x = step, math.floor(w / 2), step do
			line(true, x, false)
			line(true, -x, false)
		end
		for y = step, math.floor(h / 2), step do
			line(false, y, false)
			line(false, -y, false)
		end
	end
	g:Hide()
	ns.alignGrid = g
	return g
end

function ns.SetAlignmentGrid(on)
	ns.gridShown = on and true or false
	local g = ns.alignGrid or BuildGrid()
	if ns.gridShown then
		g:Draw()
		g:Show()
	else
		g:Hide()
	end
	if ns.moverBar and ns.moverBar.Sync then ns.moverBar:Sync() end
end

-- Floating top bar shown while frames are unlocked or Preview Mode is active.
local function CreateMoverBar()
	local b = CreateFrame("Frame", "StinkieUI_MoverBar", UIParent)
	b:SetSize(596, 36)
	b:SetPoint("TOP", UIParent, "TOP", 0, -16)
	b:SetFrameStrata("FULLSCREEN_DIALOG")
	b:SetClampedToScreen(true)
	b:EnableMouse(true)
	b:SetMovable(true)
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", b.StartMoving)
	b:SetScript("OnDragStop", b.StopMovingOrSizing)
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(ns.BRAND.plumDark[1], ns.BRAND.plumDark[2], ns.BRAND.plumDark[3], 0.96)
	if ns.CreateBackdrop then ns.CreateBackdrop(b, 0) end

	local title = b:CreateFontString(nil, "OVERLAY")
	ns.SetFont(title, 12, "OUTLINE")
	title:SetPoint("LEFT", 10, 0)
	title:SetTextColor(ns.BRAND.cream[1], ns.BRAND.cream[2], ns.BRAND.cream[3])
	b.title = title

	local function BarBtn(label, w, x, onClick, accent)
		local btn = CreateFrame("Button", nil, b)
		btn:SetSize(w, 22)
		btn:SetPoint("LEFT", b, "LEFT", x, 0)
		btn.bg = btn:CreateTexture(nil, "BACKGROUND")
		btn.bg:SetAllPoints()
		btn.accent = accent
		btn.bg:SetColorTexture(accent and ns.ACCENT[1] * 0.45 or 0.14, accent and ns.ACCENT[2] * 0.45 or 0.12, accent and ns.ACCENT[3] * 0.45 or 0.10, 1)
		if ns.CreateBackdrop then ns.CreateBackdrop(btn, 0) end
		btn.text = btn:CreateFontString(nil, "OVERLAY")
		ns.SetFont(btn.text, 11, "OUTLINE")
		btn.text:SetPoint("CENTER")
		btn.text:SetText(label)
		btn:SetScript("OnEnter", function(self) self.text:SetTextColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3]) end)
		btn:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 1, 1) end)
		btn:SetScript("OnClick", onClick)
		return btn
	end

	b.doneBtn = BarBtn("Done / Lock", 86, 134, function() ns:SetLocked(true) end, true)
	b.revertBtn = BarBtn("Revert", 64, 226, function() ns:RevertPreview() end)
	b.revertBtn.bg:SetColorTexture(0.36, 0.13, 0.12, 1)
	if ns.SetBorderColor then ns.SetBorderColor(b.revertBtn, 0.85, 0.30, 0.25, 1) end
	b.revertBtn:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Revert Preview Changes", ns.BRAND.cream[1], ns.BRAND.cream[2], ns.BRAND.cream[3])
		GameTooltip:AddLine("Put every moved frame back where it was before Preview Mode and exit Preview.", 0.88, 0.86, 0.80, true)
		GameTooltip:Show()
	end)
	b.revertBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
	b.gridBtn = BarBtn("Grid", 54, 226, function() ns.SetAlignmentGrid(not ns.gridShown) end)
	b.centerXBtn = BarBtn("Center X", 68, 286, function()
		if ns.selectedMover then ns:CenterMover(ns.selectedMover.key, "X") else ns:Print("Click a box first to center it.") end
	end)
	b.centerYBtn = BarBtn("Center Y", 68, 360, function()
		if ns.selectedMover then ns:CenterMover(ns.selectedMover.key, "Y") else ns:Print("Click a box first to center it.") end
	end)
	b.resetBtn = BarBtn("Reset Box", 72, 434, function()
		if ns.selectedMover then ns:ResetMover(ns.selectedMover.key) else ns:Print("Click a box first to reset its position.") end
	end)
	b.optsBtn = BarBtn("Options", 74, 512, function()
		local page = ns.selectedMover and ns.MOVER_PAGE[ns.selectedMover.key]
		if page and ns.OpenOptionsPage then ns.OpenOptionsPage(page) else ns:ToggleOptions() end
	end)

	function b:Sync()
		local isPrev = ns.previewMode and true or false
		self.title:SetText(isPrev and "|cffbfcc29PREVIEW|r MODE" or "|cffbfcc29LAYOUT|r MODE")
		self.revertBtn:SetShown(isPrev)
		local shift = isPrev and 70 or 0
		self:SetWidth(596 + shift)
		self.gridBtn:ClearAllPoints(); self.gridBtn:SetPoint("LEFT", self, "LEFT", 226 + shift, 0)
		self.centerXBtn:ClearAllPoints(); self.centerXBtn:SetPoint("LEFT", self, "LEFT", 286 + shift, 0)
		self.centerYBtn:ClearAllPoints(); self.centerYBtn:SetPoint("LEFT", self, "LEFT", 360 + shift, 0)
		self.resetBtn:ClearAllPoints(); self.resetBtn:SetPoint("LEFT", self, "LEFT", 434 + shift, 0)
		self.optsBtn:ClearAllPoints(); self.optsBtn:SetPoint("LEFT", self, "LEFT", 512 + shift, 0)
		if ns.gridShown then
			self.gridBtn.bg:SetColorTexture(ns.BRAND.plum[1], ns.BRAND.plum[2], ns.BRAND.plum[3], 1)
		else
			self.gridBtn.bg:SetColorTexture(0.14, 0.12, 0.10, 1)
		end
		local hasSel = ns.selectedMover ~= nil
		local a = hasSel and 1 or 0.45
		self.centerXBtn:SetAlpha(a)
		self.centerYBtn:SetAlpha(a)
		self.resetBtn:SetAlpha(a)
	end

	b:Hide()
	ns.moverBar = b
	return b
end

function ns:SelectMover(m)
	local old = ns.selectedMover
	ns.selectedMover = m
	if old then UpdateOverlayColor(old) end
	if m then UpdateOverlayColor(m) end
	ns.nudgePanel = ns.nudgePanel or CreateNudgePanel()
	if m then
		ns.nudgePanel:Show()
		ns.nudgePanel:Sync()
	else
		ns.nudgePanel:Hide()
	end
	if ns.moverBar and ns.moverBar.Sync then ns.moverBar:Sync() end
end

local function CreateOverlay(m)
	local o = CreateFrame("Frame", nil, UIParent)
	o:SetFrameStrata("DIALOG")
	o:EnableMouse(true)
	o:RegisterForDrag("LeftButton")
	local tex = o:CreateTexture(nil, "BACKGROUND")
	tex:SetAllPoints()
	o.tex = tex
	local label = o:CreateFontString(nil, "OVERLAY")
	ns.SetFont(label, 11, "OUTLINE")
	label:SetPoint("CENTER")
	o.label = label
	o:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(m.label, ns.BRAND.cream[1], ns.BRAND.cream[2], ns.BRAND.cream[3])
		GameTooltip:AddLine("Drag: move  ·  Click: select for arrow keys / Center", 0.9, 0.88, 0.82)
		if ns.MOVER_PAGE[m.key] then
			GameTooltip:AddLine("Right-click: open " .. ns.MOVER_PAGE[m.key], ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])
		end
		GameTooltip:Show()
	end)
	o:SetScript("OnLeave", function() GameTooltip:Hide() end)
	o:SetScript("OnDragStart", function()
		if InCombatLockdown() then return end
		ns:SelectMover(m)
		m.frame:SetMovable(true)
		m.frame:StartMoving()
	end)
	o:SetScript("OnDragStop", function()
		local function finish()
			m.frame:StopMovingOrSizing()
			local p = ns.CalculatePoint(m.frame)
			if p then ns:SetMoverPoint(m.key, p) end
		end
		if InCombatLockdown() and m.frame.IsProtected and m.frame:IsProtected() then
			ns:RunOOC("dragStop_" .. m.key, finish)
		else
			finish()
		end
	end)
	o:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then ns:SelectMover(m) end
	end)
	o:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then
			local page = ns.MOVER_PAGE[m.key]
			if page and ns.OpenOptionsPage then ns.OpenOptionsPage(page) else ns:ToggleOptions() end
		end
	end)
	m.overlay = o
	return o
end

-- Modules that have a test mode not already driven by ns.lockCallbacks.
local PREVIEW_MODS = {
	{ id = "bgScore", key = "BGWidgets" },
	{ id = "flagCap", key = "FlagCap" },
	{ id = "bgTimers", key = "BGTimers" },
	{ id = "blitzMap", key = "BlitzMap" },
	{ id = "queueInfo", key = "QueueInfo" },
}

local function ApplyExtraPreviews(on)
	for _, entry in ipairs(PREVIEW_MODS) do
		local mod = ns[entry.key]
		if mod and mod.SetTestMode and (not ns.Modules or ns.Modules.Loaded(entry.id)) then
			local ok, err = pcall(mod.SetTestMode, mod, on)
			if not ok then ns.Error(err) end
		end
	end
end

function ns:SetLocked(locked, silent)
	if not locked and InCombatLockdown() then
		ns:Print("Can't unlock in combat.")
		return
	end
	if locked and ns.previewMode then
		ns.previewMode = false
		ns.previewSnapshot = nil
		ApplyExtraPreviews(false)
	elseif locked then
		ns.previewSnapshot = nil
	end
	ns.unlocked = not locked
	for _, key in ipairs(ns.moverOrder) do
		local m = ns.movers[key]
		if ns:IsMoverActive(key) then
			local o = m.overlay or CreateOverlay(m)
			if locked then
				o:Hide()
			else
				o:ClearAllPoints()
				o:SetAllPoints(m.frame)
				o.label:SetText(m.label)
				UpdateOverlayColor(m)
				o:Show()
			end
		elseif m.overlay then
			m.overlay:Hide()
		end
	end
	if locked then
		ns:SelectMover(nil)
		if ns.gridShown then ns.SetAlignmentGrid(false) end
		if ns.moverBar then ns.moverBar:Hide() end
	else
		local bar = ns.moverBar or CreateMoverBar()
		bar:Sync()
		bar:Show()
	end
	for _, fn in ipairs(ns.lockCallbacks) do fn(not locked) end
	if not locked and not silent then ns:Print("Unlocked. Drag boxes or click one and use arrow keys. /stinkie lock when done.") end
end

local function SnapshotMovers()
	local snap = {}
	for _, key in ipairs(ns.moverOrder) do
		local m = ns.movers[key]
		if m and m.getPoint then
			local pt = m.getPoint()
			if type(pt) == "table" then
				snap[key] = { pt[1], pt[2], pt[3] }
			end
		end
	end
	return snap
end

function ns:RevertPreview()
	local snap = ns.previewSnapshot
	if type(snap) == "table" then
		for _, key in ipairs(ns.moverOrder) do
			local orig = snap[key]
			local m = ns.movers[key]
			if orig and m and m.getPoint then
				local cur = m.getPoint()
				if not cur or cur[1] ~= orig[1] or cur[2] ~= orig[2] or cur[3] ~= orig[3] then
					ns:SetMoverPoint(key, { orig[1], orig[2], orig[3] })
				end
			end
		end
	end
	ns.previewSnapshot = nil
	ns:SetLocked(true, true)
	ns:Print("Preview changes reverted.")
end

function ns:SetPreviewMode(on)
	on = on and true or false
	if on and InCombatLockdown() then
		ns:Print("Can't preview in combat.")
		return
	end
	if on then
		ns.previewSnapshot = SnapshotMovers()
	else
		ns.previewSnapshot = nil
	end
	ns.previewMode = on
	ApplyExtraPreviews(on)
	ns:SetLocked(not on, true)
	if on then
		ns:Print("Preview mode on. Drag any box or click one and use arrow keys. Click Done / Lock to keep or Revert to undo.")
	end
end
ns.lockCallbacks = {}
ns:On("PLAYER_REGEN_DISABLED", function()
	if ns.unlocked then ns:SetLocked(true) end
end)

---------------------------------------------------------------------------
-- Hiding Blizzard frames (12.x: unregister, hide, and keep them hidden)
---------------------------------------------------------------------------
local function KillBlizzard(frame)
	if type(frame) == "string" then frame = _G[frame] end
	if not frame then return end
	frame:UnregisterAllEvents()
	if frame.SetRolesets then
		frame:SetRolesets("alwaysBlocked")
	else
		frame:Hide()
	end
	for _, key in ipairs({ "healthBar", "healthbar", "HealthBar", "manabar", "ManaBar", "spellbar", "castBar", "CastingBarFrame", "BuffFrame", "AurasFrame", "DebuffFrame", "totFrame", "petFrame", "PetFrame" }) do
		local child = frame[key]
		if type(child) == "table" and child.UnregisterAllEvents then child:UnregisterAllEvents() end
	end
end
ns.KillBlizzard = KillBlizzard

function ns:HideBlizzardCastbar(which)
	local bar = which == "player" and PlayerCastingBarFrame
		or which == "target" and TargetFrameSpellBar
		or which == "focus" and FocusFrameSpellBar
	if bar then
		bar:UnregisterAllEvents()
		if which == "player" then
			-- PlayerCastingBarFrame is an Edit Mode system frame: never Hide() it directly.
			bar:SetAlpha(0)
		else
			bar:Hide()
		end
	end
	if which == "player" and PetCastingBarFrame then
		PetCastingBarFrame:UnregisterAllEvents()
		PetCastingBarFrame:Hide()
	end
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------
ns.modules = {}
function ns:RegisterModule(name, mod)
	ns.modules[name] = mod
	mod.SUIName = name
	table.insert(ns.modules, mod)
end

ns:On("ADDON_LOADED", function(_, name)
	if name ~= addonName then return end
	ns.freshInstall = StinkieUIDB == nil -- first time on this account: the module picker opens
	local db = LoadStore()
	ns.db = db
	WarmBundledFonts(true)
	-- Floating combat text and world names read these once while the world loads, so this
	-- has to happen here (before PLAYER_LOGIN) and takes a relog to change. Part of Game Fonts.
	if not ns.Modules.Loads("gameFonts") then return end
	if db.combatTextFont then
		local path = ns.GetFontPath()
		ns.damageFontReady = ns.FontLoads(path) -- /stinkie dmg reports this: a cold login can refuse it
		DAMAGE_TEXT_FONT = path
	end
	if db.worldNameFont then
		local path = ns.GetFontPath()
		ns.FontLoads(path)
		UNIT_NAME_FONT = path
		if _G.UNIT_NAME_FONT_ROMAN ~= nil then UNIT_NAME_FONT_ROMAN = path end
		if _G.NAMEPLATE_FONT ~= nil then NAMEPLATE_FONT = path end
	end
end)

-- Share the bundled font with other addons that use LibSharedMedia, and offer theirs here.
local function HookSharedMedia()
	local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
	if not LSM then return end
	for _, f in ipairs(ns.FONTS) do
		if type(f[2]) == "string" and f[2]:find("StinkieUI\\Media\\", 1, true) then
			LSM:Register("font", f[1], f[2])
		end
	end
	local known = {}
	for _, f in ipairs(ns.FONTS) do known[f[1]] = true end
	for _, fontName in ipairs(LSM:List("font")) do
		if not known[fontName] then
			table.insert(ns.FONTS, { fontName, LSM:Fetch("font", fontName) })
			known[fontName] = true
		end
	end
end

local fontPassesDone = false
local function ScheduleFontPasses()
	if not fontPassesDone then
		fontPassesDone = true
		C_Timer.After(0.5, function() RetryFonts(false) end)
		C_Timer.After(3, function() RetryFonts(false) end)
		C_Timer.After(10, function() RetryFonts(true) end)
		StaggerWarmUnusedFonts()
	elseif next(fontFailed) then
		C_Timer.After(0.5, function() RetryFonts(false) end)
	end
end
ns:On("PLAYER_ENTERING_WORLD", ScheduleFontPasses)
ns:On("UI_SCALE_CHANGED", function() C_Timer.After(0, function() RetryFonts(false, true) end) end)
ns:On("DISPLAY_SIZE_CHANGED", function() C_Timer.After(0, function() RetryFonts(false, true) end) end)

ns:On("PLAYER_LOGIN", function()
	pcall(HookSharedMedia)
	WarmBundledFonts(true)
	-- which modules load this session, and settings to put back for any that are off
	local ok, err = pcall(ns.Modules.OnLogin)
	if not ok then ns.Error(err) end
	for _, mod in ipairs(ns.modules) do
		if mod.Init and ns.Modules.FileLoaded(mod.SUIName) then
			local ok, err = pcall(mod.Init, mod)
			if not ok then ns.Error(err) end
		end
	end
end)

-- Which part of a name to show: "first", "last", anything else keeps it whole. "Stormwind Guard"
-- -> "Stormwind" / "Guard". A title after a comma isn't part of the name ("Thrall, Warchief of the
-- Horde" -> "Thrall"). A hidden (secret) name can't be read, so it's returned whole. Spaces are
-- matched literally: %s can take a byte of an accented letter for a space.
-- The first n characters of a string (whole characters, not bytes), and whether anything was cut.
function ns.Utf8Head(str, n)
	local count, i, len = 0, 1, #str
	while i <= len do
		local b = str:byte(i)
		local size = b < 0x80 and 1 or b < 0xE0 and 2 or b < 0xF0 and 3 or 4
		count = count + 1
		if count > n then return str:sub(1, i - 1), true end
		i = i + size
	end
	return str, false
end

function ns.ShortenName(name, format)
	if format ~= "first" and format ~= "last" then return name end
	if ns.issecret(name) or type(name) ~= "string" then return name end
	local beforeComma = name:match("^[^,]+") or name
	if format == "first" then return beforeComma:match("^ *([^ ]+)") or name end
	return beforeComma:match("([^ ]+) *$") or name
end

-- A unit's name for display. WoW Forever characters have surnames: its UnitName hands back the
-- surname where retail has the realm, so "Both" joins them with the game's own separator. Everything
-- else (NPCs, and retail) has one name to split into words. A hidden name is left whole.
function ns.UnitDisplayName(unit, format)
	local name, surname = UnitName(unit)
	if ns.IS_FOREVER and not ns.issecret(name) and not ns.issecret(surname) and surname and surname ~= "" then
		if format == "first" then return name end
		if format == "last" then return surname end
		local c = Constants and Constants.CharacterNameSeparatorConsts
		return name .. (c and c.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. surname
	end
	return ns.ShortenName(name, format)
end

-- Re-apply sizes, fonts, colors and positions after an options change.
function ns:Refresh()
	ns:RunOOC("coreRefresh", function()
		for _, mod in ipairs(ns.modules) do
			if mod.Refresh and ns.Modules.FileLoaded(mod.SUIName) then
				local ok, err = pcall(mod.Refresh, mod)
				if not ok then ns.Error(err) end
			end
		end
		if ns.unlocked then ns:SetLocked(false, true) end
	end)
end

-- New files load only after a full game restart, not a /reload. Until then their code is
-- missing, so anything core reaches into them for is guarded.
local function NeedsRestart() ns:Print("Restart the game (not just /reload) to finish updating Stinkie UI.") end
ns.NeedsRestart = NeedsRestart

SLASH_STINKIERELOAD1 = "/rl"
SlashCmdList.STINKIERELOAD = function() ns.Reload() end

---------------------------------------------------------------------------
-- /stinkie taint: which values in Blizzard's own tables Stinkie UI wrote (the game marks each one
-- with who wrote it). Blizzard code that reads one of them runs as Stinkie UI from then on, which
-- is what "blocked" and "tainted by StinkieUI" errors mean. Read-only: it only looks.
---------------------------------------------------------------------------
local TAINT_ROOTS = { "WorldMapFrame", "QuestMapFrame", "ObjectiveTrackerFrame", "ObjectiveTrackerManager",
	"EditModeManagerFrame", "UIParentPanelManager", "UIPanelWindows", "UISpecialFrames", "GameTooltip", "UIErrorsFrame",
	"FADEFRAMES", "FLASHFRAMES", "ChatFrame1", "ChatFrame2", "ChatFrame1Tab", "ChatFrame2Tab", "GeneralDockManager", "EventRegistry" }
local OWN_KEY = { "^SUI", "^StinkieUI", "^STINKIEUI", "^SLASH_STINKIEUI" }

local function OwnKey(k)
	if type(k) ~= "string" then return false end
	for _, p in ipairs(OWN_KEY) do if k:find(p) then return true end end
	return false
end

function ns.TaintScan(maxDepth, budget)
	local check = _G.issecurevariable
	if not check then return nil, "this client has no issecurevariable" end
	local found, own, seen, left = {}, 0, {}, budget or 300000
	local addon = "StinkieUI"
	local function walk(t, path, depth)
		if ns.issecret(t) or seen[t] or left <= 0 then return end
		if t.IsForbidden then
			local okF, forb = pcall(t.IsForbidden, t)
			if okF and forb then return end
		end
		seen[t] = true
		pcall(function()
			for k, v in pairs(t) do
				left = left - 1
				if left <= 0 then return end
				if not ns.issecret(k) then
					local kt = type(k)
					if kt == "string" or kt == "number" then
						local ok, secure, who = pcall(check, t, k)
						if ok and not secure and who == addon then
							if OwnKey(k) then own = own + 1 else found[#found + 1] = path .. "." .. tostring(k) end
						end
						if not ns.issecret(v) and type(v) == "table" and depth < maxDepth and not OwnKey(k) then
							walk(v, path .. "." .. tostring(k), depth + 1)
						end
					end
				end
			end
		end)
	end
	for _, name in ipairs(TAINT_ROOTS) do
		local t = rawget(_G, name)
		if type(t) == "table" then walk(t, name, 1) end
	end
	-- Blizzard globals (ours have our own names)
	for k in pairs(_G) do
		if type(k) == "string" and not OwnKey(k) then
			local ok, secure, who = pcall(check, k)
			if ok and not secure and who == addon then found[#found + 1] = "_G." .. k end
		end
	end
	table.sort(found)
	return found, own
end

function ns.PrintTaint()
	local found, own = ns.TaintScan(4)
	if not found then ns:Print("Taint check: " .. tostring(own)) return end
	if #found == 0 then
		ns:Print(("Taint check: nothing of Blizzard's is marked as written by Stinkie UI (%d of our own markers, harmless)."):format(own))
		return
	end
	ns:Print(("Taint check: %d Blizzard values written by Stinkie UI. Paste these to Stinkie:"):format(#found))
	for i = 1, math.min(#found, 30) do print("  " .. found[i]) end
	if #found > 30 then print(("  ... and %d more"):format(#found - 30)) end
end

SLASH_STINKIEUI1 = "/stinkie"
SLASH_STINKIEUI2 = "/sui"
SLASH_STINKIEUI3 = "/st"
SlashCmdList.STINKIEUI = function(msg)
	local raw = strtrim(msg or "")
	msg = strlower(raw)
	-- a debug command for a module that's off says so instead of poking at frames it never made
	local needs = { quest = "questArrow", map = "blitzMap", tooltip = "tooltip", dmg = "damageText", plates = "nameplates",
		auras = "nameplates", party = "party", flags = "flagCap", ["flags reset"] = "flagCap", timers = "bgTimers", score = "matchHistory" }
	if needs[msg] and not ns.Modules.Loaded(needs[msg]) then
		ns:Print(ns.Modules.byId[needs[msg]].name .. " is off. Turn it on in /stinkie modules.")
		return
	end
	if msg == "way" or msg:sub(1, 4) == "way " then
		if ns.Modules.Loaded("questArrow") and ns.QuestArrow and ns.QuestArrow.SetWaypoint then
			ns.QuestArrow.SetWaypoint(raw:sub(5))
		else
			ns:Print("Quest Marker is off. Turn it on in /stinkie modules.")
		end
	elseif msg == "modules" then
		ns.Modules.Open("list")
	elseif msg == "report" then
		if ns.Report then ns.Report.Show() else ns.NeedsRestart() end
	elseif msg == "errors" or msg == "e" or msg == "bugs" then
		if ns.Errors then ns.Errors.Toggle() else ns.NeedsRestart() end
	elseif msg == "setup" then
		ns.Modules.Open("picker")
	elseif msg == "unlock" or msg == "move" then
		ns:SetLocked(false)
	elseif msg == "lock" then
		ns:SetLocked(true)
	elseif msg == "preview" then
		ns:SetPreviewMode(not ns.previewMode)
	elseif msg == "fontcheck" then
		ns:FontCheck()
	elseif msg == "quest" then
		ns.QuestArrow.Debug()
	elseif msg == "party" then
		if ns.Party and ns.Party.Debug then ns.Party.Debug() end
	elseif msg == "map" then
		ns.BlitzMap.Debug()
	elseif msg == "tooltip" then
		ns.Tooltip.Debug()
	elseif msg == "lfg" then
		if ns.Tooltip and ns.Tooltip.DebugLFG then ns.Tooltip.DebugLFG() end
	elseif msg == "tp" then
		if ns.MPlusTeleport and ns.MPlusTeleport.Debug then ns.MPlusTeleport.Debug() end
	elseif msg == "combatlog" then
		if ns.CombatLog and ns.CombatLog.Debug then ns.CombatLog.Debug() end
	elseif msg == "taint" then
		ns.PrintTaint()
	elseif msg == "dmg" then
		if ns.DamageText then ns.DamageText.Print() end
	elseif msg == "cpu" then
		if ns.profile.on then ns.StopProfile() else ns.StartProfile(30) end
	elseif msg == "plates" then
		if ns.Nameplates and ns.Nameplates.PrintStacking then ns.Nameplates.PrintStacking() end
	elseif msg == "auras" then
		if ns.Nameplates and ns.Nameplates.DebugTarget then ns.Nameplates.DebugTarget() end
		if ns.DebugDispel then ns.DebugDispel() end
	elseif msg == "dispel" then
		if ns.DebugDispel then ns.DebugDispel() end
	elseif msg == "flags" then
		if ns.FlagCap then ns.FlagCap.Debug() end
	elseif msg == "flags reset" then
		if ns.FlagCap then ns.FlagCap.ResetLearned() end
	elseif msg == "timers" then
		if ns.BGTimers then ns.BGTimers.Debug() end
	elseif msg == "score" then
		if ns.MatchRecorder and ns.MatchRecorder.DebugScore then ns.MatchRecorder.DebugScore() end
	elseif msg == "recap" then
		if ns.MatchRecorder and ns.MatchRecorder.DebugRecap then ns.MatchRecorder.DebugRecap() end
	elseif msg == "history" or msg == "mh" or msg == "m" then
		if ns.MatchRecorder then ns.MatchRecorder.Open() end
	elseif msg == "reset" then
		ns:ResetProfile()
		ns.Reload()
	else
		ns:ToggleOptions()
	end
end

---------------------------------------------------------------------------
-- Stinkie UI Minimap Button (core: stays available even if Minimap styling is off)
---------------------------------------------------------------------------
local MB = {}
ns.MinimapButton = MB

function MB.IsSquare()
	local fn = rawget(_G, "GetMinimapShape")
	if type(fn) == "function" then
		local ok, shape = pcall(fn)
		if ok and shape == "SQUARE" then return true end
	end
	return false
end

-- Computes the (x, y) offset from Minimap's center for a given angle in degrees.
-- On a square minimap the button hugs the flat edges and corners cleanly.
function MB.OffsetFor(angle, mapW, mapH, square)
	local rad = math.rad(angle or 225)
	local cos, sin = math.cos(rad), math.sin(rad)
	local rx = (mapW or 140) / 2 + 8
	local ry = (mapH or 140) / 2 + 8
	if square then
		local m = math.max(math.abs(cos), math.abs(sin))
		if m > 0 then
			return (cos / m) * rx, (sin / m) * ry
		end
	end
	return cos * rx, sin * ry
end

function MB.Place()
	local btn = MB.button
	if not (btn and Minimap) then return end
	local c = ns.db and ns.db.minimapButton or ns.defaults.minimapButton
	local sz = c.size or 30
	btn:SetSize(sz, sz)
	local w = Minimap.GetWidth and Minimap:GetWidth() or 140
	local h = Minimap.GetHeight and Minimap:GetHeight() or 140
	if w <= 0 then w = 140 end
	if h <= 0 then h = 140 end
	local x, y = MB.OffsetFor(c.angle or 225, w, h, MB.IsSquare())
	btn:ClearAllPoints()
	btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function OpenHistory(tab)
	if ns.MatchRecorder and ns.MatchRecorder.Open then
		if ns.Modules and ns.Modules.Loaded and not ns.Modules.Loaded("matchHistory") then
			ns:Print("Match History is off. Turn it on in /stinkie modules.")
			return
		end
		ns.MatchRecorder.Open(tab)
	end
end

function MB.Create()
	if MB.button or not Minimap then return MB.button end
	local btn = CreateFrame("Button", "StinkieUI_MinimapButton", Minimap)
	btn:SetFrameStrata("MEDIUM")
	btn:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 10)
	btn:SetClampedToScreen(true)
	btn:EnableMouse(true)
	btn:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
	btn:RegisterForDrag("LeftButton")

	local mask = btn:CreateMaskTexture()
	mask:SetAllPoints()
	mask:SetTexture([[Interface\CharacterFrame\TempPortraitAlphaMask]], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	btn.mask = mask

	btn.bg = btn:CreateTexture(nil, "BACKGROUND")
	btn.bg:SetAllPoints()
	btn.bg:SetColorTexture(ns.BRAND.plumDark[1], ns.BRAND.plumDark[2], ns.BRAND.plumDark[3], 0.96)
	btn.bg:AddMaskTexture(mask)

	btn.icon = btn:CreateTexture(nil, "ARTWORK")
	btn.icon:SetPoint("TOPLEFT", 3, -3)
	btn.icon:SetPoint("BOTTOMRIGHT", -3, 3)
	btn.icon:SetTexture(ns.MEDIA.logo, "CLAMP", "CLAMP", "TRILINEAR")
	btn.icon:SetTexCoord(0, 1, 0, 1)
	btn.icon:AddMaskTexture(mask)

	btn.ring = btn:CreateTexture(nil, "OVERLAY")
	btn.ring:SetAllPoints()
	btn.ring:SetTexture(ns.MEDIA.ringThin, "CLAMP", "CLAMP", "TRILINEAR")
	btn.ring:SetVertexColor(0.08, 0.07, 0.07, 0.96)

	btn:SetScript("OnEnter", function(self)
		if self.ring then self.ring:SetVertexColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 1) end
		self.bg:SetColorTexture(ns.BRAND.plum[1], ns.BRAND.plum[2], ns.BRAND.plum[3], 1)
		local c = ns.db and ns.db.minimapButton or ns.defaults.minimapButton
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("Stinkie UI  |cff888888v" .. tostring(ns.version) .. "|r", ns.BRAND.cream[1], ns.BRAND.cream[2], ns.BRAND.cream[3])
		GameTooltip:AddLine("Left-click: Open options", 1, 1, 1)
		GameTooltip:AddLine("Right-click: History — PvP, M+ & Raid (/sh)", 1, 1, 1)
		GameTooltip:AddLine("Middle-click: History Stats (/sh stats)", 0.85, 0.85, 0.85)
		GameTooltip:AddLine(c.locked and "Position locked (unlock in Options)" or "Drag: Move around minimap", 0.65, 0.65, 0.65)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function(self)
		if self.ring then self.ring:SetVertexColor(0.08, 0.07, 0.07, 0.96) end
		self.bg:SetColorTexture(ns.BRAND.plumDark[1], ns.BRAND.plumDark[2], ns.BRAND.plumDark[3], 0.96)
		GameTooltip:Hide()
	end)
	btn:SetScript("OnClick", function(_, button)
		if button == "RightButton" then
			OpenHistory()
		elseif button == "MiddleButton" then
			OpenHistory("stats")
		else
			ns:ToggleOptions()
		end
	end)
	btn:SetScript("OnDragStart", function(self)
		local c = ns.db and ns.db.minimapButton
		if not c or c.locked then return end
		GameTooltip:Hide()
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local scale = Minimap:GetEffectiveScale()
			local cx, cy = GetCursorPosition()
			if not (mx and my and scale and scale > 0 and cx and cy) then return end
			cx, cy = cx / scale, cy / scale
			local deg = math.deg(math.atan2(cy - my, cx - mx))
			c.angle = math.floor(deg + 0.5) % 360
			MB.Place()
		end)
	end)
	btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	btn:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)

	MB.button = btn
	return btn
end

function MB:Refresh()
	local c = ns.db and ns.db.minimapButton
	if not c then return end
	if c.enabled then
		local btn = MB.Create()
		if btn then
			MB.Place()
			btn:Show()
		end
	elseif MB.button then
		MB.button:Hide()
	end
end

function MB:Init()
	MB:Refresh()
end

ns:RegisterModule("MinimapButton", MB)

function StinkieUI_OnAddonCompartmentClick(_, button)
	if button == "RightButton" then OpenHistory() else ns:ToggleOptions() end
end
