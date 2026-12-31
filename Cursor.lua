-- StinkieUI: cursor size (Blizzard's own setting) and an optional colored ring that follows
-- the cursor. The cursor image itself is drawn by the system and can't be recolored by addons.
local _, ns = ...

local CU = {}
ns.Cursor = CU

local RINGS = {
	thin = [[Interface\AddOns\StinkieUI\Media\ring_thin]],
	thick = [[Interface\AddOns\StinkieUI\Media\ring_thick]],
}

CU.SIZES = {
	{ -1, "Default" }, { 0, "32" }, { 1, "48" }, { 2, "64" }, { 3, "96" }, { 4, "128" },
}

local function OnUpdate(self)
	if IsMouselooking and IsMouselooking() then
		if self.texShown then self.texShown = false; self.tex:Hide() end
		self.lastX = nil
		return
	end
	if not self.texShown then self.texShown = true; self.tex:Show() end
	local x, y = GetCursorPosition()
	-- only re-place the ring when the mouse actually moved
	if x == self.lastX and y == self.lastY then return end
	self.lastX, self.lastY = x, y
	local scale = self.cachedScale or self:GetEffectiveScale()
	self.cachedScale = scale
	self.tex:ClearAllPoints()
	self.tex:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end

local function SyncRingVisibility(inCombat)
	local f = CU.frame
	if not f then return end
	local cfg = ns.db.cursor
	if inCombat == nil then
		inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
	end
	local show = cfg.ring and (not cfg.ringCombatOnly or inCombat)
	f:SetShown(show and true or false)
	if not show then
		f.lastX = nil
		if f.texShown then f.texShown = false; f.tex:Hide() end
	end
end

function CU:Apply()
	local cfg = ns.db.cursor
	ns:RunOOC(function()
		local cur = tonumber(C_CVar.GetCVar("cursorSizePreferred"))
		if cur ~= cfg.size then pcall(C_CVar.SetCVar, "cursorSizePreferred", tostring(cfg.size)) end
	end)

	if not cfg.ring then
		if CU.frame then CU.frame:Hide() end
		return
	end
	local f = CU.frame
	if not f then
		f = CreateFrame("Frame", nil, UIParent)
		f:SetAllPoints(UIParent)
		f:SetFrameStrata("TOOLTIP")
		f:SetFrameLevel(9999)
		f:EnableMouse(false)
		f.tex = f:CreateTexture(nil, "OVERLAY")
		f.texShown = true
		f:SetScript("OnUpdate", ns.Timed("Cursor ring", OnUpdate))
		CU.frame = f
	end
	local c = cfg.ringColor
	f.tex:SetTexture(RINGS[cfg.ringThickness] or RINGS.thin, "CLAMP", "CLAMP", "TRILINEAR")
	f.tex:SetVertexColor(c[1], c[2], c[3], 1)
	f.tex:SetAlpha(cfg.ringAlpha)
	f.tex:SetSize(cfg.ringSize, cfg.ringSize)
	f.cachedScale = nil
	-- by default a texture jumps to whole pixels, which makes a moving ring stutter
	if f.tex.SetSnapToPixelGrid then
		f.tex:SetSnapToPixelGrid(false)
		f.tex:SetTexelSnappingBias(0)
	end
	SyncRingVisibility()
end

function CU:Init()
	-- remember what the player had so the setting isn't changed until they touch it here
	if ns.db.cursor.size == nil then
		ns.db.cursor.size = tonumber(C_CVar.GetCVar("cursorSizePreferred")) or -1
	end
	ns:On("PLAYER_REGEN_DISABLED", function() SyncRingVisibility(true) end)
	ns:On("PLAYER_REGEN_ENABLED", function() SyncRingVisibility(false) end)
	ns:On("UI_SCALE_CHANGED", function() if CU.frame then CU.frame.cachedScale = nil end end)
	CU:Apply()
end

function CU:Refresh()
	CU:Apply()
end

ns:RegisterModule("Cursor", CU)
