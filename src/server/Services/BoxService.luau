--!nonstrict
-- The boxing lane. The server decides which animals are out there and everything about each catch.
local Shared = game:GetService("ReplicatedStorage").Shared
local Animals = require(Shared.Animals)
local Config = require(Shared.Config)
local Rules = require(Shared.Rules)
local DataService = require(script.Parent.DataService)
local EventService = require(script.Parent.EventService)
local NetServer = require(script.Parent.NetServer)
local PlotService = require(script.Parent.PlotService)
local Sessions = require(script.Parent.Sessions)
local BoxService = {}
local random = Random.new()
local nextId = 0

local function spawnIn(zone: number, reach: number)
	local pool = Animals.ByZone[zone]
	local total = 0
	for _, animal in pool do
		total += 1 / animal.odds
	end
	local roll, picked = random:NextNumber(0, total), pool[1]
	for _, animal in pool do
		roll -= 1 / animal.odds
		if roll <= 0 then
			picked = animal
			break
		end
	end
	nextId += 1
	-- Leave a gap at each end so nothing stands inside a zone line or past the player's reach.
	local near, far = (zone - 1) * Config.Lane.ZoneLength + 16, math.min(zone * Config.Lane.ZoneLength - 14, reach - 8)
	return { u = nextId, a = picked.id, x = random:NextNumber(-32, 32), z = -random:NextNumber(near, math.max(near + 1, far)), seed = random:NextNumber(0, 100) }
end

local function populate(session)
	local reach = Rules.range(session.data.power)
	local wild = session.wild or {}
	session.wild = wild
	local counts = {}
	for _, one in wild do
		local zone = Animals.ById[one.a].zone
		counts[zone] = (counts[zone] or 0) + 1
	end
	for zone = 1, Rules.zones(session.data.power) do
		for _ = (counts[zone] or 0) + 1, Config.Box.Wild do
			local one = spawnIn(zone, reach)
			wild[one.u] = one
		end
	end
	local list = {}
	for _, one in wild do
		table.insert(list, one)
	end
	NetServer.send(session.player, "Wild", list, reach)
end

local function rollReels(count: number): ({ number }, number)
	local reels, product, total = {}, 1, 0
	for _, option in Config.Reels do
		total += option.weight
	end
	for i = 1, count do
		local roll = random:NextNumber(0, total)
		reels[i] = Config.Reels[1].value
		for _, option in Config.Reels do
			roll -= option.weight
			if roll <= 0 then
				reels[i] = option.value
				break
			end
		end
		product *= reels[i]
	end
	return reels, product
end

local function punch(session, uid: number, lucky: boolean, triple: boolean)
	local data = session.data
	local target = session.wild and session.wild[uid]
	local now = os.clock()
	if not target or now < session.punchAt or session.training then
		return
	end
	triple = triple and data.passes.triple == true
	if -target.z > Rules.range(data.power) + 1 then
		return NetServer.toast(session.player, "Train more power to reach that one", "bad")
	end
	local count = if triple then 3 else 1
	if DataService.full(session, count) then
		return NetServer.toast(session.player, "Your bag of animals is full. Sell some first!", "bad")
	end
	lucky = lucky and data.lucky > 0
	if lucky then
		data.lucky -= 1
	end
	session.punchAt = now + Config.Box.Cooldown
	session.wild[uid] = nil
	local reels, product = rollReels(if lucky then 6 else 3)
	local base = Rules.luck(data, os.time(), EventService.luck())
	local luck = base * product
	local sizes, mutations = Rules.chances(Config.Sizes, luck, Config.LuckCurve.size), Rules.chances(Config.Mutations, luck, Config.LuckCurve.mutation)
	DataService.settle(session) -- the last catch makes way for this one
	local results, kept = {}, {}
	for i = 1, count do
		local size, mutation = Rules.pick(sizes, random:NextNumber()), math.max(EventService.minMutation(), Rules.pick(mutations, random:NextNumber()))
		local owned, isNew = DataService.give(session, target.a, size, mutation)
		local oneIn = Rules.oneIn(target.a, size, mutation)
		results[i] = { a = target.a, s = size, m = mutation, oneIn = oneIn, isNew = isNew and i == 1, placed = owned.p ~= nil, income = Rules.income(data, owned) * Rules.cashMult(data, os.time()) }
		kept[results[i]] = owned
		data.stats.rarest = math.max(data.stats.rarest, oneIn)
	end
	table.sort(results, function(a, b)
		return a.oneIn > b.oneIn
	end)
	-- The best one comes home in your hands.
	local hand = kept[results[1]]
	hand.p, session.carry = nil, hand.u
	data.stats.punches += 1
	session.dirty = true
	PlotService.refresh(session)
	NetServer.send(session.player, "Caught", { u = uid, reels = reels, base = base, luck = luck, results = results, uid = hand.u })
	local best = results[1]
	if best.oneIn >= Config.Announce then
		-- Held back so the banner doesn't spoil the reveal for the one who caught it.
		task.delay(9, function()
			NetServer.sendAll("Fx", "caught", session.player.DisplayName, best.a, best.s, best.m, best.oneIn, session.player.UserId)
		end)
	end
	task.delay(1.5, function()
		if session.wild and Sessions.get(session.player) == session then
			populate(session)
		end
	end)
end

function BoxService.leave(session)
	session.wild = nil
	session.player:SetAttribute("Boxing", nil)
end

function BoxService.start()
	NetServer.on("Lane", { "boolean" }, 2, 4, function(session, enter)
		if not enter then
			return BoxService.leave(session)
		end
		local root = Sessions.root(session)
		if root and not session.training and not workspace:GetAttribute("Closed") and math.abs(root.Position.X) < Config.Lane.HalfWidth + 4 and math.abs(root.Position.Z - 6) < 26 then
			session.wild = nil
			session.player:SetAttribute("Boxing", true)
			populate(session)
		end
	end)
	NetServer.on("Punch", { "number", "boolean", "boolean" }, 1, 2, punch)
end

return BoxService
