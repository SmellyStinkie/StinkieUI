-- StinkieUI: aura icons via Blizzard's AuraContainer (works in restricted PvP/combat contexts).
local _, ns = ...
local issecret = ns.issecret

-- Filter presets. "!" negates a component, which keeps groups from showing duplicates.
ns.AuraFilters = {
	cc = "HARMFUL|CROWD_CONTROL",
	mine = "HARMFUL|PLAYER|INCLUDE_NAME_PLATE_ONLY|!CROWD_CONTROL",
	anyDebuff = "HARMFUL|INCLUDE_NAME_PLATE_ONLY|!CROWD_CONTROL",
	bigDefensive = "HELPFUL|BIG_DEFENSIVE",
	externalDefensive = "HELPFUL|EXTERNAL_DEFENSIVE|!BIG_DEFENSIVE",
	importantOffensive = "HELPFUL|IMPORTANT|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE",
	dispellable = "HARMFUL|RAID_PLAYER_DISPELLABLE|!CROWD_CONTROL",
}

-- Warlock Grimoire: Imp Lord lets all 3 specs dispel Magic via Singe Magic even when another
-- demon is active (and keeps Singe Magic available after the Imp Lord expires), which Blizzard's
-- RAID_PLAYER_DISPELLABLE filter misses. When talented or when Singe Magic is known, friendly
-- dispel containers (Party, Raid, BG Allies, Player) switch to HARMFUL +
-- includeDispelTypes = { Magic = true } inside Blizzard's secure AuraContainer (100% secret-safe
-- in Arena, Blitz/BGs, M+, Raid, and open world).
ns.GRIMOIRE_IMP_LORD_SPELL = 1276452
local GRIMOIRE_IMP_LORD_NAME = "Grimoire: Imp Lord"
local SINGE_MAGIC_SPELLS = { 119905, 132411, 89808 } -- Command Demon / Sacrifice / Pet Singe Magic
local SINGE_MAGIC_NAME = "Singe Magic"
local MAGIC_ONLY = { includeDispelTypes = { Magic = true } }
local EXCLUDE_MAGIC = { excludeDispelTypes = { Magic = true } }

local function SpellKnown(id)
	if not id then return false end
	local sb = C_SpellBook
	if sb then
		if sb.IsSpellKnownOrInSpellBook then
			local ok, known = pcall(sb.IsSpellKnownOrInSpellBook, id)
			if ok and known then return true end
		end
		if sb.IsSpellKnown then
			local ok, known = pcall(sb.IsSpellKnown, id)
			if ok and known then return true end
		end
	end
	return false
end

local function SpellKnownByName(name)
	if not (C_Spell and C_Spell.GetSpellInfo) then return false end
	local ok, info = pcall(C_Spell.GetSpellInfo, name)
	return ok and type(info) == "table" and info.spellID ~= nil and SpellKnown(info.spellID)
end

local function HasImpLordTalent()
	if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits
		and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo
		and C_Traits.GetEntryInfo and C_Traits.GetDefinitionInfo) then
		return false
	end
	local okCfg, configID = pcall(C_ClassTalents.GetActiveConfigID)
	if not (okCfg and configID) then return false end
	local okInfo, configInfo = pcall(C_Traits.GetConfigInfo, configID)
	if not (okInfo and configInfo and configInfo.treeIDs) then return false end
	for _, treeID in ipairs(configInfo.treeIDs) do
		local okNodes, nodeIDs = pcall(C_Traits.GetTreeNodes, treeID)
		if okNodes and nodeIDs then
			for _, nodeID in ipairs(nodeIDs) do
				local okN, ni = pcall(C_Traits.GetNodeInfo, configID, nodeID)
				if okN and ni and (ni.ranksPurchased or 0) > 0 and ni.activeEntry and ni.activeEntry.entryID then
					local okE, ei = pcall(C_Traits.GetEntryInfo, configID, ni.activeEntry.entryID)
					if okE and ei and ei.definitionID then
						local okD, def = pcall(C_Traits.GetDefinitionInfo, ei.definitionID)
						if okD and def and def.spellID then
							if def.spellID == ns.GRIMOIRE_IMP_LORD_SPELL then return true end
							if C_Spell and C_Spell.GetSpellName then
								local okName, name = pcall(C_Spell.GetSpellName, def.spellID)
								if okName and not issecret(name) and name == GRIMOIRE_IMP_LORD_NAME then return true end
							end
						end
					end
				end
			end
		end
	end
	return false
end

local impLordTalentCache

function ns.HasImpLord(skipTalentScan)
	local _, cls = UnitClass("player")
	if issecret(cls) or cls ~= "WARLOCK" then return false end
	-- Grimoire: Imp Lord base spell, or its active override (Singe Magic after Imp Lord expires)
	if SpellKnown(ns.GRIMOIRE_IMP_LORD_SPELL) then return true end
	if C_Spell and C_Spell.GetOverrideSpell then
		local ok, ov = pcall(C_Spell.GetOverrideSpell, ns.GRIMOIRE_IMP_LORD_SPELL)
		if ok and ov and ov ~= ns.GRIMOIRE_IMP_LORD_SPELL and SpellKnown(ov) then return true end
	end
	if SpellKnownByName(GRIMOIRE_IMP_LORD_NAME) then return true end
	-- Singe Magic (left behind by Grimoire: Imp Lord, or granted via Command Demon / Sacrifice)
	for i = 1, #SINGE_MAGIC_SPELLS do
		if SpellKnown(SINGE_MAGIC_SPELLS[i]) then return true end
	end
	if SpellKnownByName(SINGE_MAGIC_NAME) then return true end
	-- Active talent tree check (persists regardless of cooldown / spell override; cache cleared on talent/spec change)
	if impLordTalentCache ~= nil then return impLordTalentCache end
	if skipTalentScan then return false end
	impLordTalentCache = HasImpLordTalent()
	return impLordTalentCache
end

function ns.DispelFilterSpec(excludeCC)
	if ns.HasImpLord() then
		return excludeCC and "HARMFUL|!CROWD_CONTROL" or "HARMFUL", MAGIC_ONLY
	end
	return excludeCC and "HARMFUL|RAID_PLAYER_DISPELLABLE|!CROWD_CONTROL" or "HARMFUL|RAID_PLAYER_DISPELLABLE", nil
end

function ns.OtherDebuffFilterSpec()
	if ns.HasImpLord() then
		return "HARMFUL|!CROWD_CONTROL", EXCLUDE_MAGIC
	end
	return "HARMFUL|!RAID_PLAYER_DISPELLABLE|!CROWD_CONTROL", nil
end

local dispelContainers = setmetatable({}, { __mode = "k" })
local lastImpLord

local function ApplyOneDispelContainer(container, info)
	local filter, cand = ns.DispelFilterSpec(info.excludeCC)
	ns.SetAuraGroupFilter(container, info.group, filter)
	ns.SetAuraGroupCandidates(container, info.group, cand)
	if info.otherGroup then
		local of, oc = ns.OtherDebuffFilterSpec()
		ns.SetAuraGroupFilter(container, info.otherGroup, of)
		ns.SetAuraGroupCandidates(container, info.otherGroup, oc)
	end
	if container.UpdateAllAuras and container.GetUnit and container:GetUnit() then
		pcall(container.UpdateAllAuras, container)
	end
end

function ns.RegisterDispelContainer(container, groupIndex, excludeCC, otherGroupIndex)
	if not container then return end
	dispelContainers[container] = { group = groupIndex or 1, excludeCC = excludeCC and true or false, otherGroup = otherGroupIndex }
	if lastImpLord == nil then lastImpLord = ns.HasImpLord() end
end

function ns.RefreshDispelFilters(force, skipTalentScan)
	if not skipTalentScan then impLordTalentCache = nil end
	local has = ns.HasImpLord(skipTalentScan)
	if not force and lastImpLord == has then return end
	lastImpLord = has
	ns:RunOOC(function()
		for container, info in pairs(dispelContainers) do
			ApplyOneDispelContainer(container, info)
		end
	end)
end

function ns.DebugDispel()
	local _, cls = UnitClass("player")
	impLordTalentCache = nil
	local has = ns.HasImpLord()
	local filter, cand = ns.DispelFilterSpec(false)
	local n = 0
	for _ in pairs(dispelContainers) do n = n + 1 end
	ns:Print(string.format("Dispel: class=%s impLord=%s filter=%s magicOnly=%s tracked=%d",
		tostring(cls), tostring(has), tostring(filter), tostring(cand ~= nil), n))
	local p = ns.db and ns.db.party
	if p then
		ns:Print(string.format("Party dispel cfg: icons=%s color=%s border=%s pos=%s size=%s",
			tostring(p.dispelIcons), tostring(p.dispelColor), tostring(p.dispelBorder), tostring(p.dispelPosition), tostring(p.dispelSize)))
	end
	local f = ns.Party and ns.Party.frames and ns.Party.frames[1]
	if f then
		local hl = f.Health and f.Health.GetFrameLevel and f.Health:GetFrameLevel() or -1
		local tl = f.TextLayer and f.TextLayer.GetFrameLevel and f.TextLayer:GetFrameLevel() or -1
		local dl = f.DispelIcons and f.DispelIcons.GetFrameLevel and f.DispelIcons:GetFrameLevel() or -1
		local dShown = f.DispelIcons and f.DispelIcons.IsShown and f.DispelIcons:IsShown() or false
		local dUnit = f.DispelIcons and f.DispelIcons.GetUnit and f.DispelIcons:GetUnit() or "nil"
		local dBtns = f.DispelIcons and f.DispelIcons.SUIButtons and #f.DispelIcons.SUIButtons or 0
		ns:Print(string.format("Party[1]: unit=%s near=%s levels H=%d T=%d D=%d dispelShown=%s dispelUnit=%s btns=%d",
			tostring(f.unit), tostring(f.SUINear), hl, tl, dl, tostring(dShown), tostring(dUnit), dBtns))
	end
end

for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED",
	"PLAYER_SPECIALIZATION_CHANGED" }) do
	ns:On(e, function() ns.RefreshDispelFilters(false, false) end)
end
ns:On("SPELLS_CHANGED", function() ns.RefreshDispelFilters(false, true) end)

-- Midnight: Blizzard locks every aura button against addon code right after this initializer
-- runs (DenyTaintedAccessWhenAurasAreSecret). While auras are secret (live PvP match, M+, boss
-- encounter) any later touch of a button or anything inside it errors. Everything a button needs
-- is therefore set here, at creation; later restyles wait until auras are no longer secret.
-- After a /reload inside a match, buttons are locked the moment they're made.
function ns.AurasLocked()
	return (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) == true
end

local pending = {}
local function RunSafe(fn)
	local ok, err = pcall(fn)
	if not ok then ns.Error(err) end
end

-- Runs fn now if aura buttons can be touched, otherwise once they can (latest fn per key wins).
function ns.WhenAurasOpen(key, fn)
	if not ns.AurasLocked() then
		pending[key] = nil
		RunSafe(fn)
		return true
	end
	pending[key] = fn
	return false
end

local function FlushPending()
	if not next(pending) or ns.AurasLocked() then return end
	local list = pending
	pending = {}
	for _, fn in pairs(list) do RunSafe(fn) end
end
local function FlushSoon() C_Timer.After(0.5, FlushPending) end
for _, e in ipairs({ "ADDON_RESTRICTION_STATE_CHANGED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
	"PVP_MATCH_STATE_CHANGED", "PLAYER_REGEN_ENABLED" }) do
	ns:On(e, FlushSoon)
end

ns.DISPEL_COLORS = {
	Magic = { 0.20, 0.60, 1.00 },
	Curse = { 0.60, 0.00, 1.00 },
	Disease = { 0.60, 0.40, 0.00 },
	Poison = { 0.00, 0.60, 0.00 },
}

-- An aura "icon" that's only an outline (or full-bar color tint) in the debuff's dispel color,
-- the size of the frame it's on: nothing else is drawn. Blizzard's code picks the color, so it
-- works while aura details are hidden from addons.
local function StyleOutlineBody(opts, button)
	local w, h = opts.outlineWidth or 1, opts.outlineHeight or 1
	button:SetSize(w, h)
	button.SUISize = math.min(w, h)
	button:EnableMouse(false)
	local icon = button:CreateTexture(nil, "BORDER")
	icon:SetAllPoints()
	icon:SetAlpha(0)
	button.Icon = icon
	button:SetIcon(icon)
	local helpful = opts.includeHelpful and true or false
	if opts.tintOnly then
		-- PreserveAsset keeps our flat texture and lets Blizzard apply the dispel type's color
		-- (CustomAsset resets vertex color to opaque white). Alpha goes on the button so Blizzard's
		-- alpha=1 vertex color multiplies to a translucent tint over the health bar.
		button:SetAlpha(opts.tintAlpha or 0.55)
		local tex = button:CreateTexture(nil, "OVERLAY")
		tex:SetAllPoints()
		tex:SetTexture(ns.TEXTURE)
		tex:Hide()
		button:AddDispelTypeTexture(tex, {
			style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
			showWhenHarmful = true,
			showWhenHelpful = helpful,
			showWithoutDispelType = false,
		})
		button.DispelTint = tex
	else
		local t = math.max(1, (opts.borderThickness or 2) * ns.Pixel(button))
		local edges = {}
		for i = 1, 4 do
			local tex = button:CreateTexture(nil, "OVERLAY")
			tex:SetTexture(ns.TEXTURE)
			tex:Hide()
			button:AddDispelTypeTexture(tex, {
				style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
				showWhenHarmful = true,
				showWhenHelpful = helpful,
				showWithoutDispelType = false,
			})
			edges[i] = tex
		end
		edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT"); edges[1]:SetHeight(t)
		edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT"); edges[2]:SetHeight(t)
		edges[3]:SetPoint("TOPLEFT", 0, -t); edges[3]:SetPoint("BOTTOMLEFT", 0, t); edges[3]:SetWidth(t)
		edges[4]:SetPoint("TOPRIGHT", 0, -t); edges[4]:SetPoint("BOTTOMRIGHT", 0, t); edges[4]:SetWidth(t)
		button.DispelBorders = edges
	end
	local owner = opts.owner
	if owner then
		owner.SUIButtons = owner.SUIButtons or {}
		table.insert(owner.SUIButtons, button)
	end
end

local buttonGlowFn = setmetatable({}, { __mode = "k" })

local function StyleButtonBody(size, opts, button)
	if opts.outlineOnly or opts.tintOnly then return StyleOutlineBody(opts, button) end
	button:SetSize(size, size)
	button.SUISize = size -- our own record: an aura button's GetWidth can be a secret value
	button:EnableMouse(not opts.disableMouse)
	if button.SetTooltipAnchorPoint then button:SetTooltipAnchorPoint("ANCHOR_BOTTOMRIGHT", 0, 0) end

	local icon = button:CreateTexture(nil, "BORDER")
	icon:SetAllPoints()
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	button.Icon = icon
	button:SetIcon(icon)

	ns.CreateBackdrop(button, 1, true)

	local cd = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	cd:SetAllPoints()
	cd:SetDrawEdge(false)
	cd:SetReverse(true)
	cd:SetHideCountdownNumbers(opts.hideTimer or false)
	cd:SetCountdownFont(opts.assistCountdown and ns.AssistCountdownFont(size) or ns.GetCountdownFont(size * 0.42))
	button.Cooldown = cd
	button:SetDurationCooldown(cd)

	local textParent = CreateFrame("Frame", nil, button)
	textParent:SetAllPoints()
	textParent:SetFrameLevel(cd:GetFrameLevel() + 1)

	local count = ns.CreateText(textParent, math.max(8, math.floor(size * 0.42)), "RIGHT")
	count:SetPoint("BOTTOMRIGHT", -1, 1)
	button.Count = count
	button:SetApplicationCount(count, {})

	-- extras: a glow (opts.glow returns the current glow settings), a hook for when an icon
	-- appears (sound alerts), and any decoration the caller wants on every icon
	local owner = opts.owner
	if owner then
		owner.SUIButtons = owner.SUIButtons or {}
		table.insert(owner.SUIButtons, button)
	end
	if opts.glow then
		buttonGlowFn[button] = opts.glow
		ns.ApplyGlow(button, opts.glow())
	end
	if opts.decorate then opts.decorate(button, textParent) end

	if opts.dispelBorder then
		local border = textParent:CreateTexture(nil, "OVERLAY")
		border:SetAllPoints()
		button.DispelBorder = border
		button:AddDispelTypeTexture(border, {
			style = Enum.CustomAuraButtonDispelTypeTextureStyle.Border,
			showWhenHarmful = true,
			showWhenHelpful = false,
		})
	end

	-- Blue glow when the aura is Magic (dispellable). Blizzard's own code picks the texture per
	-- dispel type, so this works while the aura's details are hidden from addons: only "Magic"
	-- maps to the glow; every other type gets no texture.
	if opts.magicGlow and opts.magicGlow() then
		local holder = CreateFrame("Frame", nil, button)
		holder:SetAllPoints()
		holder:SetFrameLevel(button:GetFrameLevel() + 12)
		local tex = holder:CreateTexture(nil, "OVERLAY")
		local o = math.floor(size * 0.35 + 0.5)
		tex:SetPoint("TOPLEFT", button, "TOPLEFT", -o, o)
		tex:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", o, -o)
		tex:SetBlendMode("ADD")
		button:AddDispelTypeTexture(tex, {
			style = Enum.CustomAuraButtonDispelTypeTextureStyle.CustomAsset,
			showWhenHarmful = true,
			showWhenHelpful = false,
			customDispelAssetMap = { Magic = { asset = ns.MEDIA.magicGlow } },
		})
		-- gentle pulse on our own holder frame (the texture's look stays Blizzard's)
		local ag = holder:CreateAnimationGroup()
		ag:SetLooping("BOUNCE")
		local a = ag:CreateAnimation("Alpha")
		a:SetFromAlpha(1)
		a:SetToAlpha(0.45)
		a:SetDuration(0.45)
		ag:Play()
		button.SUIMagicGlow = holder
	end

	-- last, and allowed to fail: aura buttons forbid addon scripts, so this hook is refused
	-- whenever the button is created under secret auras
	if opts.onShow then pcall(button.HookScript, button, "OnShow", opts.onShow) end
end

local function StyleButton(size, opts, button)
	ns.inAuraInit = true -- fonts set now are skipped by font retries while auras are secret
	local ok, err = pcall(StyleButtonBody, size, opts, button)
	ns.inAuraInit = false
	if not ok then ns.Error(err) end
end

-- Creates one AuraContainer with one or more groups.
-- groups: list of { filter = string, max = n, decorate = its own decorate (optional),
--          dispelBorder = its own answer to opts.dispelBorder (optional) }
-- opts: { size, spacing, growthX ("RIGHT"|"LEFT"), growthY ("UP"|"DOWN"), anchor, maxWidth, dispelBorder, disableMouse,
--         magicGlow (function -> true to add the blue Magic glow; read once, at creation),
--         glow (function -> glow settings), onShow (icon appeared), decorate(button, textParent) }
function ns.CreateAuraContainer(parent, groups, opts)
	local container = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
	local size = opts.size or 22
	opts.owner = opts.owner or container
	local spacing = opts.spacing or 2

	container:SetFlowLayoutAnchorPoint(opts.anchor or "BOTTOMLEFT")
	container:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Horizontal)
	container:SetFlowLayoutMaximumLineSize(opts.maxWidth or (size + spacing) * 8)
	container:SetFlowLayoutGrowthDirection(opts.growthX == "LEFT" and -1 or 1, opts.growthY == "DOWN" and -1 or 1)
	container:SetFlowLayoutPadding(0, 0, 0, 0)

	container.SUIGroupKeys = {}
	for i, g in ipairs(groups) do
		local key = "SUIGroup" .. i
		local groupOpts = (g.decorate or g.dispelBorder ~= nil or g.glow)
			and setmetatable({ decorate = g.decorate, dispelBorder = g.dispelBorder, glow = g.glow }, { __index = opts }) or opts
		container:AddAuraGroup(key, g.filter, {
			maxFrameCount = g.max or 4,
			sortMethod = AuraContainerSortMethod.ExpirationOnly,
			sortDirection = AuraContainerSortDirection.Normal,
			candidateFilters = g.candidateFilters,
			initializeFrame = GenerateClosure(StyleButton, g.size or size, groupOpts),
			layout = {
				elementSpacing = spacing,
				lineSpacing = spacing,
				groupSpacing = spacing,
				groupLineSpacing = spacing,
			},
		})
		container.SUIGroupKeys[i] = key
		container.SUIFilter = container.SUIFilter or {}
		container.SUIFilter[i] = g.filter
	end
	return container
end

function ns.SetAuraUnit(container, unit)
	if not container then return end
	if not unit then
		container:SetEnabled(false)
		return
	end
	container:SetEnabled(true)
	if container:GetUnit() ~= unit then
		container:SetUnit(unit)
	else
		container:UpdateAllAuras()
	end
end

function ns.SetAuraGroupMax(container, index, max)
	local key = container and container.SUIGroupKeys[index]
	if key then container:SetAuraGroupMaxFrameCount(key, max) end
end

-- Re-points an existing container's flow layout (aura rows above or below something).
function ns.SetAuraGrowth(container, anchor, growthX, growthY)
	if not container then return end
	container:SetFlowLayoutAnchorPoint(anchor)
	container:SetFlowLayoutGrowthDirection(growthX == "LEFT" and -1 or 1, growthY == "DOWN" and -1 or 1)
end

function ns.SetAuraGroupFilter(container, index, filter)
	local key = container and container.SUIGroupKeys[index]
	if key and container.SUIFilter ~= nil and container.SUIFilter[index] == filter then return end
	if key then
		container.SUIFilter = container.SUIFilter or {}
		container.SUIFilter[index] = filter
		container:SetAuraGroupFilterString(key, filter)
	end
end

-- candidateFilters is checked by Blizzard's own container code, which may read spell IDs
-- and flags that addon code can't. nil clears the filters.
function ns.SetAuraGroupCandidates(container, index, filters)
	local key = container and container.SUIGroupKeys[index]
	if not key then return end
	local ok, err = pcall(container.SetAuraGroupCandidateFilters, container, key, filters)
	if not ok then ns.Error(err) end
end

-- list of spell IDs (numbers or "123 Name" strings) -> { [id] = true } or nil when empty
function ns.SpellSet(list)
	local set, any = {}, false
	for _, v in ipairs(list or {}) do
		local id = tonumber(v) or tonumber(tostring(v):match("^%s*(%d+)"))
		if id then set[id] = true; any = true end
	end
	return any and set or nil
end

function ns.SetAuraGroupEnabled(container, index, enabled)
	local key = container and container.SUIGroupKeys[index]
	if not key then return end
	local want = enabled and true or false
	container.SUIEnabled = container.SUIEnabled or {}
	local changed = (container.SUIEnabled[index] ~= want)
	container.SUIEnabled[index] = want
	container:SetAuraGroupEnabled(key, want)
	if changed and container.GetUnit and container:GetUnit() and container.UpdateAllAuras then
		container:UpdateAllAuras()
	end
end

-- Re-applies glow settings (and size) to every icon a container has made so far.
-- Deferred while auras are secret (see ns.AurasLocked); buttons already carry their creation style.
local function RestyleOne(b, glowCfg, size, assistCountdown)
	if size then b:SetSize(size, size); b.SUISize = size end
	local s = size or b.SUISize
	if b.Cooldown and s then
		b.Cooldown:SetCountdownFont(assistCountdown and ns.AssistCountdownFont(s) or ns.GetCountdownFont(s * 0.42))
	end
	if glowCfg == true then
		local fn = buttonGlowFn[b]
		if fn then ns.ApplyGlow(b, fn()) end
	elseif glowCfg then
		ns.ApplyGlow(b, glowCfg)
	end
end

function ns.RestyleAuraButtons(container, glowCfg, size, assistCountdown)
	if not container or not container.SUIButtons then return end
	ns.WhenAurasOpen(container, function()
		for _, b in ipairs(container.SUIButtons) do
			local ok, err = pcall(RestyleOne, b, glowCfg, size, assistCountdown)
			if not ok then ns.Error(err); return end
		end
	end)
end

-- Soft additive glow / pulse animation for dispel borders and target highlight borders.
-- Animates our own container/frame alpha (never touches locked aura buttons).
function ns.ApplyBorderGlow(frame, mode, baseAlpha)
	if not frame then return end
	local edges = frame.edges
	if edges then
		local blend = (mode == "on" or mode == "pulse") and "ADD" or "BLEND"
		for i = 1, #edges do edges[i]:SetBlendMode(blend) end
	end
	local ag = frame.SUIBorderPulse
	if mode == "pulse" then
		local hi = baseAlpha or 1
		local lo = math.max(0.20, hi * 0.35)
		if not ag and frame.CreateAnimationGroup then
			ag = frame:CreateAnimationGroup()
			ag:SetLooping("BOUNCE")
			frame.SUIBorderPulse = ag
			frame.SUIBorderPulseAnims = {}
			-- When baseAlpha is nil (target highlights driven by SetAlphaFromBoolean), animate
			-- the child edge textures instead of frame itself so parent alpha stays untouched.
			if baseAlpha == nil and edges and #edges > 0 then
				for i = 1, #edges do
					local a = ag:CreateAnimation("Alpha")
					if a.SetTarget then a:SetTarget(edges[i]) end
					a:SetFromAlpha(hi)
					a:SetToAlpha(lo)
					a:SetDuration(0.45)
					frame.SUIBorderPulseAnims[i] = a
				end
			else
				local a = ag:CreateAnimation("Alpha")
				a:SetFromAlpha(hi)
				a:SetToAlpha(lo)
				a:SetDuration(0.45)
				frame.SUIBorderPulseAnims[1] = a
			end
		end
		if frame.SUIBorderPulseAnims then
			for i = 1, #frame.SUIBorderPulseAnims do
				frame.SUIBorderPulseAnims[i]:SetFromAlpha(hi)
				frame.SUIBorderPulseAnims[i]:SetToAlpha(lo)
			end
		end
		if ag and (not ag.IsPlaying or not ag:IsPlaying()) then ag:Play() end
	else
		if ag and ag.Stop and (not ag.IsPlaying or ag:IsPlaying()) then ag:Stop() end
		if edges then
			for i = 1, #edges do edges[i]:SetAlpha(1) end
		end
		if baseAlpha ~= nil then frame:SetAlpha(baseAlpha) end
	end
end

-- Consistent target highlight border styling across Party, Raid, BG, Arena, and Boss frames.
function ns.ApplyTargetBorder(hl, frame, color, thickness, alpha, glow, outset)
	if not (hl and hl.edges and frame) then return end
	local px = ns.Pixel and ns.Pixel(frame) or 1
	local t = math.max(1, thickness or 2) * px
	local c = color or { 1, 1, 1 }
	local a = alpha or 1
	if outset then
		local o = t + px
		hl:ClearAllPoints()
		hl:SetPoint("TOPLEFT", frame, "TOPLEFT", -o, o)
		hl:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", o, -o)
	end
	local e = hl.edges
	for i = 1, 4 do e[i]:SetColorTexture(c[1], c[2], c[3], a) end
	e[1]:ClearAllPoints(); e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(t)
	e[2]:ClearAllPoints(); e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(t)
	e[3]:ClearAllPoints(); e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(t)
	e[4]:ClearAllPoints(); e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(t)
	-- Pass nil baseAlpha so styling the border never forces hl visible on non-targeted units.
	ns.ApplyBorderGlow(hl, glow, nil)
end

-- Full-bar dispel color overlay over a health bar (Magic/Curse/Disease/Poison).
-- includeHelpful: also match purgeable/stealable enemy buffs (target / focus); kept on
-- RAID_PLAYER_DISPELLABLE because target/focus can be enemies (where Imp Lord doesn't dispel).
function ns.CreateDispelTint(parent, healthBar, width, height, alpha, includeHelpful)
	local filter, cand
	if includeHelpful then
		filter = "HARMFUL|RAID_PLAYER_DISPELLABLE"
	else
		filter, cand = ns.DispelFilterSpec(false)
	end
	local groups = { { filter = filter, max = 1, candidateFilters = cand } }
	if includeHelpful then
		groups[2] = { filter = "HELPFUL|RAID_PLAYER_DISPELLABLE", max = 1 }
	end
	local opts = {
		tintOnly = true, tintAlpha = alpha or 0.55, initAlpha = alpha or 0.55, includeHelpful = includeHelpful,
		outlineWidth = width, outlineHeight = height,
		size = height, spacing = 0, anchor = "TOPLEFT", growthX = "RIGHT", growthY = "DOWN",
		maxWidth = width + 1,
	}
	local container = ns.CreateAuraContainer(parent, groups, opts)
	container.SUIOpts = opts
	-- +1 so child aura buttons sit at healthBar+2 (above Absorb, below TextLayer at healthBar+3)
	container:SetFrameLevel(healthBar:GetFrameLevel() + 1)
	container:SetPoint("TOPLEFT", healthBar, "TOPLEFT", 0, 0)
	if not includeHelpful then ns.RegisterDispelContainer(container, 1, false) end
	return container
end

-- Dispel-colored outline border around a unit frame.
function ns.CreateDispelBorder(parent, anchorFrame, width, height, includeHelpful, thickness, glow)
	local filter, cand
	if includeHelpful then
		filter = "HARMFUL|RAID_PLAYER_DISPELLABLE"
	else
		filter, cand = ns.DispelFilterSpec(false)
	end
	local groups = { { filter = filter, max = 1, candidateFilters = cand } }
	if includeHelpful then
		groups[2] = { filter = "HELPFUL|RAID_PLAYER_DISPELLABLE", max = 1 }
	end
	local opts = {
		outlineOnly = true, includeHelpful = includeHelpful,
		borderThickness = thickness or 2,
		outlineWidth = width, outlineHeight = height,
		size = height, spacing = 0, anchor = "TOPLEFT", growthX = "RIGHT", growthY = "DOWN",
		maxWidth = width + 1,
	}
	local container = ns.CreateAuraContainer(parent, groups, opts)
	container.SUIOpts = opts
	container:SetFrameLevel(anchorFrame:GetFrameLevel() + 6)
	container:SetPoint("TOPLEFT", anchorFrame, "TOPLEFT", 0, 0)
	if glow and glow ~= "none" then ns.ApplyBorderGlow(container, glow, 1) end
	if not includeHelpful then ns.RegisterDispelContainer(container, 1, false) end
	return container
end

function ns.ResizeDispelTint(container, width, height)
	if not container then return end
	if container.SUIOpts then
		container.SUIOpts.outlineWidth = width
		container.SUIOpts.outlineHeight = height
	end
	container:SetFlowLayoutMaximumLineSize(width + 1)
	if not container.SUIButtons then return end
	ns.WhenAurasOpen(tostring(container) .. ":size", function()
		for _, b in ipairs(container.SUIButtons) do
			pcall(b.SetSize, b, width, height)
		end
	end)
end

-- Updates live dispel tint opacity, border thickness, and border glow (safe under secret auras).
function ns.StyleDispel(tintContainer, borderContainer, width, height, alpha, thickness, glow)
	if tintContainer then
		ns.ResizeDispelTint(tintContainer, width, height)
		local a = alpha or 0.55
		if tintContainer.SUIOpts then tintContainer.SUIOpts.tintAlpha = a end
		if tintContainer.SUIButtons and #tintContainer.SUIButtons > 0 then
			-- Scale container alpha relative to button creation alpha so live opacity changes work even in combat
			local base = (tintContainer.SUIOpts and tintContainer.SUIOpts.initAlpha) or a
			if tintContainer.SUIOpts and not tintContainer.SUIOpts.initAlpha then
				tintContainer.SUIOpts.initAlpha = base
			end
			tintContainer:SetAlpha(math.max(0.05, math.min(1, a / math.max(0.05, base))))
			ns.WhenAurasOpen(tostring(tintContainer) .. ":alpha", function()
				for _, b in ipairs(tintContainer.SUIButtons) do
					pcall(b.SetAlpha, b, a)
				end
				if tintContainer.SUIOpts then tintContainer.SUIOpts.initAlpha = a end
				tintContainer:SetAlpha(1)
			end)
		else
			-- No buttons exist yet: next created button will use opts.tintAlpha directly at container alpha 1
			if tintContainer.SUIOpts then tintContainer.SUIOpts.initAlpha = a end
			tintContainer:SetAlpha(1)
		end
	end
	if borderContainer then
		ns.ResizeDispelTint(borderContainer, width, height)
		local th = math.max(1, thickness or 2)
		if borderContainer.SUIOpts then borderContainer.SUIOpts.borderThickness = th end
		ns.ApplyBorderGlow(borderContainer, glow, 1)
		if borderContainer.SUIButtons then
			ns.WhenAurasOpen(tostring(borderContainer) .. ":border", function()
				local px = ns.Pixel and ns.Pixel(borderContainer) or 1
				local t = th * px
				local blend = (glow == "on" or glow == "pulse") and "ADD" or "BLEND"
				for _, b in ipairs(borderContainer.SUIButtons) do
					local edges = b.DispelBorders
					if edges then
						edges[1]:SetHeight(t)
						edges[2]:SetHeight(t)
						edges[3]:SetWidth(t); edges[3]:ClearAllPoints(); edges[3]:SetPoint("TOPLEFT", 0, -t); edges[3]:SetPoint("BOTTOMLEFT", 0, t)
						edges[4]:SetWidth(t); edges[4]:ClearAllPoints(); edges[4]:SetPoint("TOPRIGHT", 0, -t); edges[4]:SetPoint("BOTTOMRIGHT", 0, t)
						for i = 1, 4 do edges[i]:SetBlendMode(blend) end
					end
				end
			end)
		end
	end
end

-- Sample dispel tint + border shown on our own frames during Test / Preview mode so healers can
-- dial in dispel highlight settings without needing a live debuff.
local PREVIEW_DISPEL_COLORS = {
	Magic = { 0.20, 0.60, 1.00 },
	Curse = { 0.60, 0.20, 1.00 },
	Disease = { 0.65, 0.45, 0.15 },
	Poison = { 0.10, 0.72, 0.25 },
}

function ns.SetDispelPreview(frame, healthBar, dispelType, showTint, showBorder, alpha, thickness, glow)
	if not frame then return end
	local p = frame.SUIDispelPreview
	local wantTint = dispelType ~= nil and showTint and healthBar ~= nil
	local wantBorder = dispelType ~= nil and showBorder
	if not (wantTint or wantBorder) then
		if p then
			if p.tint then p.tint:Hide() end
			if p.border then
				ns.ApplyBorderGlow(p.border, "none", 1)
				p.border:Hide()
			end
		end
		return
	end
	local col = PREVIEW_DISPEL_COLORS[dispelType] or PREVIEW_DISPEL_COLORS.Magic
	if not p then
		p = {}
		frame.SUIDispelPreview = p
	end
	if wantTint then
		if not p.tint then
			local tf = CreateFrame("Frame", nil, healthBar)
			tf:SetAllPoints(healthBar)
			tf:SetFrameLevel(healthBar:GetFrameLevel() + 2)
			tf.tex = tf:CreateTexture(nil, "OVERLAY")
			tf.tex:SetAllPoints()
			p.tint = tf
		end
		p.tint.tex:SetColorTexture(col[1], col[2], col[3], alpha or 0.55)
		p.tint:Show()
	elseif p.tint then
		p.tint:Hide()
	end
	if wantBorder then
		if not p.border then
			local bf = CreateFrame("Frame", nil, frame)
			bf:SetAllPoints(frame)
			bf:SetFrameLevel(frame:GetFrameLevel() + 7)
			bf.edges = {}
			for i = 1, 4 do bf.edges[i] = bf:CreateTexture(nil, "OVERLAY") end
			p.border = bf
		end
		local px = (ns.Pixel and ns.Pixel(frame) or 1) * math.max(1, thickness or 2)
		local e = p.border.edges
		e[1]:ClearAllPoints(); e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(px)
		e[2]:ClearAllPoints(); e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(px)
		e[3]:ClearAllPoints(); e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(px)
		e[4]:ClearAllPoints(); e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(px)
		for i = 1, 4 do e[i]:SetColorTexture(col[1], col[2], col[3], 1) end
		ns.ApplyBorderGlow(p.border, glow, 1)
		p.border:Show()
	elseif p.border then
		ns.ApplyBorderGlow(p.border, "none", 1)
		p.border:Hide()
	end
end
