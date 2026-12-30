-- A simple bot plays by the real rules, to show how long each milestone takes.
local rig = require("./rig")
local Config, Rules, Eggs = rig.require(rig.shared.Config), rig.require(rig.shared.Rules), rig.require(rig.shared.Eggs)
local Format = rig.require(rig.shared.Format)
math.randomseed(4)
local d = { cash = 0, earned = 0, rebirths = 0, shovel = 1, zones = 1, up = {}, eggs = {}, index = {}, stats = {}, boosts = {}, passes = {}, pets = {}, speed = 0, mill = 1, trail = 0, trails = 0 }
local t, trip, bag, hit = 0, 22, {}, {}
local fastEnough = 0
local function mark(name)
	if not hit[name] then
		hit[name] = true
		print(string.format("%8s  %s  (income %s/s)", Format.time(t), name, Format.cash(Rules.income(d))))
	end
end
while t < 8 * 3600 do
	local zone = d.zones
	local power = Config.Shovels[d.shovel].power
	while zone > 1 and Config.Zones[zone].hp / power > 12 do
		zone -= 1
	end
	local z = Config.Zones[zone]
	local hits = 0
	for layer = 1, 3 do
		hits += math.ceil(z.hp * Config.Tile.LayerHp[layer] / power)
	end
	local dt = hits * Rules.interval(Rules.level(d, "speed")) + 1.5
	t += dt
	d.cash += Rules.income(d) * dt + z.coin * 3.9 * Rules.multiplier(d)
	for _ = 1, 3 do
		if math.random() < Config.Dig.EggChance and #bag < Rules.capacity(d) then
			table.insert(bag, Eggs.idFor(zone, Rules.rollRarity(math.random(), Rules.luck(d))))
		end
	end
	if #bag >= Rules.capacity(d) then
		t += trip
		d.cash += Rules.income(d) * trip
		for _, id in bag do
			d.index[id] = 1
			table.insert(d.eggs, { u = tostring(#d.eggs), i = id, a = true })
		end
		bag = {}
		table.sort(d.eggs, function(a, b) return Rules.eggIncome(a.i) > Rules.eggIncome(b.i) end)
		for i, e in d.eggs do
			e.s = if i <= Rules.stands(d) then i else nil
		end
		for i = #d.eggs, Rules.stands(d) + 1, -1 do
			d.cash += Rules.sellValue(d.eggs[i].i) * Rules.multiplier(d)
			d.eggs[i] = nil
		end
	end
	-- A third of the time goes to the treadmill, while the animals earn.
	local train = dt / 2
	t += train
	d.speed += Rules.trainRate(d) * train
	d.cash += Rules.income(d) * train
	local mill, trail = Config.Treadmills[d.mill + 1], Config.Trails[d.trails + 1]
	if mill and d.cash >= mill.cost * 1.5 then
		d.cash -= mill.cost; d.mill += 1; mark("  " .. mill.name)
	end
	if trail and d.cash >= trail.cost * 1.5 then
		d.cash -= trail.cost; d.trails += 1; d.trail = d.trails; mark("  " .. trail.name)
	end
	local guard = Config.Lairs[fastEnough + 1]
	if guard and d.zones > fastEnough and Rules.walkSpeed(d) * Config.Carry.RoyalSlow > guard.speed * 0.9 then
		fastEnough += 1
		mark("CAN OUTRUN " .. guard.name)
	end
	local again = true
	while again do
		again = false
		local s, nz = Config.Shovels[d.shovel + 1], Config.Zones[d.zones + 1]
		if s and d.cash >= s.cost then
			d.cash -= s.cost; d.shovel += 1; again = true; mark(s.name)
		elseif nz and d.cash >= nz.cost then
			d.cash -= nz.cost; d.zones += 1; again = true; mark("ZONE " .. nz.name)
		else
			for _, u in Config.Upgrades do
				local l = Rules.level(d, u.key)
				local c = Rules.upgradeCost(u, l)
				if l < u.max and u.key ~= "shield" and c < d.cash * 0.35 then
					d.cash -= c; d.up[u.key] = l + 1; again = true
				end
			end
		end
	end
	if d.cash >= Rules.rebirthCost(d.rebirths) and d.rebirths < 8 and d.zones >= math.min(5, d.rebirths + 3) then
		d.cash = 0; d.rebirths += 1; d.shovel = 1
		for _, u in Config.Upgrades do
			if u.resets then d.up[u.key] = nil end
		end
		mark("REBIRTH " .. d.rebirths)
	end
end
