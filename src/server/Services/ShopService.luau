--!nonstrict
-- Everything bought with cash or crystals, and managing the animals you own.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Rules = require(Shared.Rules)
local DataService = require(script.Parent.DataService)
local Grants = require(script.Parent.Grants)
local NetServer = require(script.Parent.NetServer)
local PlotService = require(script.Parent.PlotService)
local ShopService = {}

function ShopService.buy(session, key: string)
	local data = session.data
	if key == "bag" and data.bag < Config.Bag.MaxLevel then
		if DataService.spend(session, Rules.bagCost(data.bag)) then
			data.bag += 1
			PlotService.refresh(session)
			NetServer.send(session.player, "Fx", "bag", data.bag)
		end
	elseif key == "slots" and data.slots < Config.Pen.Max then
		if DataService.spend(session, Rules.slotCost(data.slots)) then
			data.slots += 1
			local slot = DataService.freeSlot(session)
			for _, owned in data.animals do -- fill the new spot right away
				if slot and not owned.p then
					owned.p, slot = slot, nil
				end
			end
			NetServer.send(session.player, "Fx", "upgrade", `{Rules.slots(data)} PEN SPOTS`)
		end
	elseif key == "glove" and data.gloves < #Config.Gloves then
		if DataService.spend(session, Config.Gloves[data.gloves + 1].cost) then
			data.gloves += 1
			data.glove = data.gloves
			NetServer.send(session.player, "Fx", "glove", data.gloves)
		end
	else
		return
	end
	session.dirty = true
	PlotService.refresh(session)
end

local function byIncome(data)
	local list = table.clone(data.animals)
	table.sort(list, function(a, b)
		local x, y = Rules.income(data, a), Rules.income(data, b)
		return if x == y then a.u < b.u else x > y
	end)
	return list
end

function ShopService.start()
	NetServer.on("Buy", { "string" }, 6, 8, ShopService.buy)
	NetServer.on("Glove", { "number" }, 4, 6, function(session, tier)
		if tier % 1 == 0 and tier >= 1 and tier <= session.data.gloves then
			session.data.glove = tier
			session.dirty = true
		end
	end)
	-- Holding one of your animals over your head, or putting it away with "".
	NetServer.on("Hold", { "string" }, 5, 8, function(session, uid)
		local owned = DataService.find(session, uid)
		session.player:SetAttribute("Hold", if owned then `{owned.a}:{owned.m}` else "")
	end)
	NetServer.on("Pet", { "string", "string" }, 6, 10, function(session, action, uid)
		local owned, at = DataService.find(session, uid)
		if not owned then
			return
		end
		if action == "place" then
			if owned.p then
				owned.p = nil
			else
				owned.p = DataService.freeSlot(session)
				if not owned.p then
					NetServer.toast(session.player, "Your pen is full. Take one out first.", "bad")
				end
			end
		elseif action == "lock" then
			owned.l = if owned.l then nil else true
		elseif action == "sell" and not owned.l then
			local value = Rules.sellValue(session.data, owned)
			table.remove(session.data.animals, at)
			DataService.addCash(session, value)
			NetServer.send(session.player, "Fx", "sold", value, 1)
		end
		session.dirty = true
		PlotService.refresh(session)
	end)
	NetServer.on("Bulk", { "string" }, 2, 3, function(session, action)
		local data = session.data
		if action == "best" then
			for i, owned in byIncome(data) do
				owned.p = if i <= Rules.slots(data) then i else nil
			end
		elseif action == "sell" then
			local total, count = 0, 0
			for i = #data.animals, 1, -1 do
				local owned = data.animals[i]
				if not owned.p and not owned.l and owned.u ~= session.carry then
					total += Rules.sellValue(data, owned)
					count += 1
					table.remove(data.animals, i)
				end
			end
			if count > 0 then
				DataService.addCash(session, total)
				NetServer.send(session.player, "Fx", "sold", total, count)
			else
				NetServer.toast(session.player, "Nothing to sell. Animals in your pen are safe.", "info")
			end
		end
		session.dirty = true
		PlotService.refresh(session)
	end)
	NetServer.on("Rebirth", {}, 1, 2, function(session)
		local data = session.data
		local cost = Rules.rebirthCost(data.rebirths)
		if data.cash < cost then
			return NetServer.toast(session.player, `You need {Format.cash(cost - data.cash)} more`, "bad")
		end
		data.cash, data.power, data.bag = 0, 0, 1
		data.rebirths += 1
		session.wild = nil
		session.dirty = true
		PlotService.refresh(session)
		NetServer.send(session.player, "Fx", "rebirth", data.rebirths)
	end)
	NetServer.on("Potion", { "string" }, 3, 4, function(session, key)
		local data = session.data
		for _, potion in Config.Potions do
			if potion.key ~= key then
				continue
			end
			if data.crystals < potion.cost then
				return NetServer.toast(session.player, `You need {potion.cost - data.crystals} more crystals. Win them in the Frost Cavern!`, "bad")
			end
			if key == "crate" and not Grants.crates(session, 1) then
				return NetServer.toast(session.player, "Your bag of animals is full. Sell some first!", "bad")
			end
			data.crystals -= potion.cost
			if key == "punch" then
				data.lucky += 1
			elseif potion.seconds then
				data.boosts[key] = math.max(os.time(), data.boosts[key] or 0) + potion.seconds
			end
			session.dirty = true
			PlotService.refresh(session)
			NetServer.send(session.player, "Fx", "upgrade", string.upper(potion.name))
		end
	end)
	NetServer.on("Setting", { "string", "boolean" }, 4, 6, function(session, key, on)
		if session.data.settings[key] ~= nil then
			session.data.settings[key] = on
			session.dirty = true
		end
	end)
end

return ShopService
