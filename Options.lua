-- StinkieUI: in-game options panel (/stinkie). Flat, no libraries.
local _, ns = ...

local O = {}
ns.Options = O

local ACCENT = ns.ACCENT
local BRAND = ns.BRAND
local ROW = 30
local COL_W = 300
local needsReload = false

local function Font() return ns.GetFontPath() end
local ShowTextPopup -- defined further down, used by the General page
local ShowLink

---------------------------------------------------------------------------
-- Throttled refresh
---------------------------------------------------------------------------
local refreshQueued = false
local function QueueRefresh()
	if refreshQueued then return end
	refreshQueued = true
	C_Timer.After(0.05, function()
		refreshQueued = false
		ns:Refresh()
	end)
end

local function SyncReloadButton()
	local b = O.reloadButton
	if not b then return end
	if needsReload then
		b:SetWidth(146)
		b.text:SetText("Reload to apply *")
		b.bg:SetColorTexture(BRAND.orange[1] * 0.75, BRAND.orange[2] * 0.75, BRAND.orange[3] * 0.75, 1)
		ns.SetBorderColor(b, BRAND.orange[1], BRAND.orange[2], BRAND.orange[3], 1)
	else
		b:SetWidth(76)
		b.text:SetText("Reload")
		b.bg:SetColorTexture(0, 0, 0, 0)
		ns.SetBorderColor(b, ACCENT[1], ACCENT[2], ACCENT[3], 1)
	end
	b.text:SetTextColor(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3])
	b:Show()
end

local function MarkReload()
	needsReload = true
	SyncReloadButton()
end
O.MarkReload = MarkReload

local function Changed(reload)
	if reload then MarkReload() else QueueRefresh() end
end

---------------------------------------------------------------------------
-- Flat widgets
---------------------------------------------------------------------------
local function Flat(frame, r, g, b, a, layer)
	local t = frame:CreateTexture(nil, layer or "BACKGROUND")
	t:SetAllPoints()
	t:SetColorTexture(r, g, b, a)
	return t
end

local function Label(parent, text, size, color)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	ns.SetFont(fs, size or 13)
	fs:SetShadowOffset(1, -1)
	fs:SetJustifyH("LEFT")
	fs:SetText(text)
	if color then fs:SetTextColor(unpack(color)) end
	return fs
end

local function FlatButton(parent, text, width, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width or 120, 22)
	b.bg = Flat(b, 0.15, 0.13, 0.11, 1)
	ns.CreateBackdrop(b, 0)
	b.text = Label(b, text, 13)
	b.text:SetPoint("CENTER")
	b.bar = b:CreateTexture(nil, "ARTWORK")
	b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT"); b.bar:SetWidth(3)
	b.bar:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
	b.bar:Hide()
	local P, PD = BRAND.plum, BRAND.plumDark
	local function paint(self)
		if self.selected then
			self.bg:SetColorTexture(P[1], P[2], P[3], 1)
			self.text:SetTextColor(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3])
		else
			self.bg:SetColorTexture(0.15, 0.13, 0.11, 1)
			self.text:SetTextColor(1, 1, 1)
		end
		self.bar:SetShown(self.selected and true or false)
	end
	b:SetScript("OnEnter", function(self) if not self.selected then self.bg:SetColorTexture(P[1] * 0.6, P[2] * 0.6, P[3] * 0.6, 1) end end)
	b:SetScript("OnLeave", paint)
	b:SetScript("OnClick", onClick)
	b.SetSelected = function(self, selected)
		self.selected = selected
		paint(self)
	end
	return b
end

local function EditBox(parent, width)
	local eb = CreateFrame("EditBox", nil, parent)
	eb:SetSize(width, 20)
	eb:SetAutoFocus(false)
	eb:EnableMouse(true)
	eb:EnableKeyboard(true)
	ns.SetFont(eb, 13)
	eb:SetJustifyH("CENTER")
	eb:SetTextInsets(4, 4, 0, 0)
	Flat(eb, 0.12, 0.11, 0.09, 1)
	ns.CreateBackdrop(eb, 0)
	eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	return eb
end

-- Apply an optional per-item preview font (used by font dropdowns so each name shows in its own face).
local function ApplyPreviewFont(fs, path)
	if path then
		local ok, loaded = pcall(fs.SetFont, fs, path, 13, "")
		if ok and loaded ~= false then return end
	end
	ns.SetFont(fs, 13)
end

-- Shared popup list for dropdowns.
local popup
local function ShowPopup(owner, items, current, onPick)
	if popup and popup:IsShown() and popup.owner == owner then popup:Hide() return end
	if not popup then
		popup = CreateFrame("Frame", nil, UIParent)
		popup:SetFrameStrata("FULLSCREEN_DIALOG")
		popup:EnableMouse(true)
		Flat(popup, 0.08, 0.07, 0.05, 0.98)
		ns.CreateBackdrop(popup, 0)
		popup.buttons = {}
		popup.offset = 0
		popup.visible = 0
		popup.thumb = popup:CreateTexture(nil, "OVERLAY")
		popup.thumb:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.75)
		popup.thumb:SetWidth(3)
		popup.thumb:Hide()
		popup:EnableMouseWheel(true)
		popup:SetScript("OnMouseWheel", function(self, delta)
			local maxOff = math.max(0, #self.items - self.visible)
			self.offset = math.max(0, math.min(maxOff, self.offset - delta))
			self:Render()
		end)
		-- a click anywhere else closes the list (a click on its own button toggles it below), and
		-- so does the window it opened from closing
		popup:SetScript("OnEvent", function(self)
			if self:IsShown() and not self:IsMouseOver() and not (self.owner and self.owner:IsMouseOver()) then self:Hide() end
		end)
		pcall(popup.RegisterEvent, popup, "GLOBAL_MOUSE_DOWN")
		popup:SetScript("OnUpdate", function(self)
			if self.owner and not self.owner:IsVisible() then self:Hide() end
		end)
		function popup:Render()
			for i = 1, self.visible do
				local b = self.buttons[i]
				local item = self.items[i + self.offset]
				if item then
					ApplyPreviewFont(b.text, item[3])
					b.text:SetText(item[2])
					b.value = item[1]
					b:SetSelected(item[1] == self.current)
					b:Show()
				else
					b:Hide()
				end
			end
			if #self.items > self.visible then
				local trackH = self.visible * 22
				local thumbH = math.max(18, math.floor(trackH * (self.visible / #self.items) + 0.5))
				local maxOff = #self.items - self.visible
				local y = math.floor((trackH - thumbH) * (self.offset / maxOff) + 0.5)
				self.thumb:ClearAllPoints()
				self.thumb:SetPoint("TOPRIGHT", -2, -2 - y)
				self.thumb:SetHeight(thumbH)
				self.thumb:Show()
			else
				self.thumb:Hide()
			end
		end
	end
	local visible = math.min(#items, 14)
	for i = #popup.buttons + 1, visible do
		local b = FlatButton(popup, "", 200, function(self)
			popup.onPick(self.value)
			popup:Hide()
		end)
		b.text:ClearAllPoints()
		b.text:SetPoint("LEFT", 8, 0)
		popup.buttons[i] = b
	end
	local padRight = #items > visible and 8 or 4
	for i, b in ipairs(popup.buttons) do
		b:SetWidth(owner:GetWidth() - padRight)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 2, -2 - (i - 1) * 22)
		if i > visible then b:Hide() end
	end
	popup.items, popup.current, popup.onPick, popup.offset, popup.owner, popup.visible = items, current, onPick, 0, owner, visible
	popup:SetSize(owner:GetWidth(), visible * 22 + 4)
	popup:ClearAllPoints()
	popup:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
	popup:Render()
	popup:Show()
end
O.ShowPopup = ShowPopup

---------------------------------------------------------------------------
-- Pages: widgets laid out top to bottom in two columns, inside a scroll frame
---------------------------------------------------------------------------
local PageMixin = {}

function PageMixin:Next(height)
	local col = self.col
	local y = self.y[col]
	self.y[col] = y - (height or ROW)
	self:SetHeight(math.max(self:GetHeight(), -self.y[col] + 20))
	return 16 + (col - 1) * COL_W, y
end

function PageMixin:Column(col)
	self.col = col
end

function PageMixin:Gap(h)
	self:Next(h or 8)
end

function PageMixin:Header(text)
	if self.y[self.col] < -12 then self:Next(8) end
	local x, y = self:Next(ROW + 4)
	local fs = Label(self, text, 15, { ACCENT[1], ACCENT[2], ACCENT[3] })
	fs:SetPoint("TOPLEFT", x, y - 6)
	local rule = self:CreateTexture(nil, "ARTWORK")
	rule:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.32)
	rule:SetHeight(1)
	rule:SetWidth(COL_W - 24)
	rule:SetPoint("TOPLEFT", x, y - 24)
	self.headers = self.headers or {}
	table.insert(self.headers, { text = text, y = -y, region = fs })
	return fs
end

function PageMixin:Note(text, height)
	local x, y = self:Next(height or 22)
	local fs = Label(self, text, 12, { 0.70, 0.68, 0.60 })
	fs:SetPoint("TOPLEFT", x, y - 2)
	fs:SetWidth(COL_W - 24)
	fs:SetWordWrap(true)
	return fs
end

function PageMixin:Add(w)
	table.insert(self.widgets, w)
	return w
end

-- Crisp inside 1px checkbox outline (never sub-pixel clipped on bottom at fractional UI scales).
local function AddCheckOutline(box)
	local t = math.max(1, ns.Pixel and ns.Pixel(box) or 1)
	local edges = {}
	for i = 1, 4 do
		local e = box:CreateTexture(nil, "OVERLAY")
		if e.SetSnapToPixelGrid then e:SetSnapToPixelGrid(false) end
		if e.SetTexelSnappingBias then e:SetTexelSnappingBias(0) end
		edges[i] = e
	end
	edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT"); edges[1]:SetHeight(t)
	edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT"); edges[2]:SetHeight(t)
	edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT"); edges[3]:SetWidth(t)
	edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT"); edges[4]:SetWidth(t)
	box.checkEdges = edges
end

local function PaintCheckOutline(box, alpha)
	if not box.checkEdges then return end
	for i = 1, 4 do
		box.checkEdges[i]:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], alpha or 0.72)
	end
end

function PageMixin:Check(text, get, set, reload)
	local x, y = self:Next()
	local b = CreateFrame("Button", nil, self)
	b:SetSize(COL_W - 24, 20)
	b:SetPoint("TOPLEFT", x, y)
	local box = CreateFrame("Frame", nil, b)
	box:SetSize(14, 14)
	box:SetPoint("LEFT")
	Flat(box, 0.12, 0.11, 0.09, 1)
	AddCheckOutline(box)
	local fill = box:CreateTexture(nil, "ARTWORK")
	fill:SetPoint("TOPLEFT", 3, -3)
	fill:SetPoint("BOTTOMRIGHT", -3, 3)
	fill:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
	local fs = Label(b, text .. (reload and " |cff888888*|r" or ""), 13)
	fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
	local function sync()
		local on = get() and true or false
		fill:SetShown(on)
		PaintCheckOutline(box, on and 1 or 0.72)
	end
	b:SetScript("OnEnter", function() PaintCheckOutline(box, 1) end)
	b:SetScript("OnLeave", sync)
	b:SetScript("OnClick", function()
		set(not get())
		sync()
		Changed(reload)
	end)
	b.Sync = sync
	sync()
	return self:Add(b)
end

function PageMixin:Slider(text, min, max, step, get, set, reload)
	local x, y = self:Next(44)
	local holder = CreateFrame("Frame", nil, self)
	holder:SetSize(COL_W - 24, 40)
	holder:SetPoint("TOPLEFT", x, y)
	local fs = Label(holder, text .. (reload and " |cff888888*|r" or ""), 13)
	fs:SetPoint("TOPLEFT")

	local s = CreateFrame("Slider", nil, holder)
	s:SetOrientation("HORIZONTAL")
	s:SetSize(200, 10)
	s:SetPoint("TOPLEFT", 0, -22)
	s:SetMinMaxValues(min, max)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	Flat(s, 0.12, 0.11, 0.09, 1)
	ns.CreateBackdrop(s, 0)
	local thumb = s:CreateTexture(nil, "OVERLAY")
	thumb:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
	thumb:SetSize(8, 14)
	s:SetThumbTexture(thumb)

	local eb = EditBox(holder, 56)
	eb:SetPoint("LEFT", s, "RIGHT", 10, 0)

	local function fmt(v)
		if step < 0.01 then return string.format("%.3f", v) end
		if step < 1 then return string.format("%.2f", v) end
		return tostring(math.floor(v + 0.5))
	end
	local syncing = false
	local function sync()
		syncing = true
		s:SetValue(get())
		eb:SetText(fmt(get()))
		syncing = false
	end
	s:SetScript("OnValueChanged", function(_, v)
		if syncing then return end
		v = math.floor(v / step + 0.5) * step
		set(v)
		eb:SetText(fmt(v))
		Changed(reload)
	end)
	eb:SetScript("OnEnterPressed", function(self)
		local v = tonumber(self:GetText())
		if v then
			v = math.max(min, math.min(max, v))
			set(v)
			Changed(reload)
		end
		sync()
		self:ClearFocus()
	end)
	holder.Sync = sync
	sync()
	return self:Add(holder)
end

-- Segmented choice: options = { { value, label }, ... }
function PageMixin:Choice(text, options, get, set, reload)
	local x, y = self:Next(46)
	local holder = CreateFrame("Frame", nil, self)
	holder:SetSize(COL_W - 24, 42)
	holder:SetPoint("TOPLEFT", x, y)
	local fs = Label(holder, text .. (reload and " |cff888888*|r" or ""), 13)
	fs:SetPoint("TOPLEFT")
	local buttons = {}
	local bw = math.floor((COL_W - 28) / #options)
	local function sync()
		for _, b in ipairs(buttons) do b:SetSelected(b.value == get()) end
	end
	for i, opt in ipairs(options) do
		local b = FlatButton(holder, opt[2], bw - 2, function(self)
			set(self.value)
			sync()
			Changed(reload)
		end)
		b.value = opt[1]
		b:SetHeight(20)
		b:SetPoint("TOPLEFT", (i - 1) * bw, -20)
		buttons[i] = b
	end
	holder.Sync = sync
	sync()
	return self:Add(holder)
end

-- Dropdown: items = list of { value, label } or a function returning one.
function PageMixin:Dropdown(text, items, get, set, reload)
	local x, y = self:Next(48)
	local holder = CreateFrame("Frame", nil, self)
	holder:SetSize(COL_W - 24, 44)
	holder:SetPoint("TOPLEFT", x, y)
	Label(holder, text .. (reload and " |cff888888*|r" or ""), 13):SetPoint("TOPLEFT")
	local function list() return type(items) == "function" and items() or items end
	local btn
	btn = FlatButton(holder, "", 220, function()
		ShowPopup(btn, list(), get(), function(v)
			set(v)
			holder.Sync()
			Changed(reload)
		end)
	end)
	btn:SetPoint("TOPLEFT", 0, -20)
	btn.text:ClearAllPoints()
	btn.text:SetPoint("LEFT", 8, 0)
	local arrow = Label(btn, "v", 12, { 0.6, 0.6, 0.65 })
	arrow:SetPoint("RIGHT", -8, 0)
	holder.Sync = function()
		local cur = get()
		for _, it in ipairs(list()) do
			if it[1] == cur then
				ApplyPreviewFont(btn.text, it[3])
				btn.text:SetText(it[2])
				return
			end
		end
		ns.SetFont(btn.text, 13)
		btn.text:SetText(tostring(cur))
	end
	holder.Sync()
	return self:Add(holder)
end

-- Color swatch. get/set use { r, g, b } tables.
function PageMixin:Color(text, get, set)
	local x, y = self:Next(28)
	local b = CreateFrame("Button", nil, self)
	b:SetSize(COL_W - 24, 20)
	b:SetPoint("TOPLEFT", x, y)
	local sw = CreateFrame("Frame", nil, b)
	sw:SetSize(30, 16)
	sw:SetPoint("LEFT")
	ns.CreateBackdrop(sw, 0)
	local tex = Flat(sw, 1, 1, 1, 1, "ARTWORK")
	Label(b, text, 13):SetPoint("LEFT", sw, "RIGHT", 8, 0)
	local function sync()
		local c = get()
		tex:SetColorTexture(c[1], c[2], c[3], 1)
	end
	b:SetScript("OnClick", function()
		local c = get()
		local function apply()
			local r, g, bl = ColorPickerFrame:GetColorRGB()
			set({ r, g, bl })
			sync()
			QueueRefresh()
		end
		ColorPickerFrame:SetupColorPickerAndShow({
			r = c[1], g = c[2], b = c[3],
			swatchFunc = apply,
			cancelFunc = function()
				local r, g, bl = ColorPickerFrame:GetPreviousValues()
				set({ r, g, bl })
				sync()
				QueueRefresh()
			end,
		})
	end)
	b.Sync = sync
	sync()
	return self:Add(b)
end

-- Text style block: size, outline, color, optional class color.
function PageMixin:TextStyle(title, getStyle, opts)
	opts = opts or {}
	self:Header(title)
	self:Slider("Size", 6, opts.maxSize or 32, 1, function() return getStyle().size end, function(v) getStyle().size = v end)
	self:Choice("Outline", { { "NONE", "None" }, { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" } },
		function() return getStyle().outline end, function(v) getStyle().outline = v end)
	if not opts.noColor then
		self:Color("Color", function() return getStyle().color end, function(c) getStyle().color = c end)
	end
	if opts.classColor then
		self:Check("Use class color instead", function() return getStyle().classColor end, function(v) getStyle().classColor = v end)
	end
end

-- Position block for a mover: anchor, X, Y with nudge buttons.
local anchorItems = {}
for _, a in ipairs(ns.ANCHORS) do table.insert(anchorItems, { a, a:sub(1, 1) .. a:sub(2):lower() }) end

function PageMixin:Position(title, getKey, note)
	self:Header(title or "Position")
	if note then self:Note(note, 22) end
	local function mover() return ns.movers[getKey()] end
	self:Dropdown("Anchor to screen", anchorItems,
		function() local m = mover() return m and m.getPoint()[1] or "CENTER" end,
		function(v) if mover() then ns:SetMoverAnchor(getKey(), v) end end)

	for idx, axis in ipairs({ "X", "Y" }) do
		local x, y = self:Next(28)
		local holder = CreateFrame("Frame", nil, self)
		holder:SetSize(COL_W - 24, 24)
		holder:SetPoint("TOPLEFT", x, y)
		Label(holder, axis, 13):SetPoint("LEFT")
		local eb = EditBox(holder, 64)
		eb:SetPoint("LEFT", 22, 0)
		local function sync()
			local m = mover()
			if not eb:HasFocus() then eb:SetText(m and m.getPoint()[idx + 1] or "") end
		end
		local function commit(self)
			local m, v = mover(), tonumber(self:GetText())
			if m and v then
				local p = m.getPoint()
				local rounded = math.floor(v + 0.5)
				if p[idx + 1] ~= rounded then
					local np = { p[1], p[2], p[3] }
					np[idx + 1] = rounded
					ns:SetMoverPoint(getKey(), np)
				end
			end
			sync()
		end
		eb:SetScript("OnEnterPressed", function(self)
			commit(self)
			self:ClearFocus()
		end)
		eb:SetScript("OnEditFocusLost", commit)
		local prev = eb
		for _, step in ipairs({ -10, -1, 1, 10 }) do
			local b = FlatButton(holder, (step > 0 and "+" or "") .. step, 36, function()
				if mover() then
					ns:NudgeMover(getKey(), idx == 1 and step or 0, idx == 2 and step or 0)
					sync()
				end
			end)
			b:SetHeight(20)
			b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
			prev = b
		end
		holder.Sync = sync
		self:Add(holder)
	end
end

-- One-click secure macro button that opens Blizzard's Edit Mode without tainting EditModeManagerFrame.
function PageMixin:EditModeButton(label)
	local x, y = self:Next(28)
	local b = CreateFrame("Button", nil, self, "SecureActionButtonTemplate")
	b:SetSize(160, 22)
	b:SetPoint("TOPLEFT", x, y)
	b.bg = Flat(b, 0.15, 0.13, 0.11, 1)
	ns.CreateBackdrop(b, 0)
	b.text = Label(b, label or "Open Edit Mode", 13)
	b.text:SetPoint("CENTER")
	b:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
	b:SetAttribute("type", "macro")
	b:SetAttribute("macrotext", "/editmode")
	b:SetScript("OnEnter", function(self) self.text:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3]) end)
	b:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 1, 1) end)
	b:SetScript("PreClick", function()
		if InCombatLockdown() then
			ns:Print("Leave combat first to open Edit Mode.")
		end
	end)
	b:SetScript("PostClick", function()
		if not InCombatLockdown() and O.window and O.window:IsShown() then
			O.window:Hide()
		end
	end)
	return self:Add(b)
end

-- Single-line text setting, saved on Enter or when focus leaves.
function PageMixin:EditText(text, get, set)
	local x, y = self:Next(46)
	local holder = CreateFrame("Frame", nil, self)
	holder:SetSize(COL_W - 24, 42)
	holder:SetPoint("TOPLEFT", x, y)
	Label(holder, text, 13):SetPoint("TOPLEFT")
	local eb = EditBox(holder, COL_W - 40)
	eb:SetPoint("TOPLEFT", 0, -18)
	eb:SetJustifyH("LEFT")
	local function commit(self)
		set(self:GetText())
		QueueRefresh()
	end
	eb:SetScript("OnEnterPressed", function(self) commit(self) self:ClearFocus() end)
	eb:SetScript("OnEditFocusLost", commit)
	holder.Sync = function() eb:SetText(get() or "") end
	holder.Sync()
	return self:Add(holder)
end

-- Multi-line list editor: one entry per line. apply(text) runs on Save.
function PageMixin:TextList(title, height, getText, apply, note)
	self:Header(title)
	if note then self:Note(note, 36) end
	local x, y = self:Next(height + 34)
	local holder = CreateFrame("Frame", nil, self)
	holder:SetSize(COL_W - 24, height + 30)
	holder:SetPoint("TOPLEFT", x, y)
	local sf = CreateFrame("ScrollFrame", nil, holder)
	sf:SetPoint("TOPLEFT")
	sf:SetSize(COL_W - 24, height)
	Flat(sf, 0.12, 0.11, 0.09, 1)
	ns.CreateBackdrop(sf, 0)
	local eb = CreateFrame("EditBox", nil, sf)
	eb:SetMultiLine(true)
	eb:SetAutoFocus(false)
	ns.SetFont(eb, 12)
	eb:SetWidth(COL_W - 30)
	eb:SetTextInsets(4, 4, 4, 4)
	eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	sf:SetScrollChild(eb)
	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(self, d)
		self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - d * 20)))
	end)
	sf:SetScript("OnMouseDown", function() eb:SetFocus() end)
	local save = FlatButton(holder, "Save list", 100, function()
		eb:ClearFocus()
		apply(eb:GetText())
		holder.Sync()
		QueueRefresh()
	end)
	save:SetHeight(20)
	save:SetPoint("TOPLEFT", sf, "BOTTOMLEFT", 0, -6)
	holder.Sync = function() if not eb:HasFocus() then eb:SetText(getText()) end end
	holder.Sync()
	return self:Add(holder)
end

local function SplitLines(text)
	local out = {}
	for line in (text or ""):gmatch("[^\r\n,]+") do
		line = strtrim(line)
		if line ~= "" then table.insert(out, line) end
	end
	return out
end

-- spell list <-> text ("12345  Spell Name" per line). Names are looked up when possible.
local function SpellListText(list)
	local lines = {}
	for _, id in ipairs(list) do
		local name = C_Spell.GetSpellName and C_Spell.GetSpellName(id)
		table.insert(lines, name and (id .. "  " .. name) or tostring(id))
	end
	return table.concat(lines, "\n")
end

local function ParseSpellList(text)
	local out, seen = {}, {}
	for _, line in ipairs(SplitLines(text)) do
		local id = tonumber(line:match("^(%d+)"))
		if not id then
			local info = C_Spell.GetSpellInfo(line)
			id = info and info.spellID
			if not id then ns:Print("Unknown spell: " .. line .. " (use the spell ID)") end
		end
		if id and not seen[id] then seen[id] = true; table.insert(out, id) end
	end
	return out
end

local function NewPage(scroll)
	local page = CreateFrame("Frame", nil, scroll)
	Mixin(page, PageMixin)
	page:SetSize(640, 10)
	page.y = { -10, -10 }
	page.col = 1
	page.widgets = {}
	page.headers = {}
	page:Hide()
	function page:SyncAll()
		for _, w in ipairs(self.widgets) do if w.Sync then w.Sync() end end
		if self.OnShowPage then self:OnShowPage() end
	end
	page:SetScript("OnShow", page.SyncAll)
	return page
end

---------------------------------------------------------------------------
-- Page builders
---------------------------------------------------------------------------
local healthTextChoices = { { "none", "None" }, { "percent", "%" }, { "current", "HP" }, { "both", "Both" } }
local healthPrecisionChoices = { { "short", "1M" }, { "decimal", "1.2M" }, { "exact", "1,245,678" } }
local function PrecisionGetter(t, k)
	return function()
		local v = t()[k]
		if v == "thousands" then return "decimal" end
		return v or "short"
	end
end

local function Getter(t, k) return function() return t()[k] end end
local function Setter(t, k) return function(v) t()[k] = v end end

local nameChoices = { { "full", "Both" }, { "first", "First" }, { "last", "Last" } }

local GLOW_CHOICES = { { "none", "Off" }, { "on", "On" }, { "pulse", "Pulse" } }
local function DispelStyleOptions(page, cfg)
	page:Slider("Dispel tint opacity", 0.10, 1.00, 0.05, function() return cfg().dispelAlpha or 0.55 end, Setter(cfg, "dispelAlpha"))
	page:Slider("Dispel border size", 1, 8, 1, function() return cfg().dispelBorderThickness or 2 end, Setter(cfg, "dispelBorderThickness"))
	page:Choice("Dispel border glow", GLOW_CHOICES, function() return cfg().dispelGlow or "none" end, Setter(cfg, "dispelGlow"))
end
local function TargetBorderOptions(page, cfg)
	page:Slider("Target border size", 1, 8, 1, function() return cfg().targetThickness or 2 end, Setter(cfg, "targetThickness"))
	page:Color("Target border color", function() return cfg().targetColor or { 1, 1, 1 } end, Setter(cfg, "targetColor"))
	page:Slider("Target border opacity", 0.10, 1.00, 0.05, function() return cfg().targetAlpha or 1 end, Setter(cfg, "targetAlpha"))
	page:Choice("Target border glow", GLOW_CHOICES, function() return cfg().targetGlow or "none" end, Setter(cfg, "targetGlow"))
end

local function PortraitOptions(page, cfg, unit)
	page:Header("Portrait")
	page:Check("Show portrait",
		function() return ns.UF and ns.UF.PortraitEnabled and ns.UF.PortraitEnabled(unit, cfg()) or false end,
		function(v) cfg().portrait = v and true or false end)
	page:Choice("Portrait shape", { { "round", "Round" }, { "square", "Square" } },
		function() return cfg().portraitShape or "square" end, Setter(cfg, "portraitShape"))
	page:Choice("Portrait side", { { "LEFT", "Left" }, { "RIGHT", "Right" } },
		function() return ns.UF and ns.UF.PortraitSide and ns.UF.PortraitSide(unit, cfg()) or "LEFT" end,
		Setter(cfg, "portraitSide"))
	page:Check("Portrait border",
		function() return cfg().portraitBorder ~= false end, Setter(cfg, "portraitBorder"))
	page:Choice("Portrait style", { { "flat", "Flat (2D)" }, { "animated", "Animated (3D)" } },
		function() return cfg().portraitStyle or "flat" end, Setter(cfg, "portraitStyle"))
end

local function BuildUnitPage(page, unit)
	local function cfg() return ns.db.units[unit] end
	page:Column(1)
	page:Header(ns.UF.unitLabels[unit])
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Slider("Width", 40, 400, 1, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Health height", 4, 80, 1, Getter(cfg, "height"), Setter(cfg, "height"))
	page:Check("Show power bar", Getter(cfg, "showPower"), Setter(cfg, "showPower"))
	if unit == "player" then
		page:Check("Only show power bar when using Mana", Getter(cfg, "powerOnlyMana"), Setter(cfg, "powerOnlyMana"))
	end
	page:Slider("Power height", 1, 30, 1, Getter(cfg, "powerHeight"), Setter(cfg, "powerHeight"))
	page:Check("Shields (absorbs and overshield)", function() return cfg().shields ~= false end, Setter(cfg, "shields"))
	if unit == "player" then
		page:Check("Incoming heals and heal absorbs", Getter(cfg, "healPrediction"), Setter(cfg, "healPrediction"))
	end
	if unit == "player" or unit == "target" or unit == "focus" then
		page:Check("Color health bar when dispellable", Getter(cfg, "dispelColor"), Setter(cfg, "dispelColor"))
		page:Check("Dispel border when dispellable", Getter(cfg, "dispelBorder"), Setter(cfg, "dispelBorder"))
		DispelStyleOptions(page, cfg)
		if unit == "target" or unit == "focus" then
			page:Note("Highlights friendly targets with a dispellable debuff, and enemy targets with a purgeable / stealable buff.", 36)
		end
	end
	if unit == "player" then
		page:Check("Show mana bar in all forms (Druids)", Getter(cfg, "druidMana"), Setter(cfg, "druidMana"))
		page:Slider("Druid mana bar height", 2, 20, 1, Getter(cfg, "druidManaHeight"), Setter(cfg, "druidManaHeight"))
	end
	if unit == "target" or unit == "focus" then
		page:Check("Elite / boss star (gold; silver for rares)", Getter(cfg, "eliteIcon"), Setter(cfg, "eliteIcon"))
		page:Slider("Star size", 8, 40, 1, Getter(cfg, "eliteSize"), Setter(cfg, "eliteSize"))
		page:Dropdown("Star corner", { { "TOPLEFT", "Top left" }, { "TOPRIGHT", "Top right" }, { "BOTTOMLEFT", "Bottom left" }, { "BOTTOMRIGHT", "Bottom right" } },
			Getter(cfg, "eliteCorner"), Setter(cfg, "eliteCorner"))
	end
	if unit == "player" or unit == "target" or unit == "focus" or unit == "pet" then
		PortraitOptions(page, cfg, unit)
	end
	page:Position(nil, function() return unit end)
	if ns.db.units[unit].auras then
		local function acfg() return ns.db.units[unit].auras end
		page:Header("Debuffs & CC")
		page:Check("Auras (master switch)", Getter(acfg, "enabled"), Setter(acfg, "enabled"))
		page:Check("Small aura row (debuffs, CC, defensives)", Getter(acfg, "showSmall"), Setter(acfg, "showSmall"))
		page:Check("Show debuffs", function() return acfg().debuffs ~= false end, Setter(acfg, "debuffs"))
		page:Choice("Debuffs shown", { { "mine", "Mine only" }, { "all", "Everyone's" } }, function() return acfg().debuffFilter or "mine" end, Setter(acfg, "debuffFilter"))
		page:Slider("Debuff icon size", 10, 48, 1, Getter(acfg, "size"), Setter(acfg, "size"), true)
		page:Slider("Max debuffs", 0, 16, 1, Getter(acfg, "max"), Setter(acfg, "max"))
		page:Choice("Debuffs position", { { "BELOW", "Below" }, { "ABOVE", "Above" } }, Getter(acfg, "position"), Setter(acfg, "position"))
		page:Slider("Debuffs X", -1000, 1000, 1, Getter(acfg, "debuffX"), Setter(acfg, "debuffX"))
		page:Slider("Debuffs Y", -1000, 1000, 1, Getter(acfg, "debuffY"), Setter(acfg, "debuffY"))
		page:Check("Big crowd-control icon beside the frame", Getter(acfg, "ccIcon"), Setter(acfg, "ccIcon"))
		page:Choice("CC icon side", { { "LEFT", "Left" }, { "RIGHT", "Right" } }, Getter(acfg, "ccIconSide"), Setter(acfg, "ccIconSide"))
		page:Slider("CC icon size (0 = frame height)", 0, 80, 1, Getter(acfg, "ccIconSize"), Setter(acfg, "ccIconSize"), true)
		page:Header("Buffs")
		page:Check("Show buffs", Getter(acfg, "buffs"), Setter(acfg, "buffs"))
		page:Choice("Buffs shown", { { "all", "Everyone's" }, { "mine", "Mine only" } }, Getter(acfg, "buffFilter"), Setter(acfg, "buffFilter"))
		page:Slider("Buff icon size", 10, 48, 1, Getter(acfg, "buffSize"), Setter(acfg, "buffSize"), true)
		page:Slider("Max buffs", 1, 20, 1, Getter(acfg, "buffMax"), Setter(acfg, "buffMax"))
		page:Choice("Buffs position", { { "AUTO", "Auto" }, { "ABOVE", "Above" }, { "BELOW", "Below" } }, Getter(acfg, "buffPosition"), Setter(acfg, "buffPosition"))
		page:Slider("Buffs X", -1000, 1000, 1, Getter(acfg, "buffX"), Setter(acfg, "buffX"))
		page:Slider("Buffs Y", -1000, 1000, 1, Getter(acfg, "buffY"), Setter(acfg, "buffY"))
		page:Note("Auto puts buffs on the opposite side of the frame from debuffs. Below sits under an attached castbar.", 36)
	end
	if unit == "targettarget" then
		page:Note("Blizzard blocks addons from target-of-target inside arenas and battlegrounds, so this frame stays blank there.", 48)
	end

	page:Column(2)
	page:Header("Text")
	page:Check("Show name", Getter(cfg, "showName"), Setter(cfg, "showName"))
	page:Choice("Name shows", nameChoices, Getter(cfg, "nameFormat"), Setter(cfg, "nameFormat"))
	page:Check("Name above frame", Getter(cfg, "nameAbove"), Setter(cfg, "nameAbove"))
	if unit == "target" then
		page:Choice("Show level", { { "off", "Off" }, { "npc", "NPCs only" }, { "all", "All" } },
			function()
				local c = cfg()
				if not c.showLevel then return "off" end
				return c.showLevelNPCOnly and "npc" or "all"
			end,
			function(v)
				local c = cfg()
				c.showLevel = (v ~= "off")
				c.showLevelNPCOnly = (v == "npc")
			end)
	else
		page:Check("Show level", Getter(cfg, "showLevel"), Setter(cfg, "showLevel"))
	end
	if unit == "player" or unit == "target" or unit == "focus" then
		page:Check("Group leader icon", Getter(cfg, "leaderIcon"), Setter(cfg, "leaderIcon"))
	end
	page:Choice("Health text", healthTextChoices, Getter(cfg, "healthText"), Setter(cfg, "healthText"))
	page:Choice("Health number format", healthPrecisionChoices, PrecisionGetter(cfg, "healthPrecision"), Setter(cfg, "healthPrecision"))
	page:TextStyle("Name text", function() return cfg().nameStyle end, { classColor = true })
	page:TextStyle("Health text", function() return cfg().healthStyle end)
	page:Header("Raid icon")
	page:Check("Raid icon (star, skull...)", Getter(cfg, "marker"), Setter(cfg, "marker"))
	page:Slider("Raid icon size", 8, 60, 1, Getter(cfg, "markerSize"), Setter(cfg, "markerSize"))
	page:Dropdown("Raid icon goes", { { "TOP", "Top edge" }, { "BOTTOM", "Bottom edge" }, { "LEFT", "Left edge" }, { "RIGHT", "Right edge" }, { "CENTER", "Middle" } },
		Getter(cfg, "markerAnchor"), Setter(cfg, "markerAnchor"))
	page:Slider("Raid icon X", -200, 200, 1, Getter(cfg, "markerX"), Setter(cfg, "markerX"))
	page:Slider("Raid icon Y", -200, 200, 1, Getter(cfg, "markerY"), Setter(cfg, "markerY"))
	page:Header("Out-of-combat icon (Sap)")
	page:Check("Show Sap icon when out of combat", Getter(cfg, "oocIcon"), Setter(cfg, "oocIcon"))
	page:Slider("Sap icon size", 8, 60, 1, Getter(cfg, "oocIconSize"), Setter(cfg, "oocIconSize"))
	page:Dropdown("Sap icon goes", {
		{ "TOPLEFT", "Top left" }, { "TOPRIGHT", "Top right" },
		{ "BOTTOMLEFT", "Bottom left" }, { "BOTTOMRIGHT", "Bottom right" },
		{ "TOP", "Top edge" }, { "BOTTOM", "Bottom edge" },
		{ "LEFT", "Left edge" }, { "RIGHT", "Right edge" }, { "CENTER", "Middle" },
	}, Getter(cfg, "oocIconAnchor"), Setter(cfg, "oocIconAnchor"))
	page:Slider("Sap icon X", -200, 200, 1, Getter(cfg, "oocIconX"), Setter(cfg, "oocIconX"))
	page:Slider("Sap icon Y", -200, 200, 1, Getter(cfg, "oocIconY"), Setter(cfg, "oocIconY"))
end

local function BuildCastbarPage(page)
	page.unit = "player"
	local function cfg() return ns.db.units[page.unit].castbar end
	page:Column(1)
	page:Header("Castbars")
	page:Choice("Editing", { { "player", "Player" }, { "target", "Target" }, { "focus", "Focus" } },
		function() return page.unit end,
		function(v) page.unit = v; page:SyncAll() end)
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Check("Attach to unit frame", Getter(cfg, "attached"), Setter(cfg, "attached"))
	page:Slider("Width (floating)", 60, 500, 1, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Height", 6, 40, 1, Getter(cfg, "height"), Setter(cfg, "height"))
	page:Check("Spell name", Getter(cfg, "showText"), Setter(cfg, "showText"))
	page:Check("Cast time", Getter(cfg, "showTime"), Setter(cfg, "showTime"))
	page:Position("Position (floating)", function() return page.unit .. "Castbar" end)
	page:Column(2)
	page:TextStyle("Castbar text", function() return cfg().textStyle end)
	page:Header("Colors (all castbars)")
	local colors = function() return ns.db.colors end
	page:Color("Interruptible", Getter(colors, "castInterruptible"), Setter(colors, "castInterruptible"))
	page:Color("Can't be interrupted", Getter(colors, "castNotInterruptible"), Setter(colors, "castNotInterruptible"))
	page:Color("Interrupted / failed", Getter(colors, "castFailed"), Setter(colors, "castFailed"))
	page:Check("Empower ranks on the bar (all castbars)", function() return ns.db.castEmpowerRanks end,
		function(v) ns.db.castEmpowerRanks = v; ns:Refresh() end)
	page:Note("Evoker empowered spells: a line where each rank is reached, with its number on taller bars.", 36)
	local function swing() return ns.db.swingTimers end
	page:Header("Swing timers")
	if not ns.Modules.Loaded("swingTimers") then page:Note("|cff999999The Swing Timers module is off. Turn it on in Modules (top right).|r", 36) end
	page:Check("Flat look", Getter(swing, "enabled"), Setter(swing, "enabled"), true)
	page:Note("Restyles Blizzard's melee, off-hand and ranged swing timers, on clients that have them. Size and position stay in Edit Mode.", 48)
	page:Check("Only show while attacking", Getter(swing, "hideIdle"), Setter(swing, "hideIdle"))
	page:Note("Hidden unless auto attack or Auto Shot is on, or a swing is still finishing. Works with or without the flat look.", 36)
	page:Color("Melee", Getter(swing, "mainColor"), Setter(swing, "mainColor"))
	page:Color("Off-hand", Getter(swing, "offColor"), Setter(swing, "offColor"))
	page:Color("Ranged", Getter(swing, "rangedColor"), Setter(swing, "rangedColor"))
	page:Check("Show weapon name", Getter(swing, "showLabel"), Setter(swing, "showLabel"))
	page:Check("Show time", Getter(swing, "showTime"), Setter(swing, "showTime"))
	page:TextStyle("Swing timer text", function() return swing().textStyle end)
end

local glowChoices = { { "none", "Off" }, { "static", "On" }, { "pulse", "Pulse" } }
local function GlowOptions(page, cfg, prefix, label)
	page:Choice(label or "Glow", glowChoices, Getter(cfg, prefix .. "Glow"), Setter(cfg, prefix .. "Glow"))
	page:Color("Glow color", Getter(cfg, prefix .. "GlowColor"), Setter(cfg, prefix .. "GlowColor"))
	page:Slider("Glow thickness", 1, 6, 1, Getter(cfg, prefix .. "GlowThickness"), Setter(cfg, prefix .. "GlowThickness"))
end

local function BuildPartyPage(page)
	local function cfg() return ns.db.party end
	local function ccfg() return ns.db.party.castbar end
	page:Column(1)
	page:Header("Party frames")
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Button("Test mode on / off", function() if ns.Party.SetTestMode then ns.Party:SetTestMode(not ns.Party.testMode) end end)
	page:Button("Test mode: team of 3", function()
		local P = ns.Party
		if P.SetTestMode then P:SetTestMode(not (P.testMode and P.testPreset == "three"), "three") end
	end)
	page:Check("Include me", Getter(cfg, "showPlayer"), Setter(cfg, "showPlayer"), true)
	page:Slider("Width", 60, 400, 1, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Height", 12, 80, 1, Getter(cfg, "height"), Setter(cfg, "height"))
	page:Slider("Spacing", 0, 60, 1, Getter(cfg, "spacing"), Setter(cfg, "spacing"))
	page:Choice("Grow", { { "DOWN", "Down" }, { "UP", "Up" } }, Getter(cfg, "growth"), Setter(cfg, "growth"))
	page:Header("Power")
	page:Choice("Show power", { { "all", "All" }, { "healer", "Healers" }, { "none", "None" } }, Getter(cfg, "power"), Setter(cfg, "power"))
	page:Slider("Power height", 1, 20, 1, Getter(cfg, "powerHeight"), Setter(cfg, "powerHeight"))
	page:Header("Icons")
	page:Choice("Trinket side", { { "LEFT", "Left" }, { "RIGHT", "Right" } }, Getter(cfg, "trinketSide"), Setter(cfg, "trinketSide"))
	page:Note("Major cooldowns sit beyond the trinket (or right next to the frame outside arena); crowd control sits on the other side.", 36)
	page:Check("Crowd control icons", Getter(cfg, "ccIcon"), Setter(cfg, "ccIcon"))
	page:Slider("Crowd control size (0 = frame height)", 0, 80, 1, Getter(cfg, "ccSize"), Setter(cfg, "ccSize"), true)
	page:Slider("Crowd control icons at once", 1, 3, 1, Getter(cfg, "ccMax"), Setter(cfg, "ccMax"), true)
	page:Check("Major defensive cooldowns", Getter(cfg, "defensiveIcon"), Setter(cfg, "defensiveIcon"))
	page:Check("Major offensive cooldowns", Getter(cfg, "offensiveIcon"), Setter(cfg, "offensiveIcon"))
	page:Choice("Major cooldowns show in", { { "always", "Always" }, { "pvpMplus", "PvP + M+" }, { "pvp", "PvP only" }, { "mplus", "M+ / Dungeons" } },
		Getter(cfg, "majorCDWhere"), Setter(cfg, "majorCDWhere"))
	page:Slider("Major cooldown icon size (0 = frame height)", 0, 80, 1, Getter(cfg, "majorCDSize"), Setter(cfg, "majorCDSize"))
	page:Slider("Major cooldowns per row", 1, 6, 1, Getter(cfg, "majorCDPerRow"), Setter(cfg, "majorCDPerRow"))
	page:Slider("Defensive icons (each kind)", 1, 3, 1, Getter(cfg, "majorCDDefMax"), Setter(cfg, "majorCDDefMax"))
	page:Slider("Offensive icons", 1, 4, 1, Getter(cfg, "majorCDOffMax"), Setter(cfg, "majorCDOffMax"))
	local function aacfg() return ns.db.arenaAssist end
	GlowOptions(page, aacfg, "partyDef", "Defensive CD glow")
	GlowOptions(page, aacfg, "partyOff", "Offensive CD glow")
	page:Note("Shows active major defensives, externals, and offensive cooldowns while running (Blizzard hides teammate remaining cooldowns in Midnight combat).", 46)
	page:Check("Debuffs (dispellable)", Getter(cfg, "dispelIcons"), Setter(cfg, "dispelIcons"))
	page:Check("Color health bar when dispellable", Getter(cfg, "dispelColor"), Setter(cfg, "dispelColor"))
	page:Check("Dispel border when dispellable", Getter(cfg, "dispelBorder"), Setter(cfg, "dispelBorder"))
	DispelStyleOptions(page, cfg)
	page:Note("Turning debuffs off keeps the crowd control icons. Warlocks with Grimoire: Imp Lord automatically see Magic debuffs.", 34)
	page:Choice("Dispellable debuffs go", { { "BELOW", "Below" }, { "SIDE", "After CC" }, { "HEALTH", "Health bar" } }, Getter(cfg, "dispelPosition"), Setter(cfg, "dispelPosition"), true)
	page:Slider("Dispellable debuff size (0 = auto)", 0, 80, 1, Getter(cfg, "dispelSize"), Setter(cfg, "dispelSize"), true)
	page:Slider("Dispellable debuffs X", -1000, 1000, 1, Getter(cfg, "dispelX"), Setter(cfg, "dispelX"))
	page:Slider("Dispellable debuffs Y", -1000, 1000, 1, Getter(cfg, "dispelY"), Setter(cfg, "dispelY"))
	page:Note("Moves them from that spot. Health bar: they start in its bottom left corner, and clicks go through them to the player.", 36)
	page:Check("Buffs", Getter(cfg, "buffs"), Setter(cfg, "buffs"))
	page:Choice("Buffs shown", { { "mine", "Mine" }, { "all", "Everyone's" } }, Getter(cfg, "buffFilter"), Setter(cfg, "buffFilter"), true)
	page:Choice("Buffs go", { { "ON", "On the frame" }, { "BELOW", "Below" } }, Getter(cfg, "buffPosition"), Setter(cfg, "buffPosition"), true)
	page:Slider("Buff size", 8, 40, 1, Getter(cfg, "buffSize"), Setter(cfg, "buffSize"), true)
	page:Slider("Buffs at most", 1, 8, 1, Getter(cfg, "buffMax"), Setter(cfg, "buffMax"), true)
	page:Note("Big defensives keep their own icon and aren't repeated here.", 22)
	page:Check("Fade when out of range", Getter(cfg, "rangeFade"), Setter(cfg, "rangeFade"))
	TargetBorderOptions(page, cfg)
	page:Check("Green cross on healers", Getter(cfg, "healerIcon"), Setter(cfg, "healerIcon"))
	page:Slider("Healer cross size", 6, 100, 1, Getter(cfg, "healerSize"), Setter(cfg, "healerSize"))
	page:Check("Shield on tanks", Getter(cfg, "tankIcon"), Setter(cfg, "tankIcon"))
	page:Slider("Tank shield size", 6, 100, 1, Getter(cfg, "tankSize"), Setter(cfg, "tankSize"))
	page:Check("Ready check status", function() return cfg().readyCheck ~= false end, Setter(cfg, "readyCheck"))
	page:Check("Summon and resurrection icons", Getter(cfg, "statusIcons"), Setter(cfg, "statusIcons"))
	page:Slider("Ready check and status icon size", 8, 100, 1, Getter(cfg, "statusIconSize"), Setter(cfg, "statusIconSize"))
	page:Check("Raid icon (star, skull...)", Getter(cfg, "marker"), Setter(cfg, "marker"))
	page:Slider("Raid icon size", 6, 100, 1, Getter(cfg, "markerSize"), Setter(cfg, "markerSize"))
	page:Dropdown("Raid icon goes", { { "TOP", "Top edge" }, { "BOTTOM", "Bottom edge" }, { "LEFT", "Left edge" }, { "RIGHT", "Right edge" }, { "CENTER", "Middle" } },
		Getter(cfg, "markerAnchor"), Setter(cfg, "markerAnchor"))
	page:Slider("Raid icon X", -1000, 1000, 1, Getter(cfg, "markerX"), Setter(cfg, "markerX"))
	page:Slider("Raid icon Y", -1000, 1000, 1, Getter(cfg, "markerY"), Setter(cfg, "markerY"))
	page:Check("Group leader icon", Getter(cfg, "leaderIcon"), Setter(cfg, "leaderIcon"))
	page:Check("Castbars", Getter(ccfg, "enabled"), Setter(ccfg, "enabled"), true)
	page:Note("Test mode shows looping casts on enabled castbars.", 22)
	page:Slider("Castbar height", 4, 30, 1, Getter(ccfg, "height"), Setter(ccfg, "height"))
	page:Check("PvP trinket in arena", Getter(cfg, "trinket"), Setter(cfg, "trinket"))
	page:Slider("Trinket size (0 = frame height)", 0, 80, 1, Getter(cfg, "trinketSize"), Setter(cfg, "trinketSize"))
	page:Note("Glow options for these icons are on the PvP Assist page.", 22)
	page:Check("Hide in battlegrounds and Blitz", Getter(cfg, "hideInBattlegrounds"), Setter(cfg, "hideInBattlegrounds"))
	page:Check("Hide in raid groups", Getter(cfg, "hideInRaid"), Setter(cfg, "hideInRaid"))
	page:Note("Not in arenas: Solo Shuffle counts as a raid group, but the party frames are your team there.", 36)
	page:Position(nil, function() return "party" end)

	page:Column(2)
	page:Header("Text")
	page:Choice("Name shows", nameChoices, Getter(cfg, "nameFormat"), Setter(cfg, "nameFormat"))
	page:Check("Show level", Getter(cfg, "showLevel"), Setter(cfg, "showLevel"))
	page:Choice("Health text", healthTextChoices, Getter(cfg, "healthText"), Setter(cfg, "healthText"))
	page:Choice("Health number format", healthPrecisionChoices, PrecisionGetter(cfg, "healthPrecision"), Setter(cfg, "healthPrecision"))
	page:TextStyle("Name text", function() return cfg().nameStyle end, { classColor = true })
	page:TextStyle("Health text", function() return cfg().healthStyle end)
	page:TextStyle("Castbar text", function() return ccfg().textStyle end)
	PortraitOptions(page, cfg, "party1")
end

local whereChoices = { { "arena", "Arena" }, { "pvp", "Arena + BGs" }, { "always", "Always" } }

local function BuildArenaAssistPage(page)
	local function cfg() return ns.db.arenaAssist end
	page:Column(1)
	page:Header("PvP Assist")
	page:Button("Test mode on / off", function()
		local AA = ns.ArenaAssist
		AA:SetTestMode(not AA.testMode)
		if ns.Modules.Loaded("party") then ns.Party:SetTestMode(AA.testMode, "arena") end
	end)
	page:Slider("Countdown text size", 0.5, 2.5, 0.05, Getter(cfg, "countdownScale"), Setter(cfg, "countdownScale"))
	page:Note("Timer numbers on party CC, trinkets, the healer warning, Precognition, kicks and Big Debuffs.", 36)
	if not ns.IS_FOREVER then
		page:Check("Title progress on PvP tab (x/100, x/50, x/25)", Getter(cfg, "conquestProgress"), Setter(cfg, "conquestProgress"))
	end
	page:Header("Healer in CC")
	page:Check("Warn when your healer is crowd controlled", Getter(cfg, "healerCC"), Setter(cfg, "healerCC"))
	page:Choice("Where", whereChoices, Getter(cfg, "healerWhere"), Setter(cfg, "healerWhere"))
	page:EditText("Warning text", Getter(cfg, "healerText"), Setter(cfg, "healerText"))
	page:Check("Show the CC icon", Getter(cfg, "healerIcons"), Setter(cfg, "healerIcons"))
	page:Slider("Icon size", 16, 120, 1, Getter(cfg, "healerIconSize"), Setter(cfg, "healerIconSize"))
	page:Check("Play a sound", Getter(cfg, "healerSound"), Setter(cfg, "healerSound"))
	GlowOptions(page, cfg, "healer")
	page:Position(nil, function() return "healerCC" end)
	page:Header("Party frame icons")
	page:Check("Blue glow when the CC is Magic (Singe Magic can remove it)", Getter(cfg, "magicGlow"), Setter(cfg, "magicGlow"))
	page:Note("Party CC icons and the healer warning. Takes effect after /reload.", 22)
	GlowOptions(page, cfg, "cc", "Crowd control glow")
	GlowOptions(page, cfg, "trinket", "Trinket glow")

	page:Header("Big Debuffs (enemy nameplates)")
	page:Check("Show big icons right of enemy nameplates", Getter(cfg, "bigAuras"), Setter(cfg, "bigAuras"))
	page:Choice("Where", whereChoices, Getter(cfg, "bigWhere"), Setter(cfg, "bigWhere"))
	page:Check("Crowd control (Fear, Mortal Coil, stuns...)", Getter(cfg, "bigCC"), Setter(cfg, "bigCC"))
	page:Slider("Crowd control icons", 1, 4, 1, Getter(cfg, "bigCCMax"), Setter(cfg, "bigCCMax"))
	page:Check("Major defensives (own and external)", Getter(cfg, "bigDef"), Setter(cfg, "bigDef"))
	page:Slider("Defensive icons (each kind)", 1, 3, 1, Getter(cfg, "bigDefMax"), Setter(cfg, "bigDefMax"))
	page:Check("Major offensive cooldowns", Getter(cfg, "bigOff"), Setter(cfg, "bigOff"))
	page:Slider("Offensive icons", 1, 4, 1, Getter(cfg, "bigOffMax"), Setter(cfg, "bigOffMax"))
	page:Note("Offensive = the buffs Blizzard flags as important for enemy nameplates.", 22)
	page:Choice("Crowd control side", { { "LEFT", "Left" }, { "RIGHT", "Right" } }, Getter(cfg, "bigCCSide"), Setter(cfg, "bigCCSide"))
	page:Choice("Defensives / offensives side", { { "LEFT", "Left" }, { "RIGHT", "Right" } }, Getter(cfg, "bigBuffSide"), Setter(cfg, "bigBuffSide"))
	page:Note("On the same side, crowd control sits next to the bar.", 22)
	page:Slider("Icon size", 16, 100, 1, Getter(cfg, "bigSize"), Setter(cfg, "bigSize"))
	page:Slider("Gap from the bar", -50, 100, 1, Getter(cfg, "bigX"), Setter(cfg, "bigX"))
	page:Slider("Y offset", -50, 50, 1, Getter(cfg, "bigY"), Setter(cfg, "bigY"))
	page:Check("Don't repeat them in the small aura row", Getter(cfg, "bigHideSmall"), Setter(cfg, "bigHideSmall"))
	GlowOptions(page, cfg, "big", "Big Debuffs glow")
	page:Note("Size and glow changes made during a match apply once it ends (Blizzard locks aura icons while auras are hidden).", 36)

	page:Column(2)
	page:TextStyle("Warning text style", function() return cfg().healerTextStyle end)
	page:Header("Precognition")
	page:Check("Show Precognition on you", Getter(cfg, "precog"), Setter(cfg, "precog"))
	page:Choice("Where", whereChoices, Getter(cfg, "precogWhere"), Setter(cfg, "precogWhere"))
	page:Slider("Icon size", 16, 120, 1, Getter(cfg, "precogSize"), Setter(cfg, "precogSize"))
	GlowOptions(page, cfg, "precog")
	page:TextList("Buffs to show", 60, function() return table.concat(cfg().precogSpells, "\n") end, function(text)
		local list = {}
		for line in text:gmatch("[^\n]+") do
			line = strtrim(line)
			if line ~= "" then table.insert(list, line) end
		end
		cfg().precogSpells = list
	end, "One spell ID per line (a name after the ID is fine).")
	page:Position(nil, function() return "precog" end)
	page:Header("Enemy kicks")
	page:Check("Track enemy interrupts in arena", Getter(cfg, "kicks"), Setter(cfg, "kicks"))
	page:Note("Shows who interrupted you or a teammate. The timer is exact for kicks on you (by class) and an estimate (15 sec) for kicks on teammates. Kicks that don't hit a cast can't be seen.", 76)
	page:Slider("Icon size", 16, 80, 1, Getter(cfg, "kickSize"), Setter(cfg, "kickSize"))
	page:Slider("Icons at once", 1, 6, 1, Getter(cfg, "kickMax"), Setter(cfg, "kickMax"))
	page:Choice("Grow", { { "RIGHT", "Right" }, { "LEFT", "Left" } }, Getter(cfg, "kickGrowth"), Setter(cfg, "kickGrowth"))
	page:Check("Kicker's name", Getter(cfg, "kickNames"), Setter(cfg, "kickNames"))
	page:TextStyle("Name text", function() return cfg().kickNameStyle end)
	GlowOptions(page, cfg, "kick")
	page:Position(nil, function() return "enemyKicks" end)
end

local function BuildMinimapPage(page)
	local function cfg() return ns.db.minimap end
	page:Column(1)
	page:Header("Minimap")
	page:Check("Restyle the minimap", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Note("Position and size stay in Edit Mode.", 22)
	page:EditModeButton()
	page:Choice("Shape", { { "ROUND", "Round" }, { "SQUARE", "Square" } }, Getter(cfg, "shape"), Setter(cfg, "shape"))
	page:Check("Border", Getter(cfg, "border"), Setter(cfg, "border"))
	page:Color("Border color (square)", Getter(cfg, "borderColor"), Setter(cfg, "borderColor"))
	page:Slider("Border thickness (square)", 1, 6, 1, Getter(cfg, "borderSize"), Setter(cfg, "borderSize"))
	page:Check("Hide the bar behind the zone name", Getter(cfg, "hideHeaderArt"), Setter(cfg, "hideHeaderArt"))
	page:Slider("Gap above the map (square)", -10, 20, 1, Getter(cfg, "headerGap"), Setter(cfg, "headerGap"))
	page:Dropdown("Mail icon (square)", { { "TOPRIGHT", "Top right corner" }, { "TOPLEFT", "Top left corner" },
		{ "BOTTOMRIGHT", "Bottom right corner" }, { "BOTTOMLEFT", "Bottom left corner" }, { "DEFAULT", "Blizzard's spot" } },
		Getter(cfg, "mailCorner"), Setter(cfg, "mailCorner"))
	if ns.IS_FOREVER then
		page:Dropdown("Day / night icon (square)", { { "TOPLEFT", "Top left corner" }, { "TOPRIGHT", "Top right corner" },
			{ "BOTTOMLEFT", "Bottom left corner" }, { "BOTTOMRIGHT", "Bottom right corner" },
			{ "DEFAULT", "Blizzard's spot" }, { "HIDE", "Hidden" } }, Getter(cfg, "dielCorner"), Setter(cfg, "dielCorner"))
	end
	if ns.HAS_FOLIO then
		page:Check("Omnium Folio button", Getter(cfg, "folio"), Setter(cfg, "folio"))
		page:Dropdown("Omnium Folio corner (square)", { { "BOTTOMLEFT", "Bottom left" }, { "BOTTOMRIGHT", "Bottom right" },
			{ "TOPLEFT", "Top left" }, { "TOPRIGHT", "Top right" } }, Getter(cfg, "folioCorner"), Setter(cfg, "folioCorner"))
		page:Slider("Omnium Folio size", 0.4, 1.2, 0.05, Getter(cfg, "folioScale"), Setter(cfg, "folioScale"))
		page:Slider("Omnium Folio distance from corner", 0, 40, 1, Getter(cfg, "folioInset"), Setter(cfg, "folioInset"))
		page:Slider("Omnium Folio X nudge", -30, 30, 1, Getter(cfg, "folioX"), Setter(cfg, "folioX"))
		page:Slider("Omnium Folio Y nudge", -30, 30, 1, Getter(cfg, "folioY"), Setter(cfg, "folioY"))
	end
	page:Choice("Buttons", { { "show", "Show" }, { "mouseover", "Mouseover" }, { "hide", "Hide" } }, Getter(cfg, "buttons"), Setter(cfg, "buttons"))
	page:Note(ns.HAS_FOLIO and "Tracking, addon list, zoom and addon minimap buttons. Mail and the Omnium Folio have their own options."
		or "Tracking, addon list, zoom and addon minimap buttons. Mail has its own option.", 36)
	page:Check("Calendar button", Getter(cfg, "calendar"), Setter(cfg, "calendar"))
	page:Slider("Calendar size", 0.5, 2, 0.05, Getter(cfg, "calendarScale"), Setter(cfg, "calendarScale"))
	page:Header("Button collector")
	page:Check("Collect addon minimap buttons into a drawer", Getter(cfg, "buttonCollector"), Setter(cfg, "buttonCollector"))
	page:Dropdown("Drawer button corner", { { "BOTTOMRIGHT", "Bottom right" }, { "BOTTOMLEFT", "Bottom left" },
		{ "TOPRIGHT", "Top right" }, { "TOPLEFT", "Top left" } }, Getter(cfg, "collectorCorner"), Setter(cfg, "collectorCorner"))
	page:Note("Gathers third-party addon minimap buttons into a flat collapsible tray. Steps aside automatically if MinimapButtonButton is loaded.", 44)
	page:Header("Hide automatically in")
	page:Check("Arena", Getter(cfg, "hideArena"), Setter(cfg, "hideArena"))
	page:Check("Battlegrounds", Getter(cfg, "hidePvP"), Setter(cfg, "hidePvP"))
	page:Check("Mythic+", Getter(cfg, "hideMPlus"), Setter(cfg, "hideMPlus"))
	page:Check("Raids", Getter(cfg, "hideRaid"), Setter(cfg, "hideRaid"))
	page:Column(2)
	page:Header("Text")
	page:Check("Zone name", Getter(cfg, "zoneText"), Setter(cfg, "zoneText"))
	page:TextStyle("Zone name", function() return cfg().zoneStyle end)
	page:Check("Clock", Getter(cfg, "clock"), Setter(cfg, "clock"))
	page:TextStyle("Clock", function() return cfg().clockStyle end)
	page:Header("Coordinates")
	page:Check("Show coordinates", function()
		if cfg().coords ~= nil then return cfg().coords end
		return GetCVarBool and GetCVarBool("minimapShowPlayerCoords") or false
	end, Setter(cfg, "coords"))
	page:Choice("Place", { { "BOTTOM", "Bottom" }, { "TOP", "Top" }, { "BELOW", "Below" }, { "ABOVE", "Above" } },
		Getter(cfg, "coordPosition"), Setter(cfg, "coordPosition"))
	page:Slider("X offset", -100, 100, 1, Getter(cfg, "coordX"), Setter(cfg, "coordX"))
	page:Slider("Y offset", -100, 100, 1, Getter(cfg, "coordY"), Setter(cfg, "coordY"))
	page:TextStyle("Coordinates", function() return cfg().coordStyle end)
	page:Header("Stinkie UI button")
	local function mbcfg() return ns.db.minimapButton end
	page:Check("Show Stinkie UI minimap button", Getter(mbcfg, "enabled"), Setter(mbcfg, "enabled"))
	page:Check("Lock button position", Getter(mbcfg, "locked"), Setter(mbcfg, "locked"))
	page:Slider("Button size", 20, 44, 1, Getter(mbcfg, "size"), Setter(mbcfg, "size"))
	page:Button("Reset button position", function()
		mbcfg().angle = 225
		if ns.MinimapButton then ns.MinimapButton:Refresh() end
	end)
	page:Note("Left-click: options. Right-click: Match History (/mh). Middle-click: Match Stats. Drag around the minimap to move.", 36)
end

local function BuildPlateGeneralPage(page)
	local function cfg() return ns.db.nameplates end
	local function scfg() return ns.db.nameplates.stacking end
	page:Column(1)
	page:Header("Nameplates")
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Check("Add \226\128\166 when a name is shortened", Getter(cfg, "nameEllipsis"), Setter(cfg, "nameEllipsis"))
	page:Header("Stacking (plates pushing each other up)")
	page:Check("Stack enemy nameplates", Getter(scfg, "enemies"), Setter(scfg, "enemies"))
	page:Check("Stack friendly nameplates", Getter(scfg, "friendly"), Setter(scfg, "friendly"))
	page:Note("Off: plates stay over their units and may overlap. On: they move apart, upward.", 36)
	page:Slider("Stacking box height (0 = auto)", 0, 80, 1, Getter(scfg, "boxHeight"), Setter(scfg, "boxHeight"))
	page:Note("How much room each plate claims. Lower = stacked plates climb less but sit closer (castbars and auras may overlap). Auto = bar + castbar + 24.", 48)
	page:Slider("Vertical spacing (0 = game default)", 0, 2, 0.05, Getter(scfg, "spacing"), Setter(scfg, "spacing"))
	page:Slider("Slide speed (0 = game default)", 0, 0.2, 0.005, Getter(scfg, "speed"), Setter(scfg, "speed"))
	page:Slider("Distance kept from screen top (0 = default)", 0, 0.5, 0.01, Getter(scfg, "topInset"), Setter(scfg, "topInset"))
	page:Note("These three are older game settings that may no longer exist; /stinkie plates shows which ones this game version has.", 36)
end

local function BuildPlateEnemyPage(page)
	local function cfg() return ns.db.nameplates end
	page:Column(1)
	page:Header("Enemy nameplates")
	page:Slider("Width", 40, 300, 1, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Health height", 2, 40, 1, Getter(cfg, "height"), Setter(cfg, "height"))
	page:Slider("Castbar height", 4, 30, 1, Getter(cfg, "castHeight"), Setter(cfg, "castHeight"))
	page:Choice("Show level", { { "off", "Off" }, { "npc", "NPCs only" }, { "all", "All" } },
		function()
			local c = cfg()
			if not c.showLevel then return "off" end
			return c.showLevelNPCOnly and "npc" or "all"
		end,
		function(v)
			local c = cfg()
			c.showLevel = (v ~= "off")
			c.showLevelNPCOnly = (v == "npc")
		end)
	page:Choice("Health text", healthTextChoices,
		function()
			local c = cfg()
			if not c.showHealthText then return "none" end
			return c.healthTextMode or "percent"
		end,
		function(v)
			local c = cfg()
			if v == "none" then
				c.showHealthText = false
			else
				c.showHealthText = true
				c.healthTextMode = v
			end
		end)
	page:Choice("Health number format", healthPrecisionChoices, PrecisionGetter(cfg, "healthPrecision"), Setter(cfg, "healthPrecision"))
	page:Check("Name inside the bar", Getter(cfg, "nameInBar"), Setter(cfg, "nameInBar"))
	page:Choice("Name shows", nameChoices, Getter(cfg, "nameFormat"), Setter(cfg, "nameFormat"))
	page:Note("Stormwind Guard: First is Stormwind, Last is Guard. Names the game hides in PvP stay whole.", 36)
	page:Slider("Max name length (0 = full)", 0, 40, 1, Getter(cfg, "nameMaxChars"), Setter(cfg, "nameMaxChars"))
	page:Header("Clicking")
	page:Slider("Extra click area, sides", 0, 30, 1, Getter(cfg, "clickPadX"), Setter(cfg, "clickPadX"))
	page:Slider("Extra click area, top/bottom", 0, 20, 1, Getter(cfg, "clickPadY"), Setter(cfg, "clickPadY"))
	page:Column(2)
	page:TextStyle("Name", function() return cfg().nameStyle end, { classColor = true })
	page:Header("Arena 1 / 2 / 3 numbers")
	page:Check("Show 1 / 2 / 3 above enemy nameplates in Arena", Getter(cfg, "arenaNumbers"), Setter(cfg, "arenaNumbers"))
	page:Slider("Arena number size", 10, 40, 1, Getter(cfg, "arenaNumberSize"), Setter(cfg, "arenaNumberSize"))
	page:TextStyle("Health text", function() return cfg().healthStyle end)
	page:TextStyle("Castbar text", function() return cfg().castStyle end)
end

local function BuildPlateFriendlyPage(page)
	local function cfg() return ns.db.nameplates end
	page:Column(1)
	page:Header("Friendly nameplates")
	page:Slider("Width", 10, 300, 1, Getter(cfg, "friendlyWidth"), Setter(cfg, "friendlyWidth"))
	page:Slider("Health height", 1, 40, 1, Getter(cfg, "friendlyHeight"), Setter(cfg, "friendlyHeight"))
	page:Check("Show level", Getter(cfg, "friendlyShowLevel"), Setter(cfg, "friendlyShowLevel"))
	page:Choice("Health text", healthTextChoices,
		function()
			local c = cfg()
			if not c.friendlyHealthText then return "none" end
			return c.friendlyHealthTextMode or "percent"
		end,
		function(v)
			local c = cfg()
			if v == "none" then
				c.friendlyHealthText = false
			else
				c.friendlyHealthText = true
				c.friendlyHealthTextMode = v
			end
		end)
	page:Choice("Health number format", healthPrecisionChoices, PrecisionGetter(cfg, "friendlyHealthPrecision"), Setter(cfg, "friendlyHealthPrecision"))
	page:Check("Name on the health bar", Getter(cfg, "friendlyNameInBar"), Setter(cfg, "friendlyNameInBar"))
	page:Choice("Name shows", nameChoices, Getter(cfg, "friendlyNameFormat"), Setter(cfg, "friendlyNameFormat"))
	page:Slider("Max name length (0 = full)", 0, 40, 1, Getter(cfg, "friendlyNameMaxChars"), Setter(cfg, "friendlyNameMaxChars"))
	page:Slider("Lower friendly plates by", 0, 60, 1, Getter(cfg, "friendlyLower"), Setter(cfg, "friendlyLower"))
	page:Note("Makes room above them for quest and interact icons.", 22)
	page:Check("Click-through", Getter(cfg, "friendlyClickThrough"), Setter(cfg, "friendlyClickThrough"))
	page:Check("Your target gets the full plate and target border", Getter(cfg, "friendlyTargetFull"), Setter(cfg, "friendlyTargetFull"))
	page:Column(2)
	page:TextStyle("Name", function() return cfg().friendlyNameStyle end, { classColor = true })
	page:TextStyle("Health text", function() return cfg().friendlyHealthStyle end)
end

local function BuildPlateTargetPage(page)
	local function cfg() return ns.db.nameplates end
	local function hcfg() return ns.db.nameplates.highlight end
	page:Column(1)
	page:Header("Target highlight")
	page:Slider("Border thickness", 1, 6, 1, Getter(hcfg, "thickness"), Setter(hcfg, "thickness"))
	page:Slider("Border outside the bar", 0, 6, 1, Getter(hcfg, "outset"), Setter(hcfg, "outset"))
	page:Color("Border color", Getter(hcfg, "color"), Setter(hcfg, "color"))
	page:Check("Show > < around the target", Getter(hcfg, "arrows"), Setter(hcfg, "arrows"))
	page:Slider("Arrow size", 8, 80, 1, Getter(hcfg, "arrowSize"), Setter(hcfg, "arrowSize"))
	page:Slider("Target plate scale", 1, 1.6, 0.05, function() return hcfg().scale or 1 end, Setter(hcfg, "scale"))
	page:Header("Threat")
	page:Check("Threat % on your enemy target", Getter(cfg, "threatText"), Setter(cfg, "threatText"))
	page:Choice("Spot above the health bar", { { "LEFT", "Left" }, { "CENTER", "Center" }, { "RIGHT", "Right" } }, Getter(cfg, "threatSide"), Setter(cfg, "threatSide"))
	page:Slider("Yellow from (%)", 1, 99, 1, Getter(cfg, "threatYellow"), Setter(cfg, "threatYellow"))
	page:Slider("Orange from (%)", 1, 99, 1, Getter(cfg, "threatOrange"), Setter(cfg, "threatOrange"))
	page:Note("Green to start, red when you hold aggro. Orange at 100% means you have aggro but someone is about to take it. It only shows while the game gives a number. Where the game hides the number, the color follows its threat level instead.", 62)
	page:TextStyle("Threat text", function() return cfg().threatStyle end, { noColor = true })
end

local function BuildPlateIconsPage(page)
	local function cfg() return ns.db.nameplates end
	page:Column(1)
	page:Header("Target markers")
	page:Check("Above enemy nameplates", Getter(cfg, "marker"), Setter(cfg, "marker"))
	page:Slider("Enemy marker size", 12, 64, 1, Getter(cfg, "markerSize"), Setter(cfg, "markerSize"))
	page:Check("Above friendly nameplates", Getter(cfg, "friendlyMarker"), Setter(cfg, "friendlyMarker"))
	page:Slider("Friendly marker size", 12, 64, 1, Getter(cfg, "friendlyMarkerSize"), Setter(cfg, "friendlyMarkerSize"))
	page:Header("Quest mobs")
	page:Check("Quest mark on enemies your quests want", Getter(cfg, "questIcon"), Setter(cfg, "questIcon"))
	page:Slider("Quest mark size", 8, 64, 1, Getter(cfg, "questIconSize"), Setter(cfg, "questIconSize"))
	page:Choice("Quest mark goes", { { "LEFT", "Left" }, { "RIGHT", "Right" }, { "TOP", "Above" }, { "BOTTOM", "Below" } },
		Getter(cfg, "questIconAnchor"), Setter(cfg, "questIconAnchor"))
	page:Slider("Quest mark X", -200, 200, 1, Getter(cfg, "questIconX"), Setter(cfg, "questIconX"))
	page:Slider("Quest mark Y", -200, 200, 1, Getter(cfg, "questIconY"), Setter(cfg, "questIconY"))
	page:Header("Out-of-combat icon (Sap)")
	page:Check("Sap icon on enemies out of combat", Getter(cfg, "oocIcon"), Setter(cfg, "oocIcon"))
	page:Check("Only on enemy players", Getter(cfg, "oocIconPlayersOnly"), Setter(cfg, "oocIconPlayersOnly"))
	page:Slider("Sap icon size", 8, 64, 1, Getter(cfg, "oocIconSize"), Setter(cfg, "oocIconSize"))
	page:Choice("Sap icon goes", { { "LEFT", "Left" }, { "RIGHT", "Right" }, { "TOP", "Above" }, { "BOTTOM", "Below" } },
		Getter(cfg, "oocIconAnchor"), Setter(cfg, "oocIconAnchor"))
	page:Slider("Sap icon X", -200, 200, 1, Getter(cfg, "oocIconX"), Setter(cfg, "oocIconX"))
	page:Slider("Sap icon Y", -200, 200, 1, Getter(cfg, "oocIconY"), Setter(cfg, "oocIconY"))
	page:Header("Healers and elites")
	page:Check("Red cross over enemy healers", Getter(cfg, "enemyHealerIcon"), Setter(cfg, "enemyHealerIcon"))
	page:Slider("Enemy cross size", 6, 100, 1, Getter(cfg, "healerSize"), Setter(cfg, "healerSize"))
	page:Check("Green cross over friendly healers", Getter(cfg, "healerIcon"), Setter(cfg, "healerIcon"))
	page:Slider("Friendly cross size", 6, 100, 1, Getter(cfg, "friendlyHealerSize"), Setter(cfg, "friendlyHealerSize"))
	page:Check("Inspect nearby players to find healers", Getter(cfg, "inspectHealers"), Setter(cfg, "inspectHealers"))
	page:Note("Outside a group the game doesn't say who is a healer, so Stinkie UI inspects nearby players one at a time (out of combat, not in arena or battlegrounds).", 62)
	page:Check("Elite / boss star", Getter(cfg, "eliteIcon"), Setter(cfg, "eliteIcon"))
	page:Slider("Star size", 8, 30, 1, Getter(cfg, "eliteSize"), Setter(cfg, "eliteSize"))
	page:Column(2)
	page:Header("Spec icons")
	page:Check("Above enemy players", Getter(cfg, "specIcons"), Setter(cfg, "specIcons"))
	page:Check("Above friendly players", Getter(cfg, "specIconsFriendly"), Setter(cfg, "specIconsFriendly"))
	page:Slider("Spec icon size", 10, 60, 1, Getter(cfg, "specIconSize"), Setter(cfg, "specIconSize"))
	page:Dropdown("Spec icon position", { { "LEFT", "Left of the healer cross" }, { "RIGHT", "Right of the healer cross" },
		{ "CENTER", "Centered, cross to the right" }, { "ABOVE", "Centered, cross above" } },
		Getter(cfg, "specAnchor"), Setter(cfg, "specAnchor"))
	page:Slider("Spec icon X offset", -60, 60, 1, Getter(cfg, "specX"), Setter(cfg, "specX"))
	page:Slider("Spec icon Y offset", -30, 60, 1, Getter(cfg, "specY"), Setter(cfg, "specY"))
	page:Note("Spec comes from Blizzard's arena helper in arena, the scoreboard in battlegrounds, and a quiet inspect elsewhere (out of combat).", 48)
	page:Header("Quest / interact icon")
	page:Slider("Icon size", 0.5, 4, 0.1, Getter(cfg, "softIconScale"), Setter(cfg, "softIconScale"))
	page:Slider("Icon height above the plate", -10, 60, 1, Getter(cfg, "softIconY"), Setter(cfg, "softIconY"))
	page:Note("The icon over the unit you soft-target (quest, talk, loot).", 22)
	page:Header("Flag / orb carriers")
	page:Check("Carrier icon (battlegrounds)", Getter(cfg, "carrierIcon"), Setter(cfg, "carrierIcon"))
	page:Slider("Carrier icon size", 16, 120, 1, Getter(cfg, "carrierSize"), Setter(cfg, "carrierSize"))
	page:Choice("Carrier icon position", { { "ABOVE", "Above name" }, { "LEFT", "Left of bar" }, { "TOP", "Top (old)" } },
		Getter(cfg, "carrierAnchor"), Setter(cfg, "carrierAnchor"))
	page:Slider("Carrier X offset", -60, 60, 1, Getter(cfg, "carrierX"), Setter(cfg, "carrierX"))
	page:Slider("Carrier Y offset", -60, 60, 1, Getter(cfg, "carrierY"), Setter(cfg, "carrierY"))
end

local function BuildPlateAurasPage(page)
	local function cfg() return ns.db.nameplates end
	local function imp() return ns.db.nameplates.important end
	page:Column(1)
	page:Header("Nameplate auras")
	page:Slider("Aura size", 12, 48, 1, Getter(cfg, "auraSize"), Setter(cfg, "auraSize"), true)
	page:Check("Crowd control", Getter(cfg, "showCC"), Setter(cfg, "showCC"))
	page:Check("Big and external defensives", Getter(cfg, "showDefensives"), Setter(cfg, "showDefensives"))
	page:Slider("Max debuffs", 0, 12, 1, Getter(cfg, "maxAuras"), Setter(cfg, "maxAuras"))
	page:Check("Only my debuffs", Getter(cfg, "auraOnlyMine"), Setter(cfg, "auraOnlyMine"))
	page:Choice("Debuffs shown", { { "all", "All" }, { "important", "Important" }, { "whitelist", "Whitelist" } },
		Getter(cfg, "auraMode"), Setter(cfg, "auraMode"))
	page:Note("Important = the debuffs Blizzard flags for nameplates (your key DoTs, slows, roots). Whitelist = only the spells listed. The blacklist always applies.", 62)
	page:TextList("Whitelist", 90, function() return SpellListText(cfg().auraWhitelist) end,
		function(t) cfg().auraWhitelist = ParseSpellList(t) end,
		"One spell ID or spell name per line.")
	page:TextList("Blacklist", 90, function() return SpellListText(cfg().auraBlacklist) end,
		function(t) cfg().auraBlacklist = ParseSpellList(t) end)
	local function mp() return ns.db.nameplates.mplusPriority end
	local function caster() return ns.db.nameplates.casterColor end
	local function custom() return ns.db.nameplates.customColors end
	page:Header("Priority bar colors (Mythic+ / Raids)")
	page:Button("Enable M+ Priority Preset (Boss / Lieutenant / Caster)", function()
		local m = mp()
		local cs = caster()
		m.boss = true
		m.bossColor = { 0.92, 0.25, 0.72 }
		m.lieutenant = true
		m.lieutenantColor = { 0.62, 0.36, 0.96 }
		cs.enabled = true
		cs.color = { 0.35, 0.78, 1.00 }
		cs.players = false
		ns:Refresh()
		if ns.Options and ns.Options.SyncCurrentPage then ns.Options.SyncCurrentPage() end
	end, 260)
	page:Check("Color boss enemy nameplates", Getter(mp, "boss"), Setter(mp, "boss"))
	page:Color("Boss color", Getter(mp, "bossColor"), Setter(mp, "bossColor"))
	page:Check("Color lieutenant / miniboss enemy nameplates", Getter(mp, "lieutenant"), Setter(mp, "lieutenant"))
	page:Color("Lieutenant / miniboss color", Getter(mp, "lieutenantColor"), Setter(mp, "lieutenantColor"))
	page:Check("Color caster enemy nameplates", Getter(caster, "enabled"), Setter(caster, "enabled"))
	page:Color("Caster color", Getter(caster, "color"), Setter(caster, "color"))
	page:Check("Also color enemy caster players (overrides class color)", Getter(caster, "players"), Setter(caster, "players"))
	page:Note("Uses Blizzard's native Boss, Lieutenant (M+ priority elites), and Mana-caster flags — works 100% in Midnight Mythic+ combat where NPC names and IDs are hidden. Priority: Important > Custom > Boss > Lieutenant > Caster.", 68)
	page:Check("Custom priority color list", Getter(custom, "enabled"), Setter(custom, "enabled"))
	page:Color("Custom color", Getter(custom, "color"), Setter(custom, "color"))
	page:TextList("Custom color units", 90, function() return table.concat(custom().units or {}, "\n") end,
		function(t) custom().units = SplitLines(t) end,
		"English unit names or NPC IDs, one per line (works outside secret-identity combat).")

	page:Column(2)
	page:Header("Enemy unit types")
	local NPm = ns.Nameplates
	local function UT(key) return function() return NPm.GetUnitType(key) end, function(v) NPm.SetUnitType(key, v) end end
	page:Check("Pets (hunter, warlock, unholy ghoul)", UT("pets"))
	page:Check("Guardians / minor pets (temporary summons)", UT("guardians"))
	page:Check("Totems", UT("totems"))
	page:Check("Trivial units", UT("minor"))
	page:Slider("Pet / totem plate width %", 30, 100, 5, function() return math.floor((cfg().minionScale or 1) * 100 + 0.5) end,
		function(v) cfg().minionScale = v / 100 end)
	page:Check("Let the game shrink pet / totem plates", Getter(cfg, "shrinkMinions"), function(v) cfg().shrinkMinions = v; NPm:ApplyCVars() end)
	page:Note("Hiding totems also hides important totems. The game's own \"simplified\" setting scales pet, guardian and totem plates down, bar and text together; off here, they use the sizes set on this page.", 48)
	page:Header("Important units")
	page:Check("Highlight important units", Getter(imp, "enabled"), Setter(imp, "enabled"))
	page:Color("Color", Getter(imp, "color"), Setter(imp, "color"))
	page:Slider("Width (x normal plate)", 0.5, 3, 0.05, Getter(imp, "widthScale"), Setter(imp, "widthScale"))
	page:Slider("Height (x normal plate)", 0.5, 4, 0.05, Getter(imp, "heightScale"), Setter(imp, "heightScale"))
	page:Check("Border in the same color", Getter(imp, "border"), Setter(imp, "border"))
	page:Slider("Extra click area", 0, 40, 1, Getter(imp, "clickPad"), Setter(imp, "clickPad"))
	page:TextList("Units", 140, function() return table.concat(imp().units, "\n") end,
		function(t) imp().units = SplitLines(t) end,
		"English unit names or NPC IDs, one per line. Important plates are drawn on top, at the size above.")
	page:Note("Rated PvP can hide unit names and NPC IDs from addons. While Guardians / minor pets is off, the option below highlights all enemy totems so Grounding, Tremor and Psyfiend still stand out. Units carrying one of the listed auras also get a glowing icon.", 74)
	page:Check("Highlight enemy totems when names are hidden", Getter(imp, "secretTotems"), Setter(imp, "secretTotems"))
	page:Check("Aura icon on important units (works when names are hidden)", Getter(imp, "auraMarker"), Setter(imp, "auraMarker"))
	page:Slider("Aura icon size", 16, 80, 1, Getter(imp, "auraSize"), Setter(imp, "auraSize"))
	page:TextList("Auras (spell IDs)", 60, function() return table.concat(imp().auraIDs or {}, "\n") end,
		function(t) imp().auraIDs = SplitLines(t); if ns.Nameplates.RefreshImportantAuras then ns.Nameplates.RefreshImportantAuras() end end,
		"One spell ID per line. 8178 = Grounding Totem Effect. /stinkie auras on a targeted totem shows whether its name is hidden.")
end

local function BuildActionBarPage(page)
	local function cfg() return ns.db.actionBars end
	local AB = ns.ActionBars
	local selectedBar = AB.BARS[1][1]
	local function barCfg() return AB.EnsureBar(selectedBar, cfg()) end
	local function barGet(key, fallback)
		return function()
			local b = cfg().bars and cfg().bars[selectedBar]
			if b and b[key] ~= nil then return b[key] end
			if fallback ~= nil then return fallback end
			return cfg()[key]
		end
	end
	local function barSet(key)
		return function(v)
			barCfg()[key] = v
			ns:Refresh()
		end
	end

	page:Column(1)
	page:Header("Action bars")
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Note("Restyles Blizzard's bars. Grid rows, columns, padding and position stay in Edit Mode; per-bar scale, visibility, font and borders are below. Turns itself off if Bartender, Dominos or ElvUI is loaded.", 62)
	page:EditModeButton()
	page:Check("Hide Blizzard bar art", Getter(cfg, "hideArt"), Setter(cfg, "hideArt"), true)
	page:Check("Show macro names", Getter(cfg, "macroText"), Setter(cfg, "macroText"))
	page:Check("Show keybinds", Getter(cfg, "hotkeys"), Setter(cfg, "hotkeys"))
	page:Check("Keybinds off: show them when hovering a bar", Getter(cfg, "hotkeysHover"), Setter(cfg, "hotkeysHover"))
	page:Check("Lock buttons", AB.ButtonsLocked, AB.SetButtonsLocked)
	page:Note("Stops buttons being dragged off the bars. This is the game's own Lock Action Bars setting. Shift still moves them while locked.", 48)
	page:Slider("Icon zoom (shared with cooldowns)", 0, 0.2, 0.01, function() return ns.db.cooldowns.iconZoom end,
		function(v) ns.db.cooldowns.iconZoom = v end)
	page:Slider("Button border thickness (px)", 0, 4, 1, Getter(cfg, "borderSize"), Setter(cfg, "borderSize"))
	page:Dropdown("Action bar font", function()
		if ns.WarmBundledFonts then ns.WarmBundledFonts(false) end
		local items = { { "", "Use global font" } }
		for _, f in ipairs(ns.FONTS) do
			if f[1] == cfg().font or ns.FontLoads(f[2]) then items[#items + 1] = { f[1], f[1], f[2] } end
		end
		return items
	end, Getter(cfg, "font"), Setter(cfg, "font"))
	page:Check("Show cooldown numbers", Getter(cfg, "cooldownNumbers"), Setter(cfg, "cooldownNumbers"))
	page:Slider("Cooldown number size", 0.5, 2, 0.05, Getter(cfg, "cooldownScale"), Setter(cfg, "cooldownScale"))

	page:Header("Individual bar settings")
	page:Dropdown("Bar", function()
		local items = {}
		for _, def in ipairs(AB.BARS) do items[#items + 1] = { def[1], def[2] } end
		return items
	end, function() return selectedBar end, function(v)
		selectedBar = v
		page:SyncAll()
	end)
	page:Choice("Visibility", { { "show", "Show" }, { "mouseover", "Mouseover" }, { "hide", "Hide" } },
		function() return AB.BarMode(selectedBar, cfg()) end,
		function(v)
			barCfg().mode = v
			cfg().mouseover[selectedBar] = (v == "mouseover")
			ns:Refresh()
			page:SyncAll()
		end)
	page:Choice("Hide / fade when", { { "always", "Always" }, { "conditions", "Only in..." } },
		barGet("fadeWhen"), barSet("fadeWhen"))
	page:Check("In combat", barGet("fadeCombat"), barSet("fadeCombat"))
	page:Check("Out of combat", barGet("fadeOutOfCombat", false), barSet("fadeOutOfCombat"))
	page:Check("In arena", barGet("fadeArena"), barSet("fadeArena"))
	page:Check("In battlegrounds", barGet("fadeBG"), barSet("fadeBG"))
	page:Check("In dungeons", barGet("fadeDungeon"), barSet("fadeDungeon"))
	page:Check("In raids", barGet("fadeRaid"), barSet("fadeRaid"))
	page:Slider("Faded opacity (mouseover)", 0, 0.5, 0.05, barGet("fadeAlpha"), barSet("fadeAlpha"))
	page:Slider("Bar scale", 0.5, 2, 0.05, barGet("scale", 1), barSet("scale"))
	page:Note("Each bar has its own visibility, fade conditions and scale. Scale applies out of combat (leave at 1 to keep Edit Mode's size).", 48)

	page:Column(2)
	page:TextStyle("Keybind text", function() return cfg().hotkeyStyle end)
	page:Slider("Keybind X", -20, 20, 1, Getter(cfg, "hotkeyX"), Setter(cfg, "hotkeyX"))
	page:Slider("Keybind Y", -20, 20, 1, Getter(cfg, "hotkeyY"), Setter(cfg, "hotkeyY"))
	page:TextStyle("Charges / count text", function() return cfg().countStyle end)
	page:Slider("Count X", -20, 20, 1, Getter(cfg, "countX"), Setter(cfg, "countX"))
	page:Slider("Count Y", -20, 20, 1, Getter(cfg, "countY"), Setter(cfg, "countY"))
	page:TextStyle("Macro name text", function() return cfg().macroStyle end)
	page:Slider("Macro Y", -20, 20, 1, Getter(cfg, "macroY"), Setter(cfg, "macroY"))
end

local function BuildChatPage(page)
	local function cfg() return ns.db.chat end
	local CH = ns.Chat
	page:Column(1)
	page:Header("Chat")
	page:Check("Restyle chat", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Note("Restyles Blizzard's chat windows. Tabs, channels and window size and position stay in Blizzard's chat settings. Turns itself off if Chattynator, Prat or ElvUI is loaded.", 62)
	page:Header("Window")
	page:Color("Background color", Getter(cfg, "bgColor"), Setter(cfg, "bgColor"))
	page:Slider("Background opacity", 0, 1, 0.05, Getter(cfg, "bgAlpha"), Setter(cfg, "bgAlpha"))
	page:Check("Border", Getter(cfg, "border"), Setter(cfg, "border"))
	page:Color("Tab color", Getter(cfg, "tabColor"), Setter(cfg, "tabColor"))
	page:Slider("Tab opacity", 0, 1, 0.05, Getter(cfg, "tabAlpha"), Setter(cfg, "tabAlpha"))
	page:Slider("Unselected tab text opacity", 0, 1, 0.05, Getter(cfg, "tabInactiveAlpha"), Setter(cfg, "tabInactiveAlpha"))
	page:TextStyle("Tab text", function() return cfg().tabStyle end)
	page:Header("Visibility")
	page:Check("Hide until mouseover", Getter(cfg, "mouseover"), Setter(cfg, "mouseover"))
	page:Slider("Faded opacity", 0, 0.5, 0.05, Getter(cfg, "fadeAlpha"), Setter(cfg, "fadeAlpha"))
	page:Check("Show briefly on new messages", Getter(cfg, "showOnMessage"), Setter(cfg, "showOnMessage"))
	page:Slider("Seconds shown", 1, 30, 1, Getter(cfg, "showOnMessageTime"), Setter(cfg, "showOnMessageTime"))
	page:Choice("Side buttons (menu, channels, social)", { { "show", "Show" }, { "hide", "Hide" } }, Getter(cfg, "buttons"), Setter(cfg, "buttons"))
	page:Check("Social button beside the chat tabs", Getter(cfg, "socialByTabs"), Setter(cfg, "socialByTabs"), true)
	page:Header("Tabs")
	page:Check("Flash tabs on new messages", Getter(cfg, "flashTabs"), Setter(cfg, "flashTabs"), true)
	page:Check("Only flash for messages from players", Getter(cfg, "flashPlayerOnly"), Setter(cfg, "flashPlayerOnly"))
	page:Choice("Whispers show in", { { "both", "Both" }, { "main", "Main tab" }, { "tab", "Own tab" } }, Getter(cfg, "whisperDisplay"), Setter(cfg, "whisperDisplay"))
	page:Note("Character and Battle.net whispers. Both: a tab for each person, plus the main tab, so closing a tab loses nothing.", 36)
	page:Check("Tab in the chat box switches chat type", Getter(cfg, "tabCycle"), Setter(cfg, "tabCycle"))
	page:Note("Say, then party, raid, instance and guild when you're in them, then the last 5 people you whispered with. Shift + Tab goes back. A slash command still completes with Tab.", 48)
	page:Header("Copy")
	page:Check("Copy button (top right, on mouseover)", Getter(cfg, "copyButton"), Setter(cfg, "copyButton"))
	page:Check("Drag over chat text to copy it", Getter(cfg, "dragCopy"), Setter(cfg, "dragCopy"))
	page:Button("Copy chat now", function() if CH and CH.ShowCopy then CH.ShowCopy() end end)
	page:Header("Saved messages")
	page:Choice("Keep messages", { { "session", "Next login" }, { "reload", "Reloads only" }, { "off", "Off" } },
		Getter(cfg, "history"), Setter(cfg, "history"))
	page:Note("Next login: messages come back after a reload and after your next login, then drop off. Lines sent while you're in an arena, battleground, dungeon or raid can't be saved; the game hides their text from addons there.", 76)
	page:Check("Whisper tabs get their conversation back", Getter(cfg, "restoreWhispers"), Setter(cfg, "restoreWhispers"))
	page:Note("The game closes whisper tabs on a reload or logout, and only the game can open one. When you next whisper that person, or they whisper you, their tab comes back with what was said before.", 62)
	page:Slider("Messages kept per window", 50, 1000, 50, Getter(cfg, "historyLines"), Setter(cfg, "historyLines"))
	page:Check("Line above restored messages", Getter(cfg, "restoreDivider"), Setter(cfg, "restoreDivider"))
	page:Button("Clear saved messages", function() if CH and CH.ClearHistory then CH.ClearHistory() ns:Print("Saved chat cleared.") end end)

	page:Column(2)
	page:Header("Text")
	local tabDrop
	local selectedTab = 1
	local function TabChoices()
		local tabs = CH and CH.OpenTabs and CH.OpenTabs() or {}
		local c = cfg()
		local def = c.fontSize or 0
		local defLabel = def > 0 and ("default: " .. def) or "game's own"
		local items = {}
		local found = false
		for _, t in ipairs(tabs) do
			local own = CH.GetTabFontSize(t.id)
			local label = own > 0 and (t.name .. " (" .. own .. ")") or (t.name .. " (" .. defLabel .. ")")
			items[#items + 1] = { t.id, label }
			if t.id == selectedTab then found = true end
		end
		if #items == 0 then
			items[1] = { 1, "General (" .. defLabel .. ")" }
			selectedTab = 1
		elseif not found then
			selectedTab = items[1][1]
		end
		return items
	end
	page:Slider("Default font size (0 = game's own)", 0, 27, 1, Getter(cfg, "fontSize"), function(v)
		cfg().fontSize = v
		if tabDrop and tabDrop.Sync then tabDrop.Sync() end
	end)
	tabDrop = page:Dropdown("Chat tab", TabChoices, function() return selectedTab end, function(v)
		selectedTab = v
		page:SyncAll()
	end)
	page:Slider("Tab font size (0 = default)", 0, 27, 1,
		function() return CH and CH.GetTabFontSize and CH.GetTabFontSize(selectedTab) or 0 end,
		function(v)
			if CH and CH.SetTabFontSize then CH.SetTabFontSize(selectedTab, v) end
			if tabDrop and tabDrop.Sync then tabDrop.Sync() end
		end)
	page:Note("0 uses the default font size above. Right-clicking a chat tab and picking Font Size updates that tab here too.", 42)
	page:Choice("Outline", { { "NONE", "None" }, { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" } }, Getter(cfg, "outline"), Setter(cfg, "outline"))
	page:Slider("Message spacing", 0, 10, 1, Getter(cfg, "spacing"), Setter(cfg, "spacing"))
	page:Check("Indent wrapped lines", Getter(cfg, "indent"), Setter(cfg, "indent"))
	page:Header("Timestamps")
	page:Choice("Timestamps", { { "none", "None" }, { "hm", "HH:MM" }, { "hms", "HH:MM:SS" } }, Getter(cfg, "timestamps"), Setter(cfg, "timestamps"))
	page:Check("24-hour clock", Getter(cfg, "clock24"), Setter(cfg, "clock24"))
	page:Choice("Layout", { { "inline", "In the line" }, { "column", "Own column" } }, Getter(cfg, "timestampMode"), Setter(cfg, "timestampMode"))
	page:Slider("Column gap", 2, 30, 1, Getter(cfg, "columnGap"), Setter(cfg, "columnGap"))
	page:Color("Timestamp color", Getter(cfg, "timestampColor"), Setter(cfg, "timestampColor"))
	page:Note("Own column pads every time to the same width so messages start at the same spot. Wrapped lines use the game's indent, which addons can't size.", 50)
	page:Header("Names and channels")
	page:Choice("Channel names", { { "full", "Full" }, { "short", "Short" }, { "name", "Name" } }, Getter(cfg, "channelStyle"), Setter(cfg, "channelStyle"))
	page:Note("[2. Trade - City] becomes [2] (Short) or [Trade] (Name). Party, Raid, Guild and Instance become P, R, G and I.", 36)
	page:Check("Remove brackets", Getter(cfg, "removeBrackets"), Setter(cfg, "removeBrackets"))
	page:Check("Hide realm names", Getter(cfg, "hideRealms"), Setter(cfg, "hideRealms"))
	page:Check("\"From Name:\" for incoming whispers", Getter(cfg, "shortWhispers"), Setter(cfg, "shortWhispers"))
	page:Check("Class colors for names", Getter(cfg, "classColors"), Setter(cfg, "classColors"))
	page:Check("Show player level", Getter(cfg, "showLevel"), Setter(cfg, "showLevel"))
	page:Check("Not at max level", Getter(cfg, "levelHideMax"), Setter(cfg, "levelHideMax"))
	page:Note("Levels are known for your group, guild and friends, and for players you target or mouse over. New settings apply to new lines.", 50)
	page:Header("Colors")
	if CH and CH.COLOR_TYPES then
		for _, def in ipairs(CH.COLOR_TYPES) do
			page:Color(def[2], function() return CH.GetColor(def[1]) end, function(c) CH.SetColor(def[1], c) end)
		end
		for i = 1, CH.CHANNEL_SLOTS do
			local key = "CHANNEL" .. i
			local name = CH.ChannelName and CH.ChannelName(i)
			page:Color("Channel " .. i .. (name and (" (" .. name .. ")") or ""), function() return CH.GetColor(key) end, function(c) CH.SetColor(key, c) end)
		end
	end
end

local function BuildMiscPage(page)
	local function gcd() return ns.db.misc.gcd end
	page:Column(1)
	page:Header("GCD History")
	page:Check("Enabled", Getter(gcd, "enabled"), Setter(gcd, "enabled"))
	page:Note("Icons of the spells you cast, newest first, sliding along as you cast more.", 36)
	page:Button("Test", function() if ns.Misc and ns.Misc.TestGCD then ns.Misc.TestGCD() end end)
	page:Slider("Icon size", 16, 80, 1, Getter(gcd, "size"), Setter(gcd, "size"))
	page:Slider("Icons shown", 2, 12, 1, Getter(gcd, "count"), Setter(gcd, "count"))
	page:Slider("Spacing", 0, 20, 1, Getter(gcd, "spacing"), Setter(gcd, "spacing"))
	page:Dropdown("Older icons move", { { "RIGHT", "Right" }, { "LEFT", "Left" }, { "UP", "Up" }, { "DOWN", "Down" } },
		Getter(gcd, "direction"), Setter(gcd, "direction"))
	page:Slider("Seconds on screen", 2, 30, 1, Getter(gcd, "duration"), Setter(gcd, "duration"))
	page:Choice("Show", { { "always", "Always" }, { "combat", "In combat" }, { "pvp", "Arena + BGs" } }, Getter(gcd, "where"), Setter(gcd, "where"))
	page:Check("Interrupted casts (red)", Getter(gcd, "showInterrupted"), Setter(gcd, "showInterrupted"))
	page:Position(nil, function() return "gcdHistory" end)
	page:TextList("Ignored spells", 90, function() return SpellListText(gcd().ignore) end,
		function(text) gcd().ignore = ParseSpellList(text) end, "One spell ID or name per line. Auto Attack and Auto Shot are ignored by default.")

	page:Column(2)
	local function apm() return ns.db.misc.apm end
	page:Header("APM")
	page:Check("Enabled", Getter(apm, "enabled"), Setter(apm, "enabled"))
	page:Note("Actions per minute over the last few seconds, scaled to a minute.", 22)
	page:Choice("Count", { { "casts", "Casts" }, { "keys", "Key presses" } }, Getter(apm, "count"), Setter(apm, "count"))
	page:Note("Casts: your successful casts, without auto attacks and auto shots. Key presses: every key you press, movement too; a held key counts once and Shift, Ctrl and Alt alone don't count. Typing in chat doesn't count.", 76)
	page:Slider("Seconds counted", 10, 60, 5, Getter(apm, "window"), Setter(apm, "window"))
	page:Choice("Show", { { "always", "Always" }, { "combat", "In combat" }, { "pvp", "Arena + BGs" } }, Getter(apm, "where"), Setter(apm, "where"))
	page:Check("\"APM\" label", Getter(apm, "label"), Setter(apm, "label"))
	page:Check("Fight average next to it", Getter(apm, "showFight"), Setter(apm, "showFight"))
	page:TextStyle("APM text", function() return apm().textStyle end)
	page:Position(nil, function() return "apm" end)
end

-- things done for you: each one is off until it's asked for
local function BuildAutomationPage(page)
	local function decor() return ns.db.misc.decor end
	local function auto() return ns.db.misc.auto end
	local function quick() return ns.db.misc.quickBuy end
	page:Column(1)
	page:Header("Quick Buy")
	page:Check("Enabled", Getter(quick, "enabled"), Setter(quick, "enabled"))
	page:Note("Shift + right click a vendor item for a box to buy any number of it: type a number, or press Stack or Max. The box shows the total and buys without the game's \"are you sure\" popup.", 62)
	page:Check("Skip that popup on ordinary purchases too", Getter(quick, "skipConfirm"), Setter(quick, "skipConfirm"))
	page:Check("Warband bank: confirm \"can no longer be refunded\" for me", Getter(quick, "bankRefund"), Setter(quick, "bankRefund"))
	page:Note("Putting a just-bought item in the warband bank ends its refund. With this on, the question is answered yes for you.", 36)
	page:Check("Say in chat what was bought", Getter(quick, "announce"), Setter(quick, "announce"))
	page:Header("Auto-Confirm Decor Purchases")
	page:Check("Enabled", Getter(decor, "enabled"), Setter(decor, "enabled"))
	page:Note("Buying housing decor from a vendor skips the \"are you sure\" popup. Other items still ask. Never used for the in-game shop.", 50)
	page:Slider("Only up to this many gold (0 = any price)", 0, 10000, 100, Getter(decor, "maxGold"), Setter(decor, "maxGold"))
	page:Check("Say in chat what was bought", Getter(decor, "announce"), Setter(decor, "announce"))
	page:Header("Error messages")
	page:Check("Hide error messages", Getter(auto, "hideErrors"), Setter(auto, "hideErrors"))
	page:Note("Hides the red text like Not enough mana, and its voice line. Yellow quest progress text stays.", 36)
	page:Column(2)
	page:Header("Quests")
	page:Check("Accept quests", Getter(auto, "questAccept"), Setter(auto, "questAccept"))
	page:Check("Turn in quests", Getter(auto, "questTurnIn"), Setter(auto, "questTurnIn"))
	page:Note("Hold Shift while talking to an NPC to do it yourself. You still pick from a choice of rewards, and quests that cost gold or currency or flag you for PvP are left to you.", 62)
	page:Header("Vendors")
	page:Check("Repair", Getter(auto, "repair"), Setter(auto, "repair"))
	page:Check("Use guild funds first", Getter(auto, "repairGuild"), Setter(auto, "repairGuild"))
	page:Check("Sell junk", Getter(auto, "sellJunk"), Setter(auto, "sellJunk"))
	page:Header("Loot, items and camera")
	page:Check("Faster auto-loot", Getter(auto, "fastLoot"), Setter(auto, "fastLoot"))
	page:Note("Grabs every item the instant the loot window opens (follows your Auto Loot setting and Shift modifier).", 36)
	page:Check("Auto-fill DELETE on item destroy popups", Getter(auto, "autoFillDelete"), Setter(auto, "autoFillDelete"))
	page:Note("Fills in the DELETE box for you, without clicking confirm.", 24)
	page:Check("Hide and disable \"Clean Up Bags\" button", Getter(auto, "hideBagSort"), Setter(auto, "hideBagSort"))
	page:Note("Hides the broom button in the backpack so you can't accidentally scramble your bags.", 36)
	page:Slider("Max camera distance (0 = game default)", 0, 2.6, 0.1, Getter(auto, "cameraZoom"), Setter(auto, "cameraZoom"))
	page:Header("Cutscenes, duels and invites")
	page:Check("Skip cinematics and movies", Getter(auto, "skipCinematics"), Setter(auto, "skipCinematics"))
	page:Note("Hold Shift when a cutscene starts to watch it.", 24)
	page:Check("Block duel requests", Getter(auto, "blockDuels"), Setter(auto, "blockDuels"))
	page:Check("Auto-accept group invites from friends and guild", Getter(auto, "autoAcceptInvites"), Setter(auto, "autoAcceptInvites"))
	page:Header("Battlegrounds")
	page:Check("Release when you die", Getter(auto, "releasePvP"), Setter(auto, "releasePvP"))
	page:Note("Battlegrounds and Blitz only. With a soulstone or similar, the choice stays yours.", 36)
	page:Check("Give everyone assist in Blitz (when leader)", Getter(auto, "blitzAssist"), Setter(auto, "blitzAssist"))
	page:Note("Automatically turns on Everyone Is Assistant when you're the instance leader in Battleground Blitz.", 36)
	page:Check("Say in chat what was done", Getter(auto, "announce"), Setter(auto, "announce"))
end

local function BuildRemindersPage(page)
	local function rem() return ns.db.misc.reminders end
	page:Column(1)
	page:Header("Out-of-combat reminders")
	page:Note("All reminders only show out of combat and start off until enabled.", 32)
	page:Button("Test reminders on / off", function()
		if ns.Reminders then ns.Reminders.SetTestMode(not ns.Reminders.testing) end
	end)
	page:Header("Missing pet")
	page:Check("Warn when your pet is missing (before PvP gates or inside instances)", Getter(rem, "missingPet"), Setter(rem, "missingPet"))
	page:Check("Flash & glow alert (extra visible)", Getter(rem, "missingPetGlow"), Setter(rem, "missingPetGlow"))
	page:Note("Checks Warlocks, Hunters (except Marksmanship) and Unholy Death Knights. When Grimoire of Sacrifice is talented, shows \"SAC A PET!\" until the Sacrifice buff is active instead of Missing Pet. Never warns about passive pets.", 62)
	page:EditText("Alert text", Getter(rem, "missingPetText"), Setter(rem, "missingPetText"))
	page:EditText("Grimoire of Sacrifice text", Getter(rem, "missingPetSacText"), Setter(rem, "missingPetSacText"))
	page:Slider("Icon size", 20, 100, 2, Getter(rem, "missingPetSize"), Setter(rem, "missingPetSize"))
	page:TextStyle("Missing pet text", function() return rem().missingPetTextStyle end, { maxSize = 100 })
	page:Position(nil, function() return "missingPet" end)
	page:Header("Spec & talent loadout reminder")
	page:Check("Remind spec & talent loadout before rated PvP, dungeons & raids", Getter(rem, "loadoutReminder"), Setter(rem, "loadoutReminder"))
	page:Check("Flash & glow alert (extra visible)", Getter(rem, "loadoutGlow"), Setter(rem, "loadoutGlow"))
	page:Check("In Rated PvP (before gates open)", function() return rem().loadoutPvP ~= false end, Setter(rem, "loadoutPvP"))
	page:Check("In Dungeons / Mythic+ (before key starts)", function() return rem().loadoutDungeon ~= false end, Setter(rem, "loadoutDungeon"))
	page:Check("In Raids (before first pull)", function() return rem().loadoutRaid ~= false end, Setter(rem, "loadoutRaid"))
	local specs = (ns.Reminders and ns.Reminders.CharacterSpecs and ns.Reminders.CharacterSpecs()) or {}
	if #specs > 0 then
		page:Note("Rated PvP — preferred loadout per spec (saved per character):", 22)
		for _, sp in ipairs(specs) do
			local sid = sp.specID
			page:Dropdown(sp.name .. " (Rated PvP)",
				function() return ns.Reminders.DropdownItemsForSpec("pvp", sid) end,
				function() return ns.Reminders.GetSpecRuleValue("pvp", sid) end,
				function(v) ns.Reminders.SetSpecRule("pvp", sid, v) end)
		end
		page:Note("Dungeons / Mythic+ — preferred loadout per spec (saved per character):", 22)
		for _, sp in ipairs(specs) do
			local sid = sp.specID
			page:Dropdown(sp.name .. " (Dungeon / M+)",
				function() return ns.Reminders.DropdownItemsForSpec("dungeon", sid) end,
				function() return ns.Reminders.GetSpecRuleValue("dungeon", sid) end,
				function(v) ns.Reminders.SetSpecRule("dungeon", sid, v) end)
		end
		page:Note("Raids — preferred loadout per spec (saved per character):", 22)
		for _, sp in ipairs(specs) do
			local sid = sp.specID
			page:Dropdown(sp.name .. " (Raid)",
				function() return ns.Reminders.DropdownItemsForSpec("raid", sid) end,
				function() return ns.Reminders.GetSpecRuleValue("raid", sid) end,
				function(v) ns.Reminders.SetSpecRule("raid", sid, v) end)
		end
	end
	page:Button("Use current loadout for Rated PvP", function()
		if ns.Reminders and ns.Reminders.SetExpectedLoadout then
			local saved = ns.Reminders.SetExpectedLoadout("pvp")
			if saved then ns:Print(string.format("Saved Rated PvP loadout for %s: %s.", saved.specName or "?", saved.loadoutName or "Custom")) end
			page:SyncAll()
		end
	end, 220)
	page:Button("Use current loadout for Dungeon / M+", function()
		if ns.Reminders and ns.Reminders.SetExpectedLoadout then
			local saved = ns.Reminders.SetExpectedLoadout("dungeon")
			if saved then ns:Print(string.format("Saved Dungeon / M+ loadout for %s: %s.", saved.specName or "?", saved.loadoutName or "Custom")) end
			page:SyncAll()
		end
	end, 220)
	page:Button("Use current loadout for Raid", function()
		if ns.Reminders and ns.Reminders.SetExpectedLoadout then
			local saved = ns.Reminders.SetExpectedLoadout("raid")
			if saved then ns:Print(string.format("Saved Raid loadout for %s: %s.", saved.specName or "?", saved.loadoutName or "Custom")) end
			page:SyncAll()
		end
	end, 220)
	page:Button("Reset all specs to default (always check)", function()
		if ns.Reminders and ns.Reminders.ClearExpectedLoadout then
			ns.Reminders.ClearExpectedLoadout("pvp")
			ns.Reminders.ClearExpectedLoadout("dungeon")
			ns.Reminders.ClearExpectedLoadout("raid")
			ns:Print("Reset spec loadout rules for this character.")
			page:SyncAll()
		end
	end, 240)
	page:Note("Choose a saved Blizzard talent loadout for each spec, mark a spec as wrong spec, or turn reminders off per spec. Click the alert in game to dismiss.", 56)
	page:Slider("Loadout icon size", 20, 100, 2, Getter(rem, "loadoutSize"), Setter(rem, "loadoutSize"))
	page:TextStyle("Loadout reminder text", function() return rem().loadoutTextStyle end, { maxSize = 100 })
	page:Position(nil, function() return "loadoutReminder" end)
	page:Header("Missing PvP trinket")
	page:Check("Remind if no PvP Medallion / CC-breaker trinket before gates open", Getter(rem, "pvpTrinket"), Setter(rem, "pvpTrinket"))
	page:Check("Flash & glow alert (extra visible)", Getter(rem, "pvpTrinketGlow"), Setter(rem, "pvpTrinketGlow"))
	page:Slider("PvP trinket icon size", 20, 100, 2, Getter(rem, "pvpTrinketSize"), Setter(rem, "pvpTrinketSize"))
	page:TextStyle("PvP trinket text", function() return rem().pvpTrinketTextStyle end, { maxSize = 100 })
	page:Position(nil, function() return "pvpTrinket" end)

	page:Column(2)
	page:Header("Missing group buffs")
	page:Check("Show missing group buffs strip (Mythic+ and Raid only)", Getter(rem, "missingBuffs"), Setter(rem, "missingBuffs"))
	page:Check("Flash & glow alert (extra visible)", Getter(rem, "missingBuffsGlow"), Setter(rem, "missingBuffsGlow"))
	page:Note("Shows icons for Fortitude, Intellect, Mark of the Wild, Battle Shout, Skyfury or Blessing of the Bronze when that class is in your group and someone is missing it. Never shown in arena or PvP.", 62)
	page:Slider("Icon size", 20, 100, 2, Getter(rem, "missingBuffsSize"), Setter(rem, "missingBuffsSize"))
	page:Position(nil, function() return "missingBuffs" end)
	page:Header("Raid Soulstone")
	page:Check("Soulstone reminder (Raid only, Warlocks)", Getter(rem, "soulstoneRaid"), Setter(rem, "soulstoneRaid"))
	page:Check("Flash & glow alert (extra visible)", Getter(rem, "soulstoneGlow"), Setter(rem, "soulstoneGlow"))
	page:EditText("Alert text", Getter(rem, "soulstoneText"), Setter(rem, "soulstoneText"))
	page:Slider("Icon size", 20, 100, 2, Getter(rem, "soulstoneSize"), Setter(rem, "soulstoneSize"))
	page:TextStyle("Soulstone text", function() return rem().soulstoneTextStyle end, { maxSize = 100 })
	page:Position(nil, function() return "soulstoneRaid" end)
	page:Header("Pre-pull consumables & Lust")
	page:Check("Show missing consumables strip (Mythic+ and Raid only)", Getter(rem, "consumables"), Setter(rem, "consumables"))
	page:Check("Flash & glow alert (extra visible)", Getter(rem, "consumablesGlow"), Setter(rem, "consumablesGlow"))
	page:Note("Out of combat only — zero combat CPU. Checks your personal buffs/enchants and Healthstone (when a Warlock is in your group).", 44)
	page:Check("Food (Well Fed)", Getter(rem, "checkFood"), Setter(rem, "checkFood"))
	page:Check("Flask / Phial", Getter(rem, "checkFlask"), Setter(rem, "checkFlask"))
	page:Check("Weapon oil / stone", Getter(rem, "checkWeaponOil"), Setter(rem, "checkWeaponOil"))
	page:Check("Healthstone (when a Warlock is in group)", Getter(rem, "checkHealthstone"), Setter(rem, "checkHealthstone"))
	page:Check("Warn when group has no Bloodlust class", Getter(rem, "checkLust"), Setter(rem, "checkLust"))
	page:Slider("Consumables icon size", 20, 100, 2, Getter(rem, "consumablesSize"), Setter(rem, "consumablesSize"))
	page:Position(nil, function() return "consumables" end)
end

local function BuildTalentsPage(page)
	local TS = ns.TalentSync
	local function tcfg() return ns.db.misc.talentSync end
	local selected
	local function PickDefault()
		local list = TS and TS.OtherCharacters() or {}
		if selected then
			for _, item in ipairs(list) do
				if item.charKey == selected then return selected end
			end
		end
		selected = list[1] and list[1].charKey or nil
		return selected
	end

	page:Column(1)
	page:Header("Talent Loadout Sync")
	page:Note("Saves every character's talent loadouts automatically so you can copy them to another character of the same class. The game only edits loadouts for your active spec, so switch specs and copy again for your other specs.", 72)
	local dd = page:Dropdown("Copy from character", function()
		local items = {}
		for _, item in ipairs(TS and TS.OtherCharacters() or {}) do
			items[#items + 1] = { item.charKey, item.charKey .. " (" .. item.total .. ")" }
		end
		if #items == 0 then items[1] = { "", "No other characters of this class saved" } end
		return items
	end, function() return PickDefault() or "" end, function(v)
		selected = (v and v ~= "") and v or nil
		page:SyncAll()
	end)
	page:Check("Overwrite loadouts with the same name", Getter(tcfg, "overwrite"), Setter(tcfg, "overwrite"))
	page:Button("Copy active spec loadouts", function()
		if not TS then return end
		local who = PickDefault()
		if not who then ns:Print("Log into another character of this class first so its loadouts are saved.") return end
		local ok, err = TS.CopyFrom(who, tcfg().overwrite, function()
			page:SyncAll()
		end)
		if not ok and err then ns:Print(err) end
	end)
	page:Button("Save this character's loadouts now", function()
		if not TS then return end
		local ok, n = TS.Snapshot()
		if ok then
			ns:Print("Saved " .. n .. " talent loadout" .. (n == 1 and "" or "s") .. " for " .. ns.CharKey() .. ".")
		else
			ns:Print("Talent loadouts aren't available on this game client.")
		end
		page:SyncAll()
	end)
	page:Button("Forget selected character", function()
		if not TS then return end
		local who = PickDefault()
		if who and TS.RemoveCharacter(who) then
			ns:Print("Forgot saved talent loadouts for " .. who .. ".")
			selected = nil
			page:SyncAll()
		end
	end)

	page:Column(2)
	page:Header("This character")
	local myNote = page:Note("", 140)
	myNote.Sync = function()
		if TS and TS.Available() then TS.Snapshot() end
		myNote:SetText(TS and TS.Summary(ns.CharKey()) or "Not available.")
	end
	page:Add(myNote)

	page:Header("Selected character")
	local otherNote = page:Note("", 140)
	otherNote.Sync = function()
		local who = PickDefault()
		otherNote:SetText(who and (who .. "\n" .. TS.Summary(who)) or "Log into another character of the same class to save its loadouts here.")
	end
	page:Add(otherNote)
	if dd and dd.Sync then dd.Sync() end
end

local function BuildErrorsPage(page)
	local E = ns.Errors
	local fallback = {}
	local function cfg() return ns.db.errors or ns.defaults.errors or fallback end
	page:Column(1)
	page:Header("Error Catcher")
	local other = ns.Modules.Conflict("errors")
	if other then
		page:Note("Off because " .. other .. " is loaded: two error catchers would fight over the same errors. Disable it (and BugSack) to use this one.", 48)
	else
		page:Note("Lua errors from any addon are kept quietly instead of popping up in the middle of the screen. Open the window to read them, or to copy one when asking for a fix.", 62)
	end
	page:Button("Open the errors window", function() if E then E.Toggle() else ns.NeedsRestart() end end)
	page:Note("Also /st errors or /st e. Each error has its message, where it happened and the values at that moment.", 36)
	page:Choice("Chat line for a new error", { { "none", "Never" }, { "stinkie", "Stinkie UI's" }, { "all", "Any addon's" } },
		Getter(cfg, "chat"), Setter(cfg, "chat"))
	page:Check("Open the window when an error is caught", Getter(cfg, "popup"), Setter(cfg, "popup"))
	page:Check("Also show the game's own error window", Getter(cfg, "blizzard"), Setter(cfg, "blizzard"))
	page:Note("The game's window only shows if its \"Display Lua errors\" setting is on.", 22)
	page:Column(2)
	page:Header("The window")
	page:Slider("Text size", 9, 20, 1, Getter(cfg, "fontSize"), Setter(cfg, "fontSize"))
	page:Slider("Errors kept", 10, 200, 10, Getter(cfg, "keep"), Setter(cfg, "keep"))
	page:Note("Kept for the whole account, across sessions. The oldest drop off first.", 22)
	page:Button("Wipe saved errors", function() if E then E.AskWipe() else ns.NeedsRestart() end end)
	page:Header("Sound")
	page:Check("Play a sound for a new error", Getter(cfg, "sound"), Setter(cfg, "sound"))
	page:Dropdown("Sound", function()
		local items = {}
		for _, s in ipairs(E and E.SOUNDS or {}) do items[#items + 1] = { s[1], s[2] } end
		return items
	end, Getter(cfg, "soundName"), Setter(cfg, "soundName"))
	page:Slider("Volume (% of the game's volume)", 10, 100, 5, Getter(cfg, "volume"), Setter(cfg, "volume"))
	page:Button("Play it", function() if E then E.PlaySound() else ns.NeedsRestart() end end)
	page:Note("Below 100, the whole game goes that much quieter for the two seconds the sound plays.", 36)
	page:Header("Asking for help")
	page:Button("Support report", function() if ns.Report then ns.Report.Show() else ns.NeedsRestart() end end)
	page:Note("One block to paste (/stinkie report): version, game client, modules, and Stinkie UI's recent errors with where they happened. No character names.", 62)
end

local function BuildCombatPage(page)
	local function cfg() return ns.db.combat end
	page:Column(1)
	page:Header("Combat indicator")
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Check("Show icon in combat", Getter(cfg, "icon"), Setter(cfg, "icon"))
	page:Slider("Icon size", 10, 64, 1, Getter(cfg, "size"), Setter(cfg, "size"))
	page:Check("Attach to player frame", Getter(cfg, "attached"), Setter(cfg, "attached"))
	page:Dropdown("Spot on the player frame", {
		{ "TOPLEFT", "Top left" }, { "TOP", "Top" }, { "TOPRIGHT", "Top right" }, { "LEFT", "Left" },
		{ "CENTER", "Center" }, { "RIGHT", "Right" }, { "BOTTOMLEFT", "Bottom left" }, { "BOTTOMRIGHT", "Bottom right" },
	}, Getter(cfg, "attachPoint"), Setter(cfg, "attachPoint"))
	page:Slider("Offset X (attached)", -60, 60, 1, Getter(cfg, "attachX"), Setter(cfg, "attachX"))
	page:Slider("Offset Y (attached)", -60, 60, 1, Getter(cfg, "attachY"), Setter(cfg, "attachY"))
	page:Position("Position (not attached)", function() return "combatIcon" end)
	page:Column(2)
	page:Header("Entering / Leaving Combat text")
	page:Check("Show message", Getter(cfg, "text"), Setter(cfg, "text"))
	page:Slider("Seconds on screen", 0.5, 4, 0.1, Getter(cfg, "textDuration"), Setter(cfg, "textDuration"))
	page:Color("Entering color", Getter(cfg, "enterColor"), Setter(cfg, "enterColor"))
	page:Color("Leaving color", Getter(cfg, "leaveColor"), Setter(cfg, "leaveColor"))
	page:Position("Message position", function() return "combatText" end)
	page:TextStyle("Message text", function() return cfg().textStyle end)
end

local function BuildCursorPage(page)
	local function cfg() return ns.db.cursor end
	page:Column(1)
	page:Header("Cursor")
	page:Dropdown("Cursor size", ns.Cursor.SIZES, function() return cfg().size or -1 end, Setter(cfg, "size"))
	page:Header("Ring around the cursor")
	page:Check("Show ring", Getter(cfg, "ring"), Setter(cfg, "ring"))
	page:Check("Only in combat", Getter(cfg, "ringCombatOnly"), Setter(cfg, "ringCombatOnly"))
	page:Slider("Size", 16, 160, 1, Getter(cfg, "ringSize"), Setter(cfg, "ringSize"))
	page:Choice("Thickness", { { "thin", "Thin" }, { "thick", "Thick" } }, Getter(cfg, "ringThickness"), Setter(cfg, "ringThickness"))
	page:Color("Color", Getter(cfg, "ringColor"), Setter(cfg, "ringColor"))
	page:Slider("Opacity", 0.1, 1, 0.05, Getter(cfg, "ringAlpha"), Setter(cfg, "ringAlpha"))
	page:Note("The ring hides while you hold right-click to turn the camera.", 36)
end

local function BuildClassPowerPage(page)
	local function cfg() return ns.db.classPower end
	page:Column(1)
	page:Header("Class resource")
	page:Note("Soul shards, combo points, holy power, chi, arcane charges, essence, Bear Rage, Shaman Maelstrom, or Death Knight Runes & Runic Power, depending on class and form.", 48)
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"))
	page:Check("Attach above player frame", Getter(cfg, "attached"), Setter(cfg, "attached"))
	page:Choice("Druid Cat Form shows", { { "combo", "Combo points" }, { "energy", "Energy" } },
		function() return cfg().catResource or "combo" end, Setter(cfg, "catResource"))
	page:Check("Death Knight: show Runic Power bar", function() return cfg().dkShowRunicPower ~= false end, Setter(cfg, "dkShowRunicPower"))
	page:Slider("Runic Power height", 2, 40, 1, function() return cfg().dkRunicPowerHeight or cfg().height or 12 end, Setter(cfg, "dkRunicPowerHeight"))
	page:Slider("Width (floating)", 40, 500, 1, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Height", 2, 40, 1, Getter(cfg, "height"), Setter(cfg, "height"))
	page:Check("Lines between segments", Getter(cfg, "separators"), Setter(cfg, "separators"))
	page:Choice("Line thickness", { { 1, "Thin" }, { 2, "Thick" }, { 3, "Extra thick" } }, Getter(cfg, "separatorSize"), Setter(cfg, "separatorSize"))
	page:Check("Number in the middle", Getter(cfg, "showText"), Setter(cfg, "showText"))
	page:Check("Use my color", Getter(cfg, "useCustomColor"), Setter(cfg, "useCustomColor"))
	page:Color("My color", Getter(cfg, "color"), Setter(cfg, "color"))
	page:Position("Position (floating)", function() return "classPower" end)
	page:Column(2)
	page:TextStyle("Number text", function() return cfg().textStyle end)
end

local function BuildArenaPage(page)
	local function cfg() return ns.db.arena end
	local function ccfg() return ns.db.arena.castbar end
	page:Column(1)
	page:Header("Arena frames")
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Note("Turn off sArena (or Gladius) first; only one arena addon can own Blizzard's trinket and DR icons.", 36)
	page:Button("Test mode on / off", function() ns.Arena:SetTestMode(not ns.Arena.testMode) end)
	page:Slider("Width", 60, 400, 1, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Height", 12, 80, 1, Getter(cfg, "height"), Setter(cfg, "height"))
	page:Slider("Spacing", 0, 80, 1, Getter(cfg, "spacing"), Setter(cfg, "spacing"))
	page:Choice("Grow", { { "DOWN", "Down" }, { "UP", "Up" } }, Getter(cfg, "growth"), Setter(cfg, "growth"))
	page:Choice("Power bar", { { "all", "All" }, { "healer", "Healers" }, { "none", "None" } }, Getter(cfg, "power"), Setter(cfg, "power"))
	page:Note("Rated arena hides enemy roles, so 'Healers' falls back to mana users there (healers plus some casters).", 36)
	page:Slider("Power height", 1, 20, 1, Getter(cfg, "powerHeight"), Setter(cfg, "powerHeight"))
	page:Check("Castbar", Getter(ccfg, "enabled"), Setter(ccfg, "enabled"), true)
	page:Dropdown("Castbar position", {
		{ "BELOW", "Below" },
		{ "OVERLAY", "On frame" },
		{ "LEFT", "Left of frame" },
		{ "RIGHT", "Right of frame" },
		{ "DETACHED", "Detached (move separately)" },
	}, function() return ccfg().position or "BELOW" end, Setter(ccfg, "position"))
	page:Slider("Castbar width (Left / Right / Detached)", 60, 320, 2,
		function() return ccfg().width or 140 end, Setter(ccfg, "width"))
	page:Slider("Castbar height", 4, 30, 1, Getter(ccfg, "height"), Setter(ccfg, "height"))
	page:Slider("Castbar X offset (Left / Right)", -150, 150, 1,
		function() return ccfg().offsetX or 0 end, Setter(ccfg, "offsetX"))
	page:Slider("Castbar Y offset (Left / Right)", -60, 60, 1,
		function() return ccfg().offsetY or 0 end, Setter(ccfg, "offsetY"))
	page:Slider("Detached castbar spacing", 0, 60, 1,
		function() return ccfg().spacing or 6 end, Setter(ccfg, "spacing"))
	page:Check("Reserve space below for castbar",
		function() return ccfg().reserveSpace ~= false end, Setter(ccfg, "reserveSpace"))
	page:Note("Left / Right attaches next to the Spec / Trinket icons. Detached adds an 'Arena Castbars' mover you can drag in Preview mode or position below.", 48)
	page:Position("Detached castbars position", function() return "arenaCastbars" end)
	page:Header("Icons")
	page:Check("Spec icon", Getter(cfg, "specIcon"), Setter(cfg, "specIcon"))
	page:Check("Replace enemy names with 1 / 2 / 3", Getter(cfg, "arenaNumbers"), Setter(cfg, "arenaNumbers"))
	page:Check("Healer icon", Getter(cfg, "healerIcon"), Setter(cfg, "healerIcon"))
	page:Slider("Healer cross size", 6, 100, 1, Getter(cfg, "healerSize"), Setter(cfg, "healerSize"))
	page:Dropdown("Healer cross corner", { { "TOPLEFT", "Top left" }, { "TOPRIGHT", "Top right" }, { "BOTTOMLEFT", "Bottom left" }, { "BOTTOMRIGHT", "Bottom right" } },
		Getter(cfg, "healerAnchor"), Setter(cfg, "healerAnchor"))
	page:Check("Big DEAD / FEIGN text", Getter(cfg, "deadText"), Setter(cfg, "deadText"))
	page:Slider("DEAD text size (share of frame height)", 0.3, 1, 0.05, Getter(cfg, "deadSize"), Setter(cfg, "deadSize"))
	page:Slider("My target: border thickness", 1, 8, 1, Getter(cfg, "targetBorder"), Setter(cfg, "targetBorder"))
	page:Color("My target: border color", Getter(cfg, "targetColor"), Setter(cfg, "targetColor"))
	page:Check("Teammates targeting (one square each)", Getter(cfg, "targetDots"), Setter(cfg, "targetDots"))
	page:Slider("Square size", 3, 20, 1, Getter(cfg, "dotSize"), Setter(cfg, "dotSize"))
	page:Color("Square color", Getter(cfg, "dotColor"), Setter(cfg, "dotColor"))
	page:Check("Use the teammate's class color instead", Getter(cfg, "dotClassColor"), Setter(cfg, "dotClassColor"))
	page:Check("Trinket", Getter(cfg, "trinket"), Setter(cfg, "trinket"), true)
	page:Slider("Trinket size", 14, 64, 1, Getter(cfg, "trinketSize"), Setter(cfg, "trinketSize"))
	page:Choice("Right click", { { "focus", "Focus" }, { "target", "Target" }, { "menu", "Menu" }, { "none", "None" } },
		Getter(cfg, "rightClick"), Setter(cfg, "rightClick"))
	page:Position(nil, function() return "arena" end)

	page:Column(2)
	page:Header("Diminishing returns")
	page:Check("Show DRs", Getter(cfg, "dr"), Setter(cfg, "dr"), true)
	page:Slider("DR icon size", 12, 56, 1, Getter(cfg, "drSize"), Setter(cfg, "drSize"))
	page:Choice("DR side", { { "LEFT", "Left" }, { "RIGHT", "Right" } }, Getter(cfg, "drSide"), Setter(cfg, "drSide"))
	page:Check("Only DRs I can apply (Blizzard filter)", Getter(cfg, "drOnlyMine"), Setter(cfg, "drOnlyMine"))
	page:Header("DR categories")
	local function cats() return ns.db.arena.drCategories end
	for _, key in ipairs(ns.Arena.DR_ORDER) do
		page:Check(ns.Arena.DR_LABELS[key], Getter(cats, key), Setter(cats, key))
	end
	page:Note("Category picking needs Blizzard to tell us which category each icon is. If it hides that in rated games, every category shows; 'Only DRs I can apply' always works.", 62)
	page:Header("Out-of-combat icon (Sap)")
	page:Check("Show Sap icon when out of combat", Getter(cfg, "oocIcon"), Setter(cfg, "oocIcon"))
	page:Slider("Sap icon size", 8, 60, 1, Getter(cfg, "oocIconSize"), Setter(cfg, "oocIconSize"))
	page:Dropdown("Sap icon goes", {
		{ "TOPLEFT", "Top left" }, { "TOPRIGHT", "Top right" },
		{ "BOTTOMLEFT", "Bottom left" }, { "BOTTOMRIGHT", "Bottom right" },
		{ "TOP", "Top edge" }, { "BOTTOM", "Bottom edge" },
		{ "LEFT", "Left edge" }, { "RIGHT", "Right edge" }, { "CENTER", "Middle" },
	}, Getter(cfg, "oocIconAnchor"), Setter(cfg, "oocIconAnchor"))
	page:Slider("Sap icon X", -200, 200, 1, Getter(cfg, "oocIconX"), Setter(cfg, "oocIconX"))
	page:Slider("Sap icon Y", -200, 200, 1, Getter(cfg, "oocIconY"), Setter(cfg, "oocIconY"))
	page:Header("Text")
	page:Choice("Name shows", nameChoices, Getter(cfg, "nameFormat"), Setter(cfg, "nameFormat"))
	page:Check("Show level", Getter(cfg, "showLevel"), Setter(cfg, "showLevel"))
	page:Choice("Health text", healthTextChoices, Getter(cfg, "healthText"), Setter(cfg, "healthText"))
	page:Choice("Health number format", healthPrecisionChoices, PrecisionGetter(cfg, "healthPrecision"), Setter(cfg, "healthPrecision"))
	page:TextStyle("Name text", function() return cfg().nameStyle end, { classColor = true })
	page:TextStyle("Health text", function() return cfg().healthStyle end)
	page:TextStyle("Castbar text", function() return ccfg().textStyle end)
end

local function BuildBGPage(page)
	page.side = "bgEnemies"
	local function cfg() return ns.db[page.side] end
	page:Column(1)
	page:Header("Battleground frames")
	page:Choice("Editing", { { "bgEnemies", "Enemies" }, { "bgAllies", "Allies" } },
		function() return page.side end,
		function(v) page.side = v; page:SyncAll() end)
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Button("Test mode on / off", function() ns.BGEnemies:SetTestMode(not ns.BGEnemies.testMode) end)
	page:Check("Hide Blizzard raid frames in Blitz and battlegrounds", function() return ns.db.bgWidgets.hideRaidFrames end, function(v) ns.db.bgWidgets.hideRaidFrames = v end)
	page:Note("Both sides. Not in 40-player battlegrounds.", 22)
	page:Check("Show Horde / Alliance title", Getter(cfg, "header"), Setter(cfg, "header"))
	page:Slider("Width", 60, 300, 1, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Row height", 10, 50, 1, Getter(cfg, "height"), Setter(cfg, "height"))
	page:Slider("Spacing", 0, 20, 1, Getter(cfg, "spacing"), Setter(cfg, "spacing"))
	page:Slider("Columns", 1, 3, 1, Getter(cfg, "columns"), Setter(cfg, "columns"))
	page:Slider("Max rows", 1, 15, 1, Getter(cfg, "maxRows"), Setter(cfg, "maxRows"))
	page:Check("Icon beside each row", Getter(cfg, "specIcon"), Setter(cfg, "specIcon"))
	page:Check("Health percent", Getter(cfg, "showHealthText"), Setter(cfg, "showHealthText"))
	page:Check("Hide realm names", Getter(cfg, "shortNames"), Setter(cfg, "shortNames"))
	page:Slider("Out of range opacity", 0.1, 1, 0.05, Getter(cfg, "oorAlpha"), Setter(cfg, "oorAlpha"))
	page:Choice("Icon type", { { "role", "Role" }, { "spec", "Spec / class" } }, Getter(cfg, "iconMode"), Setter(cfg, "iconMode"))
	page:Note("Role: green cross for healers (both teams), shield for tanks, sword for damage. Falls back to the spec or class icon when the role isn't known.", 48)
	page:Check("Spec name as text when there's no spec icon", Getter(cfg, "specText"), Setter(cfg, "specText"))
	page:Choice("Power bar", { { "none", "Off" }, { "healers", "Healers" }, { "all", "Everyone" } }, Getter(cfg, "power"), Setter(cfg, "power"))
	page:Slider("Power bar height", 1, 10, 1, Getter(cfg, "powerHeight"), Setter(cfg, "powerHeight"))
	page:Check("Role hidden: count mana users as healers", Getter(cfg, "powerManaFallback"), Setter(cfg, "powerManaFallback"))
	page:Note("Enemy power updates while they're visible. Where a role is hidden, the mana option treats every mana user as a healer.", 48)
	page:Check("Flag / orb carrier icon", Getter(cfg, "carrier"), Setter(cfg, "carrier"))
	page:Choice("Carrier icon side", { { "LEFT", "Left" }, { "RIGHT", "Right" } }, Getter(cfg, "carrierSide"), Setter(cfg, "carrierSide"))
	page:Check("Flag / orb debuff with stack count", Getter(cfg, "stacks"), Setter(cfg, "stacks"))
	page:Slider("Debuff icon size", 10, 40, 1, Getter(cfg, "stackSize"), Setter(cfg, "stackSize"), true)
	page:Choice("Right click", { { "focus", "Focus" }, { "target", "Target" }, { "none", "None" } },
		Getter(cfg, "rightClick"), Setter(cfg, "rightClick"))
	page:Check("Target highlight", Getter(cfg, "targetHighlight"), Setter(cfg, "targetHighlight"))
	TargetBorderOptions(page, cfg)
	page:Position(nil, function() return page.side end)
	page:Column(2)
	page:Header("How it works")
	page:Note("Rows sort healers, tanks, then damage. Click to target; right click focuses (then returns to your target). Off in 40-player battlegrounds.", 48)
	page:Note("Mouseover macros and mouseover casts work on teammates' rows. They can't on enemy rows: the game gives addons no unit for an enemy there.", 48)
	page:Note("Enemies show live health while visible (nameplate, target, focus, mouseover, carriers) and keep their last known health, faded, when out of sight.", 48)
	page:Note("Once a match is live, specs may only be available as text and roles can't be used for sorting.", 36)
	page:Header("Out-of-combat icon (Sap)")
	page:Check("Show Sap icon when out of combat", Getter(cfg, "oocIcon"), Setter(cfg, "oocIcon"))
	page:Slider("Sap icon size", 8, 48, 1, Getter(cfg, "oocIconSize"), Setter(cfg, "oocIconSize"))
	page:Choice("Sap icon goes", { { "LEFT", "Left" }, { "CENTER", "Middle" }, { "RIGHT", "Right" } },
		Getter(cfg, "oocIconAnchor"), Setter(cfg, "oocIconAnchor"))
	page:Slider("Sap icon X", -200, 200, 1, Getter(cfg, "oocIconX"), Setter(cfg, "oocIconX"))
	page:Slider("Sap icon Y", -200, 200, 1, Getter(cfg, "oocIconY"), Setter(cfg, "oocIconY"))
	page:Note("Per side (Enemies or Allies). On enemies it shows while they're visible (nameplate, target, focus, mouseover, carrier) and hides when out of sight.", 48)
	local function allies() return ns.db.bgAllies end
	page:Header("Buffs on allies")
	page:Check("Color health bar when dispellable", Getter(allies, "dispelColor"), Setter(allies, "dispelColor"))
	page:Check("Dispel border when dispellable", Getter(allies, "dispelBorder"), Setter(allies, "dispelBorder"))
	DispelStyleOptions(page, allies)
	page:Check("Show buffs", Getter(allies, "buffs"), Setter(allies, "buffs"))
	page:Check("Only buffs I cast", Getter(allies, "buffsMine"), Setter(allies, "buffsMine"))
	page:Slider("Buffs shown", 1, ns.BGEnemies.MAX_BUFFS, 1, Getter(allies, "buffMax"), Setter(allies, "buffMax"))
	page:Slider("Buff icon size", 10, 40, 1, Getter(allies, "buffSize"), Setter(allies, "buffSize"), true)
	page:Choice("Buffs side", { { "LEFT", "Left" }, { "RIGHT", "Right" } }, Getter(allies, "buffSide"), Setter(allies, "buffSide"))
	page:Note("Always the Allies block, whichever side you're editing. Test mode shows your own buffs on each row.", 36)
	page:Header("Atonement on allies (Priests)")
	page:Check("Show my Atonement on each ally", Getter(allies, "atonement"), Setter(allies, "atonement"))
	page:Slider("Atonement icon size (0 = fits the row)", 0, 60, 1, Getter(allies, "atonementSize"), Setter(allies, "atonementSize"))
	page:Choice("Atonement goes", { { "LEFT", "Left" }, { "CENTER", "Middle" }, { "RIGHT", "Right" } }, Getter(allies, "atonementAnchor"), Setter(allies, "atonementAnchor"))
	page:Slider("Atonement X", -500, 500, 1, Getter(allies, "atonementX"), Setter(allies, "atonementX"))
	page:Slider("Atonement Y", -500, 500, 1, Getter(allies, "atonementY"), Setter(allies, "atonementY"))
	page:Note("One icon on the row, with its timer, while your Atonement is on that teammate. Only shows when you're a Priest.", 36)
	page:TextStyle("Horde / Alliance title", function() return cfg().headerStyle end)
	page:TextStyle("Name text", function() return cfg().nameStyle end)
	page:TextStyle("Health text", function() return cfg().healthStyle end)
	page:TextStyle("Spec text", function() return cfg().specStyle end)
end

local function BuildBGScorePage(page)
	local function cfg() return ns.db.bgWidgets end
	local function fc() return ns.db.flagCap end
	page:Column(1)
	page:Header("Battleground score")
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"))
	page:Note("Only inside battlegrounds. Elsewhere these stay where Blizzard puts them.", 36)
	page:Button("Test mode on / off", function()
		local on = not ns.BGWidgets.testMode
		ns.BGWidgets:SetTestMode(on)
		if ns.Modules.Loaded("flagCap") then ns.FlagCap:SetTestMode(on) end
	end)
	page:Check("Move the score display (top of screen)", Getter(cfg, "moveScore"), Setter(cfg, "moveScore"))
	page:Slider("Score size", 0.5, 2, 0.05, Getter(cfg, "scoreScale"), Setter(cfg, "scoreScale"))
	page:Position("Score position", function() return "bgScore" end)
	page:Header("Score bar look")
	page:Dropdown("Bar texture", function()
		local items = { { "blizzard", "Blizzard" }, { "flat", "Flat" } }
		local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
		if LSM then for _, n in ipairs(LSM:List("statusbar")) do table.insert(items, { n, n }) end end
		return items
	end, Getter(cfg, "texture"), Setter(cfg, "texture"), true)
	page:Color("Alliance side", Getter(cfg, "leftColor"), Setter(cfg, "leftColor"))
	page:Color("Horde side", Getter(cfg, "rightColor"), Setter(cfg, "rightColor"))
	page:Header("Capture / cart progress")
	page:Note("The progress widgets Blizzard normally puts under the minimap (cart, capture bars).", 36)
	page:Check("Move it", Getter(cfg, "moveCapture"), Setter(cfg, "moveCapture"))
	page:Slider("Size", 0.5, 2, 0.05, Getter(cfg, "captureScale"), Setter(cfg, "captureScale"))
	page:Position("Position", function() return "bgCapture" end)
	page:Header("Return to Graveyard button")
	page:Check("Move it", Getter(cfg, "moveGhost"), Setter(cfg, "moveGhost"))
	page:Slider("Size", 0.5, 2, 0.05, Getter(cfg, "ghostScale"), Setter(cfg, "ghostScale"))
	page:Position("Position", function() return "bgGhost" end)
	page:Header("Arena / Solo Shuffle info")
	page:Note("Blizzard's top-center info in arenas: round (3 of 6), match timer and the like.", 36)
	page:Check("Move it", Getter(cfg, "moveArena"), Setter(cfg, "moveArena"))
	page:Slider("Size", 0.5, 2.5, 0.05, Getter(cfg, "arenaScale"), Setter(cfg, "arenaScale"))
	page:Check("Stinkie UI font", Getter(cfg, "arenaText"), Setter(cfg, "arenaText"))
	page:Slider("Text size", 8, 32, 1, Getter(cfg, "arenaTextSize"), Setter(cfg, "arenaTextSize"))
	page:Position("Position", function() return "arenaInfo" end)
	page:Note("Unlock frames (/stinkie unlock) to drag the boxes. They're easiest to place inside a battleground, where the real widgets show.", 48)

	page:Column(2)
	page:Header("Flag Cap Indicator")
	if not ns.Modules.Loaded("flagCap") then page:Note("|cff999999The Flag Cap Indicator module is off. Turn it on in Modules (top right).|r", 36) end
	page:Note("Warsong Gulch and Twin Peaks: a bar for each flag someone is carrying (hidden when it's at home or dropped), with the carrier, yards from their cap spot, and ON CAP when they're standing on it.", 62)
	page:Check("Enabled", Getter(fc, "enabled"), Setter(fc, "enabled"))
	page:Button("Test mode on / off", function()
		if ns.Modules.Loaded("flagCap") then ns.FlagCap:SetTestMode(not ns.FlagCap.testMode) end
	end)
	page:Check("Sit under the score (locked there, same width as the score bar)", Getter(fc, "attach"), Setter(fc, "attach"))
	page:Slider("Gap under the score", -40, 20, 1, Getter(fc, "attachY"), Setter(fc, "attachY"))
	page:Position("Position (not under the score)", function() return "flagCap" end)
	page:Slider("Size", 0.5, 2.5, 0.05, Getter(fc, "scale"), Setter(fc, "scale"))
	page:Slider("Width (when not under the score)", 120, 500, 1, Getter(fc, "width"), Setter(fc, "width"))
	page:Slider("Height", 14, 48, 1, Getter(fc, "height"), Setter(fc, "height"))
	page:Choice("Two flags", { { "STACK", "One under the other" }, { "SIDE", "Side by side" } }, Getter(fc, "layout"), Setter(fc, "layout"))
	page:Check("Side by side: my score shows Horde on the left", Getter(fc, "swapSides"), Setter(fc, "swapSides"))
	page:Slider("Spacing", 0, 20, 1, Getter(fc, "spacing"), Setter(fc, "spacing"))
	page:Check("Carrier names", Getter(fc, "names"), Setter(fc, "names"))
	page:Check("Class-colored names", Getter(fc, "classColors"), Setter(fc, "classColors"))
	page:Check("Realm names", Getter(fc, "realms"), Setter(fc, "realms"))
	page:Check("Distance to cap (yards)", Getter(fc, "distance"), Setter(fc, "distance"))
	page:Check("Yards instead of NOT ON CAP", Getter(fc, "onlyYardsWhenNotOnCap"), Setter(fc, "onlyYardsWhenNotOnCap"))
	page:Check("Seconds until they reach the cap", Getter(fc, "eta"), Setter(fc, "eta"))
	page:Slider("On cap within (yards)", 3, 20, 1, Getter(fc, "radius"), Setter(fc, "radius"))
	page:Check("Flash ON CAP", Getter(fc, "flashOnCap"), Setter(fc, "flashOnCap"))
	page:Color("ON CAP color", Getter(fc, "onCapColor"), Setter(fc, "onCapColor"))
	page:Color("NOT ON CAP color", Getter(fc, "notOnCapColor"), Setter(fc, "notOnCapColor"))
	page:Slider("Background opacity", 0, 1, 0.05, Getter(fc, "bgAlpha"), Setter(fc, "bgAlpha"))
	page:Note("The game doesn't say where cap spots are, so they're learned: each flag shows up where it's picked up (its base). The first time you play a map, distance appears once both flags have been picked up; after that it's remembered. /stinkie flags shows what the game reports, /stinkie flags reset relearns a map.", 90)
	page:TextStyle("Name and distance text", function() return fc().textStyle end, {})
	page:TextStyle("Status text", function() return fc().statusStyle end, {})
end

local function BuildBlitzMapPage(page)
	local function cfg() return ns.db.blitzMap end
	page:Column(1)
	page:Header("Blitz Map")
	page:Note("The zone map in its own window during Blitz, with your team and any flags or orbs. Use the mouse wheel to zoom and drag to look around. Shift+drag moves the window.", 62)
	page:Check("Enabled", Getter(cfg, "enabled"), function(v) cfg().enabled = v; ns.BlitzMap:Refresh() end)
	page:Button("Test mode on / off", function() ns.BlitzMap:SetTestMode(not ns.BlitzMap.testMode) end)
	page:Header("Look")
	page:Slider("Width", 200, 700, 10, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Teammate dot size", 6, 24, 1, Getter(cfg, "dotSize"), Setter(cfg, "dotSize"))
	page:Slider("Flag and orb size", 12, 40, 1, Getter(cfg, "iconSize"), Setter(cfg, "iconSize"))
	page:Slider("Base icon size", 12, 40, 1, Getter(cfg, "nodeSize"), Setter(cfg, "nodeSize"))
	page:Check("Show names", Getter(cfg, "names"), Setter(cfg, "names"))
	page:Check("Show bases and objectives", Getter(cfg, "nodes"), Setter(cfg, "nodes"))
	page:TextStyle("Name text", function() return cfg().nameStyle end, { noColor = true })
	page:Position(nil, function() return "blitzMap" end)
end

local function BuildBGTimersPage(page)
	local function cfg() return ns.db.bgTimers end
	page:Column(1)
	page:Header("BG Timers")
	page:Note("Bars for assaulted bases, the predicted winner and your next resurrection. Shift-click any timer bar to call it in instance chat. Battlegrounds and Blitz only.", 44)
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"))
	page:Button("Test mode on / off", function() ns.BGTimers:SetTestMode(not ns.BGTimers.testMode) end)
	page:Header("Timers")
	page:Check("Base captures", Getter(cfg, "nodes"), Setter(cfg, "nodes"))
	page:Note("Starts when a base is assaulted; gone when it turns or is defended. Uses the seconds set for the map (right).", 36)
	page:Note("Blitz on Arathi Basin and Deepwind Gorge has its own timing: 30 seconds to turn, 45 seconds locked, 5 seconds until it opens.", 36)
	page:Check("Predicted winner and final score", Getter(cfg, "win"), Setter(cfg, "win"))
	page:Note("From each team's points per second over the last 30 seconds, on maps with a resource score bar.", 36)
	page:Check("Resurrection (while you're dead)", Getter(cfg, "respawn"), Setter(cfg, "respawn"))
	page:Header("Look")
	page:Slider("Width", 100, 400, 1, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Height", 10, 40, 1, Getter(cfg, "height"), Setter(cfg, "height"))
	page:Slider("Spacing", 0, 12, 1, Getter(cfg, "spacing"), Setter(cfg, "spacing"))
	page:Choice("Grow", { { "DOWN", "Down" }, { "UP", "Up" } }, Getter(cfg, "growth"), Setter(cfg, "growth"))
	page:Slider("Background opacity", 0, 1, 0.05, Getter(cfg, "bgAlpha"), Setter(cfg, "bgAlpha"))
	page:Color("Alliance", Getter(cfg, "allianceColor"), Setter(cfg, "allianceColor"))
	page:Color("Horde", Getter(cfg, "hordeColor"), Setter(cfg, "hordeColor"))
	page:Color("Unknown team / resurrection", Getter(cfg, "neutralColor"), Setter(cfg, "neutralColor"))
	page:Position(nil, function() return "bgTimers" end)
	page:Column(2)
	page:TextList("Base capture time per map (regular timing)", 150, function() return table.concat(cfg().durations, "\n") end, function(text)
		local list = {}
		for line in text:gmatch("[^\r\n]+") do
			line = strtrim(line)
			if line ~= "" then table.insert(list, line) end
		end
		cfg().durations = list
	end, "One map per line: Map name = seconds. Maps not listed get no base timers (maps without bases, like Warsong Gulch, need nothing). Blitz on Arathi Basin and Deepwind Gorge ignores this list.")
	page:Note("Map names as the game shows them on entry. /stinkie timers inside a battleground prints the map name and what each base icon reports, to add or correct a map.", 62)
	page:TextStyle("Bar text", function() return cfg().textStyle end, {})
end

local function BuildMatchHistoryPage(page)
	local function cfg() return ns.db.matchHistory end
	page:Column(1)
	page:Header("History (PvP, Mythic+, Raid & Delves)")
	page:Note("Saves your PvP matches, Mythic+ runs, raid pulls and Delves automatically, with full player scoreboards, top-spell recaps, stats, charts and Hall of Fame in /mh.", 54)
	page:Button("Open PvP History (/sh)", function() ns.MatchRecorder.Open("matches", "pvp") end, 220)
	page:Button("Open Mythic+ History (/sh m+)", function() ns.MatchRecorder.Open("matches", "mplus") end, 220)
	page:Button("Open Raid History (/sh raid)", function() ns.MatchRecorder.Open("matches", "raid") end, 220)
	page:Button("Open Delves History (/sh delves)", function() ns.MatchRecorder.Open("matches", "delves") end, 220)
	page:Check("Save history", Getter(cfg, "enabled"), Setter(cfg, "enabled"))
	page:Check("One chat line after each match, run or boss", Getter(cfg, "announce"), Setter(cfg, "announce"))
	page:Check("Save my talent loadout with each entry", Getter(cfg, "talents"), Setter(cfg, "talents"))
	page:Header("PvP (rated)")
	page:Check("Rated arena (2v2, 3v3)", Getter(cfg, "arena"), Setter(cfg, "arena"))
	page:Check("Solo Shuffle", Getter(cfg, "shuffle"), Setter(cfg, "shuffle"))
	page:Check("Blitz", Getter(cfg, "blitz"), Setter(cfg, "blitz"))
	page:Check("Rated battlegrounds", Getter(cfg, "rbg"), Setter(cfg, "rbg"))
	page:Header("PvP (unrated, off by default)")
	page:Check("Skirmishes", Getter(cfg, "skirmish"), Setter(cfg, "skirmish"))
	page:Check("Unrated battlegrounds", Getter(cfg, "battleground"), Setter(cfg, "battleground"))
	page:Check("Unrated Solo Shuffle and Blitz", Getter(cfg, "unrated"), Setter(cfg, "unrated"))
	page:Check("Brawls", Getter(cfg, "brawl"), Setter(cfg, "brawl"))
	page:Column(2)
	page:Header("Mythic+, Raids & Delves")
	page:Check("Mythic+ runs", Getter(cfg, "mplus"), Setter(cfg, "mplus"))
	page:Check("Abandoned keys (when abandon vote passes)", Getter(cfg, "mplusAbandoned"), Setter(cfg, "mplusAbandoned"))
	page:Check("Raid boss kills", Getter(cfg, "raid"), Setter(cfg, "raid"))
	page:Check("Raid wipes (track pull progress)", Getter(cfg, "raidWipes"), Setter(cfg, "raidWipes"))
	page:Check("Delves & ? / ?? final boss attempts", Getter(cfg, "delves"), Setter(cfg, "delves"))
	page:Note("Mythic+ saves key level, affixes, timed/depleted/abandoned, score, timer, party deaths and everyone's damage, healing, interrupts and dispels. Raids and Delves save kills, wipes and ? / ?? Nemesis boss attempt counts, plus your top damage and healing abilities.", 84)
	page:Header("Import & Export")
	page:Note("Bring in your Rated Tracker PvP history (Rated Tracker has to be enabled for that session; duplicates are skipped).", 44)
	page:Button("Import Rated Tracker history", function() ns.MatchRecorder.Import() end, 240)
	page:Button("Export all history (CSV)", function()
		local csv, err, n = ns.MatchRecorder.ExportCSV()
		if csv then ShowTextPopup("History CSV (" .. (n or 0) .. " records)", csv) else ns:Print(err) end
	end, 240)
	page:Note("CSV works in Excel or Google Sheets (you can also export just your filtered view from Stats in /sh). For a full lossless backup including every scoreboard row, copy this file from your WoW folder:\nWTF\\Account\\<YourAccount>\\SavedVariables\\StinkieUIMatchHistory.lua", 96)
	page:Header("Memory")
	page:Slider("Window loads the last ... months (0 = all)", 0, 60, 1, Getter(cfg, "loadMonths"), Setter(cfg, "loadMonths"))
	page:Note("Older entries stay saved; the window's Load all button brings them in for that session. The history window is load-on-demand (StinkieUI_History) and releases decoded data when closed.", 62)
	page:Header("Stats & Charts")
	page:Note("Separate PvP, Mythic+, Raid and Delves modes in /sh: rating / M+ score / boss DPS trend charts, 8-dungeon season matrix, affix filter, Nemesis ? / ?? boss tracker, Day & Time heatmaps and tailored 16-card Hall of Fame.", 82)
end

local function BuildQueueInfoPage(page)
	local function cfg() return ns.db.queueInfo end
	page:Column(1)
	page:Header("Queue Time & MMR")
	page:Note("While you're queued: each queue's bracket, how long you've waited, Blizzard's estimate, and your MMR there.", 36)
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"))
	page:Button("Test mode on / off", function() ns.QueueInfo:SetTestMode(not ns.QueueInfo.testMode) end)
	page:Check("Estimated wait", Getter(cfg, "estimate"), Setter(cfg, "estimate"))
	page:Check("MMR", Getter(cfg, "mmr"), Setter(cfg, "mmr"))
	page:Check("MMR change from your last game", Getter(cfg, "mmrChange"), Setter(cfg, "mmrChange"))
	page:Check("Rating (CR)", Getter(cfg, "rating"), Setter(cfg, "rating"))
	page:Check("Spec icon", Getter(cfg, "specIcon"), Setter(cfg, "specIcon"))
	page:Check("Column names on top", Getter(cfg, "header"), Setter(cfg, "header"))
	page:Check("Hide while in an arena or battleground", Getter(cfg, "hideInPvP"), Setter(cfg, "hideInPvP"))
	page:Note("The game only shows MMR at the end of a match, so this is your MMR after your last match in that bracket on this character, and how much that match changed it.", 50)
	page:Note("Solo Shuffle and Blitz go by the spec you queued as. 'MMR unknown' means no match is recorded there yet. N/A means the game gives no MMR for that queue.", 50)
	page:Header("Queue pop sound")
	page:Dropdown("Sound", function()
		local items = { { "default", "The game's own" } }
		for _, s in ipairs(ns.SOUNDS or {}) do items[#items + 1] = { s[1], s[2] } end
		return items
	end, Getter(cfg, "popSoundName"), Setter(cfg, "popSoundName"))
	page:Note("Another sound mutes the game's and plays in its place. The game uses the same sound when a dungeon or raid group is ready, so that goes quiet too.", 50)
	page:Check("Set the volume of the queue pop sound", Getter(cfg, "popSound"), Setter(cfg, "popSound"))
	page:Slider("Volume", 0, 1, 0.05, Getter(cfg, "popVolume"), Setter(cfg, "popVolume"))
	page:Button("Play it", function() ns.QueueInfo.TestPopSound() end)
	page:Note("The game has no volume for a single sound, so this moves your master volume to this level for 3 seconds when a queue pops, then puts it back. Anything else playing changes with it for those seconds.", 62)
	page:Header("Size")
	page:Slider("Size", 0.5, 2.5, 0.05, Getter(cfg, "scale"), Setter(cfg, "scale"))
	page:Slider("Width", 150, 600, 1, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Row height", 12, 48, 1, Getter(cfg, "height"), Setter(cfg, "height"))
	page:Slider("Spacing", 0, 12, 1, Getter(cfg, "spacing"), Setter(cfg, "spacing"))
	page:Position(nil, function() return "queueInfo" end)
	page:Column(2)
	page:Header("Background")
	page:Check("Background", Getter(cfg, "background"), Setter(cfg, "background"))
	page:Check("1px border", Getter(cfg, "border"), Setter(cfg, "border"))
	page:Color("Color", Getter(cfg, "bgColor"), Setter(cfg, "bgColor"))
	page:Slider("Opacity", 0, 1, 0.05, Getter(cfg, "bgAlpha"), Setter(cfg, "bgAlpha"))
	page:TextStyle("Bracket text", function() return cfg().labelStyle end, {})
	page:TextStyle("Time and MMR text", function() return cfg().textStyle end, {})
	page:Header("Queue eye")
	page:Choice("The game's queue eye", { { "always", "Shown" }, { "menu", "With menu" }, { "hidden", "Hidden" } },
		Getter(cfg, "eyeShow"), Setter(cfg, "eyeShow"))
	page:Note("The eye belongs to the game's menu icons. If those fade (Action Bars > Menu Icons), the eye fades with them unless it's set to Shown.", 50)
	page:Check("My own spot and size for it", Getter(cfg, "eyeMove"), Setter(cfg, "eyeMove"), true)
	page:Slider("Eye size", 0.5, 2.5, 0.05, Getter(cfg, "eyeScale"), Setter(cfg, "eyeScale"))
	page:Position(nil, function() return "queueEye" end)
	page:Note("Turning this off puts the eye back beside the menu after a /reload.", 22)

	local function rcfg() return ns.db.queueInfo.ratings end
	page:Header("Current ratings overlay")
	page:Note("Always-on PvP ratings box showing your current ratings across specs and brackets. Blitz and Solo Shuffle ratings for other specs are remembered when you swap specs.", 54)
	page:Check("Show current ratings overlay", Getter(rcfg, "enabled"), Setter(rcfg, "enabled"))
	page:Check("Only show while in queue", Getter(rcfg, "onlyWhileQueued"), Setter(rcfg, "onlyWhileQueued"))
	page:Check("Show all specs (for Blitz & Solo Shuffle)", Getter(rcfg, "showAllSpecs"), Setter(rcfg, "showAllSpecs"))
	page:Check("Show alts' best ratings (matching columns)", Getter(rcfg, "showAlts"), Setter(rcfg, "showAlts"))
	page:Slider("Max alts shown", 1, 10, 1, Getter(rcfg, "maxAlts"), Setter(rcfg, "maxAlts"))
	page:Check("Hide unrated (0) specs and alts", Getter(rcfg, "hideUnrated"), Setter(rcfg, "hideUnrated"))
	page:Check("Hide while in an arena or battleground", Getter(rcfg, "hideInPvP"), Setter(rcfg, "hideInPvP"))
	page:Check("Color ratings by PvP tier (Elite, Duelist, Rival...)", Getter(rcfg, "tierColors"), Setter(rcfg, "tierColors"))
	page:Check("Special ladder colors: Top 3 (diamond), #4-12 (gold), #13-50 (pink)", Getter(rcfg, "rankHighlights"), Setter(rcfg, "rankHighlights"))
	page:Check("Show ladder rank (#4) beside ratings", Getter(rcfg, "showRank"), Setter(rcfg, "showRank"))
	page:Check("Spec icon", Getter(rcfg, "specIcon"), Setter(rcfg, "specIcon"))
	page:Check("Column names on top", Getter(rcfg, "header"), Setter(rcfg, "header"))
	page:Header("Ratings brackets")
	page:Check("Battleground Blitz", Getter(rcfg, "blitz"), Setter(rcfg, "blitz"))
	page:Check("Solo Shuffle", Getter(rcfg, "shuffle"), Setter(rcfg, "shuffle"))
	page:Check("3v3 Arena", Getter(rcfg, "arena3v3"), Setter(rcfg, "arena3v3"))
	page:Check("2v2 Arena", Getter(rcfg, "arena2v2"), Setter(rcfg, "arena2v2"))
	page:Check("Rated Battlegrounds", Getter(rcfg, "rbg"), Setter(rcfg, "rbg"))
	page:Header("Ratings size & look")
	page:Slider("Size", 0.5, 2.5, 0.05, Getter(rcfg, "scale"), Setter(rcfg, "scale"))
	page:Slider("Width", 140, 600, 1, Getter(rcfg, "width"), Setter(rcfg, "width"))
	page:Slider("Row height", 14, 48, 1, Getter(rcfg, "height"), Setter(rcfg, "height"))
	page:Slider("Spacing", 0, 12, 1, Getter(rcfg, "spacing"), Setter(rcfg, "spacing"))
	page:Check("Background", Getter(rcfg, "background"), Setter(rcfg, "background"))
	page:Check("1px border", Getter(rcfg, "border"), Setter(rcfg, "border"))
	page:Color("Background color", Getter(rcfg, "bgColor"), Setter(rcfg, "bgColor"))
	page:Slider("Background opacity", 0, 1, 0.05, Getter(rcfg, "bgAlpha"), Setter(rcfg, "bgAlpha"))
	page:TextStyle("Ratings label text", function() return rcfg().labelStyle end, { maxSize = 36 })
	page:TextStyle("Ratings number text", function() return rcfg().textStyle end, { maxSize = 36 })
	page:Position("Ratings position", function() return "pvpRatings" end)
end

local function BuildCharacterPage(page)
	local function cfg() return ns.db.character end
	local function bgChanged() if ns.CharacterSheet then ns.CharacterSheet:Refresh() end end
	page:Column(1)
	page:Header("Character Sheet")
	page:Note("Adds to Blizzard's character window: item details beside each slot, a background behind your character, stat highlighting and exact item levels. Open your character (C) to see changes.", 62)
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"))
	page:Check("Same look when inspecting others", Getter(cfg, "inspect"), Setter(cfg, "inspect"))
	page:Header("Look and size")
	page:Check("Flat look (no art, 1 px borders)", Getter(cfg, "flat"), Setter(cfg, "flat"), true)
	page:Color("Window color", Getter(cfg, "frameColor"), Setter(cfg, "frameColor"))
	page:Slider("Window opacity", 0, 1, 0.05, Getter(cfg, "frameAlpha"), Setter(cfg, "frameAlpha"))
	page:Slider("Character window size", 0.7, 2, 0.05, Getter(cfg, "scale"), Setter(cfg, "scale"))
	page:Slider("Inspect window size", 0.7, 2, 0.05, Getter(cfg, "inspectScale"), Setter(cfg, "inspectScale"))
	page:Check("Drag corner to resize (bottom right)", Getter(cfg, "resizer"), Setter(cfg, "resizer"))
	page:Check("Roomier layout (bigger character area)", Getter(cfg, "roomy"), Setter(cfg, "roomy"))
	page:Slider("Extra width", 0, 200, 1, Getter(cfg, "extraWidth"), Setter(cfg, "extraWidth"))
	page:Slider("Extra height", 0, 160, 1, Getter(cfg, "extraHeight"), Setter(cfg, "extraHeight"))
	page:Slider("Space between weapons", 5, 120, 1, Getter(cfg, "weaponGap"), Setter(cfg, "weaponGap"))
	page:Note("Item borders take the item's quality color. Turning the flat look off needs a reload.", 36)
	page:Header("Background")
	page:Dropdown("Background", function() return ns.CharacterSheet.BackgroundChoices() end, Getter(cfg, "background"), function(v) cfg().background = v; bgChanged() end)
	page:Check("Only warband camps I own", Getter(cfg, "ownedOnly"), Setter(cfg, "ownedOnly"))
	page:EditText("Custom texture or atlas", Getter(cfg, "customTexture"), function(v) cfg().customTexture = v; bgChanged() end)
	page:Note("For Custom: an atlas name or a file path / ID, e.g. Interface\\Glues\\... Warband camps are cropped to fit, not stretched.", 48)
	page:Check("Arrow under the trinkets to hide / show stats, titles and sets", Getter(cfg, "collapseButton"), function(v) cfg().collapseButton = v; bgChanged() end)
	page:Check("Name and level centered over the character", Getter(cfg, "centerHeader"), function(v) cfg().centerHeader = v; bgChanged() end)
	page:Check("Background across the whole window (flat look)", Getter(cfg, "wideBackground"), function(v) cfg().wideBackground = v; bgChanged() end)
	page:Slider("Darken background (character area)", 0, 1, 0.05, Getter(cfg, "dim"), function(v) cfg().dim = v; bgChanged() end)
	page:Slider("Darken background (names and stats)", 0, 1, 0.05, Getter(cfg, "outerDim"), function(v) cfg().outerDim = v; bgChanged() end)
	page:Header("Item details")
	page:Check("Compact (less busy)", Getter(cfg, "compact"), Setter(cfg, "compact"))
	page:Note("Drops the set name from items (Gladiator's Amulet -> Amulet), short track (C1/6 = Champion 1/6), and puts the weapons' text under the weapons.", 50)
	page:Slider("Longest item name (characters, 0 = no limit)", 0, 40, 1, Getter(cfg, "nameChars"), Setter(cfg, "nameChars"))
	page:Check("Enchants as an icon (check / red cross) on the item level line", Getter(cfg, "enchantIcons"), Setter(cfg, "enchantIcons"))
	page:Check("No text on shirt and tabard", Getter(cfg, "hideShirt"), Setter(cfg, "hideShirt"))
	page:Choice("First line", { { "name", "Item name" }, { "track", "Upgrade track" }, { "none", "Nothing" } }, Getter(cfg, "line1"), Setter(cfg, "line1"))
	page:Note("Item level, PvP item level and the upgrade track (e.g. Mythic 6/6, in the track's color) share one line. With Upgrade track it's the first line, in place of the name; items without a track show their name.", 62)
	page:Check("Item level", Getter(cfg, "ilvl"), Setter(cfg, "ilvl"))
	page:Check("Upgrade track on the item level line (with names)", Getter(cfg, "track"), Setter(cfg, "track"))
	page:Check("PvP item level (only on gear that scales up in PvP)", Getter(cfg, "pvp"), Setter(cfg, "pvp"))
	page:Check("Durability line beside each item (green, yellow, red)", Getter(cfg, "durability"), Setter(cfg, "durability"))
	page:Slider("Durability line width", 1, 6, 1, Getter(cfg, "durabilityWidth"), Setter(cfg, "durabilityWidth"))
	page:Check("Durability percentage beside each line", Getter(cfg, "durabilityText"), Setter(cfg, "durabilityText"))
	page:Check("Gems beside each icon, on the outside (empty sockets too)", Getter(cfg, "gems"), Setter(cfg, "gems"))
	page:Slider("Gem icon size", 8, 28, 1, Getter(cfg, "gemSize"), Setter(cfg, "gemSize"))
	page:Check("Enchants", Getter(cfg, "enchants"), Setter(cfg, "enchants"))
	page:Check("Enchant names (when not shown as an icon)", Getter(cfg, "enchantNames"), Setter(cfg, "enchantNames"))
	page:Check("Enchant Missing in red", Getter(cfg, "missing"), Setter(cfg, "missing"))
	page:Note("Checked slots: helm, shoulders, chest, legs, boots, rings and weapons (an off-hand only if it's a weapon).", 36)
	page:Slider("Text width", 80, 300, 1, Getter(cfg, "textWidth"), Setter(cfg, "textWidth"))
	page:Column(2)
	page:Header("Stats and item level")
	page:Check("Hovering a stat highlights it and the items with it", Getter(cfg, "statHighlight"), Setter(cfg, "statHighlight"))
	page:Color("Highlight color", Getter(cfg, "highlightColor"), Setter(cfg, "highlightColor"))
	page:Note("Critical strike, haste, mastery, versatility, speed (also movement speed), leech and avoidance.", 36)
	page:Check("Hide stats you have none of (Blizzard's default)", Getter(cfg, "hideZeroStats"), Setter(cfg, "hideZeroStats"))
	page:Check("Movement speed in the stat list", Getter(cfg, "moveSpeed"), Setter(cfg, "moveSpeed"))
	page:Note("Extra rows (stats at 0, movement speed) are added under Blizzard's list and skipped in rated PvP, where the game hides the numbers.", 36)
	page:Check("Item level to two decimals, with overall and PvP", Getter(cfg, "ilvlDecimals"), Setter(cfg, "ilvlDecimals"))
	page:Note("Inspected players show their item level and PvP item level at the top of the window.", 36)
	page:TextStyle("Character name", function() return cfg().titleStyle end, { classColor = true })
	page:TextStyle("First line text", function() return cfg().nameStyle end, {})
	page:TextStyle("Item level / enchant text", function() return cfg().infoStyle end, {})
end

local function BuildQuestMarkerPage(page)
	page:Column(1)
	local function arrow() return ns.db.misc.questArrow end
	page:Header("Quest marker")
	page:Check("Enabled", Getter(arrow, "enabled"), Setter(arrow, "enabled"))
	page:Check("Also replace map pins and waypoints", Getter(arrow, "trackPins"), Setter(arrow, "trackPins"))
	page:Note("A small nameplate in the world on your tracked quest, map pin, /way waypoint or corpse, with the distance in yards, in place of Blizzard's diamond. Off screen it becomes an arrow at the edge of the screen.", 76)
	page:Slider("Height above the spot", 0, 300, 5, Getter(arrow, "height"), Setter(arrow, "height"))
	page:Slider("Hide this close to an objective (yards)", 0, 100, 5, Getter(arrow, "hideYards"), Setter(arrow, "hideYards"))
	page:Slider("Off-screen arrow: gap to screen edge", 20, 300, 5, Getter(arrow, "edgeMargin"), Setter(arrow, "edgeMargin"))
	page:Slider("Arrow size", 12, 64, 1, Getter(arrow, "size"), Setter(arrow, "size"))
	page:Color("Arrow color", Getter(arrow, "color"), Setter(arrow, "color"))
	page:Check("Show name", Getter(arrow, "showName"), Setter(arrow, "showName"))
	page:TextStyle("Quest marker text", function() return arrow().textStyle end)
	page:Column(2)
	page:Header("Waypoints & World Map")
	page:Check("Show coordinates on the World Map", Getter(arrow, "worldMapCoords"), Setter(arrow, "worldMapCoords"))
	page:Note("Shows your coordinates and the cursor's coordinates at the bottom of the World Map. Use /way 45.2 61.8 [label] to set a map pin (or /way clear to remove it). If TomTom is loaded, /st way still works.", 72)
end

local function BuildObjectivesPage(page)
	local function cfg() return ns.db.objectives end
	page:Column(1)
	page:Header("Objectives")
	page:Note("Blizzard's quest and objective tracker. Move it and set its height in Edit Mode.", 36)
	page:EditModeButton()
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Header("Text")
	page:Note("Uses the Stinkie UI font (General page).", 22)
	page:Slider("Objective text size", 8, 24, 1, Getter(cfg, "lineSize"), Setter(cfg, "lineSize"))
	page:Slider("Header text size", 8, 28, 1, Getter(cfg, "headerSize"), Setter(cfg, "headerSize"))
	page:Choice("Outline", { { "NONE", "None" }, { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" } }, Getter(cfg, "outline"), Setter(cfg, "outline"))
	page:Header("Size")
	page:Slider("Scale", 0.5, 2, 0.05, Getter(cfg, "scale"), Setter(cfg, "scale"))
	page:Header("Quests")
	page:Check("Group quests by zone", Getter(cfg, "zoneGroups"), Setter(cfg, "zoneGroups"), true)
	page:Note("Click the plus or minus on a zone to fold it. Click a quest to focus it (the quest marker and the map point at it); click again to take the focus off. Right-click for more. Clicking no longer opens the map: open it yourself with M.", 36)
	page:Slider("Focus box size", 8, 24, 1, Getter(cfg, "focusSize"), Setter(cfg, "focusSize"))
	page:Check("Left click a quest opens it on the map", Getter(cfg, "clickOpensLog"), Setter(cfg, "clickOpensLog"))
	page:Note("Out of combat. It opens the map at that quest, as a click in Blizzard's own tracker does, and focuses the quest. In combat a click sets the focus, as with this off.", 48)
	page:Check("Yellow box around a quest you can click to complete", Getter(cfg, "readyBox"), Setter(cfg, "readyBox"))
	page:Check("Red box around your prey hunt", Getter(cfg, "preyBox"), Setter(cfg, "preyBox"))
	page:Header("Look")
	page:Check("Flat headers, bars and quest item buttons", Getter(cfg, "flat"), Setter(cfg, "flat"), true)
	page:Note("Headers get a thin accent line instead of Blizzard's gradient; progress bars a flat fill with a 1px border.", 36)
	page:Column(2)
	page:Header("Background")
	page:Check("Background", Getter(cfg, "background"), Setter(cfg, "background"))
	page:Check("Hide Blizzard's background", Getter(cfg, "hideBlizzardBg"), Setter(cfg, "hideBlizzardBg"))
	page:Check("1px border", Getter(cfg, "border"), Setter(cfg, "border"))
	page:Color("Color", Getter(cfg, "bgColor"), Setter(cfg, "bgColor"))
	page:Slider("Opacity", 0, 1, 0.05, Getter(cfg, "bgAlpha"), Setter(cfg, "bgAlpha"))
	page:Slider("Padding", 0, 20, 1, Getter(cfg, "padding"), Setter(cfg, "padding"))
	page:Header("Hide in")
	page:Check("Arenas", Getter(cfg, "hideArena"), Setter(cfg, "hideArena"))
	page:Check("Battlegrounds and Blitz", Getter(cfg, "hideBG"), Setter(cfg, "hideBG"))
	page:Check("Raids", Getter(cfg, "hideRaid"), Setter(cfg, "hideRaid"))
	page:Check("Mythic+", Getter(cfg, "hideMPlus"), Setter(cfg, "hideMPlus"))
	page:Check("Other dungeons", Getter(cfg, "hideDungeon"), Setter(cfg, "hideDungeon"))
	page:Note("Hidden means invisible (it stays where it is). New text sizes show on the tracker's next update or a /reload.", 36)
	local function qt() return cfg().questText end
	page:Header("Quest progress text")
	page:Check("Move and size it", Getter(qt, "enabled"), Setter(qt, "enabled"))
	page:Note("The yellow messages at the top of the screen, like \"Boars slain: 3/10\", in their own box. Red error messages stay where Blizzard puts them.", 48)
	page:Check("Battleground announcements here too", Getter(qt, "bgAnnounce"), Setter(qt, "bgAnnounce"))
	page:Note("Messages like \"The mine cart has arrived\", in their team's color. Only inside battlegrounds.", 36)
	page:TextStyle("Quest progress text", function() return qt().textStyle end)
	page:Slider("Seconds on screen", 1, 10, 0.5, Getter(qt, "duration"), Setter(qt, "duration"))
	page:Button("Show a sample", function()
		local QT = ns.Objectives.QuestText
		if not (QT and QT.frame and qt().enabled) then ns:Print("Tick Move and size it first.") return end
		QT.Add("Boars slain: 3/10")
		local c = qt().textStyle.color
		QT.lines[1].fs:SetTextColor(c[1], c[2], c[3])
	end)
	page:Position(nil, function() return "questText" end)
end

local function BuildDamageTextPage(page)
	local function cfg() return ns.db.damageText end
	local function db() return ns.db end
	local DT = ns.DamageText
	page:Column(1)
	page:Header("Damage Numbers")
	page:Note("The damage and healing numbers that float over targets in the world.", 22)
	page:Check("Show your healing numbers", Getter(cfg, "healing"), Setter(cfg, "healing"))
	page:Note("The game's own switch, which its settings don't show. It covers healing you do.", 22)
	page:Check("Show healing you receive (scrolling text)", DT.ScrollingText, DT.SetScrollingText)
	page:Note("Blizzard's scrolling text over your character. It covers heals like Cannibalize, but also shows the other things Blizzard scrolls there, like damage you take.", 48)
	local function scroll() return ns.db.damageText.scroll end
	page:Check("Stinkie UI look for scrolling text", Getter(scroll, "enabled"), Setter(scroll, "enabled"))
	page:Dropdown("Direction", { { "1", "Up" }, { "2", "Down" }, { "3", "Arc" },
		{ "healsUp", "Heals up, damage down" }, { "healsDown", "Heals down, damage up" } }, DT.ScrollMode, DT.SetScrollMode, true)
	page:Note("With heals and damage split, they scroll side by side and everything else scrolls up.", 36)
	page:Slider("Text size", 10, 48, 1, Getter(scroll, "size"), Setter(scroll, "size"))
	page:Slider("Crit size", 10, 64, 1, Getter(scroll, "critSize"), Setter(scroll, "critSize"))
	page:Check("Crits pop (Blizzard's size)", Getter(scroll, "critPop"), Setter(scroll, "critPop"))
	page:Slider("Gap between lines (split directions)", 0, 40, 1, Getter(scroll, "spacing"), Setter(scroll, "spacing"))
	page:Choice("Outline", { { "NONE", "None" }, { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" } }, Getter(scroll, "outline"), Setter(scroll, "outline"))
	page:Check("Stinkie UI font", Getter(db, "combatTextFont"), Setter(db, "combatTextFont"), true)
	page:Note("The game reads this font while the world loads: log out fully and back in (a /reload isn't enough).", 36)
	page:Check("Change size and position", Getter(cfg, "enabled"), Setter(cfg, "enabled"))
	local function Opt(key, label, min, max, step, note)
		if DT.Available(key) then
			page:Slider(label, min, max, step, Getter(cfg, key), Setter(cfg, key))
		else
			page:Note(label .. ": not in this game version.", 22)
		end
	end
	Opt("screenY", "Height above the target (0 = default 0.015)", 0, 0.2, 0.005)
	if not DT.Available("screenY") then Opt("height", "Height above the target (0 = game default)", 0, 10, 0.25) end
	Opt("size", "Size (0 = game default)", 0, 3, 0.05)
	page:Header("Critical hits")
	Opt("critScreenY", "Crit height above the target (0 = default 0.0275)", 0, 0.2, 0.005)
	Opt("critSize", "Crit pop size (0 = game default)", 0, 5, 0.1)
	page:Note("Crits pop up bigger than normal hits, then shrink back. Pop size sets how big that pop gets; Size above still scales everything.", 36)
	Opt("spread", "Sideways scatter (0 = game default)", 0, 3, 0.05)
	Opt("gravity", "Fall speed (0 = game default)", 0, 5, 0.1)
	Opt("directional", "Sideways flight (0 = default, low = straight up)", 0, 5, 0.1)
	page:Note("These use the game's own settings, so they also change what other addons see. Height is measured from the target's nameplate, as a share of your screen's height (0.05 = 5% of the screen). /stinkie dmg shows which settings this game version has and their values.", 62)
end

local function BuildMythicPlusPage(page)
	local function tp() return ns.db.misc.mplusTeleport end
	local function auto() return ns.db.misc.auto end
	page:Column(1)
	page:Header("Dungeon Teleporter")
	if ns.IS_FOREVER then
		page:Note("Mythic+ features are not available in this game version.", 22)
		return
	end
	page:Check("Dungeon teleport popup when joining a group", Getter(tp, "enabled"), Setter(tp, "enabled"))
	page:Button("Test teleport popup", function() if ns.MPlusTeleport and ns.MPlusTeleport.Test then ns.MPlusTeleport.Test() end end)
	page:Note("When you join or list a Group Finder dungeon group for a dungeon whose teleport you have learned, shows a clickable button to cast it (or its remaining cooldown). Click X to dismiss.", 60)
	page:Position("Popup position", function() return "mplusTeleport" end)

	page:Column(2)
	page:Header("Mythic+ Timer & Forces HUD")
	local function mt() return ns.db.misc.mplusTimer end
	page:Check("Show flat Mythic+ key timer & enemy forces HUD", Getter(mt, "enabled"), Setter(mt, "enabled"))
	page:Button("Test M+ timer on / off", function()
		if ns.MPlusTimer then ns.MPlusTimer.SetTestMode(not ns.MPlusTimer.testMode) end
	end)
	page:Slider("Scale", 0.60, 2.00, 0.05, Getter(mt, "scale"), Setter(mt, "scale"))
	page:Slider("Timer width", 180, 420, 2, Getter(mt, "width"), Setter(mt, "width"))
	page:Slider("Timer bar height", 8, 24, 1, Getter(mt, "barHeight"), Setter(mt, "barHeight"))
	page:Slider("Title font size", 9, 28, 1, Getter(mt, "headerSize"), Setter(mt, "headerSize"))
	page:Slider("Clock font size", 10, 36, 1, Getter(mt, "timerSize"), Setter(mt, "timerSize"))
	page:Slider("Text & boss font size", 8, 24, 1, Getter(mt, "textSize"), Setter(mt, "textSize"))
	page:Choice("Text outline", { { "NONE", "None" }, { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" } },
		Getter(mt, "outline"), Setter(mt, "outline"))
	page:Check("Show +3 / +2 / +1 split times & bar lines", Getter(mt, "showSplits"), Setter(mt, "showSplits"))
	page:Check("Show death counter & time lost", Getter(mt, "showDeaths"), Setter(mt, "showDeaths"))
	page:Check("Show boss checklist", Getter(mt, "showBosses"), Setter(mt, "showBosses"))
	page:Position("Timer position", function() return "mplusTimer" end)
	page:Header("Keystone")
	page:Check("Auto-insert Mythic+ keystone at the Font of Power", Getter(auto, "autoKeystone"), Setter(auto, "autoKeystone"))
	page:Check("Reply to !keys in party and guild chat with my keystone", Getter(auto, "keysResponder"), Setter(auto, "keysResponder"))
	page:Note("Auto-insert slots your keystone as soon as you open the Font of Power. The !keys responder replies in party or guild chat with a clickable link to your current keystone.", 54)
end

local function BuildUtilityBarPage(page)
	local function ub() return ns.db.misc.utilityBar end
	page:Column(1)
	page:Header("Pull Timer & Utility Bar")
	page:Check("Show Raid / Mythic+ Utility Bar", Getter(ub, "enabled"), Setter(ub, "enabled"))
	page:Button("Test utility bar on / off", function()
		if ns.UtilityBar then ns.UtilityBar.SetTestMode(not ns.UtilityBar.testMode) end
	end)
	page:Note("Compact bar for Ready Check, Pull Countdown (left-click to start, right-click to cancel), Target Markers 1–8, and World Markers 1–8 / Clear. Choosing Never (hidden) also hides Blizzard's left-side Party / Raid control bar.", 64)
	page:Dropdown("Show in", {
		{ "never", "Never (hidden)" },
		{ "pve", "Dungeons & Raids" },
		{ "mplusRaid", "Mythic+ & Raids" },
		{ "group", "Any party or raid" },
		{ "always", "Always" },
	}, Getter(ub, "where"), Setter(ub, "where"))
	page:Choice("Orientation", {
		{ "HORIZONTAL", "Horizontal" },
		{ "VERTICAL", "Vertical" },
	}, Getter(ub, "orientation"), Setter(ub, "orientation"))
	page:Slider("Pull timer seconds", 3, 30, 1, Getter(ub, "pullSeconds"), Setter(ub, "pullSeconds"))
	page:Slider("Button size", 18, 36, 1, Getter(ub, "buttonSize"), Setter(ub, "buttonSize"))

	page:Column(2)
	page:Header("Sections & Visibility")
	page:Check("Show Target Markers (1–8 + clear)", Getter(ub, "showTargets"), Setter(ub, "showTargets"))
	page:Check("Show World Markers (1–8 + clear)", Getter(ub, "showWorldMarkers"), Setter(ub, "showWorldMarkers"))
	page:Check("Fade until mouseover", Getter(ub, "mouseover"), Setter(ub, "mouseover"))
	page:Slider("Faded opacity", 0, 1, 0.05, Getter(ub, "fadeAlpha"), Setter(ub, "fadeAlpha"))
	page:Position("Bar position", function() return "utilityBar" end)
end

local function BuildBattleResPage(page)
	local function cfg() return ns.db.misc.battleRes end
	page:Column(1)
	page:Header("Battle Res")
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"))
	page:Button("Test mode on / off", function()
		if ns.BattleRes and ns.BattleRes.SetTestMode then ns.BattleRes.SetTestMode(not ns.BattleRes.testMode) end
	end)
	page:Note("Standalone button for your battle res (Rebirth, Soulstone, Raise Ally or Intercession). Hidden on classes without one. Shows available charges, the refill swipe while recharging, and the countdown timer when none are left.", 72)
	page:Dropdown("Show in", {
		{ "pve", "Dungeons & Raids" },
		{ "mplusRaid", "Mythic+ & Raids" },
		{ "always", "Always" },
	}, Getter(cfg, "where"), Setter(cfg, "where"))
	page:Check("Only while in combat", Getter(cfg, "onlyInCombat"), Setter(cfg, "onlyInCombat"))
	page:Check("Only when a party or raid member is dead", Getter(cfg, "onlyWhenDead"), Setter(cfg, "onlyWhenDead"))
	page:Check("Click button to cast", Getter(cfg, "clickable"), Setter(cfg, "clickable"))
	page:Check("Show spell tooltip on hover", Getter(cfg, "showTooltip"), Setter(cfg, "showTooltip"))
	page:Check("Show refill swipe while recharging", Getter(cfg, "showRefillSwipe"), Setter(cfg, "showRefillSwipe"))
	page:Position(nil, function() return "battleRes" end)

	page:Column(2)
	page:Header("Look")
	page:Slider("Icon size", 20, 120, 2, Getter(cfg, "size"), Setter(cfg, "size"))
	page:Slider("Timer text size (0 = auto)", 0, 48, 1, Getter(cfg, "timerSize"), Setter(cfg, "timerSize"))
	page:TextStyle("Charge count text", function() return cfg().countStyle end, { maxSize = 64 })
end

local function BuildBossWarningsPage(page)
	local BW = ns.BossWarnings
	local fallback = {}
	local function cfg() return ns.db.bossWarnings or ns.defaults.bossWarnings or fallback end
	page:Column(1)
	page:Header("Boss Warnings")
	if not BW then
		page:Note("Boss Warnings was added in an update: restart the game fully (a /reload isn't enough) to use it.", 36)
		return
	end
	if not BW.Available() then
		page:Note("This game version has no boss warnings.", 22)
		return
	end
	page:Note("The game's own warnings for boss abilities in dungeons and raids.", 22)
	page:Check("Show boss warnings", BW.Enabled, BW.SetEnabled)
	page:Dropdown("Which ones", { { "minor", "All of them" }, { "medium", "Medium and critical" }, { "critical", "Critical only" } },
		BW.Level, BW.SetLevel)
	if BW.Has(BW.MINE) then
		page:Check("Hide the ones that aren't aimed at me", BW.OnlyMine, BW.SetOnlyMine)
	end
	if BW.Has(BW.TIMELINE) then
		page:Check("Show the boss timeline", BW.Timeline, BW.SetTimeline)
	end
	page:Note("These are the game's own settings, so they always match the game's options.", 22)
	page:Header("Text")
	page:Check("Stinkie UI font", Getter(cfg, "font"), Setter(cfg, "font"))
	page:Choice("Outline", { { "NONE", "None" }, { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" } }, Getter(cfg, "outline"), Setter(cfg, "outline"))
	page:Slider("Critical text size (0 = the game's)", 0, 72, 1, Getter(cfg, "critical"), Setter(cfg, "critical"))
	page:Slider("Medium text size (0 = the game's)", 0, 72, 1, Getter(cfg, "medium"), Setter(cfg, "medium"))
	page:Slider("Minor text size (0 = the game's)", 0, 72, 1, Getter(cfg, "minor"), Setter(cfg, "minor"))
	page:Check("Never cut off or shrink long warnings", Getter(cfg, "noCut"), Setter(cfg, "noCut"))
	page:Slider("Widest line (0 = always one line)", 0, 2000, 10, Getter(cfg, "wrapWidth"), Setter(cfg, "wrapWidth"))
	page:Note("The game allows two lines, shrinks long text to fit and cuts off what still doesn't. With this on, a long warning keeps its size and wraps onto as many lines as it needs.", 48)
	page:Note("To move the warnings, or change their overall size, icons and transparency, open the game's Edit Mode. It shows a sample of each one, in this look.", 48)
	page:EditModeButton()
end

local function BuildSkinsPage(page)
	local function cfg() return ns.db.skins end
	page:Column(1)
	page:Header("Window Skins")
	page:Note("Blizzard's other windows in the Character Sheet's flat look: no frame art or portrait, a flat background with a 1px border, flat tabs. Each window is restyled once when it first opens, so it costs nothing while you play.", 62)
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Slider("Background opacity", 0, 1, 0.05, Getter(cfg, "alpha"), Setter(cfg, "alpha"))
	page:Check("Hide Party / Raid Control Bar (left side)", Getter(cfg, "hideRaidManager"), Setter(cfg, "hideRaidManager"))
	page:Header("Bags — Gold & Currency")
	page:Check("Show bag gold & currency info bar", Getter(cfg, "bagInfo"), Setter(cfg, "bagInfo"))
	page:Check("Include Warband Bank gold", Getter(cfg, "bagWarbandGold"), Setter(cfg, "bagWarbandGold"))
	page:Slider("Bag gold font size", 8, 28, 1, function() return cfg().bagGoldSize or 13 end, Setter(cfg, "bagGoldSize"))
	page:Slider("Bag currency font size", 8, 28, 1, function() return cfg().bagCurrencySize or 12 end, Setter(cfg, "bagCurrencySize"))
	page:Note("Background color is the Character Sheet's window color. Turning a window off restores Blizzard's look after a /reload.", 36)
	local wins = ns.Skins.WINDOWS
	local split = math.ceil(#wins / 2) - 2
	page:Header("Windows")
	for i = 1, split do
		local def = wins[i]
		page:Check(def.label, Getter(cfg, def.key), Setter(cfg, def.key), true)
	end
	page:Column(2)
	page:Header("More windows")
	for i = split + 1, #wins do
		local def = wins[i]
		page:Check(def.label, Getter(cfg, def.key), Setter(cfg, def.key), true)
	end
	page:Note("Protected windows (Bags, Bank, Transmogrify, Auction House, Map, Talents, Popups, etc.) only restyle their outer frame and tabs out of combat so item, spell and talent buttons stay untainted.", 62)
	page:Header("Achievement & Alert Toasts")
	page:Check("Achievement & criteria toasts (flat card + glow sweep & sparkles)", Getter(cfg, "achievementToasts"), Setter(cfg, "achievementToasts"))
	page:Check("Show reward / description on achievement toasts", Getter(cfg, "achievementReward"), Setter(cfg, "achievementReward"))
	page:Check("Other toasts (Loot, Collections, World Quest)", Getter(cfg, "otherToasts"), Setter(cfg, "otherToasts"))
	page:Slider("Achievement toast size", 0.60, 2.00, 0.05, function() return cfg().toastScale or 1.25 end, Setter(cfg, "toastScale"))
	page:Slider("Loot & minor toast size", 0.50, 2.00, 0.05, function() return cfg().minorToastScale or 1.00 end, Setter(cfg, "minorToastScale"))
	page:Check("Move toasts (custom position)", Getter(cfg, "toastMove"), Setter(cfg, "toastMove"))
	page:Choice("Stack direction", { { "UP", "Up" }, { "DOWN", "Down" } }, function() return cfg().toastGrowth or "UP" end, Setter(cfg, "toastGrowth"))
	page:Position("Toast position", function() return "toasts" end)
	page:Choice("Auto-screenshot achievements", { { "off", "Off" }, { "all", "All new" }, { "fos", "Feats of Strength" } },
		function()
			local c = cfg()
			if not c.achievementScreenshot then return "off" end
			return c.achievementScreenshotFoSOnly and "fos" or "all"
		end,
		function(v)
			local c = cfg()
			c.achievementScreenshot = (v ~= "off")
			c.achievementScreenshotFoSOnly = (v == "fos")
		end)
	page:Note("Click any preview button below, then drag the preview toast directly to move where toasts appear (or use Preview Mode). Right-click a preview toast to dismiss.", 46)
	page:Button("Preview: Achievement", function() if ns.Skins and ns.Skins.PreviewToast then ns.Skins.PreviewToast("achievement") end end)
	page:Button("Preview: Feat of Strength", function() if ns.Skins and ns.Skins.PreviewToast then ns.Skins.PreviewToast("fos") end end)
	page:Button("Preview: Guild Achievement", function() if ns.Skins and ns.Skins.PreviewToast then ns.Skins.PreviewToast("guild") end end)
	page:Button("Preview: Loot Toast", function() if ns.Skins and ns.Skins.PreviewToast then ns.Skins.PreviewToast("loot") end end)
	page:Button("Preview: Collection (Mount)", function() if ns.Skins and ns.Skins.PreviewToast then ns.Skins.PreviewToast("mount") end end)
end

local function BuildTooltipPage(page)
	local function cfg() return ns.db.tooltip end
	page:Column(1)
	page:Header("Tooltip")
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Check("Flat look (1px border, flat health bar)", Getter(cfg, "skin"), Setter(cfg, "skin"))
	page:Slider("Background opacity", 0, 1, 0.05, Getter(cfg, "bgAlpha"), Setter(cfg, "bgAlpha"))
	page:Slider("Size", 0.5, 2, 0.05, Getter(cfg, "scale"), Setter(cfg, "scale"))
	page:Header("Where it shows")
	page:Choice("Anchor", { { "mouse", "Mouse" }, { "fixed", "Fixed spot" }, { "blizzard", "Blizzard" } }, Getter(cfg, "anchor"), Setter(cfg, "anchor"))
	page:Slider("Offset X (from the mouse)", -300, 300, 1, Getter(cfg, "offsetX"), Setter(cfg, "offsetX"))
	page:Slider("Offset Y (from the mouse)", -300, 300, 1, Getter(cfg, "offsetY"), Setter(cfg, "offsetY"))
	page:Dropdown("Fixed spot: tooltip corner", { { "BOTTOMRIGHT", "Bottom right" }, { "BOTTOMLEFT", "Bottom left" }, { "TOPRIGHT", "Top right" }, { "TOPLEFT", "Top left" } },
		Getter(cfg, "fixedPoint"), Setter(cfg, "fixedPoint"))
	page:Position("Fixed spot", function() return "tooltip" end)
	page:Note("Applies to tooltips that go to Blizzard's default spot (units in the world, most buttons). Tooltips other windows place themselves stay where they are.", 50)
	page:Column(2)
	page:Header("Combat")
	page:Choice("In combat", { { "show", "Show" }, { "units", "Hide units" }, { "all", "Hide all" } }, Getter(cfg, "combat"), Setter(cfg, "combat"))
	page:Check("Hold Shift to show them anyway", Getter(cfg, "combatShift"), Setter(cfg, "combatShift"))
	page:Header("Units")
	page:Check("Health bar", Getter(cfg, "healthBar"), Setter(cfg, "healthBar"))
	page:Check("Their target (YOU in red when it's you)", Getter(cfg, "target"), Setter(cfg, "target"))
	page:Check("Player names in class color", Getter(cfg, "classNames"), Setter(cfg, "classNames"))
	page:Check("Guild rank: my guild", Getter(cfg, "rankOwn"), Setter(cfg, "rankOwn"))
	page:Check("Guild rank: other guilds", Getter(cfg, "rankOther"), Setter(cfg, "rankOther"))
	page:Note("Rated PvP hides names and classes from addons; the target line and colors are left out there rather than guessed.", 36)
	page:Header("Mythic+ & PvP")
	page:Check("M+ score on player tooltips", Getter(cfg, "mplusScore"), Setter(cfg, "mplusScore"))
	page:Check("Best run for every dungeon (this season)", Getter(cfg, "mplusRuns"), Setter(cfg, "mplusRuns"))
	page:Check("Only show dungeon runs while holding Shift", Getter(cfg, "mplusShift"), Setter(cfg, "mplusShift"))
	page:Check("M+ info in Premade Groups (listings & applicants)", Getter(cfg, "mplusLFG"), Setter(cfg, "mplusLFG"))
	page:Check("My M+ score & keys side tooltip (Premade Dungeons)", Getter(cfg, "mplusLFGSelf"), Setter(cfg, "mplusLFGSelf"))
	page:Check("PvP ratings on player tooltips", Getter(cfg, "pvpRatings"), Setter(cfg, "pvpRatings"))
	page:Check("Only show PvP win-loss record while holding Shift", Getter(cfg, "pvpWLShift"), Setter(cfg, "pvpWLShift"))
	page:Check("PvP rating in Premade Groups (listings & applicants)", Getter(cfg, "pvpLFG"), Setter(cfg, "pvpLFG"))
	page:Check("Inline M+ / PvP rating badge on Premade Group rows", Getter(cfg, "lfgBadges"), Setter(cfg, "lfgBadges"))
	page:Note("Reads Blizzard's built-in Mythic+ and PvP data with no external addon required. Other players' PvP ratings load out of combat via inspect and are cached.", 56)
	page:Header("Items & Extra")
	page:Check("Last seen Auction House price", Getter(cfg, "ahPrice"), Setter(cfg, "ahPrice"))
	page:Note("Passively remembers prices of items you view at the Auction House, or use Scan Auction House while the AH is open. Skips thin bait listings posted far below market price, and auto-prunes entries older than 60 days.", 66)
	local ahNote = page:Note("", 18)
	ahNote.Sync = function()
		local n = ns.Tooltip and ns.Tooltip.CountAHPrices and ns.Tooltip.CountAHPrices() or 0
		ahNote:SetText("Remembered Auction House items: " .. n)
	end
	page:Add(ahNote)
	page:Button("Scan Auction House", function()
		if ns.Tooltip and ns.Tooltip.StartAHScan then ns.Tooltip.StartAHScan() end
	end)
	page:Button("Clear saved AH prices", function()
		local n = ns.Tooltip and ns.Tooltip.ClearAHPrices and ns.Tooltip.ClearAHPrices() or 0
		ns:Print("Cleared " .. n .. " saved Auction House prices.")
		ahNote.Sync()
	end)
	page:Check("Spell and item IDs", Getter(cfg, "ids"), Setter(cfg, "ids"))
end

local function BuildBuffsPage(page)
	local function cfg() return ns.db.buffs end
	page:Column(1)
	page:Header("Buff frame")
	page:Note("Blizzard's buff and debuff icons. Move them, change the size, icons per row and direction in Edit Mode.", 36)
	page:EditModeButton()
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Header("Look")
	page:Check("Flat look (your fonts on duration and stacks)", Getter(cfg, "skin"), Setter(cfg, "skin"))
	page:Check("Zoom icons (crop the edges)", Getter(cfg, "zoom"), Setter(cfg, "zoom"))
	page:Check("1px border", Getter(cfg, "border"), Setter(cfg, "border"))
	page:Note("Debuffs keep Blizzard's colored border by type. Turning the flat look off fully undoes the fonts after a /reload.", 36)
	page:TextStyle("Duration text", function() return cfg().durationStyle end, {})
	page:TextStyle("Stack count text", function() return cfg().countStyle end, {})
	page:Column(2)
	page:Header("Auto hide")
	page:Check("In arenas", Getter(cfg, "hideArena"), Setter(cfg, "hideArena"))
	page:Check("In battlegrounds and Blitz", Getter(cfg, "hideBG"), Setter(cfg, "hideBG"))
	page:Check("In dungeons and Mythic+", Getter(cfg, "hideDungeon"), Setter(cfg, "hideDungeon"))
	page:Check("In raids", Getter(cfg, "hideRaid"), Setter(cfg, "hideRaid"))
	page:Check("In combat (anywhere)", Getter(cfg, "hideCombat"), Setter(cfg, "hideCombat"))
	page:Check("Always", Getter(cfg, "hideAlways"), Setter(cfg, "hideAlways"))
	page:Check("Hide debuffs too", Getter(cfg, "debuffs"), Setter(cfg, "debuffs"))
	page:Check("Show them while the mouse is over the spot", Getter(cfg, "mouseover"), Setter(cfg, "mouseover"))
	page:Note("Hidden means invisible: the icons are still there, so a right-click on that spot still cancels a buff.", 36)
end

local function BuildWindowMoverPage(page)
	local function cfg() return ns.db.windowMover end
	page:Column(1)
	page:Header("Window Mover")
	page:Note("Move Blizzard's windows by dragging any empty part of them, and hold Ctrl and scroll over a window to make it bigger or smaller. Positions and sizes are remembered. Replaces BlizzMove (it switches itself off while BlizzMove is enabled).", 76)
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Check("Ctrl + mouse wheel changes size", Getter(cfg, "wheel"), Setter(cfg, "wheel"))
	page:Choice("Hold to drag", { { "none", "Nothing" }, { "alt", "Alt" }, { "shift", "Shift" }, { "ctrl", "Ctrl" } }, Getter(cfg, "modifier"), Setter(cfg, "modifier"))
	page:Check("Remember across sessions", Getter(cfg, "remember"), Setter(cfg, "remember"))
	page:Note("Off: windows go back to Blizzard's spots after a logout or reload.", 36)
	page:Button("Reset all windows", function() ns.WindowMover.ResetAll() end)
	page:Note("Alt + right-click a window to reset just that one. Windows Blizzard protects (spellbook, map) only move out of combat. Character and inspect window sizes are the same setting as on the Character Sheet page.", 62)
	page:Column(2)
	page:Header("Windows")
	local names = {}
	for _, f in ipairs(ns.WindowMover.FRAMES) do names[#names + 1] = f[2] end
	page:Note(table.concat(names, ", ") .. ".", 210)
	page:TextList("More windows", 90, function() return table.concat(cfg().extra or {}, "\n") end, function(text)
		local list = {}
		for line in text:gmatch("[^\r\n,]+") do
			line = strtrim(line)
			if line ~= "" then table.insert(list, line) end
		end
		cfg().extra = list
	end, "Frame names of any other window to make movable, one per line (/fstack shows names).")
end

local function BuildPartyTargetsPage(page)
	local function cfg() return ns.db.partyTargets end
	page:Column(1)
	page:Header("Party targets")
	page:Note("A small frame for each party member's target, in line with the party frames.", 36)
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Note("Blizzard blocks addons from party members' targets inside arenas and battlegrounds, so these frames stay blank there.", 48)
	page:Check("Hide in arenas and battlegrounds", Getter(cfg, "hideInPvP"), Setter(cfg, "hideInPvP"))
	page:Check("Hide in raid groups", Getter(cfg, "hideInRaid"), Setter(cfg, "hideInRaid"))
	page:Check("Sit above each party frame", Getter(cfg, "attachAbove"), Setter(cfg, "attachAbove"))
	page:Slider("Gap above the party frame", 0, 20, 1, Getter(cfg, "attachGap"), Setter(cfg, "attachGap"))
	page:Note("They follow the party frames, so the position below isn't used. Needs enough party spacing to fit.", 36)
	page:Slider("Width", 30, 300, 1, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Height", 6, 60, 1, Getter(cfg, "height"), Setter(cfg, "height"))
	page:Check("Show power bar", Getter(cfg, "showPower"), Setter(cfg, "showPower"))
	page:Slider("Power height", 1, 20, 1, Getter(cfg, "powerHeight"), Setter(cfg, "powerHeight"))
	page:Check("Shields", Getter(cfg, "shields"), Setter(cfg, "shields"))
	page:Note("Rows follow the party frames' height, spacing and growth. Party test mode (or unlocking) shows stand-ins.", 36)
	page:Position(nil, function() return "partyTargets" end)
	page:Column(2)
	page:Header("Text")
	page:Check("Show name", Getter(cfg, "showName"), Setter(cfg, "showName"))
	page:Choice("Name shows", nameChoices, Getter(cfg, "nameFormat"), Setter(cfg, "nameFormat"))
	page:Check("Show level", Getter(cfg, "showLevel"), Setter(cfg, "showLevel"))
	page:Choice("Health text", healthTextChoices, Getter(cfg, "healthText"), Setter(cfg, "healthText"))
	page:Choice("Health number format", healthPrecisionChoices, PrecisionGetter(cfg, "healthPrecision"), Setter(cfg, "healthPrecision"))
	page:TextStyle("Name text", function() return cfg().nameStyle end, { classColor = true })
	page:TextStyle("Health text", function() return cfg().healthStyle end)
end

local function BuildRaidPage(page)
	local function cfg() return ns.db.raid end
	page:Column(1)
	page:Header("Raid frames")
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Note("Stinkie UI's own raid frames, in place of Blizzard's. Layout changes wait until you're out of combat.", 36)
	page:Button("Test mode on / off", function()
		local R = ns.Raid
		if not R then ns.NeedsRestart() elseif R.holder then R:SetTestMode(not R.testMode) else ns:Print("Raid frames are off. Tick Enabled and reload.") end
	end)
	page:Choice("Test mode shows", { { 10, "10" }, { 20, "20" }, { 40, "40" } }, Getter(cfg, "previewSize"), function(v)
		cfg().previewSize = v
		local R = ns.Raid
		if R and R.testMode then R:SetTestMode(true) end
	end)
	page:Header("Size")
	page:Slider("Width", 30, 300, 1, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Height", 16, 120, 1, Getter(cfg, "height"), Setter(cfg, "height"))
	page:Slider("Space between players", 0, 30, 1, Getter(cfg, "spacing"), Setter(cfg, "spacing"))
	page:Slider("Space between groups", 0, 60, 1, Getter(cfg, "groupSpacing"), Setter(cfg, "groupSpacing"))
	page:Header("Layout")
	page:Choice("Each group runs", { { "COLUMNS", "Down" }, { "ROWS", "Across" } }, Getter(cfg, "layout"), Setter(cfg, "layout"))
	page:Check("Keep groups together", Getter(cfg, "keepGroups"), Setter(cfg, "keepGroups"))
	page:Check("Close the gaps empty groups leave", Getter(cfg, "compact"), Setter(cfg, "compact"))
	page:Note("Off: one list of everyone, in the order and shape below.", 22)
	page:Dropdown("Order", { { "GROUP", "By raid group" }, { "ROLE", "Tanks, healers, damage" }, { "NAME", "By name" } }, Getter(cfg, "sort"), Setter(cfg, "sort"))
	page:Note("Tanks, healers, damage and By name also order the players inside each group when groups are kept together.", 36)
	page:Slider("One list: players per column", 1, 40, 1, Getter(cfg, "perColumn"), Setter(cfg, "perColumn"))
	page:Slider("One list: columns at most", 1, 40, 1, Getter(cfg, "maxColumns"), Setter(cfg, "maxColumns"))
	page:Note("With groups running across, these count players per row and rows. Players past the two limits aren't shown.", 36)
	page:Slider("Raid groups shown", 1, 8, 1, Getter(cfg, "groups"), Setter(cfg, "groups"))
	page:Check("Also use them in a 5-player party", Getter(cfg, "showParty"), Setter(cfg, "showParty"))
	page:Check("Pets", Getter(cfg, "pets"), Setter(cfg, "pets"))
	page:Slider("Pet height", 10, 80, 1, Getter(cfg, "petHeight"), Setter(cfg, "petHeight"))
	page:Check("Main tanks and main assists block", Getter(cfg, "mainTanks"), Setter(cfg, "mainTanks"))
	page:Header("Where")
	page:Check("Hide Blizzard's raid frames", Getter(cfg, "hideBlizzard"), Setter(cfg, "hideBlizzard"), true)
	page:Check("Hide in arenas", Getter(cfg, "hideInArena"), Setter(cfg, "hideInArena"))
	page:Note("Solo Shuffle counts as a raid group, and the party frames are your team there.", 36)
	page:Check("Hide in battlegrounds and Blitz", Getter(cfg, "hideInBattlegrounds"), Setter(cfg, "hideInBattlegrounds"))
	page:Position(nil, function() return "raid" end)

	page:Column(2)
	page:Header("Health")
	page:Check("Class colors", Getter(cfg, "classColor"), Setter(cfg, "classColor"))
	page:Check("Incoming heals and heal absorbs", Getter(cfg, "healPrediction"), Setter(cfg, "healPrediction"))
	page:Check("Shields (absorbs and overshield)", Getter(cfg, "shields"), Setter(cfg, "shields"))
	page:Choice("Show power", { { "all", "All" }, { "healer", "Healers" }, { "none", "None" } }, Getter(cfg, "power"), Setter(cfg, "power"))
	page:Slider("Power height", 1, 20, 1, Getter(cfg, "powerHeight"), Setter(cfg, "powerHeight"))
	page:Check("Fade when out of range", Getter(cfg, "rangeFade"), Setter(cfg, "rangeFade"))
	page:Slider("Out of range opacity", 0.1, 1, 0.05, Getter(cfg, "rangeAlpha"), Setter(cfg, "rangeAlpha"))
	page:Check("Show vehicles in place of their driver", Getter(cfg, "vehicles"), Setter(cfg, "vehicles"))
	page:Header("Text")
	page:Check("Show name", Getter(cfg, "showName"), Setter(cfg, "showName"))
	page:Choice("Name shows", nameChoices, Getter(cfg, "nameFormat"), Setter(cfg, "nameFormat"))
	page:Slider("Max name length (0 = full)", 0, 20, 1, Getter(cfg, "nameMaxChars"), Setter(cfg, "nameMaxChars"))
	page:Choice("Name goes", { { "TOPLEFT", "Top left" }, { "TOP", "Top middle" } }, Getter(cfg, "namePosition"), Setter(cfg, "namePosition"))
	page:Choice("Health text", healthTextChoices, Getter(cfg, "healthText"), Setter(cfg, "healthText"))
	page:Choice("Health number format", healthPrecisionChoices, PrecisionGetter(cfg, "healthPrecision"), Setter(cfg, "healthPrecision"))
	page:Choice("Health text goes", { { "CENTER", "Middle" }, { "BOTTOM", "Bottom" }, { "TOPRIGHT", "Top right" } }, Getter(cfg, "healthPosition"), Setter(cfg, "healthPosition"))
	page:Note("\"Dead\" and \"Offline\" show even with the health text off.", 22)
	page:TextStyle("Name text", function() return cfg().nameStyle end, { classColor = true })
	page:TextStyle("Health text", function() return cfg().healthStyle end)
	page:Header("Icons and outlines")
	page:Choice("Role icons", { { "all", "All" }, { "tankHealer", "Tank, healer" }, { "none", "None" } }, Getter(cfg, "roleIcon"), Setter(cfg, "roleIcon"))
	page:Slider("Role icon size", 6, 40, 1, Getter(cfg, "roleSize"), Setter(cfg, "roleSize"))
	page:Check("Target marker", Getter(cfg, "marker"), Setter(cfg, "marker"))
	page:Slider("Target marker size", 8, 40, 1, Getter(cfg, "markerSize"), Setter(cfg, "markerSize"))
	page:Check("Group leader icon", Getter(cfg, "leaderIcon"), Setter(cfg, "leaderIcon"))
	page:Check("Ready check answers", Getter(cfg, "readyCheck"), Setter(cfg, "readyCheck"))
	page:Check("Summon, resurrection, phased and other-group icons", Getter(cfg, "centerIcons"), Setter(cfg, "centerIcons"))
	page:Slider("Ready check and status icon size", 8, 60, 1, Getter(cfg, "statusIconSize"), Setter(cfg, "statusIconSize"))
	page:Check("Outline on your target", Getter(cfg, "targetHighlight"), Setter(cfg, "targetHighlight"))
	TargetBorderOptions(page, cfg)
	page:Check("Outline on whoever has aggro", Getter(cfg, "aggro"), Setter(cfg, "aggro"))
	page:Check("Outline when they have a debuff you can dispel", Getter(cfg, "dispelHighlight"), Setter(cfg, "dispelHighlight"))
	page:Check("Color health bar when dispellable", Getter(cfg, "dispelColor"), Setter(cfg, "dispelColor"))
	DispelStyleOptions(page, cfg)
	page:Header("Buffs and debuffs")
	page:Choice("Debuffs", { { "all", "All" }, { "dispellable", "Dispellable" }, { "none", "None" } }, Getter(cfg, "debuffs"), Setter(cfg, "debuffs"))
	page:Note("Dispellable keeps crowd control too. Debuffs sit bottom left, your own heals over time bottom right.", 36)
	page:Slider("Debuff size", 8, 48, 1, Getter(cfg, "debuffSize"), Setter(cfg, "debuffSize"), true)
	page:Slider("Dispellable debuff size (0 = same)", 0, 80, 1, Getter(cfg, "dispelSize"), Setter(cfg, "dispelSize"), true)
	page:Slider("Debuffs X", -1000, 1000, 1, Getter(cfg, "debuffX"), Setter(cfg, "debuffX"))
	page:Slider("Debuffs Y", -1000, 1000, 1, Getter(cfg, "debuffY"), Setter(cfg, "debuffY"))
	page:Note("X and Y move the whole row of debuffs from the bottom left corner. Set Debuffs to Dispellable to show only those.", 36)
	page:Slider("Debuffs at once", 1, 6, 1, Getter(cfg, "debuffMax"), Setter(cfg, "debuffMax"), true)
	page:Check("Show buffs", Getter(cfg, "buffs"), Setter(cfg, "buffs"))
	page:Choice("Buffs shown", { { "all", "Everyone's" }, { "mine", "Mine only" } }, function() return cfg().buffFilter or "all" end, Setter(cfg, "buffFilter"))
	page:Slider("Buff size", 8, 48, 1, Getter(cfg, "buffSize"), Setter(cfg, "buffSize"), true)
	page:Slider("Buffs at once", 1, 6, 1, Getter(cfg, "buffMax"), Setter(cfg, "buffMax"), true)
	page:Check("Big defensive in the middle", Getter(cfg, "defensiveIcon"), Setter(cfg, "defensiveIcon"))
	page:Slider("Defensive size", 8, 60, 1, Getter(cfg, "defensiveSize"), Setter(cfg, "defensiveSize"), true)
	page:Check("Boss debuffs the game draws itself", Getter(cfg, "privateAuras"), Setter(cfg, "privateAuras"))
	page:Slider("Boss debuff size", 8, 60, 1, Getter(cfg, "privateSize"), Setter(cfg, "privateSize"), true)
	page:Slider("Boss debuffs at once", 1, 4, 1, Getter(cfg, "privateMax"), Setter(cfg, "privateMax"), true)
	page:Check("Tooltips on buff and debuff icons", Getter(cfg, "auraTooltips"), Setter(cfg, "auraTooltips"), true)
	page:Note("With tooltips on, a click on an icon doesn't reach the player under it.", 36)
end

local function BuildBossPage(page)
	local function cfg() return ns.db.bossFrames end
	page:Column(1)
	page:Header("Boss frames")
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Note("Replaces Blizzard's boss frames in dungeons, raids and world bosses. Each one shows while its boss is in the fight.", 48)
	page:Button("Test mode on / off", function()
		local BF = ns.BossFrames
		if not BF then ns.NeedsRestart() elseif BF.active then BF:SetTestMode(not BF.testMode) else ns:Print("Boss frames are off. Tick Enabled and reload.") end
	end)
	page:Slider("Width", 60, 400, 1, Getter(cfg, "width"), Setter(cfg, "width"))
	page:Slider("Height", 10, 80, 1, Getter(cfg, "height"), Setter(cfg, "height"))
	page:Slider("Spacing", 0, 60, 1, Getter(cfg, "spacing"), Setter(cfg, "spacing"))
	page:Choice("Grow", { { "DOWN", "Down" }, { "UP", "Up" } }, Getter(cfg, "growth"), Setter(cfg, "growth"))
	page:Check("Show power bar", Getter(cfg, "showPower"), Setter(cfg, "showPower"))
	page:Slider("Power height", 1, 20, 1, Getter(cfg, "powerHeight"), Setter(cfg, "powerHeight"))
	page:Check("Shields", Getter(cfg, "shields"), Setter(cfg, "shields"))
	page:Check("Outline your target", Getter(cfg, "highlight"), Setter(cfg, "highlight"))
	page:Check("Show raid icon (star, skull...)", Getter(cfg, "raidIcon"), Setter(cfg, "raidIcon"))
	page:Slider("Raid icon size", 10, 32, 1, Getter(cfg, "raidIconSize"), Setter(cfg, "raidIconSize"))
	page:Choice("Right click", { { "focus", "Focus" }, { "menu", "Menu" }, { "none", "Nothing" } }, Getter(cfg, "rightClick"), Setter(cfg, "rightClick"))
	page:Header("Auras")
	page:Check("Show debuffs", Getter(cfg, "debuffs"), Setter(cfg, "debuffs"))
	page:Check("Only my debuffs", Getter(cfg, "debuffsOnlyMine"), Setter(cfg, "debuffsOnlyMine"))
	page:Check("Show buffs", Getter(cfg, "buffs"), Setter(cfg, "buffs"))
	page:Choice("Auras side", { { "LEFT", "Left" }, { "RIGHT", "Right" }, { "ABOVE", "Above" } }, Getter(cfg, "auraSide"), Setter(cfg, "auraSide"))
	page:Slider("Aura icon size", 12, 36, 1, Getter(cfg, "auraSize"), Setter(cfg, "auraSize"))
	page:Slider("Max auras", 1, 10, 1, Getter(cfg, "maxAuras"), Setter(cfg, "maxAuras"))
	page:Position(nil, function() return "bossFrames" end)
	page:Column(2)
	page:Header("Castbar")
	local function cb() return cfg().castbar end
	page:Check("Show castbars", Getter(cb, "enabled"), Setter(cb, "enabled"))
	page:Slider("Castbar height", 6, 30, 1, Getter(cb, "height"), Setter(cb, "height"))
	page:TextStyle("Castbar text", function() return cb().textStyle end)
	page:Header("Text")
	page:Check("Show name", Getter(cfg, "showName"), Setter(cfg, "showName"))
	page:Choice("Name shows", nameChoices, Getter(cfg, "nameFormat"), Setter(cfg, "nameFormat"))
	page:Check("Show level", Getter(cfg, "showLevel"), Setter(cfg, "showLevel"))
	page:Choice("Health text", healthTextChoices, Getter(cfg, "healthText"), Setter(cfg, "healthText"))
	page:Choice("Health number format", healthPrecisionChoices, PrecisionGetter(cfg, "healthPrecision"), Setter(cfg, "healthPrecision"))
	page:TextStyle("Name text", function() return cfg().nameStyle end)
	page:TextStyle("Health text", function() return cfg().healthStyle end)
end

local function BuildDamageMeterPage(page)
	local function cfg() return ns.db.damageMeter end
	page:Column(1)
	page:Header("Damage meter")
	page:Check("Restyle Blizzard's damage meter", Getter(cfg, "enabled"), Setter(cfg, "enabled"), true)
	page:Note("Window size, bar height, spacing, class colors, background opacity and which meters show are in Edit Mode (Damage Meter). This page changes the look.", 62)
	page:EditModeButton()
	page:Header("Bars")
	page:Dropdown("Bar texture", function()
		local items = { { "flat", "Flat" } }
		local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
		if LSM then for _, n in ipairs(LSM:List("statusbar")) do table.insert(items, { n, n }) end end
		return items
	end, Getter(cfg, "texture"), Setter(cfg, "texture"))
	page:Slider("Bar background opacity", 0, 1, 0.05, Getter(cfg, "barBackgroundAlpha"), Setter(cfg, "barBackgroundAlpha"))
	page:Check("1px border around bars", Getter(cfg, "barBorder"), Setter(cfg, "barBorder"))
	page:Header("Window")
	page:Check("1px border around the window", Getter(cfg, "windowBorder"), Setter(cfg, "windowBorder"))
	page:Color("Background color", Getter(cfg, "backgroundColor"), Setter(cfg, "backgroundColor"))
	page:Color("Header color", Getter(cfg, "headerColor"), function(c) cfg().headerColor = { c[1], c[2], c[3], cfg().headerColor[4] or 0.95 } end)
	page:Slider("Header opacity", 0, 1, 0.05, function() return cfg().headerColor[4] or 0.95 end, function(v) cfg().headerColor[4] = v end)
	page:Check("Hide the scroll bar", Getter(cfg, "hideScrollBar"), Setter(cfg, "hideScrollBar"))
	page:Column(2)
	page:TextStyle("Names", function() return cfg().nameStyle end)
	page:TextStyle("Numbers", function() return cfg().valueStyle end)
	page:TextStyle("Header text", function() return cfg().titleStyle end)
end

local function BuildCombatLogPage(page)
	local function cfg() return ns.db.combatLog end
	page:Column(1)
	page:Header("Automatic combat logging")
	page:Note("Turns /combatlog on when you enter the content below, off when you leave, and back on after a /reload. Logging you start yourself is never turned off.", 48)
	page:Check("Enabled", Getter(cfg, "enabled"), Setter(cfg, "enabled"))
	page:Header("Log in")
	page:Check("Arena (rated 2v2/3v3, skirmish, war games)", Getter(cfg, "arena"), Setter(cfg, "arena"))
	page:Check("Solo Shuffle", Getter(cfg, "shuffle"), Setter(cfg, "shuffle"))
	page:Check("Blitz", Getter(cfg, "blitz"), Setter(cfg, "blitz"))
	page:Check("Regular battlegrounds", Getter(cfg, "battleground"), Setter(cfg, "battleground"))
	page:Check("Mythic+ (starts when entering a Mythic dungeon)", Getter(cfg, "mplus"), Setter(cfg, "mplus"))
	page:Check("Other dungeons (normal, heroic, mythic 0)", Getter(cfg, "dungeon"), Setter(cfg, "dungeon"))
	page:Check("Raids", Getter(cfg, "raid"), Setter(cfg, "raid"))
	page:Check("  Raid: LFR", Getter(cfg, "raidLFR"), Setter(cfg, "raidLFR"))
	page:Check("  Raid: Normal", function() return cfg().raidNormal ~= false end, Setter(cfg, "raidNormal"))
	page:Check("  Raid: Heroic", function() return cfg().raidHeroic ~= false end, Setter(cfg, "raidHeroic"))
	page:Check("  Raid: Mythic", function() return cfg().raidMythic ~= false end, Setter(cfg, "raidMythic"))
	page:Check("Delves (including ? / ?? bosses)", Getter(cfg, "delves"), Setter(cfg, "delves"))
	page:Header("Options")
	page:Check("Turn on Advanced Combat Logging", Getter(cfg, "advanced"), Setter(cfg, "advanced"))
	page:Check("No chat messages", Getter(cfg, "quiet"), Setter(cfg, "quiet"))
	page:Check("Keep one log for the whole session", Getter(cfg, "singleFile"), Setter(cfg, "singleFile"))
	page:Note("Logging stays on until you log out, so a session's matches share one file.", 36)
	page:Column(2)
	page:Header("Status")
	local status = page:Note("", 84)
	function page:OnShowPage()
		local match = ns.CombatLog.MatchType()
		local _, instType = IsInInstance()
		local _, _, diffID, diffName = GetInstanceInfo()
		local instText = instType and instType ~= "none"
			and (instType .. " (diff " .. tostring(diffID or 0) .. (diffName and diffName ~= "" and (", " .. diffName) or "") .. ")")
			or "world"
		local logging = LoggingCombat and LoggingCombat()
		if ns.issecret(logging) then logging = nil end
		status:SetText(string.format("Logging: %s\nAdvanced logging: %s\nCurrent match: %s\nInstance: %s",
			logging and "|cff55ff55on|r" or "|cffaaaaaaoff|r",
			GetCVar("advancedCombatLogging") == "1" and "|cff55ff55on|r" or "|cffaaaaaaoff|r",
			match and ns.CombatLog.labels[match] or "none",
			instText))
	end
	page:Note("The log is written to World of Warcraft\\_retail_\\Logs\\WoWCombatLog-*.txt for Warcraft Logs, wowarenalogs and similar tools.", 48)
	page:Note("WoW addons can't delete files from your Logs folder; prune old logs manually or with an uploader's auto-archive setting.", 36)
end

local function BuildCooldownPage(page)
	local function cd() return ns.db.cooldowns end
	page.barIndex = 1
	local function bcfg() return ns.db.cooldowns.bars[page.barIndex] end

	page:Column(1)
	page:Header("Blizzard Cooldown Manager")
	page:Check("Style like the custom bars", Getter(cd, "skinBlizzard"), Setter(cd, "skinBlizzard"), true)
	page:Check("Gray out abilities you can't use", Getter(cd, "grayUnusable"), Setter(cd, "grayUnusable"))
	page:Note("For Blizzard's rows and spells on the custom bars. Execute, say, stays gray until it's usable or procs.", 36)
	page:Slider("Icon zoom (all bars)", 0, 0.3, 0.01, Getter(cd, "iconZoom"), Setter(cd, "iconZoom"))
	page:Check("Center Essential row", Getter(cd, "centerEssential"), Setter(cd, "centerEssential"))
	page:Check("Center Utility row", Getter(cd, "centerUtility"), Setter(cd, "centerUtility"))
	page:Check("Center Buff icons", Getter(cd, "centerBuffs"), Setter(cd, "centerBuffs"))
	page:Note("Move the Blizzard rows in Edit Mode.", 22)

	page:Header("Custom bars")
	page:Note("Extra icon bars separate from Blizzard's Cooldown Manager. Uncheck Enabled on Bar 1 or Bar 2 if you see extra icons behind the Cooldown Manager.", 42)
	page:Choice("Editing", { { 1, "Bar 1" }, { 2, "Bar 2" } }, function() return page.barIndex end, function(v)
		page.barIndex = v
		page:SyncAll()
	end)
	page:Check("Enabled", Getter(bcfg, "enabled"), Setter(bcfg, "enabled"))
	page:Slider("Icon size", 16, 64, 1, Getter(bcfg, "size"), Setter(bcfg, "size"))
	page:Slider("Spacing", 0, 20, 1, Getter(bcfg, "spacing"), Setter(bcfg, "spacing"))
	page:Slider("Icons per row", 1, 24, 1, Getter(bcfg, "perRow"), Setter(bcfg, "perRow"))
	page:Check("Show item counts", Getter(bcfg, "showCount"), Setter(bcfg, "showCount"))
	page:Position(nil, function() return "cdbar" .. page.barIndex end)
	page:TextStyle("Count text", function() return bcfg().countStyle end)

	-- icon grid (column 2)
	page:Column(2)
	page:Header("Icons on this bar")
	page:Note("Drag icons to reorder. Right-click to remove. Hover for details. On the bar itself, spells you haven't learned (or not in this spec) and items you have none of are hidden.", 48)

	local ICON, PAD, PER_ROW = 36, 6, 6
	local gx, gy = page:Next(0)
	local grid = CreateFrame("Frame", nil, page)
	grid:SetPoint("TOPLEFT", gx, gy)
	grid:SetSize(PER_ROW * (ICON + PAD), ICON)
	grid.icons = {}

	local ghost = CreateFrame("Frame", nil, UIParent)
	ghost:SetSize(ICON, ICON)
	ghost:SetFrameStrata("TOOLTIP")
	ghost.tex = ghost:CreateTexture(nil, "ARTWORK")
	ghost.tex:SetAllPoints()
	ghost.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	ghost:SetAlpha(0.8)
	ghost:Hide()
	ghost:SetScript("OnUpdate", function(self)
		local x, y = GetCursorPosition()
		local s = UIParent:GetEffectiveScale()
		self:ClearAllPoints()
		self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
	end)

	-- the slot under the cursor: index of the icon hovered, or one past the end
	local function DropIndex()
		local n = #bcfg().entries
		for i = 1, n do
			local icon = grid.icons[i]
			if icon and icon:IsShown() and icon:IsMouseOver() then return i end
		end
		if grid:IsMouseOver(0, -ICON * 2, 0, 0) then return n end
	end

	local function Render() end -- forward

	local function MakeIcon(i)
		local b = CreateFrame("Button", nil, grid)
		b:SetSize(ICON, ICON)
		b:RegisterForDrag("LeftButton")
		b:RegisterForClicks("RightButtonUp")
		ns.CreateBackdrop(b, 1)
		b.tex = b:CreateTexture(nil, "ARTWORK")
		b.tex:SetAllPoints()
		b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		b.num = Label(b, "", 11, { 0.8, 0.8, 0.85 })
		b.num:SetPoint("TOPLEFT", 2, -1)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(ns.Cooldowns.DescribeEntry(bcfg().entries[self.index] or ""))
			GameTooltip:AddLine("Drag to move, right-click to remove", 0.6, 0.6, 0.65)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", GameTooltip_Hide)
		b:SetScript("OnClick", function(self, button)
			if button == "RightButton" then
				table.remove(bcfg().entries, self.index)
				Render()
				QueueRefresh()
			end
		end)
		b:SetScript("OnDragStart", function(self)
			ghost.tex:SetTexture(self.tex:GetTexture())
			ghost:Show()
			self:SetAlpha(0.3)
			grid.dragFrom = self.index
		end)
		b:SetScript("OnDragStop", function(self)
			ghost:Hide()
			self:SetAlpha(1)
			local from, to = grid.dragFrom, DropIndex()
			grid.dragFrom = nil
			if from and to and from ~= to then
				ns.Cooldowns.MoveEntry(page.barIndex, from, to)
				Render()
				QueueRefresh()
			end
		end)
		grid.icons[i] = b
		return b
	end

	Render = function()
		local entries = bcfg().entries
		for _, b in ipairs(grid.icons) do b:Hide() end
		for i, entry in ipairs(entries) do
			local b = grid.icons[i] or MakeIcon(i)
			b.index = i
			b.tex:SetTexture(ns.Cooldowns.EntryTexture(entry) or 134400)
			b.num:SetText(i)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", ((i - 1) % PER_ROW) * (ICON + PAD), -math.floor((i - 1) / PER_ROW) * (ICON + PAD))
			b:Show()
		end
		local rows = math.max(1, math.ceil(#entries / PER_ROW))
		grid:SetHeight(rows * (ICON + PAD))
		page.addArea:ClearAllPoints()
		page.addArea:SetPoint("TOPLEFT", grid, "BOTTOMLEFT", 0, -10)
	end

	-- add area under the grid: drop box, text input, shortcuts
	local add = CreateFrame("Frame", nil, page)
	add:SetSize(COL_W - 24, 120)
	page.addArea = add
	page:Next(260) -- reserve space for grid + add area in the scroll height

	local drop = CreateFrame("Button", nil, add)
	drop:SetSize(COL_W - 24, 30)
	drop:SetPoint("TOPLEFT")
	Flat(drop, ACCENT[1] * 0.25, ACCENT[2] * 0.25, ACCENT[3] * 0.25, 1)
	ns.CreateBackdrop(drop, 0)
	Label(drop, "Drop a spell or item here to add it", 13):SetPoint("CENTER")

	local input = EditBox(add, 200)
	input:SetJustifyH("LEFT")
	input:SetTextInsets(6, 6, 0, 0)
	input:SetPoint("TOPLEFT", drop, "BOTTOMLEFT", 0, -10)
	local addBtn = FlatButton(add, "Add", 64)
	addBtn:SetPoint("LEFT", input, "RIGHT", 8, 0)
	local hint = Label(add, "Type a spell or item name or ID. Shortcuts: racial, slot:13, slot:14, item:5512 (Healthstone), proc:Slam (only shows while a proc upgrades that spell)", 12, { 0.55, 0.55, 0.6 })
	hint:SetPoint("TOPLEFT", input, "BOTTOMLEFT", 0, -8)
	hint:SetWidth(COL_W - 24)
	hint:SetWordWrap(true)

	local function AddEntry(entry)
		if not entry then
			ns:Print("Couldn't find that spell or item. Spells must be in your spellbook; items can be added by ID.")
			return
		end
		table.insert(bcfg().entries, entry)
		Render()
		QueueRefresh()
	end
	drop:SetScript("OnReceiveDrag", function()
		AddEntry(ns.Cooldowns.EntryFromCursor())
		ClearCursor()
	end)
	drop:SetScript("OnClick", function()
		if GetCursorInfo() then
			AddEntry(ns.Cooldowns.EntryFromCursor())
			ClearCursor()
		end
	end)
	local function submit()
		AddEntry(ns.Cooldowns.EntryFromInput(input:GetText()))
		input:SetText("")
		input:ClearFocus()
	end
	input:SetScript("OnEnterPressed", submit)
	addBtn:SetScript("OnClick", submit)

	page.OnShowPage = Render
	O.RenderCooldownGrid = Render
end

local function BuildGeneralPage(page)
	local function db() return ns.db end
	page:Column(1)
	page:Header("General")
	local themeNote
	page:Dropdown("Theme (look & style)", function()
		local items = {}
		for _, t in ipairs(ns.THEMES or {}) do
			table.insert(items, { t.id, t.name })
		end
		return items
	end, function() return ns.ThemeId() end, function(v)
		ns.ApplyTheme(v)
		if themeNote then themeNote:SetText((ns.Theme(v) and ns.Theme(v).desc) or "") end
		page:SyncAll()
		MarkReload()
	end, true)
	themeNote = page:Note((ns.Theme() and ns.Theme().desc) or "", 54)
	page:Dropdown("Font (everything)", function()
		if ns.WarmBundledFonts then ns.WarmBundledFonts(false) end
		-- only list fonts the client can actually load (some shared-media fonts point at missing files)
		local items = {}
		for _, f in ipairs(ns.FONTS) do
			if f[1] == ns.db.font or ns.FontLoads(f[2]) then table.insert(items, { f[1], f[1], f[2] }) end
		end
		return items
	end, Getter(db, "font"), function(v)
		ns.db.font = v
		ns.InvalidateFont()
		-- rebuild this window in the new font
		C_Timer.After(0.1, function()
			if O.window then O.window:Hide() end
			O.window = nil
			O.searchIndex = nil
			ns:ToggleOptions()
		end)
	end)
	local missingBundled = false
	for _, f in ipairs(ns.FONTS) do
		if f[2]:find("StinkieUI\\Media\\", 1, true) and not ns.FontLoads(f[2]) then missingBundled = true; break end
	end
	if missingBundled then page:Note("|cffbfcc29New bundled fonts need a full game restart (not /reload) to appear.|r", 28) end
	if not ns.Modules.Loaded("gameFonts") then page:Note("|cff999999The Game Fonts module is off. Turn it on in Modules (top right).|r", 36) end
	page:Check("Use it for Blizzard's UI too", Getter(db, "globalFont"), Setter(db, "globalFont"))
	page:Check("Names above characters (yours too)", Getter(db, "worldNameFont"), Setter(db, "worldNameFont"), true)
	page:Slider("Minimum floating world name size (0 = default)", 0, 32, 1, Getter(db, "worldNameMinSize"), Setter(db, "worldNameMinSize"))
	page:Note("Sets WoW's minimum size for 3D floating names in the world (players/NPCs in town and distant enemies outside nameplate range). Applies live; WoW uses one shared size for friendly and enemy floating names. Changing the font itself still needs a full logout.", 72)
	page:Slider("Scale", 0.5, 2, 0.05, Getter(db, "scale"), Setter(db, "scale"))
	page:Check("Class-colored health", Getter(db, "classColorHealth"), Setter(db, "classColorHealth"))
	page:Color("Health color (when not class colored)", function() return ns.db.colors.health end, function(c) ns.db.colors.health = c end)
	page:Color("Empty health", function() return ns.db.colors.healthBackground end, function(c)
		ns.db.colors.healthBackground = { c[1], c[2], c[3], 1 }
	end)
	page:Color("Shield (absorb)", function() return ns.db.colors.absorb end, function(c)
		ns.db.colors.absorb = { c[1], c[2], c[3], ns.db.colors.absorb[4] or 0.55 }
	end)
	page:Color("Overshield (top half, backwards)", function() return ns.db.colors.overAbsorb end, function(c)
		ns.db.colors.overAbsorb = { c[1], c[2], c[3], ns.db.colors.overAbsorb[4] or 0.85 }
	end)
	page:Color("Frame background", function() return ns.db.colors.background end, function(c)
		local a = ns.db.colors.background[4] or 0.85
		ns.db.colors.background = { c[1], c[2], c[3], a }
		MarkReload()
	end)
	page:Header("Layout")
	page:Button("Unlock / lock frames", function() ns:SetLocked(ns.unlocked) end)
	page:Note("While unlocked: drag a box, or click it and use the arrow keys (Shift = 10). Right-click any box to jump to its options page.", 48)
	page:Button("Healer Starter setup", function() ns.ShowDialog("HEALER_STARTER") end, 200)
	page:Note("One click for healers: enables Raid frames, dispel color & border highlights on Party/Raid/BG Allies, larger dispellable debuffs and ready checks.", 48)
	page:Header("Minimap button")
	local function mbcfg() return ns.db.minimapButton end
	page:Check("Show Stinkie UI minimap button", Getter(mbcfg, "enabled"), Setter(mbcfg, "enabled"))
	page:Check("Lock minimap button position", Getter(mbcfg, "locked"), Setter(mbcfg, "locked"))
	page:Slider("Minimap button size", 20, 44, 1, Getter(mbcfg, "size"), Setter(mbcfg, "size"))
	page:Button("Reset minimap button position", function()
		mbcfg().angle = 225
		if ns.MinimapButton then ns.MinimapButton:Refresh() end
	end)
	page:Note("Left-click: options. Right-click: Match History (/mh). Middle-click: Match Stats. Drag around the minimap to move.", 36)
	page:Column(2)
	page:Header("Community")
	page:Note("Questions or ideas? Ask in #stinkie-ui on Discord, or drop by the stream.", 36)
	page:Button("Website", function() ShowLink("Website", "https://www.smellystinkie.com") end, nil, true)
	page:Button("Discord", function() ShowLink("Discord", "https://discord.gg/abb8n4T3rc") end, nil, true)
	page:Button("Twitch", function() ShowLink("Twitch", "https://twitch.tv/smellystinkie") end, nil, true)
	page:Button("YouTube", function() ShowLink("YouTube", "https://www.youtube.com/@SmellyStinkie") end, nil, true)
	page:Button("Support report", function() if ns.Report then ns.Report.Show() else ns.NeedsRestart() end end)
	page:Note("Asking for help? Paste this block (/stinkie report): version, game client, modules and recent errors. No character names.", 48)
	page:Header("Profiles")
	local function profileItems(skipCurrent)
		return function()
			local items = {}
			for _, n in ipairs(ns:GetProfileNames()) do
				if not (skipCurrent and n == ns:CurrentProfileName()) then table.insert(items, { n, n }) end
			end
			if #items == 0 then items[1] = { "", "(none)" } end
			return items
		end
	end
	page:Dropdown("Profile on this character", profileItems(false), function() return ns:CurrentProfileName() end, function(v)
		if v ~= ns:CurrentProfileName() then ns.ShowDialog("SWITCH_PROFILE", v, nil, v) end
	end)
	page:Button("Give this character its own profile", function()
		local name = ns.CharKey()
		if ns:CurrentProfileName() == name then ns:Print("This character already uses its own profile.") return end
		ns.ShowDialog("NEW_PROFILE", name, nil, name)
	end, 260)
	page:Dropdown("Copy settings from", profileItems(true), function() return "" end, function(v)
		if v ~= "" then ns.ShowDialog("COPY_PROFILE", v, ns:CurrentProfileName(), v) end
	end)
	page:Dropdown("Delete a profile", profileItems(true), function() return "" end, function(v)
		if v ~= "" then ns.ShowDialog("DELETE_PROFILE", v, nil, v) end
	end)
	page:Note("New characters use Default. Profile changes reload the UI.", 22)
	page:Header("Saved snapshots")
	local function snapshotItems()
		local items = {}
		for _, n in ipairs(ns:GetSnapshotNames()) do
			local s = ns:GetProfileSnapshot(n)
			local label = (s and s.savedAt and s.savedAt ~= "") and (n .. "  (" .. s.savedAt .. ")") or n
			table.insert(items, { n, label })
		end
		if #items == 0 then items[1] = { "", "(no snapshots saved)" } end
		return items
	end
	do
		local x, y = page:Next(30)
		local row = CreateFrame("Frame", nil, page)
		row:SetSize(COL_W - 24, 24)
		row:SetPoint("TOPLEFT", x, y)
		local eb = EditBox(row, COL_W - 148)
		eb:SetPoint("LEFT", 0, 0)
		local hint = Label(eb, "Snapshot name (optional)...", 11, { 0.50, 0.48, 0.44 })
		hint:SetPoint("LEFT", 6, 0)
		eb:SetScript("OnTextChanged", function(self) hint:SetShown((self:GetText() or "") == "") end)
		local function DoSave()
			local typed = eb:GetText() or ""
			local ok, _, savedName = ns:SaveProfileSnapshot(typed)
			if ok then
				eb:SetText("")
				eb:ClearFocus()
				ns:Print("Saved snapshot \"" .. tostring(savedName) .. "\".")
				page:SyncAll()
			end
		end
		eb:SetScript("OnEnterPressed", DoSave)
		local saveBtn = FlatButton(row, "Save snapshot", 116, DoSave)
		saveBtn:SetPoint("LEFT", eb, "RIGHT", 8, 0)
		page:Add(row)
	end
	page:Dropdown("Load saved snapshot", snapshotItems, function() return "" end, function(v)
		if v == "" then return end
		local snap = ns:GetProfileSnapshot(v)
		local when = (snap and snap.savedAt and snap.savedAt ~= "") and snap.savedAt or "saved backup"
		ns.ShowDialog("RESTORE_SNAPSHOT", v, when, v)
	end)
	page:Dropdown("Delete saved snapshot", snapshotItems, function() return "" end, function(v)
		if v ~= "" then ns.ShowDialog("DELETE_SNAPSHOT", v, nil, v) end
	end)
	page:Note("Save named snapshots before trying new layouts, themes, or settings so you can switch back anytime.", 36)
	page:Header("Profile per spec")
	local specs = ns.SpecList()
	if #specs == 0 then
		page:Note("This game version has no specializations.", 22)
	else
		page:Check("Switch profile with your spec", function() return ns.SpecProfilesOn() end, function(v)
			ns.SpecStore(true).enabled = v and true or nil
			ns.CheckSpecProfile(true)
		end)
		local function specItems()
			local items = { { "", "Character profile" } }
			for _, n in ipairs(ns:GetProfileNames()) do items[#items + 1] = { n, n } end
			return items
		end
		for _, s in ipairs(specs) do
			local index = s[1]
			page:Dropdown(s[2], specItems, function() local sp = ns.SpecStore(); return sp and sp[index] or "" end, function(v)
				ns.SpecStore(true)[index] = v ~= "" and v or nil
				if index == ns.CurrentSpec() then ns.CheckSpecProfile(true) end
			end)
		end
		page:Note("A spec left on Character profile uses the profile above. Changing spec asks before it reloads.", 36)
	end
	page:Header("Share")
	page:Button("Export profile", function()
		local str, err = ns:ExportProfile()
		if str then ShowTextPopup("Export profile", str) else ns:Print(err) end
	end)
	page:Button("Import profile", function()
		ShowTextPopup("Import profile", "", function(text)
			local t, err = ns:DecodeProfile(text)
			if not t then ns:Print(err) return end
			ns.ShowDialog("IMPORT", nil, nil, text)
		end)
	end)
	page:Button("Reset this profile", function() ns.ShowDialog("RESET") end)
	page:Note("Settings marked * apply after a reload.", 22)
	page:Note("Slash commands: /stinkie, /stinkie unlock, /stinkie lock, /sh or /mh (PvP, M+ & Raid history), /sh m+, /sh raid, /sh stats, /stinkie flags, /stinkie timers, /stinkie fontcheck, /stinkie auras, /stinkie plates, /stinkie modules, /stinkie setup, /stinkie report, /stinkie reset", 56)
	page:Note("Bundled fonts (Media folder) are licensed under the SIL Open Font License.", 36)
end

function PageMixin:Button(text, onClick, width, outlined)
	local x, y = self:Next(32)
	local b = FlatButton(self, text, width or 180, onClick)
	b:SetPoint("TOPLEFT", x, y - 4)
	if outlined then
		-- a 1px brand-green outline so link buttons stand out from the dark page
		-- drawn on its own frame above the button, unsnapped, so no edge can round away to 0px
		local edge = CreateFrame("Frame", nil, b)
		edge:SetAllPoints()
		edge:SetFrameLevel(b:GetFrameLevel() + 3)
		local px = math.max(ns.Pixel(b), 1 / (b:GetEffectiveScale() > 0 and b:GetEffectiveScale() or 1))
		local e = {}
		for i = 1, 4 do
			e[i] = edge:CreateTexture(nil, "OVERLAY")
			e[i]:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.9)
			if e[i].SetSnapToPixelGrid then
				e[i]:SetSnapToPixelGrid(false)
				e[i]:SetTexelSnappingBias(0)
			end
		end
		e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(px)
		e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(px)
		e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(px)
		e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(px)
	end
	return b
end

-- Small window with one link, selected and ready for Ctrl+C.
local linkPopup
function ShowLink(title, url)
	if not linkPopup then
		local p = CreateFrame("Frame", "StinkieUILinkPopup", UIParent)
		p:SetSize(420, 96)
		p:SetPoint("CENTER", 0, 120)
		p:SetFrameStrata("FULLSCREEN_DIALOG")
		p:EnableMouse(true)
		p:SetMovable(true)
		p:RegisterForDrag("LeftButton")
		p:SetScript("OnDragStart", p.StartMoving)
		p:SetScript("OnDragStop", p.StopMovingOrSizing)
		Flat(p, BRAND.plumDark[1], BRAND.plumDark[2], BRAND.plumDark[3], 0.98)
		ns.CreateBackdrop(p, 0)
		table.insert(UISpecialFrames, "StinkieUILinkPopup")
		p.title = Label(p, "", 15, { ACCENT[1], ACCENT[2], ACCENT[3] })
		p.title:SetPoint("TOPLEFT", 12, -10)
		local close = FlatButton(p, "x", 22, function() p:Hide() end)
		close:SetPoint("TOPRIGHT", -8, -8)
		local eb = EditBox(p, 396)
		eb:SetPoint("TOP", 0, -38)
		eb:SetJustifyH("LEFT")
		eb:SetScript("OnTextChanged", function(self, user) if user then self:SetText(p.url) self:HighlightText() end end)
		eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
		eb:SetScript("OnMouseUp", function(self) self:SetFocus() self:HighlightText() end)
		eb:SetScript("OnEscapePressed", function() p:Hide() end)
		eb:SetScript("OnEnterPressed", function() p:Hide() end)
		p.eb = eb
		p.hint = Label(p, "Press Ctrl+C to copy, then paste it in your browser.", 12, { 0.78, 0.66, 0.70 })
		p.hint:SetPoint("TOPLEFT", eb, "BOTTOMLEFT", 0, -8)
		linkPopup = p
	end
	linkPopup.url = url
	linkPopup.title:SetText(title)
	linkPopup.eb:SetText(url)
	linkPopup:Show()
	linkPopup.eb:SetFocus()
	linkPopup.eb:HighlightText()
end

-- Copy/paste window for export and import strings.
local textPopup
function ShowTextPopup(title, text, onImport)
	if not textPopup then
		local p = CreateFrame("Frame", "StinkieUITextPopup", UIParent)
		p:SetSize(520, 300)
		p:SetPoint("CENTER")
		p:SetFrameStrata("FULLSCREEN_DIALOG")
		p:EnableMouse(true)
		p:SetMovable(true)
		p:RegisterForDrag("LeftButton")
		p:SetScript("OnDragStart", p.StartMoving)
		p:SetScript("OnDragStop", p.StopMovingOrSizing)
		Flat(p, 0.055, 0.050, 0.035, 0.98)
		ns.CreateBackdrop(p, 0)
		table.insert(UISpecialFrames, "StinkieUITextPopup")
		p.title = Label(p, "", 15, { ACCENT[1], ACCENT[2], ACCENT[3] })
		p.title:SetPoint("TOPLEFT", 12, -10)
		p.hint = Label(p, "", 12, { 0.70, 0.68, 0.60 })
		p.hint:SetPoint("TOPLEFT", 12, -30)

		local sf = CreateFrame("ScrollFrame", nil, p)
		sf:SetPoint("TOPLEFT", 12, -52)
		sf:SetPoint("BOTTOMRIGHT", -12, 44)
		Flat(sf, 0.12, 0.11, 0.09, 1)
		ns.CreateBackdrop(sf, 0)
		local eb = CreateFrame("EditBox", nil, sf)
		eb:SetMultiLine(true)
		eb:SetAutoFocus(false)
		ns.SetFont(eb, 11)
		eb:SetWidth(490)
		eb:SetTextInsets(6, 6, 6, 6)
		eb:SetScript("OnEscapePressed", function() p:Hide() end)
		sf:SetScrollChild(eb)
		sf:EnableMouseWheel(true)
		sf:SetScript("OnMouseWheel", function(self, d)
			self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - d * 30)))
		end)
		sf:SetScript("OnMouseDown", function() eb:SetFocus() end)
		p.eb = eb

		p.action = FlatButton(p, "Import", 120, function()
			if p.onImport then p.onImport(eb:GetText()) end
		end)
		p.action:SetPoint("BOTTOMRIGHT", -12, 12)
		local close = FlatButton(p, "Close", 90, function() p:Hide() end)
		close:SetPoint("RIGHT", p.action, "LEFT", -8, 0)
		textPopup = p
	end
	local p = textPopup
	p.title:SetText(title)
	p.onImport = onImport
	p.action:SetShown(onImport ~= nil)
	p.hint:SetText(onImport and "Paste a Stinkie UI string (Ctrl+V), then Import." or "Ctrl+C to copy, then share it.")
	local safe = type(text) == "string" and text:gsub("|K.-|k", "[hidden]"):gsub("|[Kk]", "") or ""
	p.eb:SetText(safe)
	p:Show()
	p.eb:SetFocus()
	p.eb:HighlightText()
end

ns.Dialogs.IMPORT = {
	text = "Replace this profile's settings with the imported ones and reload?",
	button1 = YES,
	button2 = NO,
	OnAccept = function(data)
		local ok, err = ns:ImportProfile(data)
		if ok then ns.Reload() else ns:Print(err) end
	end,
}

ns.Dialogs.SWITCH_PROFILE = {
	text = "Use the profile \"%s\" on this character and reload?",
	button1 = YES, button2 = NO,
	OnAccept = function(name) ns:SetProfile(name); ns.Reload() end,
}

ns.Dialogs.NEW_PROFILE = {
	text = "Create the profile \"%s\" from your current settings, use it on this character and reload?",
	button1 = YES, button2 = NO,
	OnAccept = function(name) ns:SetProfile(name, true); ns.Reload() end,
}

ns.Dialogs.COPY_PROFILE = {
	text = "Copy every setting from \"%s\" into \"%s\" and reload?",
	button1 = YES, button2 = NO,
	OnAccept = function(name) if ns:CopyProfile(name) then ns.Reload() end end,
}

ns.Dialogs.DELETE_PROFILE = {
	text = "Delete the profile \"%s\"? Characters using it go back to Default.",
	button1 = YES, button2 = NO,
	OnAccept = function(name)
		local ok, err = ns:DeleteProfile(name)
		ns:Print(ok and ("Deleted profile " .. name .. ".") or err)
	end,
}

ns.Dialogs.RESET = {
	text = "Reset every setting in this profile and reload?",
	button1 = YES,
	button2 = NO,
	OnAccept = function() ns:ResetProfile(); ns.Reload() end,
}

local function BuildAboutPage(page)
	-- Hero banner styled to match our gilded 3-beat achievement toasts on mouseover
	local heroW, heroH = COL_W * 2 - 24, 102
	local hero = CreateFrame("Frame", nil, page)
	hero:SetSize(heroW, heroH)
	hero:SetPoint("TOPLEFT", 16, -12)
	hero:SetClipsChildren(true)
	hero:EnableMouse(true)

	local r, g, b = ACCENT[1], ACCENT[2], ACCENT[3]
	local br, bgC, bb = math.min(1, r * 0.55 + 0.45), math.min(1, g * 0.55 + 0.45), math.min(1, b * 0.55 + 0.45)
	local bg = hero:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetAllPoints()
	bg:SetColorTexture(BRAND.plumDark[1], BRAND.plumDark[2], BRAND.plumDark[3], 0.96)
	local bgGrad = hero:CreateTexture(nil, "BACKGROUND", nil, -7)
	bgGrad:SetAllPoints()
	if bgGrad.SetGradient and CreateColor then
		bgGrad:SetColorTexture(1, 1, 1, 1)
		bgGrad:SetGradient("VERTICAL", CreateColor(r, g, b, 0.16), CreateColor(r, g, b, 0.02))
	else
		bgGrad:SetColorTexture(r, g, b, 0.08)
	end
	local sheen = hero:CreateTexture(nil, "BACKGROUND", nil, -6)
	sheen:SetPoint("TOPLEFT"); sheen:SetPoint("TOPRIGHT"); sheen:SetHeight(math.floor(heroH * 0.56))
	if sheen.SetGradient and CreateColor then
		sheen:SetColorTexture(1, 1, 1, 1)
		sheen:SetGradient("VERTICAL", CreateColor(r, g, b, 0.00), CreateColor(br, bgC, bb, 0.22))
	else
		sheen:SetColorTexture(br, bgC, bb, 0.12)
	end
	local stripe = hero:CreateTexture(nil, "ARTWORK", nil, 1)
	stripe:SetPoint("TOPLEFT"); stripe:SetPoint("BOTTOMLEFT"); stripe:SetWidth(3)
	stripe:SetColorTexture(r, g, b, 1)
	local px = ns.Pixel and ns.Pixel(hero) or 1
	local function EdgeSet(parent, layer, sublevel, thickness, inset, blend)
		local edges = {}
		local ins = inset or 0
		for i = 1, 4 do
			edges[i] = parent:CreateTexture(nil, layer, nil, sublevel)
			if blend then edges[i]:SetBlendMode(blend) end
		end
		edges[1]:SetPoint("TOPLEFT", -ins, ins); edges[1]:SetPoint("TOPRIGHT", ins, ins); edges[1]:SetHeight(thickness)
		edges[2]:SetPoint("BOTTOMLEFT", -ins, -ins); edges[2]:SetPoint("BOTTOMRIGHT", ins, -ins); edges[2]:SetHeight(thickness)
		edges[3]:SetPoint("TOPLEFT", -ins, ins); edges[3]:SetPoint("BOTTOMLEFT", -ins, -ins); edges[3]:SetWidth(thickness)
		edges[4]:SetPoint("TOPRIGHT", ins, ins); edges[4]:SetPoint("BOTTOMRIGHT", ins, -ins); edges[4]:SetWidth(thickness)
		return edges
	end
	local borders = EdgeSet(hero, "OVERLAY", 5, px, 0)
	for i = 1, 4 do borders[i]:SetColorTexture(r, g, b, 0.95) end
	local innerBorders = EdgeSet(hero, "OVERLAY", 4, px, -3)
	for i = 1, 4 do innerBorders[i]:SetColorTexture(br, bgC, bb, 0.34) end
	local function CornerPair(pt)
		local h = hero:CreateTexture(nil, "OVERLAY", nil, 6)
		h:SetPoint(pt); h:SetSize(10, math.max(2, px * 2)); h:SetColorTexture(br, bgC, bb, 0.98)
		local v = hero:CreateTexture(nil, "OVERLAY", nil, 6)
		v:SetPoint(pt); v:SetSize(math.max(2, px * 2), 10); v:SetColorTexture(br, bgC, bb, 0.98)
	end
	CornerPair("TOPLEFT"); CornerPair("TOPRIGHT"); CornerPair("BOTTOMLEFT"); CornerPair("BOTTOMRIGHT")

	local logoBox = CreateFrame("Frame", nil, hero)
	logoBox:SetSize(74, 74)
	logoBox:SetPoint("LEFT", 16, 0)
	local logo = logoBox:CreateTexture(nil, "ARTWORK", nil, 2)
	logo:SetAllPoints()
	logo:SetTexture(ns.MEDIA.logo, "CLAMP", "CLAMP", "TRILINEAR")
	local logoPopAG = logoBox:CreateAnimationGroup()
	local lpUp = logoPopAG:CreateAnimation("Scale")
	lpUp:SetOrder(1); lpUp:SetOrigin("CENTER", 0, 0); lpUp:SetScaleFrom(0.88, 0.88); lpUp:SetScaleTo(1.08, 1.08); lpUp:SetDuration(0.14); lpUp:SetSmoothing("OUT")
	local lpDn = logoPopAG:CreateAnimation("Scale")
	lpDn:SetOrder(2); lpDn:SetOrigin("CENTER", 0, 0); lpDn:SetScaleFrom(1.08, 1.08); lpDn:SetScaleTo(1.00, 1.00); lpDn:SetDuration(0.14); lpDn:SetSmoothing("IN_OUT")

	local hex = ns.ACCENT_HEX
	local hTitle = Label(hero, "STINKIE |cff" .. hex .. "UI|r", 22, { BRAND.cream[1], BRAND.cream[2], BRAND.cream[3] })
	hTitle:SetPoint("TOPLEFT", logoBox, "TOPRIGHT", 14, -6)
	local hBy = Label(hero, "Created by Stinkie — a modular, all-in-one interface for PvP, Mythic+, and Raids.", 13, { 0.88, 0.84, 0.82 })
	hBy:SetPoint("TOPLEFT", hTitle, "BOTTOMLEFT", 0, -6)
	hBy:SetWidth(455)
	hBy:SetWordWrap(true)
	local hSub = Label(hero, "Built from scratch with zero bundled libraries. Turn on only the modules you want.", 12, { 0.72, 0.68, 0.66 })
	hSub:SetPoint("TOPLEFT", hBy, "BOTTOMLEFT", 0, -6)
	hSub:SetWidth(455)
	hSub:SetWordWrap(true)

	-- Choreographed mouseover toast effects: icon radial light burst, rim glow, metallic blade & racing border glints
	local heroLvl = hero:GetFrameLevel() or 1
	local glowHolder = CreateFrame("Frame", nil, hero)
	glowHolder:SetAllPoints()
	glowHolder:SetFrameLevel(heroLvl + 2)
	glowHolder:Hide()
	local glowEdges = EdgeSet(glowHolder, "OVERLAY", 6, px * 2, 0, "ADD")
	for i = 1, 4 do glowEdges[i]:SetColorTexture(br, bgC, bb, 0.90) end
	local glowTop = glowHolder:CreateTexture(nil, "OVERLAY", nil, 5)
	glowTop:SetPoint("TOPLEFT"); glowTop:SetPoint("TOPRIGHT"); glowTop:SetHeight(14); glowTop:SetBlendMode("ADD")
	local glowBot = glowHolder:CreateTexture(nil, "OVERLAY", nil, 5)
	glowBot:SetPoint("BOTTOMLEFT"); glowBot:SetPoint("BOTTOMRIGHT"); glowBot:SetHeight(14); glowBot:SetBlendMode("ADD")
	if glowTop.SetGradient and CreateColor then
		glowTop:SetColorTexture(1, 1, 1, 1); glowTop:SetGradient("VERTICAL", CreateColor(r, g, b, 0), CreateColor(r, g, b, 0.42))
		glowBot:SetColorTexture(1, 1, 1, 1); glowBot:SetGradient("VERTICAL", CreateColor(r, g, b, 0.42), CreateColor(r, g, b, 0))
	else
		glowTop:SetColorTexture(r, g, b, 0.22); glowBot:SetColorTexture(r, g, b, 0.22)
	end
	local glowAG = glowHolder:CreateAnimationGroup()
	local gIn = glowAG:CreateAnimation("Alpha")
	gIn:SetOrder(1); gIn:SetFromAlpha(0.96); gIn:SetToAlpha(0.30); gIn:SetDuration(0.55); gIn:SetSmoothing("OUT")

	-- Beat 3: Slow, continuous counter-gliding specular light along top & bottom rails (no breathing)
	local function MakeHeroGlide(pt, startX, travelX, startDelay)
		local gw = 140
		local f = CreateFrame("Frame", nil, hero)
		f:SetSize(gw, 2)
		f:SetPoint(pt, hero, pt, startX, 0)
		f:SetFrameLevel(heroLvl + 4)
		f:Hide()
		local hl = f:CreateTexture(nil, "OVERLAY", nil, 6)
		hl:SetPoint("TOPLEFT"); hl:SetPoint("BOTTOMLEFT"); hl:SetWidth(70); hl:SetBlendMode("ADD")
		local hr = f:CreateTexture(nil, "OVERLAY", nil, 6)
		hr:SetPoint("TOPRIGHT"); hr:SetPoint("BOTTOMRIGHT"); hr:SetWidth(70); hr:SetBlendMode("ADD")
		if hl.SetGradient and CreateColor then
			hl:SetColorTexture(1, 1, 1, 1); hl:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0), CreateColor(1, 0.97, 0.84, 0.72))
			hr:SetColorTexture(1, 1, 1, 1); hr:SetGradient("HORIZONTAL", CreateColor(1, 0.97, 0.84, 0.72), CreateColor(r, g, b, 0))
		else
			hl:SetColorTexture(1, 0.97, 0.84, 0.45); hr:SetColorTexture(1, 0.97, 0.84, 0.45)
		end
		local ag = f:CreateAnimationGroup()
		ag:SetLooping("REPEAT")
		local mv = ag:CreateAnimation("Translation")
		mv:SetOrder(1); mv:SetStartDelay(startDelay); mv:SetOffset(travelX, 0); mv:SetDuration(2.80); mv:SetSmoothing("NONE")
		local back = ag:CreateAnimation("Translation")
		back:SetOrder(2); back:SetStartDelay(0.45); back:SetOffset(-travelX, 0); back:SetDuration(0.01)
		return f, ag
	end
	local topGlide, topGlideAG = MakeHeroGlide("TOPLEFT", -140, heroW + 140, 0.70)
	local botGlide, botGlideAG = MakeHeroGlide("BOTTOMRIGHT", 140, -(heroW + 140), 0.90)

	local flashHolder = CreateFrame("Frame", nil, hero)
	flashHolder:SetAllPoints()
	flashHolder:SetFrameLevel(heroLvl + 3)
	flashHolder:Hide()
	local flashTex = flashHolder:CreateTexture(nil, "OVERLAY", nil, 5)
	flashTex:SetAllPoints()
	flashTex:SetBlendMode("ADD")
	if flashTex.SetGradient and CreateColor then
		flashTex:SetColorTexture(1, 1, 1, 1)
		flashTex:SetGradient("VERTICAL", CreateColor(r, g, b, 0.20), CreateColor(br, bgC, bb, 0.38))
	else
		flashTex:SetColorTexture(br, bgC, bb, 0.28)
	end
	local flashAG = flashHolder:CreateAnimationGroup()
	local fIn = flashAG:CreateAnimation("Alpha")
	fIn:SetOrder(1); fIn:SetFromAlpha(0.0); fIn:SetToAlpha(1.0); fIn:SetDuration(0.08); fIn:SetSmoothing("OUT")
	local fOut = flashAG:CreateAnimation("Alpha")
	fOut:SetOrder(2); fOut:SetFromAlpha(1.0); fOut:SetToAlpha(0.0); fOut:SetDuration(0.52); fOut:SetSmoothing("IN_OUT")
	flashAG:SetScript("OnFinished", function() flashHolder:Hide() end)

	local shine = CreateFrame("Frame", nil, hero)
	shine:SetSize(148, heroH + 8)
	shine:SetPoint("RIGHT", hero, "LEFT", -8, 0)
	shine:SetFrameLevel(heroLvl + 4)
	shine:Hide()
	local sL = shine:CreateTexture(nil, "OVERLAY", nil, 6)
	sL:SetPoint("TOPLEFT"); sL:SetPoint("BOTTOMLEFT"); sL:SetWidth(48); sL:SetBlendMode("ADD")
	local sC = shine:CreateTexture(nil, "OVERLAY", nil, 6)
	sC:SetPoint("TOPLEFT", sL, "TOPRIGHT"); sC:SetPoint("BOTTOMLEFT", sL, "BOTTOMRIGHT"); sC:SetWidth(52); sC:SetBlendMode("ADD")
	local sR = shine:CreateTexture(nil, "OVERLAY", nil, 6)
	sR:SetPoint("TOPLEFT", sC, "TOPRIGHT"); sR:SetPoint("BOTTOMLEFT", sC, "BOTTOMRIGHT"); sR:SetWidth(48); sR:SetBlendMode("ADD")
	local sHot = shine:CreateTexture(nil, "OVERLAY", nil, 7)
	sHot:SetPoint("TOP", sC, "TOP"); sHot:SetPoint("BOTTOM", sC, "BOTTOM"); sHot:SetWidth(14); sHot:SetBlendMode("ADD")
	sC:SetColorTexture(br, bgC, bb, 0.62)
	sHot:SetColorTexture(1, 0.98, 0.88, 0.42)
	if sL.SetGradient and CreateColor then
		sL:SetColorTexture(1, 1, 1, 1); sL:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0), CreateColor(br, bgC, bb, 0.42))
		sR:SetColorTexture(1, 1, 1, 1); sR:SetGradient("HORIZONTAL", CreateColor(br, bgC, bb, 0.42), CreateColor(r, g, b, 0))
	else
		sL:SetColorTexture(br, bgC, bb, 0.22); sR:SetColorTexture(br, bgC, bb, 0.22)
	end
	local travel = heroW + 174
	local shineAG = shine:CreateAnimationGroup()
	local shMove = shineAG:CreateAnimation("Translation")
	shMove:SetOrder(1); shMove:SetStartDelay(0.05); shMove:SetOffset(travel, 0); shMove:SetDuration(0.55); shMove:SetSmoothing("IN_OUT")
	local shFade = shineAG:CreateAnimation("Alpha")
	shFade:SetOrder(1); shFade:SetFromAlpha(0.98); shFade:SetToAlpha(0.0); shFade:SetStartDelay(0.36); shFade:SetDuration(0.24)
	shineAG:SetScript("OnFinished", function() shine:Hide() end)

	local function MakeHeroRail(pt, startX, travelX, delay)
		local rw = 120
		local f = CreateFrame("Frame", nil, hero)
		f:SetSize(rw, 2)
		f:SetPoint(pt, hero, pt, startX, 0)
		f:SetFrameLevel(heroLvl + 5)
		f:Hide()
		local hl = f:CreateTexture(nil, "OVERLAY", nil, 7)
		hl:SetPoint("TOPLEFT"); hl:SetPoint("BOTTOMLEFT"); hl:SetWidth(60); hl:SetBlendMode("ADD")
		local hr = f:CreateTexture(nil, "OVERLAY", nil, 7)
		hr:SetPoint("TOPRIGHT"); hr:SetPoint("BOTTOMRIGHT"); hr:SetWidth(60); hr:SetBlendMode("ADD")
		if hl.SetGradient and CreateColor then
			hl:SetColorTexture(1, 1, 1, 1); hl:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0), CreateColor(1, 0.98, 0.88, 0.95))
			hr:SetColorTexture(1, 1, 1, 1); hr:SetGradient("HORIZONTAL", CreateColor(1, 0.98, 0.88, 0.95), CreateColor(r, g, b, 0))
		else
			hl:SetColorTexture(1, 0.98, 0.88, 0.6); hr:SetColorTexture(1, 0.98, 0.88, 0.6)
		end
		local ag = f:CreateAnimationGroup()
		local mv = ag:CreateAnimation("Translation")
		mv:SetOrder(1); mv:SetStartDelay(delay); mv:SetOffset(travelX, 0); mv:SetDuration(0.58); mv:SetSmoothing("IN_OUT")
		local al = ag:CreateAnimation("Alpha")
		al:SetOrder(1); al:SetStartDelay(delay + 0.32); al:SetFromAlpha(1.0); al:SetToAlpha(0.0); al:SetDuration(0.26)
		ag:SetScript("OnFinished", function() f:Hide() end)
		return f, ag
	end
	local topRail, topRailAG = MakeHeroRail("TOPLEFT", -120, heroW + 120, 0.04)
	local botRail, botRailAG = MakeHeroRail("BOTTOMRIGHT", 120, -(heroW + 120), 0.08)

	local function PlayHeroToast()
		glowHolder:Show(); glowAG:Stop(); glowAG:Play()
		flashHolder:Show(); flashAG:Stop(); flashAG:Play()
		shine:Show(); shineAG:Stop(); shineAG:Play()
		topRail:Show(); topRailAG:Stop(); topRailAG:Play()
		botRail:Show(); botRailAG:Stop(); botRailAG:Play()
		topGlide:Show(); topGlideAG:Stop(); topGlideAG:Play()
		botGlide:Show(); botGlideAG:Stop(); botGlideAG:Play()
		logoPopAG:Stop(); logoPopAG:Play()
	end
	local function StopHeroToast()
		glowAG:Stop(); glowHolder:Hide()
		flashAG:Stop(); flashHolder:Hide()
		shineAG:Stop(); shine:Hide()
		topRailAG:Stop(); topRail:Hide()
		botRailAG:Stop(); botRail:Hide()
		topGlideAG:Stop(); topGlide:Hide()
		botGlideAG:Stop(); botGlide:Hide()
		logoPopAG:Stop()
	end
	hero:SetScript("OnEnter", PlayHeroToast)
	hero:SetScript("OnLeave", StopHeroToast)
	hero:HookScript("OnHide", StopHeroToast)
	hero.titleText = hTitle
	hero.toastAnim = {
		glowAG = glowAG, flashAG = flashAG, shineAG = shineAG,
		topRailAG = topRailAG, botRailAG = botRailAG, topGlideAG = topGlideAG, botGlideAG = botGlideAG,
		play = PlayHeroToast, stop = StopHeroToast,
	}
	O.aboutHero = hero

	page.y[1] = -126
	page.y[2] = -126

	page:Column(1)
	page:Header("Watch Stinkie Live")
	page:Note("Catch Stinkie live on Twitch for rated PvP, Mythic+, raids, live UI tinkering, and viewer Q&A.", 48)
	page:Button("Twitch — twitch.tv/smellystinkie", function() ShowLink("Twitch", "https://twitch.tv/smellystinkie") end, 250)

	page:Header("YouTube Video Guides")
	page:Note("Subscribe on YouTube for in-depth WoW class & gameplay guides, UI walkthroughs, and patch breakdowns.", 48)
	page:Button("YouTube — @SmellyStinkie", function() ShowLink("YouTube", "https://www.youtube.com/@SmellyStinkie") end, 250)

	page:Column(2)
	page:Header("Community & Website")
	page:Note("Have a question, bug report, or feature idea? Hang out in #stinkie-ui on Discord or check the website.", 48)
	page:Button("Website — smellystinkie.com", function() ShowLink("Website", "https://www.smellystinkie.com") end, 250)
	page:Button("Discord — #stinkie-ui", function() ShowLink("Discord", "https://discord.gg/abb8n4T3rc") end, 250)

	page:Header("Need Help?")
	page:Button("Support report (/stinkie report)", function() if ns.Report then ns.Report.Show() else ns.NeedsRestart() end end, 250)
	page:Note("Copies a clean block with your version, client, enabled modules, and recent errors (no character names).", 48)
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
-- Top-level pages; an entry with children opens a group in the list.
-- The same four groups as the Modules screen (plus General and Nameplates), so a module and its
-- page are found in the same place.
local pages = {
	{ "General", BuildGeneralPage },
	{ "Unit Frames", children = {
		{ "Player", function(p) BuildUnitPage(p, "player") end },
		{ "Target", function(p) BuildUnitPage(p, "target") end },
		{ "Target of Target", function(p) BuildUnitPage(p, "targettarget") end },
		{ "Focus", function(p) BuildUnitPage(p, "focus") end },
		{ "Pet", function(p) BuildUnitPage(p, "pet") end },
		{ "Party", BuildPartyPage },
		{ "Party Targets", BuildPartyTargetsPage },
		{ "Raid Frames", BuildRaidPage },
		{ "Boss Frames", BuildBossPage },
		{ "Castbars", BuildCastbarPage },
		{ "Class Resource", BuildClassPowerPage },
	} },
	{ "Nameplates", children = {
		{ "General", BuildPlateGeneralPage },
		{ "Enemy", BuildPlateEnemyPage },
		{ "Friendly", BuildPlateFriendlyPage },
		{ "Target", BuildPlateTargetPage },
		{ "Icons", BuildPlateIconsPage },
		{ "Auras & Units", BuildPlateAurasPage },
	} },
	{ "PvP", children = {
		{ "Arena Frames", BuildArenaPage },
		{ "PvP Assist", BuildArenaAssistPage },
		{ "Battleground Frames", BuildBGPage },
		{ "BG Score", BuildBGScorePage },
		{ "BG Timers", BuildBGTimersPage },
		{ "Blitz Map", BuildBlitzMapPage },
		{ "Queue Time & MMR", BuildQueueInfoPage },
	} },
	{ "PvE", children = {
		{ "Mythic+", BuildMythicPlusPage },
		{ "Battle Res", BuildBattleResPage },
		{ "Utility Bar", BuildUtilityBarPage },
		{ "Boss Warnings", BuildBossWarningsPage },
	} },
	{ "History", BuildMatchHistoryPage },
	{ "Interface", children = {
		{ "Action Bars", BuildActionBarPage },
		{ "Cooldowns", BuildCooldownPage },
		{ "Chat", BuildChatPage },
		{ "Minimap", BuildMinimapPage },
		{ "Buff Frame", BuildBuffsPage },
		{ "Tooltip", BuildTooltipPage },
		{ "Objectives", BuildObjectivesPage },
		{ "Character Sheet", BuildCharacterPage },
		{ "Damage Meter", BuildDamageMeterPage },
		{ "Damage Numbers", BuildDamageTextPage },
		{ "Window Skins", BuildSkinsPage },
	} },
	{ "Quality of Life", children = {
		{ "Combat Indicator", BuildCombatPage },
		{ "GCD History & APM", BuildMiscPage },
		{ "Automation", BuildAutomationPage },
		{ "Reminders", BuildRemindersPage },
		{ "Talent Loadouts", BuildTalentsPage },
		{ "Quest Marker", BuildQuestMarkerPage },
		{ "Cursor", BuildCursorPage },
		{ "Error Catcher", BuildErrorsPage },
		{ "Combat Logging", BuildCombatLogPage },
		{ "Window Mover", BuildWindowMoverPage },
	} },
}

local HEADER_H, WIN_H = 92, 700
local NAV_STEP, NAV_CHILD_STEP = 20, 18 -- search box + 6 entries + the largest open group (11) fit the 588px column

local function CreateWindow()
	local w = CreateFrame("Frame", "StinkieUIOptions", UIParent)
	w:SetSize(820, WIN_H)
	w:SetPoint("CENTER")
	w:SetFrameStrata("DIALOG")
	w:SetClampedToScreen(true)
	w:EnableMouse(true)
	w:SetMovable(true)
	w:RegisterForDrag("LeftButton")
	w:SetScript("OnDragStart", w.StartMoving)
	w:SetScript("OnDragStop", w.StopMovingOrSizing)
	w:SetScript("OnHide", function() if popup then popup:Hide() end end)
	local th = ns.Theme and ns.Theme() or nil
	local pbg = (th and th.panelBg) or { 0.055, 0.050, 0.035, 0.97 }
	local hbg = (th and th.headerBg) or { BRAND.plumDark[1], BRAND.plumDark[2], BRAND.plumDark[3], 1 }
	local hln = (th and th.headerLine) or { BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 1 }
	Flat(w, pbg[1], pbg[2], pbg[3], pbg[4] or 0.97)
	ns.CreateBackdrop(w, 0)
	local hasSpec = false
	for _, nm in ipairs(UISpecialFrames) do if nm == "StinkieUIOptions" then hasSpec = true; break end end
	if not hasSpec then table.insert(UISpecialFrames, "StinkieUIOptions") end

	-- header band styled by active theme (flat plum in Stinkie Flat)
	local band = CreateFrame("Frame", nil, w)
	band:SetPoint("TOPLEFT"); band:SetPoint("TOPRIGHT"); band:SetHeight(HEADER_H)
	Flat(band, hbg[1], hbg[2], hbg[3], hbg[4] or 1, "BACKGROUND")
	if th and th.borderStyle == "curved" then
		local hGloss = band:CreateTexture(nil, "BACKGROUND", nil, 2)
		hGloss:SetPoint("TOPLEFT"); hGloss:SetPoint("TOPRIGHT"); hGloss:SetHeight(math.floor(HEADER_H * 0.5))
		if hGloss.SetGradient and CreateColor then
			hGloss:SetColorTexture(1, 1, 1, 1)
			hGloss:SetGradient("VERTICAL", CreateColor(hln[1], hln[2], hln[3], 0), CreateColor(hln[1], hln[2], hln[3], 0.16))
		else
			hGloss:SetColorTexture(hln[1], hln[2], hln[3], 0.08)
		end
	end
	local line = band:CreateTexture(nil, "ARTWORK")
	line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(2)
	line:SetColorTexture(hln[1], hln[2], hln[3], hln[4] or 1)
	local logo = band:CreateTexture(nil, "ARTWORK")
	logo:SetSize(HEADER_H - 12, HEADER_H - 12)
	logo:SetPoint("LEFT", 10, -1)
	logo:SetTexture(ns.MEDIA.logo, "CLAMP", "CLAMP", "TRILINEAR")
	local cream, hex = BRAND.cream, ns.ACCENT_HEX
	local title = Label(band, "STINKIE |cff" .. hex .. "UI|r", 26, { cream[1], cream[2], cream[3] })
	title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 14, -10)
	local sub = Label(band, "v" .. ns.version .. "  ·  |cff" .. hex .. "twitch.tv/smellystinkie|r  ·  |cff" .. hex .. "www.smellystinkie.com|r", 13, { 0.78, 0.66, 0.70 })
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -6)
	w.title, w.subtitle = title, sub

	local btnLevel = (band:GetFrameLevel() or 1) + 4
	local close = FlatButton(w, "x", 22, function() w:Hide() end)
	close:SetPoint("TOPRIGHT", -12, -12)
	close:SetFrameLevel(btnLevel)
	w.closeButton = close

	-- outlined: it opens a panel rather than changing a setting
	local modules = FlatButton(w, "Modules", 100, function() O.OpenModules("list") end)
	modules:SetPoint("RIGHT", close, "LEFT", -8, 0)
	modules:SetFrameLevel(btnLevel)
	modules.bg:SetColorTexture(0, 0, 0, 0)
	ns.SetBorderColor(modules, ACCENT[1], ACCENT[2], ACCENT[3], 1)
	modules.text:SetTextColor(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3])
	modules:SetScript("OnLeave", function(self) self.bg:SetColorTexture(0, 0, 0, 0) end)
	O.modulesButton = modules

	local preview, revertPreview, reload
	local function SyncPreviewButton()
		if not preview then return end
		if ns.previewMode then
			preview.text:SetText("Exit Preview")
			preview.bg:SetColorTexture(ACCENT[1] * 0.45, ACCENT[2] * 0.45, ACCENT[3] * 0.45, 1)
		else
			preview.text:SetText("Preview")
			preview.bg:SetColorTexture(0, 0, 0, 0)
		end
		if revertPreview then revertPreview:SetShown(ns.previewMode and true or false) end
		if reload then
			reload:ClearAllPoints()
			reload:SetPoint("RIGHT", (ns.previewMode and revertPreview) or preview, "LEFT", -8, 0)
		end
	end
	preview = FlatButton(w, "Preview", 104, function()
		ns:SetPreviewMode(not ns.previewMode)
		SyncPreviewButton()
	end)
	preview:SetPoint("RIGHT", modules, "LEFT", -8, 0)
	preview:SetFrameLevel(btnLevel)
	preview.bg:SetColorTexture(0, 0, 0, 0)
	ns.SetBorderColor(preview, ACCENT[1], ACCENT[2], ACCENT[3], 1)
	preview.text:SetTextColor(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3])
	preview:SetScript("OnLeave", function() SyncPreviewButton() end)

	revertPreview = FlatButton(w, "Revert", 70, function()
		ns:RevertPreview()
		SyncPreviewButton()
	end)
	revertPreview:SetPoint("RIGHT", preview, "LEFT", -8, 0)
	revertPreview:SetFrameLevel(btnLevel)
	revertPreview.bg:SetColorTexture(0.36, 0.13, 0.12, 1)
	ns.SetBorderColor(revertPreview, 0.85, 0.30, 0.25, 1)
	revertPreview.text:SetTextColor(BRAND.cream[1], BRAND.cream[2], BRAND.cream[3])
	revertPreview:SetScript("OnLeave", function(self) self.bg:SetColorTexture(0.36, 0.13, 0.12, 1) end)
	revertPreview:Hide()
	O.revertPreviewButton = revertPreview

	reload = FlatButton(w, "Reload", 76, function() ns.Reload() end)
	reload:SetPoint("RIGHT", preview, "LEFT", -8, 0)
	reload:SetFrameLevel(btnLevel)
	reload:SetScript("OnEnter", function(self)
		if not needsReload then
			self.bg:SetColorTexture(BRAND.plum[1] * 0.6, BRAND.plum[2] * 0.6, BRAND.plum[3] * 0.6, 1)
		end
	end)
	reload:SetScript("OnLeave", function() SyncReloadButton() end)
	O.reloadButton = reload
	SyncReloadButton()
	O.SyncPreviewButton = SyncPreviewButton
	SyncPreviewButton()
	if not O.lockHooked then
		O.lockHooked = true
		table.insert(ns.lockCallbacks, function() if O.SyncPreviewButton then O.SyncPreviewButton() end end)
	end
	O.previewButton = preview

	local nav = CreateFrame("Frame", nil, w)
	nav:SetPoint("TOPLEFT", 10, -(HEADER_H + 10))
	nav:SetPoint("BOTTOMLEFT", 10, 10)
	nav:SetWidth(150)
	Flat(nav, 0.08, 0.07, 0.05, 1)

	local jumpBar = CreateFrame("Frame", nil, w)
	jumpBar:SetPoint("TOPLEFT", nav, "TOPRIGHT", 10, 0)
	jumpBar:SetPoint("TOPRIGHT", w, "TOPRIGHT", -14, -(HEADER_H + 10))
	jumpBar:SetHeight(24)
	Flat(jumpBar, 0.08, 0.07, 0.05, 0.95)
	jumpBar.pills = {}
	jumpBar:Hide()
	w.jumpBar = jumpBar

	local scroll = CreateFrame("ScrollFrame", nil, w)
	scroll:SetPoint("TOPLEFT", nav, "TOPRIGHT", 10, 0)
	scroll:SetPoint("BOTTOMRIGHT", -18, 10)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local max = math.max(0, (self:GetScrollChild() and self:GetScrollChild():GetHeight() or 0) - self:GetHeight())
		self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - delta * 40)))
	end)
	local track = CreateFrame("Button", nil, w)
	track:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 3, 0)
	track:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 3, 0)
	track:SetWidth(10)
	local trackBg = track:CreateTexture(nil, "BACKGROUND")
	trackBg:SetAllPoints()
	trackBg:SetColorTexture(1, 1, 1, 0.05)
	local thumb = track:CreateTexture(nil, "ARTWORK")
	thumb:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.7)
	thumb:SetWidth(6)
	local function SeekScroll()
		local child = scroll:GetScrollChild()
		local total = child and child:GetHeight() or 1
		local view = scroll:GetHeight()
		local max = math.max(0, total - view)
		if max <= 0 then return end
		local _, cy = GetCursorPosition()
		local scale = track:GetEffectiveScale()
		local top, h = track:GetTop(), track:GetHeight()
		if not (top and h and h > 0 and scale and scale > 0) then return end
		local frac = math.max(0, math.min(1, (top - cy / scale) / h))
		scroll:SetVerticalScroll(frac * max)
	end
	track:SetScript("OnMouseDown", function(self)
		SeekScroll()
		self:SetScript("OnUpdate", SeekScroll)
	end)
	track:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
	track:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
	w.scrollTrack = track
	local lastScroll, lastTotal, lastView
	local function SyncThumb()
		local child = scroll:GetScrollChild()
		local total = child and child:GetHeight() or 1
		local view = scroll:GetHeight() or 0
		local cur = scroll:GetVerticalScroll() or 0
		if cur == lastScroll and total == lastTotal and view == lastView then return end
		lastScroll, lastTotal, lastView = cur, total, view
		if total <= view + 1 then track:Hide() return end
		track:Show()
		local h = math.max(24, view * view / total)
		local y = (view - h) * (cur / (total - view))
		thumb:SetHeight(h)
		thumb:ClearAllPoints()
		thumb:SetPoint("TOP", track, "TOP", 0, -y)
	end
	scroll:SetScript("OnVerticalScroll", SyncThumb)
	scroll:SetScript("OnScrollRangeChanged", SyncThumb)
	scroll:SetScript("OnSizeChanged", SyncThumb)
	scroll:SetScript("OnShow", function() lastScroll = nil; SyncThumb() end)

	-- brief accent flash over a searched option or jumped-to section header
	local flash = CreateFrame("Frame", nil, w)
	flash:SetFrameStrata("DIALOG")
	local flashBg = flash:CreateTexture(nil, "BACKGROUND")
	flashBg:SetAllPoints()
	flashBg:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.28)
	ns.CreateBackdrop(flash, 0)
	ns.SetBorderColor(flash, ACCENT[1], ACCENT[2], ACCENT[3], 0.9)
	flash:Hide()
	local flashElapsed = 0
	flash:SetScript("OnUpdate", function(self, dt)
		flashElapsed = flashElapsed + dt
		if flashElapsed >= 1.4 then self:Hide() return end
		self:SetAlpha(1 - flashElapsed / 1.4)
	end)
	local function FlashRegion(page, region)
		if not (page and region) then return end
		local target = region
		local parent = region.GetParent and region:GetParent()
		if parent and parent ~= page and parent.GetParent and parent:GetParent() == page then
			target = parent
		end
		flash:SetParent(page)
		flash:SetFrameLevel((page:GetFrameLevel() or 1) + 20)
		flash:ClearAllPoints()
		flash:SetPoint("TOPLEFT", target, "TOPLEFT", -4, 4)
		flash:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 4, -4)
		flashElapsed = 0
		flash:SetAlpha(1)
		flash:Show()
	end
	O.FlashRegion = FlashRegion

	local function UpdateJumpBar(page)
		local headers = page and page.headers or {}
		local tall = page and page:GetHeight() > (WIN_H - HEADER_H - 20)
		if not tall or #headers < 4 then
			jumpBar:Hide()
			scroll:ClearAllPoints()
			scroll:SetPoint("TOPLEFT", nav, "TOPRIGHT", 10, 0)
			scroll:SetPoint("BOTTOMRIGHT", -18, 10)
			return
		end
		local maxW = 626
		local x, row = 4, 0
		local shown = 0
		for idx, h in ipairs(headers) do
			local pill = jumpBar.pills[idx]
			if not pill then
				pill = FlatButton(jumpBar, "", 60, function(self)
					local p, th = self.targetPage, self.targetHeader
					if not (p and th) then return end
					local max = math.max(0, p:GetHeight() - scroll:GetHeight())
					scroll:SetVerticalScroll(math.max(0, math.min(max, th.y - 8)))
					FlashRegion(p, th.region)
				end)
				pill:SetHeight(18)
				ns.SetFont(pill.text, 11)
				jumpBar.pills[idx] = pill
			end
			pill.targetPage = page
			pill.targetHeader = h
			pill.text:SetText(h.text)
			local tw = pill.text.GetStringWidth and pill.text:GetStringWidth() or (#h.text * 6)
			local pw = math.min(180, math.max(44, math.floor(tw + 14)))
			if x + pw > maxW and x > 4 then
				row = row + 1
				x = 4
			end
			pill:SetWidth(pw)
			pill:ClearAllPoints()
			pill:SetPoint("TOPLEFT", jumpBar, "TOPLEFT", x, -3 - row * 21)
			pill:Show()
			x = x + pw + 4
			shown = idx
		end
		for idx = shown + 1, #jumpBar.pills do jumpBar.pills[idx]:Hide() end
		local barH = (row + 1) * 21 + 4
		jumpBar:SetHeight(barH)
		jumpBar:Show()
		scroll:ClearAllPoints()
		scroll:SetPoint("TOPLEFT", jumpBar, "BOTTOMLEFT", 0, -4)
		scroll:SetPoint("BOTTOMRIGHT", -18, 10)
	end

	-- every leaf page gets an index; groups open in place when clicked
	local leaves = {}
	local top = {} -- { button, def, leafIndex | children = { { button, leafIndex } } }
	local built, current, openGroup = {}, nil, nil
	local aboutLeaf, aboutBtn, aboutRule
	local Layout
	-- Maps leaf page names to their resettable ns.db section path(s)
	local PAGE_RESET = {
		["Unit Frames > Player"] = { "units", "player" },
		["Unit Frames > Target"] = { "units", "target" },
		["Unit Frames > Target of Target"] = { "units", "targettarget" },
		["Unit Frames > Focus"] = { "units", "focus" },
		["Unit Frames > Pet"] = { "units", "pet" },
		["Unit Frames > Party"] = { "party" },
		["Unit Frames > Party Targets"] = { "partyTargets" },
		["Unit Frames > Raid Frames"] = { "raid" },
		["Unit Frames > Boss Frames"] = { "bossFrames" },
		["Unit Frames > Castbars"] = { { "units", "player", "castbar" }, { "units", "target", "castbar" }, { "units", "focus", "castbar" }, { "swingTimers" } },
		["Unit Frames > Class Resource"] = { "classPower" },
		["Nameplates > General"] = { "nameplates" },
		["Nameplates > Enemy"] = { "nameplates" },
		["Nameplates > Friendly"] = { "nameplates" },
		["Nameplates > Target"] = { "nameplates" },
		["Nameplates > Icons"] = { "nameplates" },
		["Nameplates > Auras & Units"] = { "nameplates" },
		["PvP > Arena Frames"] = { "arena" },
		["PvP > PvP Assist"] = { "arenaAssist" },
		["PvP > Battleground Frames"] = { { "bgEnemies" }, { "bgAllies" } },
		["PvP > BG Score"] = { { "bgWidgets" }, { "flagCap" } },
		["PvP > BG Timers"] = { "bgTimers" },
		["PvP > Blitz Map"] = { "blitzMap" },
		["PvP > Queue Time & MMR"] = { "queueInfo" },
		["PvE > Mythic+"] = { { "misc", "mplusTeleport" }, { "misc", "mplusTimer" }, { "misc", "auto", "autoKeystone" }, { "misc", "auto", "keysResponder" } },
		["PvE > Battle Res"] = { { "misc", "battleRes" } },
		["PvE > Utility Bar"] = { { "misc", "utilityBar" } },
		["PvE > Boss Warnings"] = { "bossWarnings" },
		["History"] = { "matchHistory" },
		["Interface > Action Bars"] = { "actionBars" },
		["Interface > Cooldowns"] = { "cooldowns" },
		["Interface > Chat"] = { "chat" },
		["Interface > Minimap"] = { { "minimap" }, { "minimapButton" } },
		["Interface > Buff Frame"] = { "buffs" },
		["Interface > Tooltip"] = { "tooltip" },
		["Interface > Objectives"] = { "objectives" },
		["Interface > Character Sheet"] = { "character" },
		["Interface > Damage Meter"] = { "damageMeter" },
		["Interface > Damage Numbers"] = { "damageText" },
		["Interface > Window Skins"] = { "skins" },
		["Quality of Life > Combat Indicator"] = { "combat" },
		["Quality of Life > GCD History & APM"] = { { "misc", "gcd" }, { "misc", "apm" } },
		["Quality of Life > Automation"] = { { "misc", "decor" }, { "misc", "quickBuy" }, { "misc", "auto" } },
		["Quality of Life > Reminders"] = { { "misc", "reminders" } },
		["Quality of Life > Quest Marker"] = { { "misc", "questArrow" } },
		["Quality of Life > Cursor"] = { "cursor" },
		["Quality of Life > Error Catcher"] = { "errors" },
		["Quality of Life > Combat Logging"] = { "combatLog" },
		["Quality of Life > Window Mover"] = { "windowMover" },
	}

	local function AddResetFooter(page, leaf)
		local paths = PAGE_RESET[leaf.name]
		if not paths then return end
		local bottomY = math.min(page.y[1], page.y[2]) - 16
		local rule = page:CreateTexture(nil, "ARTWORK")
		rule:SetColorTexture(1, 1, 1, 0.10)
		rule:SetHeight(1)
		rule:SetWidth(COL_W * 2 - 40)
		rule:SetPoint("TOPLEFT", 16, bottomY)
		local btn = FlatButton(page, "Reset this Page to Defaults", 214, function()
			ns.ShowDialog("RESET_PAGE", leaf.name, nil, {
				label = leaf.name,
				paths = paths,
				sync = function()
					if page.SyncAll then page:SyncAll() end
				end,
			})
		end)
		btn:SetHeight(24)
		btn:SetPoint("TOPLEFT", 16, bottomY - 12)
		ns.SetBorderColor(btn, 0.65, 0.28, 0.24, 0.85)
		page:SetHeight(math.max(page:GetHeight(), -(bottomY - 52)))
		page.resetButton = btn
	end

	local function SelectPage(i)
		current = i
		flash:Hide()
		for _, p in pairs(built) do p:Hide() end
		if not built[i] then
			local page = NewPage(scroll)
			leaves[i].build(page)
			AddResetFooter(page, leaves[i])
			built[i] = page
		end
		UpdateJumpBar(built[i])
		scroll:SetScrollChild(built[i])
		scroll:SetVerticalScroll(0)
		built[i]:Show()
		if popup then popup:Hide() end
		openGroup = leaves[i].group or openGroup
		if leaves[i].group == nil then openGroup = nil end
		O.resetPageButton = built[i].resetButton
		Layout()
	end
	O.SelectPageByName = function(name)
		for idx, lf in ipairs(leaves) do
			if lf.name == name then
				if lf.group then lf.group.lastLeaf = idx end
				SelectPage(idx)
				return true
			end
		end
		return false
	end
	O.SyncCurrentPage = function()
		if w and w:IsShown() and current and built[current] and built[current].SyncAll then
			built[current]:SyncAll()
		end
	end
	function Layout()
		local y = -30 -- under the search box
		local searching = O.searchActive
		for _, t in ipairs(top) do
			t.button:SetShown(not searching)
			t.button:ClearAllPoints()
			t.button:SetPoint("TOPLEFT", 4, y)
			y = y - NAV_STEP
			if t.children then
				local open = (openGroup == t)
				local selected = false
				for _, c in ipairs(t.children) do
					c.button:SetShown(open and not searching)
					if open then
						c.button:ClearAllPoints()
						c.button:SetPoint("TOPLEFT", 16, y + 1)
						y = y - NAV_CHILD_STEP
					end
					c.button:SetSelected(current == c.leaf)
					if current == c.leaf then selected = true end
				end
				t.button.arrow:SetText(open and "-" or "+")
				t.button:SetSelected(selected and not open)
			else
				t.button:SetSelected(current == t.leaf)
			end
		end
		if aboutBtn then
			aboutBtn:SetShown(not searching)
			aboutBtn:SetSelected(current == aboutLeaf)
		end
		if aboutRule then aboutRule:SetShown(not searching) end
	end
	-- pages of a module that isn't loaded get the "this module is off" banner
	local function WithBanner(build, mod)
		if not mod then return build end
		return function(page)
			build(page)
			O.AddModuleBanner(page, mod.id)
		end
	end
	for _, def in ipairs(pages) do
		local t = { def = def }
		if def.children then
			t.children = {}
			t.button = FlatButton(nav, def[1], 142, function()
				if openGroup == t then
					openGroup = nil
					Layout()
				else
					openGroup = t
					local pick = t.lastLeaf or t.children[1].leaf
					SelectPage(pick)
				end
			end)
			t.button.arrow = Label(t.button, "+", 13, { 0.6, 0.6, 0.65 })
			t.button.arrow:SetPoint("RIGHT", -8, 0)
			for _, cdef in ipairs(def.children) do
				-- a group that is one module (Nameplates) owns all its pages
				local mod = ns.Modules.byPage[def[1]] or ns.Modules.byPage[cdef[1]]
				leaves[#leaves + 1] = { build = WithBanner(cdef[2], mod), group = t, name = def[1] .. " > " .. cdef[1] }
				local leaf = #leaves
				local c = { leaf = leaf }
				c.button = FlatButton(nav, cdef[1], 130, function() t.lastLeaf = leaf; SelectPage(leaf) end)
				c.button:SetHeight(17)
				c.button.text:ClearAllPoints()
				c.button.text:SetPoint("LEFT", 10, 0)
				ns.SetFont(c.button.text, 12)
				c.button:Hide()
				table.insert(t.children, c)
			end
		else
			leaves[#leaves + 1] = { build = WithBanner(def[2], ns.Modules.byPage[def[1]]), name = def[1] }
			t.leaf = #leaves
			t.button = FlatButton(nav, def[1], 142, function() SelectPage(t.leaf) end)
		end
		t.button:SetHeight(19)
		t.button.text:ClearAllPoints()
		t.button.text:SetPoint("LEFT", 10, 0)
		table.insert(top, t)
	end

	-- About button pinned to the bottom of the left sidebar
	aboutRule = nav:CreateTexture(nil, "ARTWORK")
	aboutRule:SetPoint("BOTTOMLEFT", 8, 30)
	aboutRule:SetPoint("BOTTOMRIGHT", -8, 30)
	aboutRule:SetHeight(1)
	aboutRule:SetColorTexture(1, 1, 1, 0.10)
	leaves[#leaves + 1] = { build = BuildAboutPage, name = "About" }
	aboutLeaf = #leaves
	aboutBtn = FlatButton(nav, "About", 142, function() SelectPage(aboutLeaf) end)
	aboutBtn:SetHeight(20)
	aboutBtn:SetPoint("BOTTOMLEFT", 4, 6)
	aboutBtn.text:ClearAllPoints()
	aboutBtn.text:SetPoint("LEFT", 10, 0)
	O.aboutButton = aboutBtn
	-- search: every option label on every page; results replace the menu while typing
	local search = EditBox(nav, 142)
	search:SetPoint("TOPLEFT", 4, -4)
	search:SetJustifyH("LEFT")
	ns.SetBorderColor(search, ACCENT[1], ACCENT[2], ACCENT[3], 0.8)
	local hint = Label(search, "Search all options...", 12, { 0.6, 0.6, 0.6 })
	hint:SetPoint("LEFT", 6, 0)
	local results = {}
	local function Texts(frame, out, depth)
		for _, r in ipairs({ frame:GetRegions() }) do
			if r:IsObjectType("FontString") and r:IsShown() then
				local t = r:GetText()
				if type(t) == "string" and t ~= "" then out[#out + 1] = { text = t, region = r } end
			end
		end
		if depth < 3 then for _, ch in ipairs({ frame:GetChildren() }) do Texts(ch, out, depth + 1) end end
	end
	local function Index()
		if O.searchIndex then return O.searchIndex end
		local idx = {}
		for i, leaf in ipairs(leaves) do
			if not built[i] then
				local page = NewPage(scroll)
				-- one page failing to build must not stop the search
				local ok, err = pcall(leaf.build, page)
				if not ok then ns.Error(err) end
				AddResetFooter(page, leaf)
				built[i] = page
			end
			local list = {}
			pcall(Texts, built[i], list, 0)
			for _, e in ipairs(list) do
				-- strip color codes so "|cff..x|r" style labels match plain text
				local plain = e.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
				idx[#idx + 1] = { leaf = i, text = plain, lower = plain:lower(), region = e.region }
			end
			idx[#idx + 1] = { leaf = i, text = leaf.name, lower = leaf.name:lower(), page = true }
		end
		O.searchIndex = idx
		return idx
	end
	local function GoTo(hit)
		SelectPage(hit.leaf)
		local page = built[hit.leaf]
		if hit.region and page:GetTop() and hit.region:GetTop() then
			local y = page:GetTop() - hit.region:GetTop() - 40
			local max = math.max(0, page:GetHeight() - scroll:GetHeight())
			scroll:SetVerticalScroll(math.max(0, math.min(max, y)))
		end
		if hit.region then FlashRegion(page, hit.region) end
	end
	local function ShowResults(q)
		local hits, seen = {}, {}
		if q ~= "" then
			for _, e in ipairs(Index()) do
				if #hits >= 26 then break end
				local key = e.leaf .. ":" .. e.lower
				if e.lower:find(q, 1, true) and not seen[key] then
					seen[key] = true
					hits[#hits + 1] = e
				end
			end
		end
		for i = 1, math.max(#hits, #results) do
			local b = results[i]
			if not b and hits[i] then
				b = FlatButton(nav, "", 142, function(self) if self.hit then GoTo(self.hit) end end)
				b:SetHeight(20)
				b.text:ClearAllPoints()
				b.text:SetPoint("LEFT", 6, 0)
				b.text:SetPoint("RIGHT", -4, 0)
				b.text:SetJustifyH("LEFT")
				b.text:SetWordWrap(false)
				ns.SetFont(b.text, 11)
				results[i] = b
			end
			if b then
				local h = hits[i]
				b.hit = h
				if h then
					local where = leaves[h.leaf].name:match("([^>]+)$"):gsub("^%s+", "")
					b.text:SetText(h.page and ("|cff" .. ns.ACCENT_HEX .. h.text .. "|r") or (h.text .. "  |cff8a8a8a" .. where .. "|r"))
					b:ClearAllPoints()
					b:SetPoint("TOPLEFT", 4, -30 - (i - 1) * 21)
					b:Show()
				else
					b:Hide()
				end
			end
		end
		if O.searchEmpty == nil then
			O.searchEmpty = Label(nav, "No match", 12, { 0.6, 0.6, 0.6 })
			O.searchEmpty:SetPoint("TOPLEFT", 10, -34)
		end
		O.searchEmpty:SetShown(q ~= "" and #hits == 0)
	end
	search:SetScript("OnMouseDown", function(self) self:SetFocus() end)
	search:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
		if results[1] and results[1]:IsShown() and results[1].hit then GoTo(results[1].hit) end
	end)
	search:SetScript("OnTextChanged", function(self)
		local q = strtrim(self:GetText() or ""):lower()
		hint:SetShown(q == "")
		O.searchActive = q ~= ""
		ShowResults(q)
		Layout()
	end)
	O.search = search

	scroll:SetSize(820 - 150 - 44, WIN_H - HEADER_H - 20)
	SelectPage(1)
	w:Hide()
	return w
end

function ns:ToggleOptions()
	if not O.window then O.window = CreateWindow() end
	O.window:SetShown(not O.window:IsShown())
end

function ns.OpenOptionsPage(pageName)
	if not O.window then O.window = CreateWindow() end
	O.window:Show()
	if pageName and O.SelectPageByName then O.SelectPageByName(pageName) end
end

-- Entry in the Blizzard settings panel that opens the window.
function O:Init()
	if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
	local panel = CreateFrame("Frame")
	O.gamePanel = panel
	local function leave()
		if SettingsPanel and SettingsPanel:IsShown() and not InCombatLockdown() then HideUIPanel(SettingsPanel) end
	end
	local logo = panel:CreateTexture(nil, "ARTWORK")
	logo:SetSize(128, 128)
	logo:SetPoint("TOPLEFT", 16, -16)
	logo:SetTexture(ns.MEDIA.logo, "CLAMP", "CLAMP", "TRILINEAR")

	local title = Label(panel, "Stinkie UI", 26, { ACCENT[1], ACCENT[2], ACCENT[3] })
	title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 18, -14)
	local tagline = Label(panel, "A modular, all-in-one interface for Mythic+, Raids, and PvP.  Version " .. tostring(ns.version), 14, { 0.86, 0.84, 0.76 })
	tagline:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	panel.tagline = tagline

	-- the way in, in the accent color so it can't be missed
	local btn = FlatButton(panel, "Open Stinkie UI options", 250, function()
		leave()
		if not O.window or not O.window:IsShown() then ns:ToggleOptions() end
	end)
	btn:SetHeight(34)
	ns.SetFont(btn.text, 15)
	btn.text:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
	ns.SetBorderColor(btn, ACCENT[1], ACCENT[2], ACCENT[3], 1)
	btn:SetPoint("TOPLEFT", tagline, "BOTTOMLEFT", 0, -16)
	panel.open = btn

	local function para(text, under, gap)
		local fs = Label(panel, text, 13, { 0.86, 0.84, 0.76 })
		fs:SetWidth(560)
		fs:SetWordWrap(true)
		if fs.SetSpacing then fs:SetSpacing(3) end
		fs:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -(gap or 12))
		return fs
	end
	local function heading(text, under)
		local fs = Label(panel, text, 15, { ACCENT[1], ACCENT[2], ACCENT[3] })
		fs:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -22)
		return fs
	end

	local h1 = Label(panel, "Use only what you want", 15, { ACCENT[1], ACCENT[2], ACCENT[3] })
	h1:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -22)
	local count = #ns.Modules.LIST
	local p1 = para(("Stinkie UI is built from %d modules: unit, party, raid, boss and arena frames, nameplates, Mythic+ and raid tools, battleground frames and timers, match & run history, chat, action bars, window skins, and a long list of quality of life helpers. Almost nobody needs all of them, and you aren't meant to."):format(count), h1, 8)
	local p2 = para("Every module can be switched off on its own. One that's off doesn't load at all: no frames, no events and no game settings changed. So Stinkie UI can be your whole interface, or one or two pieces next to the addons you already like.", p1)
	panel.about = p1

	local mods = FlatButton(panel, "Choose modules", 160, function()
		leave()
		ns.Modules.Open("list")
	end)
	mods:SetHeight(26)
	mods:SetPoint("TOPLEFT", p2, "BOTTOMLEFT", 0, -14)
	panel.modules = mods

	local h2 = heading("Commands", mods)
	local last = h2
	for i, c in ipairs({
		{ "/stinkie", "the options window (also /sui and /st)" },
		{ "/stinkie modules", "pick which parts load" },
		{ "/stinkie unlock", "drag frames where you want them" },
		{ "/st errors", "Lua errors that were caught (or /st e)" },
		{ "/stinkie report", "a block to paste when asking for help" },
		{ "/sh  (/mh)", "your PvP, Mythic+ and Raid history" },
	}) do
		local cmd = Label(panel, c[1], 13, { 1, 1, 1 })
		cmd:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -8 or -6)
		local what = Label(panel, c[2], 13, { 0.70, 0.68, 0.60 })
		what:SetPoint("LEFT", cmd, "LEFT", 150, 0)
		last = cmd
	end
	local category = Settings.RegisterCanvasLayoutCategory(panel, "Stinkie UI")
	Settings.RegisterAddOnCategory(category)
end

---------------------------------------------------------------------------
-- Modules: the first-run picker and the list behind the Modules button
---------------------------------------------------------------------------
local MOD_W, MOD_H = 600, 660

-- A page whose module isn't loaded: a banner on top, and the page under it dimmed and closed
-- to clicks, so nothing on it reaches code that never started.
local function AddModuleBanner(page, id)
	local Mods = ns.Modules
	if Mods.Loaded(id) then return end
	local m = Mods.byId[id]
	local cover = CreateFrame("Frame", nil, page)
	cover:SetAllPoints()
	cover:SetFrameLevel(page:GetFrameLevel() + 50)
	cover:EnableMouse(true)
	Flat(cover, BRAND.bg[1], BRAND.bg[2], BRAND.bg[3], 0.72)
	local band = CreateFrame("Frame", nil, cover)
	band:SetPoint("TOPLEFT", 10, -8)
	band:SetPoint("TOPRIGHT", -10, -8)
	band:SetHeight(46)
	Flat(band, BRAND.plumDark[1], BRAND.plumDark[2], BRAND.plumDark[3], 1)
	ns.CreateBackdrop(band, 0)
	ns.SetBorderColor(band, ACCENT[1], ACCENT[2], ACCENT[3], 1)
	-- chosen but not loaded yet: it only needs a reload
	local chosen = Mods.Chosen(id) and Mods.Available(id) and not Mods.Conflict(id)
	local text = chosen and (m.name .. " turns on after a /reload.")
		or "This module is off — enable it in Modules."
	local label = Label(band, text, 14, { BRAND.cream[1], BRAND.cream[2], BRAND.cream[3] })
	label:SetPoint("LEFT", 12, 0)
	local btn = FlatButton(band, chosen and "Reload" or "Modules", 100, function()
		if chosen then ns.Reload() else O.OpenModules("list") end
	end)
	btn:SetPoint("RIGHT", -10, 0)
	page.moduleBanner = band
end
O.AddModuleBanner = AddModuleBanner

local function CheckBox(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(18, 18)
	Flat(b, 0.12, 0.11, 0.09, 1)
	AddCheckOutline(b)
	PaintCheckOutline(b, 0.72)
	b.tick = b:CreateTexture(nil, "ARTWORK")
	b.tick:SetPoint("TOPLEFT", 4, -4)
	b.tick:SetPoint("BOTTOMRIGHT", -4, 4)
	b.tick:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
	function b:SetChecked(on)
		self.checked = on and true or false
		self.tick:SetShown(self.checked)
		PaintCheckOutline(self, self.checked and 1 or 0.72)
	end
	b:SetScript("OnEnter", function(self) PaintCheckOutline(self, 1) end)
	b:SetScript("OnLeave", function(self) PaintCheckOutline(self, self.checked and 1 or 0.72) end)
	b:SetScript("OnClick", function(self) onClick(not self.checked) end)
	return b
end

local function AccentFill(b)
	local A = ACCENT
	b.bg:SetColorTexture(A[1] * 0.45, A[2] * 0.45, A[3] * 0.45, 1)
	b:SetScript("OnEnter", function(self) self.bg:SetColorTexture(A[1] * 0.6, A[2] * 0.6, A[3] * 0.6, 1) end)
	b:SetScript("OnLeave", function(self) self.bg:SetColorTexture(A[1] * 0.45, A[2] * 0.45, A[3] * 0.45, 1) end)
end

local function BuildModulesPanel()
	local Mods = ns.Modules
	local f = CreateFrame("Frame", "StinkieUIModules", UIParent)
	f:SetSize(MOD_W, MOD_H)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetFrameLevel(200)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	Flat(f, BRAND.bg[1], BRAND.bg[2], BRAND.bg[3], 0.98)
	ns.CreateBackdrop(f, 0)
	table.insert(UISpecialFrames, "StinkieUIModules")

	-- header band, as on the options window
	local band = CreateFrame("Frame", nil, f)
	band:SetPoint("TOPLEFT"); band:SetPoint("TOPRIGHT"); band:SetHeight(HEADER_H)
	Flat(band, BRAND.plumDark[1], BRAND.plumDark[2], BRAND.plumDark[3], 1, "BACKGROUND")
	local line = band:CreateTexture(nil, "ARTWORK")
	line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(2)
	line:SetColorTexture(BRAND.plum[1], BRAND.plum[2], BRAND.plum[3], 1)
	local logo = band:CreateTexture(nil, "ARTWORK")
	logo:SetSize(HEADER_H - 12, HEADER_H - 12)
	logo:SetPoint("LEFT", 10, -1)
	logo:SetTexture(ns.MEDIA.logo, "CLAMP", "CLAMP", "TRILINEAR")
	local cream = BRAND.cream
	local title = Label(band, "STINKIE |cff" .. ns.ACCENT_HEX .. "UI|r", 26, { cream[1], cream[2], cream[3] })
	title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 14, -10)
	f.sub = Label(band, "Choose what loads", 13, { 0.78, 0.66, 0.70 })
	f.sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -6)
	local close = FlatButton(f, "x", 22, function() f:Hide() end)
	close:SetPoint("TOPRIGHT", -12, -12)

	-- first view: the two big choices
	local intro = CreateFrame("Frame", nil, f)
	intro:SetPoint("TOPLEFT", 0, -HEADER_H)
	intro:SetPoint("BOTTOMRIGHT")
	f.intro = intro
	local welcome = Label(intro, "Stinkie UI is made of modules. Load all of them, or pick the ones you want.", 14,
		{ cream[1], cream[2], cream[3] })
	welcome:SetPoint("TOP", 0, -24)
	welcome:SetWidth(MOD_W - 80)
	welcome:SetJustifyH("CENTER")
	welcome:SetWordWrap(true)
	local full = FlatButton(intro, "Stinkie's Full UI", 320, function()
		if ns.ThemeId and ns.ThemeId() == "blizzardTools" then ns.ApplyTheme("flat") end
		Mods.Apply(Mods.FullChoices())
		ns.Reload()
	end)
	full:SetHeight(50)
	ns.SetFont(full.text, 20)
	AccentFill(full)
	full:SetPoint("TOP", welcome, "BOTTOM", 0, -24)
	f.fullButton = full
	local fullNote = Label(intro, "Everything on. Reloads the UI.", 12, { 0.7, 0.7, 0.7 })
	fullNote:SetPoint("TOP", full, "BOTTOM", 0, -6)
	local healer = FlatButton(intro, "Healer Starter UI", 320, function()
		if ns.ThemeId and ns.ThemeId() == "blizzardTools" then ns.ApplyTheme("flat") end
		Mods.Apply(Mods.FullChoices())
		ns.ApplyHealerStarter()
		ns.Reload()
	end)
	healer:SetHeight(40)
	ns.SetFont(healer.text, 16)
	ns.SetBorderColor(healer, 0.25, 0.90, 0.35, 1)
	healer:SetPoint("TOP", fullNote, "BOTTOM", 0, -16)
	f.healerButton = healer
	local healerNote = Label(intro, "Full UI + Raid frames, dispel colors/borders and larger dispellable debuffs.", 12, { 0.7, 0.7, 0.7 })
	healerNote:SetPoint("TOP", healer, "BOTTOM", 0, -5)
	local toolsOnly = FlatButton(intro, "WoW Default (Tools Only)", 320, function()
		ns.ApplyTheme("blizzardTools")
		ns.Reload()
	end)
	toolsOnly:SetHeight(40)
	ns.SetFont(toolsOnly.text, 16)
	ns.SetBorderColor(toolsOnly, 0.90, 0.74, 0.28, 1)
	toolsOnly:SetPoint("TOP", healerNote, "BOTTOM", 0, -16)
	f.toolsOnlyButton = toolsOnly
	local toolsNote = Label(intro, "Keep WoW's frames, menus & look — only PvP, Mythic+, History & QoL tools.", 12, { 0.7, 0.7, 0.7 })
	toolsNote:SetPoint("TOP", toolsOnly, "BOTTOM", 0, -5)
	local pick = FlatButton(intro, "Choose modules", 320, function() O.ShowModules("list") end)
	pick:SetHeight(38)
	ns.SetFont(pick.text, 16)
	ns.SetBorderColor(pick, ACCENT[1], ACCENT[2], ACCENT[3], 1)
	pick:SetPoint("TOP", toolsNote, "BOTTOM", 0, -18)
	f.pickButton = pick
	local later = FlatButton(intro, "Later", 120, function() f:Hide() end)
	later:SetPoint("BOTTOM", 0, 24)
	local laterNote = Label(intro, "Open this again with /stinkie modules or /stinkie setup.", 12, { 0.6, 0.6, 0.6 })
	laterNote:SetPoint("BOTTOM", later, "TOP", 0, 8)

	-- second view: every module by category
	local list = CreateFrame("Frame", nil, f)
	list:SetPoint("TOPLEFT", 0, -HEADER_H)
	list:SetPoint("BOTTOMRIGHT")
	f.list = list
	local scroll = CreateFrame("ScrollFrame", nil, list)
	scroll:SetPoint("TOPLEFT", 16, -12)
	scroll:SetPoint("BOTTOMRIGHT", -16, 84)
	scroll:EnableMouseWheel(true)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetWidth(MOD_W - 40)
	scroll:SetScrollChild(child)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local max = math.max(0, child:GetHeight() - self:GetHeight())
		self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - delta * 40)))
	end)
	f.warn = Label(list, "", 12, { BRAND.orange[1], BRAND.orange[2], BRAND.orange[3] })
	f.warn:SetPoint("BOTTOMLEFT", 18, 52)
	f.warn:SetPoint("BOTTOMRIGHT", -18, 52)
	f.warn:SetWordWrap(true)
	local apply = FlatButton(list, "Apply & Reload", 160, function()
		if f.pendingTheme then
			ns.ApplyTheme(f.pendingTheme)
			f.pendingTheme = nil
		end
		Mods.Apply(f.choices)
		ns.Reload()
	end)
	apply:SetPoint("BOTTOMRIGHT", -18, 18)
	AccentFill(apply)
	f.applyButton = apply
	local laterList = FlatButton(list, "Later", 100, function() f:Hide() end)
	laterList:SetPoint("RIGHT", apply, "LEFT", -8, 0)
	local allOn = FlatButton(list, "All on", 80, function()
		for id, on in pairs(Mods.FullChoices()) do f.choices[id] = on end
		if ns.ThemeId and ns.ThemeId() == "blizzardTools" then f.pendingTheme = "flat" else f.pendingTheme = nil end
		f.warn:SetText("")
		f:Render()
	end)
	allOn:SetPoint("BOTTOMLEFT", 18, 18)
	local toolsBtn = FlatButton(list, "Tools only", 92, function()
		for id, on in pairs(Mods.ToolsOnlyChoices()) do f.choices[id] = on end
		f.pendingTheme = "blizzardTools"
		f.warn:SetText("")
		f:Render()
	end)
	toolsBtn:SetPoint("LEFT", allOn, "RIGHT", 6, 0)
	f.toolsOnlyListButton = toolsBtn
	local report = FlatButton(list, "Copy report", 104, function()
		if ns.Report then ns.Report.Show() else ns.NeedsRestart() end
	end)
	report:SetPoint("LEFT", toolsBtn, "RIGHT", 6, 0)
	f.reportButton = report

	-- ticking pulls in what a module needs; unticking drops what needs it, and says so
	local function Set(id, on, dropped)
		f.choices[id] = on
		if on then
			for _, req in ipairs(Mods.byId[id].requires or {}) do
				if not f.choices[req] then Set(req, true, dropped) end
			end
		else
			for _, dep in ipairs(Mods.Dependents(id)) do
				if f.choices[dep.id] then
					dropped[#dropped + 1] = dep.name .. " (needs " .. Mods.byId[id].name .. ")"
					Set(dep.id, false, dropped)
				end
			end
		end
	end
	f.Set = Set

	f.rows = {}
	local y = 0
	for _, cat in ipairs(Mods.CATEGORIES) do
		local header
		for _, m in ipairs(Mods.LIST) do
			if m.category == cat and Mods.Available(m.id) then
				if not header then
					header = Label(child, cat, 15, { ACCENT[1], ACCENT[2], ACCENT[3] })
					header:SetPoint("TOPLEFT", 0, -y - 6)
					y = y + 30
				end
				local row = CreateFrame("Frame", nil, child)
				row:SetPoint("TOPLEFT", 0, -y)
				row:SetSize(MOD_W - 40, 38)
				row.id = m.id
				row.box = CheckBox(row, function(on)
					local dropped = {}
					Set(m.id, on, dropped)
					f.warn:SetText(#dropped > 0 and ("Also off: " .. table.concat(dropped, ", ")) or "")
					f:Render()
				end)
				row.box:SetPoint("TOPLEFT", 4, -2)
				row.name = Label(row, m.name, 14)
				row.name:SetPoint("TOPLEFT", row.box, "TOPRIGHT", 10, 1)
				row.desc = Label(row, m.desc, 12, { 0.62, 0.62, 0.62 })
				row.desc:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
				row.desc:SetPoint("RIGHT", row, "RIGHT", -4, 0)
				row.desc:SetWordWrap(false)
				row.off = Label(row, "", 12, { 0.55, 0.55, 0.55 })
				row.off:SetPoint("LEFT", row.name, "RIGHT", 10, 0)
				f.rows[#f.rows + 1] = row
				y = y + 40
			end
		end
	end
	child:SetHeight(y + 8)

	function f:Render()
		for _, row in ipairs(self.rows) do
			local other = Mods.Conflict(row.id)
			if other then
				row.box:SetChecked(false)
				row.box:EnableMouse(false)
				row.box:SetAlpha(0.35)
				row.name:SetTextColor(0.55, 0.55, 0.55)
				row.off:SetText("Off: " .. other .. " is loaded")
			else
				row.box:SetChecked(self.choices[row.id])
				row.box:EnableMouse(true)
				row.box:SetAlpha(1)
				row.name:SetTextColor(1, 1, 1)
				row.off:SetText("")
			end
		end
	end
	f:HookScript("OnHide", function() f.pendingTheme = nil end)
	f:Hide()
	return f
end

-- view: "picker" (the two big choices first) or "list"
function O.ShowModules(view)
	local Mods = ns.Modules
	local f = O.modules or BuildModulesPanel()
	O.modules = f
	-- fresh choices unless we're just stepping from the picker to the list
	if not f.choices or not (view == "list" and f:IsShown()) then
		f.choices = {}
		f.pendingTheme = nil
		for _, m in ipairs(Mods.LIST) do
			if Mods.Available(m.id) then f.choices[m.id] = Mods.FeatureOn(m.id) end
		end
		f.warn:SetText("")
	end
	f.view = view == "list" and "list" or "picker"
	f.intro:SetShown(f.view == "picker")
	f.list:SetShown(f.view == "list")
	f.sub:SetText(f.view == "list" and "Ticked modules load after Apply & Reload" or "Choose what loads")
	f:Render()
	f:Show()
end

-- from a button: only outside combat
function O.OpenModules(view)
	if InCombatLockdown() then
		ns:Print("Modules opens after combat.")
		return
	end
	O.ShowModules(view)
end

-- shared with the Match History window (StinkieUI_History)
O.W = {
	Flat = Flat, Label = Label, FlatButton = FlatButton, EditBox = EditBox,
	ShowPopup = function(...) return ShowPopup(...) end,
	ShowTextPopup = function(...) return ShowTextPopup(...) end,
}

ns:RegisterModule("Options", O)
