-- StinkieUI: puts the chosen font on Blizzard's own font objects, so tooltips, buff timers,
-- spec names, the character sheet, the damage meter, zone text and the settings panel follow it.
-- Sizes and outlines are kept; only the font file changes.
local _, ns = ...

local GF = {}
ns.GlobalFont = GF

local original = {} -- font object name -> { path, size, flags }, so turning it off restores
local applied = false

-- PT Sans Narrow has Latin and Cyrillic glyphs only.
local CJK = { koKR = true, zhCN = true, zhTW = true }

local function ShouldSkip(name)
	return name:find("^StinkieUI") ~= nil
end

local function Each(fn)
	if not GetFonts then return end
	for _, name in ipairs(GetFonts()) do
		local obj = _G[name]
		if type(obj) == "table" and obj.GetFont and obj.SetFont and not ShouldSkip(name) then
			fn(name, obj)
		end
	end
end

-- Text that was seen in game keeping another font although its font object was changed: on the
-- Group Finder's Premade Groups page (the same page serves the PvP tab), the first category
-- button ("Questing", "Arenas"). That button is made when the game loads; the others are made
-- later and follow the font. The page's title and every category button get the font set on the
-- text itself.
local function PremadeGroupsText(out)
	local sel = _G.LFGListFrame and _G.LFGListFrame.CategorySelection
	if type(sel) ~= "table" then return end
	out[#out + 1] = sel.Label
	if type(sel.CategoryButtons) == "table" then
		for _, b in ipairs(sel.CategoryButtons) do out[#out + 1] = b.Label end
	end
end
local stringOriginal = {} -- the text -> { path, size, flags }

local function EachString(fn)
	local list = {}
	pcall(PremadeGroupsText, list)
	for _, s in ipairs(list) do
		if type(s) == "table" and s.GetFont and s.SetFont then fn(s) end
	end
end

local origWorldNameSize

function GF.ApplyWorldNameSize()
	local v = tonumber(ns.db and ns.db.worldNameMinSize) or 0
	local get = (C_CVar and C_CVar.GetCVar) or GetCVar
	local set = (C_CVar and C_CVar.SetCVar) or SetCVar
	if not set then return end
	if v > 0 then
		if origWorldNameSize == nil and get then
			local ok, cur = pcall(get, "WorldTextMinSize")
			if ok and cur ~= nil then origWorldNameSize = cur end
		end
		if ns.Modules and ns.Modules.Remember then
			ns.Modules.Remember("gameFonts", "WorldTextMinSize")
		end
		pcall(set, "WorldTextMinSize", tostring(math.floor(math.max(4, math.min(32, v)) + 0.5)))
		GF.worldNameSizeSet = true
	elseif GF.worldNameSizeSet then
		local def
		if C_CVar and C_CVar.GetCVarDefault then
			local ok, d = pcall(C_CVar.GetCVarDefault, "WorldTextMinSize")
			if ok and tonumber(d) and tonumber(d) >= 4 then def = d end
		end
		pcall(set, "WorldTextMinSize", tostring(def or origWorldNameSize or "10"))
		GF.worldNameSizeSet = nil
	end
end

local WORLD_NAME_FONT_OBJECTS = {
	"SystemFont_NamePlate", "SystemFont_NamePlateFixed",
	"SystemFont_LargeNamePlate", "SystemFont_LargeNamePlateFixed",
	"SystemFont_NamePlateCastBar", "SystemFont_World", "SystemFont_World_ThickOutline",
}

local COMBAT_TEXT_FONT_OBJECTS = {
	"CombatTextFont", "CombatTextFontOutline",
}

-- Apply the chosen font to Blizzard_CombatText's font objects and pooled CombatText1..20 lines
-- whenever combatTextFont or globalFont is on, so scrolling lines (including Absorb) match.
function GF.ApplyCombatTextFont()
	if CJK[GetLocale()] then return end
	local want = ns.db and (ns.db.combatTextFont or ns.db.globalFont)
	if not want then
		if GF.combatTextFontApplied then
			for _, name in ipairs(COMBAT_TEXT_FONT_OBJECTS) do
				local obj, o = _G[name], original[name]
				if type(obj) == "table" and obj.SetFont and o and o[1] then
					obj:SetFont(o[1], o[2], o[3] or "")
				end
			end
			GF.combatTextFontApplied = nil
		end
		return
	end
	local path = ns.GetFontPath()
	if not ns.FontLoads(path) then return end
	for _, name in ipairs(COMBAT_TEXT_FONT_OBJECTS) do
		local obj = _G[name]
		if type(obj) == "table" and obj.GetFont and obj.SetFont then
			local p, size, flags = obj:GetFont()
			if size and size > 0 then
				if not original[name] then original[name] = { p, size, flags } end
				if p ~= path then obj:SetFont(path, size, flags or "") end
			end
		end
	end
	for i = 1, 20 do
		local fs = _G["CombatText" .. i]
		if type(fs) == "table" and fs.GetFont and fs.SetFont then
			local p, size, flags = fs:GetFont()
			if size and size > 0 and p ~= path then
				pcall(fs.SetFont, fs, path, size, flags or "")
			end
		end
	end
	GF.combatTextFontApplied = true
end

-- Apply the chosen font to Blizzard's world/nameplate font objects and UNIT_NAME_FONT globals
-- whenever worldNameFont is on (even if globalFont is off), and restore them if turned off.
function GF.ApplyWorldNameFont()
	if CJK[GetLocale()] then return end
	if not (ns.db and ns.db.worldNameFont) then
		if GF.worldNameFontApplied then
			for _, name in ipairs(WORLD_NAME_FONT_OBJECTS) do
				local obj, o = _G[name], original[name]
				if type(obj) == "table" and obj.SetFont and o and o[1] then
					obj:SetFont(o[1], o[2], o[3] or "")
				end
			end
			GF.worldNameFontApplied = nil
		end
		return
	end
	local path = ns.GetFontPath()
	if not ns.FontLoads(path) then return end
	UNIT_NAME_FONT = path
	if _G.UNIT_NAME_FONT_ROMAN ~= nil then UNIT_NAME_FONT_ROMAN = path end
	if _G.NAMEPLATE_FONT ~= nil then NAMEPLATE_FONT = path end
	for _, name in ipairs(WORLD_NAME_FONT_OBJECTS) do
		local obj = _G[name]
		if type(obj) == "table" and obj.GetFont and obj.SetFont then
			local p, size, flags = obj:GetFont()
			if size and size > 0 then
				if not original[name] then original[name] = { p, size, flags } end
				if p ~= path then obj:SetFont(path, size, flags or "") end
			end
		end
	end
	GF.worldNameFontApplied = true
end

local WORLD_NAME_FONT_SET = {}
for _, n in ipairs(WORLD_NAME_FONT_OBJECTS) do WORLD_NAME_FONT_SET[n] = true end

function GF:Apply()
	GF.ApplyWorldNameSize()
	GF.ApplyWorldNameFont()
	GF.ApplyCombatTextFont()
	if not ns.db.globalFont then
		if applied then GF:Restore() end
		GF.ApplyWorldNameFont()
		GF.ApplyCombatTextFont()
		return
	end
	if CJK[GetLocale()] then return end
	local path = ns.GetFontPath()
	if not ns.FontLoads(path) then return end
	Each(function(name, obj)
		if WORLD_NAME_FONT_SET[name] and not ns.db.worldNameFont then return end
		local p, size, flags = obj:GetFont()
		if not size or size <= 0 then return end
		if not original[name] then original[name] = { p, size, flags } end
		if p ~= path then obj:SetFont(path, size, flags or "") end
	end)
	EachString(function(s)
		local p, size, flags = s:GetFont()
		if not size or size <= 0 then return end
		if not stringOriginal[s] then stringOriginal[s] = { p, size, flags } end
		if p ~= path then s:SetFont(path, size, flags or "") end
	end)
	applied = true
end

function GF:Restore()
	Each(function(name, obj)
		local o = original[name]
		if o and o[1] then obj:SetFont(o[1], o[2], o[3] or "") end
	end)
	EachString(function(s)
		local o = stringOriginal[s]
		if o and o[1] then s:SetFont(o[1], o[2], o[3] or "") end
	end)
	applied = false
end

-- Blizzard addons that load later (damage meter, talents, collections, ...) bring new font objects.
local pending = false
local function Queue()
	if pending then return end
	pending = true
	C_Timer.After(0.2, function()
		pending = false
		GF:Apply()
	end)
end

-- Lightweight pass for the Premade Groups category buttons only (skips scanning all ~700 font objects).
local function ApplyStringsOnly()
	if not ns.db.globalFont or CJK[GetLocale()] then return end
	local path = ns.GetFontPath()
	if not ns.FontLoads(path) then return end
	EachString(function(s)
		local p, size, flags = s:GetFont()
		if not size or size <= 0 then return end
		if not stringOriginal[s] then stringOriginal[s] = { p, size, flags } end
		if p ~= path then s:SetFont(path, size, flags or "") end
	end)
end

local hooked = {}
local function HookShow(name, fn)
	local frame = _G[name]
	if frame and not hooked[name] and frame.HookScript then
		hooked[name] = true
		frame:HookScript("OnShow", fn)
	end
end

function GF:Init()
	GF.ApplyWorldNameSize()
	Queue()
	ns:On("ADDON_LOADED", function(_, name)
		if name == "Blizzard_CombatText" then
			GF.ApplyCombatTextFont()
		end
		-- only Blizzard UI addons introduce new Blizzard font objects; skip third-party addons once applied
		if not applied or (type(name) == "string" and name:find("^Blizzard_") ~= nil) then
			Queue()
		end
		HookShow("PVEFrame", ApplyStringsOnly)
	end)
	-- a cold login can refuse the font file for a few seconds; retry only until applied
	ns:On("PLAYER_ENTERING_WORLD", function()
		if not applied then
			Queue()
			C_Timer.After(2, function() if not applied then Queue() end end)
			C_Timer.After(6, function() if not applied then Queue() end end)
			C_Timer.After(15, function() if not applied then Queue() end end)
		end
	end)
	HookShow("PVEFrame", ApplyStringsOnly)
end

function GF:Refresh()
	GF.ApplyWorldNameSize()
	GF:Apply()
end

ns:RegisterModule("GlobalFont", GF)
