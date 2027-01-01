-- StinkieUI: who is a healer. Sources, best first:
--   1. group role (party/raid members),
--   2. the battleground scoreboard (enemy specs learned before the gates open),
--   3. inspecting nearby players (town, open world), one at a time, out of combat only.
-- Anything Blizzard returns as secret is treated as unknown.
local _, ns = ...

local R = {}
ns.Roles = R

local issecret = ns.issecret
local function readable(v) return not issecret(v) and v ~= nil end -- secret check first: secrets are never compared

local byGUID = {}   -- guid -> role from an inspect
local iconByGUID = {} -- guid -> spec icon from an inspect
local specByGUID = {} -- guid -> specID from an inspect
local timeByGUID = {} -- guid -> GetTime() when last inspected (so respecs refresh)
local SPEC_TTL = 60
local cacheCount = 0
local MAX_CACHE = 800
local callbacks = {}

local function RememberInspect(guid, role, icon, specID)
	if not byGUID[guid] and not specByGUID[guid] then
		cacheCount = cacheCount + 1
		if cacheCount > MAX_CACHE then
			wipe(byGUID)
			wipe(iconByGUID)
			wipe(specByGUID)
			wipe(timeByGUID)
			cacheCount = 1
		end
	end
	if readable(role) then byGUID[guid] = role end
	if readable(icon) then iconByGUID[guid] = icon end
	if readable(specID) and specID > 0 then specByGUID[guid] = specID end
	timeByGUID[guid] = GetTime and GetTime() or 0
end

function R:OnChange(fn) table.insert(callbacks, fn) end
local function Changed()
	for _, fn in ipairs(callbacks) do fn() end
end

function R.GetRole(unit)
	if not unit then return nil end
	-- A class with no healing spec (Warrior, Mage, Rogue, Hunter, Warlock, DK, DH) can never be a healer.
	local canHeal = (not ns.CanHeal) or ns.CanHeal(unit)
	-- Inside Arena, never trust stale town inspects or laggy Shuffle group roles for enemy players;
	-- Nameplates/Arena use live Arena opponent specs instead.
	local instType = IsInInstance and select(2, IsInInstance())
	if instType == "arena" then
		local hostile = UnitCanAttack and UnitCanAttack("player", unit)
		if not issecret(hostile) and hostile then return nil end
	end
	local role = UnitGroupRolesAssigned(unit)
	if readable(role) and role ~= "NONE" then
		if role == "HEALER" and not canHeal then return "DAMAGER" end
		return role
	end
	local guid = UnitGUID(unit)
	if readable(guid) and byGUID[guid] then
		local t = timeByGUID[guid]
		local age = (t and GetTime) and (GetTime() - t) or 0
		if age <= SPEC_TTL * 5 then
			local cached = byGUID[guid]
			if cached == "HEALER" and not canHeal then return "DAMAGER" end
			return cached
		end
	end
	if ns.BGEnemies and ns.BGEnemies.RoleForUnit then
		local r = ns.BGEnemies.RoleForUnit(unit)
		if r then
			if r == "HEALER" and not canHeal then return "DAMAGER" end
			return r
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Inspect queue
---------------------------------------------------------------------------
local queue, queued = {}, {}
local pending -- { unit, guid, time }
local ticker -- hidden OnUpdate frame; sleeps when queue and pending are both empty

local function SyncTicker()
	if ticker then ticker:SetShown(#queue > 0 or pending ~= nil) end
end

-- Spec icon or spec ID for a unit learned by inspecting.
function R.GetSpecIcon(unit)
	if not unit then return nil end
	local guid = UnitGUID(unit)
	if readable(guid) and iconByGUID[guid] then return iconByGUID[guid] end
	return nil
end

function R.GetSpecID(unit)
	if not unit then return nil end
	local guid = UnitGUID(unit)
	if readable(guid) and specByGUID[guid] then return specByGUID[guid] end
	return nil
end

local function NeedsInspect(unit, guid, forSpec, allowRefresh)
	if not byGUID[guid] then return true end
	if forSpec and not (iconByGUID[guid] and specByGUID[guid]) then return true end
	local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)
	if readable(role) and role ~= "NONE" and byGUID[guid] ~= role then return true end
	local t = timeByGUID[guid]
	if not t or ((GetTime and GetTime() or 0) - t) >= SPEC_TTL then return true end
	return false
end

local function EnqueueUnit(unit, forSpec, allowRefresh)
	local isPlayer = UnitIsPlayer(unit)
	if not readable(isPlayer) or not isPlayer then return end
	local guid = UnitGUID(unit)
	if not readable(guid) or not NeedsInspect(unit, guid, forSpec, allowRefresh) or queued[guid] or #queue >= 40 then return end
	queued[guid] = true
	table.insert(queue, { unit = unit, guid = guid, refresh = allowRefresh and true or false })
	SyncTicker()
end

function R.Request(unit, forSpec)
	local np = ns.db.nameplates
	if not (np.inspectHealers or (forSpec and (np.specIcons or np.specIconsFriendly))) then return end
	EnqueueUnit(unit, forSpec)
end

-- Politely inspects party or raid teammates out of combat so M+ and Raid History record real specs.
function R.RequestGroup()
	if IsInRaid and IsInRaid() then
		local n = GetNumGroupMembers and GetNumGroupMembers() or 0
		for i = 1, n do
			local u = "raid" .. i
			local isSelf = UnitIsUnit and UnitIsUnit(u, "player")
			if UnitExists(u) and not (readable(isSelf) and isSelf) then EnqueueUnit(u, true, true) end
		end
	elseif IsInGroup and IsInGroup() then
		for i = 1, 4 do
			local u = "party" .. i
			if UnitExists(u) then EnqueueUnit(u, true, true) end
		end
	end
end

local function Busy()
	if InCombatLockdown() then return true end
	-- don't fight the player's own inspect window
	if InspectFrame and InspectFrame:IsShown() then return true end
	local _, instanceType = IsInInstance()
	if instanceType == "arena" or instanceType == "pvp" then return true end
	return false
end

local function Next()
	if pending and GetTime() - pending.time < 4 then return end
	pending = nil
	if Busy() then SyncTicker(); return end
	while #queue > 0 do
		local item = table.remove(queue, 1)
		queued[item.guid] = nil
		local u = item.unit
		local guid = UnitExists(u) and UnitGUID(u)
		if readable(guid) and guid == item.guid and NeedsInspect(u, guid, true, item.refresh) then
			local ok, can = pcall(CanInspect, u)
			if ok and readable(can) and can then
				pending = { unit = u, guid = guid, time = GetTime() }
				NotifyInspect(u)
				return
			end
		end
	end
	SyncTicker()
end

function R:Init()
	local f = CreateFrame("Frame")
	f:RegisterEvent("INSPECT_READY")
	f:RegisterEvent("PLAYER_ENTERING_WORLD")
	f:SetScript("OnEvent", function(_, event, guid)
		if event == "PLAYER_ENTERING_WORLD" then
			local inst = IsInInstance and select(2, IsInInstance())
			if inst == "arena" or inst == "pvp" then
				-- Wipe stale town inspects and queued town work on entering PvP so respecs never cause
				-- false healer marks and the inspect ticker sleeps during matches.
				wipe(byGUID)
				wipe(iconByGUID)
				wipe(specByGUID)
				wipe(timeByGUID)
				wipe(queue)
				wipe(queued)
				pending = nil
				cacheCount = 0
				SyncTicker()
			end
			return
		end
		if not (pending and readable(guid) and guid == pending.guid) then return end
		local u = pending.unit
		pending = nil
		local uguid = UnitExists(u) and UnitGUID(u)
		if readable(uguid) and uguid == guid then
			local specID = GetInspectSpecialization and GetInspectSpecialization(u)
			if readable(specID) and specID > 0 and GetSpecializationInfoByID then
				local _, _, _, icon, role = GetSpecializationInfoByID(specID)
				RememberInspect(guid, role, icon, specID)
				Changed()
			end
		end
		if not (InspectFrame and InspectFrame:IsShown()) then ClearInspectPlayer() end
		SyncTicker()
	end)
	ticker = CreateFrame("Frame")
	ticker:Hide()
	local elapsed = 0
	ticker:SetScript("OnUpdate", ns.Timed("Healer inspects", function(_, dt)
		elapsed = elapsed + dt
		if elapsed < 1.5 then return end
		elapsed = 0
		Next()
	end))
	SyncTicker()
end

ns:RegisterModule("Roles", R)
