-- StinkieUI: miscellaneous. GCD History (a strip of the spells you just cast, sliding along as
-- you cast more), APM (your casts per minute), Auto-Confirm Decor Purchases (skips the "are you sure" popup when buying
-- housing decor from a vendor) and small errands: quests, repairs, junk and releasing in PvP.
local _, ns = ...

local MISC = {}
ns.Misc = MISC

local issecret = ns.issecret
local function gcfg() return ns.db.misc.gcd end
local function dcfg() return ns.db.misc.decor end
local function qcfg() return ns.db.misc.quickBuy end
local function acfg() return ns.db.misc.auto end
local function tpcfg() return ns.db.misc.mplusTeleport end
local function brcfg() return ns.db.misc.battleRes end
local function rcfg() return ns.db.misc.reminders end

---------------------------------------------------------------------------
-- GCD History
-- Your own casts are readable (UNIT_SPELLCAST_SUCCEEDED for "player"). If a spell's ID is ever
-- secret, its icon still shows (the texture call accepts secrets); the ignore list just can't
-- match it.
---------------------------------------------------------------------------
local holder
local icons = {}      -- active entries, newest first: { frame, born, x, y }
local pool = {}
local lastCast

local function Step()
	local c = gcfg()
	return c.size + c.spacing
end

local function Offset(index)
	local c = gcfg()
	local d = (index - 1) * Step()
	if c.direction == "LEFT" then return -d, 0
	elseif c.direction == "UP" then return 0, d
	elseif c.direction == "DOWN" then return 0, -d end
	return d, 0
end

local function LayoutHolder()
	local c = gcfg()
	local long = c.count * c.size + (c.count - 1) * c.spacing
	if c.direction == "UP" or c.direction == "DOWN" then
		holder:SetSize(c.size, long)
	else
		holder:SetSize(long, c.size)
	end
	ns:ApplyPoint(holder, c.point)
end

-- the first icon sits at the end the strip grows from
local function Origin()
	local c = gcfg()
	if c.direction == "LEFT" then return "RIGHT"
	elseif c.direction == "UP" then return "BOTTOM"
	elseif c.direction == "DOWN" then return "TOP" end
	return "LEFT"
end

local function Acquire()
	local f = table.remove(pool)
	if not f then
		f = CreateFrame("Frame", nil, holder)
		f.icon = f:CreateTexture(nil, "ARTWORK")
		f.icon:SetAllPoints()
		f.mark = f:CreateTexture(nil, "OVERLAY")
		f.mark:SetAllPoints()
		f.mark:SetColorTexture(0.9, 0.1, 0.1, 0.45)
		ns.IconBorder(f)
	end
	local c = gcfg()
	f:SetSize(c.size, c.size)
	ns.ZoomIcon(f.icon)
	f:SetAlpha(1)
	f:Show()
	return f
end

local function Release(entry)
	entry.frame:Hide()
	entry.frame:ClearAllPoints()
	table.insert(pool, entry.frame)
end

local function Place(entry, x, y)
	entry.x, entry.y = x, y
	entry.frame:ClearAllPoints()
	local o = Origin()
	entry.frame:SetPoint(o, holder, o, x, y)
end

local function Ignored(spellID)
	if issecret(spellID) or type(spellID) ~= "number" then return false end
	for _, id in ipairs(gcfg().ignore or {}) do
		if id == spellID then return true end
	end
	return false
end

function MISC.AddCast(spellID, interrupted)
	if not holder then return end
	local c = gcfg()
	if not issecret(spellID) and Ignored(spellID) then return end
	local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
	if not issecret(tex) and tex == nil then return end
	local f = Acquire()
	f.icon:SetTexture(tex)
	f.mark:SetShown(interrupted and true or false)
	-- the new icon appears one step "before" the origin and slides in
	local sx, sy = Offset(0)
	local entry = { frame = f, born = GetTime() }
	Place(entry, sx, sy)
	table.insert(icons, 1, entry)
	while #icons > c.count do Release(table.remove(icons)) end
	if MISC.Animate then holder:SetScript("OnUpdate", MISC.Animate) end
end

local function Animate(self, elapsed)
	-- nothing on screen: stop running every frame until the next cast
	if #icons == 0 then self:SetScript("OnUpdate", nil) return end
	local c = gcfg()
	local now = GetTime()
	local k = math.min(1, (elapsed or 0.016) * 12)
	for i = #icons, 1, -1 do
		local e = icons[i]
		local age = now - e.born
		if age >= c.duration then
			Release(table.remove(icons, i))
		else
			local tx, ty = Offset(i)
			local x = e.x + (tx - e.x) * k
			local y = e.y + (ty - e.y) * k
			if math.abs(tx - x) < 0.5 then x = tx end
			if math.abs(ty - y) < 0.5 then y = ty end
			if x ~= e.x or y ~= e.y then Place(e, x, y) end
			-- fade during the last second, and fade in over the first 0.15s
			local a = 1
			if age > c.duration - 1 then a = c.duration - age end
			if age < 0.15 then a = math.min(a, age / 0.15) end
			e.frame:SetAlpha(math.max(0, a))
		end
	end
end

-- where: always | combat | pvp
local function ShouldShow(where, forced)
	if forced then return true end
	if where == "combat" then return UnitAffectingCombat("player") and true or false end
	if where == "pvp" then
		local _, kind = IsInInstance()
		return kind == "arena" or kind == "pvp"
	end
	return true
end

local function UpdateShown()
	if not holder then return end
	holder.SUIActive = gcfg().enabled -- no mover box while it's off
	holder:SetShown(gcfg().enabled and ShouldShow(gcfg().where, ns.unlocked or MISC.testing))
end
MISC.UpdateGCDShown = UpdateShown

local function OnCast(event, unit, castGUID, spellID)
	if unit ~= "player" or not gcfg().enabled then return end
	if not issecret(castGUID) and castGUID ~= nil then
		if castGUID == lastCast then return end
		lastCast = castGUID
	end
	MISC.AddCast(spellID, false)
end

local function OnInterrupted(event, unit, castGUID, spellID)
	if unit ~= "player" or not gcfg().enabled or not gcfg().showInterrupted then return end
	MISC.AddCast(spellID, true)
end

-- Preview: a few Warlock spells, one every 0.7s.
local TEST_SPELLS = { 686, 172, 980, 5782, 6789, 30283, 17962, 116858 }
function MISC.TestGCD()
	if not holder then return end
	MISC.testing = true
	UpdateShown()
	for i, id in ipairs(TEST_SPELLS) do
		C_Timer.After((i - 1) * 0.7, function() MISC.AddCast(id, i == 4) end)
	end
	C_Timer.After(#TEST_SPELLS * 0.7 + gcfg().duration, function()
		MISC.testing = false
		UpdateShown()
	end)
end

local function InitGCD()
	holder = CreateFrame("Frame", "StinkieUI_GCDHistory", UIParent)
	holder:SetFrameStrata("MEDIUM")
	LayoutHolder()
	MISC.Animate = ns.Timed("GCD History", Animate)
	ns:RegisterMover("gcdHistory", holder, "GCD History",
		function() return gcfg().point end,
		function(p) gcfg().point = p end)
	-- player-only registration, so other units' casts never wake this up
	local events = CreateFrame("Frame")
	events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	events:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
	events:SetScript("OnEvent", function(_, event, ...)
		if event == "UNIT_SPELLCAST_SUCCEEDED" then OnCast(event, ...) else OnInterrupted(event, ...) end
	end)
	ns:On("PLAYER_REGEN_DISABLED", UpdateShown)
	ns:On("PLAYER_REGEN_ENABLED", UpdateShown)
	ns:On("PLAYER_ENTERING_WORLD", UpdateShown)
	table.insert(ns.lockCallbacks, UpdateShown)
	UpdateShown()
end

---------------------------------------------------------------------------
-- APM: your actions per minute, counted from your own successful casts (auto attacks and auto
-- shots left out) or from your key presses. The number is the casts of the last few seconds scaled to a minute; next to it
-- the average over the current fight, or the last one once it's over.
---------------------------------------------------------------------------
local function apcfg() return ns.db.misc.apm end
local APM = { times = {} }
MISC.APM = APM
local AUTO = { [6603] = true, [75] = true } -- Auto Attack, Auto Shot
APM.SAMPLE = "42"
APM.SAMPLE_FIGHT = "38"

local function KeyList()
	local keys = {}
	for c = string.byte("A"), string.byte("Z") do keys[#keys + 1] = string.char(c) end
	for i = 0, 9 do keys[#keys + 1] = tostring(i); keys[#keys + 1] = "NUMPAD" .. i end
	for i = 1, 12 do keys[#keys + 1] = "F" .. i end
	for _, k in ipairs({ "SPACE", "TAB", "ENTER", "BACKSPACE", "ESCAPE", "UP", "DOWN", "LEFT", "RIGHT",
		"INSERT", "DELETE", "HOME", "END", "PAGEUP", "PAGEDOWN", "NUMPADPLUS", "NUMPADMINUS",
		"NUMPADMULTIPLY", "NUMPADDIVIDE", "NUMPADDECIMAL", "-", "=", "[", "]", ";", "'", ",", ".", "/",
		"`", "\\", "BUTTON3", "BUTTON4", "BUTTON5" }) do keys[#keys + 1] = k end
	local ok = {}
	for _, k in ipairs(keys) do
		local fine, down = pcall(IsKeyDown, k)
		if fine and (down == true or down == false or down == nil) then ok[#ok + 1] = k end
	end
	return ok
end

APM.down = {}
APM.head = 1
APM.tail = 0
APM._timesRef = APM.times

local function SyncAPMBounds()
	if APM.times ~= APM._timesRef then
		APM._timesRef = APM.times
		APM.head = 1
		APM.tail = #APM.times
	end
end

function APM.Add(spellID, now)
	if spellID ~= nil and not issecret(spellID) and AUTO[spellID] then return end
	SyncAPMBounds()
	APM.tail = APM.tail + 1
	APM.times[APM.tail] = now
	if APM.fightStart then APM.fightCount = APM.fightCount + 1 end
end

function APM.PollKeys(now)
	if not APM.keyList then APM.keyList = KeyList() end
	local down = APM.down
	if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then
		if next(down) ~= nil then wipe(down) end
		return
	end
	for i = 1, #APM.keyList do
		local k = APM.keyList[i]
		local d = IsKeyDown(k) and true or false
		if d and not down[k] then APM.Add(nil, now) end
		down[k] = d or nil
	end
end

local function WantKeys()
	local c = apcfg()
	return c.enabled and c.count == "keys" and (ShouldShow(c.where, ns.unlocked) or APM.fightStart ~= nil)
end

-- its own frame, so polling stops whenever key presses are off or APM is hidden (no combat rules involved)
function APM.ApplyKeys()
	local want = WantKeys() and true or false
	if not APM.keys then
		if not want then return end
		APM.keys = CreateFrame("Frame", nil, UIParent)
		-- 50 times a second is enough to see a tap, and at high frame rates it's far fewer checks
		local since = 0
		APM.keys:SetScript("OnUpdate", function(_, dt)
			since = since + dt
			if since < 0.02 then return end
			since = 0
			APM.PollKeys(GetTime())
		end)
	end
	if want and not APM.keysOn then wipe(APM.down) end
	APM.keys:SetShown(want)
	APM.keysOn = want
end

function APM.Current(now)
	SyncAPMBounds()
	local t, window = APM.times, apcfg().window
	local cutoff = now - window
	local head = APM.head or 1
	local tail = APM.tail or 0
	while head <= tail and (t[head] == nil or t[head] < cutoff) do
		t[head] = nil
		head = head + 1
	end
	if head > tail then
		if next(t) ~= nil then wipe(t) end
		head = 1
		tail = 0
	elseif head > 256 then
		-- Compact occasionally instead of O(N) table.remove(t, 1) on every drop
		local j = 0
		for i = head, tail do
			if t[i] ~= nil then j = j + 1; t[j] = t[i] end
			t[i] = nil
		end
		head = 1
		tail = j
	end
	APM.head = head
	APM.tail = tail
	local count = tail >= head and (tail - head + 1) or 0
	return math.floor(count * 60 / window + 0.5)
end

-- nil for the first few seconds of a fight, when one cast would read as a huge number
function APM.FightAverage(now)
	if not APM.fightStart then return APM.lastFight end
	local secs = now - APM.fightStart
	if secs < 5 then return APM.lastFight end
	return math.floor(APM.fightCount * 60 / secs + 0.5)
end

function APM.StartFight(now) APM.fightStart, APM.fightCount = now, 0 end
function APM.EndFight(now)
	if not APM.fightStart then return end
	local secs = now - APM.fightStart
	if secs >= 5 then APM.lastFight = math.floor(APM.fightCount * 60 / secs + 0.5) end
	APM.fightStart = nil
end

function APM.Text(now)
	SyncAPMBounds()
	local c = apcfg()
	local cur, fight
	if ns.unlocked and APM.tail < APM.head then
		cur, fight = APM.SAMPLE, APM.SAMPLE_FIGHT -- something to place it by
	else
		cur, fight = APM.Current(now), APM.FightAverage(now)
	end
	local s = (c.label and "APM " or "") .. cur
	if c.showFight and fight then s = s .. "  |cff999999fight " .. fight .. "|r" end
	return s
end

function APM.Paint()
	if not APM.frame then return end
	APM.frame.text:SetText(APM.Text(GetTime()))
end

function APM.Layout()
	local f, c = APM.frame, apcfg()
	ns.ApplyText(f.text, c.textStyle)
	local size = c.textStyle.size or 16
	f:SetSize(size * 8, size + 8)
	f.text:ClearAllPoints()
	f.text:SetPoint("CENTER")
	ns:ApplyPoint(f, c.point)
end

function APM.UpdateShown()
	if not APM.frame then return end
	local on = apcfg().enabled
	APM.frame.SUIActive = on
	APM.frame:SetShown(on and ShouldShow(apcfg().where, ns.unlocked) or false)
	APM.ApplyKeys()
	APM.Paint()
end

local function InitAPM()
	local f = CreateFrame("Frame", "StinkieUI_APM", UIParent)
	f:SetFrameStrata("MEDIUM")
	f.text = f:CreateFontString(nil, "OVERLAY")
	APM.frame = f
	APM.Layout()
	ns:RegisterMover("apm", f, "APM",
		function() return apcfg().point end,
		function(p) apcfg().point = p end)
	-- the number moves while you're idle too (old casts drop out), so repaint twice a second
	local acc = 0
	f:SetScript("OnUpdate", function(_, dt)
		acc = acc + dt
		if acc < 0.5 then return end
		acc = 0
		APM.Paint()
	end)
	local events = CreateFrame("Frame")
	events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	events:SetScript("OnEvent", function(_, _, unit, _, spellID)
		if unit == "player" and apcfg().enabled and apcfg().count ~= "keys" and (APM.frame:IsShown() or APM.fightStart ~= nil) then
			APM.Add(spellID, GetTime())
		end
	end)
	ns:On("PLAYER_REGEN_DISABLED", function() APM.StartFight(GetTime()); APM.UpdateShown() end)
	ns:On("PLAYER_REGEN_ENABLED", function() APM.EndFight(GetTime()); APM.UpdateShown() end)
	ns:On("PLAYER_ENTERING_WORLD", APM.UpdateShown)
	table.insert(ns.lockCallbacks, APM.UpdateShown)
	APM.UpdateShown()
	APM.ApplyKeys()
end

---------------------------------------------------------------------------
-- Auto-Confirm Decor Purchases
-- Blizzard asks for confirmation on non-refundable, currency/item-cost and expensive vendor
-- purchases. For housing decor only, this buys right away and closes the popup. It runs inside
-- your own click on the vendor (the popup opens from that click), and never touches the
-- real-money shop.
---------------------------------------------------------------------------
local CONFIRM_POPUPS = {
	CONFIRM_PURCHASE_NONREFUNDABLE_ITEM = true,
	CONFIRM_PURCHASE_TOKEN_ITEM = true,
	CONFIRM_HIGH_COST_ITEM = true,
}

local function IsDecor(link)
	if type(link) ~= "string" then return false end
	if C_Item and C_Item.IsDecorItem then
		local ok, r = pcall(C_Item.IsDecorItem, link)
		if ok and r then return true end
	end
	if C_Item and C_Item.GetItemInfoInstant then
		local ok, _, _, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, link)
		local housing = Enum and Enum.ItemClass and Enum.ItemClass.Housing or 20
		if ok and classID == housing then return true end
	end
	return false
end
MISC.IsDecor = IsDecor

local function TotalCopper(index, count)
	if not (C_MerchantFrame and C_MerchantFrame.GetItemInfo) then return 0 end
	local info = C_MerchantFrame.GetItemInfo(index)
	if type(info) ~= "table" or type(info.price) ~= "number" then return 0 end
	local stack = (type(info.stackCount) == "number" and info.stackCount > 0) and info.stackCount or 1
	return info.price * math.max(1, (count or 1) / stack)
end

-- Putting an item that can still be refunded into the warband bank asks first.
local BANK_REFUND_POPUPS = {
	ACCOUNT_BANK_DEPOSIT_NO_REFUND_CONFIRM = true,
	ACCOUNT_BANK_DEPOSIT_ALL_NO_REFUND_CONFIRM = true,
}

-- Destroying higher-quality items asks you to type DELETE. Pre-fill the box without clicking confirm.
local DELETE_POPUPS = {
	DELETE_GOOD_ITEM = true,
	DELETE_GOOD_QUEST_ITEM = true,
}

function MISC.OnDeletePopup(which)
	if not (acfg().autoFillDelete and DELETE_POPUPS[which]) then return false end
	for i = 1, 4 do
		local f = _G["StaticPopup" .. i]
		if f and f:IsShown() and f.which == which then
			local eb = f.editBox or _G["StaticPopup" .. i .. "EditBox"]
			if eb and eb.SetText then
				eb:SetText(DELETE_ITEM_CONFIRM_STRING or "DELETE")
				return true
			end
		end
	end
	return false
end

-- Answers that popup with "yes": does the deposit the popup was asking about, then closes it.
-- data is what Blizzard gave the popup: the item, and the bank slot it was dropped on (if any).
function MISC.OnBankPopup(which, data)
	local q = qcfg()
	if not (q.enabled and q.bankRefund) then return false end
	local account = Enum.BankType and Enum.BankType.Account
	if not (account and C_Bank) then return false end
	local ok, done = pcall(function()
		if which == "ACCOUNT_BANK_DEPOSIT_ALL_NO_REFUND_CONFIRM" then
			C_Bank.AutoDepositItemsIntoBank(account)
			return true
		end
		if type(data) ~= "table" or not data.itemToDeposit then return false end
		if data.targetItemLocation then -- dropped on a slot: the item is still on the cursor
			local bag, slot = data.targetItemLocation:GetBagAndSlot()
			if not (bag and slot) then return false end
			C_Container.PickupContainerItem(bag, slot)
			return true
		end
		local bag, slot = data.itemToDeposit:GetItemLocation():GetBagAndSlot() -- right clicked in the bags
		if not (bag and slot) then return false end
		C_Container.UseContainerItem(bag, slot, nil, account, false)
		return true
	end)
	if not (ok and done) then return false end
	StaticPopup_Hide(which)
	return true
end

function MISC.OnPopup(which, data)
	if DELETE_POPUPS[which] then MISC.OnDeletePopup(which) return end
	if BANK_REFUND_POPUPS[which] then MISC.OnBankPopup(which, data) return end
	if not CONFIRM_POPUPS[which] then return end
	local c, q = dcfg(), qcfg()
	local every = q.enabled and q.skipConfirm -- every purchase, not only decor
	if not (every or c.enabled) then return end
	if not (MerchantFrame and MerchantFrame:IsShown()) then return end
	local index, count = MerchantFrame.itemIndex, MerchantFrame.count or 1
	if type(index) ~= "number" then return end
	local link = GetMerchantItemLink(index)
	local decor = c.enabled and IsDecor(link)
	if decor and (c.maxGold or 0) > 0 and TotalCopper(index, count) > c.maxGold * 10000 then decor = false end
	if not (every or decor) then return end
	StaticPopup_Hide(which)
	BuyMerchantItem(index, count)
	if decor and c.announce then
		ns:Print("Bought " .. (count > 1 and (count .. "x ") or "") .. link .. " (decor, confirmed for you).")
	elseif not decor and q.announce then
		ns:Print("Bought " .. (count > 1 and (count .. "x ") or "") .. tostring(link) .. ".")
	end
end

local function InitDecor()
	if type(StaticPopup_Show) ~= "function" then return end
	hooksecurefunc("StaticPopup_Show", function(which, _, _, data) MISC.OnPopup(which, data) end)
end

---------------------------------------------------------------------------
-- Quick Buy
-- Shift + right click on a vendor item opens a small box: type a number, or press Stack or Max,
-- then Buy. The box shows the total cost and is the confirmation: the purchase goes straight to
-- the vendor, so the game's own "are you sure" popups don't come up. Blizzard's stack-split box
-- (one stack at most, stackable items only) is closed in its favor.
---------------------------------------------------------------------------
local QB = {}
MISC.QuickBuy = QB
QB.MAX_CALLS = 250 -- purchases sent for one Buy, at most

-- free slots in the ordinary bags
function QB.FreeSlots()
	local free = 0
	for bag = 0, type(NUM_BAG_SLOTS) == "number" and NUM_BAG_SLOTS or 4 do
		local n, family = C_Container.GetContainerNumFreeSlots(bag)
		if type(n) == "number" and (family == nil or family == 0) then free = free + n end
	end
	return free
end

-- What a vendor slot sells: the price of one purchase ("bundle" items at a time), what else it
-- costs, and how many you could buy. afford: what your gold, currencies and the vendor's stock
-- allow. max: that, and what fits in your free bag slots.
function QB.Info(index)
	if type(index) ~= "number" or not (C_MerchantFrame and C_MerchantFrame.GetItemInfo) then return nil end
	local info = C_MerchantFrame.GetItemInfo(index)
	if type(info) ~= "table" or not info.name then return nil end
	local bundle = math.max(1, tonumber(info.stackCount) or 1)
	local maxStack = math.max(1, tonumber(GetMerchantItemMaxStack(index)) or 1)
	local price = tonumber(info.price) or 0
	local limit -- in purchases; nil = nothing limits it
	local function cap(n)
		n = math.max(0, math.floor(n))
		if not limit or n < limit then limit = n end
	end
	if price > 0 then cap(GetMoney() / price) end
	local costs = {}
	if info.hasExtendedCost then
		for i = 1, type(MAX_ITEM_COST) == "number" and MAX_ITEM_COST or 3 do
			local texture, value, link, currencyName = GetMerchantItemCostItem(index, i)
			if type(value) == "number" and value > 0 and (link or currencyName) then
				local have
				if currencyName then
					local cur = link and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfoFromLink and C_CurrencyInfo.GetCurrencyInfoFromLink(link)
					have = type(cur) == "table" and cur.quantity or nil
				else
					have = C_Item.GetItemCount(link, false, false, true)
				end
				costs[#costs + 1] = { value = value, texture = texture, name = currencyName or (type(link) == "string" and link:match("%[(.-)%]")) or "?" }
				if type(have) == "number" then cap(have / value) end
			end
		end
	end
	local stock = tonumber(info.numAvailable)
	if stock and stock >= 0 then cap(stock) end
	local stack = math.max(bundle, math.floor(maxStack / bundle) * bundle) -- the most one purchase call takes
	local fits = math.floor(QB.FreeSlots() * maxStack / bundle)
	local afford = limit or math.max(fits, stack / bundle)
	return {
		index = index, name = info.name, texture = info.texture, link = GetMerchantItemLink(index),
		bundle = bundle, stack = stack, price = price, costs = costs,
		afford = afford * bundle, max = math.min(afford, fits) * bundle,
	}
end

-- A typed number as one you can buy: whole purchases, no more than you can pay for.
function QB.Clamp(d, qty)
	qty = math.floor((tonumber(qty) or 0) / d.bundle) * d.bundle
	return math.max(0, math.min(qty, d.afford, QB.MAX_CALLS * d.stack))
end

function QB.CostText(d, qty)
	local n = qty / d.bundle
	local parts = {}
	if d.price > 0 then
		local copper = d.price * n
		local coins = C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString
		parts[#parts + 1] = coins and coins(copper) or (math.floor(copper / 10000) .. "g")
	end
	for _, c in ipairs(d.costs) do
		-- the currency's (or item's) icon after the number, as the vendor window shows it
		parts[#parts + 1] = (c.value * n) .. " " .. (c.texture and ("|T" .. c.texture .. ":14:14:0:0|t") or c.name)
	end
	if #parts == 0 then return "Free" end
	return table.concat(parts, ", ")
end

-- Buys qty of the item in that vendor slot, a stack at a time. Returns how many were asked for.
function QB.Buy(index, qty, link)
	local d = QB.Info(index)
	if not d or (link and d.link ~= link) then return 0 end -- the vendor's list changed under the box
	qty = QB.Clamp(d, qty)
	local left = qty
	while left > 0 do
		local n = math.min(left, d.stack)
		BuyMerchantItem(index, n)
		left = left - n
	end
	if qty > 0 and qcfg().announce then
		ns:Print("Bought " .. qty .. "x " .. tostring(d.link or d.name) .. " for " .. QB.CostText(d, qty) .. ".")
	end
	return qty
end

local function QBUpdate(f)
	local d = f.info
	local qty = QB.Clamp(d, f.edit:GetText())
	if qty > 0 then
		f.cost:SetText("Total: " .. QB.CostText(d, qty) .. (qty ~= tonumber(f.edit:GetText()) and ("  (buys " .. qty .. ")") or ""))
	elseif d.afford <= 0 then
		f.cost:SetText("You can't pay for one.")
	else
		f.cost:SetText(d.bundle > 1 and ("Sold " .. d.bundle .. " at a time.") or "Type how many.")
	end
end

local function QBCreate()
	local f = CreateFrame("Frame", "StinkieUIQuickBuy", UIParent)
	f:SetFrameStrata("DIALOG")
	f:SetSize(250, 150)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	f.bg:SetColorTexture(0.08, 0.07, 0.06, 0.96)
	ns.CreateBackdrop(f, 0)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(20, 20)
	f.icon:SetPoint("TOPLEFT", 10, -10)
	f.name = ns.CreateText(f, 13, "LEFT")
	f.name:SetPoint("LEFT", f.icon, "RIGHT", 6, 0)
	f.name:SetPoint("RIGHT", f, "RIGHT", -10, 0)
	f.name:SetWordWrap(false)

	local eb = CreateFrame("EditBox", nil, f)
	eb:SetSize(90, 22)
	eb:SetPoint("TOP", f, "TOP", 0, -40) -- the number has a row of its own, an arrow on each side
	eb:SetAutoFocus(false)
	ns.SetFont(eb, 13)
	eb:SetJustifyH("CENTER")
	if eb.SetNumeric then eb:SetNumeric(true) end
	if eb.SetMaxLetters then eb:SetMaxLetters(6) end
	eb.bg = eb:CreateTexture(nil, "BACKGROUND")
	eb.bg:SetAllPoints()
	eb.bg:SetColorTexture(0.15, 0.15, 0.17, 1)
	eb:SetScript("OnTextChanged", function() if f.info then QBUpdate(f) end end)
	eb:SetScript("OnEnterPressed", function() f.buy:GetScript("OnClick")(f.buy) end)
	eb:SetScript("OnEscapePressed", function() f:Hide() end)
	f.edit = eb

	-- the buttons light up under the mouse like the buttons in the options window's list
	local P = ns.BRAND.plum
	local function button(text, width)
		local b = ns.DialogButton(f)
		b:SetSize(width, 22)
		b.text:SetText(text)
		b:SetScript("OnEnter", function(self) self.bg:SetColorTexture(P[1] * 0.6, P[2] * 0.6, P[3] * 0.6, 1) end)
		b:SetScript("OnLeave", function(self) self.bg:SetColorTexture(0.15, 0.13, 0.11, 1) end)
		return b
	end
	local function set(n)
		eb:SetText(tostring(n))
		QBUpdate(f)
		eb:SetFocus()
	end
	-- one purchase fewer / more (one item, or one bundle where the vendor sells several at a time)
	local function step(dir)
		local d = f.info
		local now = math.floor((tonumber(eb:GetText()) or 0) / d.bundle) * d.bundle
		set(math.max(d.bundle, math.min(now + dir * d.bundle, math.max(d.afford, d.bundle))))
	end
	f.less = button("<", 24)
	f.less:SetPoint("RIGHT", eb, "LEFT", -6, 0)
	f.less:SetScript("OnClick", function() step(-1) end)
	f.more = button(">", 24)
	f.more:SetPoint("LEFT", eb, "RIGHT", 6, 0)
	f.more:SetScript("OnClick", function() step(1) end)

	f.stack = button("Stack", 112)
	f.stack:SetPoint("TOPLEFT", 10, -68)
	f.stack:SetScript("OnClick", function() set(math.min(f.info.stack, math.max(f.info.afford, 0))) end)
	f.max = button("Max", 112)
	f.max:SetPoint("TOPRIGHT", -10, -68)
	f.max:SetScript("OnClick", function() set(f.info.max) end)

	f.cost = ns.CreateText(f, 12, "LEFT")
	f.cost:SetPoint("TOPLEFT", 10, -98)
	f.cost:SetPoint("RIGHT", f, "RIGHT", -10, 0)
	f.cost:SetWordWrap(false)

	f.buy = button("Buy", 112)
	f.buy:SetPoint("BOTTOMLEFT", 10, 10)
	f.buy:SetScript("OnClick", function()
		local d = f.info
		f:Hide()
		if d then QB.Buy(d.index, eb:GetText(), d.link) end
	end)
	f.cancel = button("Cancel", 112)
	f.cancel:SetPoint("BOTTOMRIGHT", -10, 10)
	f.cancel:SetScript("OnClick", function() f:Hide() end)
	f:Hide()
	QB.frame = f
	return f
end

-- Opens the box for a vendor slot, beside the button that was clicked.
function QB.Open(index, anchor)
	local d = QB.Info(index)
	if not d then return nil end
	local f = QB.frame or QBCreate()
	f.info = d
	f.icon:SetTexture(d.texture)
	f.name:SetText(d.name)
	f.stack.text:SetText("Stack (" .. d.stack .. ")")
	f.max.text:SetText("Max (" .. d.max .. ")")
	f:ClearAllPoints()
	if anchor then f:SetPoint("BOTTOMLEFT", anchor, "TOPRIGHT", 4, 4) else f:SetPoint("CENTER") end
	f.edit:SetText(tostring(math.min(d.bundle, d.afford)))
	QBUpdate(f)
	f:Show()
	f.edit:SetFocus()
	f.edit:HighlightText()
	return f
end

-- after Blizzard's own handling of a click on a vendor item
function QB.OnClick(button, mouse)
	if not qcfg().enabled or mouse ~= "RightButton" or not IsShiftKeyDown() then return end
	if not MerchantFrame or MerchantFrame.selectedTab ~= 1 then return end -- not the buyback tab
	-- typing somewhere (Shift + click put a link in chat): leave it
	local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
	if focus and focus ~= (QB.frame and QB.frame.edit) then return end
	if StackSplitFrame and StackSplitFrame:IsShown() then StackSplitFrame:Hide() end
	QB.Open(button:GetID(), button)
end

local function InitQuickBuy()
	for i = 1, 12 do
		local b = _G["MerchantItem" .. i .. "ItemButton"]
		if b and b.HookScript then b:HookScript("OnClick", QB.OnClick) end
	end
	local function close() if QB.frame then QB.frame:Hide() end end
	ns:On("MERCHANT_CLOSED", close)
	ns:On("MERCHANT_FILTER_ITEM_UPDATE", close)
end

---------------------------------------------------------------------------
-- Auto quests. Hold Shift while talking to an NPC to do it by hand. Anything that needs a decision
-- is left alone: a choice of rewards, a quest that costs gold or currency, and a quest that flags
-- you for PvP (the game asks you to confirm those).
---------------------------------------------------------------------------
local function Say(msg)
	if acfg().announce then ns:Print(msg) end
end

function MISC.OnGossip()
	local c = acfg()
	if IsShiftKeyDown() or not C_GossipInfo then return end
	if c.questTurnIn then
		for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
			if q.isComplete then C_GossipInfo.SelectActiveQuest(q.questID) return end
		end
	end
	if c.questAccept then
		for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
			if not q.isIgnored then C_GossipInfo.SelectAvailableQuest(q.questID) return end
		end
	end
end

-- the older quest list, from NPCs that have nothing else to say
function MISC.OnQuestGreeting()
	local c = acfg()
	if IsShiftKeyDown() then return end
	if c.questTurnIn then
		for i = 1, GetNumActiveQuests() do
			local _, isComplete = GetActiveTitle(i)
			if isComplete then SelectActiveQuest(i) return end
		end
	end
	if c.questAccept and GetNumAvailableQuests() > 0 then SelectAvailableQuest(1) end
end

function MISC.OnQuestDetail()
	if not acfg().questAccept or IsShiftKeyDown() or QuestFlagsPVP() then return end
	if QuestGetAutoAccept() then AcknowledgeAutoAcceptQuest() else AcceptQuest() end
end

function MISC.OnQuestProgress()
	if not acfg().questTurnIn or IsShiftKeyDown() or not IsQuestCompletable() then return end
	if (GetQuestMoneyToGet() or 0) > 0 or (GetNumQuestCurrencies() or 0) > 0 then return end
	CompleteQuest()
end

function MISC.OnQuestComplete()
	if not acfg().questTurnIn or IsShiftKeyDown() then return end
	if (GetQuestMoneyToGet() or 0) > 0 then return end
	local choices = GetNumQuestChoices()
	if choices > 1 then
		-- the game shows the reward page more than once (and again each time you talk to the
		-- quest giver): say it once per quest
		local quest = (GetQuestID and GetQuestID()) or (GetTitleText and GetTitleText()) or true
		if MISC.choiceSaid ~= quest then
			MISC.choiceSaid = quest
			Say("This quest has a choice of rewards, so that one's yours to pick.")
		end
		return
	end
	GetQuestReward(choices)
end

---------------------------------------------------------------------------
-- Auto repair and junk, when a vendor opens. Junk goes first: its gold can pay for the repairs.
---------------------------------------------------------------------------
local function Coins(copper)
	local fmt = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or GetCoinTextureString
	return fmt and fmt(copper) or tostring(copper)
end

function MISC.SellJunk()
	local M = C_MerchantFrame
	if M and M.SellAllJunkItems and M.IsSellAllJunkEnabled and M.IsSellAllJunkEnabled() then
		local n = M.GetNumJunkItems and M.GetNumJunkItems() or 0
		if n == 0 then return end
		M.SellAllJunkItems()
		Say("Sold " .. n .. " junk item" .. (n == 1 and "" or "s") .. ".")
		return
	end
	-- clients without Blizzard's own button
	local n = 0
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.quality == 0 and not info.hasNoValue and not info.isLocked then
				C_Container.UseContainerItem(bag, slot)
				n = n + 1
			end
		end
	end
	if n > 0 then Say("Sold " .. n .. " junk item" .. (n == 1 and "" or "s") .. ".") end
end

-- what the guild will pay right now; 0 if it can't or won't
local function GuildFunds()
	if not (CanGuildBankRepair and CanGuildBankRepair()) then return 0 end
	local limit, bank = GetGuildBankWithdrawMoney(), GetGuildBankMoney()
	if limit < 0 then return bank end -- no daily limit
	return math.min(limit, bank)
end

function MISC.Repair()
	if not CanMerchantRepair() then return end
	local cost, canRepair = GetRepairAllCost()
	if not canRepair or not cost or cost <= 0 then return end
	if acfg().repairGuild and GuildFunds() >= cost then
		RepairAllItems(true)
		Say("Repaired for " .. Coins(cost) .. " (guild funds).")
	elseif GetMoney() >= cost then
		RepairAllItems()
		Say("Repaired for " .. Coins(cost) .. ".")
	else
		Say("Not enough gold to repair (" .. Coins(cost) .. ").")
	end
end

function MISC.OnMerchant()
	local c = acfg()
	if c.sellJunk then MISC.SellJunk() end
	if c.repair then MISC.Repair() end
end

---------------------------------------------------------------------------
-- Auto release in battlegrounds. Arenas have nothing to release to. With a way to come back on the
-- spot (soulstone, reincarnation), the choice stays yours.
---------------------------------------------------------------------------
function MISC.OnDead()
	if not acfg().releasePvP then return end
	local _, kind = IsInInstance()
	if kind ~= "pvp" then return end
	local options = C_DeathInfo and C_DeathInfo.GetSelfResurrectOptions and C_DeathInfo.GetSelfResurrectOptions()
	if options and #options > 0 then return end
	RepopMe()
end

---------------------------------------------------------------------------
-- Hide error messages. Red errors reach Blizzard's message frame on their own event, which also
-- plays their voice line. Yellow messages (quest progress) use another event and stay. We only
-- undo what we did, so another addon doing the same is left alone.
---------------------------------------------------------------------------
function MISC.ApplyHideErrors()
	local frame = _G.UIErrorsFrame
	if not frame then return end
	local hide = acfg().hideErrors and true or false
	if hide == (MISC.errorsHidden or false) then return end
	MISC.errorsHidden = hide
	if hide then
		frame:UnregisterEvent("UI_ERROR_MESSAGE")
	else
		frame:RegisterEvent("UI_ERROR_MESSAGE")
	end
end

---------------------------------------------------------------------------
-- Battleground Blitz: give everyone raid assist when you're the instance leader
---------------------------------------------------------------------------
local function IsBlitzMatch()
	local P = C_PvP
	return P and ((P.IsRatedSoloRBG and P.IsRatedSoloRBG()) or (P.IsSoloRBG and P.IsSoloRBG())) or false
end

local function IsBlitzRaidLeader()
	local inRaid
	if LE_PARTY_CATEGORY_INSTANCE then
		inRaid = IsInRaid and IsInRaid(LE_PARTY_CATEGORY_INSTANCE)
	else
		inRaid = IsInRaid and IsInRaid()
	end
	if ns.issecret(inRaid) or not inRaid then return false end
	local isLeader
	if LE_PARTY_CATEGORY_INSTANCE then
		isLeader = UnitIsGroupLeader("player", LE_PARTY_CATEGORY_INSTANCE)
	else
		isLeader = UnitIsGroupLeader("player")
	end
	return (not ns.issecret(isLeader)) and isLeader and true or false
end

function MISC.ApplyBlitzAssist()
	if not IsBlitzMatch() then
		MISC.blitzAssistDone = nil
		return
	end
	if not acfg().blitzAssist or MISC.blitzAssistDone then return end
	if not IsBlitzRaidLeader() then return end
	if IsEveryoneAssistant and IsEveryoneAssistant() then
		MISC.blitzAssistDone = true
		return
	end
	ns:RunOOC(function()
		if not (acfg().blitzAssist and IsBlitzMatch() and IsBlitzRaidLeader()) or MISC.blitzAssistDone then return end
		local setAll = (C_PartyInfo and C_PartyInfo.SetEveryoneIsAssistant) or SetEveryoneIsAssistant
		if not setAll then return end
		local ok, updated = pcall(setAll, true)
		if ok and updated ~= false then
			MISC.blitzAssistDone = true
			Say("Gave raid assist to everyone in Blitz.")
		end
	end)
end

---------------------------------------------------------------------------
-- Faster auto-loot, max camera zoom, skip cinematics, block duels and
-- auto-accept invites from friends & guildmates. Each is off by default.
---------------------------------------------------------------------------
local lastLootAt = 0
function MISC.ResetLootTimer() lastLootAt = 0 end

function MISC.OnLootReady()
	if not acfg().fastLoot then return false end
	local auto = (GetCVarBool and GetCVarBool("autoLootDefault")) and true or false
	local mod = (IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE")) and true or false
	if auto == mod then return false end
	local now = GetTime()
	if now - lastLootAt < 0.1 then return false end
	lastLootAt = now
	local n = GetNumLootItems and GetNumLootItems() or 0
	if n <= 0 then return false end
	for i = n, 1, -1 do
		if LootSlot then pcall(LootSlot, i) end
	end
	return true
end

local bagSortHooked = setmetatable({}, { __mode = "k" })

local function BagSortButtons()
	local list, seen = {}, {}
	local function add(b)
		if b and not seen[b] then seen[b] = true; list[#list + 1] = b end
	end
	add(_G.BagItemAutoSortButton)
	add(_G.ContainerFrameCombinedBags and _G.ContainerFrameCombinedBags.AutoSortButton)
	return list
end

function MISC.ApplyHideBagSort()
	local hide = acfg().hideBagSort and true or false
	for _, btn in ipairs(BagSortButtons()) do
		if btn.SetAlpha then btn:SetAlpha(hide and 0 or 1) end
		if btn.EnableMouse and not (InCombatLockdown and InCombatLockdown()) then
			btn:EnableMouse(not hide)
		end
		if not bagSortHooked[btn] then
			bagSortHooked[btn] = true
			if btn.HookScript then
				btn:HookScript("OnShow", function()
					if acfg().hideBagSort then
						if btn.SetAlpha then btn:SetAlpha(0) end
						if btn.EnableMouse and not (InCombatLockdown and InCombatLockdown()) then btn:EnableMouse(false) end
					end
				end)
			end
		end
	end
end

function MISC.ApplyCameraZoom()
	local v = tonumber(acfg().cameraZoom) or 0
	local set = (C_CVar and C_CVar.SetCVar) or SetCVar
	local get = (C_CVar and C_CVar.GetCVar) or GetCVar
	if not set then return end
	if v > 0 then
		if MISC.origCameraZoom == nil and get then
			MISC.origCameraZoom = get("cameraDistanceMaxZoomFactor") or "1.9"
		end
		if ns.Modules and ns.Modules.Remember then
			ns.Modules.Remember("misc", "cameraDistanceMaxZoomFactor")
		end
		v = math.max(1, math.min(2.6, v))
		pcall(set, "cameraDistanceMaxZoomFactor", string.format("%.2f", v))
		MISC.cameraZoomSet = true
	elseif MISC.cameraZoomSet then
		pcall(set, "cameraDistanceMaxZoomFactor", tostring(MISC.origCameraZoom or "1.9"))
		MISC.cameraZoomSet = nil
	end
end

-- Skips cinematics and in-engine scripted scenes safely. Never call StopCinematic() on a
-- scripted scene (canBeCancelled=false): that hides Blizzard's CinematicFrame while leaving the
-- scene camera running, breaking Esc/manual cancel. Scenes must use CancelScene() instead.
local function SkipCinematicNow(canBeCancelled)
	if not acfg().skipCinematics or (IsShiftKeyDown and IsShiftKeyDown()) then return false end
	if canBeCancelled then
		if StopCinematic then pcall(StopCinematic) end
		Say("Skipped cinematic (hold Shift to watch).")
		return true
	end
	if IsInCinematicScene and IsInCinematicScene() and CanCancelScene and CanCancelScene() and CancelScene then
		pcall(CancelScene)
		Say("Skipped cutscene (hold Shift to watch).")
		return true
	end
	return false
end

function MISC.OnCinematic(event, canBeCancelled)
	if not acfg().skipCinematics or (IsShiftKeyDown and IsShiftKeyDown()) then return false end
	local isReal = (canBeCancelled == true)
	if C_Timer and C_Timer.After then
		C_Timer.After(0, function() SkipCinematicNow(isReal) end)
		return true
	end
	return SkipCinematicNow(isReal)
end

local function SkipMovieNow()
	if not acfg().skipCinematics or (IsShiftKeyDown and IsShiftKeyDown()) then return false end
	local mf = _G.MovieFrame
	if not mf then return false end
	if mf.StopMovie then pcall(mf.StopMovie, mf) end
	if mf.Hide then pcall(mf.Hide, mf) end
	Say("Skipped movie (hold Shift to watch).")
	return true
end

function MISC.OnMovie()
	if not acfg().skipCinematics or (IsShiftKeyDown and IsShiftKeyDown()) then return false end
	if C_Timer and C_Timer.After then
		C_Timer.After(0, SkipMovieNow)
		return true
	end
	return SkipMovieNow()
end

function MISC.OnDuel(event, sender)
	if not acfg().blockDuels then return false end
	if CancelDuel then pcall(CancelDuel) end
	if type(StaticPopup_Hide) == "function" then
		pcall(StaticPopup_Hide, event == "DUEL_TO_THE_DEATH_REQUESTED" and "DUEL_TO_THE_DEATH_REQUESTED" or "DUEL_REQUESTED")
	end
	if not issecret(sender) and type(sender) == "string" and sender ~= "" then
		Say("Declined duel from " .. sender .. ".")
	end
	return true
end

function MISC.IsFriendOrGuild(sender, guid)
	if type(guid) == "string" and not issecret(guid) and guid ~= "" then
		if C_BattleNet and C_BattleNet.GetAccountInfoByGUID then
			local ok, info = pcall(C_BattleNet.GetAccountInfoByGUID, guid)
			if ok and info then return true end
		end
		if C_FriendList and C_FriendList.IsFriend then
			local ok, isF = pcall(C_FriendList.IsFriend, guid)
			if ok and isF then return true end
		end
		if IsGuildMember then
			local ok, isG = pcall(IsGuildMember, guid)
			if ok and isG then return true end
		end
	end
	if type(sender) == "string" and not issecret(sender) and sender ~= "" then
		if C_FriendList and C_FriendList.GetFriendInfo then
			local ok, info = pcall(C_FriendList.GetFriendInfo, sender)
			if ok and info then return true end
			local short = sender:match("^([^%-]+)")
			if short and short ~= sender then
				local ok2, info2 = pcall(C_FriendList.GetFriendInfo, short)
				if ok2 and info2 then return true end
			end
		end
	end
	return false
end

function MISC.OnPartyInvite(_, sender, _, _, _, _, _, inviterGUID)
	if not acfg().autoAcceptInvites then return false end
	if (IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid()) then return false end
	if not MISC.IsFriendOrGuild(sender, inviterGUID) then return false end
	if AcceptGroup then pcall(AcceptGroup) end
	if type(StaticPopup_Hide) == "function" then
		pcall(StaticPopup_Hide, "PARTY_INVITE")
		pcall(StaticPopup_Hide, "PARTY_INVITE_XREALM")
	end
	local who = (not issecret(sender) and type(sender) == "string" and sender ~= "") and sender or "a friend"
	Say("Accepted group invite from " .. who .. ".")
	return true
end

local function InitAuto()
	ns:On("GOSSIP_SHOW", MISC.OnGossip)
	ns:On("QUEST_GREETING", MISC.OnQuestGreeting)
	ns:On("QUEST_DETAIL", MISC.OnQuestDetail)
	ns:On("QUEST_PROGRESS", MISC.OnQuestProgress)
	ns:On("QUEST_COMPLETE", MISC.OnQuestComplete)
	ns:On("MERCHANT_SHOW", MISC.OnMerchant)
	ns:On("PLAYER_DEAD", MISC.OnDead)
	ns:On("LOOT_READY", MISC.OnLootReady)
	ns:On("CINEMATIC_START", MISC.OnCinematic)
	ns:On("PLAY_MOVIE", MISC.OnMovie)
	ns:On("DUEL_REQUESTED", MISC.OnDuel)
	ns:On("DUEL_TO_THE_DEATH_REQUESTED", MISC.OnDuel)
	ns:On("PARTY_INVITE_REQUEST", MISC.OnPartyInvite)
	ns:On("PLAYER_ENTERING_WORLD", function()
		if not IsBlitzMatch() then MISC.blitzAssistDone = nil end
		MISC.ApplyBlitzAssist()
		MISC.ApplyCameraZoom()
	end)
	ns:On("GROUP_ROSTER_UPDATE", MISC.ApplyBlitzAssist)
	ns:On("PARTY_LEADER_CHANGED", MISC.ApplyBlitzAssist)
	ns:On("PVP_MATCH_STATE_CHANGED", MISC.ApplyBlitzAssist)
	MISC.ApplyHideErrors()
	MISC.ApplyHideBagSort()
	MISC.ApplyCameraZoom()
	for _, name in ipairs({ "ContainerFrameCombinedBags", "ContainerFrame1" }) do
		local f = _G[name]
		if f and f.HookScript then
			f:HookScript("OnShow", function() if acfg().hideBagSort then MISC.ApplyHideBagSort() end end)
		end
	end
end

---------------------------------------------------------------------------
-- Talent Loadout Sync: snapshots every character's saved talent loadouts in
-- StinkieUIDB.talentLoadouts[classToken][charKey] so another character of the
-- same class can copy them for its active specialization. Pure C_ClassTalents
-- and C_Traits calls only (no Blizzard talent UI frames touched -> no taint).
---------------------------------------------------------------------------
local TS = {}
ns.TalentSync = TS

local function TalentAPIsReady()
	return C_ClassTalents and C_Traits
		and C_ClassTalents.GetConfigIDsBySpecID and C_ClassTalents.GetTraitTreeForSpec
		and C_ClassTalents.ImportLoadout and C_ClassTalents.RequestNewConfig
		and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo
		and true or false
end
TS.Available = TalentAPIsReady

local function PlayerClass()
	local _, token = UnitClass("player")
	return (not ns.issecret(token) and type(token) == "string" and token ~= "") and token or nil
end

local function TalentStore(create)
	if not StinkieUIDB then return nil end
	local class = PlayerClass()
	if not class then return nil end
	if create then
		StinkieUIDB.talentLoadouts = StinkieUIDB.talentLoadouts or {}
		StinkieUIDB.talentLoadouts[class] = StinkieUIDB.talentLoadouts[class] or {}
	end
	return StinkieUIDB.talentLoadouts and StinkieUIDB.talentLoadouts[class] or nil
end

local function SpecAPIs()
	local C = C_SpecializationInfo
	return (C and C.GetNumSpecializations) or _G.GetNumSpecializations,
		(C and C.GetSpecializationInfo) or _G.GetSpecializationInfo,
		(C and C.GetSpecialization) or _G.GetSpecialization
end

local function ActiveSpec()
	local _, getInfo, getSpec = SpecAPIs()
	if not (getInfo and getSpec) then return nil end
	local ok, idx = pcall(getSpec)
	if not ok or type(idx) ~= "number" or idx <= 0 then return nil end
	local ok2, specID, specName = pcall(getInfo, idx)
	if not ok2 or type(specID) ~= "number" or specID <= 0 then return nil end
	return specID, specName or ("Spec " .. specID)
end
TS.ActiveSpec = ActiveSpec

local function ReadConfigEntries(configID, treeID)
	local out = {}
	local nodeIDs = C_Traits.GetTreeNodes(treeID)
	if type(nodeIDs) ~= "table" then return out end
	local subTreeType = Enum and Enum.TraitNodeType and Enum.TraitNodeType.SubTreeSelection
	for _, nodeID in ipairs(nodeIDs) do
		local ni = C_Traits.GetNodeInfo(configID, nodeID)
		if type(ni) == "table" then
			local ranks = ni.ranksPurchased or 0
			if ranks == 0 and subTreeType and ni.type == subTreeType and ni.activeRank and ni.activeRank > 0 then
				ranks = ni.activeRank
			end
			if ranks > 0 then
				local entry = { nodeID = nodeID, ranksPurchased = ranks }
				if ni.activeEntry and ni.activeEntry.entryID then
					entry.selectionEntryID = ni.activeEntry.entryID
				end
				out[#out + 1] = entry
			end
		end
	end
	return out
end
TS.ReadConfigEntries = ReadConfigEntries

-- Saves all of this character's talent loadouts (across every spec) into StinkieUIDB.
function TS.Snapshot()
	if not TalentAPIsReady() then return false, 0 end
	local byClass = TalentStore(true)
	if not byClass then return false, 0 end
	local numFn, infoFn = SpecAPIs()
	if not (numFn and infoFn) then return false, 0 end
	local okN, n = pcall(numFn)
	if not okN or type(n) ~= "number" or n <= 0 then return false, 0 end

	local specs, total = {}, 0
	for i = 1, n do
		local okS, specID, specName = pcall(infoFn, i)
		if okS and type(specID) == "number" and specID > 0 then
			local treeID = C_ClassTalents.GetTraitTreeForSpec(specID)
			local configIDs = C_ClassTalents.GetConfigIDsBySpecID(specID)
			local list = {}
			if treeID and type(configIDs) == "table" then
				for _, cid in ipairs(configIDs) do
					local info = C_Traits.GetConfigInfo(cid)
					if type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
						list[#list + 1] = {
							name = info.name,
							entries = ReadConfigEntries(cid, treeID),
						}
						total = total + 1
					end
				end
			end
			specs[specID] = { name = specName or ("Spec " .. specID), loadouts = list }
		end
	end

	local me = ns.CharKey()
	byClass[me] = {
		updated = time and time() or 0,
		specs = specs,
	}
	return true, total
end

-- Other characters of the same class that have saved loadouts.
function TS.OtherCharacters()
	local byClass = TalentStore(false)
	local out = {}
	if not byClass then return out end
	local me = ns.CharKey()
	local activeID = ActiveSpec()
	for charKey, data in pairs(byClass) do
		if charKey ~= me and type(data) == "table" and type(data.specs) == "table" then
			local total, activeCount = 0, 0
			for specID, sp in pairs(data.specs) do
				local c = sp.loadouts and #sp.loadouts or 0
				total = total + c
				if specID == activeID then activeCount = c end
			end
			out[#out + 1] = { charKey = charKey, total = total, activeCount = activeCount, data = data }
		end
	end
	table.sort(out, function(a, b) return a.charKey < b.charKey end)
	return out
end

function TS.RemoveCharacter(charKey)
	local byClass = TalentStore(false)
	if not (byClass and charKey and charKey ~= ns.CharKey() and byClass[charKey]) then return false end
	byClass[charKey] = nil
	return true
end

function TS.Summary(charKey)
	local byClass = TalentStore(false)
	local data = byClass and charKey and byClass[charKey]
	if not (data and data.specs) then return "No saved loadouts yet." end
	local activeID = ActiveSpec()
	local ids = {}
	for sid in pairs(data.specs) do ids[#ids + 1] = sid end
	table.sort(ids)
	local lines = {}
	for _, sid in ipairs(ids) do
		local sp = data.specs[sid]
		local names = {}
		for _, lo in ipairs(sp.loadouts or {}) do names[#names + 1] = lo.name end
		local tag = (sid == activeID) and " (active)" or ""
		local body = #names > 0 and table.concat(names, ", ") or "none"
		lines[#lines + 1] = (sp.name or ("Spec " .. sid)) .. tag .. " [" .. #names .. "]: " .. body
	end
	return #lines > 0 and table.concat(lines, "\n") or "No saved loadouts yet."
end

-- Sequential copy queue so new-config creation (TRAIT_CONFIG_CREATED) never races or drops.
local copyJob

local function FinishJob()
	local job = copyJob
	copyJob = nil
	if not job then return end
	TS.Snapshot()
	local parts = {}
	if job.created > 0 then parts[#parts + 1] = "created " .. job.created end
	if job.updated > 0 then parts[#parts + 1] = "updated " .. job.updated end
	if job.skipped > 0 then parts[#parts + 1] = "skipped " .. job.skipped end
	if job.failed > 0 then parts[#parts + 1] = "failed " .. job.failed end
	local msg = "Talent loadouts (" .. job.specName .. " from " .. job.from .. "): "
		.. (#parts > 0 and table.concat(parts, ", ") or "nothing to change") .. "."
	if #job.otherSpecs > 0 then
		msg = msg .. " Switch to " .. table.concat(job.otherSpecs, " or ") .. " and copy again for those."
	end
	ns:Print(msg)
	if job.onDone then job.onDone(job, msg) end
end

local function StepJob()
	local job = copyJob
	if not job or job.pending then return end
	if job.index > #job.queue then
		FinishJob()
		return
	end
	local item = job.queue[job.index]
	job.index = job.index + 1
	if item.action == "update" then
		local ok, res = pcall(C_ClassTalents.ImportLoadout, item.configID, item.entries, item.name)
		if ok and res ~= false then
			job.updated = job.updated + 1
		else
			job.failed = job.failed + 1
		end
		C_Timer.After(0.1, StepJob)
	else
		if C_ClassTalents.CanCreateNewConfig and not C_ClassTalents.CanCreateNewConfig() then
			job.failed = job.failed + 1
			C_Timer.After(0.05, StepJob)
			return
		end
		job.pending = item
		local token = job.index
		local ok, requested = pcall(C_ClassTalents.RequestNewConfig, item.name)
		if not ok or not requested then
			job.pending = nil
			job.failed = job.failed + 1
			C_Timer.After(0.1, StepJob)
			return
		end
		C_Timer.After(4, function()
			if copyJob == job and job.pending == item and job.index == token then
				job.pending = nil
				job.failed = job.failed + 1
				StepJob()
			end
		end)
	end
end

function TS.OnConfigCreated(_, configInfo)
	local job = copyJob
	if not (job and job.pending) then return end
	local newID = type(configInfo) == "table" and configInfo.ID or configInfo
	if type(newID) ~= "number" then return end
	local item = job.pending
	job.pending = nil
	local ok, res = pcall(C_ClassTalents.ImportLoadout, newID, item.entries, item.name)
	if ok and res ~= false then
		job.created = job.created + 1
	else
		job.failed = job.failed + 1
	end
	C_Timer.After(0.1, StepJob)
end

-- Copies all saved loadouts for the active spec from another character of the same class.
function TS.CopyFrom(charKey, overwrite, onDone)
	if not TalentAPIsReady() then return false, "Talent loadouts aren't available on this game client." end
	if copyJob then return false, "Already copying talent loadouts." end
	if InCombatLockdown() then return false, "Leave combat before copying talent loadouts." end
	if C_ClassTalents.CanEditTalents then
		local can, reason = C_ClassTalents.CanEditTalents()
		if can == false then return false, reason or "Can't edit talents right now." end
	end
	local byClass = TalentStore(false)
	local source = byClass and charKey and byClass[charKey]
	if not (source and source.specs) then return false, "No saved loadouts found for that character." end
	local specID, specName = ActiveSpec()
	if not specID then return false, "Could not read your active specialization." end
	local sp = source.specs[specID]
	local loadouts = sp and sp.loadouts
	if not (loadouts and #loadouts > 0) then
		return false, charKey .. " has no saved " .. specName .. " loadouts."
	end

	local existing = {}
	for _, cid in ipairs(C_ClassTalents.GetConfigIDsBySpecID(specID) or {}) do
		local info = C_Traits.GetConfigInfo(cid)
		if type(info) == "table" and info.name then existing[info.name] = cid end
	end

	local queue, skipped = {}, 0
	for _, lo in ipairs(loadouts) do
		local cid = existing[lo.name]
		if cid then
			if overwrite ~= false then
				queue[#queue + 1] = { action = "update", configID = cid, name = lo.name, entries = lo.entries }
			else
				skipped = skipped + 1
			end
		else
			queue[#queue + 1] = { action = "create", name = lo.name, entries = lo.entries }
		end
	end

	local otherSpecs = {}
	for sid, osp in pairs(source.specs) do
		if sid ~= specID and osp.loadouts and #osp.loadouts > 0 then
			otherSpecs[#otherSpecs + 1] = (osp.name or ("Spec " .. sid)) .. " (" .. #osp.loadouts .. ")"
		end
	end
	table.sort(otherSpecs)

	copyJob = {
		from = charKey,
		specID = specID,
		specName = specName,
		queue = queue,
		index = 1,
		created = 0,
		updated = 0,
		skipped = skipped,
		failed = 0,
		otherSpecs = otherSpecs,
		onDone = onDone,
	}
	StepJob()
	return true
end

local snapQueued, snapDone
local function QueueSnapshot()
	if snapQueued or copyJob then return end
	snapQueued = true
	C_Timer.After(0.5, function()
		snapQueued = false
		if not copyJob then
			local ok = TS.Snapshot()
			if ok then snapDone = true end
		end
	end)
end

local function InitTalents()
	if not TalentAPIsReady() then return end
	ns:On("TRAIT_CONFIG_CREATED", function(ev, info)
		if copyJob then TS.OnConfigCreated(ev, info) else QueueSnapshot() end
	end)
	ns:On("TRAIT_CONFIG_UPDATED", QueueSnapshot)
	ns:On("TRAIT_CONFIG_DELETED", QueueSnapshot)
	ns:On("TRAIT_CONFIG_LIST_UPDATED", QueueSnapshot)
	-- Only snapshot once after login (subsequent zone loads don't change saved loadouts)
	ns:On("PLAYER_ENTERING_WORLD", function()
		if not snapDone then QueueSnapshot() end
	end)
	QueueSnapshot()
end

---------------------------------------------------------------------------
-- M+ Dungeon Teleporter
-- When you join a Group Finder dungeon group for a dungeon whose teleport spell you have learned,
-- shows a clickable secure button to cast the teleport (or displays the remaining cooldown).
-- Dismissable via X, casting the teleport, entering the dungeon, or leaving the group. Intentionally
-- NOT registered in UISpecialFrames so pressing Esc to close Group Finder never kills the popup.
---------------------------------------------------------------------------
local TP = {}
ns.MPlusTeleport = TP

-- Instance mapID -> candidate Keystone Hero teleport spell IDs (checked in order; first learned wins).
TP.MAP_TELEPORT = {
	-- Midnight Season 2
	[2859] = { 1286801 },         -- The Blinding Vale (Path of the Blooming Verdure)
	[2923] = { 1286804 },         -- Voidscar Arena (Path of the Brutal Combatant)
	[2825] = { 1286807 },         -- Den of Nalorakk (Path of the Worthy Aspirant)
	[2813] = { 1286809 },         -- Murder Row (Path of the Devious Smuggler)
	[2993] = { 1286812 },         -- Altar of Fangs (Path of Venomous Evolution)
	[1877] = { 1286828 },         -- Temple of Sethraliss (Path of the Sacred Temple)
	[1762] = { 1286831 },         -- Kings' Rest (Path of the Slumbering Conqueror)
	-- Midnight Season 1
	[2805] = { 1254400 },         -- Windrunner Spire
	[2811] = { 1254572 },         -- Magisters' Terrace
	[2874] = { 1254559 },         -- Maisara Caverns
	[2915] = { 1254563 },         -- Nexus-Point Xenas
	[2526] = { 393273 },          -- Algeth'ar Academy
	[1753] = { 1254551 },         -- Seat of the Triumvirate
	[1209] = { 1254555, 159898 }, -- Skyreach (Midnight + legacy WoD)
	[658]  = { 1254557 },         -- Pit of Saron
	-- The War Within
	[2660] = { 445417 },          -- Ara-Kara, City of Echoes
	[2661] = { 445440 },          -- Cinderbrew Meadery
	[2669] = { 445416 },          -- City of Threads
	[2651] = { 445441 },          -- Darkflame Cleft
	[2649] = { 445444 },          -- Priory of the Sacred Flame
	[2662] = { 445414 },          -- The Dawnbreaker
	[2648] = { 445443 },          -- The Rookery
	[2652] = { 445269 },          -- The Stonevault
	[2773] = { 1216786 },         -- Operation: Floodgate
	[2830] = { 1237215 },         -- Eco-Dome Al'dani
	-- Dragonflight
	[2520] = { 393267 },          -- Brackenhide Hollow
	[2527] = { 393283 },          -- Halls of Infusion
	[2519] = { 393276 },          -- Neltharus
	[2521] = { 393256 },          -- Ruby Life Pools
	[2515] = { 393279 },          -- The Azure Vault
	[2516] = { 393262 },          -- The Nokhud Offensive
	[2451] = { 393222 },          -- Uldaman: Legacy of Tyr
	[2579] = { 424197 },          -- Dawn of the Infinite
	-- Shadowlands
	[2286] = { 354462 },          -- The Necrotic Wake
	[2289] = { 354463 },          -- Plaguefall
	[2290] = { 354464 },          -- Mists of Tirna Scithe
	[2287] = { 354465 },          -- Halls of Atonement
	[2285] = { 354466 },          -- Spires of Ascension
	[2293] = { 354467 },          -- Theater of Pain
	[2291] = { 354468 },          -- De Other Side
	[2284] = { 354469 },          -- Sanguine Depths
	[2441] = { 367416 },          -- Tazavesh, the Veiled Market
	-- Battle for Azeroth
	[1763] = { 424187 },          -- Atal'Dazar
	[1754] = { 410071 },          -- Freehold
	[2097] = { 373274 },          -- Operation: Mechagon
	[1822] = { 445418, 464256 },  -- Siege of Boralus (Alliance / Horde)
	[1594] = { 467553, 467555 },  -- The MOTHERLODE!! (Alliance / Horde)
	[1841] = { 410074 },          -- The Underrot
	[1862] = { 424167 },          -- Waycrest Manor
	-- Legion
	[1501] = { 424153 },          -- Black Rook Hold
	[1571] = { 393766 },          -- Court of Stars
	[1466] = { 424163 },          -- Darkheart Thicket
	[1477] = { 393764 },          -- Halls of Valor
	[1458] = { 410078 },          -- Neltharion's Lair
	[1651] = { 373262 },          -- Return to Karazhan
	-- Warlords of Draenor
	[1182] = { 159897 },          -- Auchindoun
	[1175] = { 159895 },          -- Bloodmaul Slag Mines
	[1208] = { 159900 },          -- Grimrail Depot
	[1195] = { 159896 },          -- Iron Docks
	[1176] = { 159899 },          -- Shadowmoon Burial Grounds
	[1279] = { 159901 },          -- The Everbloom
	[1358] = { 159902 },          -- Upper Blackrock Spire
	-- Mists of Pandaria
	[962]  = { 131225 },          -- Gate of the Setting Sun
	[994]  = { 131222 },          -- Mogu'shan Palace
	[1001] = { 131231 },          -- Scarlet Halls
	[1004] = { 131229 },          -- Scarlet Monastery
	[1007] = { 131232 },          -- Scholomance
	[959]  = { 131206 },          -- Shado-Pan Monastery
	[1011] = { 131228 },          -- Siege of Niuzao Temple
	[961]  = { 131205 },          -- Stormstout Brewery
	[960]  = { 131204 },          -- Temple of the Jade Serpent
	-- Cataclysm
	[670]  = { 445424 },          -- Grim Batol
	[643]  = { 424142 },          -- Throne of the Tides
	[657]  = { 410080 },          -- The Vortex Pinnacle
}

function TP.IsLearned(spellID)
	if not spellID then return false end
	if C_SpellBook then
		if C_SpellBook.IsSpellKnownOrInSpellBook then
			local ok, known = pcall(C_SpellBook.IsSpellKnownOrInSpellBook, spellID)
			if ok and known then return true end
		end
		if C_SpellBook.IsSpellKnown then
			local ok, known = pcall(C_SpellBook.IsSpellKnown, spellID)
			if ok and known then return true end
		end
		if C_SpellBook.IsSpellInSpellBook then
			local ok, known = pcall(C_SpellBook.IsSpellInSpellBook, spellID)
			if ok and known then return true end
		end
	end
	if IsSpellKnown then
		local ok, known = pcall(IsSpellKnown, spellID)
		if ok and known then return true end
	end
	if IsPlayerSpell then
		local ok, known = pcall(IsPlayerSpell, spellID)
		if ok and known then return true end
	end
	return false
end

local function CleanDungeonName(name)
	if type(name) ~= "string" then return "" end
	name = name:gsub("%s*%([^%)]*%)", "")
	return strtrim(name)
end

local function NormDungeonName(name)
	local s = CleanDungeonName(name):lower()
	s = s:gsub("['’`:.,%-]", " ")
	s = s:gsub("%s+", " ")
	s = strtrim(s)
	s = s:gsub("^the%s+", "")
	return s
end

-- Normalized dungeon name -> candidate teleport spell IDs (fallback when activity mapID is missing/different).
TP.NAME_TELEPORT = {
	-- Midnight Season 2
	["blinding vale"]       = { 1286801 },
	["voidscar arena"]      = { 1286804 },
	["den of nalorakk"]     = { 1286807 },
	["murder row"]          = { 1286809 },
	["altar of fangs"]      = { 1286812 },
	["temple of sethraliss"]= { 1286828 },
	["kings rest"]          = { 1286831 },
	["ruby life pools"]     = { 393256 },
	-- Midnight Season 1
	["windrunner spire"]    = { 1254400 },
	["magisters terrace"]   = { 1254572 },
	["maisara caverns"]     = { 1254559 },
	["nexus point xenas"]   = { 1254563 },
	["algeth ar academy"]   = { 393273 },
	["seat of the triumvirate"] = { 1254551 },
	["skyreach"]            = { 1254555, 159898 },
	["pit of saron"]        = { 1254557 },
}

local function ReadFlyoutInfo(getFlyoutInfo, fid)
	local ok, a, b, c, d = pcall(getFlyoutInfo, fid)
	if not ok or a == nil then return nil end
	if ns.istable(a) then
		return a.name, a.description, a.numSlots, a.isKnown
	end
	return a, b, c, d
end

local function ReadFlyoutSlot(getSlotInfo, fid, j)
	local ok, a, b, c, d = pcall(getSlotInfo, fid, j)
	if not ok or a == nil then return nil end
	if ns.istable(a) then
		return a.spellID or a.baseSpellID, a.overrideSpellID, a.isKnown, a.spellName or a.name
	end
	return a, b, c, d
end

-- Enumerates every spell inside every known flyout (both C_Flyout global list and the
-- player's spellbook skill lines) so Warband / Hero's Path portals are always found.
function TP.ForEachFlyoutSpell(fn)
	local getFlyoutInfo = (C_Flyout and C_Flyout.GetFlyoutInfo) or GetFlyoutInfo
	local getSlotInfo = (C_Flyout and C_Flyout.GetFlyoutSlotInfo) or GetFlyoutSlotInfo
	if not (getFlyoutInfo and getSlotInfo) then return end
	local seenFlyouts, seenSpells = {}, {}
	local function scanFlyout(fid)
		if not fid or issecret(fid) or seenFlyouts[fid] then return end
		seenFlyouts[fid] = true
		local fname, _, numSlots = ReadFlyoutInfo(getFlyoutInfo, fid)
		if type(numSlots) ~= "number" or issecret(numSlots) or numSlots <= 0 then return end
		for j = 1, numSlots do
			local sid, overrideID, slotKnown, slotName = ReadFlyoutSlot(getSlotInfo, fid, j)
			if sid and not issecret(sid) then
				local useID = (overrideID and not issecret(overrideID) and overrideID ~= 0) and overrideID or sid
				if not seenSpells[useID] then
					seenSpells[useID] = true
					local known = (not issecret(slotKnown) and slotKnown) and true or false
					if fn(useID, known, slotName, fname) then return true end
				end
			end
		end
	end
	if C_Flyout and C_Flyout.GetNumFlyouts and C_Flyout.GetFlyoutID then
		local okN, n = pcall(C_Flyout.GetNumFlyouts)
		if okN and type(n) == "number" and not issecret(n) then
			for i = 1, n do
				local okID, fid = pcall(C_Flyout.GetFlyoutID, i)
				if okID and fid and scanFlyout(fid) then return end
			end
		end
	end
	local SB = C_SpellBook
	if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo then
		local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
		local flyoutType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Flyout or 3
		local lines = SB.GetNumSpellBookSkillLines() or 0
		for li = 1, lines do
			local info = SB.GetSpellBookSkillLineInfo(li)
			if info and info.itemIndexOffset and info.numSpellBookItems then
				for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
					local item = SB.GetSpellBookItemInfo(slot, bank)
					if item and item.itemType == flyoutType and item.actionID then
						if scanFlyout(item.actionID) then return end
					end
				end
			end
		end
	end
end

-- Pre-request spell descriptions for learned flyout teleports so they're cached before joining a group.
function TP.WarmFlyouts()
	if not (C_Spell and C_Spell.RequestLoadSpellData) then return end
	TP.ForEachFlyoutSpell(function(sid, slotKnown)
		if slotKnown or TP.IsLearned(sid) then
			pcall(C_Spell.RequestLoadSpellData, sid)
		end
	end)
end

-- Future-proof fallback: scans learned Hero's Path flyout spells whose description or name
-- mentions the dungeon name, so new M+ seasons work even before their spell IDs are in MAP_TELEPORT.
-- Returns spellID, needRetry (true if any learned flyout spell description wasn't loaded yet).
local function FindInFlyouts(dungeonName)
	local clean = NormDungeonName(dungeonName)
	if #clean < 4 then return nil, false end
	local found, needRetry = nil, false
	TP.ForEachFlyoutSpell(function(sid, slotKnown, slotName)
		if not (slotKnown or TP.IsLearned(sid)) then return end
		local sname = (type(slotName) == "string" and not issecret(slotName) and slotName ~= "" and slotName)
			or (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(sid))
		if type(sname) == "string" and not issecret(sname) and NormDungeonName(sname):find(clean, 1, true) then
			found = sid
			return true
		end
		if C_Spell and C_Spell.GetSpellDescription then
			local ok, desc = pcall(C_Spell.GetSpellDescription, sid)
			if ok and type(desc) == "string" and not issecret(desc) and desc ~= "" then
				if NormDungeonName(desc):find(clean, 1, true) then
					found = sid
					return true
				end
			else
				needRetry = true
				if C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, sid) end
			end
		end
	end)
	return found, needRetry
end

function TP.FindTeleport(mapID, dungeonName)
	local list = mapID and TP.MAP_TELEPORT[mapID]
	if list then
		for _, sid in ipairs(list) do
			if TP.IsLearned(sid) then return sid, false end
		end
	end
	if dungeonName and dungeonName ~= "" then
		local norm = NormDungeonName(dungeonName)
		local byName = TP.NAME_TELEPORT[norm]
		if byName then
			for _, sid in ipairs(byName) do
				if TP.IsLearned(sid) then return sid, false end
			end
		end
		-- Also match when a freeform group title contains a known dungeon name.
		if not byName and #norm >= 4 then
			for key, sids in pairs(TP.NAME_TELEPORT) do
				if norm:find(key, 1, true) then
					for _, sid in ipairs(sids) do
						if TP.IsLearned(sid) then return sid, false end
					end
				end
			end
		end
		return FindInFlyouts(dungeonName)
	end
	return nil, false
end

-- Returns remaining seconds (0 when ready), startTime, duration.
function TP.GetCooldown(spellID)
	if not spellID then return 0, 0, 0 end
	local start, dur, enabled
	if C_Spell and C_Spell.GetSpellCooldown then
		local ok, info = pcall(C_Spell.GetSpellCooldown, spellID)
		if ok and type(info) == "table" then
			start, dur, enabled = info.startTime, info.duration, info.isEnabled
		end
	elseif GetSpellCooldown then
		start, dur, enabled = GetSpellCooldown(spellID)
	end
	if issecret(start) or issecret(dur) or issecret(enabled) or not start or not dur then return 0, 0, 0 end
	if enabled == false or enabled == 0 or start == 0 or dur <= 1.5 then return 0, 0, 0 end
	local rem = (start + dur) - GetTime()
	if rem <= 0 then return 0, 0, 0 end
	return rem, start, dur
end

function TP.FormatCooldown(rem)
	if not rem or rem <= 0 then return "" end
	local s = math.ceil(rem)
	if s >= 3600 then
		local h = math.floor(s / 3600)
		local m = math.floor((s % 3600) / 60)
		return string.format("%dh %dm", h, m)
	elseif s >= 60 then
		local m = math.floor(s / 60)
		return string.format("%dm %02ds", m, s % 60)
	end
	return string.format("%ds", s)
end

local function BuildTeleportFrame()
	if TP.frame then return TP.frame end
	local B = ns.BRAND
	local f = CreateFrame("Frame", "StinkieUI_MPlusTeleport", UIParent)
	f:SetSize(286, 86)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
	f:SetScript("OnDragStop", function(self)
		if not InCombatLockdown() then
			self:StopMovingOrSizing()
			tpcfg().point = ns.CalculatePoint(self)
		end
	end)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(B.bg[1], B.bg[2], B.bg[3], 0.96)
	ns.CreateBackdrop(f, 0)
	local bar = f:CreateTexture(nil, "ARTWORK")
	bar:SetPoint("TOPLEFT"); bar:SetPoint("TOPRIGHT"); bar:SetHeight(2)
	bar:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 1)

	f.title = ns.CreateText(f, 11, "LEFT")
	f.title:SetPoint("TOPLEFT", 10, -7)
	f.title:SetTextColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])
	f.title:SetText("M+ TELEPORT")

	local close = CreateFrame("Button", nil, f)
	close:SetSize(18, 18)
	close:SetPoint("TOPRIGHT", -5, -4)
	close.text = ns.CreateText(close, 12, "CENTER")
	close.text:SetPoint("CENTER")
	close.text:SetText("x")
	close.text:SetTextColor(0.75, 0.72, 0.68)
	close:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
	close:SetScript("OnLeave", function(self) self.text:SetTextColor(0.75, 0.72, 0.68) end)
	close:SetScript("OnClick", function() TP.Hide("close") end)
	f.close = close

	-- Secure button covers the icon + dungeon label so clicking anywhere on the row casts the teleport.
	local btn = CreateFrame("Button", "StinkieUI_MPlusTeleportBtn", f, "SecureActionButtonTemplate")
	btn:SetPoint("TOPLEFT", 8, -24)
	btn:SetPoint("BOTTOMRIGHT", -8, 16)
	btn:RegisterForClicks("AnyUp", "AnyDown")
	local btnBg = btn:CreateTexture(nil, "BACKGROUND")
	btnBg:SetAllPoints()
	btnBg:SetColorTexture(0.14, 0.12, 0.10, 0.9)
	btn.bg = btnBg
	ns.IconBorder(btn)
	btn:SetScript("OnEnter", function(self)
		self.bg:SetColorTexture(B.plum[1] * 0.75, B.plum[2] * 0.75, B.plum[3] * 0.75, 0.95)
	end)
	btn:SetScript("OnLeave", function(self)
		self.bg:SetColorTexture(0.14, 0.12, 0.10, 0.9)
	end)

	local iconBox = CreateFrame("Frame", nil, btn)
	iconBox:SetSize(38, 38)
	iconBox:SetPoint("LEFT", 4, 0)
	local icon = iconBox:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	ns.ZoomIcon(icon)
	ns.IconBorder(iconBox)
	local cd = CreateFrame("Cooldown", nil, iconBox, "CooldownFrameTemplate")
	cd:SetAllPoints()
	cd:SetDrawEdge(false)
	btn.icon = icon
	btn.cd = cd

	btn.dungeon = ns.CreateText(btn, 13, "LEFT")
	btn.dungeon:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 8, -2)
	btn.dungeon:SetPoint("RIGHT", -6, 0)
	btn.dungeon:SetTextColor(B.cream[1], B.cream[2], B.cream[3])

	btn.status = ns.CreateText(btn, 11, "LEFT")
	btn.status:SetPoint("BOTTOMLEFT", iconBox, "BOTTOMRIGHT", 8, 3)
	btn.status:SetPoint("RIGHT", -6, 0)
	f.btn = btn

	f.hint = ns.CreateText(f, 10, "CENTER")
	f.hint:SetPoint("BOTTOM", 0, 3)
	f.hint:SetTextColor(0.58, 0.56, 0.52)
	f.hint:SetText("Drag to move · X to dismiss")

	local accum = 0
	f:SetScript("OnUpdate", function(_, dt)
		accum = accum + dt
		if accum < 0.5 then return end
		accum = 0
		TP.UpdateCooldown()
	end)

	ns:ApplyPoint(f, tpcfg().point)
	ns:RegisterMover("mplusTeleport", f, "M+ Teleporter",
		function() return tpcfg().point end,
		function(p) tpcfg().point = p end)
	f:Hide()
	TP.frame = f
	return f
end

function TP.UpdateCooldown()
	local f = TP.frame
	if not (f and f:IsShown()) then return end
	local sid = TP.spellID
	local rem, start, dur = TP.GetCooldown(sid)
	if rem > 0 then
		f.btn.status:SetText("On cooldown: " .. TP.FormatCooldown(rem))
		f.btn.status:SetTextColor(1.00, 0.45, 0.35)
		if f.btn.cd and start > 0 and dur > 0 then f.btn.cd:SetCooldown(start, dur) end
	else
		local spellName = sid and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(sid)
		if spellName and not issecret(spellName) and spellName ~= "" then
			f.btn.status:SetText("Click to cast: " .. spellName)
		else
			f.btn.status:SetText("Click to teleport")
		end
		f.btn.status:SetTextColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])
		if f.btn.cd and f.btn.cd.Clear then f.btn.cd:Clear() end
	end
end

local tpActiveEv
local function SyncTPActiveEvents(on)
	if not tpActiveEv then return end
	if on and not tpActiveEv.listening then
		tpActiveEv.listening = true
		tpActiveEv:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		tpActiveEv:RegisterEvent("SPELL_UPDATE_COOLDOWN")
	elseif not on and tpActiveEv.listening then
		tpActiveEv.listening = nil
		tpActiveEv:UnregisterAllEvents()
	end
end

function TP.Show(spellID, dungeonName, mapID, isTest)
	if not spellID then return false end
	ns:RunOOC("mplusTeleport", function()
		local f = BuildTeleportFrame()
		TP.spellID = spellID
		TP.mapID = mapID
		TP.isTest = isTest or nil
		TP.shownAt = GetTime()
		TP.sawInGroup = (IsInGroup and IsInGroup()) and true or false
		TP.lastHideReason = "none (shown)"
		f.btn:SetAttribute("type", "spell")
		f.btn:SetAttribute("spell", spellID)
		local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
		f.btn.icon:SetTexture(tex or [[Interface\Icons\Spell_Arcane_PortalDalaran]])
		ns.ZoomIcon(f.btn.icon)
		local dLabel = CleanDungeonName(dungeonName)
		if dLabel == "" then dLabel = "Dungeon" end
		f.btn.dungeon:SetText(dLabel)
		f.title:SetText(isTest and "M+ TELEPORT (PREVIEW)" or "M+ TELEPORT")
		ns:ApplyPoint(f, tpcfg().point)
		f:SetAlpha(1)
		f:Show()
		if f.Raise then f:Raise() end
		SyncTPActiveEvents(true)
		TP.UpdateCooldown()
		if not isTest then
			local rem = TP.GetCooldown(spellID)
			local cdKey = TP.activeKey or spellID
			if rem > 0 and TP.lastCDNoticeKey ~= cdKey then
				TP.lastCDNoticeKey = cdKey
				ns:Print(string.format("%s teleport is on cooldown (%s remaining).", dLabel, TP.FormatCooldown(rem)))
			end
		end
	end)
	return true
end

function TP.Hide(reason)
	if reason == "close" then
		TP.userDismissedKey = TP.activeKey
	elseif reason == "leftGroup" then
		TP.lastCDNoticeKey = nil
	end
	if reason then TP.lastHideReason = reason end
	SyncTPActiveEvents(false)
	if InCombatLockdown() and TP.frame and TP.frame:IsShown() then
		TP.frame:SetAlpha(0)
	end
	-- Same OOC key as TP.Show so a hide during combat cancels any queued show
	ns:RunOOC("mplusTeleport", function()
		TP.spellID, TP.mapID, TP.isTest, TP.sawInGroup = nil, nil, nil, nil
		if TP.frame then
			TP.frame:SetAlpha(1)
			TP.frame:Hide()
		end
	end)
end

function TP.Test()
	local sid, name, mapID
	for mID, list in pairs(TP.MAP_TELEPORT) do
		for _, id in ipairs(list) do
			if TP.IsLearned(id) then
				sid, mapID = id, mID
				name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or "Mythic+ Dungeon"
				break
			end
		end
		if sid then break end
	end
	TP.Show(sid or 1254400, name or "Windrunner Spire", mapID or 2805, true)
end

local lastHandledID, lastHandledAt = nil, 0
local lastActiveActID = nil
local appliedCache = {} -- searchResultID -> { actID, mapID, name, isDungeon }
TP.lastDiag = "none yet"

local function ReadActivityDungeon(actID)
	if not (actID and not issecret(actID) and C_LFGList and C_LFGList.GetActivityInfoTable) then
		return nil
	end
	local okA, act = pcall(C_LFGList.GetActivityInfoTable, actID)
	if not (okA and ns.istable(act)) then return nil end
	local mapID = not issecret(act.mapID) and act.mapID or nil
	local catID = not issecret(act.categoryID) and act.categoryID or nil
	local isMP = not issecret(act.isMythicPlusActivity) and act.isMythicPlusActivity or false
	local isM = not issecret(act.isMythicActivity) and act.isMythicActivity or false
	local name = (not issecret(act.fullName) and type(act.fullName) == "string" and act.fullName ~= "" and act.fullName)
		or (not issecret(act.shortName) and type(act.shortName) == "string" and act.shortName) or ""
	local isDungeon = (catID == 2 or isMP or isM or (mapID and TP.MAP_TELEPORT[mapID]) or TP.NAME_TELEPORT[NormDungeonName(name)]) and true or false
	return { actID = actID, mapID = mapID, name = name, isDungeon = isDungeon }
end

local function ExtractActivityID(info)
	if not ns.istable(info) then return nil end
	local ids = info.activityIDs
	local actID = (ns.istable(ids) and ids[1]) or info.activityID
	if actID and not issecret(actID) then return actID end
	return nil
end

local function ReadResultDungeon(searchResultID)
	if not (searchResultID and C_LFGList and C_LFGList.GetSearchResultInfo) then return nil end
	local okR, info = pcall(C_LFGList.GetSearchResultInfo, searchResultID)
	if not (okR and ns.istable(info)) then return nil end
	return ReadActivityDungeon(ExtractActivityID(info))
end

local function ReadActiveEntryDungeon()
	if not (C_LFGList and C_LFGList.GetActiveEntryInfo) then return nil end
	local ok, info = pcall(C_LFGList.GetActiveEntryInfo)
	if not (ok and ns.istable(info)) then return nil end
	return ReadActivityDungeon(ExtractActivityID(info))
end

function TP.CacheApplication(searchResultID)
	if not searchResultID or issecret(searchResultID) then return end
	local rec = ReadResultDungeon(searchResultID)
	if rec then appliedCache[searchResultID] = rec end
end

local function ShowForRecord(rec, key, retryFn, retryCount, source)
	if not (rec and rec.isDungeon) then
		TP.lastDiag = string.format("%s: skipped (not a dungeon, name=%s, map=%s)", source, tostring(rec and rec.name or "nil"), tostring(rec and rec.mapID or "nil"))
		return false
	end
	local mapID = rec.mapID
	local _, _, _, _, _, _, _, curInst = GetInstanceInfo()
	if mapID and not issecret(curInst) and curInst == mapID then
		TP.lastDiag = string.format("%s: skipped (already inside map %s)", source, tostring(mapID))
		return false
	end
	local dName = rec.name or ""
	local spellID, needRetry = TP.FindTeleport(mapID, dName)
	if not spellID then
		TP.lastDiag = string.format("%s: no learned teleport for '%s' (map=%s, retry=%s)", source, dName, tostring(mapID), tostring(needRetry))
		if needRetry and (retryCount or 0) < 2 and retryFn and C_Timer and C_Timer.After then
			C_Timer.After(0.5, retryFn)
		end
		return false
	end
	lastHandledID, lastHandledAt = key, GetTime()
	TP.activeKey = key
	if rec.actID then lastActiveActID = rec.actID end
	TP.lastDiag = string.format("%s: shown spell %d for '%s' (map=%s)", source, spellID, dName, tostring(mapID))
	TP.Show(spellID, dName, mapID, false)
	return true
end

function TP.OnJoinedGroup(searchResultID, retryCount, groupName)
	if ns.IS_FOREVER or not tpcfg().enabled then return end
	local retries = type(retryCount) == "number" and retryCount or (retryCount and 1 or 0)
	local now = GetTime()
	local hasID = searchResultID and not issecret(searchResultID)
	local showing = TP.frame and TP.frame:IsShown() and not TP.isTest
	-- Only skip duplicate triggers for the same searchResultID if the popup is still visible or the user dismissed it.
	if retries == 0 and hasID and searchResultID == lastHandledID and (now - lastHandledAt) < 10
		and (showing or TP.userDismissedKey == searchResultID) then
		return
	end
	local rec = (hasID and (ReadResultDungeon(searchResultID) or appliedCache[searchResultID])) or ReadActiveEntryDungeon()
	if not rec and type(groupName) == "string" and not issecret(groupName) and groupName ~= "" then
		rec = { name = groupName, isDungeon = true }
	end
	if hasID and rec then appliedCache[searchResultID] = rec end
	local key = hasID and searchResultID or ("group:" .. tostring(rec and rec.name or ""))
	ShowForRecord(rec, key, function()
		pcall(TP.OnJoinedGroup, searchResultID, retries + 1, groupName)
	end, retries, "joined")
end

function TP.OnActiveEntryUpdate(retryCount)
	if ns.IS_FOREVER or not tpcfg().enabled then return end
	local retries = type(retryCount) == "number" and retryCount or 0
	local rec = ReadActiveEntryDungeon()
	if not rec then
		lastActiveActID = nil
		return
	end
	if retries == 0 and rec.actID and rec.actID == lastActiveActID then return end
	if retries == 0 and TP.frame and TP.frame:IsShown() and not TP.isTest and rec.mapID and TP.mapID == rec.mapID then
		if rec.actID then lastActiveActID = rec.actID end
		return
	end
	local shown = ShowForRecord(rec, "active:" .. tostring(rec.actID or rec.mapID or ""), function()
		pcall(TP.OnActiveEntryUpdate, retries + 1)
	end, retries, "activeEntry")
	if not shown and rec.actID and retries == 0 and not TP.lastDiag:find("retry=true", 1, true) then
		lastActiveActID = rec.actID
	end
end

function TP.Debug()
	local pt = tpcfg().point
	local ptStr = type(pt) == "table" and string.format("%s (%.0f, %.0f)", tostring(pt[1]), tonumber(pt[2]) or 0, tonumber(pt[3]) or 0) or "none"
	ns:Print("M+ Teleporter enabled: " .. tostring(tpcfg().enabled) .. " | shown: " .. tostring(TP.frame and TP.frame:IsShown() or false) .. " | pos: " .. ptStr)
	ns:Print("Last event: " .. tostring(TP.lastDiag))
	ns:Print("Last hide: " .. tostring(TP.lastHideReason or "none") .. " | inGroup: " .. tostring(IsInGroup and IsInGroup() or false))
	local active = ReadActiveEntryDungeon()
	if active then
		ns:Print(string.format("Active LFG entry: act=%s map=%s dungeon=%s name=%s",
			tostring(active.actID), tostring(active.mapID), tostring(active.isDungeon), tostring(active.name)))
	else
		ns:Print("Active LFG entry: none")
	end
	local s2 = {
		{ "The Blinding Vale", 2859, 1286801 },
		{ "Voidscar Arena", 2923, 1286804 },
		{ "Den of Nalorakk", 2825, 1286807 },
		{ "Murder Row", 2813, 1286809 },
		{ "Altar of Fangs", 2993, 1286812 },
		{ "Temple of Sethraliss", 1877, 1286828 },
		{ "Kings' Rest", 1762, 1286831 },
		{ "Ruby Life Pools", 2521, 393256 },
	}
	local learnedS2 = {}
	for _, d in ipairs(s2) do
		if TP.IsLearned(d[3]) then learnedS2[#learnedS2 + 1] = d[1] .. " (" .. d[3] .. ")" end
	end
	ns:Print("S2 teleports learned: " .. (#learnedS2 > 0 and table.concat(learnedS2, ", ") or "none"))
	local n, total = 0, 0
	TP.ForEachFlyoutSpell(function(sid, slotKnown, slotName, fname)
		if slotKnown or TP.IsLearned(sid) then
			total = total + 1
			local fn = type(fname) == "string" and fname:lower() or ""
			if fn:find("hero", 1, true) or fn:find("teleport", 1, true) or fn:find("portal", 1, true) then
				n = n + 1
			end
		end
	end)
	ns:Print(string.format("Learned flyout spells: %d Hero/Portal (%d total)", n, total))
end

local function InitMPlusTeleport()
	if ns.IS_FOREVER then return end
	local warmed = false
	ns:On("LFG_LIST_JOINED_GROUP", function(_, searchResultID, groupName)
		pcall(TP.OnJoinedGroup, searchResultID, 0, groupName)
	end)
	ns:On("LFG_LIST_APPLICATION_STATUS_UPDATED", function(_, searchResultID, newStatus)
		if newStatus == "applied" or newStatus == "invited" then
			pcall(TP.CacheApplication, searchResultID)
		elseif newStatus == "inviteaccepted" then
			pcall(TP.CacheApplication, searchResultID)
			pcall(TP.OnJoinedGroup, searchResultID, 0)
		end
	end)
	ns:On("LFG_LIST_ACTIVE_ENTRY_UPDATE", function()
		pcall(TP.OnActiveEntryUpdate, 0)
	end)
	-- Only listen to player spellcasts and cooldowns while the teleport popup is actually open.
	tpActiveEv = CreateFrame("Frame")
	tpActiveEv:SetScript("OnEvent", function(_, event, unit, _, spellID)
		if event == "UNIT_SPELLCAST_SUCCEEDED" then
			if unit == "player" and TP.spellID and not issecret(spellID) and spellID == TP.spellID then
				TP.Hide("castSucceeded")
			end
		elseif event == "SPELL_UPDATE_COOLDOWN" then
			if TP.frame and TP.frame:IsShown() then TP.UpdateCooldown() end
		end
	end)
	ns:On("PLAYER_ENTERING_WORLD", function()
		if not warmed and tpcfg().enabled then
			warmed = true
			if C_Timer and C_Timer.After then C_Timer.After(2, function() pcall(TP.WarmFlyouts) end) end
		end
		if not (TP.frame and TP.frame:IsShown() and not TP.isTest) then return end
		local _, _, _, _, _, _, _, curInst = GetInstanceInfo()
		if TP.mapID and not issecret(curInst) and curInst == TP.mapID then TP.Hide("enteredInstance") end
	end)
	ns:On("GROUP_ROSTER_UPDATE", function()
		if IsInGroup() then
			TP.sawInGroup = true
			return
		end
		lastActiveActID = nil
		-- Never auto-hide during the brief inviteaccepted -> IsInGroup() handshake before joining finishes.
		if TP.frame and TP.frame:IsShown() and not TP.isTest then
			if TP.sawInGroup or (TP.shownAt and (GetTime() - TP.shownAt) > 5) then
				TP.Hide("leftGroup")
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Mythic+ QoL: Auto-insert keystone & !keys chat responder (both off by default)
---------------------------------------------------------------------------
function MISC.FindOwnedKeystone()
	if C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID then
		local maxBag = tonumber(NUM_BAG_SLOTS) or 4
		for bag = 0, maxBag do
			local okN, slots = pcall(C_Container.GetContainerNumSlots, bag)
			if okN and type(slots) == "number" then
				for slot = 1, slots do
					local okI, itemID = pcall(C_Container.GetContainerItemID, bag, slot)
					if okI and itemID and not issecret(itemID) then
						local isKey = false
						if C_Item and C_Item.IsItemKeystoneByID then
							local okK, res = pcall(C_Item.IsItemKeystoneByID, itemID)
							isKey = okK and res == true
						end
						if isKey then
							local okL, link = pcall(C_Container.GetContainerItemLink, bag, slot)
							return bag, slot, (okL and not issecret(link)) and link or nil
						end
					end
				end
			end
		end
	end
	-- fallback text if bag scan didn't find a link (e.g. API-only environments)
	if C_MythicPlus and C_MythicPlus.GetOwnedKeystoneChallengeMapID and C_MythicPlus.GetOwnedKeystoneLevel then
		local okM, mapID = pcall(C_MythicPlus.GetOwnedKeystoneChallengeMapID)
		local okL, lvl = pcall(C_MythicPlus.GetOwnedKeystoneLevel)
		if okM and okL and mapID and lvl and not issecret(mapID) and not issecret(lvl) and lvl > 0 then
			local name = C_ChallengeMode and C_ChallengeMode.GetMapUIInfo and select(1, C_ChallengeMode.GetMapUIInfo(mapID))
			if name and not issecret(name) then
				return nil, nil, string.format("Keystone: +%d %s", lvl, name)
			end
		end
	end
	return nil, nil, nil
end

function MISC.TrySlotKeystone()
	if ns.IS_FOREVER or not acfg().autoKeystone then return false end
	if not (C_ChallengeMode and C_ChallengeMode.SlotKeystone and C_Container and C_Container.PickupContainerItem) then return false end
	if C_ChallengeMode.HasSlottedKeystone then
		local ok, slotted = pcall(C_ChallengeMode.HasSlottedKeystone)
		if ok and slotted then return false end
	end
	local bag, slot = MISC.FindOwnedKeystone()
	if not (bag and slot) then return false end
	C_Container.PickupContainerItem(bag, slot)
	C_ChallengeMode.SlotKeystone()
	return true
end

local KEYS_CHANNEL = {
	CHAT_MSG_PARTY = "PARTY",
	CHAT_MSG_PARTY_LEADER = "PARTY",
	CHAT_MSG_GUILD = "GUILD",
	CHAT_MSG_INSTANCE_CHAT = "INSTANCE_CHAT",
	CHAT_MSG_INSTANCE_CHAT_LEADER = "INSTANCE_CHAT",
}
local lastKeysReply = {}

function MISC.ResetKeysCooldown()
	wipe(lastKeysReply)
end

function MISC.OnKeysChat(event, msg)
	if ns.IS_FOREVER or not acfg().keysResponder then return false end
	local chatType = KEYS_CHANNEL[event]
	if not chatType or issecret(msg) or type(msg) ~= "string" then return false end
	if not msg:lower():match("^%s*!keys%s*$") then return false end
	local now = GetTime()
	if lastKeysReply[chatType] and (now - lastKeysReply[chatType]) < 5 then return false end
	local _, _, link = MISC.FindOwnedKeystone()
	if not link or link == "" then return false end
	local send = C_ChatInfo and C_ChatInfo.SendChatMessage
	if not send then return false end
	lastKeysReply[chatType] = now
	pcall(send, link, chatType)
	return true
end

local function InitMPlusQoL()
	if ns.IS_FOREVER then return end
	ns:On("CHALLENGE_MODE_KEYSTONE_RECEPTABLE_OPEN", function()
		pcall(MISC.TrySlotKeystone)
	end)
	for ev in pairs(KEYS_CHANNEL) do
		ns:On(ev, function(event, msg)
			pcall(MISC.OnKeysChat, event, msg)
		end)
	end
end

---------------------------------------------------------------------------
-- Out-of-combat Reminders (all off by default, zero combat CPU):
--   * Missing Pet (before PvP/arena gates open, or inside dungeons/M+/raids;
--     no passive pet warning)
--   * Missing Group Buffs strip (Mythic+ and Raid ONLY — never arena or PvP)
--   * Soulstone reminder (Raid ONLY, Warlocks only)
---------------------------------------------------------------------------
local REM = {}
ns.Reminders = REM

local PREP_BUFFS = { 32727, 32728, 44521 } -- Arena Preparation / Preparation
local GRIMOIRE_SACRIFICE_SPELL = 108503
local GRIMOIRE_SACRIFICE_BUFF = 196099
local SOULSTONE_BUFF = 20707

local GROUP_BUFFS = {
	{ class = "PRIEST", name = "Power Word: Fortitude", icon = 135987, spells = { 21562 } },
	{ class = "MAGE", name = "Arcane Intellect", icon = 135932, spells = { 1459 } },
	{ class = "DRUID", name = "Mark of the Wild", icon = 136078, spells = { 1126 } },
	{ class = "WARRIOR", name = "Battle Shout", icon = 132333, spells = { 6673 } },
	{ class = "SHAMAN", name = "Skyfury", icon = 4630367, spells = { 462854 } },
	{ class = "EVOKER", name = "Blessing of the Bronze", icon = 4622448,
		spells = { 381732, 381741, 381746, 381748, 381749, 381750, 381751, 381752, 381753, 381754, 381756, 381757, 381758 } },
}
REM.GROUP_BUFFS = GROUP_BUFFS

local function AurasHidden()
	return ns.AurasLocked and ns.AurasLocked() and true or false
end

local function HasAnyAura(unit, spellIDs)
	local getAura = C_UnitAuras and C_UnitAuras.GetUnitAuraBySpellID
	if not getAura then return false end
	for _, id in ipairs(spellIDs) do
		local ok, aura = pcall(getAura, unit, id)
		if ok and aura ~= nil then return true end
	end
	return false
end

local function PlayerSpecID()
	local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or _G.GetSpecialization
	local getInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or _G.GetSpecializationInfo
	if not (getSpec and getInfo) then return nil end
	local ok, idx = pcall(getSpec)
	if not (ok and type(idx) == "number" and idx > 0) then return nil end
	local ok2, specID = pcall(getInfo, idx)
	return (ok2 and type(specID) == "number" and specID > 0) and specID or nil
end

function REM.BeforePvPGates()
	local _, kind = IsInInstance()
	if kind ~= "arena" and kind ~= "pvp" then return false end
	if HasAnyAura("player", PREP_BUFFS) then return true end
	local state = C_PvP and C_PvP.GetActiveMatchState and C_PvP.GetActiveMatchState()
	local MS = Enum and Enum.PvPMatchState
	if not issecret(state) and state and MS and (state == MS.Inactive or state == MS.StartUp or state == MS.Waiting) then
		return true
	end
	return false
end

function REM.InMPlusOrRaid()
	local _, kind, diffID
	if GetInstanceInfo then _, kind, diffID = GetInstanceInfo() end
	if not kind then _, kind = IsInInstance() end
	if kind == "arena" or kind == "pvp" then return false end
	if kind == "raid" then return true end
	if kind == "party" then
		local activeMPlus = C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive and C_ChallengeMode.IsChallengeModeActive()
		if activeMPlus or diffID == 8 or diffID == 23 then return true end
	end
	return false
end

local function HasSpell(spellID)
	if C_SpellBook and C_SpellBook.IsSpellKnown then
		local ok, known = pcall(C_SpellBook.IsSpellKnown, spellID)
		if ok and known then return true end
	end
	if IsPlayerSpell then
		local ok, known = pcall(IsPlayerSpell, spellID)
		if ok and known then return true end
	end
	if IsSpellKnown then
		local ok, known = pcall(IsSpellKnown, spellID)
		if ok and known then return true end
	end
	return false
end

function REM.HasGrimoireOfSacrifice()
	local _, cls = UnitClass("player")
	if issecret(cls) or cls ~= "WARLOCK" then return false end
	return HasSpell(GRIMOIRE_SACRIFICE_SPELL)
end

function REM.NeedsPet()
	local _, cls = UnitClass("player")
	if issecret(cls) then return false end
	if cls == "WARLOCK" then
		if HasSpell(GRIMOIRE_SACRIFICE_SPELL) or HasAnyAura("player", { GRIMOIRE_SACRIFICE_BUFF }) then return false end
		return true
	end
	if cls == "HUNTER" then
		local spec = PlayerSpecID()
		if spec == 254 then return false end -- Marksmanship (petless)
		return true
	end
	if cls == "DEATHKNIGHT" then
		return PlayerSpecID() == 252 -- Unholy
	end
	return false
end

function REM.MissingPetMode()
	if not rcfg().missingPet then return nil end
	if UnitAffectingCombat("player") or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return nil end
	if (IsMounted and IsMounted()) or (UnitInVehicle and UnitInVehicle("player")) or (UnitOnTaxi and UnitOnTaxi("player")) then return nil end
	local _, kind = IsInInstance()
	local validPlace = (kind == "party" or kind == "raid") or REM.BeforePvPGates()
	if not validPlace then return nil end
	if REM.HasGrimoireOfSacrifice() then
		if AurasHidden() then return nil end
		if HasAnyAura("player", { GRIMOIRE_SACRIFICE_BUFF }) then return nil end
		return "sac"
	end
	if not REM.NeedsPet() then return nil end
	local hasPet = UnitExists("pet") and not (UnitIsDead and UnitIsDead("pet"))
	return (not hasPet) and "pet" or nil
end

function REM.ShouldShowMissingPet()
	return REM.MissingPetMode() ~= nil
end

local function GroupUnits()
	local units = { "player" }
	if IsInRaid and IsInRaid() then
		local n = GetNumGroupMembers and GetNumGroupMembers() or 0
		units = {}
		for i = 1, n do units[#units + 1] = "raid" .. i end
	elseif IsInGroup and IsInGroup() then
		local n = (GetNumSubgroupMembers and GetNumSubgroupMembers()) or ((GetNumGroupMembers and GetNumGroupMembers() or 1) - 1)
		for i = 1, n do units[#units + 1] = "party" .. i end
	end
	return units
end

function REM.MissingGroupBuffs()
	if not rcfg().missingBuffs then return {} end
	if UnitAffectingCombat("player") or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return {} end
	if AurasHidden() then return {} end
	if not REM.InMPlusOrRaid() then return {} end
	local units = GroupUnits()
	local classesPresent = {}
	local aliveUnits = {}
	for _, u in ipairs(units) do
		local conn = (not UnitIsConnected) or UnitIsConnected(u)
		local dead = UnitIsDeadOrGhost and UnitIsDeadOrGhost(u)
		if UnitExists(u) and (issecret(conn) or conn) and (issecret(dead) or not dead) then
			local _, cls = UnitClass(u)
			if not issecret(cls) and cls then classesPresent[cls] = true end
			aliveUnits[#aliveUnits + 1] = u
		end
	end
	local missing = {}
	for _, b in ipairs(GROUP_BUFFS) do
		if classesPresent[b.class] then
			local count = 0
			for _, u in ipairs(aliveUnits) do
				if not HasAnyAura(u, b.spells) then count = count + 1 end
			end
			if count > 0 then
				missing[#missing + 1] = { name = b.name, icon = b.icon, missingCount = count }
			end
		end
	end
	return missing
end

function REM.ShouldShowSoulstone()
	if not rcfg().soulstoneRaid then return false end
	if UnitAffectingCombat("player") or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return false end
	if AurasHidden() then return false end
	local _, kind = IsInInstance()
	if kind ~= "raid" then return false end
	local _, cls = UnitClass("player")
	if issecret(cls) or cls ~= "WARLOCK" then return false end
	for _, u in ipairs(GroupUnits()) do
		if UnitExists(u) and HasAnyAura(u, { SOULSTONE_BUFF }) then return false end
	end
	return true
end

local LUST_CLASSES = { MAGE = true, SHAMAN = true, EVOKER = true, HUNTER = true }
local CONSUMABLE_ICONS = {
	food = 136000,       -- Well Fed
	flask = 134830,      -- Flask / Phial
	weapon = 135225,     -- Weapon Oil / Stone
	healthstone = 538745,-- Healthstone
	lust = 136012,       -- Bloodlust / Heroism
}

local function PlayerHasBuffMatching(patterns)
	if AurasHidden() then return true end
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return false end
	for i = 1, 60 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not ok or not ns.istable(aura) then break end
		local name = aura.name
		if type(name) == "string" and not issecret(name) then
			local low = name:lower()
			for _, pat in ipairs(patterns) do
				if low:find(pat, 1, true) then return true end
			end
		end
	end
	return false
end

function REM.MissingConsumables()
	local c = rcfg()
	if not c.consumables then return {} end
	if UnitAffectingCombat("player") or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return {} end
	if not REM.InMPlusOrRaid() then return {} end
	local missing = {}
	if c.checkFood and not PlayerHasBuffMatching({ "well fed" }) then
		missing[#missing + 1] = { name = "Food (Well Fed)", icon = CONSUMABLE_ICONS.food, detail = "Eat food for a Well Fed buff before pulling." }
	end
	if c.checkFlask and not PlayerHasBuffMatching({ "flask", "phial" }) then
		missing[#missing + 1] = { name = "Flask / Phial", icon = CONSUMABLE_ICONS.flask, detail = "No active flask or phial buff detected." }
	end
	if c.checkWeaponOil then
		local hasMH, hasOH = false, false
		if C_Item and C_Item.GetWeaponEnchantInfo then
			local ok, mh, _, _, _, oh = pcall(C_Item.GetWeaponEnchantInfo)
			if ok then
				hasMH = not issecret(mh) and mh and true or false
				hasOH = not issecret(oh) and oh and true or false
			end
		end
		if not hasMH and not hasOH then
			missing[#missing + 1] = { name = "Weapon Oil / Stone", icon = CONSUMABLE_ICONS.weapon, detail = "No temporary weapon enchant on your weapons." }
		end
	end
	if c.checkHealthstone then
		local hasWarlock = false
		for _, u in ipairs(GroupUnits()) do
			if UnitExists(u) then
				local _, cls = UnitClass(u)
				if not issecret(cls) and cls == "WARLOCK" then hasWarlock = true; break end
			end
		end
		if hasWarlock and C_Item and C_Item.GetItemCount then
			local ok1, c1 = pcall(C_Item.GetItemCount, 5512)
			local ok2, c2 = pcall(C_Item.GetItemCount, 224464)
			local total = ((ok1 and not issecret(c1) and tonumber(c1)) or 0) + ((ok2 and not issecret(c2) and tonumber(c2)) or 0)
			if total <= 0 then
				missing[#missing + 1] = { name = "Healthstone", icon = CONSUMABLE_ICONS.healthstone, detail = "There is a Warlock in your group — grab a Healthstone!" }
			end
		end
	end
	if c.checkLust then
		local hasLust = false
		for _, u in ipairs(GroupUnits()) do
			if UnitExists(u) then
				local _, cls = UnitClass(u)
				if not issecret(cls) and LUST_CLASSES[cls] then hasLust = true; break end
			end
		end
		if not hasLust then
			missing[#missing + 1] = { name = "No Bloodlust", icon = CONSUMABLE_ICONS.lust, detail = "No Mage, Shaman, Evoker, or Hunter in the group (bring Drums)." }
		end
	end
	return missing
end

-- Spec & Talent Loadout Reminder (Rated PvP before gates & Dungeons / Mythic+ before key starts).
-- Saved per character in StinkieUIDB.loadoutReminders[charKey] so alts keep their own PvP/M+ loadouts.
local function LoadoutStore(create)
	if not StinkieUIDB then return nil end
	if create and not StinkieUIDB.loadoutReminders then StinkieUIDB.loadoutReminders = {} end
	local map = StinkieUIDB.loadoutReminders
	if not map then return nil end
	local key = (ns.CharKey and ns.CharKey()) or UnitName("player") or "Player"
	if create and not map[key] then map[key] = {} end
	return map[key]
end

function REM.CurrentSpecAndLoadout()
	local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or _G.GetSpecialization
	local getInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or _G.GetSpecializationInfo
	if not (getSpec and getInfo) then return nil end
	local ok, idx = pcall(getSpec)
	if not (ok and type(idx) == "number" and idx > 0) then return nil end
	local ok2, specID, specName, _, specIcon = pcall(getInfo, idx)
	if not (ok2 and type(specID) == "number" and specID > 0) then return nil end
	local configID, loadoutName
	if C_ClassTalents and C_ClassTalents.GetLastSelectedSavedConfigID then
		local okC, cid = pcall(C_ClassTalents.GetLastSelectedSavedConfigID, specID)
		if okC and type(cid) == "number" and cid > 0 then
			configID = cid
			if C_Traits and C_Traits.GetConfigInfo then
				local okI, info = pcall(C_Traits.GetConfigInfo, cid)
				if okI and ns.istable(info) and type(info.name) == "string" and info.name ~= "" then
					loadoutName = info.name
				end
			end
		end
	end
	return specID, specName, specIcon, configID, loadoutName or "Starter / Custom"
end

-- Returns the player's available specs: { { index, specID, name, icon }, ... }
function REM.CharacterSpecs()
	local out = {}
	local _, _, classID = UnitClass("player")
	local numSpecs = C_SpecializationInfo and C_SpecializationInfo.GetNumSpecializationsForClassID and classID
		and C_SpecializationInfo.GetNumSpecializationsForClassID(classID) or 0
	if numSpecs > 0 and GetSpecializationInfoForClassID then
		for i = 1, numSpecs do
			local ok, sid, sname, _, sicon = pcall(GetSpecializationInfoForClassID, classID, i)
			if ok and type(sid) == "number" and sid > 0 then
				out[#out + 1] = { index = i, specID = sid, name = sname or ("Spec " .. i), icon = sicon or 132222 }
			end
		end
	elseif GetNumSpecializations then
		local getInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or _G.GetSpecializationInfo
		local n = GetNumSpecializations() or 0
		for i = 1, n do
			local ok, sid, sname, _, sicon = pcall(getInfo, i)
			if ok and type(sid) == "number" and sid > 0 then
				out[#out + 1] = { index = i, specID = sid, name = sname or ("Spec " .. i), icon = sicon or 132222 }
			end
		end
	end
	return out
end

-- Returns Blizzard saved talent loadouts for specID: { { configID, name }, ... }
function REM.SpecLoadouts(specID)
	local out = {}
	if not (specID and C_ClassTalents and C_ClassTalents.GetConfigIDsBySpecID) then return out end
	local ok, ids = pcall(C_ClassTalents.GetConfigIDsBySpecID, specID)
	if not (ok and ns.istable(ids)) then return out end
	for _, cid in ipairs(ids) do
		if type(cid) == "number" and cid > 0 then
			local name
			if C_Traits and C_Traits.GetConfigInfo then
				local okI, info = pcall(C_Traits.GetConfigInfo, cid)
				if okI and ns.istable(info) and type(info.name) == "string" and info.name ~= "" then
					name = info.name
				end
			end
			out[#out + 1] = { configID = cid, name = name or ("Loadout " .. cid) }
		end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

local function SpecRuleTable(mode, create)
	local st = LoadoutStore(create)
	if not st then return nil end
	if create and not st.bySpec then st.bySpec = {} end
	if not st.bySpec then return nil end
	if create and not st.bySpec[mode] then st.bySpec[mode] = {} end
	return st.bySpec[mode]
end

-- Gets per-spec rule for mode ("pvp"|"dungeon"|"raid"):
-- nil / "check" | { mode = "off" } | { mode = "wrong_spec" } | { mode = "loadout", configID, loadoutName }
local function ValidLoadoutMode(mode)
	return mode == "pvp" or mode == "dungeon" or mode == "raid"
end

function REM.GetSpecRule(mode, specID)
	if not (specID and ValidLoadoutMode(mode)) then return nil end
	local by = SpecRuleTable(mode, false)
	if by and by[specID] then return by[specID] end
	-- Backward compat with single-entry saved expected loadout
	local st = LoadoutStore(false)
	local legacy = st and st[mode]
	if legacy and legacy.specID then
		if legacy.specID == specID then
			return { mode = "loadout", configID = legacy.configID, loadoutName = legacy.loadoutName }
		end
		return { mode = "wrong_spec", expectedSpecName = legacy.specName, expectedLoadoutName = legacy.loadoutName }
	end
	return nil
end

function REM.GetSpecRuleValue(mode, specID)
	local r = REM.GetSpecRule(mode, specID)
	if not r then return "check" end
	if r.mode == "off" then return "off" end
	if r.mode == "wrong_spec" then return "wrong_spec" end
	if r.mode == "loadout" then
		if r.configID then return "cfg:" .. tostring(r.configID) end
		if r.loadoutName then return "name:" .. tostring(r.loadoutName) end
	end
	return "check"
end

function REM.SetSpecRule(mode, specID, value)
	if not (specID and ValidLoadoutMode(mode)) then return nil end
	local st = LoadoutStore(true)
	if not st then return nil end
	local by = SpecRuleTable(mode, true)
	-- Preserve any legacy single-entry rule on its original spec before clearing legacy slot
	local legacy = st[mode]
	if legacy and legacy.specID and not by[legacy.specID] then
		by[legacy.specID] = { mode = "loadout", configID = legacy.configID, loadoutName = legacy.loadoutName }
	end
	st[mode] = nil
	if not value or value == "" or value == "check" then
		by[specID] = nil
	elseif value == "off" then
		by[specID] = { mode = "off" }
	elseif value == "wrong_spec" then
		by[specID] = { mode = "wrong_spec" }
	else
		local cidStr = type(value) == "string" and value:match("^cfg:(%d+)$")
		local nameStr = type(value) == "string" and value:match("^name:(.+)$")
		if cidStr then
			local cid = tonumber(cidStr)
			local lName
			for _, lo in ipairs(REM.SpecLoadouts(specID)) do
				if lo.configID == cid then lName = lo.name; break end
			end
			if not lName and C_Traits and C_Traits.GetConfigInfo then
				local okI, info = pcall(C_Traits.GetConfigInfo, cid)
				if okI and ns.istable(info) and type(info.name) == "string" then lName = info.name end
			end
			by[specID] = { mode = "loadout", configID = cid, loadoutName = lName or ("Loadout " .. cid) }
		elseif nameStr then
			by[specID] = { mode = "loadout", loadoutName = nameStr }
		else
			by[specID] = nil
		end
	end
	REM.dismissedLoadoutKey = nil
	REM.Update()
	return by[specID]
end

function REM.DropdownItemsForSpec(mode, specID)
	local items = {
		{ "check", "Remind to check (default)" },
		{ "off", "Off (no reminder for this spec)" },
		{ "wrong_spec", "Warn: wrong spec" },
	}
	local seen = {}
	for _, lo in ipairs(REM.SpecLoadouts(specID)) do
		local val = "cfg:" .. tostring(lo.configID)
		seen[val] = true
		items[#items + 1] = { val, lo.name }
	end
	local cur = REM.GetSpecRuleValue(mode, specID)
	if cur ~= "check" and cur ~= "off" and cur ~= "wrong_spec" and not seen[cur] then
		local r = REM.GetSpecRule(mode, specID)
		local label = (r and r.loadoutName) or cur
		items[#items + 1] = { cur, label .. " (saved)" }
	end
	return items
end

function REM.GetExpectedLoadout(mode)
	local st = LoadoutStore(false)
	if not st then return nil end
	local specID = REM.CurrentSpecAndLoadout()
	if specID and st.bySpec and st.bySpec[mode] and st.bySpec[mode][specID] then
		return st.bySpec[mode][specID]
	end
	return st[mode] or nil
end

function REM.SetExpectedLoadout(mode)
	if not ValidLoadoutMode(mode) then return nil end
	local specID, specName, specIcon, configID, loadoutName = REM.CurrentSpecAndLoadout()
	if not specID then return nil end
	local st = LoadoutStore(true)
	if not st then return nil end
	st[mode] = nil
	local by = SpecRuleTable(mode, true)
	by[specID] = { mode = "loadout", configID = configID, loadoutName = loadoutName }
	REM.dismissedLoadoutKey = nil
	REM.Update()
	return { specID = specID, specName = specName, specIcon = specIcon, configID = configID, loadoutName = loadoutName }
end

function REM.ClearExpectedLoadout(mode)
	local st = LoadoutStore(false)
	if st then
		st[mode] = nil
		if st.bySpec then st.bySpec[mode] = nil end
	end
	REM.dismissedLoadoutKey = nil
	REM.Update()
end

function REM.IsRatedPvP()
	local P = C_PvP
	if not P then return false end
	for _, fnName in ipairs({ "IsRatedMap", "IsRatedSoloShuffle", "IsRatedSoloRBG", "IsRatedArena", "IsRatedBattleground", "IsInRatedMatchWithDeserterPenalty" }) do
		local fn = P[fnName]
		if fn then
			local ok, v = pcall(fn)
			if ok and not issecret(v) and v == true then return true end
		end
	end
	return false
end

local function ReadInstanceKey()
	local instName, kind, instID
	if GetInstanceInfo then
		local n, t, _, _, _, _, _, id = GetInstanceInfo()
		instName, kind, instID = n, t, id
	end
	if not kind and IsInInstance then kind = select(2, IsInInstance()) end
	if issecret(instName) then instName = nil end
	if issecret(instID) then instID = nil end
	local instKey = tostring(instID or instName or kind or "")
	return instName, kind, instKey
end

-- Tracks auto-dismiss transitions across PvP/Shuffle rounds, M+ start, and Raid first pull.
function REM.TrackLoadoutAutoDismiss(event)
	local _, kind, instKey = ReadInstanceKey()

	if event == "PLAYER_ENTERING_WORLD" then
		REM.pvpGatesOpened = false
		REM.pvpSawPrep = false
		REM.mplusStarted = nil
		if kind ~= "raid" or REM.raidPulledInst ~= instKey then
			REM.raidPulledInst = nil
			REM.raidPulledSpec = nil
		end
	end

	if kind ~= "arena" and kind ~= "pvp" then
		REM.pvpGatesOpened = false
		REM.pvpSawPrep = false
	else
		local state = C_PvP and C_PvP.GetActiveMatchState and C_PvP.GetActiveMatchState()
		local MS = Enum and Enum.PvPMatchState
		local engaged = (not issecret(state) and state and MS
			and (state == MS.Engaged or state == MS.PostRound or state == MS.Complete))
		if event == "PVP_MATCH_ACTIVE" or event == "PLAYER_REGEN_DISABLED" or engaged then
			REM.pvpGatesOpened = true
		elseif REM.BeforePvPGates() then
			REM.pvpSawPrep = true
		elseif REM.pvpSawPrep then
			REM.pvpGatesOpened = true
		end
	end

	if kind ~= "party" then
		REM.mplusStarted = nil
	elseif event == "CHALLENGE_MODE_START" then
		REM.mplusStarted = instKey
	elseif event == "CHALLENGE_MODE_RESET" then
		REM.mplusStarted = nil
	end

	if kind ~= "raid" then
		REM.raidPulledInst = nil
		REM.raidPulledSpec = nil
	else
		if event == "PLAYER_SPECIALIZATION_CHANGED" then
			local specID = REM.CurrentSpecAndLoadout()
			if specID and REM.raidPulledSpec and specID ~= REM.raidPulledSpec then
				REM.raidPulledInst = nil
				REM.raidPulledSpec = nil
				REM.dismissedLoadoutKey = nil
			end
		elseif event == "ENCOUNTER_START" or event == "PLAYER_REGEN_DISABLED" then
			local specID = REM.CurrentSpecAndLoadout()
			REM.raidPulledInst = instKey
			REM.raidPulledSpec = specID
		end
	end
end

function REM.LoadoutReminderState()
	local c = rcfg()
	if not c.loadoutReminder then return nil end
	if UnitAffectingCombat("player") or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return nil end
	local instName, kind, instKey = ReadInstanceKey()
	local specID, specName, specIcon, configID, loadoutName = REM.CurrentSpecAndLoadout()
	local mode
	if c.loadoutPvP ~= false and (kind == "arena" or kind == "pvp") and REM.IsRatedPvP() then
		if not REM.pvpGatesOpened and REM.BeforePvPGates() then
			REM.pvpSawPrep = true
			mode = "pvp"
		end
	elseif c.loadoutDungeon ~= false and kind == "party" then
		local activeMPlus = C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive and C_ChallengeMode.IsChallengeModeActive()
		if not activeMPlus and REM.mplusStarted ~= instKey then mode = "dungeon" end
	elseif c.loadoutRaid ~= false and kind == "raid" then
		local raidDone = (REM.raidPulledInst == instKey) and (not REM.raidPulledSpec or not specID or REM.raidPulledSpec == specID)
		if not raidDone then
			if REM.raidPulledInst == instKey and specID and REM.raidPulledSpec and specID ~= REM.raidPulledSpec then
				REM.raidPulledInst = nil
				REM.raidPulledSpec = nil
			end
			mode = "raid"
		end
	end
	if not mode then
		REM.dismissedLoadoutKey = nil
		return nil
	end
	if not specID then return nil end
	local ctxKey = mode .. ":" .. tostring(instName or kind or "") .. ":" .. tostring(specID) .. ":" .. tostring(configID or 0)
	if REM.dismissedLoadoutKey == ctxKey then return nil end
	local rule = REM.GetSpecRule(mode, specID)
	local whereLabel = mode == "pvp" and "Rated PvP" or (mode == "raid" and "Raid" or "Dungeon")
	if rule then
		if rule.mode == "off" then return nil end
		if rule.mode == "wrong_spec" then
			local curStr = string.format("%s (%s)", specName or "?", loadoutName or "Custom")
			local expNote = rule.expectedSpecName
				and string.format("\nExpected for %s: %s (%s)", whereLabel, rule.expectedSpecName, rule.expectedLoadoutName or "Custom")
				or string.format("\n%s is marked as wrong spec for %s.", specName or "This spec", whereLabel)
			local text = rule.expectedSpecName
				and string.format("SPEC: WRONG (expected %s)", rule.expectedSpecName)
				or string.format("SPEC: WRONG (%s)", whereLabel)
			return {
				mode = mode, mismatch = true, ctxKey = ctxKey,
				icon = specIcon or 132222,
				text = text,
				detail = string.format("Current: %s%s\nClick to dismiss.", curStr, expNote),
			}
		end
		if rule.mode == "loadout" then
			local sameLoadout = (rule.configID and configID and rule.configID == configID)
				or (rule.loadoutName and rule.loadoutName == loadoutName)
			if sameLoadout then return nil end
			local curStr = string.format("%s (%s)", specName or "?", loadoutName or "Custom")
			local expName = rule.loadoutName or "Saved Loadout"
			return {
				mode = mode, mismatch = true, ctxKey = ctxKey,
				icon = specIcon or 132222,
				text = string.format("SPEC: %s (expected %s)", loadoutName or "Custom", expName),
				detail = string.format("Current: %s\nExpected for %s (%s): %s\nClick to dismiss.", curStr, specName or "?", whereLabel, expName),
			}
		end
	end
	return {
		mode = mode, mismatch = false, ctxKey = ctxKey,
		icon = specIcon or 132222,
		text = string.format("SPEC: %s", loadoutName or "Custom"),
		detail = string.format("Current: %s (%s)\nPick a preferred loadout for %s in Quality of Life > Reminders to only warn on mismatches.\nClick to dismiss.", specName or "?", loadoutName or "Custom", specName or "this spec"),
	}
end

-- Missing PvP Medallion / CC-breaker trinket check before PvP gates open.
local PVP_TRINKET_SPELLS = {
	[336126] = true, -- Gladiator's Medallion (Retail)
	[336135] = true, -- Adaptation
	[336128] = true, -- Relentless
	[208683] = true, -- Gladiator's Medallion (legacy)
	[195710] = true, -- Honorable Medallion
	[42292]  = true, -- PvP Trinket (Classic / WoW Forever)
	[5579]   = true, -- Insignia of the Alliance/Horde (Classic)
	[23273]  = true, [23274] = true, [23276] = true, [23277] = true, -- Classic class Insignias
	[24497]  = true, [25824] = true,
}

function REM.HasPvPTrinket()
	if not GetInventoryItemID then return true end
	local uncached = false
	for _, slot in ipairs({ 13, 14 }) do
		local itemID = GetInventoryItemID("player", slot)
		if itemID and not issecret(itemID) then
			local sawData = false
			local getSpell = (C_Item and C_Item.GetItemSpell) or _G.GetItemSpell
			if getSpell then
				local ok, sName, sID = pcall(getSpell, itemID)
				if ok then
					if not issecret(sID) and sID and PVP_TRINKET_SPELLS[sID] then return true end
					if not issecret(sName) and type(sName) == "string" and sName ~= "" then
						sawData = true
						local low = sName:lower()
						if low:find("medallion", 1, true) or low:find("pvp trinket", 1, true) or low:find("adaptation", 1, true) then
							return true
						end
					end
				end
			end
			local getName = (C_Item and C_Item.GetItemNameByID) or (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
			if getName then
				local okN, iName = pcall(getName, itemID)
				if okN and not issecret(iName) and type(iName) == "string" and iName ~= "" then
					sawData = true
					local low = iName:lower()
					if low:find("medallion", 1, true) or low:find("insignia of the", 1, true) or low:find("sigil of adaptation", 1, true) then
						return true
					end
				end
			end
			if not sawData then
				uncached = true
				if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
			end
		end
	end
	if uncached then return true end
	return false
end

function REM.MissingPvPTrinket()
	local c = rcfg()
	if not c.pvpTrinket then return false end
	if UnitAffectingCombat("player") or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return false end
	if not REM.BeforePvPGates() then return false end
	return not REM.HasPvPTrinket()
end

-- GPU-driven pulsing flash/glow aura for high-visibility reminders (zero OnUpdate CPU).
local function SetReminderGlow(frame, on, color)
	if not frame then return end
	local g = frame.SUIRemGlow
	if not on then
		if g then
			if g.ag and g.ag.Stop then g.ag:Stop() end
			g:Hide()
		end
		return
	end
	local col = color or { 1.00, 0.30, 0.20 }
	if not g then
		g = CreateFrame("Frame", nil, frame)
		local lvl = (frame.GetFrameLevel and frame:GetFrameLevel()) or 1
		g:SetFrameLevel(math.max(0, lvl - 1))
		g:SetPoint("TOPLEFT", frame, "TOPLEFT", -6, 6)
		g:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 6, -6)
		-- Soft outer bloom + crisp inner bright border + subtle pulsing wash, all ADD blend
		local wash = g:CreateTexture(nil, "BACKGROUND")
		wash:SetAllPoints()
		wash:SetBlendMode("ADD")
		g.wash = wash
		local outer = {}
		for i = 1, 4 do
			local t = g:CreateTexture(nil, "BORDER")
			t:SetBlendMode("ADD")
			outer[i] = t
		end
		outer[1]:SetPoint("TOPLEFT", -3, 3); outer[1]:SetPoint("TOPRIGHT", 3, 3); outer[1]:SetHeight(5)
		outer[2]:SetPoint("BOTTOMLEFT", -3, -3); outer[2]:SetPoint("BOTTOMRIGHT", 3, -3); outer[2]:SetHeight(5)
		outer[3]:SetPoint("TOPLEFT", -3, 3); outer[3]:SetPoint("BOTTOMLEFT", -3, -3); outer[3]:SetWidth(5)
		outer[4]:SetPoint("TOPRIGHT", 3, 3); outer[4]:SetPoint("BOTTOMRIGHT", 3, -3); outer[4]:SetWidth(5)
		g.outer = outer
		local inner = {}
		for i = 1, 4 do
			local t = g:CreateTexture(nil, "ARTWORK")
			t:SetBlendMode("ADD")
			inner[i] = t
		end
		inner[1]:SetPoint("TOPLEFT", 1, -1); inner[1]:SetPoint("TOPRIGHT", -1, -1); inner[1]:SetHeight(2)
		inner[2]:SetPoint("BOTTOMLEFT", 1, 1); inner[2]:SetPoint("BOTTOMRIGHT", -1, 1); inner[2]:SetHeight(2)
		inner[3]:SetPoint("TOPLEFT", 1, -1); inner[3]:SetPoint("BOTTOMLEFT", 1, 1); inner[3]:SetWidth(2)
		inner[4]:SetPoint("TOPRIGHT", -1, -1); inner[4]:SetPoint("BOTTOMRIGHT", -1, 1); inner[4]:SetWidth(2)
		g.inner = inner
		if g.CreateAnimationGroup then
			local ag = g:CreateAnimationGroup()
			ag:SetLooping("BOUNCE")
			local a = ag:CreateAnimation("Alpha")
			a:SetFromAlpha(0.20)
			a:SetToAlpha(1.00)
			a:SetDuration(0.42)
			a:SetSmoothing("IN_OUT")
			g.ag = ag
		end
		frame:HookScript("OnHide", function()
			if g.ag and g.ag.Stop then g.ag:Stop() end
		end)
		frame.SUIRemGlow = g
	end
	g.wash:SetColorTexture(col[1], col[2], col[3], 0.24)
	for i = 1, 4 do
		g.outer[i]:SetColorTexture(col[1], col[2], col[3], 0.55)
		g.inner[i]:SetColorTexture(math.min(1, col[1] + 0.25), math.min(1, col[2] + 0.25), math.min(1, col[3] + 0.25), 0.95)
	end
	g:Show()
	if g.ag and (not g.ag.IsPlaying or not g.ag:IsPlaying()) then g.ag:Play() end
end
REM.SetReminderGlow = SetReminderGlow

local function CreateAlertBox(name, moverKey, moverLabel, pointKey, iconTex, borderCol)
	local f = CreateFrame("Frame", name, UIParent)
	f:SetFrameStrata("HIGH")
	f:SetSize(220, 44)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetPoint("LEFT", 0, 0)
	f.icon:SetTexture(iconTex)
	ns.ZoomIcon(f.icon)
	f.iconBox = CreateFrame("Frame", nil, f)
	f.iconBox:SetAllPoints(f.icon)
	ns.CreateBackdrop(f.iconBox, 0)
	ns.SetBorderColor(f.iconBox, borderCol[1], borderCol[2], borderCol[3], 1)
	f.text = f:CreateFontString(nil, "OVERLAY")
	f.text:SetPoint("LEFT", f.icon, "RIGHT", 8, 0)
	f.text:SetJustifyH("LEFT")
	ns:RegisterMover(moverKey, f, moverLabel,
		function() return rcfg()[pointKey] end,
		function(p) rcfg()[pointKey] = p end)
	f:Hide()
	return f
end

local function LayoutAlertBox(f, sz, txt, style, point)
	f.icon:SetSize(sz, sz)
	ns.ApplyText(f.text, style)
	f.text:SetText(txt)
	local fontSize = (style and style.size) or 18
	local tw = f.text.GetStringWidth and f.text:GetStringWidth() or 0
	if issecret(tw) or type(tw) ~= "number" or tw <= 0 then
		tw = fontSize * math.max(4, #txt) * 0.55
	end
	local gap = 8
	f:SetSize(math.ceil(sz + gap + tw), math.ceil(math.max(sz, fontSize + 6)))
	ns:ApplyPoint(f, point)
end

function REM.Update()
	local c = rcfg()
	if REM.petFrame then
		local f = REM.petFrame
		local sz = c.missingPetSize or 40
		local mode = REM.MissingPetMode()
		local useSac = (mode == "sac") or (REM.testing and c.missingPet and REM.HasGrimoireOfSacrifice())
		local txt
		if useSac then
			txt = (c.missingPetSacText and c.missingPetSacText ~= "") and c.missingPetSacText or "SAC A PET!"
			local sacIcon = (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(GRIMOIRE_SACRIFICE_SPELL)) or 538443
			f.icon:SetTexture(sacIcon)
		else
			txt = (c.missingPetText and c.missingPetText ~= "") and c.missingPetText or "PET MISSING!"
			f.icon:SetTexture(132161)
		end
		ns.ZoomIcon(f.icon)
		LayoutAlertBox(f, sz, txt, c.missingPetTextStyle, c.missingPetPoint)
		f.SUIActive = c.missingPet and true or false
		local show = (REM.testing and c.missingPet) or (mode ~= nil)
		f:SetShown(show and true or false)
		SetReminderGlow(f, show and c.missingPetGlow, useSac and { 0.85, 0.30, 1.00 } or { 1.00, 0.22, 0.18 })
	end
	if REM.buffFrame then
		local f = REM.buffFrame
		local sz = c.missingBuffsSize or 36
		local list
		if REM.testing and c.missingBuffs then
			list = {
				{ name = GROUP_BUFFS[1].name, icon = GROUP_BUFFS[1].icon, missingCount = 2 },
				{ name = GROUP_BUFFS[2].name, icon = GROUP_BUFFS[2].icon, missingCount = 1 },
				{ name = GROUP_BUFFS[3].name, icon = GROUP_BUFFS[3].icon, missingCount = 3 },
			}
		else
			list = REM.MissingGroupBuffs()
		end
		f.icons = f.icons or {}
		local gap = 4
		for i, item in ipairs(list) do
			local b = f.icons[i]
			if not b then
				b = CreateFrame("Frame", nil, f)
				b.tex = b:CreateTexture(nil, "ARTWORK")
				b.tex:SetAllPoints()
				ns.CreateBackdrop(b, 0)
				ns.SetBorderColor(b, 0.95, 0.25, 0.25, 1)
				b:EnableMouse(true)
				b:SetScript("OnEnter", function(self)
					if not self.buffInfo then return end
					GameTooltip:SetOwner(self, "ANCHOR_TOP")
					GameTooltip:SetText("Missing: " .. self.buffInfo.name, 1, 0.35, 0.35)
					GameTooltip:AddLine(self.buffInfo.missingCount .. " group member" .. (self.buffInfo.missingCount == 1 and "" or "s") .. " missing this buff", 0.9, 0.9, 0.9)
					GameTooltip:Show()
				end)
				b:SetScript("OnLeave", function() GameTooltip:Hide() end)
				f.icons[i] = b
			end
			b:SetSize(sz, sz)
			b.tex:SetTexture(item.icon)
			ns.ZoomIcon(b.tex)
			b.buffInfo = item
			b:ClearAllPoints()
			b:SetPoint("LEFT", f, "LEFT", (i - 1) * (sz + gap), 0)
			b:Show()
		end
		for i = #list + 1, #f.icons do f.icons[i]:Hide() end
		local n = math.max(1, #list)
		f:SetSize(n * sz + (n - 1) * gap, sz)
		ns:ApplyPoint(f, c.missingBuffsPoint)
		f.SUIActive = c.missingBuffs and true or false
		local showBuffs = #list > 0
		f:SetShown(showBuffs)
		SetReminderGlow(f, showBuffs and c.missingBuffsGlow, { 1.00, 0.28, 0.25 })
	end
	if REM.ssFrame then
		local f = REM.ssFrame
		local sz = c.soulstoneSize or 36
		local txt = (c.soulstoneText and c.soulstoneText ~= "") and c.soulstoneText or "SOULSTONE A HEALER!"
		LayoutAlertBox(f, sz, txt, c.soulstoneTextStyle, c.soulstonePoint)
		f.SUIActive = c.soulstoneRaid and true or false
		local show = (REM.testing and c.soulstoneRaid) or REM.ShouldShowSoulstone()
		f:SetShown(show and true or false)
		SetReminderGlow(f, show and c.soulstoneGlow, { 0.78, 0.42, 1.00 })
	end
	if REM.consFrame then
		local f = REM.consFrame
		local sz = c.consumablesSize or 36
		local list
		if REM.testing and c.consumables then
			list = {
				{ name = "Food (Well Fed)", icon = CONSUMABLE_ICONS.food, detail = "Preview: missing food buff." },
				{ name = "Flask / Phial", icon = CONSUMABLE_ICONS.flask, detail = "Preview: missing flask." },
				{ name = "Weapon Oil / Stone", icon = CONSUMABLE_ICONS.weapon, detail = "Preview: missing weapon enchant." },
			}
		else
			list = REM.MissingConsumables()
		end
		f.icons = f.icons or {}
		local gap = 4
		for i, item in ipairs(list) do
			local b = f.icons[i]
			if not b then
				b = CreateFrame("Frame", nil, f)
				b.tex = b:CreateTexture(nil, "ARTWORK")
				b.tex:SetAllPoints()
				ns.CreateBackdrop(b, 0)
				ns.SetBorderColor(b, 0.95, 0.60, 0.15, 1)
				b:EnableMouse(true)
				b:SetScript("OnEnter", function(self)
					if not self.consInfo then return end
					GameTooltip:SetOwner(self, "ANCHOR_TOP")
					GameTooltip:SetText("Missing: " .. self.consInfo.name, 1, 0.65, 0.20)
					if self.consInfo.detail then GameTooltip:AddLine(self.consInfo.detail, 0.9, 0.9, 0.9) end
					GameTooltip:Show()
				end)
				b:SetScript("OnLeave", function() GameTooltip:Hide() end)
				f.icons[i] = b
			end
			b:SetSize(sz, sz)
			b.tex:SetTexture(item.icon)
			ns.ZoomIcon(b.tex)
			b.consInfo = item
			b:ClearAllPoints()
			b:SetPoint("LEFT", f, "LEFT", (i - 1) * (sz + gap), 0)
			b:Show()
		end
		for i = #list + 1, #f.icons do f.icons[i]:Hide() end
		local n = math.max(1, #list)
		f:SetSize(n * sz + (n - 1) * gap, sz)
		ns:ApplyPoint(f, c.consumablesPoint)
		f.SUIActive = c.consumables and true or false
		local showCons = #list > 0
		f:SetShown(showCons)
		SetReminderGlow(f, showCons and c.consumablesGlow, { 1.00, 0.62, 0.15 })
	end
	if REM.loadoutFrame then
		local f = REM.loadoutFrame
		local sz = c.loadoutSize or 36
		local st = REM.LoadoutReminderState()
		if not st and REM.testing and c.loadoutReminder then
			local _, _, sIcon, _, lName = REM.CurrentSpecAndLoadout()
			st = {
				mismatch = false, icon = sIcon or 132222,
				text = string.format("SPEC: %s", lName or "Mythic+"),
				detail = "Preview: Spec & Talent Loadout reminder (Rated PvP before gates, Dungeons before key starts & Raids before first pull).",
			}
		end
		f.loadoutState = st
		f.SUIActive = c.loadoutReminder and true or false
		if st then
			f.icon:SetTexture(st.icon or 132222)
			ns.ZoomIcon(f.icon)
			if st.mismatch then
				ns.SetBorderColor(f.iconBox, 1.00, 0.25, 0.25, 1)
			else
				ns.SetBorderColor(f.iconBox, 1.00, 0.78, 0.22, 1)
			end
			LayoutAlertBox(f, sz, st.text, c.loadoutTextStyle, c.loadoutPoint)
			f:Show()
			SetReminderGlow(f, c.loadoutGlow, st.mismatch and { 1.00, 0.25, 0.25 } or { 1.00, 0.78, 0.22 })
		else
			ns:ApplyPoint(f, c.loadoutPoint)
			f:Hide()
			SetReminderGlow(f, false)
		end
	end
	if REM.trinketFrame then
		local f = REM.trinketFrame
		local sz = c.pvpTrinketSize or 36
		local showTrk = REM.MissingPvPTrinket() or (REM.testing and c.pvpTrinket)
		f.SUIActive = c.pvpTrinket and true or false
		if showTrk then
			LayoutAlertBox(f, sz, "NO PVP TRINKET!", c.pvpTrinketTextStyle, c.pvpTrinketPoint)
			f:Show()
			SetReminderGlow(f, c.pvpTrinketGlow, { 1.00, 0.25, 0.20 })
		else
			ns:ApplyPoint(f, c.pvpTrinketPoint)
			f:Hide()
			SetReminderGlow(f, false)
		end
	end
end

function REM.SetTestMode(on)
	REM.testing = on and true or false
	REM.Update()
end

local remQueued = false
local function QueueReminders()
	if remQueued then return end
	remQueued = true
	C_Timer.After(0.25, function()
		remQueued = false
		pcall(REM.Update)
	end)
end

local function InitReminders()
	REM.petFrame = CreateAlertBox("StinkieUI_MissingPet", "missingPet", "Missing Pet", "missingPetPoint", 132161, { 1, 0.25, 0.25 })
	REM.buffFrame = CreateFrame("Frame", "StinkieUI_MissingBuffs", UIParent)
	REM.buffFrame:SetFrameStrata("HIGH")
	REM.buffFrame:SetSize(120, 36)
	ns:RegisterMover("missingBuffs", REM.buffFrame, "Missing Group Buffs",
		function() return rcfg().missingBuffsPoint end,
		function(p) rcfg().missingBuffsPoint = p end)
	REM.buffFrame:Hide()
	REM.ssFrame = CreateAlertBox("StinkieUI_SoulstoneRaid", "soulstoneRaid", "Raid Soulstone", "soulstonePoint", 136210, { 0.72, 0.45, 1.00 })
	REM.consFrame = CreateFrame("Frame", "StinkieUI_Consumables", UIParent)
	REM.consFrame:SetFrameStrata("HIGH")
	REM.consFrame:SetSize(120, 36)
	ns:RegisterMover("consumables", REM.consFrame, "Consumables Reminder",
		function() return rcfg().consumablesPoint end,
		function(p) rcfg().consumablesPoint = p end)
	REM.consFrame:Hide()
	REM.loadoutFrame = CreateAlertBox("StinkieUI_LoadoutReminder", "loadoutReminder", "Spec & Loadout Reminder", "loadoutPoint", 132222, { 1.00, 0.78, 0.22 })
	REM.trinketFrame = CreateAlertBox("StinkieUI_PvPTrinketReminder", "pvpTrinket", "Missing PvP Trinket", "pvpTrinketPoint", [[Interface\Icons\INV_Jewelry_TrinketPVP_01]], { 1.00, 0.30, 0.22 })
	REM.loadoutFrame:EnableMouse(true)
	REM.loadoutFrame:SetScript("OnMouseUp", function(self)
		if self.loadoutState and self.loadoutState.ctxKey then
			REM.dismissedLoadoutKey = self.loadoutState.ctxKey
			self:Hide()
		end
	end)
	REM.loadoutFrame:SetScript("OnEnter", function(self)
		if not (self.loadoutState and GameTooltip) then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(self.loadoutState.mismatch and "Wrong Spec / Talent Loadout" or "Check Spec / Talent Loadout", 1, 0.82, 0.25)
		if self.loadoutState.detail then GameTooltip:AddLine(self.loadoutState.detail, 0.9, 0.9, 0.9, true) end
		GameTooltip:Show()
	end)
	REM.loadoutFrame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

	-- Dedicated UNIT_AURA listener: only active out of combat when at least one reminder is on,
	-- avoiding hundreds of wasted aura events per second during raids and M+ pulls.
	local remAuraEv = CreateFrame("Frame")
	remAuraEv:SetScript("OnEvent", function(_, event, unit)
		if event == "BAG_UPDATE_DELAYED" or event == "UNIT_INVENTORY_CHANGED" then
			if rcfg().consumables or rcfg().pvpTrinket then QueueReminders() end
		elseif not issecret(unit) and (unit == "player" or (type(unit) == "string" and (unit:find("^party") or unit:find("^raid")))) then
			if unit == "player" then REM.TrackLoadoutAutoDismiss("UNIT_AURA") end
			QueueReminders()
		end
	end)
	local function SyncRemAuraEvent(inCombat)
		local c = rcfg()
		local wantAny = (not inCombat) and (c.missingPet or c.missingBuffs or c.soulstoneRaid or c.consumables or c.loadoutReminder or c.pvpTrinket) and true or false
		local wantGroup = wantAny and (c.missingBuffs or c.soulstoneRaid) and (IsInGroup and IsInGroup() or IsInRaid and IsInRaid()) and true or false
		local mode = not wantAny and false or (wantGroup and "all" or "player")
		local wantInv = wantAny and (c.consumables or c.pvpTrinket) and true or false
		local wantBags = wantAny and c.consumables and true or false
		if remAuraEv.listening == mode and remAuraEv.wantInv == wantInv and remAuraEv.wantBags == wantBags then return end
		remAuraEv.listening = mode
		remAuraEv.wantInv = wantInv
		remAuraEv.wantBags = wantBags
		remAuraEv:UnregisterAllEvents()
		if mode == "all" then
			remAuraEv:RegisterEvent("UNIT_AURA")
		elseif mode == "player" then
			remAuraEv:RegisterUnitEvent("UNIT_AURA", "player")
		end
		if wantInv then
			if wantBags then remAuraEv:RegisterEvent("BAG_UPDATE_DELAYED") end
			remAuraEv:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
		end
	end
	REM.SyncAuraEvent = SyncRemAuraEvent

	for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
		"UNIT_PET", "GROUP_ROSTER_UPDATE", "PVP_MATCH_STATE_CHANGED", "PVP_MATCH_ACTIVE",
		"PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_DEAD", "PLAYER_ALIVE",
		"PLAYER_UNGHOST", "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED",
		"ACTIVE_COMBAT_CONFIG_CHANGED", "SPELLS_CHANGED", "CHALLENGE_MODE_START", "CHALLENGE_MODE_RESET",
		"ENCOUNTER_START" }) do
		ns:On(ev, function(event)
			if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
				SyncRemAuraEvent(UnitAffectingCombat("player") and true or false)
			end
			REM.TrackLoadoutAutoDismiss(event)
			QueueReminders()
		end)
	end
	ns:On("PLAYER_REGEN_DISABLED", function(event)
		REM.TrackLoadoutAutoDismiss(event)
		SyncRemAuraEvent(true)
		QueueReminders()
	end)
	ns:On("PLAYER_REGEN_ENABLED", function() SyncRemAuraEvent(false); QueueReminders() end)
	table.insert(ns.lockCallbacks, function(unlocked)
		REM.SetTestMode(unlocked)
	end)
	SyncRemAuraEvent(UnitAffectingCombat("player") and true or false)
	REM.Update()
end

---------------------------------------------------------------------------
-- Battle Res standalone button (PvE): shows your class's battle res
-- (Rebirth, Soulstone, Raise Ally, Intercession) with available charge
-- count, recharge refill swipe, and cooldown timer when 0 charges remain.
-- SecureActionButtonTemplate: geometry/attributes only change out of combat
-- via ns:RunOOC; cooldown & charge visuals update safely in combat and handle
-- Midnight secret charge/cooldown values via DurationObjects and SetText.
---------------------------------------------------------------------------
local BR = {}
ns.BattleRes = BR

BR.SPELLS = {
	20484,  -- Rebirth (Druid)
	20707,  -- Soulstone (Warlock)
	61999,  -- Raise Ally (Death Knight)
	391054, -- Intercession (Paladin)
}
local BRES_PREVIEW_SPELL = 20707
local BRES_FALLBACK_ICON = [[Interface\Icons\Spell_Shadow_SoulGem]]

local function BresSpellKnown(id)
	local SB = C_SpellBook
	if SB then
		if SB.IsSpellKnownOrInSpellBook and SB.IsSpellKnownOrInSpellBook(id) then return true end
		if SB.IsSpellKnown and SB.IsSpellKnown(id) then return true end
	end
	if IsPlayerSpell and IsPlayerSpell(id) then return true end
	if IsSpellKnown and IsSpellKnown(id) then return true end
	return false
end

function BR.FindSpell()
	for _, id in ipairs(BR.SPELLS) do
		if BresSpellKnown(id) then return id end
	end
	return nil
end

function BR.InWhere(where)
	if where == "always" then return true end
	local _, instanceType = IsInInstance()
	if where == "mplusRaid" then
		if instanceType == "raid" then return true end
		local active = C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive and C_ChallengeMode.IsChallengeModeActive()
		return active and true or false
	end
	-- "pve" (default): dungeons (including M+) and raids
	return instanceType == "party" or instanceType == "raid"
end

-- True when any connected party or raid teammate (excluding yourself and Feign Death) is dead.
-- Remembers BR.deadUnit so raid UNIT_HEALTH ticks stay O(1) even while someone is dead.
function BR.AnyGroupMemberDead()
	if IsInRaid and IsInRaid() then
		local n = GetNumGroupMembers and GetNumGroupMembers() or 0
		for i = 1, n do
			local u = "raid" .. i
			if UnitExists(u) then
				local isMe = UnitIsUnit(u, "player")
				if issecret(isMe) or not isMe then
					local conn = UnitIsConnected and UnitIsConnected(u)
					if issecret(conn) or conn ~= false then
						local dead = UnitIsDeadOrGhost(u)
						if not issecret(dead) and dead then
							local feign = UnitIsFeignDeath and UnitIsFeignDeath(u)
							if issecret(feign) or not feign then
								BR.deadUnit = u
								return true
							end
						end
					end
				end
			end
		end
	elseif IsInGroup and IsInGroup() then
		for i = 1, 4 do
			local u = "party" .. i
			if UnitExists(u) then
				local conn = UnitIsConnected and UnitIsConnected(u)
				if issecret(conn) or conn ~= false then
					local dead = UnitIsDeadOrGhost(u)
					if not issecret(dead) and dead then
						local feign = UnitIsFeignDeath and UnitIsFeignDeath(u)
						if issecret(feign) or not feign then
							BR.deadUnit = u
							return true
						end
					end
				end
			end
		end
	end
	BR.deadUnit = nil
	return false
end

local function ApplyCooldownDuration(cd, durObj, start, dur)
	if durObj and cd.SetCooldownFromDurationObject then
		cd:SetCooldownFromDurationObject(durObj)
	elseif start and dur and not issecret(start) and not issecret(dur) and dur > 0 then
		cd:SetCooldown(start, dur)
	else
		cd:Clear()
	end
end

local function BuildBattleResButton()
	if BR.btn then return BR.btn end
	local btn = CreateFrame("Button", "StinkieUI_BattleResButton", UIParent, "SecureActionButtonTemplate")
	btn:RegisterForClicks("AnyUp", "AnyDown")
	btn:SetClampedToScreen(true)
	ns.CreateBackdrop(btn, 0)

	local icon = btn:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	ns.ZoomIcon(icon)
	btn.Icon = icon

	-- Charge refill sweep (subtle swipe + edge, no countdown text)
	local chargeCD = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
	chargeCD:SetAllPoints()
	chargeCD:SetFrameLevel(btn:GetFrameLevel() + 1)
	chargeCD:SetSwipeTexture(ns.TEXTURE)
	chargeCD:SetSwipeColor(0, 0, 0, 0.35)
	chargeCD:SetDrawBling(false)
	chargeCD:SetDrawEdge(true)
	chargeCD:SetDrawSwipe(true)
	chargeCD:SetHideCountdownNumbers(true)
	btn.ChargeCooldown = chargeCD

	-- Main cooldown swipe + countdown text (shown when 0 charges left or on regular CD)
	local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
	cd:SetAllPoints()
	cd:SetFrameLevel(btn:GetFrameLevel() + 2)
	cd:SetSwipeTexture(ns.TEXTURE)
	cd:SetSwipeColor(0, 0, 0, 0.75)
	cd:SetDrawBling(false)
	cd:SetDrawEdge(false)
	cd:SetHideCountdownNumbers(false)
	btn.Cooldown = cd

	local textLayer = CreateFrame("Frame", nil, btn)
	textLayer:SetAllPoints()
	textLayer:SetFrameLevel(btn:GetFrameLevel() + 4)
	btn.Count = ns.CreateText(textLayer, 16, "RIGHT")
	btn.Count:SetPoint("BOTTOMRIGHT", -2, 2)

	btn:SetScript("OnEnter", function(self)
		if self:GetAlpha() == 0 or not brcfg().showTooltip or not self.spellID then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetSpellByID(self.spellID)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function()
		if GameTooltip then GameTooltip:Hide() end
	end)
	btn:HookScript("OnShow", function()
		BR.UpdateVisibility()
		BR.UpdateCooldown()
	end)

	ns:RegisterMover("battleRes", btn, "Battle Res",
		function() return brcfg().point end,
		function(p) brcfg().point = p end)
	btn:Hide()
	BR.btn = btn
	return btn
end

function BR.UpdateVisibility()
	local btn = BR.btn
	if not btn then return end
	local c = brcfg()
	local preview = BR.testMode or (ns.unlocked and c.enabled)
	if preview then
		btn:SetAlpha(1)
		return
	end
	local wasAlpha = btn:GetAlpha() or 0
	local visible = true
	if c.onlyInCombat then
		local inCombat = UnitAffectingCombat("player")
		if not issecret(inCombat) and not inCombat then visible = false end
	end
	if visible and c.onlyWhenDead and not BR.AnyGroupMemberDead() then
		visible = false
	end
	btn:SetAlpha(visible and 1 or 0)
	if visible and wasAlpha == 0 and btn:IsShown() then BR.UpdateCooldown() end
end

function BR.UpdateCooldown()
	local btn = BR.btn
	if not btn or not btn:IsShown() or btn:GetAlpha() == 0 then return end
	local c = brcfg()
	local cc = c.countStyle and c.countStyle.color or { 1, 1, 1 }
	if BR.testMode or (ns.unlocked and c.enabled) then
		btn.Icon:SetDesaturated(false)
		btn.Count:SetText("2")
		btn.Count:SetTextColor(cc[1], cc[2], cc[3])
		btn.Cooldown:Clear()
		if c.showRefillSwipe ~= false then
			btn.ChargeCooldown:SetCooldown(GetTime() - 180, 600)
		else
			btn.ChargeCooldown:Clear()
		end
		return
	end
	local id = btn.spellID
	if not id then return end

	local charges = C_Spell and C_Spell.GetSpellCharges and C_Spell.GetSpellCharges(id)
	local cdInfo = C_Spell and C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(id)
	local chargeDur = C_Spell and C_Spell.GetSpellChargeDuration and C_Spell.GetSpellChargeDuration(id)
	local cdDur = C_Spell and C_Spell.GetSpellCooldownDuration and C_Spell.GetSpellCooldownDuration(id, true)

	if charges then
		local cur, mx = charges.currentCharges, charges.maxCharges
		if not issecret(cur) and not issecret(mx) then
			btn.Count:SetText(tostring(cur))
			if cur == 0 then
				btn.Count:SetTextColor(1, 0.25, 0.25)
				btn.Icon:SetDesaturated(true)
				btn.ChargeCooldown:Clear()
				ApplyCooldownDuration(btn.Cooldown, chargeDur or cdDur, charges.cooldownStartTime, charges.cooldownDuration)
			else
				btn.Count:SetTextColor(cc[1], cc[2], cc[3])
				btn.Icon:SetDesaturated(false)
				btn.Cooldown:Clear()
				if cur < mx and c.showRefillSwipe ~= false then
					ApplyCooldownDuration(btn.ChargeCooldown, chargeDur, charges.cooldownStartTime, charges.cooldownDuration)
				else
					btn.ChargeCooldown:Clear()
				end
			end
		else
			-- Secret charge values in Midnight combat: hand values straight to Blizzard widgets.
			btn.Count:SetText(cur)
			btn.Count:SetTextColor(cc[1], cc[2], cc[3])
			btn.Icon:SetDesaturated(false)
			if c.showRefillSwipe ~= false then
				ApplyCooldownDuration(btn.ChargeCooldown, chargeDur)
			else
				btn.ChargeCooldown:Clear()
			end
			ApplyCooldownDuration(btn.Cooldown, cdDur)
		end
	else
		btn.Count:SetText("")
		btn.ChargeCooldown:Clear()
		if cdInfo and not issecret(cdInfo.isActive) and not issecret(cdInfo.isOnGCD) then
			local onCD = cdInfo.isActive and not cdInfo.isOnGCD
			btn.Icon:SetDesaturated(onCD and true or false)
			if onCD then
				ApplyCooldownDuration(btn.Cooldown, cdDur, cdInfo.startTime, cdInfo.duration)
			else
				btn.Cooldown:Clear()
			end
		else
			btn.Icon:SetDesaturated(false)
			ApplyCooldownDuration(btn.Cooldown, cdDur, cdInfo and cdInfo.startTime, cdInfo and cdInfo.duration)
		end
	end
end

function BR.Refresh()
	local btn = BR.btn
	if not btn then return end
	local c = brcfg()
	local preview = BR.testMode or (ns.unlocked and c.enabled)
	local spellID = BR.FindSpell()
	local eligible = (c.enabled and spellID ~= nil and BR.InWhere(c.where or "pve")) and true or false
	local show = (preview or eligible) and true or false
	btn.SUIActive = (c.enabled or BR.testMode) and true or false

	local displayID = spellID or (preview and BRES_PREVIEW_SPELL) or nil
	btn.spellID = displayID
	if displayID then
		local tex = (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(displayID)) or BRES_FALLBACK_ICON
		btn.Icon:SetTexture(tex)
	end

	local size = math.max(16, tonumber(c.size) or 44)
	local tsize = (tonumber(c.timerSize) or 0) > 0 and tonumber(c.timerSize) or math.max(10, math.floor(size * 0.40))
	ns.ApplyText(btn.Count, c.countStyle)
	btn.Cooldown:SetCountdownFont(ns.GetCountdownFont(tsize))
	ns.ZoomIcon(btn.Icon)

	-- Event registration is never combat-protected: keep cooldown/dead-member events active even if
	-- BR.Refresh() runs during combat (e.g. reload mid-pull or ENCOUNTER_START in combat).
	if BR.SyncActiveEvents then BR.SyncActiveEvents(eligible and not preview, eligible and not preview and c.onlyWhenDead) end

	if show and btn:IsShown() then
		BR.UpdateVisibility()
		BR.UpdateCooldown()
	end

	ns:RunOOC("battleResRefresh", function()
		btn:SetScale(ns.db.scale)
		btn:SetSize(size, size)
		ns:ApplyPoint(btn, c.point)
		ns.UpdateBackdrop(btn)
		if c.clickable ~= false and spellID and not preview then
			btn:SetAttribute("type", "spell")
			btn:SetAttribute("spell", spellID)
			btn:EnableMouse(true)
		else
			btn:SetAttribute("type", nil)
			btn:SetAttribute("spell", nil)
			btn:EnableMouse(c.showTooltip and true or false)
		end
		if UnregisterStateDriver then UnregisterStateDriver(btn, "visibility") end
		if preview then
			btn:Show()
		elseif not eligible then
			btn:Hide()
		elseif c.onlyInCombat then
			btn:SetShown(UnitAffectingCombat("player") and true or false)
			if RegisterStateDriver then RegisterStateDriver(btn, "visibility", "[combat] show; hide") end
		else
			btn:Show()
		end
		BR.UpdateVisibility()
		if show then BR.UpdateCooldown() end
	end)
end

function BR.SetTestMode(on)
	if InCombatLockdown() then
		ns:Print("Can't toggle Battle Res test mode in combat.")
		return
	end
	BR.testMode = on and true or nil
	BR.Refresh()
end

local function InitBattleRes()
	BuildBattleResButton()
	local activeEv = CreateFrame("Frame")
	BR.activeEv = activeEv
	local deadEv = CreateFrame("Frame")
	BR.deadEv = deadEv
	function BR.SyncActiveEvents(on, watchDead)
		if on and not activeEv.listening then
			activeEv.listening = true
			activeEv:RegisterEvent("SPELL_UPDATE_COOLDOWN")
			activeEv:RegisterEvent("SPELL_UPDATE_CHARGES")
			activeEv:RegisterEvent("SPELL_UPDATE_USABLE")
			activeEv:RegisterEvent("PLAYER_REGEN_DISABLED")
			activeEv:RegisterEvent("PLAYER_REGEN_ENABLED")
		elseif not on and activeEv.listening then
			activeEv.listening = nil
			activeEv:UnregisterAllEvents()
		end
		if watchDead and not deadEv.listening then
			deadEv.listening = true
			deadEv:RegisterEvent("UNIT_HEALTH")
			deadEv:RegisterEvent("UNIT_FLAGS")
			deadEv:RegisterEvent("GROUP_ROSTER_UPDATE")
		elseif not watchDead and deadEv.listening then
			deadEv.listening = nil
			deadEv:UnregisterAllEvents()
		end
	end
	activeEv:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
			BR.UpdateVisibility()
		else
			BR.UpdateCooldown()
		end
	end)
	local BR_GROUP_UNITS = {}
	for i = 1, 4 do BR_GROUP_UNITS["party" .. i] = true end
	for i = 1, 40 do BR_GROUP_UNITS["raid" .. i] = true end
	deadEv:SetScript("OnEvent", function(_, event, unit)
		if event == "UNIT_HEALTH" or event == "UNIT_FLAGS" then
			if issecret(unit) or not BR_GROUP_UNITS[unit] then
				return
			end
			-- Fast O(1) short-circuit during heavy raid AoE: skip full roster scans unless a
			-- member's alive/dead state can actually change button visibility.
			local btn = BR.btn
			if btn and not BR.testMode then
				local shownNow = (btn:GetAlpha() or 0) > 0
				if not shownNow then
					local dead = UnitIsDeadOrGhost(unit)
					if not issecret(dead) and not dead then return end
				elseif BR.deadUnit and unit ~= BR.deadUnit then
					local du = BR.deadUnit
					local isMe = UnitIsUnit(du, "player")
					if UnitExists(du) and (issecret(isMe) or not isMe) then
						local d = UnitIsDeadOrGhost(du)
						local f = UnitIsFeignDeath and UnitIsFeignDeath(du)
						if not issecret(d) and d and (issecret(f) or not f) then return end
					end
				end
			end
		end
		BR.UpdateVisibility()
	end)

	for _, ev in ipairs({
		"PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
		"SPELLS_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
		"CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED", "CHALLENGE_MODE_RESET",
		"ENCOUNTER_START", "ENCOUNTER_END",
	}) do
		ns:On(ev, function(event, unit)
			if event == "PLAYER_SPECIALIZATION_CHANGED" and unit ~= nil and not issecret(unit) and unit ~= "player" then return end
			BR.Refresh()
		end)
	end
	table.insert(ns.lockCallbacks, function() BR.Refresh() end)
	BR.Refresh()
end

---------------------------------------------------------------------------
-- Flat Mythic+ Timer & Enemy Forces HUD (off until enabled)
---------------------------------------------------------------------------
local MT = {}
ns.MPlusTimer = MT
local function mtcfg() return ns.db.misc.mplusTimer end

function MT.FormatClock(sec)
	sec = math.max(0, math.floor((sec or 0) + 0.5))
	local m = math.floor(sec / 60)
	local s = sec % 60
	return string.format("%d:%02d", m, s)
end

local function ReadElapsedMPlusTime()
	if not (GetWorldElapsedTimers and GetWorldElapsedTime) then return 0 end
	local timers = { GetWorldElapsedTimers() }
	for i = 1, #timers do
		local ok, _, elapsed, timerType = pcall(GetWorldElapsedTime, timers[i])
		if ok and not issecret(elapsed) and type(elapsed) == "number" then
			-- timerType == 2 is LE_WORLD_ELAPSED_TIMER_TYPE_CHALLENGE_MODE
			if issecret(timerType) or timerType == 2 or #timers == 1 then return elapsed end
		end
	end
	return 0
end

function MT.ReadState()
	local active = C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive and C_ChallengeMode.IsChallengeModeActive()
	if issecret(active) or not active then return nil end
	local mapID = C_ChallengeMode.GetActiveChallengeMapID and C_ChallengeMode.GetActiveChallengeMapID()
	if issecret(mapID) then mapID = nil end
	local level = 0
	if C_ChallengeMode.GetActiveKeystoneInfo then
		local ok, lvl = pcall(C_ChallengeMode.GetActiveKeystoneInfo)
		if ok and not issecret(lvl) and type(lvl) == "number" then level = lvl end
	end
	local name, par = "Mythic+", 1800
	if mapID and C_ChallengeMode.GetMapUIInfo then
		local ok, n, _, tl = pcall(C_ChallengeMode.GetMapUIInfo, mapID)
		if ok then
			if type(n) == "string" and not issecret(n) and n ~= "" then name = n end
			if type(tl) == "number" and not issecret(tl) and tl > 0 then par = tl end
		end
	end
	local deaths, timeLost = 0, 0
	if C_ChallengeMode.GetDeathCount then
		local ok, d, lost = pcall(C_ChallengeMode.GetDeathCount)
		if ok then
			if type(d) == "number" and not issecret(d) then deaths = d end
			if type(lost) == "number" and not issecret(lost) then timeLost = lost end
		end
	end
	local elapsed = ReadElapsedMPlusTime()
	local bosses, forcesCur, forcesMax, forcesPct = {}, 0, 100, 0
	if C_ScenarioInfo and C_ScenarioInfo.GetScenarioStepInfo and C_ScenarioInfo.GetCriteriaInfo then
		local okS, step = pcall(C_ScenarioInfo.GetScenarioStepInfo)
		local num = okS and ns.istable(step) and not issecret(step.numCriteria) and tonumber(step.numCriteria) or 0
		for i = 1, num do
			local okC, ci = pcall(C_ScenarioInfo.GetCriteriaInfo, i)
			if okC and ns.istable(ci) then
				local isWeighted = not issecret(ci.isWeightedProgress) and ci.isWeightedProgress
				if isWeighted then
					local q = not issecret(ci.quantityString) and tonumber((tostring(ci.quantityString):gsub("%%", ""))) or nil
					local total = not issecret(ci.totalQuantity) and tonumber(ci.totalQuantity) or 100
					if total <= 0 then total = 100 end
					if q then
						forcesCur = q
						forcesMax = total
						forcesPct = math.min(100, (q / total) * 100)
					elseif not issecret(ci.quantity) and type(ci.quantity) == "number" then
						-- For weighted M+ progress, ci.quantity is already 0..100 percentage.
						forcesCur = ci.quantity
						forcesMax = 100
						forcesPct = math.min(100, ci.quantity)
					end
				else
					local desc = not issecret(ci.description) and type(ci.description) == "string" and ci.description or nil
					local done = not issecret(ci.completed) and ci.completed and true or false
					if desc and desc ~= "" then
						bosses[#bosses + 1] = { name = desc, done = done }
					end
				end
			end
		end
	end
	return {
		level = level, name = name, par = par, elapsed = elapsed,
		deaths = deaths, timeLost = timeLost,
		forcesCur = forcesCur, forcesMax = forcesMax, forcesPct = forcesPct,
		bosses = bosses,
	}
end

local MT_SAMPLE = {
	level = 18, name = "Den of Nalorakk", par = 1920, elapsed = 1122,
	deaths = 3, timeLost = 15,
	forcesCur = 284, forcesMax = 415, forcesPct = 68.4,
	bosses = {
		{ name = "Hoarder's Guard", done = true },
		{ name = "Sentinel of the Grove", done = true },
		{ name = "Nalorakk's Champion", done = false },
		{ name = "Spirit of Nalorakk", done = false },
	},
}

local BOSS_DONE_ICON = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0:0|t"

local function BuildMPlusTimer()
	if MT.frame then return MT.frame end
	local B = ns.BRAND
	local f = CreateFrame("Frame", "StinkieUI_MPlusTimer", UIParent)
	f:SetFrameStrata("MEDIUM")
	f:SetSize(236, 120)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(B.bg[1], B.bg[2], B.bg[3], 0.92)
	ns.CreateBackdrop(f, 0)
	local bar = f:CreateTexture(nil, "ARTWORK")
	bar:SetPoint("TOPLEFT"); bar:SetPoint("TOPRIGHT"); bar:SetHeight(2)
	bar:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 1)

	f.keyText = ns.CreateText(f, 13, "LEFT")
	f.keyText:SetPoint("TOPLEFT", 8, -7)
	f.keyText:SetTextColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])

	f.deathText = ns.CreateText(f, 11, "RIGHT")
	f.deathText:SetPoint("TOPRIGHT", -8, -8)

	f.clockText = ns.CreateText(f, 16, "LEFT")
	f.clockText:SetPoint("TOPLEFT", 8, -25)

	f.deltaText = ns.CreateText(f, 12, "RIGHT")
	f.deltaText:SetPoint("TOPRIGHT", -8, -28)

	local tbar = ns.CreateBar(f)
	tbar:SetPoint("TOPLEFT", 8, -46)
	tbar:SetPoint("TOPRIGHT", -8, -46)
	tbar:SetHeight(12)
	ns.CreateBackdrop(tbar, 0, true)
	-- Raised overlay frame so +3 (60%) and +2 (80%) split lines render crisply ABOVE the filled StatusBar.
	local tickLayer = CreateFrame("Frame", nil, tbar)
	tickLayer:SetAllPoints()
	tickLayer:SetFrameLevel((tbar:GetFrameLevel() or 1) + 3)
	local function MakeSplitTick()
		local sh = tickLayer:CreateTexture(nil, "BORDER")
		sh:SetColorTexture(0, 0, 0, 0.95)
		sh:SetWidth(4)
		local ln = tickLayer:CreateTexture(nil, "OVERLAY")
		ln:SetColorTexture(1.00, 0.96, 0.72, 0.98)
		ln:SetWidth(2)
		if ln.SetSnapToPixelGrid then ln:SetSnapToPixelGrid(false) end
		if ln.SetTexelSnappingBias then ln:SetTexelSnappingBias(0) end
		return ln, sh
	end
	tbar.tick3, tbar.tick3Shadow = MakeSplitTick()
	tbar.tick2, tbar.tick2Shadow = MakeSplitTick()
	tbar.tick1, tbar.tick1Shadow = MakeSplitTick()
	tbar.tag3 = ns.CreateText(tickLayer, 9, "CENTER")
	tbar.tag3:SetText("+3")
	tbar.tag2 = ns.CreateText(tickLayer, 9, "CENTER")
	tbar.tag2:SetText("+2")
	tbar.tag1 = ns.CreateText(tickLayer, 9, "CENTER")
	tbar.tag1:SetText("+1")
	f.timerBar = tbar

	f.splitsText = ns.CreateText(f, 10, "CENTER")
	f.splitsText:SetPoint("TOPLEFT", 8, -59)
	f.splitsText:SetPoint("TOPRIGHT", -8, -59)

	local fbar = ns.CreateBar(f)
	fbar:SetHeight(14)
	ns.CreateBackdrop(fbar, 0, true)
	local fbarTextLayer = CreateFrame("Frame", nil, fbar)
	fbarTextLayer:SetAllPoints()
	fbarTextLayer:SetFrameLevel((fbar:GetFrameLevel() or 1) + 2)
	fbar.text = ns.CreateText(fbarTextLayer, 10, "CENTER")
	fbar.text:SetPoint("CENTER")
	f.forcesBar = fbar

	f.bossLines = {}
	local acc = 0
	f:SetScript("OnUpdate", ns.Timed("M+ timer HUD", function(_, dt)
		if MT.testMode then return end
		acc = acc + dt
		if acc < 0.25 then return end
		acc = 0
		MT.Render()
	end))
	ns:RegisterMover("mplusTimer", f, "M+ Timer",
		function() return mtcfg().point end,
		function(p) mtcfg().point = p end)
	f:Hide()
	MT.frame = f
	return f
end

function MT.Render()
	local c = mtcfg()
	if ns.IS_FOREVER or not c.enabled then
		if MT.frame then MT.frame.SUIActive = false; MT.frame:Hide() end
		return
	end
	local f = BuildMPlusTimer()
	f.SUIActive = true
	f:SetScale(c.scale or 1.0)
	ns:ApplyPoint(f, c.point)
	local st = MT.testMode and MT_SAMPLE or MT.ReadState()
	if not st then
		f:Hide()
		return
	end
	local w = c.width or 236
	local barH = c.barHeight or 12
	local hdrSz = c.headerSize or 13
	local tmrSz = c.timerSize or 16
	local txtSz = c.textSize or 11
	local flags = ns.OutlineFlags(c.outline or "OUTLINE")
	f:SetWidth(w)

	ns.SetFont(f.keyText, hdrSz, flags)
	ns.SetFont(f.deathText, math.max(8, hdrSz - 2), flags)
	ns.SetFont(f.clockText, tmrSz, flags)
	ns.SetFont(f.deltaText, math.max(9, tmrSz - 3), flags)
	ns.SetFont(f.splitsText, math.max(8, txtSz - 1), flags)
	ns.SetFont(f.forcesBar.text, math.max(8, txtSz - 1), flags)
	if f.timerBar.tag3 then ns.SetFont(f.timerBar.tag3, math.max(8, math.min(11, barH - 2)), "OUTLINE") end
	if f.timerBar.tag2 then ns.SetFont(f.timerBar.tag2, math.max(8, math.min(11, barH - 2)), "OUTLINE") end
	if f.timerBar.tag1 then ns.SetFont(f.timerBar.tag1, math.max(8, math.min(11, barH - 2)), "OUTLINE") end

	local y = 7
	f.keyText:ClearAllPoints(); f.keyText:SetPoint("TOPLEFT", 8, -y)
	f.deathText:ClearAllPoints(); f.deathText:SetPoint("TOPRIGHT", -8, -(y + 1))

	local lvlStr = st.level and st.level > 0 and ("+" .. st.level .. " ") or ""
	f.keyText:SetText(lvlStr .. (st.name or "Mythic+"))
	if c.showDeaths then
		if (st.deaths or 0) > 0 then
			f.deathText:SetText(string.format("%d %s (-%ds)", st.deaths, st.deaths == 1 and "death" or "deaths", st.timeLost or (st.deaths * 5)))
			f.deathText:SetTextColor(1.00, 0.42, 0.35)
		else
			f.deathText:SetText("0 deaths")
			f.deathText:SetTextColor(0.55, 0.55, 0.55)
		end
		f.deathText:Show()
	else
		f.deathText:Hide()
	end

	y = y + hdrSz + 5
	f.clockText:ClearAllPoints(); f.clockText:SetPoint("TOPLEFT", 8, -y)
	f.deltaText:ClearAllPoints(); f.deltaText:SetPoint("TOPRIGHT", -8, -(y + math.max(0, math.floor((tmrSz - math.max(9, tmrSz - 3)) * 0.5))))

	local par = math.max(1, st.par or 1800)
	local el = math.max(0, st.elapsed or 0)
	local t3, t2 = par * 0.60, par * 0.80
	local rem = par - el
	f.clockText:SetText(MT.FormatClock(el) .. " |cff888888/ " .. MT.FormatClock(par) .. "|r")
	if rem >= 0 then
		f.deltaText:SetText("-" .. MT.FormatClock(rem))
		if el <= t3 then
			f.clockText:SetTextColor(0.35, 0.95, 0.45)
			f.deltaText:SetTextColor(0.35, 0.95, 0.45)
			f.timerBar:SetStatusBarColor(0.25, 0.78, 0.35)
		elseif el <= t2 then
			f.clockText:SetTextColor(0.75, 0.90, 0.25)
			f.deltaText:SetTextColor(0.75, 0.90, 0.25)
			f.timerBar:SetStatusBarColor(0.68, 0.82, 0.20)
		else
			f.clockText:SetTextColor(1.00, 0.82, 0.25)
			f.deltaText:SetTextColor(1.00, 0.82, 0.25)
			f.timerBar:SetStatusBarColor(0.92, 0.72, 0.20)
		end
	else
		f.deltaText:SetText("+" .. MT.FormatClock(-rem))
		f.clockText:SetTextColor(1.00, 0.32, 0.32)
		f.deltaText:SetTextColor(1.00, 0.32, 0.32)
		f.timerBar:SetStatusBarColor(0.85, 0.22, 0.22)
	end

	y = y + tmrSz + 5
	f.timerBar:ClearAllPoints()
	f.timerBar:SetPoint("TOPLEFT", 8, -y)
	f.timerBar:SetPoint("TOPRIGHT", -8, -y)
	f.timerBar:SetHeight(barH)
	f.timerBar:SetMinMaxValues(0, par)
	f.timerBar:SetValue(math.min(par, el))
	local bw = w - 16
	local function PlaceSplitTick(ln, sh, tag, frac, active)
		local x = math.floor(bw * frac + 0.5)
		sh:ClearAllPoints()
		sh:SetPoint("TOP", f.timerBar, "TOPLEFT", x, 2)
		sh:SetPoint("BOTTOM", f.timerBar, "BOTTOMLEFT", x, -2)
		ln:ClearAllPoints()
		ln:SetPoint("TOP", f.timerBar, "TOPLEFT", x, 2)
		ln:SetPoint("BOTTOM", f.timerBar, "BOTTOMLEFT", x, -2)
		if active then
			ln:SetColorTexture(1.00, 0.96, 0.65, 1)
		else
			ln:SetColorTexture(0.65, 0.65, 0.65, 0.80)
		end
		if tag then
			tag:ClearAllPoints()
			tag:SetPoint("RIGHT", ln, "LEFT", -2, 0)
			if active then tag:SetTextColor(1.00, 0.96, 0.72) else tag:SetTextColor(0.65, 0.65, 0.65) end
			tag:SetShown(c.showSplits and barH >= 10)
		end
		ln:SetShown(c.showSplits and true or false)
		sh:SetShown(c.showSplits and true or false)
	end
	PlaceSplitTick(f.timerBar.tick3, f.timerBar.tick3Shadow, f.timerBar.tag3, 0.60, el <= t3)
	PlaceSplitTick(f.timerBar.tick2, f.timerBar.tick2Shadow, f.timerBar.tag2, 0.80, el <= t2)
	PlaceSplitTick(f.timerBar.tick1, f.timerBar.tick1Shadow, f.timerBar.tag1, 1.00, el <= par)

	y = y + barH + 5
	if c.showSplits then
		f.splitsText:ClearAllPoints()
		f.splitsText:SetPoint("TOPLEFT", 8, -y)
		f.splitsText:SetPoint("TOPRIGHT", -8, -y)
		local function splitFmt(tag, target)
			local hit = el <= target
			local col = hit and ns.ACCENT_HEX or "666666"
			return string.format("|cff%s%s %s|r", col, tag, MT.FormatClock(target))
		end
		f.splitsText:SetText(splitFmt("+3", t3) .. "   " .. splitFmt("+2", t2) .. "   " .. splitFmt("+1", par))
		f.splitsText:Show()
		y = y + math.max(12, txtSz + 3)
	else
		f.splitsText:Hide()
	end

	local forcesH = math.max(14, txtSz + 4)
	f.forcesBar:ClearAllPoints()
	f.forcesBar:SetPoint("TOPLEFT", 8, -y)
	f.forcesBar:SetPoint("TOPRIGHT", -8, -y)
	f.forcesBar:SetHeight(forcesH)
	local pct = math.max(0, math.min(100, st.forcesPct or 0))
	f.forcesBar:SetMinMaxValues(0, 100)
	f.forcesBar:SetValue(pct)
	if pct >= 100 then
		f.forcesBar:SetStatusBarColor(0.22, 0.72, 0.32)
	else
		f.forcesBar:SetStatusBarColor(0.24, 0.56, 0.88)
	end
	if st.forcesMax and st.forcesMax > 0 and st.forcesMax ~= 100 then
		f.forcesBar.text:SetText(string.format("Forces: %.1f%%  (%d / %d)", pct, st.forcesCur or 0, st.forcesMax))
	else
		f.forcesBar.text:SetText(string.format("Forces: %.1f%%", pct))
	end
	y = y + forcesH + 6

	local bosses = (c.showBosses and st.bosses) or {}
	local lineStep = math.max(14, txtSz + 4)
	for i, b in ipairs(bosses) do
		local line = f.bossLines[i]
		if not line then
			line = ns.CreateText(f, txtSz, "LEFT")
			f.bossLines[i] = line
		end
		ns.SetFont(line, txtSz, flags)
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", 10, -y)
		line:SetPoint("TOPRIGHT", -8, -y)
		if b.done then
			line:SetText(BOSS_DONE_ICON .. " |cff888888" .. b.name .. "|r")
		else
			line:SetText("|cff" .. ns.ACCENT_HEX .. "-|r " .. b.name)
		end
		line:Show()
		y = y + lineStep
	end
	for i = #bosses + 1, #f.bossLines do f.bossLines[i]:Hide() end
	f:SetHeight(y + 6)
	f:Show()
end

function MT.SetTestMode(on)
	if not (ns.Modules and ns.Modules.Loaded("misc")) then return end
	MT.testMode = on and true or nil
	MT.Render()
end

function MT.Refresh()
	MT.Render()
end

local function InitMPlusTimer()
	if ns.IS_FOREVER then return end
	for _, ev in ipairs({
		"PLAYER_ENTERING_WORLD", "CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED",
		"CHALLENGE_MODE_RESET", "CHALLENGE_MODE_DEATH_COUNT_UPDATED",
		"SCENARIO_UPDATE", "SCENARIO_CRITERIA_UPDATE", "WORLD_STATE_TIMER_START", "WORLD_STATE_TIMER_STOP",
	}) do
		ns:On(ev, function() pcall(MT.Render) end)
	end
	table.insert(ns.lockCallbacks, function(unlocked)
		if unlocked and mtcfg().enabled then
			MT.testFromUnlock = not MT.testMode
			MT.SetTestMode(true)
		elseif MT.testFromUnlock then
			MT.testFromUnlock = nil
			MT.SetTestMode(false)
		end
	end)
	MT.Render()
end

---------------------------------------------------------------------------
-- Pull Timer & Raid / M+ Utility Bar (Ready Check, Pull, Target & World Markers)
-- Off until enabled (preset rule). World markers use SecureActionButtonTemplate
-- (/wm 1..8 and /cwm 0) configured out of combat (zero taint).
---------------------------------------------------------------------------
local UB = {}
ns.UtilityBar = UB
local function ubcfg() return ns.db.misc.utilityBar end

local WORLD_MARKERS = {
	{ 1, "Blue (Square)",     { 0.20, 0.65, 1.00 }, 6 },
	{ 2, "Green (Triangle)",  { 0.22, 0.85, 0.30 }, 4 },
	{ 3, "Purple (Diamond)",  { 0.78, 0.35, 1.00 }, 3 },
	{ 4, "Red (Cross)",       { 0.95, 0.25, 0.25 }, 7 },
	{ 5, "Yellow (Star)",     { 1.00, 0.88, 0.20 }, 1 },
	{ 6, "Orange (Circle)",   { 1.00, 0.55, 0.15 }, 2 },
	{ 7, "Silver (Moon)",     { 0.78, 0.84, 0.92 }, 5 },
	{ 8, "White (Skull)",     { 0.96, 0.96, 0.96 }, 8 },
}

function UB.InWhere(where)
	if where == "never" then return false end
	if where == "always" then return true end
	if where == "group" then return (IsInGroup and IsInGroup()) and true or false end
	local _, inst = IsInInstance()
	if where == "mplusRaid" then
		if inst == "raid" then return true end
		if inst == "party" then
			if C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive and C_ChallengeMode.IsChallengeModeActive() then return true end
			local diff = GetInstanceInfo and select(3, GetInstanceInfo())
			return diff == 8 or diff == 23
		end
		return false
	end
	return inst == "party" or inst == "raid"
end

local function ApplyBarAlpha()
	local f = UB.frame
	if not f then return end
	local c = ubcfg()
	if not c.mouseover or UB.testMode or ns.unlocked or UB.hovered then
		f:SetAlpha(1)
	else
		f:SetAlpha(c.fadeAlpha or 0.2)
	end
end

local function HookHover(widget)
	widget:HookScript("OnEnter", function() UB.hovered = true; ApplyBarAlpha() end)
	widget:HookScript("OnLeave", function()
		C_Timer.After(0.05, function()
			if UB.frame and not UB.frame:IsMouseOver() then
				UB.hovered = false
				ApplyBarAlpha()
			end
		end)
	end)
end

local function StyleBarBtn(btn)
	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.14, 0.12, 0.10, 0.92)
	btn.bg = bg
	ns.CreateBackdrop(btn, 0, true)
	btn:HookScript("OnEnter", function(self)
		self.bg:SetColorTexture(ns.BRAND.plum[1] * 0.8, ns.BRAND.plum[2] * 0.8, ns.BRAND.plum[3] * 0.8, 0.95)
	end)
	btn:HookScript("OnLeave", function(self)
		self.bg:SetColorTexture(0.14, 0.12, 0.10, 0.92)
	end)
	HookHover(btn)
end

local function BuildUtilityBar()
	if UB.frame then return UB.frame end
	local B = ns.BRAND
	local f = CreateFrame("Frame", "StinkieUI_UtilityBar", UIParent)
	f:SetFrameStrata("MEDIUM")
	f:EnableMouse(true)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(B.bg[1], B.bg[2], B.bg[3], 0.92)
	ns.CreateBackdrop(f, 0)
	HookHover(f)

	local ready = CreateFrame("Button", nil, f)
	StyleBarBtn(ready)
	ready.text = ns.CreateText(ready, 11, "CENTER")
	ready.text:SetPoint("CENTER")
	ready.text:SetText("Ready")
	ready.text:SetTextColor(0.35, 0.95, 0.45)
	ready:SetScript("OnClick", function()
		if C_PartyInfo and C_PartyInfo.DoReadyCheck then pcall(C_PartyInfo.DoReadyCheck) end
	end)
	ready:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Ready Check", 1, 1, 1)
		GameTooltip:Show()
	end)
	ready:HookScript("OnLeave", function() GameTooltip:Hide() end)
	f.readyBtn = ready

	local pull = CreateFrame("Button", nil, f)
	StyleBarBtn(pull)
	pull:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	pull.text = ns.CreateText(pull, 11, "CENTER")
	pull.text:SetPoint("CENTER")
	pull.text:SetTextColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])
	pull:SetScript("OnClick", function(_, mouse)
		if not (C_PartyInfo and C_PartyInfo.DoCountdown) then return end
		local secs = mouse == "RightButton" and 0 or (ubcfg().pullSeconds or 10)
		pcall(C_PartyInfo.DoCountdown, secs)
	end)
	pull:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Pull Timer", 1, 1, 1)
		GameTooltip:AddLine("Left-click: start " .. (ubcfg().pullSeconds or 10) .. "s pull countdown", 0.85, 0.85, 0.85)
		GameTooltip:AddLine("Right-click: cancel countdown", 0.85, 0.85, 0.85)
		GameTooltip:Show()
	end)
	pull:HookScript("OnLeave", function() GameTooltip:Hide() end)
	f.pullBtn = pull

	f.targetBtns = {}
	for i = 1, 8 do
		local b = CreateFrame("Button", nil, f)
		StyleBarBtn(b)
		local tex = b:CreateTexture(nil, "ARTWORK")
		tex:SetPoint("TOPLEFT", 2, -2)
		tex:SetPoint("BOTTOMRIGHT", -2, 2)
		tex:SetTexture([[Interface\TargetingFrame\UI-RaidTargetingIcons]])
		if SetRaidTargetIconTexture then SetRaidTargetIconTexture(tex, i) end
		b:SetScript("OnClick", function()
			if SetRaidTarget and UnitExists("target") then
				local cur = GetRaidTargetIndex and GetRaidTargetIndex("target")
				local nextIdx = (not issecret(cur) and cur == i) and 0 or i
				pcall(SetRaidTarget, "target", nextIdx)
			end
		end)
		b:HookScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:SetText("Mark target", 1, 1, 1)
			GameTooltip:Show()
		end)
		b:HookScript("OnLeave", function() GameTooltip:Hide() end)
		f.targetBtns[i] = b
	end
	local clearT = CreateFrame("Button", nil, f)
	StyleBarBtn(clearT)
	clearT.text = ns.CreateText(clearT, 11, "CENTER")
	clearT.text:SetPoint("CENTER")
	clearT.text:SetText("x")
	clearT.text:SetTextColor(0.85, 0.40, 0.35)
	clearT:SetScript("OnClick", function()
		if SetRaidTarget and UnitExists("target") then pcall(SetRaidTarget, "target", 0) end
	end)
	clearT:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Clear target marker", 1, 1, 1)
		GameTooltip:Show()
	end)
	clearT:HookScript("OnLeave", function() GameTooltip:Hide() end)
	f.clearTargetBtn = clearT

	f.worldBtns = {}
	for i, wm in ipairs(WORLD_MARKERS) do
		local b = CreateFrame("Button", "StinkieUI_WM" .. i, f, "SecureActionButtonTemplate")
		StyleBarBtn(b)
		b:RegisterForClicks("AnyUp", "AnyDown")
		b:SetAttribute("type", "macro")
		b:SetAttribute("macrotext", "/wm " .. wm[1])
		local barCol = b:CreateTexture(nil, "ARTWORK")
		barCol:SetPoint("BOTTOMLEFT", 2, 2)
		barCol:SetPoint("BOTTOMRIGHT", -2, 2)
		barCol:SetHeight(3)
		barCol:SetColorTexture(wm[3][1], wm[3][2], wm[3][3], 1)
		local tex = b:CreateTexture(nil, "OVERLAY")
		tex:SetPoint("TOPLEFT", 3, -2)
		tex:SetPoint("BOTTOMRIGHT", -3, 5)
		tex:SetTexture([[Interface\TargetingFrame\UI-RaidTargetingIcons]])
		if SetRaidTargetIconTexture then SetRaidTargetIconTexture(tex, wm[4]) end
		b:HookScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:SetText("World Marker: " .. wm[2], wm[3][1], wm[3][2], wm[3][3])
			GameTooltip:Show()
		end)
		b:HookScript("OnLeave", function() GameTooltip:Hide() end)
		f.worldBtns[i] = b
	end
	local clearW = CreateFrame("Button", "StinkieUI_WMClear", f, "SecureActionButtonTemplate")
	StyleBarBtn(clearW)
	clearW:RegisterForClicks("AnyUp", "AnyDown")
	clearW:SetAttribute("type", "macro")
	clearW:SetAttribute("macrotext", "/cwm 0")
	clearW.text = ns.CreateText(clearW, 11, "CENTER")
	clearW.text:SetPoint("CENTER")
	clearW.text:SetText("x")
	clearW.text:SetTextColor(0.85, 0.40, 0.35)
	clearW:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Clear all world markers", 1, 1, 1)
		GameTooltip:Show()
	end)
	clearW:HookScript("OnLeave", function() GameTooltip:Hide() end)
	f.clearWorldBtn = clearW

	ns:RegisterMover("utilityBar", f, "PvE Utility Bar",
		function() return ubcfg().point end,
		function(p) ubcfg().point = p end)
	f:Hide()
	UB.frame = f
	return f
end

function UB.Refresh()
	if ns.Skins and ns.Skins.ApplyRaidManagerVisibility then
		pcall(ns.Skins.ApplyRaidManagerVisibility)
	end
	if not (ns.Modules and ns.Modules.Loaded("misc")) then return end
	local c0 = ubcfg()
	if not c0.enabled and not UB.testMode and not UB.frame then return end
	ns:RunOOC("utilityBarRefresh", function()
		local c = ubcfg()
		local show = UB.testMode or (c.enabled and c.where ~= "never" and (ns.unlocked or UB.InWhere(c.where)))
		local f = BuildUtilityBar()
		local sz = c.buttonSize or 22
		local gap, pad = 3, 5
		local ctrlW = math.max(46, sz * 2 + 4)
		f.pullBtn.text:SetText("Pull " .. (c.pullSeconds or 10) .. "s")

		local totalW, totalH
		if c.orientation == "VERTICAL" then
			local cols = (c.showTargets and c.showWorldMarkers) and 2 or 1
			local markerW = cols * sz + (cols - 1) * gap
			local barInnerW = math.max(ctrlW + 6, markerW)
			local y = -pad
			f.readyBtn:SetSize(barInnerW, sz)
			f.readyBtn:ClearAllPoints()
			f.readyBtn:SetPoint("TOPLEFT", pad, y)
			y = y - (sz + gap)

			f.pullBtn:SetSize(barInnerW, sz)
			f.pullBtn:ClearAllPoints()
			f.pullBtn:SetPoint("TOPLEFT", pad, y)
			y = y - (sz + gap + 2)

			local startY = y
			local colX = pad + math.floor((barInnerW - markerW) / 2)
			local bottomY = startY
			if c.showTargets then
				local ty = startY
				for i = 1, 8 do
					local b = f.targetBtns[i]
					b:SetSize(sz, sz)
					b:ClearAllPoints()
					b:SetPoint("TOPLEFT", colX, ty)
					b:Show()
					ty = ty - (sz + gap)
				end
				f.clearTargetBtn:SetSize(sz, sz)
				f.clearTargetBtn:ClearAllPoints()
				f.clearTargetBtn:SetPoint("TOPLEFT", colX, ty)
				f.clearTargetBtn:Show()
				ty = ty - (sz + gap)
				bottomY = math.min(bottomY, ty)
				colX = colX + sz + gap
			else
				for i = 1, 8 do f.targetBtns[i]:Hide() end
				f.clearTargetBtn:Hide()
			end

			if c.showWorldMarkers then
				local wy = startY
				for i = 1, 8 do
					local b = f.worldBtns[i]
					b:SetSize(sz, sz)
					b:ClearAllPoints()
					b:SetPoint("TOPLEFT", colX, wy)
					b:Show()
					wy = wy - (sz + gap)
				end
				f.clearWorldBtn:SetSize(sz, sz)
				f.clearWorldBtn:ClearAllPoints()
				f.clearWorldBtn:SetPoint("TOPLEFT", colX, wy)
				f.clearWorldBtn:Show()
				wy = wy - (sz + gap)
				bottomY = math.min(bottomY, wy)
			else
				for i = 1, 8 do f.worldBtns[i]:Hide() end
				f.clearWorldBtn:Hide()
			end
			totalW = pad + barInnerW + pad
			totalH = math.abs(bottomY) - gap + pad
		else
			local x = pad
			local y = -pad
			f.readyBtn:SetSize(ctrlW, sz)
			f.readyBtn:ClearAllPoints()
			f.readyBtn:SetPoint("TOPLEFT", x, y)
			x = x + ctrlW + gap

			f.pullBtn:SetSize(ctrlW + 6, sz)
			f.pullBtn:ClearAllPoints()
			f.pullBtn:SetPoint("TOPLEFT", x, y)
			x = x + ctrlW + 6 + gap

			local row1W = x - gap + pad
			if c.showTargets then
				x = x + 3
				for i = 1, 8 do
					local b = f.targetBtns[i]
					b:SetSize(sz, sz)
					b:ClearAllPoints()
					b:SetPoint("TOPLEFT", x, y)
					b:Show()
					x = x + sz + gap
				end
				f.clearTargetBtn:SetSize(sz, sz)
				f.clearTargetBtn:ClearAllPoints()
				f.clearTargetBtn:SetPoint("TOPLEFT", x, y)
				f.clearTargetBtn:Show()
				x = x + sz + gap
				row1W = x - gap + pad
			else
				for i = 1, 8 do f.targetBtns[i]:Hide() end
				f.clearTargetBtn:Hide()
			end

			totalH = pad + sz + pad
			totalW = row1W
			if c.showWorldMarkers then
				local wx = pad
				local wy = -(pad + sz + gap)
				for i = 1, 8 do
					local b = f.worldBtns[i]
					b:SetSize(sz, sz)
					b:ClearAllPoints()
					b:SetPoint("TOPLEFT", wx, wy)
					b:Show()
					wx = wx + sz + gap
				end
				f.clearWorldBtn:SetSize(sz, sz)
				f.clearWorldBtn:ClearAllPoints()
				f.clearWorldBtn:SetPoint("TOPLEFT", wx, wy)
				f.clearWorldBtn:Show()
				wx = wx + sz + gap
				totalW = math.max(totalW, wx - gap + pad)
				totalH = pad + sz + gap + sz + pad
			else
				for i = 1, 8 do f.worldBtns[i]:Hide() end
				f.clearWorldBtn:Hide()
			end
		end

		f:SetScale(ns.db.scale or 1)
		f:SetSize(totalW, totalH)
		ns:ApplyPoint(f, c.point)
		f.SUIActive = (c.enabled and c.where ~= "never") and true or false
		f:SetShown(show and true or false)
		ApplyBarAlpha()
	end)
end

function UB.SetTestMode(on)
	UB.testMode = on and true or nil
	UB.Refresh()
end

local function InitUtilityBar()
	for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE",
		"CHALLENGE_MODE_START", "CHALLENGE_MODE_RESET", "CHALLENGE_MODE_COMPLETED", "PLAYER_DIFFICULTY_CHANGED" }) do
		ns:On(ev, function() UB.Refresh() end)
	end
	table.insert(ns.lockCallbacks, function(unlocked)
		if unlocked and ubcfg().enabled and ubcfg().where ~= "never" then
			UB.testFromUnlock = not UB.testMode
			UB.SetTestMode(true)
		elseif UB.testFromUnlock then
			UB.testFromUnlock = nil
			UB.SetTestMode(false)
		else
			UB.Refresh()
		end
	end)
	UB.Refresh()
end

---------------------------------------------------------------------------
function MISC:Init()
	InitGCD()
	InitAPM()
	InitDecor()
	InitQuickBuy()
	InitAuto()
	InitTalents()
	InitMPlusTeleport()
	InitMPlusQoL()
	InitReminders()
	InitBattleRes()
	InitMPlusTimer()
	InitUtilityBar()
end

function MISC:Refresh()
	MISC.ApplyHideErrors()
	MISC.ApplyHideBagSort()
	MISC.ApplyBlitzAssist()
	MISC.ApplyCameraZoom()
	if REM.SyncAuraEvent then REM.SyncAuraEvent(UnitAffectingCombat("player") and true or false) end
	REM.Update()
	BR.Refresh()
	MT.Refresh()
	UB.Refresh()
	if not holder then return end
	LayoutHolder()
	for _, e in ipairs(icons) do
		e.frame:SetSize(gcfg().size, gcfg().size)
		ns.ZoomIcon(e.frame.icon)
		ns.IconBorder(e.frame)
	end
	UpdateShown()
	if APM.frame then
		APM.Layout()
		APM.UpdateShown()
		APM.ApplyKeys()
	end
end

ns:RegisterModule("Misc", MISC)
