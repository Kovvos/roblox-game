--!strict
-- Everything cash buys, plus egg management and rebirth.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Rules = require(Shared.Rules)
local BaseService = require(script.Parent.BaseService)
local CarryService = require(script.Parent.CarryService)
local DataService = require(script.Parent.DataService)
local GearService = require(script.Parent.GearService)
local NetServer = require(script.Parent.NetServer)
local Sessions = require(script.Parent.Sessions)

type Session = Sessions.Session
local ShopService = {}

local function pay(session: Session, cost: number): boolean
	if DataService.spend(session, cost) then
		return true
	end
	NetServer.toast(session.player, `You need {Format.cash(cost - session.data.cash)} more.`, "warn")
	return false
end

function ShopService.buy(session: Session, what: string)
	local data = session.data
	if what == "shovel" then
		local nextShovel = Config.Shovels[data.shovel + 1]
		if nextShovel and pay(session, nextShovel.cost) then
			data.shovel += 1
			GearService.equip(session)
			NetServer.sendAll("Fx", "upgrade", session.player.UserId, nextShovel.name)
		end
	elseif what == "zone" then
		local nextZone = Config.Zones[data.zones + 1]
		if nextZone and pay(session, nextZone.cost) then
			data.zones += 1
			NetServer.sendAll("Fx", "zone", session.player.UserId, data.zones)
		end
	else
		for _, upgrade in Config.Upgrades do
			if upgrade.key == what then
				local level = Rules.level(data, what)
				if level < upgrade.max and pay(session, Rules.upgradeCost(upgrade, level)) then
					data.up[what] = level + 1
					CarryService.applySpeed(session)
					if what == "slots" then
						local stand = DataService.freeStand(session)
						for _, egg in data.eggs do
							if stand and not egg.s then
								egg.s = stand
								break
							end
						end
						BaseService.refresh(session)
					end
					NetServer.sendAll("Fx", "upgrade", session.player.UserId, `{upgrade.name} {level + 1}`)
				end
				return
			end
		end
	end
end

local function eggAction(session: Session, action: string, uid: string)
	local egg, at = DataService.findEgg(session, uid)
	if not egg or session.missing[uid] then
		return
	end
	if action == "sell" then
		if egg.l then
			NetServer.toast(session.player, "Unlock it before selling.", "warn")
			return
		end
		local value = Rules.sellValue(egg.i, egg.g) * Rules.multiplier(session.data)
		table.remove(session.data.eggs, at)
		DataService.addCash(session, value)
		NetServer.toast(session.player, `Sold for {Format.cash(value)}`, "good")
	elseif action == "place" then
		local stand = DataService.freeStand(session)
		if egg.s then
			return
		elseif not stand then
			NetServer.toast(session.player, "Every stand is taken. Store an egg first.", "warn")
			return
		end
		egg.s = stand
	elseif action == "store" then
		if DataService.stored(session) >= Config.Eggs.StorageCap then
			NetServer.toast(session.player, "Storage is full.", "warn")
			return
		end
		egg.s = nil
	elseif action == "lock" then
		if not egg.l then
			local locks = 0
			for _, other in session.data.eggs do
				if other.l then
					locks += 1
				end
			end
			if locks >= Config.Steal.MaxLocks then
				NetServer.toast(session.player, `You can lock {Config.Steal.MaxLocks} eggs at a time.`, "warn")
				return
			end
		end
		egg.l = if egg.l then nil else true
	else
		return
	end
	session.dirty = true
	BaseService.refresh(session)
end

local function bulk(session: Session, action: string)
	local data = session.data
	if action == "best" then
		-- Eggs a thief is holding keep their stand until the chase is over.
		local taken: { [number]: boolean }, movable: { Rules.OwnedEgg } = {}, {}
		for _, egg in data.eggs do
			if session.missing[egg.u] and egg.s then
				taken[egg.s] = true
			else
				egg.s = nil
				table.insert(movable, egg)
			end
		end
		table.sort(movable, function(a: Rules.OwnedEgg, b: Rules.OwnedEgg): boolean
			local x, y = Rules.eggIncome(a.i, a.g), Rules.eggIncome(b.i, b.g)
			return if x == y then a.u < b.u else x > y
		end)
		local n = 1
		for stand = 1, Rules.stands(data) do
			if not taken[stand] and movable[n] then
				movable[n].s = stand
				n += 1
			end
		end
	elseif action == "sellStored" then
		local total, count = 0, 0
		for i = #data.eggs, 1, -1 do
			local egg = data.eggs[i]
			if not egg.s and not egg.l and not session.missing[egg.u] then
				total += Rules.sellValue(egg.i, egg.g)
				count += 1
				table.remove(data.eggs, i)
			end
		end
		if count == 0 then
			return
		end
		total *= Rules.multiplier(data)
		DataService.addCash(session, total)
		NetServer.toast(session.player, `Sold {count} eggs for {Format.cash(total)}`, "good")
	else
		return
	end
	session.dirty = true
	BaseService.refresh(session)
end

local function rebirth(session: Session)
	local data = session.data
	local cost = Rules.rebirthCost(data.rebirths)
	if data.cash < cost then
		NetServer.toast(session.player, `You need {Format.cash(cost - data.cash)} more.`, "warn")
		return
	end
	data.cash = 0
	data.shovel = 1
	data.rebirths += 1
	for _, upgrade in Config.Upgrades do
		if upgrade.resets then
			data.up[upgrade.key] = nil
		end
	end
	session.dirty = true
	GearService.equip(session)
	CarryService.applySpeed(session)
	BaseService.refresh(session)
	DataService.saveSoon(session)
	NetServer.sendAll("Fx", "rebirth", session.player.UserId, data.rebirths)
end

function ShopService.start()
	NetServer.on("Buy", { "string" }, 8, 10, ShopService.buy)
	NetServer.on("Egg", { "string", "string" }, 8, 10, eggAction)
	NetServer.on("Bulk", { "string" }, 2, 3, bulk)
	NetServer.on("Rebirth", {}, 1, 1, rebirth)
end

return ShopService
