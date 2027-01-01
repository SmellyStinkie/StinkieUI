-- StinkieUI: Queue Time & MMR. While you're queued for PvP, one row per queue: the bracket, how
-- long you've waited, Blizzard's estimated wait, and your MMR in that bracket. The game doesn't
-- tell addons your MMR outside a match, so it's the MMR after your last match in that bracket on
-- this character (saved by Match History, including imported Rated Tracker matches).
-- Updates once a second, only while a queue is up. Hidden inside arenas and battlegrounds.
--
-- Queue time for Match History: Blizzard's "time waited" keeps counting while you sit in another
-- match (your Blitz queue runs on while you play a Shuffle). We count only the time you were
-- waiting outside a PvP instance, per bracket, and hand it to the match when it is saved.
-- Kept in StinkieUIDB.queueTrack (epoch seconds) so it survives /reload.
local _, ns = ...

local Q = {}
ns.QueueInfo = Q

local issecret = ns.issecret
local function readable(v) return v ~= nil and not issecret(v) end
local function cfg() return ns.db.queueInfo end

local LABEL = { ["2v2"] = "2v2", ["3v3"] = "3v3", shuffle = "Solo Shuffle", blitz = "Blitz", rbg = "Rated BG",
	skirmish = "Skirmish", bg = "Battleground", epic = "Epic BG", brawl = "Brawl" }

-- the 40-player battlegrounds, for a queue into one of them by name (lower case)
local EPIC_NAMES = { "epic", "alterac valley", "isle of conquest", "ashran", "wintergrasp", "korrak" }

-- GetBattlefieldStatus values -> our bracket key (nil = not shown)
function Q.Bracket(queueType, teamSize, registered, name)
	local qt = readable(queueType) and tostring(queueType):upper() or ""
	local n = readable(name) and tostring(name):lower() or ""
	local reg = readable(registered) and registered or false
	if qt:find("SHUFFLE") or n:find("shuffle") then return "shuffle" end
	if qt:find("SOLORBG") or n:find("blitz") then return "blitz" end
	if qt == "ARENASKIRMISH" or n:find("skirmish") then return "skirmish" end
	if qt == "ARENA" then
		local ts = readable(teamSize) and teamSize or 0
		if ts == 2 then return "2v2" end
		if ts == 3 then return "3v3" end
		return reg and "3v3" or "skirmish"
	end
	if qt:find("BRAWL") or n:find("brawl") then return "brawl" end
	if qt == "BATTLEGROUND" and not reg then
		for _, epic in ipairs(EPIC_NAMES) do
			if n:find(epic, 1, true) then return "epic" end
		end
	end
	if qt == "BATTLEGROUND" then return reg and "rbg" or "bg" end
	return nil
end

local function Clock(s)
	if not s or s < 0 then return "-" end
	s = math.floor(s + 0.5)
	if s >= 3600 then return string.format("%d:%02d:%02d", math.floor(s / 3600), math.floor(s / 60) % 60, s % 60) end
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
Q.Clock = Clock

local PER_SPEC = { shuffle = true, blitz = true }

local function CurrentSpec()
	local id
	pcall(function()
		local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or GetSpecialization
		local getInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or GetSpecializationInfo
		local idx = getSpec and getSpec()
		id = idx and getInfo(idx) or nil
	end)
	return id
end

Q.CurrentSpec = CurrentSpec

-- the spec you're queued as (Blizzard assigns one per Shuffle / Blitz queue); else your current spec
function Q.QueuedSpec(index)
	local id
	if C_PvP and C_PvP.GetAssignedSpecForBattlefieldQueue then
		local ok, v = pcall(C_PvP.GetAssignedSpecForBattlefieldQueue, index)
		if ok and readable(v) and type(v) == "number" and v > 0 then id = v end
	end
	return id or CurrentSpec()
end

function Q.SpecInfo(id)
	if not (id and GetSpecializationInfoByID) then return nil end
	local ok, _, name, _, icon = pcall(GetSpecializationInfoByID, id)
	if ok and readable(name) then return name, icon end
	return nil
end

-- your last match in this bracket (for Solo Shuffle and Blitz: with the queued / current spec).
-- For those, a different spec's MMR is never shown: each spec has its own.
function Q.LastMMR(bracket, spec)
	local store = StinkieUIDB and StinkieUIDB.lastMMR
	local mine = store and store[ns.MatchRecorder.MyChar()]
	if not mine then return nil end
	if PER_SPEC[bracket] then
		spec = spec or CurrentSpec()
		if spec then
			if mine[bracket .. ":" .. spec] then return mine[bracket .. ":" .. spec] end
			-- older records without a spec are still a fair guess; another spec's are not
			local any = mine[bracket]
			if any and (any.spec == nil or any.spec == spec) then return any end
			return nil
		end
	end
	return mine[bracket]
end

-- in an arena or battleground (or its loading screen into one)
function Q.InPvP()
	local _, kind = IsInInstance()
	if kind == "arena" or kind == "pvp" then return true end
	return (C_PvP and C_PvP.IsActiveBattlefield and C_PvP.IsActiveBattlefield()) and true or false
end

---------------------------------------------------------------------------
-- Queue pop volume
---------------------------------------------------------------------------
-- The game has no volume for one sound, and an addon can't turn Blizzard's sound up or down. So
-- the master volume moves to the chosen level for as long as the sound lasts, then goes back. The
-- old volume is kept in StinkieUIDB, so a /reload or logout in those seconds still restores it.
Q.POP_SECS = 3
local MASTER = "Sound_MasterVolume"
local popToken = 0
local popSeen = {}

function Q.RestoreVolume()
	local was = StinkieUIDB and StinkieUIDB.popVolumeWas
	if not was then return end
	StinkieUIDB.popVolumeWas = nil
	pcall(C_CVar.SetCVar, MASTER, was)
end

function Q.PopVolume()
	if not StinkieUIDB then return end
	if not StinkieUIDB.popVolumeWas then
		local cur = C_CVar.GetCVar(MASTER)
		if not tonumber(cur) then return end
		StinkieUIDB.popVolumeWas = cur
	end
	if not pcall(C_CVar.SetCVar, MASTER, tostring(cfg().popVolume)) then return Q.RestoreVolume() end
	popToken = popToken + 1
	local token = popToken
	C_Timer.After(Q.POP_SECS, function()
		if token == popToken then Q.RestoreVolume() end
	end)
end

-- A sound of your own in place of the game's. The game's queue pop sound is one sound file;
-- muting that file silences it wherever the game plays it (a queue popping, a group being
-- ready), and the chosen sound is played when a queue pops.
Q.POP_FILE = 568011 -- sound/spells/pvpthroughqueue.ogg
function Q.CustomPop()
	local name = cfg().popSoundName
	return (name ~= nil and name ~= "default") and name or nil
end

function Q.ApplyPopMute()
	local want = cfg().enabled and Q.CustomPop() ~= nil
	if want == (Q.popMuted or false) then return end
	local fn = want and MuteSoundFile or UnmuteSoundFile
	if type(fn) ~= "function" then return end
	if pcall(fn, Q.POP_FILE) then Q.popMuted = want end
end

function Q.PlayPop()
	local name = Q.CustomPop()
	PlaySound(name and ns.SoundKit(name) or SOUNDKIT.PVP_THROUGH_QUEUE, "Master")
end

---------------------------------------------------------------------------
-- The queue eye (Blizzard's button that shows while you're queued). It's part of the game's
-- menu icons, so it sits beside them and fades with them: with the Action Bars "Menu Icons" fade
-- on, the eye is invisible until the mouse is over the menu. Here it can stay visible, or be
-- hidden, and be put anywhere at any size. Its parent stays the game's; only its own alpha,
-- scale and anchor are set, and they're set again after the game places it.
---------------------------------------------------------------------------
function Q.ApplyEye()
	local b = _G.QueueStatusButton
	if not b then return false end
	local c = cfg()
	local on = c.enabled and true or false
	local show = on and c.eyeShow or "menu" -- always | menu (the game's way) | hidden
	if b.SetIgnoreParentAlpha then b:SetIgnoreParentAlpha(show == "always") end
	if show == "hidden" then
		b:SetAlpha(0)
		Q.eyeHidden = true
	elseif Q.eyeHidden then
		b:SetAlpha(1)
		Q.eyeHidden = nil
	end
	if Q.eyeHolder then Q.eyeHolder.SUIActive = (on and c.eyeMove) and true or false end
	if on and c.eyeMove then
		local h = Q.eyeHolder
		if not h then
			h = CreateFrame("Frame", "StinkieUI_QueueEye", UIParent)
			h:SetSize(45, 45)
			Q.eyeHolder = h
			ns:RegisterMover("queueEye", h, "Queue Eye",
				function() return cfg().eyePoint end,
				function(p) cfg().eyePoint = p end)
		end
		h.SUIActive = true
		if not Q.eyeScaleWas then Q.eyeScaleWas = b:GetScale() or 1 end
		if not Q.eyePointWas and b.GetPoint then
			local p1, rel, p2, x, y = b:GetPoint(1)
			if p1 then Q.eyePointWas = { p1, rel, p2, x, y } end
		end
		local scale = c.eyeScale or 1
		h:SetScale(scale)
		ns:ApplyPoint(h, c.eyePoint)
		local apply = function()
			if not (cfg().enabled and cfg().eyeMove) then return end
			b:SetScale(cfg().eyeScale or 1)
			b:ClearAllPoints()
			b:SetPoint("CENTER", h, "CENTER", 0, 0)
		end
		if InCombatLockdown and InCombatLockdown() and b.IsProtected and b:IsProtected() then
			ns:RunOOC("queueEye", apply)
		else
			apply()
		end
		Q.eyeMoved = true
	elseif Q.eyeMoved then
		Q.eyeMoved = nil
		local restore = function()
			b:SetScale(Q.eyeScaleWas or 1)
			if Q.eyePointWas then
				b:ClearAllPoints()
				b:SetPoint(Q.eyePointWas[1], Q.eyePointWas[2], Q.eyePointWas[3], Q.eyePointWas[4], Q.eyePointWas[5])
			end
		end
		if InCombatLockdown and InCombatLockdown() and b.IsProtected and b:IsProtected() then
			ns:RunOOC("queueEye", restore)
		else
			restore()
		end
	end
	return true
end

local function HookEye()
	local b = _G.QueueStatusButton
	if Q.eyeHooked or not (b and b.UpdatePosition) then return end
	Q.eyeHooked = true
	-- the game puts the eye back beside the menu whenever the menu is laid out
	hooksecurefunc(b, "UpdatePosition", function()
		if cfg().enabled and cfg().eyeMove then pcall(Q.ApplyEye) end
	end)
end
Q.HookEye = HookEye

-- the options button: hear the sound at the chosen level
function Q.TestPopSound()
	if cfg().popSound then Q.PopVolume() end
	Q.PlayPop()
end

---------------------------------------------------------------------------
-- Queue time tracking (time spent waiting outside other matches)
---------------------------------------------------------------------------
local function TrackStore()
	if not StinkieUIDB then return nil end
	StinkieUIDB.queueTrack = StinkieUIDB.queueTrack or {}
	local key = ns.MatchRecorder.MyChar()
	local t = StinkieUIDB.queueTrack[key]
	if not t then t = { live = {}, popped = {} }; StinkieUIDB.queueTrack[key] = t end
	return t
end

function Q.Track(now)
	local store = TrackStore()
	if not store then return end
	now = now or time()
	local busy = Q.InPvP()
	local seen = {}
	local max = GetMaxBattlefieldID and GetMaxBattlefieldID() or 0
	for i = 1, max do
		local status, name, teamSize, registered, suspended, queueType = GetBattlefieldStatus(i)
		-- once per pop, whatever the queue: Blizzard's sound plays for all of them
		local popped = status == "confirm"
		if popped and not popSeen[i] then
			if cfg().enabled and cfg().popSound then Q.PopVolume() end
			if cfg().enabled and Q.CustomPop() then pcall(Q.PlayPop) end
		end
		popSeen[i] = popped or nil
		local bracket = (status == "queued" or status == "confirm") and Q.Bracket(queueType, teamSize, registered, name)
		if bracket then
			seen[bracket] = true
			local q = store.live[bracket]
			if status == "queued" then
				if not q then
					-- new queue; if we missed its start (addon just installed), take Blizzard's number
					local waited = GetBattlefieldTimeWaited and GetBattlefieldTimeWaited(i)
					waited = (readable(waited) and waited > 0) and math.floor(waited / 1000) or 0
					q = { idle = (waited > 5 and not busy) and waited or 0 }
					store.live[bracket] = q
				end
				local paused = busy or (readable(suspended) and suspended)
				if paused and q.since then
					q.idle, q.since = q.idle + math.max(0, now - q.since), nil
				elseif not paused and not q.since then
					q.since = now
				end
			elseif q then -- popped
				store.popped[bracket] = { secs = q.idle + (q.since and math.max(0, now - q.since) or 0), t = now }
				store.live[bracket] = nil
			end
		end
	end
	for bracket in pairs(store.live) do
		if not seen[bracket] then store.live[bracket] = nil end -- left the queue
	end
	for i in pairs(popSeen) do
		if i > max then popSeen[i] = nil end -- the list shrinks when a queue ends
	end
end

-- seconds queued for the match being saved (once); nil if we didn't see it pop in the last 3 hours
function Q.TakeQueue(bracket)
	local store = TrackStore()
	if not (store and bracket) then return nil end
	local key = tostring(bracket):gsub("%-u$", "")
	local p = store.popped[key]
	if not p then return nil end
	store.popped[key] = nil
	if time() - (p.t or 0) > 3 * 3600 then return nil end
	return p.secs
end

-- "+73" in green / "-40" in red
function Q.DeltaText(d)
	if not d or d == 0 then return d == 0 and " |cffaaaaaa+0|r" or "" end
	if d > 0 then return string.format(" |cff55ff55+%d|r", d) end
	return string.format(" |cffff5555%d|r", d)
end

-- current queues: { { bracket, label, waited, estimate, status } }
function Q.Read()
	local out = {}
	local max = GetMaxBattlefieldID and GetMaxBattlefieldID() or 0
	for i = 1, max do
		local status, name, teamSize, registered, suspended, queueType = GetBattlefieldStatus(i)
		if status == "queued" or status == "confirm" then
			local bracket = Q.Bracket(queueType, teamSize, registered, name)
			local waited = GetBattlefieldTimeWaited and GetBattlefieldTimeWaited(i)
			local est = GetBattlefieldEstimatedWaitTime and GetBattlefieldEstimatedWaitTime(i)
			local exp = (status == "confirm" and GetBattlefieldPortExpiration) and GetBattlefieldPortExpiration(i) or nil
			out[#out + 1] = {
				bracket = bracket,
				label = (bracket and LABEL[bracket]) or (readable(name) and name) or "Queue",
				waited = readable(waited) and waited / 1000 or nil,
				estimate = (readable(est) and est > 0) and est / 1000 or nil,
				expires = (readable(exp) and type(exp) == "number" and exp > 0) and math.ceil(exp) or nil,
				status = status, suspended = suspended,
				spec = Q.QueuedSpec(i),
			}
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Display
---------------------------------------------------------------------------
local rows = {}
Q.rows = rows

local function CreateRow(i)
	local r = CreateFrame("Frame", nil, Q.holder)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.label = ns.CreateText(r, 14, "LEFT")
	r.cells = {}
	for k = 1, 4 do r.cells[k] = ns.CreateText(r, 14, "LEFT") end -- time, estimate, MMR, rating
	rows[i] = r
	return r
end

-- the line of column names on top
local function HeaderRow()
	if Q.header then return Q.header end
	local r = CreateFrame("Frame", nil, Q.holder)
	r.label = ns.CreateText(r, 14, "LEFT")
	r.cells = {}
	for k = 1, 4 do r.cells[k] = ns.CreateText(r, 14, "LEFT") end
	Q.header = r
	return r
end

Q.HEADERS = { label = "Queue", time = "In queue", est = "Estimate", mmr = "MMR", cr = "Rating" }

-- equal columns: bracket | time in queue | estimate | MMR (| rating). The header row uses the same
-- places, so each name sits over its column.
local function PlaceColumns(r, c, labelLeft, cellStyle)
	local cols = Q.Columns(c)
	local w = c.width / (#cols + 1)
	r.label:ClearAllPoints()
	r.label:SetPoint("LEFT", r, "LEFT", labelLeft, 0)
	ns.ApplyText(r.label, c.labelStyle)
	r.label:SetWidth(math.max(10, w - 2 - labelLeft))
	r.label:SetWordWrap(false)
	for k, fs in ipairs(r.cells) do
		ns.ApplyText(fs, cellStyle)
		fs:ClearAllPoints()
		fs:SetPoint("LEFT", r, "LEFT", math.floor(w * k) + 4, 0)
		fs:SetWidth(math.max(10, w - 6))
		fs:SetWordWrap(false)
		fs:SetShown(k <= #cols)
	end
end

function Q:Layout()
	local c = cfg()
	local h = Q.holder
	h:SetScale((c.scale or 1) * ns.db.scale)
	ns:ApplyPoint(h, c.point)
	h.bg:SetColorTexture(c.bgColor[1], c.bgColor[2], c.bgColor[3], c.bgAlpha)
	h.bg:SetShown(c.background)
	if h.SUIBorder then
		for _, e in ipairs(h.SUIBorder.edges) do e:SetShown(c.background and c.border) end
	end
	local icon = c.specIcon and (c.height - 4) or 0
	local labelLeft = 6 + (icon > 0 and icon + 4 or 0)
	local top = 4
	local hr = HeaderRow()
	hr:SetSize(c.width, c.height)
	hr:ClearAllPoints()
	hr:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -top)
	PlaceColumns(hr, c, labelLeft, c.labelStyle)
	if c.header then top = top + c.height + c.spacing end
	for i, r in ipairs(rows) do
		r:SetSize(c.width, c.height)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -top - (i - 1) * (c.height + c.spacing))
		r.icon:SetSize(math.max(icon, 1), math.max(icon, 1))
		r.icon:ClearAllPoints()
		r.icon:SetPoint("LEFT", 6, 0)
		PlaceColumns(r, c, labelLeft, c.textStyle)
	end
end

-- which value columns are on, in order
function Q.Columns(c)
	local cols = { "time" }
	if c.estimate then cols[#cols + 1] = "est" end
	if c.mmr then cols[#cols + 1] = "mmr" end
	if c.rating then cols[#cols + 1] = "cr" end
	return cols
end

-- brackets with MMR / rating; the rest show N/A
Q.RATED = { ["2v2"] = true, ["3v3"] = true, shuffle = true, blitz = true, rbg = true }

-- with the column names on top, the values don't repeat them
function Q.MMRText(q, last)
	local name = cfg().header and "" or "MMR "
	if not (q.bracket and Q.RATED[q.bracket]) then return "|cffaaaaaa" .. name .. "N/A|r" end
	if last and last.mmr then
		-- Blitz and Shuffle matches saved before 0.42.2 all have a 0 the game gave us, not a real one
		local delta = last.delta
		if PER_SPEC[q.bracket] and delta == 0 then delta = nil end
		return name .. tostring(last.mmr) .. ((cfg().mmrChange and Q.DeltaText(delta)) or "")
	end
	-- a saved match there but the game gave no MMR for it: not trackable
	if last then return "|cffaaaaaa" .. name .. "N/A|r" end
	return "|cffaaaaaa" .. name .. "unknown|r" -- no match in this bracket / spec yet
end

local function Render(list)
	local c = cfg()
	local hr = HeaderRow()
	local cols = Q.Columns(c)
	local showHeader = c.header and #list > 0
	if showHeader then
		hr.label:SetText(Q.HEADERS.label)
		for k, fs in ipairs(hr.cells) do fs:SetText(cols[k] and Q.HEADERS[cols[k]] or "") end
	end
	hr:SetShown(showHeader and true or false)
	local est, cr = c.header and "" or "est ", c.header and "" or "CR "
	for i, q in ipairs(list) do
		local r = rows[i]
		if not r then r = CreateRow(i); Q:Layout() end
		local _, icon = Q.SpecInfo(q.spec)
		r.icon:SetTexture(icon)
		r.icon:SetShown(c.specIcon and icon ~= nil)
		r.label:SetText(q.label)
		local values = {}
		if q.status == "confirm" then
			if q.expires and q.expires > 0 then
				local col = (q.expires <= 7 and "|cffff4040") or (q.expires <= 15 and "|cffffd23c") or "|cff55ff55"
				values.time = string.format("%sReady! %ds|r", col, q.expires)
			else
				values.time = "|cff55ff55Ready!|r"
			end
		elseif readable(q.suspended) and q.suspended then
			values.time = "paused"
		else
			values.time = Clock(q.waited)
		end
		if not r.popBar then
			local pb = r:CreateTexture(nil, "OVERLAY")
			pb:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
			pb:SetHeight(2)
			pb:Hide()
			r.popBar = pb
		end
		if q.status == "confirm" and q.expires and q.expires > 0 then
			local frac = math.max(0.02, math.min(1, q.expires / 45))
			r.popBar:SetWidth(math.max(1, c.width * frac))
			if q.expires <= 7 then r.popBar:SetColorTexture(1.00, 0.25, 0.25, 0.95)
			elseif q.expires <= 15 then r.popBar:SetColorTexture(1.00, 0.82, 0.22, 0.95)
			else r.popBar:SetColorTexture(0.32, 0.95, 0.42, 0.95) end
			r.popBar:Show()
		else
			r.popBar:Hide()
		end
		values.est = est .. (q.estimate and Clock(q.estimate) or "-")
		local last = q.mmrData or (q.bracket and Q.RATED[q.bracket] and Q.LastMMR(q.bracket, q.spec)) or nil
		values.mmr = Q.MMRText(q, last)
		values.cr = (q.bracket and Q.RATED[q.bracket]) and (cr .. ((last and last.rating) and tostring(last.rating) or "-")) or ("|cffaaaaaa" .. cr .. "N/A|r")
		for k, fs in ipairs(r.cells) do fs:SetText(cols[k] and values[cols[k]] or "") end
		r:Show()
	end
	for i = #list + 1, #rows do rows[i]:Hide() end
	local h = Q.holder
	local n = #list + (c.header and 1 or 0)
	h:SetSize(c.width, math.max(c.height, n * (c.height + c.spacing) - c.spacing) + 8)
	h:SetShown(#list > 0)
end

local PREVIEW = {
	{ label = "Blitz", waited = 192, estimate = 160, status = "queued", bracket = "blitz", spec = 265, mmrData = { mmr = 2773, rating = 2677, delta = 74 } },
	{ label = "Solo Shuffle", waited = 75, estimate = 420, status = "queued", bracket = "shuffle", spec = 265, mmrData = { mmr = 2795, rating = 2817, delta = -22 } },
	{ label = "3v3", waited = 40, estimate = 300, status = "queued", bracket = "3v3", spec = 265 },
}

function Q:Update()
	if not (Q.holder and Q.ticker) then return end
	if not cfg().enabled then Q.holder:Hide(); Q.ticker:Hide() return end
	if Q.testMode or ns.unlocked then Render(PREVIEW) return end
	if cfg().hideInPvP and Q.InPvP() then Q.holder:Hide(); Q.ticker:Hide() return end
	local ok, list = pcall(Q.Read)
	if not ok then list = {} end
	Render(list)
	Q.ticker:SetShown(#list > 0)
end

function Q:SetTestMode(on)
	Q.testMode = on or nil
	Q:Update()
	Q:UpdateRatings()
end

---------------------------------------------------------------------------
-- Current PvP Ratings Overlay (all specs & selected brackets; stream-friendly)
-- Live ratings for your active spec come from GetPersonalRatedInfo and are
-- cached per spec in StinkieUIDB.specRatings (with fallback to Match History's
-- StinkieUIDB.lastMMR for specs not yet visited this session).
---------------------------------------------------------------------------
local function rcfg() return cfg().ratings end

local function CurrentDisplaySeason()
	if C_PvP and C_PvP.GetUIDisplaySeason then
		local ok, s = pcall(C_PvP.GetUIDisplaySeason)
		if ok and readable(s) and type(s) == "number" and s > 0 then return s end
	end
	return nil
end

local function PersonalRating(bracketIdx)
	if not GetPersonalRatedInfo then return nil, nil end
	local ok, rating, _, _, _, _, _, _, _, _, _, ranking = pcall(GetPersonalRatedInfo, bracketIdx)
	if not ok then return nil, nil end
	local r = (readable(rating) and tonumber(rating)) and math.floor(tonumber(rating) + 0.5) or nil
	local rk = (readable(ranking) and tonumber(ranking) and tonumber(ranking) > 0) and math.floor(tonumber(ranking) + 0.5) or nil
	return r, rk
end

function Q.TierColorHex(rating, rank, useRankHighlights)
	if not rating or rating <= 0 then return "888888" end
	if useRankHighlights ~= false and type(rank) == "number" and rank > 0 then
		if rank <= 3 then return "a8f4ff" end  -- Top 3: Diamond
		if rank <= 12 then return "ffd700" end -- #4-12: Gold
		if rank <= 50 then return "ff66cc" end -- #13-50: Pink
	end
	if rating >= 2400 then return "ff8822" end -- Elite
	if rating >= 2100 then return "c87dff" end -- Duelist
	if rating >= 1800 then return "55aaff" end -- Rival
	if rating >= 1400 then return "55ee66" end -- Challenger
	if rating >= 1000 then return "f0e6cc" end -- Combatant
	return "bbbbbb"
end

function Q.PlayerSpecs()
	local list = {}
	local active = CurrentSpec()
	local getNum = GetNumSpecializations
	local getInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or GetSpecializationInfo
	if getNum and getInfo then
		local okN, n = pcall(getNum)
		if okN and type(n) == "number" and n > 0 then
			for i = 1, n do
				local okI, id, name, _, icon = pcall(getInfo, i)
				if okI and readable(id) and type(id) == "number" and id > 0 then
					list[#list + 1] = {
						id = id,
						name = readable(name) and name or ("Spec " .. i),
						icon = readable(icon) and icon or nil,
						active = (id == active),
					}
				end
			end
		end
	end
	if #list == 0 and active then
		local name, icon = Q.SpecInfo(active)
		list[1] = { id = active, name = name or "Current", icon = icon, active = true }
	end
	return list
end

function Q.SnapshotRatings()
	if not StinkieUIDB then return end
	local spec = CurrentSpec()
	local r2, rk2 = PersonalRating(1)
	local r3, rk3 = PersonalRating(2)
	local rRBG, rkRBG = PersonalRating(4)
	local rShuffle, rkShuffle = PersonalRating(7)
	local rBlitz, rkBlitz = PersonalRating(9)
	if r2 == nil and r3 == nil and rRBG == nil and rShuffle == nil and rBlitz == nil then return end
	local charKey = ns.MatchRecorder and ns.MatchRecorder.MyChar and ns.MatchRecorder.MyChar()
	if not charKey then return end
	StinkieUIDB.specRatings = StinkieUIDB.specRatings or {}
	local byChar = StinkieUIDB.specRatings[charKey]
	local season = CurrentDisplaySeason()
	if not byChar or (season and byChar._season and byChar._season ~= season) then
		byChar = { _season = season }
		StinkieUIDB.specRatings[charKey] = byChar
	elseif season then
		byChar._season = season
	end
	local shortName = UnitName and UnitName("player")
	if readable(shortName) and type(shortName) == "string" and shortName ~= "" then byChar._name = shortName end
	local _, cls = UnitClass and UnitClass("player")
	if readable(cls) and type(cls) == "string" and cls ~= "" then byChar._class = cls end
	byChar._char = byChar._char or {}
	if r2 ~= nil then byChar._char.arena2v2 = r2; byChar._char.arena2v2Rank = rk2 end
	if r3 ~= nil then byChar._char.arena3v3 = r3; byChar._char.arena3v3Rank = rk3 end
	if rRBG ~= nil then byChar._char.rbg = rRBG; byChar._char.rbgRank = rkRBG end
	if spec then
		local entry = byChar[spec] or {}
		if rShuffle ~= nil then entry.shuffle = rShuffle; entry.shuffleRank = rkShuffle end
		if rBlitz ~= nil then entry.blitz = rBlitz; entry.blitzRank = rkBlitz end
		entry.t = time()
		byChar[spec] = entry
	end
end

local function StoredSpecRating(specID, key)
	local charKey = ns.MatchRecorder and ns.MatchRecorder.MyChar and ns.MatchRecorder.MyChar()
	if not (StinkieUIDB and charKey and specID) then return nil, nil end
	local byChar = StinkieUIDB.specRatings and StinkieUIDB.specRatings[charKey]
	local season = CurrentDisplaySeason()
	if byChar and (not season or not byChar._season or byChar._season == season) then
		local e = byChar[specID]
		if e and type(e[key]) == "number" then return e[key], e[key .. "Rank"] end
	end
	-- Only fall back to Match History lastMMR if its cumulative arena season matches the current one
	local mmrChar = StinkieUIDB.lastMMR and StinkieUIDB.lastMMR[charKey]
	local last = mmrChar and mmrChar[key .. ":" .. specID]
	local arenaSeason = GetCurrentArenaSeason and GetCurrentArenaSeason()
	if not readable(arenaSeason) or (type(arenaSeason) == "number" and arenaSeason <= 0) then arenaSeason = nil end
	local wantSeason = arenaSeason or season
	if last and type(last.rating) == "number" and wantSeason and last.season == wantSeason then
		return last.rating, nil
	end
	return nil, nil
end

local PREVIEW_RATINGS = {
	specs = {
		{ id = 265, name = "Affliction", icon = 136145, active = true, blitz = 2989, blitzRank = 4, shuffle = 2415, shuffleRank = 180 },
		{ id = 266, name = "Demonology", icon = 136172, active = false, blitz = 2650, blitzRank = 28, shuffle = 2210 },
		{ id = 267, name = "Destruction", icon = 136186, active = false, blitz = 2510, shuffle = 0 },
	},
	char = { arena3v3 = 2450, arena2v2 = 2120, rbg = 0 },
	charRanks = { arena3v3 = 42, arena2v2 = 266 },
	alts = {
		{ name = "Altpriest", class = "PRIEST", icons = { blitz = 135940, shuffle = 136207 },
			vals = { blitz = 2810, shuffle = 2520, arena3v3 = 2200, arena2v2 = 2100, rbg = 0 },
			ranks = { blitz = 7, shuffle = 39 }, best = 2810 },
		{ name = "Altdruid", class = "DRUID", icons = { blitz = 136041, shuffle = 136096 },
			vals = { blitz = 2590, shuffle = 2310, arena3v3 = 0, arena2v2 = 1950, rbg = 0 },
			ranks = { blitz = 45 }, best = 2590 },
	},
}

local function ClassHex(cls)
	local col = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
	if col and col.r and col.g and col.b then
		return string.format("%02x%02x%02x", math.floor(col.r * 255 + 0.5), math.floor(col.g * 255 + 0.5), math.floor(col.b * 255 + 0.5))
	end
	return "f0e6cc"
end

function Q.ReadAltRatings(cols)
	if not (StinkieUIDB and StinkieUIDB.specRatings and #cols > 0) then return {} end
	local myKey = ns.MatchRecorder and ns.MatchRecorder.MyChar and ns.MatchRecorder.MyChar()
	local season = CurrentDisplaySeason()
	local maxAlts = math.max(1, tonumber(rcfg().maxAlts) or 5)
	local out = {}
	for charKey, byChar in pairs(StinkieUIDB.specRatings) do
		if charKey ~= myKey and type(byChar) == "table"
			and (not season or not byChar._season or byChar._season == season) then
			local bestBlitz, bestShuffle = 0, 0
			local bestBlitzSpec, bestShuffleSpec = nil, nil
			local bestBlitzRank, bestShuffleRank = nil, nil
			for k, e in pairs(byChar) do
				if type(k) == "number" and type(e) == "table" then
					local b = tonumber(e.blitz) or 0
					local s = tonumber(e.shuffle) or 0
					if b > bestBlitz then bestBlitz = b; bestBlitzSpec = k; bestBlitzRank = e.blitzRank end
					if s > bestShuffle then bestShuffle = s; bestShuffleSpec = k; bestShuffleRank = e.shuffleRank end
				end
			end
			local ch = byChar._char or {}
			local vals = {
				blitz = bestBlitz,
				shuffle = bestShuffle,
				arena3v3 = tonumber(ch.arena3v3) or 0,
				arena2v2 = tonumber(ch.arena2v2) or 0,
				rbg = tonumber(ch.rbg) or 0,
			}
			local ranks = {
				blitz = bestBlitzRank,
				shuffle = bestShuffleRank,
				arena3v3 = ch.arena3v3Rank,
				arena2v2 = ch.arena2v2Rank,
				rbg = ch.rbgRank,
			}
			local best = 0
			for _, col in ipairs(cols) do
				local v = vals[col.key] or 0
				if v > best then best = v end
			end
			if best > 0 or not rcfg().hideUnrated then
				local blitzIcon, shuffleIcon
				if bestBlitz > 0 and bestBlitzSpec then _, blitzIcon = Q.SpecInfo(bestBlitzSpec) end
				if bestShuffle > 0 and bestShuffleSpec then _, shuffleIcon = Q.SpecInfo(bestShuffleSpec) end
				local shortName = byChar._name or tostring(charKey):match("^([^%-]+)") or tostring(charKey)
				out[#out + 1] = {
					charKey = charKey,
					name = shortName,
					class = byChar._class,
					icons = { blitz = blitzIcon, shuffle = shuffleIcon },
					vals = vals,
					ranks = ranks,
					best = best,
				}
			end
		end
	end
	table.sort(out, function(a, b)
		if a.best ~= b.best then return a.best > b.best end
		return a.name < b.name
	end)
	while #out > maxAlts do table.remove(out) end
	return out
end

function Q.ReadRatings(isTest)
	local c = rcfg()
	local specCols = {}
	if c.blitz then specCols[#specCols + 1] = { key = "blitz", label = "Blitz" } end
	if c.shuffle then specCols[#specCols + 1] = { key = "shuffle", label = "Shuffle" } end
	local charDefs = {
		{ key = "arena3v3", idx = 2, label = "3v3" },
		{ key = "arena2v2", idx = 1, label = "2v2" },
		{ key = "rbg", idx = 4, label = "RBG" },
	}
	local allCols = {}
	for _, col in ipairs(specCols) do allCols[#allCols + 1] = col end
	for _, def in ipairs(charDefs) do
		if c[def.key] then allCols[#allCols + 1] = { key = def.key, label = def.label } end
	end

	-- Unified column-aligned layout when showAlts is on so every alt aligns directly under each selected bracket
	if c.showAlts and #allCols > 0 then
		local mainRows = {}
		local activeSpec = CurrentSpec()
		if isTest then
			local specs = c.showAllSpecs and PREVIEW_RATINGS.specs or { PREVIEW_RATINGS.specs[1] }
			for idx, sp in ipairs(specs) do
				local vals = { blitz = sp.blitz, shuffle = sp.shuffle }
				local ranks = { blitz = sp.blitzRank, shuffle = sp.shuffleRank }
				if idx == 1 then
					vals.arena3v3 = PREVIEW_RATINGS.char.arena3v3
					vals.arena2v2 = PREVIEW_RATINGS.char.arena2v2
					vals.rbg = PREVIEW_RATINGS.char.rbg
					ranks.arena3v3 = PREVIEW_RATINGS.charRanks.arena3v3
					ranks.arena2v2 = PREVIEW_RATINGS.charRanks.arena2v2
				end
				mainRows[#mainRows + 1] = {
					id = sp.id, name = sp.name, icon = sp.icon, active = sp.active, vals = vals, ranks = ranks, hasChar = (idx == 1),
				}
			end
			local alts = {}
			local maxAlts = math.max(1, tonumber(c.maxAlts) or 5)
			for i = 1, math.min(maxAlts, #PREVIEW_RATINGS.alts) do alts[i] = PREVIEW_RATINGS.alts[i] end
			return { unified = true, cols = allCols, mainRows = mainRows, altRows = alts, specCols = specCols, specRows = {}, charRows = {} }
		end

		local liveShuffle, liveShuffleRank
		if c.shuffle then liveShuffle, liveShuffleRank = PersonalRating(7) end
		local liveBlitz, liveBlitzRank
		if c.blitz then liveBlitz, liveBlitzRank = PersonalRating(9) end
		local liveChar, liveCharRank = {}, {}
		for _, def in ipairs(charDefs) do
			if c[def.key] then
				local r, rk = PersonalRating(def.idx)
				liveChar[def.key] = r or 0
				liveCharRank[def.key] = rk
			end
		end
		local specs = Q.PlayerSpecs()
		if c.showAllSpecs and #specCols > 0 and #specs > 0 then
			-- Place active spec first so character-wide brackets (3v3, 2v2, RBG) always sit cleanly on row 1
			local ordered = {}
			for _, sp in ipairs(specs) do if sp.active then ordered[#ordered + 1] = sp end end
			for _, sp in ipairs(specs) do if not sp.active then ordered[#ordered + 1] = sp end end
			for _, sp in ipairs(ordered) do
				local vals, ranks = {}, {}
				local maxR = 0
				for _, col in ipairs(specCols) do
					local r, rk
					if sp.id == activeSpec then
						if col.key == "blitz" then r, rk = liveBlitz, liveBlitzRank else r, rk = liveShuffle, liveShuffleRank end
						if r == nil then r, rk = StoredSpecRating(sp.id, col.key) end
					else
						r, rk = StoredSpecRating(sp.id, col.key)
					end
					r = tonumber(r) or 0
					vals[col.key] = r
					ranks[col.key] = rk
					if r > maxR then maxR = r end
				end
				local isFirst = (#mainRows == 0)
				if isFirst then
					for k, v in pairs(liveChar) do vals[k] = v; ranks[k] = liveCharRank[k] end
				end
				if isFirst or not c.hideUnrated or maxR > 0 then
					mainRows[#mainRows + 1] = { id = sp.id, name = sp.name, icon = sp.icon, active = sp.active, vals = vals, ranks = ranks, hasChar = isFirst }
				end
			end
		else
			local shortName = UnitName and UnitName("player")
			local _, cls = UnitClass and UnitClass("player")
			local _, curIcon = Q.SpecInfo(activeSpec)
			local vals, ranks = {}, {}
			if c.blitz then
				local r, rk = liveBlitz, liveBlitzRank
				if r == nil then r, rk = StoredSpecRating(activeSpec, "blitz") end
				vals.blitz, ranks.blitz = r or 0, rk
			end
			if c.shuffle then
				local r, rk = liveShuffle, liveShuffleRank
				if r == nil then r, rk = StoredSpecRating(activeSpec, "shuffle") end
				vals.shuffle, ranks.shuffle = r or 0, rk
			end
			for k, v in pairs(liveChar) do vals[k] = v; ranks[k] = liveCharRank[k] end
			mainRows[1] = {
				name = (readable(shortName) and shortName) or "Current",
				class = readable(cls) and cls or nil,
				icon = curIcon,
				active = true,
				vals = vals,
				ranks = ranks,
				hasChar = true,
			}
		end
		local alts = Q.ReadAltRatings(allCols)
		return { unified = true, cols = allCols, mainRows = mainRows, altRows = alts, specCols = specCols, specRows = {}, charRows = {} }
	end

	local specRows, charRows = {}, {}
	local activeSpec = CurrentSpec()

	if isTest then
		if c.showAllSpecs and #specCols > 0 then
			for _, sp in ipairs(PREVIEW_RATINGS.specs) do
				specRows[#specRows + 1] = {
					id = sp.id, name = sp.name, icon = sp.icon, active = sp.active,
					vals = { blitz = sp.blitz, shuffle = sp.shuffle },
					ranks = { blitz = sp.blitzRank, shuffle = sp.shuffleRank },
				}
			end
		elseif #specCols > 0 then
			local sp = PREVIEW_RATINGS.specs[1]
			for _, col in ipairs(specCols) do
				charRows[#charRows + 1] = { key = col.key, label = col.label, icon = sp.icon, rating = sp[col.key] or 0, rank = sp[col.key .. "Rank"] }
			end
		end
		for _, def in ipairs(charDefs) do
			if c[def.key] then
				charRows[#charRows + 1] = { key = def.key, label = def.label == "RBG" and "Rated BG" or def.label, rating = PREVIEW_RATINGS.char[def.key] or 0, rank = PREVIEW_RATINGS.charRanks[def.key] }
			end
		end
		return { specCols = (c.showAllSpecs and #specCols > 0) and specCols or {}, specRows = specRows, charRows = charRows }
	end

	local liveShuffle, liveShuffleRank
	if c.shuffle then liveShuffle, liveShuffleRank = PersonalRating(7) end
	local liveBlitz, liveBlitzRank
	if c.blitz then liveBlitz, liveBlitzRank = PersonalRating(9) end
	local specs = Q.PlayerSpecs()

	if c.showAllSpecs and #specCols > 0 then
		for _, sp in ipairs(specs) do
			local vals, ranks = {}, {}
			local maxR = 0
			for _, col in ipairs(specCols) do
				local r, rk
				if sp.id == activeSpec then
					if col.key == "blitz" then r, rk = liveBlitz, liveBlitzRank else r, rk = liveShuffle, liveShuffleRank end
					if r == nil then r, rk = StoredSpecRating(sp.id, col.key) end
				else
					r, rk = StoredSpecRating(sp.id, col.key)
				end
				r = tonumber(r) or 0
				vals[col.key] = r
				ranks[col.key] = rk
				if r > maxR then maxR = r end
			end
			if not c.hideUnrated or maxR > 0 then
				specRows[#specRows + 1] = { id = sp.id, name = sp.name, icon = sp.icon, active = sp.active, vals = vals, ranks = ranks }
			end
		end
	elseif #specCols > 0 then
		local curName, curIcon = Q.SpecInfo(activeSpec)
		for _, col in ipairs(specCols) do
			local r, rk
			if col.key == "blitz" then r, rk = liveBlitz, liveBlitzRank else r, rk = liveShuffle, liveShuffleRank end
			if r == nil then r, rk = StoredSpecRating(activeSpec, col.key) end
			r = tonumber(r) or 0
			if not c.hideUnrated or r > 0 then
				charRows[#charRows + 1] = { key = col.key, label = col.label, icon = curIcon, rating = r, rank = rk }
			end
		end
	end

	for _, def in ipairs(charDefs) do
		if c[def.key] then
			local r, rk = PersonalRating(def.idx)
			charRows[#charRows + 1] = { key = def.key, label = def.label == "RBG" and "Rated BG" or def.label, rating = r or 0, rank = rk }
		end
	end

	return { specCols = (c.showAllSpecs and #specCols > 0) and specCols or {}, specRows = specRows, charRows = charRows }
end

local ratingRows = {}
Q.ratingRows = ratingRows

local function CreateRatingRow(i)
	local r = CreateFrame("Frame", nil, Q.ratingsHolder)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.label = ns.CreateText(r, 13, "LEFT")
	r.cells = {}
	for k = 1, 5 do r.cells[k] = ns.CreateText(r, 13, "RIGHT") end
	ratingRows[i] = r
	return r
end

local function RatingsHeaderRow()
	if Q.ratingsHeader then return Q.ratingsHeader end
	local r = CreateFrame("Frame", nil, Q.ratingsHolder)
	r.label = ns.CreateText(r, 13, "LEFT")
	r.cells = {}
	for k = 1, 5 do r.cells[k] = ns.CreateText(r, 13, "RIGHT") end
	Q.ratingsHeader = r
	return r
end

local function FormatRatingValue(r, c, rank, icon, iconSz)
	if not r or r <= 0 then return "|cff777777--|r" end
	local useRankHi = c.rankHighlights ~= false
	local num = c.tierColors and ("|cff" .. Q.TierColorHex(r, rank, useRankHi) .. tostring(r) .. "|r")
		or (useRankHi and type(rank) == "number" and rank > 0 and rank <= 50 and ("|cff" .. (rank <= 3 and "a8f4ff" or rank <= 12 and "ffd700" or "ff66cc") .. tostring(r) .. "|r"))
		or tostring(r)
	if c.showRank and type(rank) == "number" and rank > 0 then
		num = num .. " |cff9e9a8e#" .. tostring(rank) .. "|r"
	end
	if icon then
		local sz = math.max(10, math.floor((iconSz or 14) + 0.5))
		return string.format("|T%s:%d:%d:0:0:64:64:5:59:5:59|t %s", tostring(icon), sz, sz, num)
	end
	return num
end

function Q:LayoutRatings()
	local h = Q.ratingsHolder
	if not h then return end
	local c = rcfg()
	h:SetScale((c.scale or 1) * ns.db.scale)
	ns:ApplyPoint(h, c.point)
	h.bg:SetColorTexture(c.bgColor[1], c.bgColor[2], c.bgColor[3], c.bgAlpha)
	h.bg:SetShown(c.background and true or false)
	if h.SUIBorder then
		for _, e in ipairs(h.SUIBorder.edges) do e:SetShown(c.background and c.border and true or false) end
	end
	if h.sep then
		h.sep:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.45)
	end
end

function Q.IsQueued()
	local max = GetMaxBattlefieldID and GetMaxBattlefieldID() or 0
	for i = 1, max do
		local status = GetBattlefieldStatus(i)
		if status == "queued" or status == "confirm" then return true end
	end
	return false
end

function Q:UpdateRatings()
	local h = Q.ratingsHolder
	if not h then return end
	local c = rcfg()
	local isTest = Q.testMode or ns.unlocked
	h.SUIActive = (cfg().enabled and c.enabled) and true or false
	if not (cfg().enabled and c.enabled) then h:Hide(); return end
	if not isTest and c.hideInPvP and Q.InPvP() then h:Hide(); return end
	if not isTest and c.onlyWhileQueued and not Q.IsQueued() then h:Hide(); return end

	pcall(Q.SnapshotRatings)
	-- Always prefer real live ratings; only fall back to sample preview ratings when
	-- testing/unlocked and the character has zero visible rows yet.
	local data = Q.ReadRatings(false)
	local w = c.width or 240
	local rowH = c.height or 22
	local sp = c.spacing or 2
	local iconSz = c.specIcon and math.max(10, rowH - 4) or 0

	if data.unified then
		local mainRows, altRows = data.mainRows or {}, data.altRows or {}
		if #mainRows == 0 and isTest then
			data = Q.ReadRatings(true)
			mainRows, altRows = data.mainRows or {}, data.altRows or {}
		elseif #altRows == 0 and isTest then
			local sample = Q.ReadRatings(true)
			altRows = sample.altRows or {}
		end
		local cols = data.cols or {}
		if #cols == 0 or (#mainRows == 0 and #altRows == 0) then h:Hide(); return end

		local numCols = #cols
		local maxShare = (numCols == 1 and 0.34) or (numCols == 2 and 0.48) or (numCols == 3 and 0.58) or (numCols == 4 and 0.65) or 0.70
		local colW = math.max(38, math.floor((w - 14) * maxShare / numCols))

		local function StyleRow(r, isHeader, showIcon)
			r:SetSize(w, rowH)
			local lLeft = (showIcon and iconSz > 0) and (6 + iconSz + 5) or 6
			r.label:ClearAllPoints()
			r.label:SetPoint("LEFT", r, "LEFT", lLeft, 0)
			ns.ApplyText(r.label, c.labelStyle)
			r.label:SetWidth(math.max(30, w - lLeft - colW * numCols - 8))
			r.label:SetWordWrap(false)
			for k = 1, 5 do
				local fs = r.cells[k]
				ns.ApplyText(fs, isHeader and c.labelStyle or c.textStyle)
				fs:ClearAllPoints()
				local rightOff = -6 - (numCols - k) * colW
				fs:SetPoint("RIGHT", r, "RIGHT", rightOff, 0)
				fs:SetWidth(colW - 4)
				fs:SetWordWrap(false)
				fs:SetShown(k <= numCols)
			end
		end

		local y = 4
		local hr = RatingsHeaderRow()
		if c.header then
			hr:ClearAllPoints()
			hr:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -y)
			StyleRow(hr, true, true)
			hr.label:SetText(c.showAllSpecs and "Spec" or "Character")
			for k = 1, numCols do hr.cells[k]:SetText(cols[k].label) end
			hr:Show()
			y = y + rowH + sp
		else
			hr:Hide()
		end

		local idx = 0
		for _, mr in ipairs(mainRows) do
			idx = idx + 1
			local r = ratingRows[idx] or CreateRatingRow(idx)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -y)
			local showIcon = c.specIcon and mr.icon ~= nil
			r.icon:SetSize(math.max(iconSz, 1), math.max(iconSz, 1))
			r.icon:ClearAllPoints()
			r.icon:SetPoint("LEFT", 6, 0)
			r.icon:SetTexture(mr.icon)
			r.icon:SetShown(showIcon)
			StyleRow(r, false, showIcon)
			if mr.class then
				r.label:SetText("|cff" .. ClassHex(mr.class) .. mr.name .. "|r")
			elseif mr.active then
				r.label:SetText(mr.name)
			else
				r.label:SetText("|cffc0bdb4" .. mr.name .. "|r")
			end
			for k = 1, numCols do
				local key = cols[k].key
				local v = mr.vals[key]
				if v == nil then
					r.cells[k]:SetText("")
				else
					r.cells[k]:SetText(FormatRatingValue(v, c, mr.ranks and mr.ranks[key]))
				end
			end
			r:Show()
			y = y + rowH + sp
		end

		if #altRows > 0 then
			if #mainRows > 0 then
				h.sep:ClearAllPoints()
				h.sep:SetPoint("TOPLEFT", h, "TOPLEFT", 6, -y - 1)
				h.sep:SetPoint("TOPRIGHT", h, "TOPRIGHT", -6, -y - 1)
				h.sep:SetHeight(1)
				h.sep:Show()
				y = y + 5
			else
				h.sep:Hide()
			end
			if c.header then
				idx = idx + 1
				local r = ratingRows[idx] or CreateRatingRow(idx)
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -y)
				r.icon:Hide()
				StyleRow(r, true, false)
				r.label:SetText("|cff9e9a8eAlts|r")
				for k = 1, numCols do r.cells[k]:SetText("") end
				r:Show()
				y = y + rowH + sp
			end
			for _, ar in ipairs(altRows) do
				idx = idx + 1
				local r = ratingRows[idx] or CreateRatingRow(idx)
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -y)
				r.icon:Hide()
				StyleRow(r, false, false)
				r.label:SetText("|cff" .. ClassHex(ar.class) .. ar.name .. "|r")
				local inlineSz = math.max(10, math.min(rowH - 4, (c.textStyle and c.textStyle.size or 13) + 1))
				for k = 1, numCols do
					local key = cols[k].key
					local specIc = c.specIcon and ar.icons and ar.icons[key] or nil
					r.cells[k]:SetText(FormatRatingValue(ar.vals[key], c, ar.ranks and ar.ranks[key], specIc, inlineSz))
				end
				r:Show()
				y = y + rowH + sp
			end
		else
			h.sep:Hide()
		end

		for i = idx + 1, #ratingRows do ratingRows[i]:Hide() end
		h:SetSize(w, math.max(rowH + 8, y - sp + 4))
		h:Show()
		return
	end

	local hasSpec = #data.specRows > 0 and #data.specCols > 0
	local hasChar = #data.charRows > 0
	local totalRows = #data.specRows + #data.charRows
	if totalRows == 0 and isTest then
		data = Q.ReadRatings(true)
		hasSpec = #data.specRows > 0 and #data.specCols > 0
		hasChar = #data.charRows > 0
		totalRows = #data.specRows + #data.charRows
	end
	if totalRows == 0 then h:Hide(); return end

	local numCols = hasSpec and #data.specCols or 1
	local colW = math.max(48, math.floor(w * (numCols == 2 and 0.25 or 0.34)))

	local function StyleRow(r, isHeader, showIcon)
		r:SetSize(w, rowH)
		local lLeft = (showIcon and iconSz > 0) and (6 + iconSz + 5) or 6
		r.label:ClearAllPoints()
		r.label:SetPoint("LEFT", r, "LEFT", lLeft, 0)
		ns.ApplyText(r.label, isHeader and c.labelStyle or c.labelStyle)
		r.label:SetWidth(math.max(30, w - lLeft - colW * numCols - 8))
		r.label:SetWordWrap(false)
		for k = 1, 5 do
			local fs = r.cells[k]
			ns.ApplyText(fs, isHeader and c.labelStyle or c.textStyle)
			fs:ClearAllPoints()
			local rightOff = -6 - (numCols - k) * colW
			fs:SetPoint("RIGHT", r, "RIGHT", rightOff, 0)
			fs:SetWidth(colW - 4)
			fs:SetWordWrap(false)
			fs:SetShown(k <= numCols)
		end
	end

	local y = 4
	local hr = RatingsHeaderRow()
	if c.header then
		hr:ClearAllPoints()
		hr:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -y)
		StyleRow(hr, true, hasSpec)
		hr.label:SetText(hasSpec and "Spec" or "Bracket")
		if hasSpec then
			for k = 1, numCols do hr.cells[k]:SetText(data.specCols[k].label) end
		else
			hr.cells[1]:SetText("Rating")
		end
		hr:Show()
		y = y + rowH + sp
	else
		hr:Hide()
	end

	local idx = 0
	if hasSpec then
		for _, sr in ipairs(data.specRows) do
			idx = idx + 1
			local r = ratingRows[idx] or CreateRatingRow(idx)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -y)
			r.icon:SetSize(math.max(iconSz, 1), math.max(iconSz, 1))
			r.icon:ClearAllPoints()
			r.icon:SetPoint("LEFT", 6, 0)
			r.icon:SetTexture(sr.icon)
			r.icon:SetShown(c.specIcon and sr.icon ~= nil)
			StyleRow(r, false, true)
			if sr.active then
				r.label:SetText(sr.name)
			else
				r.label:SetText("|cffc0bdb4" .. sr.name .. "|r")
			end
			for k = 1, numCols do
				local col = data.specCols[k]
				r.cells[k]:SetText(FormatRatingValue(sr.vals[col.key], c, sr.ranks and sr.ranks[col.key]))
			end
			r:Show()
			y = y + rowH + sp
		end
	end

	if hasSpec and hasChar then
		h.sep:ClearAllPoints()
		h.sep:SetPoint("TOPLEFT", h, "TOPLEFT", 6, -y - 1)
		h.sep:SetPoint("TOPRIGHT", h, "TOPRIGHT", -6, -y - 1)
		h.sep:SetHeight(1)
		h.sep:Show()
		y = y + 5
	else
		h.sep:Hide()
	end

	if hasChar then
		for _, cr in ipairs(data.charRows) do
			idx = idx + 1
			local r = ratingRows[idx] or CreateRatingRow(idx)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -y)
			local showIcon = c.specIcon and cr.icon ~= nil
			r.icon:SetSize(math.max(iconSz, 1), math.max(iconSz, 1))
			r.icon:ClearAllPoints()
			r.icon:SetPoint("LEFT", 6, 0)
			r.icon:SetTexture(cr.icon)
			r.icon:SetShown(showIcon)
			StyleRow(r, false, showIcon)
			r.label:SetText(cr.label)
			if numCols == 2 then
				r.cells[1]:SetText("")
				r.cells[2]:SetText(FormatRatingValue(cr.rating, c, cr.rank))
			else
				r.cells[1]:SetText(FormatRatingValue(cr.rating, c, cr.rank))
			end
			r:Show()
			y = y + rowH + sp
		end
	end

	for i = idx + 1, #ratingRows do ratingRows[i]:Hide() end
	h:SetSize(w, math.max(rowH + 8, y - sp + 4))
	h:Show()
end

function Q:Init()
	Q.RestoreVolume() -- left over from a /reload or logout while the sound was playing
	Q.ApplyPopMute()
	local h = CreateFrame("Frame", "StinkieUI_QueueInfo", UIParent)
	h:SetFrameStrata("MEDIUM")
	h.bg = h:CreateTexture(nil, "BACKGROUND")
	h.bg:SetAllPoints()
	ns.CreateBackdrop(h, 0)
	h:Hide()
	Q.holder = h
	ns:RegisterMover("queueInfo", h, "Queue Time & MMR",
		function() return cfg().point end,
		function(p) cfg().point = p end)

	local rh = CreateFrame("Frame", "StinkieUI_Ratings", UIParent)
	rh:SetFrameStrata("MEDIUM")
	rh.bg = rh:CreateTexture(nil, "BACKGROUND")
	rh.bg:SetAllPoints()
	rh.sep = rh:CreateTexture(nil, "ARTWORK")
	rh.sep:Hide()
	ns.CreateBackdrop(rh, 0)
	rh:Hide()
	Q.ratingsHolder = rh
	ns:RegisterMover("pvpRatings", rh, "PvP Ratings",
		function() return rcfg().point end,
		function(p) rcfg().point = p end)

	Q.ticker = CreateFrame("Frame")
	local acc = 0
	Q.ticker:SetScript("OnUpdate", function(_, dt)
		acc = acc + dt
		if acc >= 1 then acc = 0; Q:Update() end
	end)
	Q.ticker:Hide()
	local function Track() local ok, err = pcall(Q.Track); if not ok then ns.Error(err) end end
	local function RefreshRatings()
		if not (cfg().enabled and rcfg().enabled) then return end
		pcall(Q.SnapshotRatings)
		pcall(Q.UpdateRatings, Q)
	end
	ns:On("UPDATE_BATTLEFIELD_STATUS", function() Track(); Q:Update(); RefreshRatings() end)
	ns:On("PVP_RATED_STATS_UPDATE", RefreshRatings)
	ns:On("PLAYER_SPECIALIZATION_CHANGED", function(_, unit)
		if ns.issecret(unit) or (unit ~= nil and unit ~= "player") then return end
		if cfg().enabled and rcfg().enabled and RequestRatedInfo then pcall(RequestRatedInfo) end
		RefreshRatings()
	end)
	ns:On("PLAYER_ENTERING_WORLD", function()
		Track(); Q:Update()
		if cfg().enabled and rcfg().enabled and RequestRatedInfo then pcall(RequestRatedInfo) end
		RefreshRatings()
	end)
	ns:On("ZONE_CHANGED_NEW_AREA", function() Track(); Q:Update(); RefreshRatings() end)
	table.insert(ns.lockCallbacks, function() Q:Update(); Q:UpdateRatings() end)
	Q.holder.SUIActive = cfg().enabled and true or false
	Q:Layout()
	Q:Update()
	Q:LayoutRatings()
	Q:UpdateRatings()
	HookEye()
	pcall(Q.ApplyEye)
end

function Q:Refresh()
	if not Q.holder then return end
	Q.ApplyPopMute()
	pcall(Q.ApplyEye)
	Q.holder.SUIActive = cfg().enabled and true or false
	Q:Layout()
	Q:Update()
	if cfg().enabled and rcfg().enabled and RequestRatedInfo then pcall(RequestRatedInfo) end
	Q:LayoutRatings()
	Q:UpdateRatings()
end

ns:RegisterModule("QueueInfo", Q)
