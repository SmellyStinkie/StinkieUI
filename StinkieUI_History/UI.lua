-- StinkieUI Match History: the window (/mh). Matches tab (browsable list + full scoreboard of any
-- match) and Match Stats tab (win rates by map, comp, spec, teammate, time...; rating trend; CSV).
local _, H = ...

local SUI = StinkieUI_Shared
local D = H.Data
local W = SUI.Options.W
local ACCENT, BRAND = SUI.ACCENT, SUI.BRAND
local Label, FlatButton, Flat = W.Label, W.FlatButton, W.Flat

local WIN_W, WIN_H, HEAD_H = 1010, 684, 58
local ROW_H, LIST_ROWS = 24, 22 -- fills the window: 22 rows + header = the body height

---------------------------------------------------------------------------
-- Formatting helpers
---------------------------------------------------------------------------
local BRACKET_LABEL = SUI.MatchRecorder.BRACKET_LABEL
local WEEKDAYS = { [0] = "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }

local specCache = {}
local function SpecInfo(id)
	if not id or id == 0 then return nil end
	local c = specCache[id]
	if c == nil then
		local ok, _, name, _, icon, role, classFile = pcall(GetSpecializationInfoByID, id)
		c = (ok and name) and { name = name, icon = icon, role = role, class = classFile } or false
		specCache[id] = c
	end
	return c or nil
end

local function SpecIcon(id, size)
	local s = SpecInfo(id)
	if not s then return "" end
	size = size or 16
	return string.format("|T%s:%d:%d:0:0:64:64:5:59:5:59|t", tostring(s.icon), size, size)
end

local function SpecName(id)
	local s = SpecInfo(id)
	return s and s.name or (id and id ~= 0 and ("spec " .. id) or "?")
end

local function ClassColored(text, classFile)
	local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
	if not c then return text end
	return string.format("|cff%02x%02x%02x%s|r", c.r * 255, c.g * 255, c.b * 255, text)
end

local heroCache = {}
local function HeroName(id)
	if not id then return "?" end
	local saved = D.Archive().heroNames
	if saved and saved[id] then return saved[id] end
	if heroCache[id] == nil then
		local name
		pcall(function()
			local info = C_Traits.GetSubTreeInfo(C_ClassTalents.GetActiveConfigID(), id)
			name = info and info.name
		end)
		if name and name ~= "" then
			heroCache[id] = name
			if saved then saved[id] = name end
		else
			heroCache[id] = "Hero tree " .. id
		end
	end
	return heroCache[id]
end

local ROLE_FROM_FLAG = { [1] = "TANK", [2] = "DAMAGER", [4] = "HEALER", [8] = "DAMAGER" }
local ROLE_MEDIA = { HEALER = "roleHealer", TANK = "roleTank", DAMAGER = "roleDamage" }
local function RoleOfPlayer(pl)
	local info = SpecInfo(pl.spec)
	if info and info.role then return info.role end
	return pl.role and ROLE_FROM_FLAG[pl.role] or nil
end
local function RoleIcon(role, size)
	local key = role and ROLE_MEDIA[role]
	local tex = key and SUI.MEDIA and SUI.MEDIA[key]
	if not tex then return "" end
	size = size or 12
	return string.format("|T%s:%d:%d:0:0:64:64:4:60:4:60|t ", tostring(tex), size, size)
end
local function StarIcon(size)
	local tex = SUI.MEDIA and SUI.MEDIA.star
	if not tex then return "|cffffd233*|r " end
	size = size or 12
	return string.format("|T%s:%d:%d:0:0:64:64:4:60:4:60:255:210:50|t ", tostring(tex), size, size)
end

local function CompIcons(key, size)
	if not key or key == "" then return "" end
	local out = {}
	for id in tostring(key):gmatch("%d+") do out[#out + 1] = SpecIcon(tonumber(id), size) end
	return table.concat(out, "")
end

local function Clock(s)
	if not s then return "" end
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function Short(n)
	if not n then return "" end
	if n >= 1e6 then return string.format("%.1fM", n / 1e6) end
	if n >= 1e3 then return string.format("%.0fk", n / 1e3) end
	return tostring(n)
end

local function Pct(v) return v and string.format("%.0f%%", v * 100) or "-" end

local function Signed(n)
	if not n then return "" end
	n = math.floor(n + 0.5)
	if n > 0 then return "|cff55ff55+" .. n .. "|r" end
	if n < 0 then return "|cffff5555" .. n .. "|r" end
	return "0"
end

-- MMR the way the lists show it: 0 or missing means the game gave none
local function MMRText(v)
	if v == nil or v == 0 then return "N/A" end
	return tostring(v)
end

local function ResultText(s)
	if s.rounds and (s.bracket == "shuffle" or s.bracket == "shuffle-u") then
		local col = s.rounds > 3 and "55ff55" or s.rounds == 3 and "dddddd" or "ff5555"
		return string.format("|cff%s%d-%d|r", col, s.rounds, 6 - s.rounds)
	end
	if s.result == "W" then return "|cff55ff55Win|r" end
	if s.result == "L" then return "|cffff5555Loss|r" end
	if s.result == "D" then return "Draw" end
	return "-"
end

local GroupLabel
function GroupLabel(by, key)
	if by == "comp" or by == "allyComp" then return CompIcons(key, 18) end
	if by == "enemySpec" or by == "mySpec" then return SpecIcon(key, 16) .. " " .. SpecName(key) end
	if by == "hero" then
		local sp, hr = tostring(key):match("^(%d+):(%d+)$")
		if sp and hr then
			return SpecIcon(tonumber(sp), 16) .. " " .. HeroName(tonumber(hr)) .. " (" .. SpecName(tonumber(sp)) .. ")"
		end
		return HeroName(tonumber(key) or key)
	end
	if by == "hour" then return string.format("%02d:00", key) end
	if by == "weekday" then return WEEKDAYS[key] or tostring(key) end
	if by == "bracket" then return BRACKET_LABEL[key] or key end
	if by == "mmrBand" then return key .. "-" .. (key + 99) end
	if by == "season" then return "Season " .. tostring(key) end
	if by == "faction" then
		if key == "Horde" then return "|cffe04040" .. (FACTION_HORDE or "Horde") .. "|r" end
		if key == "Alliance" then return "|cff4080ff" .. (FACTION_ALLIANCE or "Alliance") .. "|r" end
	end
	if by == "mapFaction" then
		local map, side = tostring(key):match("^(.*) %- (%a+)$")
		if map then return map .. "  " .. GroupLabel("faction", side) end
	end
	return tostring(key)
end

---------------------------------------------------------------------------
-- Small widgets
---------------------------------------------------------------------------
local function Text(parent, size, justify, color)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	SUI.SetFont(fs, size or 12, "OUTLINE")
	fs:SetJustifyH(justify or "LEFT")
	fs:SetWordWrap(false)
	if color then fs:SetTextColor(color[1], color[2], color[3]) end
	return fs
end

local function Dropdown(parent, width, items, get, set)
	local btn
	btn = FlatButton(parent, "", width, function()
		W.ShowPopup(btn, type(items) == "function" and items() or items, get(), function(v)
			set(v)
			btn:Sync()
		end)
	end)
	btn.text:ClearAllPoints()
	btn.text:SetPoint("LEFT", 8, 0)
	btn.text:SetPoint("RIGHT", -16, 0)
	btn.text:SetJustifyH("LEFT")
	local arrow = Label(btn, "v", 11, { 0.6, 0.6, 0.65 })
	arrow:SetPoint("RIGHT", -6, 0)
	function btn:Sync()
		local cur = get()
		for _, it in ipairs(type(items) == "function" and items() or items) do
			if it[1] == cur then self.text:SetText(it[2]) return end
		end
		self.text:SetText(tostring(cur))
	end
	btn:Sync()
	return btn
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local win
local filters = { period = "all" }
local view = { tab = "matches", offset = 0, groupBy = "map", minGames = 1, sortCol = 2, sortDesc = true, statOffset = 0, chartMode = "rating", distMode = "auto" }
local filtered = {}

local function LatestSeason()
	local best
	for _, s in ipairs(D.summaries or {}) do
		if s.season and (not best or s.season > best) then best = s.season end
	end
	return best
end

local function CurrentFilter()
	local season = filters.season
	if season == "current" then season = LatestSeason() end
	local f = {
		bracket = filters.bracket, map = filters.map, char = filters.char, season = season,
		result = filters.result, spec = filters.spec, starred = filters.starred,
		drillBy = filters.drillBy, drillKey = filters.drillKey, tMin = filters.tMin, tMax = filters.tMax,
	}
	local now = time()
	if filters.period == "today" then
		local d = date("*t", now); d.hour, d.min, d.sec = 0, 0, 0
		f.since = time(d)
	elseif filters.period == "7" then f.since = now - 7 * 86400
	elseif filters.period == "30" then f.since = now - 30 * 86400 end
	if filters.search and filters.search ~= "" then f.search = filters.search:lower() end
	return f
end

local Refresh -- forward

local BRACKETS = {
	{ nil, "All brackets" }, { "arena", "Arena (2v2 + 3v3)" }, { "2v2", "2v2" }, { "3v3", "3v3" },
	{ "shuffleAll", "Solo Shuffle (all)" }, { "shuffle", "Solo Shuffle (rated)" },
	{ "blitzAll", "Blitz (all)" }, { "blitz", "Blitz (rated)" }, { "rbg", "Rated BG" },
	{ "skirmish", "Skirmish" }, { "bg", "Battleground" }, { "brawl", "Brawl" },
	{ "shuffle-round", "Shuffle rounds (imported)" },
}

local function CharItems()
	local seen, items = {}, { { nil, "All characters" } }
	for _, s in ipairs(D.summaries or {}) do
		if s.char and not seen[s.char] then seen[s.char] = true; items[#items + 1] = { s.char, s.char } end
	end
	return items
end

local function SpecItems()
	local seen, list = {}, {}
	for _, s in ipairs(D.summaries or {}) do
		if s.spec and not seen[s.spec] then seen[s.spec] = true; list[#list + 1] = s.spec end
	end
	table.sort(list, function(a, b) return SpecName(a) < SpecName(b) end)
	local items = { { nil, "All my specs" } }
	for _, id in ipairs(list) do items[#items + 1] = { id, SpecIcon(id, 14) .. " " .. SpecName(id) } end
	return items
end

local function MapItems()
	local seen, list = {}, {}
	for _, s in ipairs(D.summaries or {}) do
		if s.map and s.map ~= "" and not seen[s.map] then seen[s.map] = true; list[#list + 1] = s.map end
	end
	table.sort(list)
	local items = { { nil, "All maps" } }
	for _, m in ipairs(list) do items[#items + 1] = { m, m } end
	return items
end

local function SeasonItems()
	local seen, items = {}, { { nil, "All seasons" } }
	local list = {}
	for _, s in ipairs(D.summaries or {}) do
		if s.season and not seen[s.season] then seen[s.season] = true; list[#list + 1] = s.season end
	end
	table.sort(list, function(a, b) return a > b end)
	if list[1] then items[#items + 1] = { "current", "This season (S" .. list[1] .. ")" } end
	for _, v in ipairs(list) do items[#items + 1] = { v, "Season " .. v } end
	return items
end

---------------------------------------------------------------------------
-- Matches tab
---------------------------------------------------------------------------
local COLUMNS = {
	{ "Date", 92 }, { "Bracket", 98 }, { "Map", 140 }, { "Result", 52 }, { "Rating", 92 }, { "MMR", 52 },
	{ "Length", 48 }, { "Queue", 48 }, { "Me", 30 }, { "Opponents", 150 }, { "Damage", 56 }, { "Healing", 56 },
}

local function BuildMatches(parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetAllPoints()
	local x = 6
	for _, col in ipairs(COLUMNS) do
		local h = Text(p, 12, "LEFT", ACCENT)
		h:SetPoint("TOPLEFT", x, -4)
		h:SetText(col[1])
		x = x + col[2]
	end
	p.rows = {}
	for i = 1, LIST_ROWS do
		local r = CreateFrame("Button", nil, p)
		r:SetSize(WIN_W - 54, ROW_H - 2)
		r:SetPoint("TOPLEFT", 0, -22 - (i - 1) * ROW_H)
		r.bg = Flat(r, 1, 1, 1, i % 2 == 0 and 0.03 or 0.0)
		r.hl = r:CreateTexture(nil, "ARTWORK")
		r.hl:SetAllPoints()
		r.hl:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 0.45)
		r.hl:Hide()
		r:SetScript("OnEnter", function(self)
			self.hl:Show()
			local note = self.summary and D.GetNote(self.summary)
			if note and note ~= "" then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText("Match note", ACCENT[1], ACCENT[2], ACCENT[3])
				GameTooltip:AddLine(note, 1, 1, 1, true)
				GameTooltip:Show()
			end
		end)
		r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
		r:SetScript("OnClick", function(self) if self.summary then H.ShowDetail(self.summary) end end)
		r.cells = {}
		local cx = 6
		for c, col in ipairs(COLUMNS) do
			local fs = Text(r, 12, "LEFT")
			fs:SetPoint("LEFT", cx, 0)
			fs:SetWidth(col[2] - 6)
			r.cells[c] = fs
			cx = cx + col[2]
		end
		p.rows[i] = r
	end
	p.empty = Text(p, 14, "CENTER", { 0.7, 0.68, 0.6 })
	p.empty:SetPoint("CENTER")
	p:EnableMouseWheel(true)
	p:SetScript("OnMouseWheel", function(_, delta)
		view.offset = math.max(0, math.min(math.max(0, #filtered - LIST_ROWS), view.offset - delta * 3))
		H.RenderMatches()
	end)
	-- scroll bar: click anywhere on it to jump there, or drag the thumb
	local bar = CreateFrame("Button", nil, p)
	bar:SetWidth(12)
	bar:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -22)
	bar:SetHeight(LIST_ROWS * ROW_H)
	bar:SetFrameLevel(p:GetFrameLevel() + 10)
	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetAllPoints()
	bar.bg:SetColorTexture(1, 1, 1, 0.05)
	p.track = bar:CreateTexture(nil, "ARTWORK")
	p.track:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.7)
	p.track:SetWidth(6)
	local function SeekTo()
		local _, cy = GetCursorPosition()
		local scale = bar:GetEffectiveScale()
		local top, h = bar:GetTop(), bar:GetHeight()
		if not (top and h and h > 0 and scale > 0) then return end
		local frac = math.max(0, math.min(1, (top - cy / scale) / h))
		local maxOff = math.max(0, #filtered - LIST_ROWS)
		view.offset = math.floor(frac * maxOff + 0.5)
		H.RenderMatches()
	end
	bar:SetScript("OnMouseDown", function(self)
		SeekTo()
		self:SetScript("OnUpdate", SeekTo)
	end)
	bar:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
	bar:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
	p.scrollBar = bar
	return p
end

function H.RenderMatches()
	local p = win.matches
	for i, r in ipairs(p.rows) do
		local s = filtered[view.offset + i]
		r.summary = s
		if s then
			local c = r.cells
			local prefix = D.IsStarred(s) and StarIcon(11) or ""
			local noteMark = D.GetNote(s) and (" |cff" .. SUI.ACCENT_HEX .. "*|r") or ""
			c[1]:SetText(prefix .. date("%m/%d %H:%M", s.t))
			c[2]:SetText(BRACKET_LABEL[s.bracket] or s.bracket or "")
			c[3]:SetText((s.map or "") .. noteMark)
			c[4]:SetText(ResultText(s))
			if s.ratingAfter and s.rating then
				c[5]:SetText(s.ratingAfter .. "  " .. Signed(s.ratingAfter - s.rating))
			else
				c[5]:SetText("")
			end
			c[6]:SetText(MMRText(s.mmrAfter or s.mmr))
			c[7]:SetText(Clock(s.dur))
			c[8]:SetText(Clock(s.queue))
			c[9]:SetText(SpecIcon(s.spec, 16))
			if #s.enemySpecs <= 6 then
				c[10]:SetText(CompIcons(s.enemyComp, 16))
			else
				c[10]:SetText(#s.enemySpecs .. " players")
			end
			c[11]:SetText(Short(s.dmg))
			c[12]:SetText(Short(s.heal))
			r:Show()
		else
			r:Hide()
		end
	end
	local total = #filtered
	p.empty:SetText(total == 0 and ((#(D.summaries or {}) == 0) and "No matches saved yet. They're saved automatically when a match ends." or "No matches match these filters.") or "")
	if total > LIST_ROWS then
		local viewH = LIST_ROWS * ROW_H
		local h = math.max(20, viewH * LIST_ROWS / total)
		local y = (viewH - h) * (view.offset / (total - LIST_ROWS))
		p.track:ClearAllPoints()
		p.track:SetPoint("TOP", p.scrollBar, "TOP", 0, -y)
		p.track:SetHeight(h)
		p.track:Show()
		p.scrollBar:Show()
	else
		p.track:Hide()
		p.scrollBar:Hide()
	end
	H.UpdateCount()
end

---------------------------------------------------------------------------
-- Match detail
---------------------------------------------------------------------------
local DETAIL_COLS = {
	{ "Player", 166 }, { "Spec", 110 }, { "Damage", 68 }, { "Healing", 68 }, { "KB", 28 }, { "Deaths", 36 },
	{ "DPS", 52 }, { "Int", 28 }, { "Disp", 32 }, { "Rating", 50 }, { "Change", 46 }, { "MMR", 48 },
}

local function CreateTeamTotalRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(WIN_W - 40, 18)
	r.bg = Flat(r, ACCENT[1], ACCENT[2], ACCENT[3], 0.08)
	r.cells = {}
	r:Hide()
	return r
end

local function BuildDetail(parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetAllPoints()
	p:Hide()
	local back = FlatButton(p, "< Back", 72, function()
		p:Hide()
		if p.returnTab == "charts" then
			view.tab = "charts"
			Refresh()
		else
			win.matches:Show()
		end
	end)
	back:SetPoint("TOPLEFT", 0, 0)
	p.prevBtn = FlatButton(p, "< Prev", 56, function()
		if p.navPrev then H.ShowDetail(p.navPrev, p.returnTab) end
	end)
	p.prevBtn:SetPoint("LEFT", back, "RIGHT", 4, 0)
	p.nextBtn = FlatButton(p, "Next >", 56, function()
		if p.navNext then H.ShowDetail(p.navNext, p.returnTab) end
	end)
	p.nextBtn:SetPoint("LEFT", p.prevBtn, "RIGHT", 4, 0)
	p.title = Text(p, 15, "LEFT", BRAND.cream)
	p.title:SetPoint("LEFT", p.nextBtn, "RIGHT", 10, 0)
	p.title:SetWidth(420)

	p.loadout = FlatButton(p, "Copy loadout", 108, function()
		if p.match and p.match.loadout then W.ShowTextPopup("Talent loadout", p.match.loadout) end
	end)
	p.loadout:SetPoint("TOPRIGHT", 0, 0)
	p.copySummary = FlatButton(p, "Copy summary", 108, function()
		if p.match then W.ShowTextPopup("Match summary", D.MatchSummaryText(p.match, SpecName, HeroName)) end
	end)
	p.copySummary:SetPoint("RIGHT", p.loadout, "LEFT", -4, 0)
	p.starBtn = FlatButton(p, "Star", 54, function()
		if not p.summary then return end
		local on = D.ToggleStar(p.summary)
		p.starBtn:SetSelected(on)
		p.starBtn.text:SetText(on and "Starred" or "Star")
		if win.matches:IsShown() then H.RenderMatches() end
	end)
	p.starBtn:SetPoint("RIGHT", p.copySummary, "LEFT", -4, 0)

	p.line1 = Text(p, 13, "LEFT")
	p.line1:SetPoint("TOPLEFT", 0, -28)
	p.line2 = Text(p, 12, "LEFT", { 0.8, 0.78, 0.7 })
	p.line2:SetPoint("TOPLEFT", 0, -46)

	-- inline personal match note (saved on Enter or focus lost)
	local noteLabel = Text(p, 11, "LEFT", { 0.65, 0.63, 0.56 })
	noteLabel:SetPoint("TOPLEFT", 0, -65)
	noteLabel:SetText("Note:")
	local noteBox = W.EditBox(p, 560)
	noteBox:SetHeight(18)
	noteBox:SetPoint("LEFT", noteLabel, "RIGHT", 6, 0)
	noteBox:SetJustifyH("LEFT")
	local noteHint = Text(noteBox, 11, "LEFT", { 0.45, 0.43, 0.40 })
	noteHint:SetPoint("LEFT", 6, 0)
	noteHint:SetText("Add a note for this match (press Enter to save)...")
	local function saveNote(self)
		if p.summary and not p.loadingNote then
			D.SetNote(p.summary, self:GetText())
		end
	end
	noteBox:SetScript("OnMouseDown", function(self) self:SetFocus() end)
	noteBox:SetScript("OnEnterPressed", function(self) saveNote(self); self:ClearFocus() end)
	noteBox:SetScript("OnEditFocusLost", saveNote)
	noteBox:SetScript("OnTextChanged", function(self) noteHint:SetShown(self:GetText() == "") end)
	p.noteBox, p.noteHint = noteBox, noteHint

	p.line3 = Text(p, 12, "LEFT", { 0.70, 0.68, 0.60 })
	p.line3:SetPoint("TOPLEFT", 0, -86)
	p.cells = {}
	p.statHeaders = {}
	p.roundButtons = {}
	p.rows = {}
	for i = 1, 24 do -- 15v15 fits; 40-player battlegrounds show the top 24
		local r = CreateFrame("Frame", nil, p)
		r:SetSize(WIN_W - 40, 18)
		r:EnableMouse(true)
		r.bg = Flat(r, 1, 1, 1, i % 2 == 0 and 0.03 or 0)
		r.hl = r:CreateTexture(nil, "BORDER")
		r.hl:SetAllPoints()
		r.hl:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 0.35)
		r.hl:Hide()
		r.dmgBar = r:CreateTexture(nil, "BORDER")
		r.dmgBar:SetHeight(14)
		r.dmgBar:Hide()
		r.healBar = r:CreateTexture(nil, "BORDER")
		r.healBar:SetHeight(14)
		r.healBar:Hide()
		r:SetScript("OnEnter", function(self)
			self.hl:Show()
			if not self.tipData then return end
			local td = self.tipData
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(td.title, 1, 1, 1)
			for _, ln in ipairs(td.lines) do GameTooltip:AddLine(ln, 0.9, 0.88, 0.82) end
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
		r.cells = {}
		p.rows[i] = r
	end
	p.teamTotals = { CreateTeamTotalRow(p), CreateTeamTotalRow(p) }
	return p
end

-- What a detail column sorts by. Stat columns (flag captures and so on) are keyed "s<id>" because
-- which ones show differs per match.
local DETAIL_SORT = {
	function(pl) return tostring(pl.name or ""):lower() end,
	function(pl) return tostring(SpecName(pl.spec) or ""):lower() end,
	function(pl) return pl.dmg or 0 end,
	function(pl) return pl.heal or 0 end,
	function(pl) return pl.kb or 0 end,
	function(pl) return pl.deaths or 0 end,
	function(pl) return pl._dps or 0 end,
	function(pl) return pl.int or 0 end,
	function(pl) return pl.disp or 0 end,
	function(pl) return pl.rating or 0 end,
	function(pl) return pl.rchg or 0 end,
	function(pl) return pl.mmr or 0 end,
}

function H.DetailHeader(ci) return win and win.detail.statHeaders[ci] end
function H.DetailRoundButton(i) return win and win.detail.roundButtons[i] end

-- Sorts by the clicked column; when teamOf is given, teams stay separated and each team sorts
-- within itself. Ties keep the previous order.
function H.SortDetail(list, key, desc, teamOf)
	local value = DETAIL_SORT[key]
	local statID = type(key) == "string" and tonumber(key:match("^s(%d+)$"))
	for i, pl in ipairs(list) do
		pl._at = i
		pl._team = teamOf and teamOf(pl) or 0
		if statID then
			pl._sort = tonumber(SUI.MatchRecorder.Codec.ParseStats(pl.stats)[statID]) or 0
		else
			pl._sort = value(pl)
		end
	end
	table.sort(list, function(a, b)
		if a._team ~= b._team then return a._team < b._team end
		if a._sort ~= b._sort then
			if desc then return a._sort > b._sort end
			return a._sort < b._sort
		end
		return a._at < b._at
	end)
end

function H.ShowDetail(summary, returnTab)
	local m = D.Get(summary.i)
	if not m then return end
	local p = win.detail
	if p.summary ~= summary then view.detailRound = nil end
	p.summary, p.match = summary, m
	if returnTab ~= nil then p.returnTab = returnTab elseif not p:IsShown() then p.returnTab = view.tab end
	win.matches:Hide()
	if win.stats then win.stats:Hide() end
	if win.charts then win.charts:Hide() end
	p:Show()

	-- Prev / Next within the current filtered list
	p.navPrev, p.navNext = nil, nil
	for idx, s in ipairs(filtered) do
		if s.i == summary.i then
			p.navPrev = filtered[idx - 1]
			p.navNext = filtered[idx + 1]
			break
		end
	end
	p.prevBtn:SetAlpha(p.navPrev and 1 or 0.35)
	p.nextBtn:SetAlpha(p.navNext and 1 or 0.35)
	local starred = D.IsStarred(summary)
	p.starBtn:SetSelected(starred)
	p.starBtn.text:SetText(starred and "Starred" or "Star")
	p.loadingNote = true
	p.noteBox:SetText(D.GetNote(summary) or "")
	p.loadingNote = nil

	p.title:SetText(string.format("%s  ·  %s  ·  %s", BRACKET_LABEL[m.bracket] or m.bracket, D.NormalizeMap(m.map) or "?", date("%a %b %d, %H:%M", m.t)))
	local parts = { ResultText(summary), "Length " .. Clock(m.dur) }
	if m.rating and m.ratingAfter then parts[#parts + 1] = string.format("Rating %d > %d (%s)", m.rating, m.ratingAfter, Signed(m.ratingAfter - m.rating)) end
	if m.scoreA and m.scoreH then
		parts[#parts + 1] = string.format("Final score |cff4a9eff Alliance %d|r - |cffe0443a%d Horde|r", m.scoreA, m.scoreH)
	end
	if m.mmr and m.mmr ~= 0 then parts[#parts + 1] = "MMR " .. m.mmr .. ((m.mmrAfter and m.mmrAfter ~= 0) and (" > " .. m.mmrAfter) or "")
	elseif m.mmr == 0 then parts[#parts + 1] = "MMR N/A" end
	if m.teamMMR or m.enemyMMR then parts[#parts + 1] = string.format("Team MMR %s vs %s", MMRText(m.teamMMR), MMRText(m.enemyMMR)) end
	p.line1:SetText(table.concat(parts, "    "))
	local NR = "|cff888888not recorded|r"
	local build = { SpecIcon(m.spec, 16) .. " " .. SpecName(m.spec) }
	build[#build + 1] = "Hero: " .. (m.hero and HeroName(m.hero) or NR)
	if not (m.pvpTalents and m.pvpTalents ~= "") then build[#build + 1] = "PvP talents: " .. NR end
	if m.pvpTalents and m.pvpTalents ~= "" then
		local names = {}
		for id in m.pvpTalents:gmatch("%d+") do
			local ok, _, name = pcall(GetPvpTalentInfoByID, tonumber(id))
			names[#names + 1] = (ok and name) or id
		end
		build[#build + 1] = "PvP talents: " .. table.concat(names, ", ")
	end
	if m.queue then build[#build + 1] = "Queue " .. Clock(m.queue) end
	build[#build + 1] = m.char or ""
	p.line2:SetText(table.concat(build, "    "))

	-- Solo Shuffle rounds: clickable All + R1..R6 tabs showing each round's 3v3 teams and stats
	local rounds = SUI.MatchRecorder.Codec.ParseRounds(m.srounds, m.rstats, m.players, m.me)
	local hasRounds = #rounds > 0
	if view.detailRound and not rounds[view.detailRound] then view.detailRound = nil end
	local activeRound = view.detailRound and rounds[view.detailRound] or nil

	for _, b in ipairs(p.roundButtons) do b:Hide() end
	if hasRounds then
		local rx = 0
		for bi = 0, #rounds do
			local btn = p.roundButtons[bi + 1]
			if not btn then
				btn = FlatButton(p, "", 62, function(self)
					view.detailRound = self.roundIndex
					H.ShowDetail(p.summary, p.returnTab)
				end)
				btn:SetHeight(20)
				p.roundButtons[bi + 1] = btn
			end
			btn.roundIndex = bi == 0 and nil or bi
			local bw
			if bi == 0 then
				bw = 54
				btn.text:SetText("All")
			else
				local r = rounds[bi]
				local mark = r.won == true and "|cff55ff55W|r" or r.won == false and "|cffff5555L|r" or "?"
				bw = 62
				btn.text:SetText(string.format("R%d %s", bi, mark))
			end
			btn:SetWidth(bw)
			btn:ClearAllPoints()
			btn:SetPoint("TOPLEFT", rx, -88)
			btn:SetSelected(view.detailRound == btn.roundIndex)
			btn:Show()
			rx = rx + bw + 4
		end
	end

	p.line3:ClearAllPoints()
	p.line3:SetPoint("TOPLEFT", 0, hasRounds and -112 or -88)
	local extra = {}
	if activeRound then
		local res = activeRound.won == true and "|cff55ff55Win|r" or activeRound.won == false and "|cffff5555Loss|r" or "Round"
		extra[#extra + 1] = string.format("Round %d: %s", activeRound.n, res)
		if activeRound.dur then extra[#extra + 1] = "Length " .. Clock(activeRound.dur) end
		local fdp = activeRound.firstDeath and m.players[activeRound.firstDeath]
		if fdp and fdp.name then extra[#extra + 1] = "First death: " .. fdp.name:match("^([^-]+)") end
		if not activeRound.hasStats then
			extra[#extra + 1] = "|cff888888Per-round damage/healing wasn't recorded for this match|r"
		end
	elseif hasRounds then
		extra[#extra + 1] = string.format("%d rounds  ·  Select a round above for 3v3 teams and stats", #rounds)
	end
	if m.src == "RT" then extra[#extra + 1] = "|cff888888Imported from Rated Tracker|r" end
	p.line3:SetText(table.concat(extra, "    "))
	p.loadout:SetShown(m.loadout ~= nil)
	p.copySummary:ClearAllPoints()
	if m.loadout then
		p.copySummary:SetPoint("RIGHT", p.loadout, "LEFT", -4, 0)
	else
		p.copySummary:SetPoint("TOPRIGHT", 0, 0)
	end

	-- map stat columns (flag caps, bases...) in the order the game gave them (full match view only)
	local statIDs, seen = {}, {}
	if not activeRound then
		for _, pl in ipairs(m.players) do
			for id in tostring(pl.stats or ""):gmatch("(%d+):") do
				id = tonumber(id)
				if not seen[id] then seen[id] = true; statIDs[#statIDs + 1] = id end
			end
		end
	end
	local names = D.Archive().statNames
	local cols = {}
	for i, c in ipairs(DETAIL_COLS) do cols[#cols + 1] = { c[1], c[2], key = i } end
	for i = 1, math.min(4, #statIDs) do
		cols[#cols + 1] = { names[statIDs[i]] or ("Stat " .. statIDs[i]), 62, stat = statIDs[i], key = "s" .. statIDs[i] }
	end
	local sortKey
	for _, col in ipairs(cols) do
		if col.key == view.detailSort then sortKey = col.key end
	end

	-- header
	local headerY = hasRounds and -130 or -106
	for _, h in ipairs(p.statHeaders) do h:Hide() end
	local x = 6
	local colX = {}
	for ci, col in ipairs(cols) do
		colX[ci] = x
		local h = p.statHeaders[ci]
		if not h then
			h = CreateFrame("Button", nil, p)
			h.text = Text(h, 11, "LEFT", ACCENT)
			h.text:SetPoint("LEFT")
			h:SetScript("OnClick", function(self)
				if view.detailSort == self.key then
					view.detailDesc = not view.detailDesc
				else
					view.detailSort, view.detailDesc = self.key, self.key ~= 1 and self.key ~= 2
				end
				H.ShowDetail(p.summary, p.returnTab)
			end)
			p.statHeaders[ci] = h
		end
		h.key = col.key
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", x, headerY)
		h:SetSize(col[2] - 4, 16)
		h.text:SetWidth(col[2] - 4)
		local active = sortKey == col.key
		h.text:SetText(col[1] .. (active and (view.detailDesc and " v" or " ^") or ""))
		local tint = active and BRAND.cream or ACCENT
		h.text:SetTextColor(tint[1], tint[2], tint[3])
		h:Show()
		x = x + col[2]
	end

	-- players: my team first, then enemy team; teams stay separated when sorting
	local me = m.players[m.me or 0]
	local durSec = (activeRound and activeRound.dur and activeRound.dur > 0) and activeRound.dur
		or (m.dur and m.dur > 0 and m.dur) or nil
	local list = {}
	if activeRound then
		for i, pl in ipairs(m.players) do
			local st = activeRound.stats[i]
			local dmg = (st and st.dmg ~= nil) and st.dmg or (activeRound.hasStats and 0 or nil)
			local heal = (st and st.heal ~= nil) and st.heal or (activeRound.hasStats and 0 or nil)
			list[#list + 1] = {
				_i = i, _side = st and st.side or nil,
				name = pl.name, class = pl.class, spec = pl.spec, race = pl.race, role = pl.role,
				rating = pl.rating, rchg = pl.rchg, mmr = pl.mmr,
				dmg = dmg, heal = heal, _dps = (dmg and durSec) and (dmg / durSec) or nil,
				_hps = (heal and durSec) and (heal / durSec) or nil,
				kb = st and st.kb or nil,
				deaths = (st and st.deaths ~= nil) and st.deaths or (activeRound.firstDeath == i and 1 or (activeRound.hasStats and 0 or nil)),
			}
		end
	else
		for i, pl in ipairs(m.players) do
			pl._i = i
			pl._dps = (pl.dmg and durSec) and (pl.dmg / durSec) or nil
			pl._hps = (pl.heal and durSec) and (pl.heal / durSec) or nil
			list[#list + 1] = pl
		end
	end
	local shuffle = m.bracket == "shuffle" or m.bracket == "shuffle-u"
	local teamOf
	if activeRound then
		local hasSides = false
		for _, pl in ipairs(list) do if pl._side ~= nil then hasSides = true break end end
		if hasSides then teamOf = function(pl) return pl._side == 0 and 0 or 1 end end
	elseif not shuffle and me then
		teamOf = function(pl) return pl.team == me.team and 0 or 1 end
	end
	table.sort(list, function(a, b)
		local ta = teamOf and teamOf(a) or 0
		local tb = teamOf and teamOf(b) or 0
		if ta ~= tb then return ta < tb end
		return (a.dmg or 0) + (a.heal or 0) > (b.dmg or 0) + (b.heal or 0)
	end)
	if sortKey then H.SortDetail(list, sortKey, view.detailDesc, teamOf) end

	-- max dmg/heal for proportional bar visuals + team totals for % shares and summary rows
	local maxDmg, maxHeal = 1, 1
	local totals = { [0] = { n = 0, dmg = 0, heal = 0, kb = 0, deaths = 0, int = 0, disp = 0, anyInt = false, anyDisp = false },
		[1] = { n = 0, dmg = 0, heal = 0, kb = 0, deaths = 0, int = 0, disp = 0, anyInt = false, anyDisp = false } }
	for _, pl in ipairs(list) do
		if pl.dmg and pl.dmg > maxDmg then maxDmg = pl.dmg end
		if pl.heal and pl.heal > maxHeal then maxHeal = pl.heal end
		local t = totals[teamOf and teamOf(pl) or 0]
		t.n = t.n + 1
		t.dmg = t.dmg + (pl.dmg or 0)
		t.heal = t.heal + (pl.heal or 0)
		t.kb = t.kb + (pl.kb or 0)
		t.deaths = t.deaths + (pl.deaths or 0)
		if pl.int then t.int = t.int + pl.int; t.anyInt = true end
		if pl.disp then t.disp = t.disp + pl.disp; t.anyDisp = true end
	end

	local function PaintTotalRow(tr, label, t, yPos, isEnemy)
		if not (tr and t and t.n > 0) then if tr then tr:Hide() end return yPos end
		tr.bg:SetColorTexture(isEnemy and 0.9 or ACCENT[1], isEnemy and 0.25 or ACCENT[2], isEnemy and 0.25 or ACCENT[3], 0.12)
		tr:ClearAllPoints()
		tr:SetPoint("TOPLEFT", 0, yPos)
		local vals = {
			"|cff" .. (isEnemy and "ff8888" or SUI.ACCENT_HEX) .. label .. "|r",
			t.n .. " players",
			(activeRound and not activeRound.hasStats) and "" or Short(t.dmg),
			(activeRound and not activeRound.hasStats) and "" or Short(t.heal),
			t.kb, t.deaths,
			(durSec and not (activeRound and not activeRound.hasStats)) and Short(math.floor(t.dmg / durSec)) or "",
			t.anyInt and t.int or "", t.anyDisp and t.disp or "",
			"", "", "",
		}
		for ci, col in ipairs(cols) do
			local fs = tr.cells[ci] or Text(tr, 11, "LEFT", BRAND.cream)
			tr.cells[ci] = fs
			fs:ClearAllPoints()
			fs:SetPoint("LEFT", colX[ci], 0)
			fs:SetWidth(col[2] - 4)
			fs:SetText(tostring(vals[ci] or ""))
			fs:Show()
		end
		for ci = #cols + 1, #tr.cells do tr.cells[ci]:Hide() end
		tr:Show()
		return yPos - 20
	end

	for _, tr in ipairs(p.teamTotals) do tr:Hide() end
	local y = hasRounds and -148 or -124
	local lastTeam
	local showTotals = teamOf ~= nil and #list <= 18
	for ri, r in ipairs(p.rows) do
		local pl = list[ri]
		if pl then
			local team = teamOf and teamOf(pl) or 0
			if lastTeam ~= nil and team ~= lastTeam then
				if showTotals then y = PaintTotalRow(p.teamTotals[1], "My Team Total", totals[0], y, false) end
				y = y - 6
			end
			local enemy = teamOf ~= nil and team == 1
			r.bg:SetColorTexture(1, enemy and 0.2 or 1, enemy and 0.2 or 1, enemy and (ri % 2 == 0 and 0.09 or 0.05) or (ri % 2 == 0 and 0.03 or 0))
			lastTeam = team
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, y)
			y = y - 18
			local info = SpecInfo(pl.spec)
			local classFile = info and info.class
			if not classFile and pl.class then local _, file = GetClassInfo(pl.class); classFile = file end
			local rc = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
			local role = RoleOfPlayer(pl)
			local nameText = RoleIcon(role, 12) .. ClassColored(pl.name or "?", classFile)
			if pl._i == m.me then nameText = "|cff" .. SUI.ACCENT_HEX .. ">|r " .. nameText end
			if activeRound and activeRound.firstDeath == pl._i then nameText = nameText .. " |cffff5555(1st)|r" end
			local parsed = SUI.MatchRecorder.Codec.ParseStats(pl.stats)
			local noRoundStats = activeRound and not activeRound.hasStats
			local dmgText = noRoundStats and "|cff777777-|r" or Short(pl.dmg)
			local healText = noRoundStats and "|cff777777-|r" or Short(pl.heal)
			local dpsText = (noRoundStats or not pl._dps) and "" or Short(math.floor(pl._dps))
			local kbText = pl.kb ~= nil and pl.kb or (noRoundStats and "|cff777777-|r" or "")
			local deathText = pl.deaths ~= nil and pl.deaths or (noRoundStats and "|cff777777-|r" or "")
			local values = { nameText, SpecIcon(pl.spec, 14) .. " " .. SpecName(pl.spec), dmgText, healText, kbText, deathText,
				dpsText, pl.int or "", pl.disp or "",
				(pl.rating and pl.rating > 0) and pl.rating or "", (pl.rchg and pl.rchg ~= 0) and Signed(pl.rchg) or "", (pl.mmr == 0) and "N/A" or pl.mmr or "" }
			for ci = #DETAIL_COLS + 1, #cols do values[ci] = parsed[cols[ci].stat] or "" end

			-- proportional class-colored bars behind Damage & Healing cells
			if not noRoundStats and pl.dmg and pl.dmg > 0 and colX[3] then
				r.dmgBar:ClearAllPoints()
				r.dmgBar:SetPoint("LEFT", r, "LEFT", colX[3] - 2, 0)
				r.dmgBar:SetWidth(math.max(2, (DETAIL_COLS[3][2] - 8) * (pl.dmg / maxDmg)))
				r.dmgBar:SetColorTexture(rc and rc.r or 0.75, rc and rc.g or 0.65, rc and rc.b or 0.35, 0.32)
				r.dmgBar:Show()
			else
				r.dmgBar:Hide()
			end
			if not noRoundStats and pl.heal and pl.heal > 0 and colX[4] then
				r.healBar:ClearAllPoints()
				r.healBar:SetPoint("LEFT", r, "LEFT", colX[4] - 2, 0)
				r.healBar:SetWidth(math.max(2, (DETAIL_COLS[4][2] - 8) * (pl.heal / maxHeal)))
				r.healBar:SetColorTexture(0.25, 0.75, 0.38, 0.32)
				r.healBar:Show()
			else
				r.healBar:Hide()
			end

			-- rich player hover tooltip (DPS, HPS, % of team, damage taken, race, role, interrupts, dispels)
			local tTot = totals[team]
			local tipLines = { SpecName(pl.spec) .. (role and ("  ·  " .. role:sub(1, 1) .. role:sub(2):lower()) or "") .. (pl.race and ("  ·  " .. pl.race) or "") }
			if not noRoundStats then
				local dPct = (tTot.dmg > 0 and pl.dmg) and string.format(" (%.0f%% of team)", pl.dmg / tTot.dmg * 100) or ""
				local hPct = (tTot.heal > 0 and pl.heal) and string.format(" (%.0f%% of team)", pl.heal / tTot.heal * 100) or ""
				tipLines[#tipLines + 1] = "Damage: " .. Short(pl.dmg or 0) .. (pl._dps and ("  (" .. Short(math.floor(pl._dps)) .. "/s)") or "") .. dPct
				tipLines[#tipLines + 1] = "Healing: " .. Short(pl.heal or 0) .. (pl._hps and ("  (" .. Short(math.floor(pl._hps)) .. "/s)") or "") .. hPct
				if pl.dtak and pl.dtak > 0 then tipLines[#tipLines + 1] = "Damage taken: " .. Short(pl.dtak) end
				if pl.int or pl.disp then
					tipLines[#tipLines + 1] = string.format("Interrupts: %d    Dispels: %d", pl.int or 0, pl.disp or 0)
				end
			end
			r.tipData = { title = ClassColored(pl.name or "?", classFile), lines = tipLines }

			for ci, col in ipairs(cols) do
				local fs = r.cells[ci] or Text(r, 11, "LEFT")
				r.cells[ci] = fs
				fs:ClearAllPoints()
				fs:SetPoint("LEFT", colX[ci], 0)
				fs:SetWidth(col[2] - 4)
				fs:SetText(tostring(values[ci] or ""))
				fs:Show()
			end
			for ci = #cols + 1, #r.cells do r.cells[ci]:Hide() end
			r:Show()
		else
			r:Hide()
		end
	end
	if showTotals and lastTeam == 1 then
		PaintTotalRow(p.teamTotals[2], "Enemy Team Total", totals[1], y, true)
	elseif showTotals and lastTeam == 0 then
		PaintTotalRow(p.teamTotals[1], "My Team Total", totals[0], y, false)
	end
end

---------------------------------------------------------------------------
-- Match Stats tab
---------------------------------------------------------------------------
local GROUP_ITEMS = {
	{ "map", "Map" }, { "comp", "Enemy comp" }, { "enemySpec", "Enemy spec" }, { "allyComp", "My team comp" },
	{ "teammate", "Teammate" }, { "opponent", "Opponent" }, { "faction", "Faction (battlegrounds)" }, { "mapFaction", "Map + faction (battlegrounds)" }, { "mySpec", "My spec" }, { "hero", "My hero talents" }, { "mmrBand", "MMR range (enemy)" },
	{ "length", "Match length" }, { "hour", "Time of day" }, { "weekday", "Day of week" },
	{ "bracket", "Bracket" }, { "char", "Character" }, { "season", "Season" },
}
local GROUP_HEADER = {
	map = "Map", comp = "Against (comp)", enemySpec = "Against (spec)", allyComp = "My team comp",
	teammate = "With", opponent = "Against", faction = "Faction", mapFaction = "Map + faction",
	mySpec = "My spec", hero = "Hero talent (spec)", mmrBand = "MMR range",
	length = "Match length", hour = "Time of day", weekday = "Day of week",
	bracket = "Bracket", char = "Character", season = "Season",
}
local ORDERED_GROUP = { weekday = true, hour = true, length = true, mmrBand = true, season = true }
local LENGTH_ORDER = { ["0-2 min"] = 1, ["3-5 min"] = 2, ["6-9 min"] = 3, ["10-14 min"] = 4, ["15+ min"] = 5 }
local STAT_COLS = { { "Group", 250 }, { "Games", 52 }, { "Win %", 56 }, { "95% range", 90 }, { "W-L", 70 }, { "Rating/game", 76 },
	{ "Avg damage", 78 }, { "Avg healing", 78 }, { "Avg length", 70 }, { "Avg queue", 70 } }
local STAT_ROWS = 15

function H.SetGroupBy(v)
	view.groupBy = v
	view.statOffset = 0
	if ORDERED_GROUP[v] then
		view.sortCol, view.sortDesc = 1, false
	elseif view.sortCol == 1 then
		view.sortCol, view.sortDesc = 2, true
	end
	if win and win.stats then H.RenderStats() end
end

-- Jumps to the Matches tab filtered to a clicked group row (e.g. a map, teammate, hero talent, or weekday).
function H.DrillDown(by, key, label)
	if by == "map" then
		filters.map = key
	elseif by == "char" then
		filters.char = key
	elseif by == "mySpec" then
		filters.spec = key
	elseif by == "season" then
		filters.season = key
	elseif by == "bracket" then
		filters.bracket = key
	else
		local plain = tostring(label or key):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		plain = plain:match("^%s*(.-)%s*$") or plain
		filters.drillBy, filters.drillKey = by, key
		filters.drillLabel = (GROUP_HEADER[by] or by) .. ": " .. plain
	end
	filters.tMin, filters.tMax, filters.sessionLabel = nil, nil, nil
	view.tab = "matches"
	view.offset = 0
	if win and win.detail then win.detail:Hide() end
	Refresh()
end

local function BuildStats(parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetAllPoints()
	p:Hide()
	p.summary = Text(p, 13, "LEFT")
	p.summary:SetPoint("TOPLEFT", 0, 0)
	p.summary:SetWidth(520)
	p.summary:SetWordWrap(true)
	p.summary:SetJustifyV("TOP")
	p.summary:SetHeight(110)
	p.summary:SetSpacing(4)

	-- rating trend (hover any point for match details; click to open that match)
	local chart = CreateFrame("Frame", nil, p)
	chart:SetSize(400, 104)
	chart:SetPoint("TOPRIGHT", -6, -2)
	Flat(chart, 0.08, 0.07, 0.05, 1)
	SUI.CreateBackdrop(chart, 0)
	chart.title = Text(chart, 11, "LEFT", { 0.7, 0.68, 0.6 })
	chart.title:SetPoint("TOPLEFT", 4, -3)
	chart.hiText = Text(chart, 10, "RIGHT", { 0.7, 0.68, 0.6 })
	chart.hiText:SetPoint("TOPRIGHT", -4, -3)
	chart.loText = Text(chart, 10, "RIGHT", { 0.7, 0.68, 0.6 })
	chart.loText:SetPoint("BOTTOMRIGHT", -4, 3)
	chart.lines = {}
	chart.dots = {}
	p.chart = chart

	local gb = Label(p, "Group by", 13)
	gb:SetPoint("TOPLEFT", 0, -122)
	p.groupBy = Dropdown(p, 180, GROUP_ITEMS, function() return view.groupBy end, H.SetGroupBy)
	p.groupBy:SetPoint("LEFT", gb, "RIGHT", 8, 0)
	local mg = Label(p, "At least", 13)
	mg:SetPoint("LEFT", p.groupBy, "RIGHT", 16, 0)
	p.minGames = Dropdown(p, 100, { { 1, "1 game" }, { 3, "3 games" }, { 5, "5 games" }, { 10, "10 games" }, { 20, "20 games" } },
		function() return view.minGames end, function(v) view.minGames = v; view.statOffset = 0; H.RenderStats() end)
	p.minGames:SetPoint("LEFT", mg, "RIGHT", 8, 0)
	local sb = Label(p, "Click any row to view those matches; click a heading to sort.", 12, { 0.65, 0.63, 0.56 })
	sb:SetPoint("LEFT", p.minGames, "RIGHT", 16, 0)
	local csv = FlatButton(p, "Export CSV", 110, function()
		W.ShowTextPopup("Match History CSV (filtered)", D.CSV(filtered, SpecName))
	end)
	csv:SetPoint("TOPRIGHT", -6, -118)

	local x = 6
	p.headers = {}
	for ci, col in ipairs(STAT_COLS) do
		local b = CreateFrame("Button", nil, p)
		b:SetSize(col[2] - 4, 18)
		b:SetPoint("TOPLEFT", x - 2, -147)
		b.text = Text(b, 12, "LEFT", ACCENT)
		b.text:SetPoint("LEFT", 2, 0)
		b.label = (ci == 1) and "Group" or col[1]
		b:SetScript("OnClick", function()
			if view.sortCol == ci then
				view.sortDesc = not view.sortDesc
			else
				view.sortCol, view.sortDesc = ci, ci ~= 1 -- names A-Z first, numbers high-low first
			end
			view.statOffset = 0
			H.RenderStats()
		end)
		b:SetScript("OnEnter", function(self) self.text:SetTextColor(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3]) end)
		b:SetScript("OnLeave", function(self) H.PaintHeaders() end)
		p.headers[ci] = b
		x = x + col[2]
	end
	p.rows = {}
	for i = 1, STAT_ROWS do
		local r = CreateFrame("Button", nil, p)
		r:SetSize(WIN_W - 40, 22)
		r:SetPoint("TOPLEFT", 0, -168 - (i - 1) * 24)
		r.bg = Flat(r, 1, 1, 1, i % 2 == 0 and 0.03 or 0)
		r.hl = r:CreateTexture(nil, "ARTWORK")
		r.hl:SetAllPoints()
		r.hl:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 0.45)
		r.hl:Hide()
		r:SetScript("OnEnter", function(self)
			self.hl:Show()
			if self.groupKey ~= nil then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText("Click to view these matches", ACCENT[1], ACCENT[2], ACCENT[3])
				GameTooltip:Show()
			end
		end)
		r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
		r:SetScript("OnClick", function(self)
			if self.groupKey ~= nil then H.DrillDown(view.groupBy, self.groupKey, self.groupLabel) end
		end)
		r.cells = {}
		local cx = 6
		for c, col in ipairs(STAT_COLS) do
			local fs = Text(r, 12, "LEFT")
			fs:SetPoint("LEFT", cx, 0)
			fs:SetWidth(col[2] - 6)
			r.cells[c] = fs
			cx = cx + col[2]
		end
		-- win-rate bar behind the win % cell
		r.bar = r:CreateTexture(nil, "BORDER")
		r.bar:SetPoint("LEFT", r.cells[3], "LEFT", -2, 0)
		r.bar:SetHeight(16)
		p.rows[i] = r
	end
	p:EnableMouseWheel(true)
	p:SetScript("OnMouseWheel", function(_, delta)
		local n = p.rowCount or 0
		view.statOffset = math.max(0, math.min(math.max(0, n - STAT_ROWS), view.statOffset - delta * 3))
		H.RenderStats()
	end)
	p.note = Text(p, 11, "LEFT", { 0.65, 0.63, 0.56 })
	p.note:SetPoint("BOTTOMLEFT", 0, 0)
	p.note:SetText("95% range: where your true win rate likely is, given the games played. Ranges that overlap aren't a real difference yet. Solo Shuffle counts rounds.")
	return p
end

-- value each stats column sorts by (95% range sorts by its low end, which rewards sample size)
local SORT_VALUE = {
	function(r) return r.label or "" end,
	function(r) return r.games end,
	function(r) return r.winRate or -1 end,
	function(r) return r.lo or -1 end,
	function(r) return r.w - r.l end,
	function(r) return r.avgNet or -math.huge end,
	function(r) return r.avgDmg or -1 end,
	function(r) return r.avgHeal or -1 end,
	function(r) return r.avgDur or -1 end,
	function(r) return r.avgQueue or -1 end,
}

function H.SortRows(rows)
	local col = view.sortCol or 2
	local desc = view.sortDesc
	if desc == nil then desc = true end
	local f = SORT_VALUE[col] or SORT_VALUE[2]
	local by = view.groupBy
	for _, r in ipairs(rows) do
		if col == 1 then
			if by == "weekday" or by == "hour" or by == "mmrBand" or by == "season" then
				r.label = tonumber(r.key) or 0
			elseif by == "length" then
				r.label = LENGTH_ORDER[r.key] or 99
			else
				-- strip color and texture codes so names sort by their text
				r.label = tostring(GroupLabel(by, r.key)):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
			end
		end
	end
	table.sort(rows, function(a, b)
		local va, vb = f(a), f(b)
		if va == vb then return a.games > b.games end
		if desc then return va > vb end
		return va < vb
	end)
end

function H.PaintHeaders()
	local p = win and win.stats
	if not (p and p.headers) then return end
	if p.headers[1] then
		p.headers[1].label = GROUP_HEADER[view.groupBy] or "Group"
	end
	for ci, b in ipairs(p.headers) do
		local active = (view.sortCol or 2) == ci
		local desc = view.sortDesc
		if desc == nil then desc = true end
		b.text:SetText(b.label .. (active and (desc and " v" or " ^") or ""))
		if active then b.text:SetTextColor(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3])
		else b.text:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3]) end
	end
end

local function DrawChart(chart, points)
	for _, l in ipairs(chart.lines) do l:Hide() end
	for _, d in ipairs(chart.dots or {}) do d:Hide() end
	local rated = {}
	for _, pt in ipairs(points or {}) do
		if pt.rating then rated[#rated + 1] = pt end
	end
	local n = #rated
	if n < 2 then
		chart.title:SetText("Rating trend (needs 2+ rated matches)")
		chart.hiText:SetText("")
		chart.loText:SetText("")
		return
	end
	local step = math.max(1, math.ceil(n / 90))
	local pts = {}
	for i = 1, n, step do pts[#pts + 1] = rated[i] end
	if pts[#pts] ~= rated[n] then pts[#pts + 1] = rated[n] end
	local lo, hi = math.huge, -math.huge
	for _, p in ipairs(pts) do lo, hi = math.min(lo, p.rating), math.max(hi, p.rating) end
	if hi == lo then hi = lo + 1 end
	local w, h = chart:GetWidth() - 44, chart:GetHeight() - 26
	chart.title:SetText(string.format("Rating trend, %d matches (click a point)", n))
	chart.hiText:SetText(hi)
	chart.loText:SetText(lo)
	for i = 1, #pts do
		local x = 6 + (i - 1) / (#pts - 1) * w
		local y = 8 + (pts[i].rating - lo) / (hi - lo) * h
		if i >= 2 then
			local l = chart.lines[i - 1]
			if not l then
				l = chart:CreateLine(nil, "ARTWORK")
				l:SetThickness(2)
				chart.lines[i - 1] = l
			end
			local x1 = 6 + (i - 2) / (#pts - 1) * w
			local y1 = 8 + (pts[i - 1].rating - lo) / (hi - lo) * h
			l:SetStartPoint("BOTTOMLEFT", chart, x1, y1)
			l:SetEndPoint("BOTTOMLEFT", chart, x, y)
			local up = pts[i].rating >= pts[i - 1].rating
			l:SetColorTexture(up and ACCENT[1] or 0.85, up and ACCENT[2] or 0.3, up and ACCENT[3] or 0.3, 1)
			l:Show()
		end
		if chart.dots then
			local d = chart.dots[i]
			if not d then
				d = CreateFrame("Button", nil, chart)
				d:SetSize(8, 8)
				d.tex = d:CreateTexture(nil, "OVERLAY")
				d.tex:SetSize(4, 4)
				d.tex:SetPoint("CENTER")
				d.tex:SetColorTexture(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3], 0)
				d:SetScript("OnEnter", function(self)
					self.tex:SetColorTexture(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3], 1)
					local pt = self.pt
					if not pt then return end
					GameTooltip:SetOwner(self, "ANCHOR_TOP")
					GameTooltip:SetText(string.format("%s  ·  %s", pt.map or "?", date("%m/%d %H:%M", pt.t)), 1, 1, 1)
					GameTooltip:AddLine(string.format("Rating: %d%s   %s", pt.rating, pt.delta and (" (" .. Signed(pt.delta) .. ")") or "", ResultText(pt.summary)), 0.9, 0.88, 0.82)
					if pt.mmr then GameTooltip:AddLine("MMR: " .. pt.mmr, 0.6, 0.8, 1) end
					GameTooltip:AddLine("Click to open match", ACCENT[1], ACCENT[2], ACCENT[3])
					GameTooltip:Show()
				end)
				d:SetScript("OnLeave", function(self) self.tex:SetColorTexture(1, 1, 1, 0); GameTooltip:Hide() end)
				d:SetScript("OnClick", function(self) if self.pt and self.pt.summary then H.ShowDetail(self.pt.summary, "stats") end end)
				chart.dots[i] = d
			end
			d.pt = pts[i]
			d:ClearAllPoints()
			d:SetPoint("CENTER", chart, "BOTTOMLEFT", x, y)
			d:Show()
		end
	end
end

function H.RenderStats()
	local p = win.stats
	local all = D.Aggregate(filtered)
	local bestW, bestL, cur, curType = D.Streaks(filtered)
	local lines = {}
	if all.games == 0 then
		lines[1] = "No matches with these filters."
	else
		local shuffleOnly = filters.bracket == "shuffle" or filters.bracket == "shuffleAll"
		lines[#lines + 1] = string.format("|cff%s%d matches|r   %d wins, %d losses%s   %s %s (95%%: %s - %s)",
			SUI.ACCENT_HEX, all.games, all.w, all.l, all.d > 0 and (", " .. all.d .. " draws") or "",
			shuffleOnly and "Round win rate" or "Win rate", Pct(all.winRate), Pct(all.lo), Pct(all.hi))
		local latest
		for _, s in ipairs(filtered) do if s.ratingAfter then latest = s break end end
		local peak
		for _, s in ipairs(filtered) do if s.ratingAfter and (not peak or s.ratingAfter > peak) then peak = s.ratingAfter end end
		if all.rated > 0 then
			lines[#lines + 1] = string.format("Rating: net %s over %d rated (%s per game)%s%s", Signed(all.net), all.rated, Signed(all.avgNet),
				latest and ("   current " .. latest.ratingAfter .. " (" .. (BRACKET_LABEL[latest.bracket] or "") .. ")") or "", peak and ("   peak " .. peak) or "")
		end
		lines[#lines + 1] = string.format("Average: %s damage, %s healing, %s long, %.1f killing blows, %.1f deaths%s",
			Short(all.avgDmg and math.floor(all.avgDmg)), Short(all.avgHeal and math.floor(all.avgHeal)), Clock(all.avgDur and math.floor(all.avgDur)),
			all.kb / all.games, all.deaths / all.games,
			all.avgQueue and string.format(", %s in queue (%d with a queue time)", Clock(math.floor(all.avgQueue)), all.queueN) or "")
		lines[#lines + 1] = string.format("Streaks: best %d wins, worst %d losses, now %d %s", bestW, bestL, cur, curType == "W" and "wins" or curType == "L" and "losses" or "")
		-- best and worst map with enough games
		local maps = D.Group(filtered, "map")
		local best, worst
		for _, r in ipairs(maps) do
			if r.games >= 5 and r.winRate then
				if not best or r.winRate > best.winRate then best = r end
				if not worst or r.winRate < worst.winRate then worst = r end
			end
		end
		if best and worst and best ~= worst then
			lines[#lines + 1] = string.format("Best map: %s %s (%d)   Worst map: %s %s (%d)", best.key, Pct(best.winRate), best.games, worst.key, Pct(worst.winRate), worst.games)
		end
	end
	p.summary:SetText(table.concat(lines, "\n"))
	DrawChart(p.chart, D.RatingPoints(filtered))

	local rows = {}
	for _, r in ipairs(D.Group(filtered, view.groupBy)) do if r.games >= view.minGames then rows[#rows + 1] = r end end
	-- the search box also narrows the groups: searching a player while grouped by teammate or
	-- opponent shows that player's row, not everyone who shared a match with them
	local q = filters.search and filters.search ~= "" and filters.search:lower()
	if q then
		local hits = {}
		for _, r in ipairs(rows) do
			local label = tostring(GroupLabel(view.groupBy, r.key)):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
			if label:find(q, 1, true) or tostring(r.key):lower():find(q, 1, true) then hits[#hits + 1] = r end
		end
		if #hits > 0 then rows = hits end
	end
	H.SortRows(rows)
	H.PaintHeaders()
	p.rowCount = #rows
	for i, r in ipairs(p.rows) do
		local g = rows[view.statOffset + i]
		if g then
			local c = r.cells
			local lbl = GroupLabel(view.groupBy, g.key)
			r.groupKey, r.groupLabel = g.key, lbl
			c[1]:SetText(lbl)
			c[2]:SetText(g.games)
			c[3]:SetText(Pct(g.winRate))
			c[4]:SetText(g.lo and (Pct(g.lo) .. " - " .. Pct(g.hi)) or "")
			c[5]:SetText(g.w .. "-" .. g.l)
			c[6]:SetText(g.avgNet and Signed(g.avgNet) or "")
			c[7]:SetText(Short(g.avgDmg and math.floor(g.avgDmg)))
			c[8]:SetText(Short(g.avgHeal and math.floor(g.avgHeal)))
			c[9]:SetText(Clock(g.avgDur and math.floor(g.avgDur)))
			c[10]:SetText(Clock(g.avgQueue and math.floor(g.avgQueue)))
			local wr = g.winRate or 0
			r.bar:SetWidth(math.max(1, 52 * wr))
			local good = wr >= 0.5
			r.bar:SetColorTexture(good and 0.25 or 0.6, good and 0.55 or 0.2, good and 0.2 or 0.2, 0.55)
			r:Show()
		else
			r.groupKey, r.groupLabel = nil, nil
			r:Hide()
		end
	end
	H.UpdateCount()
end

---------------------------------------------------------------------------
-- Charts & Sessions tab (native WoW vector charts, heatmap, tilt detector, histograms)
---------------------------------------------------------------------------
local SHORT_DAYS = { [0] = "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
local TIME_BLOCKS = { "12a-4a", "4a-8a", "8a-12p", "12p-4p", "4p-8p", "8p-12a" }
local MILESTONES = { 1400, 1600, 1800, 1950, 2100, 2400 }

local function HeatColor(wr, games)
	if not wr or games == 0 then return 0.11, 0.10, 0.09, 0.85 end
	local alpha = math.min(0.90, 0.38 + math.min(games, 12) * 0.043)
	if wr >= 0.55 then return 0.18, 0.62, 0.28, alpha
	elseif wr >= 0.45 then return 0.68, 0.56, 0.18, alpha
	else return 0.72, 0.20, 0.18, alpha end
end

local function ChartPanel(parent, w, h, titleText)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(w, h)
	Flat(f, 0.08, 0.07, 0.05, 1)
	SUI.CreateBackdrop(f, 0)
	f.title = Text(f, 12, "LEFT", BRAND.cream)
	f.title:SetPoint("TOPLEFT", 8, -6)
	f.title:SetText(titleText)
	return f
end

local function BuildCharts(parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetAllPoints()
	p:Hide()

	-- 1. Top-left: Interactive Performance Chart (Rating / MMR / Both / Rolling Win %)
	local perf = ChartPanel(p, 560, 246, "Performance trend")
	perf:SetPoint("TOPLEFT", 0, 0)
	perf.modeBtns = {}
	local modes = { { "rating", "Rating" }, { "mmr", "MMR" }, { "both", "Both" }, { "winrate", "Win % (10g)" } }
	local mx = -6
	for i = #modes, 1, -1 do
		local def = modes[i]
		local bw = def[1] == "winrate" and 78 or 50
		local b = FlatButton(perf, def[2], bw, function()
			view.chartMode = def[1]
			H.RenderCharts()
		end)
		b:SetHeight(18)
		b:SetPoint("TOPRIGHT", mx, -4)
		b.mode = def[1]
		perf.modeBtns[def[1]] = b
		mx = mx - bw - 4
	end
	perf.hiText = Text(perf, 10, "RIGHT", { 0.72, 0.70, 0.64 })
	perf.hiText:SetPoint("TOPRIGHT", -6, -28)
	perf.midText = Text(perf, 10, "RIGHT", { 0.55, 0.53, 0.48 })
	perf.midText:SetPoint("RIGHT", perf, "RIGHT", -6, -8)
	perf.loText = Text(perf, 10, "RIGHT", { 0.72, 0.70, 0.64 })
	perf.loText:SetPoint("BOTTOMRIGHT", -6, 18)
	perf.legend = Text(perf, 10, "LEFT", { 0.65, 0.63, 0.56 })
	perf.legend:SetPoint("BOTTOMLEFT", 8, 4)
	perf.lines, perf.lines2, perf.guides, perf.guideLabels, perf.dots = {}, {}, {}, {}, {}
	p.perf = perf

	-- 2. Top-right: Play Sessions & Tilt Detector (Momentum)
	local sess = ChartPanel(p, 414, 246, "Sessions & momentum")
	sess:SetPoint("TOPRIGHT", 0, 0)
	sess.momBoxes = {}
	local momDefs = {
		{ "first", "1st game" }, { "afterWin", "After win" }, { "afterLoss", "After loss" }, { "after2Losses", "2+ losses" },
	}
	for i, md in ipairs(momDefs) do
		local box = CreateFrame("Frame", nil, sess)
		box:SetSize(96, 42)
		box:SetPoint("TOPLEFT", 8 + (i - 1) * 100, -26)
		box.bg = Flat(box, 0.13, 0.11, 0.09, 1)
		SUI.CreateBackdrop(box, 0)
		box.lbl = Text(box, 10, "CENTER", { 0.72, 0.70, 0.64 })
		box.lbl:SetPoint("TOP", 0, -4)
		box.lbl:SetText(md[2])
		box.val = Text(box, 14, "CENTER", BRAND.cream)
		box.val:SetPoint("BOTTOM", 0, 5)
		box.key = md[1]
		sess.momBoxes[i] = box
	end
	sess.subTitle = Text(sess, 11, "LEFT", ACCENT)
	sess.subTitle:SetPoint("TOPLEFT", 8, -76)
	sess.subTitle:SetText("Recent sessions (45m+ gap  ·  click to view matches)")
	sess.rows = {}
	for i = 1, 7 do
		local r = CreateFrame("Button", nil, sess)
		r:SetSize(398, 20)
		r:SetPoint("TOPLEFT", 8, -94 - (i - 1) * 21)
		r.bg = Flat(r, 1, 1, 1, i % 2 == 0 and 0.04 or 0.01)
		r.hl = r:CreateTexture(nil, "ARTWORK")
		r.hl:SetAllPoints()
		r.hl:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 0.45)
		r.hl:Hide()
		r:SetScript("OnEnter", function(self) self.hl:Show() end)
		r:SetScript("OnLeave", function(self) self.hl:Hide() end)
		r:SetScript("OnClick", function(self)
			if not self.sessData then return end
			filters.drillBy, filters.drillKey, filters.drillLabel = nil, nil, nil
			filters.tMin, filters.tMax = self.sessData.startT, self.sessData.endT
			filters.sessionLabel = "Session " .. date("%m/%d %H:%M", self.sessData.startT)
			view.tab = "matches"
			view.offset = 0
			if win.detail then win.detail:Hide() end
			Refresh()
		end)
		r.when = Text(r, 11, "LEFT", BRAND.cream); r.when:SetPoint("LEFT", 4, 0); r.when:SetWidth(94)
		r.wl = Text(r, 11, "LEFT"); r.wl:SetPoint("LEFT", 100, 0); r.wl:SetWidth(76)
		r.net = Text(r, 11, "LEFT"); r.net:SetPoint("LEFT", 178, 0); r.net:SetWidth(58)
		r.span = Text(r, 11, "LEFT", { 0.72, 0.70, 0.64 }); r.span:SetPoint("LEFT", 240, 0); r.span:SetWidth(68)
		r.q = Text(r, 11, "RIGHT", { 0.65, 0.63, 0.56 }); r.q:SetPoint("RIGHT", -4, 0); r.q:SetWidth(86)
		sess.rows[i] = r
	end
	p.sess = sess

	-- 3. Bottom-left: Day x Time-of-Day Win-Rate Heatmap
	local heat = ChartPanel(p, 560, 286, "Win rate by day & time of day")
	heat:SetPoint("BOTTOMLEFT", 0, 0)
	heat.sub = Text(heat, 10, "RIGHT", { 0.62, 0.60, 0.54 })
	heat.sub:SetPoint("TOPRIGHT", -8, -7)
	heat.sub:SetText("Click any cell to filter by day")
	local cw, ch = 80, 32
	for b = 1, 6 do
		local hdr = Text(heat, 10, "CENTER", ACCENT)
		hdr:SetPoint("TOPLEFT", 58 + (b - 1) * (cw + 2), -26)
		hdr:SetWidth(cw)
		hdr:SetText(TIME_BLOCKS[b])
	end
	heat.cells = {}
	for d = 0, 6 do
		local dl = Text(heat, 11, "RIGHT", BRAND.cream)
		dl:SetPoint("TOPLEFT", 6, -42 - d * (ch + 2) - 9)
		dl:SetWidth(46)
		dl:SetText(SHORT_DAYS[d])
		heat.cells[d] = {}
		for b = 1, 6 do
			local c = CreateFrame("Button", nil, heat)
			c:SetSize(cw, ch)
			c:SetPoint("TOPLEFT", 58 + (b - 1) * (cw + 2), -42 - d * (ch + 2))
			c.bg = Flat(c, 0.11, 0.10, 0.09, 0.85)
			c.txt = Text(c, 11, "CENTER", { 1, 1, 1 })
			c.txt:SetPoint("CENTER", 0, 4)
			c.cnt = Text(c, 9, "CENTER", { 0.82, 0.80, 0.74 })
			c.cnt:SetPoint("BOTTOM", 0, 2)
			c.day, c.block = d, b
			c:SetScript("OnEnter", function(self)
				local data = self.data
				if not data or data.games == 0 then return end
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:SetText(string.format("%s  %s", WEEKDAYS[self.day], TIME_BLOCKS[self.block]), 1, 1, 1)
				GameTooltip:AddLine(string.format("Win rate: %s  (%dW-%dL, %d games)", Pct(data.winRate), data.w, data.l, data.games), 0.9, 0.88, 0.82)
				GameTooltip:AddLine("Click to filter Matches to " .. WEEKDAYS[self.day], ACCENT[1], ACCENT[2], ACCENT[3])
				GameTooltip:Show()
			end)
			c:SetScript("OnLeave", function() GameTooltip:Hide() end)
			c:SetScript("OnClick", function(self)
				if self.data and self.data.games > 0 then H.DrillDown("weekday", self.day, WEEKDAYS[self.day]) end
			end)
			heat.cells[d][b] = c
		end
	end
	p.heat = heat

	-- 4. Bottom-right: Solo Shuffle 0-6 Distribution & First Death / Top Maps Bar Chart
	local dist = ChartPanel(p, 414, 286, "Map win rates")
	dist:SetPoint("BOTTOMRIGHT", 0, 0)
	dist.btnMaps = FlatButton(dist, "Top Maps", 74, function() view.distMode = "maps"; H.RenderCharts() end)
	dist.btnMaps:SetHeight(18)
	dist.btnMaps:SetPoint("TOPRIGHT", -6, -4)
	dist.btnShuffle = FlatButton(dist, "Shuffle 0-6", 82, function() view.distMode = "shuffle"; H.RenderCharts() end)
	dist.btnShuffle:SetHeight(18)
	dist.btnShuffle:SetPoint("RIGHT", dist.btnMaps, "LEFT", -4, 0)

	-- Shuffle 0-6 vertical bars + First Death bar
	local shuf = CreateFrame("Frame", nil, dist)
	shuf:SetAllPoints()
	shuf.bars = {}
	for i = 0, 6 do
		local bw = 46
		local x = 18 + i * 55
		local bar = shuf:CreateTexture(nil, "ARTWORK")
		bar:SetWidth(bw)
		bar:SetPoint("BOTTOMLEFT", x, 92)
		local col = i > 3 and { 0.25, 0.72, 0.35 } or i == 3 and { 0.72, 0.68, 0.35 } or { 0.80, 0.28, 0.25 }
		bar:SetColorTexture(col[1], col[2], col[3], 0.88)
		local cnt = Text(shuf, 11, "CENTER", BRAND.cream)
		cnt:SetWidth(bw)
		local lbl = Text(shuf, 11, "CENTER", { 0.8, 0.78, 0.7 })
		lbl:SetPoint("BOTTOMLEFT", x, 74)
		lbl:SetWidth(bw)
		lbl:SetText(i .. "-" .. (6 - i))
		shuf.bars[i] = { bar = bar, cnt = cnt, lbl = lbl, x = x }
	end
	shuf.fdTitle = Text(shuf, 11, "LEFT", ACCENT)
	shuf.fdTitle:SetPoint("BOTTOMLEFT", 12, 48)
	shuf.fdTitle:SetText("First death breakdown")
	shuf.fdBg = CreateFrame("Frame", nil, shuf)
	shuf.fdBg:SetSize(390, 16)
	shuf.fdBg:SetPoint("BOTTOMLEFT", 12, 26)
	Flat(shuf.fdBg, 0.14, 0.13, 0.11, 1)
	shuf.fdMe = shuf.fdBg:CreateTexture(nil, "ARTWORK"); shuf.fdMe:SetColorTexture(0.85, 0.25, 0.25, 0.9)
	shuf.fdAlly = shuf.fdBg:CreateTexture(nil, "ARTWORK"); shuf.fdAlly:SetColorTexture(0.85, 0.60, 0.20, 0.9)
	shuf.fdEnemy = shuf.fdBg:CreateTexture(nil, "ARTWORK"); shuf.fdEnemy:SetColorTexture(0.25, 0.72, 0.35, 0.9)
	shuf.fdLegend = Text(shuf, 10, "LEFT", { 0.8, 0.78, 0.72 })
	shuf.fdLegend:SetPoint("BOTTOMLEFT", 12, 8)
	shuf.empty = Text(shuf, 12, "CENTER", { 0.6, 0.58, 0.52 })
	shuf.empty:SetPoint("CENTER", 0, 10)
	dist.shuf = shuf

	-- Top Maps horizontal win-rate bars
	local maps = CreateFrame("Frame", nil, dist)
	maps:SetAllPoints()
	maps.midLine = maps:CreateTexture(nil, "OVERLAY")
	maps.midLine:SetColorTexture(1, 1, 1, 0.22)
	maps.midLine:SetSize(1, 224)
	maps.midLine:SetPoint("TOPLEFT", 168 + 90, -34) -- 50% line inside the 180px bar track
	maps.rows = {}
	for i = 1, 8 do
		local r = CreateFrame("Button", nil, maps)
		r:SetSize(398, 24)
		r:SetPoint("TOPLEFT", 8, -36 - (i - 1) * 28)
		r.hl = r:CreateTexture(nil, "BACKGROUND")
		r.hl:SetAllPoints()
		r.hl:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 0.4)
		r.hl:Hide()
		r:SetScript("OnEnter", function(self) self.hl:Show() end)
		r:SetScript("OnLeave", function(self) self.hl:Hide() end)
		r:SetScript("OnClick", function(self) if self.mapName then H.DrillDown("map", self.mapName, self.mapName) end end)
		r.name = Text(r, 11, "LEFT", BRAND.cream); r.name:SetPoint("LEFT", 2, 0); r.name:SetWidth(154)
		r.track = r:CreateTexture(nil, "BORDER"); r.track:SetSize(180, 14); r.track:SetPoint("LEFT", 160, 0); r.track:SetColorTexture(0.14, 0.13, 0.11, 1)
		r.bar = r:CreateTexture(nil, "ARTWORK"); r.bar:SetHeight(14); r.bar:SetPoint("LEFT", 160, 0)
		r.pct = Text(r, 11, "RIGHT"); r.pct:SetPoint("RIGHT", -2, 0); r.pct:SetWidth(54)
		maps.rows[i] = r
	end
	maps.empty = Text(maps, 12, "CENTER", { 0.6, 0.58, 0.52 })
	maps.empty:SetPoint("CENTER")
	dist.maps = maps
	p.dist = dist
	return p
end

local function DrawPerfChart(perf, list)
	local mode = view.chartMode or "rating"
	for k, b in pairs(perf.modeBtns) do b:SetSelected(k == mode) end
	for _, l in ipairs(perf.lines) do l:Hide() end
	for _, l in ipairs(perf.lines2) do l:Hide() end
	for _, g in ipairs(perf.guides) do g:Hide() end
	for _, gl in ipairs(perf.guideLabels) do gl:Hide() end
	for _, d in ipairs(perf.dots) do d:Hide() end

	local w, h = perf:GetWidth() - 56, perf:GetHeight() - 56
	local x0, y0 = 10, 22
	local function addGuide(idx, yVal, lo, hi, label, color)
		local y = y0 + (yVal - lo) / (hi - lo) * h
		local g = perf.guides[idx]
		if not g then
			g = perf:CreateLine(nil, "BACKGROUND")
			g:SetThickness(1)
			perf.guides[idx] = g
		end
		g:SetStartPoint("BOTTOMLEFT", perf, x0, y)
		g:SetEndPoint("BOTTOMLEFT", perf, x0 + w, y)
		g:SetColorTexture(color[1], color[2], color[3], color[4] or 0.25)
		g:Show()
		local gl = perf.guideLabels[idx]
		if not gl then
			gl = Text(perf, 9, "LEFT", { color[1], color[2], color[3] })
			perf.guideLabels[idx] = gl
		end
		gl:ClearAllPoints()
		gl:SetPoint("BOTTOMLEFT", perf, "BOTTOMLEFT", x0 + w + 4, y - 4)
		gl:SetText(label)
		gl:Show()
	end

	if mode == "winrate" then
		local pts = D.RollingWinRate(list, 10)
		if #pts < 2 then
			perf.title:SetText("Rolling win rate (needs 2+ matches)")
			perf.hiText:SetText(""); perf.midText:SetText(""); perf.loText:SetText(""); perf.legend:SetText("")
			return
		end
		local step = math.max(1, math.ceil(#pts / 100))
		local sampled = {}
		for i = 1, #pts, step do sampled[#sampled + 1] = pts[i] end
		if sampled[#sampled] ~= pts[#pts] then sampled[#sampled + 1] = pts[#pts] end
		perf.title:SetText(string.format("Rolling 10-game win rate (%d matches)", #pts))
		perf.hiText:SetText("100%"); perf.midText:SetText("50%"); perf.loText:SetText("0%")
		perf.legend:SetText("Green >= 50%   ·   Red < 50%   ·   Click any point to open match")
		addGuide(1, 0.5, 0, 1, "50%", { 1, 1, 1, 0.28 })
		for i = 1, #sampled do
			local x = x0 + (i - 1) / (#sampled - 1) * w
			local y = y0 + sampled[i].rate * h
			if i >= 2 then
				local l = perf.lines[i - 1] or perf:CreateLine(nil, "ARTWORK")
				l:SetThickness(2)
				perf.lines[i - 1] = l
				local x1 = x0 + (i - 2) / (#sampled - 1) * w
				local y1 = y0 + sampled[i - 1].rate * h
				l:SetStartPoint("BOTTOMLEFT", perf, x1, y1)
				l:SetEndPoint("BOTTOMLEFT", perf, x, y)
				local up = sampled[i].rate >= 0.5
				l:SetColorTexture(up and ACCENT[1] or 0.85, up and ACCENT[2] or 0.3, up and ACCENT[3] or 0.3, 1)
				l:Show()
			end
			local d = perf.dots[i]
			if not d then
				d = CreateFrame("Button", nil, perf)
				d:SetSize(8, 8)
				d.tex = d:CreateTexture(nil, "OVERLAY")
				d.tex:SetSize(5, 5); d.tex:SetPoint("CENTER"); d.tex:SetColorTexture(1, 1, 1, 0)
				d:SetScript("OnEnter", function(self)
					self.tex:SetColorTexture(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3], 1)
					if not self.tip then return end
					GameTooltip:SetOwner(self, "ANCHOR_TOP")
					GameTooltip:SetText(self.tip.head, 1, 1, 1)
					for _, ln in ipairs(self.tip.lines) do GameTooltip:AddLine(ln, 0.9, 0.88, 0.82) end
					GameTooltip:Show()
				end)
				d:SetScript("OnLeave", function(self) self.tex:SetColorTexture(1, 1, 1, 0); GameTooltip:Hide() end)
				d:SetScript("OnClick", function(self) if self.summary then H.ShowDetail(self.summary, "charts") end end)
				perf.dots[i] = d
			end
			local p0 = sampled[i]
			d.summary = p0.summary
			d.tip = {
				head = string.format("%s  ·  %s", p0.summary.map or "?", date("%m/%d %H:%M", p0.summary.t)),
				lines = { string.format("Rolling win rate: %s (%d/%d)", Pct(p0.rate), p0.wins, p0.total), "Match result: " .. ResultText(p0.summary), "Click to open match" },
			}
			d:ClearAllPoints()
			d:SetPoint("CENTER", perf, "BOTTOMLEFT", x, y)
			d:Show()
		end
		return
	end

	local raw = D.RatingPoints(list)
	local pts = {}
	for _, pt in ipairs(raw) do
		if (mode == "rating" and pt.rating) or (mode == "mmr" and pt.mmr) or (mode == "both" and (pt.rating or pt.mmr)) then
			pts[#pts + 1] = pt
		end
	end
	if #pts < 2 then
		perf.title:SetText((mode == "mmr" and "MMR" or "Rating") .. " trend (needs 2+ rated matches)")
		perf.hiText:SetText(""); perf.midText:SetText(""); perf.loText:SetText(""); perf.legend:SetText("")
		return
	end
	local step = math.max(1, math.ceil(#pts / 100))
	local sampled = {}
	for i = 1, #pts, step do sampled[#sampled + 1] = pts[i] end
	if sampled[#sampled] ~= pts[#pts] then sampled[#sampled + 1] = pts[#pts] end

	local lo, hi, peak = math.huge, -math.huge, nil
	for _, pt in ipairs(sampled) do
		if (mode == "rating" or mode == "both") and pt.rating then
			lo, hi = math.min(lo, pt.rating), math.max(hi, pt.rating)
			if not peak or pt.rating > peak then peak = pt.rating end
		end
		if (mode == "mmr" or mode == "both") and pt.mmr then
			lo, hi = math.min(lo, pt.mmr), math.max(hi, pt.mmr)
		end
	end
	if hi == lo then hi = lo + 10 end
	local pad = math.max(10, math.floor((hi - lo) * 0.08))
	lo, hi = lo - pad, hi + pad

	perf.title:SetText(string.format("%s trend (%d matches%s)",
		mode == "both" and "Rating & MMR" or (mode == "mmr" and "MMR" or "Rating"), #pts, peak and (", peak " .. peak) or ""))
	perf.hiText:SetText(math.floor(hi))
	perf.midText:SetText(math.floor((lo + hi) / 2))
	perf.loText:SetText(math.floor(lo))
	perf.legend:SetText(mode == "both"
		and ("|cff" .. SUI.ACCENT_HEX .. "Rating|r   ·   |cff5aaaffMMR|r   ·   Click any point to open match")
		or "Hover any point for details   ·   Click to open match")

	local gi = 0
	for _, ms in ipairs(MILESTONES) do
		if ms > lo and ms < hi then
			gi = gi + 1
			addGuide(gi, ms, lo, hi, tostring(ms), { 1, 1, 1, 0.16 })
		end
	end
	if peak and peak > lo and peak < hi then
		gi = gi + 1
		addGuide(gi, peak, lo, hi, "Peak " .. peak, { ACCENT[1], ACCENT[2], ACCENT[3], 0.35 })
	end

	local prevRx, prevRy, prevMx, prevMy
	local l1i, l2i = 0, 0
	for i, pt in ipairs(sampled) do
		local x = x0 + (i - 1) / (#sampled - 1) * w
		local yDot
		if (mode == "rating" or mode == "both") and pt.rating then
			local y = y0 + (pt.rating - lo) / (hi - lo) * h
			yDot = y
			if prevRx then
				l1i = l1i + 1
				local l = perf.lines[l1i] or perf:CreateLine(nil, "ARTWORK")
				l:SetThickness(2)
				perf.lines[l1i] = l
				l:SetStartPoint("BOTTOMLEFT", perf, prevRx, prevRy)
				l:SetEndPoint("BOTTOMLEFT", perf, x, y)
				if mode == "both" then
					l:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
				else
					local up = y >= prevRy
					l:SetColorTexture(up and ACCENT[1] or 0.85, up and ACCENT[2] or 0.3, up and ACCENT[3] or 0.3, 1)
				end
				l:Show()
			end
			prevRx, prevRy = x, y
		end
		if (mode == "mmr" or mode == "both") and pt.mmr then
			local y = y0 + (pt.mmr - lo) / (hi - lo) * h
			if not yDot then yDot = y end
			if prevMx then
				l2i = l2i + 1
				local l = perf.lines2[l2i] or perf:CreateLine(nil, "ARTWORK")
				l:SetThickness(mode == "both" and 1.5 or 2)
				perf.lines2[l2i] = l
				l:SetStartPoint("BOTTOMLEFT", perf, prevMx, prevMy)
				l:SetEndPoint("BOTTOMLEFT", perf, x, y)
				l:SetColorTexture(0.35, 0.67, 1.0, mode == "both" and 0.85 or 1)
				l:Show()
			end
			prevMx, prevMy = x, y
		end
		if yDot then
			local d = perf.dots[i]
			if not d then
				d = CreateFrame("Button", nil, perf)
				d:SetSize(8, 8)
				d.tex = d:CreateTexture(nil, "OVERLAY")
				d.tex:SetSize(5, 5); d.tex:SetPoint("CENTER"); d.tex:SetColorTexture(1, 1, 1, 0)
				d:SetScript("OnEnter", function(self)
					self.tex:SetColorTexture(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3], 1)
					if not self.tip then return end
					GameTooltip:SetOwner(self, "ANCHOR_TOP")
					GameTooltip:SetText(self.tip.head, 1, 1, 1)
					for _, ln in ipairs(self.tip.lines) do GameTooltip:AddLine(ln, 0.9, 0.88, 0.82) end
					GameTooltip:Show()
				end)
				d:SetScript("OnLeave", function(self) self.tex:SetColorTexture(1, 1, 1, 0); GameTooltip:Hide() end)
				d:SetScript("OnClick", function(self) if self.summary then H.ShowDetail(self.summary, "charts") end end)
				perf.dots[i] = d
			end
			local tLines = { ResultText(pt.summary) }
			if pt.rating then tLines[#tLines + 1] = "Rating: " .. pt.rating .. (pt.delta and (" (" .. Signed(pt.delta) .. ")") or "") end
			if pt.mmr then tLines[#tLines + 1] = "MMR: " .. pt.mmr end
			tLines[#tLines + 1] = "Click to open match"
			d.summary = pt.summary
			d.tip = { head = string.format("%s  ·  %s", pt.map or "?", date("%m/%d %H:%M", pt.t)), lines = tLines }
			d:ClearAllPoints()
			d:SetPoint("CENTER", perf, "BOTTOMLEFT", x, yDot)
			d:Show()
		end
	end
end

function H.RenderCharts()
	local p = win and win.charts
	if not p then return end
	DrawPerfChart(p.perf, filtered)

	-- Momentum & Sessions
	local mom = D.Momentum(filtered)
	for _, box in ipairs(p.sess.momBoxes) do
		local b = mom[box.key]
		if b and b.winRate then
			box.val:SetText(Pct(b.winRate))
			local good = b.winRate >= 0.5
			box.val:SetTextColor(good and 0.40 or 1.0, good and 0.95 or 0.42, good and 0.45 or 0.38)
		else
			box.val:SetText("-")
			box.val:SetTextColor(0.55, 0.53, 0.48)
		end
	end
	local sessions = D.Sessions(filtered)
	for i, r in ipairs(p.sess.rows) do
		local s = sessions[i]
		if s then
			r.sessData = s
			r.when:SetText(date("%m/%d %H:%M", s.startT))
			r.wl:SetText(string.format("%d-%d (%s)", s.w, s.l, Pct(s.winRate)))
			r.net:SetText(s.rated > 0 and Signed(s.net) or "")
			local mins = math.max(1, math.floor((s.span or 0) / 60 + 0.5))
			r.span:SetText(mins >= 60 and string.format("%dh %dm", math.floor(mins / 60), mins % 60) or (mins .. "m"))
			r.q:SetText(s.avgQueue and ("Q " .. Clock(math.floor(s.avgQueue))) or (s.games .. "g"))
			r:Show()
		else
			r.sessData = nil
			r:Hide()
		end
	end

	-- Day x Time-of-Day Heatmap
	local grid = D.Heatmap(filtered)
	for d = 0, 6 do
		for b = 1, 6 do
			local cell = p.heat.cells[d][b]
			local data = grid[d][b]
			cell.data = data
			local r, g, bl, a = HeatColor(data.winRate, data.games)
			cell.bg:SetColorTexture(r, g, bl, a)
			if data.games > 0 then
				cell.txt:SetText(Pct(data.winRate))
				cell.cnt:SetText(data.games .. "g")
			else
				cell.txt:SetText("")
				cell.cnt:SetText("")
			end
		end
	end

	-- Bottom-right: Shuffle 0-6 Histogram + First Death OR Top Maps horizontal bars
	local distData = D.ShuffleDist(filtered)
	local dmode = view.distMode
	if dmode == "auto" then
		dmode = (distData.total > 0 and (filters.bracket == "shuffle" or filters.bracket == "shuffleAll" or filters.bracket == "shuffle-u")) and "shuffle" or "maps"
	end
	p.dist.btnShuffle:SetSelected(dmode == "shuffle")
	p.dist.btnMaps:SetSelected(dmode == "maps")
	if dmode == "shuffle" then
		p.dist.title:SetText("Solo Shuffle finishes (" .. distData.total .. ")")
		p.dist.maps:Hide()
		p.dist.shuf:Show()
		local sh = p.dist.shuf
		local maxC = 0
		for i = 0, 6 do if distData.counts[i] > maxC then maxC = distData.counts[i] end end
		sh.empty:SetText(distData.total == 0 and "No Solo Shuffle matches in current filter." or "")
		for i = 0, 6 do
			local slot = sh.bars[i]
			local c = distData.counts[i]
			if maxC > 0 and c > 0 then
				local bh = math.max(6, math.floor(136 * (c / maxC)))
				slot.bar:SetHeight(bh)
				slot.bar:Show()
				slot.cnt:ClearAllPoints()
				slot.cnt:SetPoint("BOTTOMLEFT", slot.x, 94 + bh)
				slot.cnt:SetText(c)
			else
				slot.bar:Hide()
				slot.cnt:SetText("")
			end
		end
		if distData.fdTotal > 0 then
			local wTot = 390
			local pMe = distData.fdMe / distData.fdTotal
			local pAlly = distData.fdAlly / distData.fdTotal
			local pFoe = distData.fdEnemy / distData.fdTotal
			local wMe = math.floor(wTot * pMe)
			local wAlly = math.floor(wTot * pAlly)
			local wFoe = math.max(0, wTot - wMe - wAlly)
			sh.fdMe:ClearAllPoints(); sh.fdMe:SetPoint("TOPLEFT"); sh.fdMe:SetSize(math.max(0, wMe), 16); sh.fdMe:SetShown(wMe > 0)
			sh.fdAlly:ClearAllPoints(); sh.fdAlly:SetPoint("TOPLEFT", wMe, 0); sh.fdAlly:SetSize(math.max(0, wAlly), 16); sh.fdAlly:SetShown(wAlly > 0)
			sh.fdEnemy:ClearAllPoints(); sh.fdEnemy:SetPoint("TOPLEFT", wMe + wAlly, 0); sh.fdEnemy:SetSize(math.max(0, wFoe), 16); sh.fdEnemy:SetShown(wFoe > 0)
			sh.fdLegend:SetText(string.format("|cffff6666You %s|r   ·   |cffffb040Teammate %s|r   ·   |cff55ff55Enemy %s|r  (%d rounds)",
				Pct(pMe), Pct(pAlly), Pct(pFoe), distData.fdTotal))
		else
			sh.fdMe:Hide(); sh.fdAlly:Hide(); sh.fdEnemy:Hide()
			sh.fdLegend:SetText("|cff888888No first-death round data yet (recorded on new Shuffle games).|r")
		end
	else
		p.dist.title:SetText("Top maps (click to view matches)")
		p.dist.shuf:Hide()
		p.dist.maps:Show()
		local mrows = D.Group(filtered, "map")
		p.dist.maps.empty:SetText(#mrows == 0 and "No matches in current filter." or "")
		p.dist.maps.midLine:SetShown(#mrows > 0)
		for i, r in ipairs(p.dist.maps.rows) do
			local g = mrows[i]
			if g then
				r.mapName = g.key
				r.name:SetText(string.format("%s (%d)", tostring(g.key), g.games))
				local wr = g.winRate or 0
				r.bar:SetWidth(math.max(2, 180 * wr))
				local good = wr >= 0.5
				r.bar:SetColorTexture(good and 0.25 or 0.75, good and 0.68 or 0.25, good and 0.32 or 0.22, 0.85)
				r.pct:SetText(Pct(g.winRate))
				r.pct:SetTextColor(good and 0.45 or 1.0, good and 0.95 or 0.45, good and 0.50 or 0.42)
				r:Show()
			else
				r.mapName = nil
				r:Hide()
			end
		end
	end
	H.UpdateCount()
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local PERIOD_LABEL = { ["30"] = "Last 30d", ["7"] = "Last 7d", today = "Today" }
local RESULT_LABEL = { W = "Wins", L = "Losses" }

local function ActiveFilterList()
	local list = {}
	if filters.bracket then
		local lbl = filters.bracket
		for _, b in ipairs(BRACKETS) do if b[1] == filters.bracket then lbl = b[2] break end end
		list[#list + 1] = { label = "Bracket: " .. lbl, clear = function() filters.bracket = nil end }
	end
	if filters.map then
		list[#list + 1] = { label = "Map: " .. filters.map, clear = function() filters.map = nil end }
	end
	if filters.char then
		local short = filters.char:match("^([^-]+)") or filters.char
		list[#list + 1] = { label = "Char: " .. short, clear = function() filters.char = nil end }
	end
	if filters.spec then
		list[#list + 1] = { label = "Spec: " .. SpecName(filters.spec), clear = function() filters.spec = nil end }
	end
	if filters.season then
		local sl = filters.season == "current" and "This season" or ("Season " .. tostring(filters.season))
		list[#list + 1] = { label = sl, clear = function() filters.season = nil end }
	end
	if filters.period and filters.period ~= "all" then
		list[#list + 1] = { label = PERIOD_LABEL[filters.period] or filters.period, clear = function() filters.period = "all" end }
	end
	if filters.result then
		list[#list + 1] = { label = RESULT_LABEL[filters.result] or filters.result, clear = function() filters.result = nil end }
	end
	if filters.starred then
		list[#list + 1] = { label = "Starred", clear = function() filters.starred = nil end }
	end
	if filters.search and filters.search ~= "" then
		list[#list + 1] = { label = 'Search: "' .. filters.search .. '"', clear = function()
			filters.search = ""
			if win and win.search then win.search:SetText("") end
		end }
	end
	if filters.drillLabel then
		list[#list + 1] = { label = filters.drillLabel, clear = function()
			filters.drillBy, filters.drillKey, filters.drillLabel = nil, nil, nil
		end }
	end
	if filters.sessionLabel then
		list[#list + 1] = { label = filters.sessionLabel, clear = function()
			filters.tMin, filters.tMax, filters.sessionLabel = nil, nil, nil
		end }
	end
	return list
end

local function RenderActiveFilters()
	local ab = win and win.activeBar
	if not ab then return end
	local active = ActiveFilterList()
	local hasAny = #active > 0
	if win.clearFilters then win.clearFilters:SetSelected(hasAny) end
	ab.empty:SetShown(not hasAny)
	ab.prefix:SetShown(hasAny)
	for _, chip in ipairs(ab.chips) do chip:Hide() end
	if not hasAny then return end
	local x = 76
	local maxX = WIN_W - 28
	for i, item in ipairs(active) do
		local chip = ab.chips[i]
		if not chip then
			chip = FlatButton(ab, "", 120, function(self)
				if self.clearFn then
					self.clearFn()
					view.offset = 0
					Refresh()
				end
			end)
			chip:SetHeight(18)
			chip:SetSelected(true)
			chip:HookScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
				GameTooltip:SetText("Click to remove this filter", ACCENT[1], ACCENT[2], ACCENT[3])
				GameTooltip:Show()
			end)
			chip:HookScript("OnLeave", function() GameTooltip:Hide() end)
			ab.chips[i] = chip
		end
		local txt = item.label .. "  x"
		local w = math.min(240, math.max(66, #txt * 6.5 + 16))
		if x + w > maxX then break end
		chip.clearFn = item.clear
		chip.text:SetText(txt)
		chip:SetSize(w, 18)
		chip:ClearAllPoints()
		chip:SetPoint("LEFT", ab, "LEFT", x, 0)
		chip:Show()
		x = x + w + 6
	end
end

function Refresh()
	if not (win and win:IsShown()) then return end
	filtered = D.Filter(D.summaries, CurrentFilter())
	view.offset = math.min(view.offset, math.max(0, #filtered - LIST_ROWS))
	for _, dd in ipairs(win.dropdowns) do dd:Sync() end
	if win.starFilter then win.starFilter:SetSelected(filters.starred and true or false) end
	RenderActiveFilters()
	if view.tab == "matches" then
		win.stats:Hide()
		if win.charts then win.charts:Hide() end
		if not win.detail:IsShown() then win.matches:Show() end
		H.RenderMatches()
	elseif view.tab == "charts" then
		win.matches:Hide()
		win.detail:Hide()
		win.stats:Hide()
		win.charts:Show()
		H.RenderCharts()
	else
		win.matches:Hide()
		win.detail:Hide()
		if win.charts then win.charts:Hide() end
		win.stats:Show()
		H.RenderStats()
	end
	win.tabMatches:SetSelected(view.tab == "matches")
	win.tabStats:SetSelected(view.tab == "stats")
	if win.tabCharts then win.tabCharts:SetSelected(view.tab == "charts") end
end
H.Refresh = Refresh

local function CreateWindow()
	local w = CreateFrame("Frame", "StinkieUI_MatchHistory", UIParent)
	w:SetSize(WIN_W, WIN_H)
	w:SetPoint("CENTER")
	w:SetFrameStrata("HIGH")
	w:SetClampedToScreen(true)
	w:EnableMouse(true)
	w:SetMovable(true)
	w:RegisterForDrag("LeftButton")
	-- size and place are remembered (StinkieUIMatchHistory.window)
	local saved = D.Archive().window or {}
	D.Archive().window = saved
	w:SetScale(saved.scale or 1)
	if saved.point then
		w:ClearAllPoints()
		w:SetPoint(saved.point[1], UIParent, saved.point[1], saved.point[2], saved.point[3])
	end
	w:SetScript("OnDragStart", w.StartMoving)
	w:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		saved.point = SUI.CalculatePoint(self)
		if saved.point then
			self:ClearAllPoints()
			self:SetPoint(saved.point[1], UIParent, saved.point[1], saved.point[2], saved.point[3])
		end
	end)
	-- drag the bottom-right corner to resize
	local grip = CreateFrame("Button", nil, w)
	grip:SetSize(18, 18)
	grip:SetPoint("BOTTOMRIGHT", -2, 2)
	grip:SetFrameLevel(w:GetFrameLevel() + 20)
	for i = 1, 3 do
		local t = grip:CreateTexture(nil, "OVERLAY")
		t:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.8)
		t:SetSize(i * 5, 1)
		t:SetPoint("BOTTOMRIGHT", 0, (i - 1) * 5)
	end
	grip:SetScript("OnMouseDown", function(self)
		local x = GetCursorPosition()
		self.startX, self.startScale = x, w:GetScale()
		self.startW = w:GetWidth() * w:GetEffectiveScale()
		self:SetScript("OnUpdate", function()
			local cx = GetCursorPosition()
			local scale = self.startScale * (self.startW + (cx - self.startX)) / self.startW
			scale = math.max(0.6, math.min(1.8, scale))
			w:SetScale(scale)
		end)
	end)
	grip:SetScript("OnMouseUp", function(self)
		self:SetScript("OnUpdate", nil)
		saved.scale = math.floor(w:GetScale() * 100 + 0.5) / 100
		saved.point = SUI.CalculatePoint(w)
	end)
	grip:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Drag to resize")
		GameTooltip:Show()
	end)
	grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
	Flat(w, BRAND.bg[1], BRAND.bg[2], BRAND.bg[3], 0.97)
	SUI.CreateBackdrop(w, 0)
	table.insert(UISpecialFrames, "StinkieUI_MatchHistory")

	local band = CreateFrame("Frame", nil, w)
	band:SetPoint("TOPLEFT"); band:SetPoint("TOPRIGHT"); band:SetHeight(HEAD_H)
	Flat(band, BRAND.plumDark[1], BRAND.plumDark[2], BRAND.plumDark[3], 1)
	local logo = band:CreateTexture(nil, "ARTWORK")
	logo:SetSize(HEAD_H - 10, HEAD_H - 10)
	logo:SetPoint("LEFT", 8, 0)
	logo:SetTexture(SUI.MEDIA.logo, "CLAMP", "CLAMP", "TRILINEAR")
	local title = Label(band, "MATCH |cff" .. SUI.ACCENT_HEX .. "HISTORY|r", 22, BRAND.cream)
	title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
	w.tabMatches = FlatButton(band, "Matches", 96, function() view.tab = "matches"; w.detail:Hide(); Refresh() end)
	w.tabMatches:SetPoint("LEFT", title, "RIGHT", 24, 0)
	w.tabStats = FlatButton(band, "Match Stats", 104, function() view.tab = "stats"; Refresh() end)
	w.tabStats:SetPoint("LEFT", w.tabMatches, "RIGHT", 6, 0)
	w.tabCharts = FlatButton(band, "Charts", 92, function() view.tab = "charts"; Refresh() end)
	w.tabCharts:SetPoint("LEFT", w.tabStats, "RIGHT", 6, 0)
	local close = FlatButton(band, "x", 22, function() w:Hide() end)
	close:SetPoint("TOPRIGHT", -10, -10)
	-- no delete buttons (an accidental click can't lose history); importing Rated Tracker data is
	-- on the Stinkie UI options page (PvP > Match History)
	w.loadAll = FlatButton(band, "Load all", 80, function()
		D.loadAll = true
		D.summaries = nil
		D.BuildSummaries()
		Refresh()
	end)
	w.loadAll:SetPoint("RIGHT", close, "LEFT", -8, 0)
	w.loadAll:Hide()
	w.count = Text(band, 12, "RIGHT", { 0.78, 0.66, 0.70 })
	w.count:SetPoint("RIGHT", w.loadAll, "LEFT", -10, 0)

	-- filters
	local bar = CreateFrame("Frame", nil, w)
	bar:SetPoint("TOPLEFT", 12, -(HEAD_H + 8))
	bar:SetPoint("TOPRIGHT", -12, -(HEAD_H + 8))
	bar:SetHeight(24)
	w.dropdowns = {}
	local function add(dd, x)
		dd:SetPoint("LEFT", bar, "LEFT", x, 0)
		table.insert(w.dropdowns, dd)
	end
	add(Dropdown(bar, 112, BRACKETS, function() return filters.bracket end, function(v) filters.bracket = v; view.offset = 0; Refresh() end), 0)
	add(Dropdown(bar, 122, MapItems, function() return filters.map end, function(v) filters.map = v; view.offset = 0; Refresh() end), 116)
	add(Dropdown(bar, 114, CharItems, function() return filters.char end, function(v) filters.char = v; view.offset = 0; Refresh() end), 242)
	add(Dropdown(bar, 104, SpecItems, function() return filters.spec end, function(v) filters.spec = v; view.offset = 0; Refresh() end), 360)
	add(Dropdown(bar, 92, SeasonItems, function() return filters.season end, function(v) filters.season = v; view.offset = 0; Refresh() end), 468)
	add(Dropdown(bar, 78, { { "all", "All time" }, { "30", "Last 30d" }, { "7", "Last 7d" }, { "today", "Today" } },
		function() return filters.period end, function(v) filters.period = v; view.offset = 0; Refresh() end), 564)
	add(Dropdown(bar, 62, { { nil, "All" }, { "W", "Wins" }, { "L", "Losses" } },
		function() return filters.result end, function(v) filters.result = v; view.offset = 0; Refresh() end), 646)
	local starFilter = FlatButton(bar, "Star", 46, function()
		filters.starred = not filters.starred or nil
		view.offset = 0
		Refresh()
	end)
	starFilter:SetPoint("LEFT", bar, "LEFT", 712, 0)
	w.starFilter = starFilter
	local search = W.EditBox(bar, 132)
	w.search = search
	search:SetPoint("LEFT", bar, "LEFT", 762, 0)
	search:SetJustifyH("LEFT")
	local hint = Text(search, 12, "LEFT", { 0.5, 0.5, 0.5 })
	hint:SetPoint("LEFT", 6, 0)
	hint:SetText("Search...")
	search:SetScript("OnMouseDown", function(self) self:SetFocus() end)
	search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	search:SetScript("OnTextChanged", function(self)
		filters.search = self:GetText()
		hint:SetShown(filters.search == "")
		view.offset = 0
		Refresh()
	end)
	local clearFilters = FlatButton(bar, "Clear filters", 88, function()
		filters = { period = "all" }
		search:SetText("")
		view.offset = 0
		Refresh()
	end)
	clearFilters:SetPoint("LEFT", bar, "LEFT", 898, 0)
	clearFilters:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Clear all active filters", ACCENT[1], ACCENT[2], ACCENT[3])
		GameTooltip:AddLine("Resets the filter bar only. Never deletes any saved matches.", 0.9, 0.88, 0.82)
		GameTooltip:Show()
	end)
	clearFilters:HookScript("OnLeave", function() GameTooltip:Hide() end)
	w.clearFilters = clearFilters

	-- Active filter chips: always visible across Matches, Match Stats and Charts so you can see
	-- and remove any active filter without switching tabs
	local activeBar = CreateFrame("Frame", nil, w)
	activeBar:SetPoint("TOPLEFT", 12, -(HEAD_H + 36))
	activeBar:SetPoint("TOPRIGHT", -12, -(HEAD_H + 36))
	activeBar:SetHeight(20)
	activeBar.prefix = Text(activeBar, 11, "LEFT", ACCENT)
	activeBar.prefix:SetPoint("LEFT", 2, 0)
	activeBar.prefix:SetText("Active filters:")
	activeBar.prefix:Hide()
	activeBar.empty = Text(activeBar, 11, "LEFT", { 0.55, 0.53, 0.48 })
	activeBar.empty:SetPoint("LEFT", 2, 0)
	activeBar.empty:SetText("Showing all loaded matches  ·  Filters apply to Matches, Match Stats and Charts")
	activeBar.chips = {}
	w.activeBar = activeBar

	local body = CreateFrame("Frame", nil, w)
	body:SetPoint("TOPLEFT", 12, -(HEAD_H + 62))
	body:SetPoint("BOTTOMRIGHT", -12, 12)
	w.matches = BuildMatches(body)
	w.detail = BuildDetail(body)
	w.stats = BuildStats(body)
	w.charts = BuildCharts(body)
	w:SetScript("OnHide", function()
		-- drop the decoded summaries so the history costs nothing while closed; the next
		-- opening is back to recent matches only
		D.loadAll = nil
		filtered = {}
		D.Release()
	end)
	w:SetScript("OnShow", function()
		if not D.summaries then D.BuildSummaries() end
		Refresh()
	end)
	w:Hide()
	return w
end

function H.Toggle(tab)
	D.Archive()
	D.MergeInbox()
	win = win or CreateWindow()
	if tab then view.tab = tab end
	if win:IsShown() and not tab then win:Hide() return end
	if not D.summaries then D.BuildSummaries() end
	win:Show()
	Refresh()
end

function H.UpdateCount()
	if not win then return end
	local skipped = D.skipped or 0
	local text = string.format("%d matches  ·  %d saved  ·  %.0f KB", #filtered, #D.Archive().records, D.SizeBytes() / 1024)
	if skipped > 0 then text = text .. string.format("  ·  %d older not loaded", skipped) end
	win.count:SetText(text)
	win.loadAll:SetShown(skipped > 0)
end

-- Rated Tracker import with progress in chat; refreshes the window when done
function H.StartImport()
	local lastPct = -1
	local ok, err = H.Import.Run(function(done, total)
		local pct = math.floor(done / total * 4) * 25
		if pct ~= lastPct and pct < 100 then
			lastPct = pct
			SUI:Print(string.format("Importing Rated Tracker history: %d / %d", done, total))
		end
	end, function(report)
		SUI:Print(H.Import.ReportText(report))
		D.BuildSummaries()
		if win and win:IsShown() then Refresh() end
	end)
	if not ok then SUI:Print(err) end
	return ok
end

-- new matches while loaded go straight into the archive
SUI.MatchRecorder.receiver = function(line, statNames, heroNames)
	D.Add(line, statNames, heroNames)
	if D.summaries then
		local index = #D.Archive().records
		local m = D.Get(index)
		if m then table.insert(D.summaries, 1, D.Summarize(m, index)) end
		Refresh()
	end
end
