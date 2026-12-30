-- Plays the real server with fake players: honest play, stealing, and a set of cheats.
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

rig.run(rig.server.Main)
rig.step(0.5)
local S = rig.require(rig.server.Services.Sessions)
local Data = rig.require(rig.server.Services.DataService)
local Bases = rig.require(rig.server.Services.BaseService)
local Carry = rig.require(rig.server.Services.CarryService)
local Config = rig.require(rig.shared.Config)
local Rules = rig.require(rig.shared.Rules)
local Eggs = rig.require(rig.shared.Eggs)
local Grid = rig.require(rig.shared.Grid)
local Format = rig.require(rig.shared.Format)
local tiles = rig.workspace.Map.Tiles

local function toast(fragment)
	for i = #rig.log, math.max(1, #rig.log - 30), -1 do
		if rig.log[i].name == "Toast" and string.find(rig.log[i].args[1], fragment, 1, true) then
			return true
		end
	end
	return false
end
-- Moves without tripping the movement check, like a loading teleport would.
local function hop(player, position)
	S.get(player).exemptUntil = rig.now + 1
	rig.moveTo(player, position)
	rig.step(1.1)
end
local function baseSpot(player)
	return Bases.spawnCFrame(S.get(player).base).Position
end

-- Numbers
check("format", Format.number(1850) == "1,850" and Format.number(12400) == "12.4K" and Format.number(3.1e6) == "3.1M" and Format.number(999999) == "999K", Format.number(12400))
check("40 eggs", #Eggs.List == 40)
local counts = {}
for i = 0, 99999 do
	local r = Rules.rollRarity(i / 100000, 1)
	counts[r] = (counts[r] or 0) + 1
end
check("common odds near 55%", math.abs(counts[1] / 100000 - 0.55) < 0.01, counts[1])
check("divine can drop", (counts[8] or 0) >= 1, counts[8])
check("nest never gives below Epic", Rules.rollRarity(0, 1, 4) == 4)

-- Joining
local ann = rig.join("Ann", 1)
local bob = rig.join("Bob", 2)
rig.step(3)
local a, b = S.get(ann), S.get(bob)
check("both joined", a ~= nil and b ~= nil and a.base ~= b.base)
check("spawned at own base", Bases.contains(a.base, ann.Character.HumanoidRootPart.Position))
check("holding a shovel", ann.Character:FindFirstChild("Shovel") ~= nil)
rig.fireAs(ann, "Ready")
rig.fireAs(bob, "Ready")
rig.step(1)

-- First dig always finds an egg
local spot
for _, tile in tiles:GetChildren() do
	local col, row = Grid.cell(tonumber(tile.Name))
	if Grid.zoneOfCell(col, row) == 1 then
		spot = tile
		break
	end
end
local index = tonumber(spot.Name)
rig.fireAs(ann, "Dig", index)
rig.step(0.1)
check("cannot dig from far away", spot:GetAttribute("Left") == 3 and a.data.stats.dug == 0)
hop(ann, spot.Position + V3.new(0, 6, 0))
for _ = 1, 3 do
	rig.fireAs(ann, "Dig", index)
	rig.step(0.55)
end
check("layer broke", spot:GetAttribute("Left") == 2, spot:GetAttribute("Left"))
check("first egg guaranteed", #a.carried == 1, #a.carried)
check("coins paid", a.data.cash >= 2)
hop(ann, baseSpot(ann))
check("egg banked", #a.data.eggs == 1 and #a.carried == 0 and a.data.eggs[1].s == 1)
local before = a.data.cash
rig.step(5)
check("egg earns cash", a.data.cash > before)

-- Swing speed is capped
hop(ann, spot.Position + V3.new(0, 6, 0))
local dug = a.data.stats.dug
for _ = 1, 200 do
	rig.fireAs(ann, "Dig", index)
end
check("dig spam blocked", a.data.stats.dug - dug <= 1, a.data.stats.dug - dug)

-- Hostile arguments
for _, name in { "Dig", "Buy", "Egg", "Bulk", "Rebirth", "Shield", "Claim", "Setting", "Bonk", "Ready" } do
	for _, bad in { 0 / 0, math.huge, -5, 1.5, 1e12, "x", string.rep("z", 500), true, {} } :: { any } do
		rig.fireAs(ann, name, bad)
		rig.fireAs(ann, name, bad, bad)
		rig.fireAs(ann, name, bad, bad, bad)
	end
	rig.fireAs(ann, name)
	rig.step(0.4)
end
check("bad arguments cause no errors", #rig.errors == 0, rig.errors[1])

-- Locked zone
local deep
for _, tile in tiles:GetChildren() do
	local col, row = Grid.cell(tonumber(tile.Name))
	if Grid.zoneOfCell(col, row) == 5 then
		deep = tile
		break
	end
end
hop(ann, deep.Position + V3.new(0, 6, 0))
rig.fireAs(ann, "Dig", tonumber(deep.Name))
rig.step(0.2)
check("locked zone refuses digs", deep:GetAttribute("Left") == 3 and a.data.zones == 1)

-- Shopping
hop(ann, baseSpot(ann))
a.data.cash = 59
rig.fireAs(ann, "Buy", "shovel")
rig.step(0.3)
check("cannot buy without cash", a.data.shovel == 1)
a.data.cash = 1000
rig.fireAs(ann, "Buy", "shovel")
rig.step(0.3)
check("bought shovel", a.data.shovel == 2 and a.data.cash < 960)
for _, u in Config.Upgrades do
	a.data.cash = 1e9
	rig.fireAs(ann, "Buy", u.key)
	rig.step(0.3)
	check("upgrade " .. u.key, a.data.up[u.key] == 1, a.data.up[u.key])
end
a.data.cash = 1e9
rig.fireAs(ann, "Buy", "zone")
rig.step(0.3)
check("zone unlocked", a.data.zones == 2)

-- Egg management
for i = 1, 12 do
	Data.grantEgg(a, Eggs.idFor(1, (i - 1) % 4 + 1), false)
end
rig.fireAs(ann, "Bulk", "best")
rig.step(1)
local shown = 0
for _ in a.base.shown do
	shown += 1
end
check("stands filled", shown == Rules.stands(a.data), shown)
local top = a.data.eggs[1]
for _, egg in a.data.eggs do
	if egg.s == 1 then
		top = egg
	end
end
check("best egg first", Eggs.get(top.i).rarity == 4, top.i)
rig.fireAs(ann, "Egg", "lock", top.u)
rig.step(0.3)
local total = #a.data.eggs
rig.fireAs(ann, "Egg", "sell", top.u)
rig.step(0.3)
check("locked egg cannot be sold", #a.data.eggs == total)
rig.fireAs(bob, "Egg", "sell", top.u)
rig.step(0.3)
check("cannot sell someone else's egg", #a.data.eggs == total)
rig.fireAs(ann, "Bulk", "sellStored")
rig.step(0.6)
check("stored eggs sold", Data.stored(a) == 0, Data.stored(a))

-- Stealing
local victim
for _, egg in a.data.eggs do
	if egg.s and not egg.l then
		victim = egg
		break
	end
end
local function steal(hold)
	local model = a.base.shown[victim.u]
	local prompt = model.StealPrompt
	prompt.PromptButtonHoldBegan:Fire(bob)
	rig.step(hold)
	prompt.Triggered:Fire(bob)
	rig.step(0.3)
end
local standSpot = a.base.shown[victim.u]:GetPivot().Position + V3.new(0, 2, -4)
hop(bob, standSpot)
steal(2.6)
check("new players are protected", #b.carried == 0 and toast("protected"))
a.protectedUntil, b.protectedUntil = 0, 0
steal(0.1)
check("instant steal refused", #b.carried == 0)
rig.fireAs(ann, "Shield")
rig.step(0.3)
steal(2.6)
check("shield blocks", #b.carried == 0 and toast("shield is up"))
rig.step(Rules.shieldTime(a.data) + 1)
check("shield ends", a.shieldUntil == 0)
steal(2.6)
check("steal starts", #b.carried == 1 and a.missing[victim.u] == bob, #b.carried)
check("egg still belongs to owner", Data.findEgg(a, victim.u) ~= nil)
rig.fireAs(ann, "Egg", "sell", victim.u)
rig.step(0.3)
check("cannot sell an egg mid-steal", Data.findEgg(a, victim.u) ~= nil)
hop(ann, standSpot + V3.new(3, 0, 0))
rig.fireAs(ann, "Bonk")
rig.step(0.3)
check("bonk returns egg", #b.carried == 0 and next(a.missing) == nil and a.data.stats.defended == 1)

b.pairCooldown = {}
hop(bob, standSpot)
steal(2.6)
rig.step(1.5)
rig.moveTo(bob, baseSpot(bob)) -- teleport home
rig.step(0.6)
check("teleporting home drops the egg", #b.carried == 0 and #b.data.eggs == 0 and next(a.missing) == nil)

b.pairCooldown = {}
hop(bob, standSpot)
steal(2.6)
local ownedA = #a.data.eggs
hop(bob, baseSpot(bob))
check("clean steal moves exactly one egg", #b.data.eggs == 1 and #a.data.eggs == ownedA - 1, #b.data.eggs)
check("victim protected after", a.protectedUntil > rig.now + 100)

-- Thief quits, owner quits
a.protectedUntil, b.pairCooldown = 0, {}
for _, egg in a.data.eggs do
	if egg.s and not egg.l then
		victim = egg
		break
	end
end
standSpot = a.base.shown[victim.u]:GetPivot().Position + V3.new(0, 2, -4)
hop(bob, standSpot)
steal(2.6)
check("third steal starts", #b.carried == 1)
rig.leave(bob)
rig.step(0.5)
check("thief leaving returns egg", next(a.missing) == nil and a.base.shown[victim.u] ~= nil)
bob = rig.join("Bob", 2)
rig.step(3)
b = S.get(bob)
rig.fireAs(bob, "Ready")
check("save persisted", #b.data.eggs == 1, #b.data.eggs)

-- Honest running is never corrected
rig.warnings = {}
hop(ann, V3.new(0, 4, 180))
rig.step(4)
local speed = Rules.walkSpeed(a.data)
for i = 1, 150 do
	rig.moveTo(ann, V3.new(-60 + (i / 10) * speed % 120, 4, 160))
	if (i / 10) * speed % 120 <= speed / 10 + 0.01 then
		a.exemptUntil = rig.now + 0.5
	end
	rig.step(0.1)
end
check("honest running not flagged", #rig.warnings == 0, rig.warnings[1])

-- Hatching
hop(ann, baseSpot(ann))
local fresh = Data.grantEgg(a, "z1r1", false)
rig.step(1)
check("new egg is still an egg", fresh.a == nil and Rules.ownedIncome(fresh) == 0.5)
rig.step(12)
check("egg hatches on time", fresh.a == true and a.data.pets.z1r1 >= 1)
check("animals earn double", Rules.ownedIncome(fresh) == 1)
rig.fireAs(ann, "Egg", "pet", fresh.u)
rig.step(0.5)
check("pet follows", ann:GetAttribute("Pet") == "z1r1", ann:GetAttribute("Pet"))

-- Treadmill
local belt = Bases.beltCFrame(a.base)
rig.fireAs(ann, "Train", true)
rig.step(0.5)
hop(ann, belt.Position + V3.new(0, 2, 6))
local pace = Rules.walkSpeed(a.data)
rig.fireAs(ann, "Train", true)
rig.step(10)
check("training adds speed", a.training and a.data.speed >= 18 and a.data.speed <= 24, a.data.speed)
check("held on the belt", ann.Character.HumanoidRootPart.Anchored)
local slow = a.data.speed
for _ = 1, 100 do
	rig.fireAs(ann, "Tap")
	rig.step(0.1)
end
check("tapping caps at x1.5", a.data.speed - slow > 26 and a.data.speed - slow <= 34, a.data.speed - slow)
rig.fireAs(ann, "Train", false)
rig.step(2)
check("stepped off", not a.training and not ann.Character.HumanoidRootPart.Anchored)
check("training makes you faster", Rules.walkSpeed(a.data) > pace + 1)
hop(bob, belt.Position + V3.new(0, 2, 6))
rig.fireAs(bob, "Train", true)
rig.step(0.5)
check("no training at someone else's base", not b.training)
a.data.cash = 1e6
rig.fireAs(ann, "Buy", "mill")
rig.fireAs(ann, "Buy", "trail")
rig.step(0.5)
check("treadmill and trail bought", a.data.mill == 2 and a.data.trails == 1 and math.abs(Rules.trainRate(a.data) - 8.4) < 0.01, Rules.trainRate(a.data))
rig.fireAs(ann, "Trail", 5)
rig.step(0.3)
check("cannot wear a locked trail", a.data.trail == 1)

-- Potions
a.data.cash = 1e7
local cashBefore, luck = Rules.multiplier(a.data), Rules.luck(a.data)
rig.fireAs(ann, "Potion", "cash")
rig.fireAs(ann, "Potion", "luck")
rig.step(0.5)
check("potions work", math.abs(Rules.multiplier(a.data) / cashBefore - 2) < 0.01 and Rules.luck(a.data) > luck)

-- Guardians
local Lair = rig.workspace.Beasts
check("five guardians", #Lair:GetChildren() == 5)
local function lairEgg(zone)
	for _, m in rig.workspace:GetChildren() do
		if m.Name == "LairEgg" and m:GetAttribute("Zone") == zone then
			return m
		end
	end
	return nil
end
a.data.speed = 0
a.data.up.boots = nil
a.data.boosts = {}
local prize = lairEgg(1)
check("lair egg is Epic or better", Eggs.get(string.sub(prize:GetAttribute("Look"), 5)).rarity >= 4)
hop(ann, prize:GetPivot().Position + V3.new(0, 0, -6))
prize.LairPrompt.Triggered:Fire(ann)
rig.step(0.3)
check("lair egg taken", Carry.find(a, "royal") ~= nil)
rig.step(6)
check("standing still gets caught", Carry.find(a, "royal") == nil and toast("caught you"))
rig.step(14)
prize = lairEgg(1)
check("egg returns to the lair", prize ~= nil)

-- Run for it honestly: a slow runner is caught, a trained one gets out.
local function escape(points)
	a.data.speed = points
	a.exemptUntil = rig.now + 1
	local start = lairEgg(1)
	rig.moveTo(ann, start:GetPivot().Position + V3.new(-3, 0, -3))
	rig.step(1.2)
	start.LairPrompt.Triggered:Fire(ann)
	rig.step(0.1)
	local root = ann.Character.HumanoidRootPart
	local speed = Rules.walkSpeed(a.data) * Config.Carry.RoyalSlow
	local goal = a.base.cf.Position
	for _ = 1, 400 do
		if Carry.find(a, "royal") == nil then
			return a.data.stats.royal > 0
		end
		rig.moveTo(ann, root.Position + ((goal - root.Position) * V3.new(1, 0, 1)).Unit * speed / 15)
		rig.step(1 / 15)
	end
	return false
end
check("too slow: caught", escape(0) == false)
rig.step(16)
check("trained: escapes", escape(400) == true)
check("lair egg delivered", a.data.stats.royal == 1, a.data.stats.royal)
rig.step(9)
check("guardian went home", Lair.Beast1:GetAttribute("State") == "sleep", Lair.Beast1:GetAttribute("State"))
b.data.zones = 1
local far = lairEgg(4)
hop(bob, far:GetPivot().Position + V3.new(0, 0, -6))
far.LairPrompt.Triggered:Fire(bob)
rig.step(0.3)
check("locked zone's guardian refuses", #b.carried == 0)

-- The Dash
local Train = rig.require(rig.server.Services.TrainService)
hop(ann, V3.new(0, 4, -155))
rig.workspace.Map.Dash.Pad.DashPrompt.Triggered:Fire(ann)
rig.step(0.3)
check("dash starts", a.dash ~= nil)
rig.moveTo(ann, Train.Points[8])
rig.step(0.6)
check("cannot skip to the finish", a.dash ~= nil and a.dash.nextPoint == 1, a.dash and a.dash.nextPoint)
a.data.speed = 1000
local points = a.data.speed
local lap = rig.now
for _, goal in Train.Points do
	local root = ann.Character.HumanoidRootPart
	while a.dash and ((root.Position - goal) * V3.new(1, 0, 1)).Magnitude > 8 do
		local way = (goal - root.Position) * V3.new(1, 0, 1)
		rig.moveTo(ann, root.Position + way.Unit * math.min(way.Magnitude, Rules.walkSpeed(a.data) / 15))
		rig.step(1 / 15)
	end
end
rig.step(0.5)
check("lap finishes with a medal", a.data.bestDash > 20 and a.data.speed > points, string.format("%.1fs", a.data.bestDash))
rig.workspace.Map.Dash.Pad.DashPrompt.Triggered:Fire(ann)
rig.step(0.3)
check("dash cooldown", a.dash == nil)

-- Robux: ids are faked here, exactly as tools/store.py would fill them in.
local Ids = rig.require(rig.shared.StoreIds)
local Store = rig.require(rig.server.Services.StoreService)
Ids.passes.cash2, Ids.products.hatchAll = 111, 222
rig.fireAs(ann, "Prompt", "cash2")
rig.fireAs(ann, "Prompt", "nonsense")
rig.step(0.3)
check("prompt opens the real pass only", #rig.prompted == 1 and rig.prompted[1] == 111)
local plain = Rules.multiplier(a.data)
local market = rig.game:GetService("MarketplaceService")
market.PromptGamePassPurchaseFinished:Fire(ann, 111, false)
check("cancelled purchase gives nothing", not a.data.passes.cash2)
market.PromptGamePassPurchaseFinished:Fire(ann, 111, true)
check("pass applies at once", a.data.passes.cash2 and math.abs(Rules.multiplier(a.data) / plain - 2) < 0.01)
local slowEgg = Data.grantEgg(a, "z1r8", false)
local decision
local function receipt(id)
	decision = nil
	coroutine.wrap(function()
		decision = Store.receipt({ PlayerId = 1, PurchaseId = id, ProductId = 222 })
	end)()
	rig.step(0.5)
end
receipt("r1")
check("product granted and saved", slowEgg.a == true and tostring(decision):find("PurchaseGranted") ~= nil, decision)
local again = Data.grantEgg(a, "z1r8", false)
receipt("r1")
check("same receipt never grants twice", again.a == nil and tostring(decision):find("PurchaseGranted") ~= nil)
decision = Store.receipt({ PlayerId = 999, PurchaseId = "r2", ProductId = 222 })
check("absent buyer is retried later", tostring(decision):find("NotProcessedYet") ~= nil)

-- Uploaded meshes: turned, scaled and renamed by the importer, they still line up.
local Bounds = rig.require(rig.shared.ModelBounds)
local ModelIds = rig.require(rig.shared.ModelIds)
local Library = rig.require(rig.shared.ModelLibrary)
local function import(id, textured)
	local file = rig.new("Model")
	local turned = roblox.CFrame.Angles(0, math.pi, 0)
	for name, at in Bounds[id] do
		local mesh = rig.new("MeshPart")
		mesh.Name = name
		mesh.TextureID = if textured then "rbxassetid://1" else ""
		mesh.Size = V3.new(at[4], at[5], at[6]) * 3
		mesh.CFrame = turned * roblox.CFrame.new(V3.new(at[1], at[2], at[3]) * 3)
		mesh.Parent = file
	end
	return file
end
rig.assets[77], rig.assets[78] = import("z4r5", true), import("z1r1", false)
ModelIds.z4r5, ModelIds.z1r1 = 77, 78
rig.game:GetService("ReplicatedStorage").Models:Destroy()
coroutine.wrap(function()
	rig.require(rig.server.Services.ModelLoader).start()
end)()
rig.step(1)
local wanted = Library.bounds("z4r5")
local made = Library.build("z4r5", {})
local _, got = made:GetBoundingBox()
check("mesh model replaces boxes", made.PrimaryPart:IsA("MeshPart"))
check("mesh model has the right size", (got - wanted).Magnitude < 2.5, `{got} vs {wanted}`)
check("mesh model faces forward", made:FindFirstChild("H_solid").Position.Z < 0)
check("a mesh that lost its colours is rejected", Library.build("z1r1", {}).PrimaryPart:IsA("Part"))
check("every model exists", (function()
	local Names = rig.require(rig.shared.Creatures).Names
	for id in Names do
		if not Library.has(id) then
			return false
		end
	end
	for _, egg in Eggs.List do
		if not Library.has("egg_" .. egg.id) then
			return false
		end
	end
	return true
end)())

-- Holes refill
hop(ann, baseSpot(ann))
rig.step(70)
check("holes refill", spot:GetAttribute("Left") == 3, spot:GetAttribute("Left"))

-- Rewards
local cash = a.data.cash
rig.fireAs(ann, "Claim", "daily")
rig.step(0.5)
rig.fireAs(ann, "Claim", "daily")
rig.step(0.5)
check("daily once per day", a.data.daily.count == 1 and a.data.cash > cash, a.data.daily.count)
rig.fireAs(ann, "Claim", "reb1")
rig.step(0.5)
check("unearned achievement refused", not a.data.claimed.reb1)
a.data.cash = Rules.rebirthCost(0)
local keep = #a.data.eggs
rig.fireAs(ann, "Rebirth")
rig.step(0.5)
check("rebirth", a.data.rebirths == 1 and a.data.shovel == 1 and #a.data.eggs == keep and a.data.up.slots == 1 and a.data.up.speed == nil)
rig.fireAs(ann, "Claim", "reb1")
rig.step(0.5)
check("earned achievement paid", a.data.claimed.reb1 == true)

-- Storage overflow never loses value
for _ = 1, 120 do
	Data.grantEgg(a, "z1r1", false)
end
check("storage capped", Data.stored(a) == Config.Eggs.StorageCap, Data.stored(a))
local uids = {}
local duplicate = false
for _, s in S.all() do
	for _, egg in s.data.eggs do
		duplicate = duplicate or uids[egg.u] == true
		uids[egg.u] = true
	end
end
check("no duplicate eggs", not duplicate)

-- A full server
local extra = {}
for i = 3, 8 do
	table.insert(extra, rig.join("P" .. i, i))
end
rig.step(4)
local n = 0
for _ in S.all() do
	n += 1
end
check("8 players each get a base", n == 8, n)
rig.leave(ann)
rig.step(1)
check("base freed", rig.saves.Player_1 ~= nil and #rig.saves.Player_1.eggs > 0)

for _, e in rig.errors do
	print("ERROR " .. e)
end
print(`{passed} passed, {failed} failed, {#rig.errors} runtime errors, {#tiles:GetChildren()} tiles`)
process.exit(if failed == 0 and #rig.errors == 0 then 0 else 1)
