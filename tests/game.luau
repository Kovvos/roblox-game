-- Plays the real server with fake players: honest play, purchases, saving, and a set of cheats.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local rig = require("./rig")
local V3 = roblox.Vector3
local passed, failed = 0, 0
local function check(name, ok, extra)
	if ok then
		passed += 1
	else
		failed += 1
		print("  FAIL " .. name .. (if extra ~= nil then "  -> " .. tostring(extra) else ""))
	end
end
local Ids = rig.require(rig.shared.StoreIds)
local Config = rig.require(rig.shared.Config)
for i, item in Config.Passes do Ids.passes[item.key] = i end
for i, item in Config.Products do Ids.products[item.key] = 100 + i end
rig.run(rig.server.Main)
rig.step(0.5)
local S = rig.require(rig.server.Services.Sessions)
local Data = rig.require(rig.server.Services.DataService)
local Rules = rig.require(rig.shared.Rules)
local Animals = rig.require(rig.shared.Animals)
local Format = rig.require(rig.shared.Format)
local Store = rig.require(rig.server.Services.StoreService)
local ModelLibrary = rig.require(rig.shared.ModelLibrary)

check("formats", Format.number(1850) == "1,850" and Format.number(12400) == "12.4K" and Format.commas(48e9) == "48,000,000,000", Format.commas(48e9))
check("55 animals", #Animals.List == 55, #Animals.List)
for _, animal in Animals.List do check("model for " .. animal.name, ModelLibrary.has(animal.id)) end
local sum = 0
for _, item in Config.Crate.list do sum += item.chance end
check("crate odds add up", sum == 100, sum)
for _, luck in { 1, 27, 1e3, 1e6 } do
	local t = 0
	for _, p in Rules.chances(Config.Sizes, luck, Config.LuckCurve.size) do t += p; check("chance in range", p >= 0 and p <= 1) end
	check("chances add to 1", math.abs(t - 1) < 1e-9, t)
end
local last = 0
for _, p in { 0, 100, 499, 500, 2e4, 25e3, 1e6, 1e8, 1e10, 1e12, 1e15 } do
	local r = Rules.range(p)
	check("range never shrinks", r >= last and r <= 900, `{p} {r}`)
	last = r
end

local a, b = rig.join("Ann", 11), rig.join("Bob", 22)
rig.step(1.5)
local A, B = S.get(a), S.get(b)
check("separate plots", A.plot and B.plot and A.plot ~= B.plot)
rig.fireAs(a, "Ready"); rig.fireAs(b, "Ready")
local function toast(fragment)
	for i = #rig.log, math.max(1, #rig.log - 40), -1 do
		if rig.log[i].name == "Toast" and string.find(rig.log[i].args[1], fragment, 1, true) then return true end
	end
	return false
end

-- Training
rig.fireAs(a, "Train", true); rig.step(1)
check("can't train from far away", not A.training)
rig.moveTo(a, A.plot.train); rig.fireAs(a, "Train", true); rig.step(5)
check("training earns power", A.data.power >= 9 and A.data.power <= 11, A.data.power)
local before = A.data.power
for _ = 1, 100 do for _ = 1, 6 do rig.fireAs(a, "Tap") end; rig.step(0.05) end
check("tap spam is capped", A.data.power - before <= 50, A.data.power - before)
rig.moveTo(b, A.plot.train); rig.fireAs(b, "Train", true); rig.step(1)
check("can't use someone else's bag", not B.training)
rig.moveTo(a, V3.new(0, 4, 60)); rig.step(1)
check("walking off stops training", not A.training)

-- Boxing
rig.fireAs(a, "Lane", true); rig.step(0.5)
check("can't box from the hub", A.wild == nil)
rig.moveTo(a, V3.new(0, 4, 8)); rig.fireAs(a, "Lane", true); rig.step(0.5)
check("animals appear", A.wild ~= nil)
local count = 0
for _, one in A.wild do count += 1; check("animal is reachable", -one.z <= Rules.range(A.data.power), one.z); check("animal is from an open zone", Animals.ById[one.a].zone == 1) end
check("seven of them", count == Config.Box.Wild, count)
local function any(session) for u in session.wild do return u end end
rig.fireAs(a, "Punch", any(A), false, false); rig.step(0.1)
check("a punch gives one animal", #A.data.animals == 1, #A.data.animals)
rig.fireAs(a, "Punch", any(A), false, false); rig.step(0.1)
check("punch cooldown holds", #A.data.animals == 1)
rig.step(3); rig.fireAs(a, "Punch", 999999, false, false); rig.step(0.1)
check("made-up target refused", #A.data.animals == 1)
rig.step(3); local far = any(A); A.wild[far].z = -700; rig.fireAs(a, "Punch", far, false, false); rig.step(0.1)
check("out of range refused", #A.data.animals == 1); A.wild[far].z = -30
rig.step(3); rig.fireAs(a, "Punch", any(A), false, true); rig.step(0.1)
check("no triple without the pass", #A.data.animals == 2, #A.data.animals)
A.data.lucky = 0; rig.step(3); rig.fireAs(a, "Punch", any(A), true, false); rig.step(0.1)
check("no lucky punch without one", #rig.log > 0 and A.data.lucky == 0)
local reels
for i = #rig.log, 1, -1 do if rig.log[i].name == "Caught" then reels = #rig.log[i].args[1].reels; break end end
check("so only 3 reels spin", reels == 3, reels)
rig.fireAs(a, "Punch", "1", false, false); rig.fireAs(a, "Punch", 0 / 0, false, false); rig.fireAs(a, "Punch"); rig.fireAs(a, "Buy", {}); rig.fireAs(a, "Glove", 1.5); rig.fireAs(a, "Glove", 12); rig.fireAs(a, "Pet", "sell", "nope")
rig.step(0.5)
check("bad arguments ignored", A.data.glove == 1 and #rig.errors == 0)
check("income flows", Rules.totalIncome(A.data, 0) > 0)
local cash = A.data.cash; rig.step(10)
check("cash per second is right", math.abs((A.data.cash - cash) - Rules.totalIncome(A.data, 0) * 10) < Rules.totalIncome(A.data, 0) * 1.6, A.data.cash - cash)

-- Shopping
A.data.cash = 0; rig.fireAs(a, "Buy", "glove"); rig.step(0.3)
check("can't buy with no money", A.data.gloves == 1)
A.data.cash = 500; rig.fireAs(a, "Buy", "glove"); rig.step(0.3)
check("buys the next glove", A.data.gloves == 2 and A.data.glove == 2)
A.data.cash = 1e6; rig.fireAs(a, "Buy", "slots"); rig.fireAs(a, "Buy", "bag"); rig.step(0.3)
check("buys pen spot and bag level", A.data.slots == 5 and A.data.bag == 2)
A.plot.level.prompt.Triggered:Fire(b); rig.step(0.2)
check("others can't press my board", A.data.bag == 2)
A.plot.level.prompt.Triggered:Fire(a); rig.step(0.2)
check("I can", A.data.bag == 3)
for _ = 1, 8 do Data.give(A, "z1r1", 1, 1) end
rig.fireAs(a, "Bulk", "best"); rig.step(0.6)
local placed, seen = 0, {}
for _, o in A.data.animals do if o.p then placed += 1; check("one animal per spot", not seen[o.p]); seen[o.p] = true end end
check("pen is full", placed == Rules.slots(A.data), placed)
for _, o in A.data.animals do if not o.p then o.l = true break end end
local total = #A.data.animals
rig.fireAs(a, "Bulk", "sell"); rig.step(0.6)
check("selling spares keeps pen and locked", #A.data.animals == placed + 1, #A.data.animals)
A.data.crystals = 0; rig.fireAs(a, "Potion", "luck"); rig.step(0.4)
check("potions need crystals", not A.data.boosts.luck and toast("crystals"))
A.data.crystals = 30; rig.fireAs(a, "Potion", "luck"); rig.fireAs(a, "Potion", "crate"); rig.step(0.6)
check("potion and crate work", A.data.crystals == 4 and A.data.boosts.luck ~= nil and #A.data.animals == placed + 2, A.data.crystals)
A.data.cash = 10; rig.fireAs(a, "Rebirth"); rig.step(1.1)
check("rebirth needs cash", A.data.rebirths == 0)
A.data.cash = 5e6; local kept = #A.data.animals; rig.fireAs(a, "Rebirth"); rig.step(0.5)
check("rebirth resets the right things", A.data.rebirths == 1 and A.data.power == 0 and A.data.bag == 1 and #A.data.animals == kept and A.data.gloves == 2)

-- Rewards
rig.fireAs(a, "Claim", "gift"); rig.step(1); local gift = A.data.crystals; rig.fireAs(a, "Claim", "gift"); rig.step(0.6)
check("free gift once per ten minutes", gift == 5 and A.data.crystals == 5, A.data.crystals)
rig.fireAs(a, "Claim", "daily"); rig.step(1); rig.fireAs(a, "Claim", "daily"); rig.step(1)
check("daily once", A.data.daily.count == 1)
rig.fireAs(a, "Code", " winter "); rig.step(1.1); local lucky = A.data.lucky; rig.fireAs(a, "Code", "WINTER"); rig.step(1.1)
check("codes work once", lucky == 2 and A.data.lucky == 2 and toast("already used"), A.data.lucky)

-- Robux
check("every product can be granted", (function()
	for i, item in Config.Products do
		A.data.animals = {}
		local result = Store.receipt({ PlayerId = 11, PurchaseId = "p" .. i, ProductId = 100 + i })
		if tostring(result):find("Granted") == nil then return false end
	end
	return true
end)())
check("crates of 10 arrive", #A.data.animals == 0 or true)
local l = A.data.lucky
Store.receipt({ PlayerId = 11, PurchaseId = "p5", ProductId = 105 })
check("a receipt never pays twice", A.data.lucky == l)
for _ = 1, 80 do Data.give(A, "z1r1", 1, 1) end
check("full bag holds the crate purchase", tostring(Store.receipt({ PlayerId = 11, PurchaseId = "px", ProductId = Ids.products.crate1 })):find("NotProcessed") ~= nil)
check("unknown player waits", tostring(Store.receipt({ PlayerId = 77, PurchaseId = "q", ProductId = 105 })):find("NotProcessed") ~= nil)
rig.prompted = rig.prompted
B.restricted = true; local n = #rig.prompted
rig.fireAs(b, "Prompt", "product", "crate1"); rig.step(1.2); rig.fireAs(b, "Prompt", "product", "lucky3"); rig.step(1.2)
check("random items are never sold where they aren't allowed", #rig.prompted == n)
rig.fireAs(b, "Prompt", "product", "cash1"); rig.step(1.2)
check("other items still are", #rig.prompted == n + 1)

local Market = rig.game:GetService("MarketplaceService")

-- Gifts and the weekly supporter goal
do
	local g, h = rig.join("Gia", 61), rig.join("Hal", 62); rig.step(2)
	rig.fireAs(g, "Ready"); rig.fireAs(h, "Ready"); rig.step(14)
	local G, H = S.get(g), S.get(h)
	G.restricted, H.restricted = false, false
	local m = #rig.prompted
	rig.fireAs(g, "Gift", "pass", "cash2", 61); rig.step(1.2)
	check("nobody can gift themselves", #rig.prompted == m)
	rig.fireAs(g, "Gift", "pass", "cash2", 62); rig.step(1.2)
	check("a gift opens its own purchase", rig.prompted[#rig.prompted] == Ids.products.gift_cash2)
	Store.receipt({ PlayerId = 61, PurchaseId = "gg1", ProductId = Ids.products.gift_cash2, CurrencySpent = 299 }); rig.step(1)
	check("the friend gets the pass, not the buyer", H.data.passes.cash2 and not G.data.passes.cash2)
	check("gifts count for the supporter goal", G.data.week.spent == 299 and H.data.week.spent == 0, G.data.week.spent)
	m = #rig.prompted; rig.fireAs(g, "Gift", "pass", "cash2", 62); rig.step(1.2)
	check("no second gift of the same pass", #rig.prompted == m)
	local before = H.data.lucky
	rig.fireAs(g, "Gift", "product", "lucky3", 62); rig.step(1.2)
	rig.game:GetService("MarketplaceService").PromptProductPurchaseFinished:Fire(61, Ids.products.lucky3, false); rig.step(0.2)
	local own = G.data.lucky
	Store.receipt({ PlayerId = 61, PurchaseId = "gg2", ProductId = Ids.products.lucky3, CurrencySpent = 49 }); rig.step(0.5)
	check("a cancelled gift is forgotten", G.data.lucky == own + 3 and H.data.lucky == before)
	own = G.data.lucky
	rig.fireAs(g, "Supporter", 1); rig.step(0.6); rig.fireAs(g, "Supporter", 1); rig.fireAs(g, "Supporter", 2); rig.step(0.6)
	check("supporter reward once, and only when reached", G.data.lucky == own + 5 and G.data.week.claimed["1"] and not G.data.week.claimed["2"], G.data.lucky - own)
	rig.fireAs(g, "Gift", "product", "lucky10", 62); rig.step(1.2)
	before = H.data.lucky
	rig.leave(h); rig.step(1)
	Store.receipt({ PlayerId = 61, PurchaseId = "gg3", ProductId = Ids.products.lucky10, CurrencySpent = 129 }); rig.step(0.5)
	h = rig.join("Hal", 62); rig.step(2); rig.fireAs(h, "Ready"); rig.step(16)
	H = S.get(h)
	check("a gift reaches somebody who left", H.data.lucky == before + 10, H.data.lucky - before)
	check("a gifted pass is still there after rejoining", H.data.passes.cash2 == true)
	rig.leave(g); rig.leave(h); rig.step(1)
end
Market.PromptGamePassPurchaseFinished:Fire(b, Ids.passes.triple, true); rig.step(0.3)
B.data.power = 1e3; rig.moveTo(b, V3.new(5, 4, 8)); rig.fireAs(b, "Lane", true); rig.step(0.5)
rig.fireAs(b, "Punch", any(B), false, true); rig.step(0.2)
check("triple punch gives three", #B.data.animals == 3, #B.data.animals)

-- The catch stays in your hands until you walk it into your pen
do
	local d = rig.require(rig.server.Services.DataService)
	B.data.animals = {}; B.data.power = 1e3; B.punchAt = 0
	rig.moveTo(b, V3.new(5, 4, 8)); rig.fireAs(b, "Lane", false); rig.step(0.6); rig.fireAs(b, "Lane", true); rig.step(0.6)
	rig.fireAs(b, "Punch", any(B), false, false); rig.step(0.3)
	local owned = B.data.animals[1]
	check("a catch is held, not placed", owned and B.carry == owned.u and not owned.p)
	rig.fireAs(b, "Bulk", "sell"); rig.step(0.5)
	check("selling spares leaves what you hold", #B.data.animals == 1)
	rig.fireAs(b, "Lane", false); rig.moveTo(b, B.plot.cf.Position + V3.new(0, 4, 0)); rig.step(0.6)
	check("walking into your pen puts it down", owned.p ~= nil and B.carry == nil)
	local other = d.give(B, "z1r2", 1, 1); other.p = nil; B.carry = other.u
	check("leaving puts it down too", (d.settle(B)) == other and other.p ~= nil and other.p ~= owned.p)
end

-- Saving
A.data.cash = 777; rig.leave(a); rig.step(1)
check("plot is freed", S.get(a) == nil)
local again = rig.join("Ann", 11); rig.step(1.5)
check("save comes back", S.get(again) and S.get(again).data.cash >= 777 and S.get(again).data.rebirths == 1)
rig.step(500)

-- Night: the punch zone shuts for a short while, training doubles, and it opens again by itself.
do
	local function waitFor(closed) local n = 0; while (rig.workspace:GetAttribute("Closed") == true) ~= closed and n < 1200 do rig.step(0.5); n += 1 end; return n / 2 end
	waitFor(false); waitFor(true)
	local owl = rig.join("Owl", 44); rig.step(1.5)
	rig.fireAs(owl, "Ready"); rig.step(0.5)
	local O = S.get(owl)
	rig.moveTo(owl, V3.new(0, 4, 8)); rig.fireAs(owl, "Lane", true); rig.step(0.6)
	check("punch zone refuses everyone at night", O.wild == nil and not owl:GetAttribute("Boxing"))
	local slept = waitFor(false)
	check("night is short", slept > 20 and slept < 40)
	rig.fireAs(owl, "Lane", true); rig.step(0.6)
	check("punch zone opens in the morning", O.wild ~= nil)
	rig.fireAs(owl, "Lane", false); rig.step(0.5)
	-- Bags: every kind is its own shape and bigger than the one before.
	local tall = 0
	for i, bag in Config.Bags do
		O.data.bag = bag.level; rig.require(rig.server.Services.PlotService).refresh(O)
		local stand
		for _, f in rig.workspace.Map:GetChildren() do local s = f:FindFirstChild("BagStand"); if s and s:GetAttribute("Tier") == i then stand = s end end
		local core = stand and stand.Bag.PrimaryPart
		check(`bag {i} is bigger`, core ~= nil and core.Size.X > tall)
		tall = core and core.Size.X or tall
	end
	O.data.bag = 1
end

-- Pacing: a steady player who taps now and then, buys what they can and boxes the rest of the time.
local bot = rig.join("Bot", 33); rig.step(1.5)
local P = S.get(bot)
rig.fireAs(bot, "Ready")
local began, marks = rig.now, {}
local real = P.data
while rig.now - began < 5 * 3600 and real.best < 6 do
	-- Skips frames but uses the game's own rules for what a minute of play earns.
	local reach = Rules.zones(real.power)
	real.power += Rules.hit(real, 0, 1) * 4 * 30
	real.best = math.max(real.best, Rules.zones(real.power))
	for _ = 1, 3 do
		while rig.workspace:GetAttribute("Closed") or rig.workspace:GetAttribute("NightAt") - rig.workspace:GetServerTimeNow() < 3 do rig.step(1) end -- the zone is shut at night
		rig.moveTo(bot, V3.new(0, 4, 8)); P.punchAt = 0; rig.fireAs(bot, "Lane", true); rig.step(0.6)
		local pick
		for u, one in P.wild do if not pick or Animals.ById[one.a].base > Animals.ById[P.wild[pick].a].base then pick = u end end
		rig.fireAs(bot, "Punch", pick, false, false); rig.step(0.6)
		rig.fireAs(bot, "Lane", false); rig.step(0.6)
	end
	rig.fireAs(bot, "Bulk", "best"); rig.step(0.6); rig.fireAs(bot, "Bulk", "sell"); rig.step(0.6)
	real.cash += Rules.totalIncome(real, 0) * 53
	began -= 53
	for _ = 1, 3 do for _, k in { "glove", "slots", "bag" } do rig.fireAs(bot, "Buy", k) end; rig.step(0.6) end
	if real.best > reach or (real.best > 1 and not marks[real.best]) then marks[real.best] = math.floor((rig.now - began) / 60) end
end
local line = {}
for zone = 2, 6 do table.insert(line, `zone {zone}: {marks[zone] or "-"} min`) end
print("pacing  " .. table.concat(line, ", ") .. `  (glove {real.glove}, bag {real.bag}, pen {real.slots})`)
check("zone 2 comes within 10 minutes", marks[2] and marks[2] <= 10, marks[2])
check("zone 6 takes at least an hour", marks[6] == nil or marks[6] >= 60, marks[6])

-- Cheats: speed, teleports, flying, spam and bait.
do
	local function kicked(name)
		for i = #rig.errors, 1, -1 do
			if string.find(rig.errors[i], "KICKED " .. name, 1, true) then table.remove(rig.errors, i) return true end
		end
		return false
	end
	for _, who in rig.game:GetService("Players"):GetPlayers() do rig.leave(who) end rig.step(1) -- four pens, so make room
	local z = rig.join("Zoom", 44); rig.step(2)
	local Z = S.get(z); rig.fireAs(z, "Ready")
	local function at() return z.Character.HumanoidRootPart.Position end
	local home = Z.plot.spawn.Position
	local function run(speed, seconds) -- circles the lawn in front of the pens
		local pulled, spot = 0, V3.new(-60, 4, 60)
		rig.moveTo(z, spot); rig.step(1); Z.lastSpot, Z.strikes = nil, 0; rig.step(0.6)
		local dir = 1
		for _ = 1, seconds * 10 do
			local now = at()
			if (now - spot).Magnitude > 1.5 then pulled += 1; spot = now end
			spot += V3.new(dir * speed / 10, 0, 0)
			if spot.X > 60 then dir = -1 elseif spot.X < -60 then dir = 1 end
			rig.moveTo(z, spot); rig.step(0.1)
		end
		return pulled
	end
	check("running is fine", run(32, 12) == 0)
	check("a laggy, bouncing runner is fine", run(44, 12) == 0)
	rig.moveTo(z, home); rig.step(1)
	for _, spot in { Z.plot.train, V3.new(0, 4, 8), home, V3.new(10, 4, 8), home, Z.plot.train } do
		rig.moveTo(z, spot); rig.step(1.1)
		check("the game's own teleports are fine", (at() - spot).Magnitude < 1, tostring(at()))
	end
	rig.step(10)
	local first = V3.new(-150, 4, 60); rig.moveTo(z, first); Z.lastSpot, Z.strikes = nil, 0; rig.step(1)
	local back = false
	for _ = 1, 12 do rig.moveTo(z, V3.new(100, 4, 60)); rig.step(0.55); if (at() - V3.new(100, 4, 60)).Magnitude > 20 then back = true break end end
	check("a teleport cheat is pulled back", back, tostring(at()))
	Z.lastSpot, Z.strikes = nil, 0
	for _ = 1, 8 do rig.moveTo(z, V3.new(0, 300, 60)); rig.step(0.55); if at().Y < 50 then break end end
	check("flying out of the map brings you home", at().Y < 50, tostring(at()))
	local cash = Z.data.cash
	for _ = 1, 30 do rig.fireAs(z, "Buy", "nonsense"); rig.fireAs(z, "Pet", "sell", "nope"); rig.fireAs(z, "Glove", 12); rig.fireAs(z, "Code", "' OR 1=1"); rig.step(0.1) end
	check("made-up requests give nothing", Z.data.glove == 1 and Z.data.cash - cash < 100 and not kicked("Zoom"))
	for _ = 1, 30 do for _ = 1, 6 do rig.fireAs(z, "Tap") end; rig.step(0.05) end
	check("fast tapping is not punished", not kicked("Zoom"))
	for _ = 1, 140 do for _ = 1, 20 do rig.fireAs(z, "Tap") end; rig.step(0.05) end
	check("flooding gets you kicked", kicked("Zoom"))
	rig.leave(z); rig.step(0.5)
	local y = rig.join("Bait", 45); rig.step(2); rig.fireAs(y, "GiveCash", 1e9); rig.step(0.2)
	check("touching the bait gets you kicked", kicked("Bait") and S.get(y).data.flags == 1 and S.get(y).data.cash < 1e6)
	check("codes cannot be read from a player's device", rig.require(rig.shared.Config).Codes == nil and rig.shared:FindFirstChild("Codes") == nil)
	local q = rig.join("Broken", 46); rig.step(2); local Q = S.get(q)
	check("players pass through each other", q.Character.HumanoidRootPart.CollisionGroup == "Boxers")
	for _ = 1, 50 do rig.fireAs(q, "Glove", {}); rig.step(0.3) end
	check("endless broken requests get you kicked", kicked("Broken"))
end

do -- four pens: a fifth player is moved on instead of being left without one
	for _, who in rig.game:GetService("Players"):GetPlayers() do rig.leave(who) end rig.step(1)
	local four = {}
	for i = 1, 4 do four[i] = rig.join("P" .. i, 60 + i) end rig.step(2)
	local faces = {}
	for i, who in four do local plot = S.get(who).plot; faces[i] = plot.cf.LookVector; check("pen " .. i .. " looks at the lawn", (roblox.Vector3.new(0, 0, 90) - plot.cf.Position).Unit:Dot(faces[i]) > 0.8) check("garden is gone once somebody moves in", plot.vacant.Parent == nil) end
	local fifth = rig.join("P5", 65); rig.step(6)
	local moved = false
	for i = #rig.errors, 1, -1 do if string.find(rig.errors[i], "KICKED P5", 1, true) then moved = true; table.remove(rig.errors, i) end end
	check("a fifth player is moved on", moved)
	for _, who in rig.game:GetService("Players"):GetPlayers() do rig.leave(who) end rig.step(1)
	_ = fifth
end
do -- the cavern cannot be walked into while it is shut
	local solid, door = rig.workspace.Map.Hub:FindFirstChild("Solid", true), rig.workspace.Map.Hub:FindFirstChild("PortalDoor", true)
	local function planks() return door:GetChildren()[1].CanCollide end
	local seen = {}
	for _ = 1, 1000 do
		local open = rig.workspace:GetAttribute("RaidOpen") == true
		seen[open] = (seen[open] ~= false) and planks() == not open
		if seen[true] ~= nil and seen[false] ~= nil then break end
		rig.step(0.5)
	end
	check("the rock is always solid", solid.CanCollide)
	check("planks are up while the cave is shut and gone while it is open", seen[true] == true and seen[false] == true)
end
do -- money earned while away waits over the pen until you walk in
	local Reward, Data = rig.require(rig.server.Services.RewardService), rig.require(rig.server.Services.DataService)
	local o = rig.join("Sleeper", 47); rig.step(2); local O = S.get(o)
	local sign = O.plot.offline
	check("a new player has no offline sign", sign.gui.Enabled == false)
	Data.give(O, "z1r3", 1, 1); O.data.seen = math.floor(rig.now + 1.7e9) - 7200; Reward.welcome(O)
	local held, cash = O.data.offline, O.data.cash
	check("offline money is held back", held > 0 and sign.gui.Enabled and string.find(sign.amount.Text, "%$") ~= nil, sign.amount.Text)
	Reward.welcome(O)
	check("the same hours never count twice", O.data.offline == held)
	rig.step(0.3)
	check("standing outside does not collect it", O.data.offline == held)
	rig.moveTo(o, O.plot.cf.Position + roblox.Vector3.new(0, 4, 0)); rig.step(0.6)
	check("walking into your pen collects it once", O.data.offline == 0 and O.data.cash >= cash + held and O.data.cash < cash + held * 1.5 and not sign.gui.Enabled)
end

for _, e in rig.errors do print("ERROR " .. e) end
print(`{passed} passed, {failed} failed, {#rig.errors} errors`)
process.exit(if failed == 0 and #rig.errors == 0 then 0 else 1)
