--!strict
-- Shared maths. The menus show the same numbers the server uses.
local Animals = require(script.Parent.Animals)
local Config = require(script.Parent.Config)

export type Owned = { u: string, a: string, s: number, m: number, p: number?, l: boolean? }
export type Data = {
	cash: number, earned: number, power: number, crystals: number, lucky: number, glove: number, gloves: number, bag: number, slots: number, rebirths: number, best: number, play: number, seen: number, giftAt: number, offline: number,
	animals: { Owned }, index: { [string]: number }, boosts: { [string]: number }, passes: { [string]: boolean }, settings: { [string]: boolean }, daily: { day: number, count: number },
	codes: { [string]: boolean }, bought: { [string]: boolean }, receipts: { string }, stats: { [string]: number },
	week: { id: number, spent: number, claimed: { [string]: boolean } }, gifted: { [string]: boolean }, gifting: { [string]: any }, inbox: { any },
}

local Rules = {}

-- Weeks run from Monday to Sunday. Gives the number of the week and when it ends.
function Rules.week(now: number): (number, number)
	local id = (now // 86400 + 3) // 7
	return id, ((id + 1) * 7 - 3) * 86400
end

function Rules.zones(power: number): number
	local n = 1
	for i, zone in Config.Zones do
		if power >= zone.need then
			n = i
		end
	end
	return n
end

-- How far down the lane a punch reaches, in studs.
function Rules.range(power: number): number
	local n = Rules.zones(power)
	local low = Config.Zones[n].need
	local high = if n < #Config.Zones then Config.Zones[n + 1].need else Config.FullPower
	local t = math.clamp(math.log(1 + power - low) / math.log(1 + high - low), 0, 1)
	return Config.Lane.ZoneLength * (n - 1 + 0.55 + 0.43 * t)
end

function Rules.income(data: Data, owned: Owned): number
	local animal = Animals.ById[owned.a]
	local base = animal.base
	if animal.zone == 7 then
		base *= 4 * 14 ^ (math.clamp(data.best or 1, 1, 6) - 1)
	end
	return base * Config.Sizes[owned.s].mult * Config.Mutations[owned.m].mult
end

function Rules.boosted(data: Data, key: string, now: number): boolean
	return (data.boosts[key] or 0) > now
end

function Rules.cashMult(data: Data, now: number): number
	return (1 + data.rebirths * Config.Rebirth.Income) * (if data.passes.cash2 then 2 else 1) * (if data.passes.vip then 1.25 else 1) * (if Rules.boosted(data, "cash", now) then 2 else 1)
end

function Rules.totalIncome(data: Data, now: number): number
	local sum = 0
	for _, owned in data.animals do
		if owned.p then
			sum += Rules.income(data, owned)
		end
	end
	return sum * Rules.cashMult(data, now)
end

function Rules.sellValue(data: Data, owned: Owned): number
	return Rules.income(data, owned) * 25
end

function Rules.bagMult(level: number): number
	return 1 + (level - 1) * Config.Bag.Gain
end

function Rules.hit(data: Data, now: number, event: number): number
	return Config.Gloves[data.glove].power * Rules.bagMult(data.bag) * (if data.passes.power2 then 2 else 1) * (if Rules.boosted(data, "power", now) then 2 else 1) * event
end

-- How big an animal stands in the world. Rarer animals tower over the player, and size rolls grow them further.
function Rules.scale(id: string, size: number, tallest: number, natural: Vector3): number
	local k = Config.Rarities[Animals.ById[id].rarity].scale * Config.Sizes[size].scale
	return math.min(k, tallest / natural.Y, tallest * 1.5 / math.max(natural.X, natural.Z))
end

function Rules.discovered(data: Data): number
	local n = 0
	for _ in data.index do
		n += 1
	end
	return n
end

-- Everything except the reels.
function Rules.luck(data: Data, now: number, event: number): number
	local pass = (if data.passes.luck20 then 20 else 1) * (if data.passes.luck5 then 5 else 1) -- both together make x100
	return Config.Gloves[data.glove].luck * pass * (if Rules.boosted(data, "luck", now) then 2 else 1) * (1 + data.rebirths * Config.Rebirth.Luck) * (1 + Rules.discovered(data) * Config.IndexLuck) * event
end

function Rules.bagCost(level: number): number
	return math.floor(Config.Bag.Cost * Config.Bag.Growth ^ (level - 1))
end
function Rules.slots(data: Data): number
	return data.slots + (if data.passes.pen then Config.Pen.PassBonus else 0)
end
function Rules.slotCost(slots: number): number
	return math.floor(Config.Pen.Cost * Config.Pen.Growth ^ (slots - Config.Pen.Start))
end
function Rules.rebirthCost(count: number): number
	return Config.Rebirth.Cost * Config.Rebirth.Growth ^ count
end

-- Exact chance of landing on each tier at a given luck. The Odds screen prints these.
function Rules.chances(tiers: { any }, luck: number, curve: number): { number }
	local out, left = table.create(#tiers, 0), 1
	for i = #tiers, 2, -1 do
		local p = math.min(Config.LuckCurve.cap, luck ^ curve / tiers[i].base)
		out[i] = left * p
		left -= out[i]
	end
	out[1] = left
	return out
end

function Rules.pick(chances: { number }, roll: number): number
	for i = #chances, 2, -1 do
		if roll < chances[i] then
			return i
		end
		roll -= chances[i]
	end
	return 1
end

function Rules.oneIn(id: string, size: number, mutation: number): number
	return math.floor(Animals.ById[id].odds * Config.Sizes[size].base * Config.Mutations[mutation].base)
end

function Rules.catch(oneIn: number): number
	local best = 0
	for i, tier in Config.Catches do
		if oneIn >= tier.at then
			best = i
		end
	end
	return best
end

function Rules.title(owned: { a: string, s: number, m: number }): string
	local words = {}
	for _, word in { Config.Sizes[owned.s].name, Config.Mutations[owned.m].name, Animals.ById[owned.a].name } do
		if word ~= "" then
			table.insert(words, word)
		end
	end
	return table.concat(words, " ")
end

-- The bag you punch at this level: its place in Config.Bags.
function Rules.bagTier(level: number): number
	local tier = 1
	for i, bag in Config.Bags do
		if level >= bag.level then
			tier = i
		end
	end
	return tier
end

return Rules
