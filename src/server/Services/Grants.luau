--!nonstrict
-- One place that hands out rewards, used by gifts, codes, daily rewards, potions and the store.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Rules = require(Shared.Rules)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.NetServer)
local PlotService = require(script.Parent.PlotService)
local Grants = {}
local random = Random.new()

-- Minutes of the player's own income or training, so rewards never go stale.
function Grants.cashFor(session, minutes: number): number
	return math.floor(math.max(Rules.totalIncome(session.data, os.time()), 5 * 14 ^ (session.data.best - 1)) * minutes * 60)
end
function Grants.powerFor(session, minutes: number): number
	return math.floor(Rules.hit(session.data, 0, 1) * minutes * 60 / Config.Train.AutoEvery)
end

function Grants.power(session, amount: number)
	local data = session.data
	data.power += amount
	local zone = Rules.zones(data.power)
	if zone > data.best then
		data.best = zone
		session.dirty = true
		NetServer.send(session.player, "Fx", "zone", zone)
	end
end

function Grants.crates(session, count: number): boolean
	if DataService.full(session, count) then
		return false
	end
	local won = {}
	for i = 1, count do
		local roll, id = random:NextNumber(0, 100), Config.Crate.list[1].id
		for _, item in Config.Crate.list do
			if roll < item.chance then
				id = item.id
				break
			end
			roll -= item.chance
		end
		local owned, isNew = DataService.give(session, id, 1, 1)
		won[i] = { a = id, s = 1, m = 1, isNew = isNew, income = Rules.income(session.data, owned) * Rules.cashMult(session.data, os.time()) }
	end
	PlotService.refresh(session)
	NetServer.send(session.player, "Fx", "crate", won)
	return true
end

-- Returns a short description, or nil when there's no room for the animals.
function Grants.give(session, reward): string?
	local data, words = session.data, {}
	if reward.crate and not Grants.crates(session, reward.crate) then
		return nil
	end
	if reward.crate then
		table.insert(words, `{reward.crate} Snowglobe Crate{if reward.crate > 1 then "s" else ""}`)
	end
	if reward.cash then
		local amount = Grants.cashFor(session, reward.cash)
		DataService.addCash(session, amount)
		table.insert(words, "+" .. Format.cash(amount))
	end
	if reward.power then
		local amount = Grants.powerFor(session, reward.power)
		Grants.power(session, amount)
		table.insert(words, `+{Format.number(amount)} Power`)
	end
	if reward.lucky then
		data.lucky += reward.lucky
		table.insert(words, `+{reward.lucky} Lucky Punch{if reward.lucky > 1 then "es" else ""}`)
	end
	if reward.crystals then
		data.crystals += reward.crystals
		table.insert(words, `+{reward.crystals} Crystals`)
	end
	session.dirty = true
	return table.concat(words, "  ")
end

return Grants
