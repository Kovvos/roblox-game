--!nonstrict
-- Free gift, daily rewards, codes and what your animals earned while you were away.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Rules = require(Shared.Rules)
local Codes = require(script.Parent.Codes)
local DataService = require(script.Parent.DataService)
local Grants = require(script.Parent.Grants)
local NetServer = require(script.Parent.NetServer)
local PlotService = require(script.Parent.PlotService)
local RewardService = {}

local FULL = "Your bag of animals is full. Sell some first!"

-- What the animals earned while you were away waits above your pen. It is saved, so leaving early never loses it.
function RewardService.welcome(session)
	local data = session.data
	if data.seen > 0 then
		local away = math.clamp(os.time() - data.seen, 0, Config.Offline.MaxHours * 3600)
		local earned = math.floor(Rules.totalIncome(data, 0) * away * Config.Offline.Rate)
		if away > 120 and earned > 0 then
			data.offline += earned
		end
		data.seen = os.time() -- the same hours are never counted twice
	end
	PlotService.offline(session.plot, data.offline)
end

-- Walking into your own pen collects it.
function RewardService.collect(session)
	local amount, plot = session.data.offline, session.plot
	local carried = DataService.carried(session)
	if not plot or (amount <= 0 and not carried) then
		return
	end
	local root = session.player.Character and session.player.Character:FindFirstChild("HumanoidRootPart")
	local at = root and plot.cf:PointToObjectSpace(root.Position)
	if at and math.abs(at.X) < Config.PenSize.Width / 2 - 2 and math.abs(at.Z) < Config.PenSize.Depth / 2 - 1 and math.abs(at.Y) < 40 then
		if carried then
			local owned, fits = DataService.settle(session)
			PlotService.refresh(session)
			NetServer.send(session.player, "Fx", "placed", owned.a, owned.s, owned.m, fits)
		end
		if amount > 0 then
			session.data.offline = 0
			DataService.addCash(session, amount)
			PlotService.offline(plot, 0)
			NetServer.send(session.player, "Fx", "offline", amount, plot.cf.Position)
		end
	end
end

function RewardService.start()
	NetServer.on("Claim", { "string" }, 2, 3, function(session, key)
		local data = session.data
		if key == "gift" and os.time() >= data.giftAt then
			data.giftAt = os.time() + Config.Gift.Every
			NetServer.send(session.player, "Fx", "reward", "FREE GIFT", Grants.give(session, { cash = 4, power = 4, crystals = 1 }))
		elseif key == "daily" then
			local today = os.time() // 86400
			if data.daily.day >= today then
				return
			end
			local day = if data.daily.day == today - 1 then data.daily.count % #Config.Daily + 1 else 1
			local got = Grants.give(session, Config.Daily[day])
			if not got then
				return NetServer.toast(session.player, FULL, "bad")
			end
			data.daily.day, data.daily.count = today, day
			session.dirty = true
			NetServer.send(session.player, "Fx", "reward", `DAY {day}`, got)
		end
	end)
	NetServer.on("Code", { "string" }, 1, 3, function(session, typed)
		local code = string.upper(string.gsub(typed, "%s", ""))
		local reward = Codes[code]
		if not reward then
			return NetServer.toast(session.player, "That code doesn't work", "bad")
		elseif session.data.codes[code] then
			return NetServer.toast(session.player, "You already used that code", "bad")
		end
		local got = Grants.give(session, reward)
		if not got then
			return NetServer.toast(session.player, FULL, "bad")
		end
		session.data.codes[code] = true
		NetServer.send(session.player, "Fx", "reward", code, got)
	end)
end

return RewardService
