--!nonstrict
-- Free gift, daily rewards, codes and what your animals earned while you were away.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Rules = require(Shared.Rules)
local Codes = require(script.Parent.Codes)
local DataService = require(script.Parent.DataService)
local Grants = require(script.Parent.Grants)
local NetServer = require(script.Parent.NetServer)
local RewardService = {}

local FULL = "Your bag of animals is full. Sell some first!"

function RewardService.welcome(session)
	local data = session.data
	if data.seen > 0 then
		local away = math.clamp(os.time() - data.seen, 0, Config.Offline.MaxHours * 3600)
		local earned = math.floor(Rules.totalIncome(data, 0) * away * Config.Offline.Rate)
		if away > 120 and earned > 0 then
			DataService.addCash(session, earned)
			while not session.ready and session.player.Parent do
				task.wait(0.5)
			end
			NetServer.send(session.player, "Fx", "offline", earned, away)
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
