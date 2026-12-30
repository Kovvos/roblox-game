--!strict
-- Pure game rules, shared so the UI always shows exactly what the server will do.
local Config = require(script.Parent.Config)
local Eggs = require(script.Parent.Eggs)

export type OwnedEgg = { u: string, i: string, g: boolean?, s: number?, l: boolean?, h: number?, a: boolean? }
export type Data = {
	cash: number,
	earned: number,
	rebirths: number,
	shovel: number,
	zones: number,
	up: { [string]: number },
	eggs: { OwnedEgg },
	index: { [string]: number },
	stats: { [string]: number },
	claimed: { [string]: boolean },
	daily: { day: number, count: number },
	settings: { [string]: boolean },
	play: number,
	seen: number,
	speed: number,
	mill: number,
	trail: number,
	trails: number,
	boosts: { [string]: number },
	passes: { [string]: boolean },
	pets: { [string]: number },
	pet: string?,
	bestDash: number,
	receipts: { string },
}

local Rules = {}

function Rules.level(data: Data, key: string): number
	return data.up[key] or 0
end

function Rules.upgradeCost(upgrade: Config.Upgrade, level: number): number
	return math.floor(upgrade.base * upgrade.growth ^ level)
end

function Rules.upgradeText(key: string, level: number): string
	if key == "speed" then
		return string.format("%.1f digs/s", 1 / Rules.interval(level))
	elseif key == "luck" then
		return string.format("x%.1f", 1 + 0.1 * level)
	elseif key == "carry" then
		return `{Config.Carry.Base + level} eggs`
	elseif key == "boots" then
		return string.format("%.0f speed", Config.Move.Base + Config.Move.PerLevel * level)
	elseif key == "slots" then
		return `{Config.Eggs.BaseStands + level} stands`
	end
	return `{Config.Steal.ShieldBase + Config.Steal.ShieldPerLevel * level}s`
end

function Rules.interval(level: number): number
	return Config.Dig.Interval * 0.95 ^ level
end

function Rules.boosted(data: Data, key: string): boolean
	return (data.boosts[key] or 0) > os.time()
end

function Rules.luck(data: Data): number
	return (if Rules.boosted(data, "luck") then Config.PotionLuck else 1) * (1 + 0.1 * Rules.level(data, "luck")) * (1 + Config.Rebirth.Luck * data.rebirths)
end

function Rules.capacity(data: Data): number
	return Config.Carry.Base + Rules.level(data, "carry") + (if data.passes.bag then 5 else 0)
end

function Rules.stands(data: Data): number
	return Config.Eggs.BaseStands + Rules.level(data, "slots")
end

function Rules.walkSpeed(data: Data): number
	local trained = math.min(Config.Move.TrainingCap, Config.Move.Training * math.log10(1 + data.speed / 20))
	return Config.Move.Base + Config.Move.PerLevel * Rules.level(data, "boots") + trained + (if Rules.boosted(data, "speed") then Config.PotionSpeed else 0)
end

function Rules.trainRate(data: Data): number
	local trail = Config.Trails[data.trail]
	return Config.Treadmills[data.mill].rate
		* (if trail then trail.mult else 1)
		* (if data.passes.speed2 then 2 else 1)
		* (if Rules.boosted(data, "train") then 2 else 1)
end

function Rules.power(data: Data): number
	return Config.Shovels[data.shovel].power * (if Rules.boosted(data, "dig") then 2 else 1)
end

function Rules.locks(data: Data): number
	return Config.Steal.MaxLocks + (if data.passes.vip then 1 else 0)
end

function Rules.hatchTime(data: Data, id: string): number
	return Config.Hatch.Seconds[Eggs.get(id).rarity] * (if data.passes.hatch2 then 0.5 else 1)
end

-- The animal following you earns extra coins from digging.
function Rules.petBonus(data: Data): number
	for _, egg in data.eggs do
		if egg.u == data.pet then
			return 1 + Config.Hatch.PetCoins * Eggs.get(egg.i).rarity
		end
	end
	return 1
end

function Rules.medal(seconds: number): number?
	for i, medal in Config.Dash.Medals do
		if seconds <= medal.time then
			return i
		end
	end
	return nil
end

function Rules.shieldTime(data: Data): number
	return Config.Steal.ShieldBase + Config.Steal.ShieldPerLevel * Rules.level(data, "shield")
end

function Rules.rebirthCost(rebirths: number): number
	return Config.Rebirth.Base * Config.Rebirth.Growth ^ rebirths
end

function Rules.eggIncome(id: string, golden: boolean?, hatched: boolean?): number
	local egg = Eggs.get(id)
	local zone = Config.Zones[egg.zone]
	if not zone then
		return 0
	end
	return Config.Rarities[egg.rarity].income * zone.incomeMult * (if golden then Config.Dig.GoldenMult else 1) * (if hatched == false then Config.Hatch.UnhatchedIncome else 1)
end

function Rules.ownedIncome(egg: OwnedEgg): number
	return Rules.eggIncome(egg.i, egg.g, egg.a == true)
end

function Rules.sellValue(id: string, golden: boolean?): number
	return Rules.eggIncome(id, golden) * Config.Eggs.SellSeconds
end

function Rules.indexCount(data: Data): (number, number)
	local found, pages = 0, 0
	for zone = 1, #Config.Zones do
		local here = 0
		for rarity = 1, #Config.Rarities do
			if data.index[Eggs.idFor(zone, rarity)] then
				here += 1
			end
		end
		found += here
		if here == #Config.Rarities then
			pages += 1
		end
	end
	return found, pages
end

function Rules.multiplier(data: Data): number
	local found, pages = Rules.indexCount(data)
	local index = 1 + Config.IndexBonus.PerEgg * found + Config.IndexBonus.PerPage * pages
	return (1 + Config.Rebirth.Income * data.rebirths) * index
		* (if data.passes.cash2 then 2 else 1)
		* (if data.passes.vip then 1.1 else 1)
		* (if Rules.boosted(data, "cash") then 2 else 1)
end

function Rules.income(data: Data): number
	local total = 0
	for _, egg in data.eggs do
		if egg.s then
			total += Rules.ownedIncome(egg)
		end
	end
	return total * Rules.multiplier(data)
end

function Rules.weights(luck: number, minRarity: number?): { number }
	local out = {}
	for i, rarity in Config.Rarities do
		if i < (minRarity or 1) then
			out[i] = 0
		else
			out[i] = rarity.weight * (if i >= 3 then luck else 1)
		end
	end
	return out
end

function Rules.chance(luck: number, rarity: number): number
	local weights = Rules.weights(luck)
	local total = 0
	for _, w in weights do
		total += w
	end
	return weights[rarity] / total
end

function Rules.rollRarity(unit: number, luck: number, minRarity: number?): number
	local weights = Rules.weights(luck, minRarity)
	local total = 0
	for _, w in weights do
		total += w
	end
	local at = unit * total
	for i, w in weights do
		at -= w
		if w > 0 and at < 0 then
			return i
		end
	end
	return minRarity or 1
end

function Rules.reward(data: Data, minutes: number, floor: number): number
	return math.floor(math.max(floor, Rules.income(data) * 60 * minutes))
end

function Rules.achievementProgress(data: Data, stat: string): number
	if stat == "index" then
		return (Rules.indexCount(data))
	elseif stat == "rebirths" then
		return data.rebirths
	elseif stat == "speed" then
		return math.floor(data.speed)
	elseif stat == "pets" then
		local count = 0
		for _ in data.pets do
			count += 1
		end
		return count
	end
	return data.stats[stat] or 0
end

function Rules.today(now: number): number
	return now // 86400
end

return Rules
