--!strict
-- Daily gifts, achievements, settings, offline earnings.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Eggs = require(Shared.Eggs)
local Format = require(Shared.Format)
local Rules = require(Shared.Rules)
local BaseService = require(script.Parent.BaseService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.NetServer)
local Sessions = require(script.Parent.Sessions)

local RewardService = {}

local function claimDaily(session: Sessions.Session)
	local data = session.data
	local today = Rules.today(os.time())
	if data.daily.day >= today then
		return
	end
	local reward = Config.Daily[data.daily.count % #Config.Daily + 1]
	data.daily.day = today
	data.daily.count += 1
	if reward.eggRarity then
		local id = Eggs.idFor(data.zones, reward.eggRarity)
		DataService.grantEgg(session, id, false)
		BaseService.refresh(session)
		NetServer.send(session.player, "Fx", "gift", id)
	else
		local cash = Rules.reward(data, reward.minutes, reward.floor)
		DataService.addCash(session, cash)
		NetServer.send(session.player, "Fx", "gift", nil, cash)
	end
	session.dirty = true
	DataService.saveSoon(session)
end

local function claimAchievement(session: Sessions.Session, id: string)
	local data = session.data
	for _, goal in Config.Achievements do
		if goal.id == id then
			if not data.claimed[id] and Rules.achievementProgress(data, goal.stat) >= goal.goal then
				data.claimed[id] = true
				local cash = Rules.reward(data, goal.minutes, goal.floor)
				DataService.addCash(session, cash)
				session.dirty = true
				NetServer.send(session.player, "Fx", "gift", nil, cash)
			end
			return
		end
	end
end

function RewardService.start()
	NetServer.on("Claim", { "string" }, 3, 5, function(session, id)
		if id == "daily" then
			claimDaily(session)
		else
			claimAchievement(session, id)
		end
	end)
	NetServer.on("Setting", { "string", "boolean" }, 4, 6, function(session, key, value)
		if session.data.settings[key] ~= nil then
			session.data.settings[key] = value
			session.dirty = true
		end
	end)
end

function RewardService.welcome(session: Sessions.Session)
	local data = session.data
	if data.seen == 0 then
		return
	end
	local away = math.clamp(os.time() - data.seen, 0, Config.Offline.CapHours * 3600)
	-- Animals hatch while you are away too.
	local hatched = #DataService.hatchReady(session)
	if hatched > 0 then
		NetServer.toast(session.player, `{hatched} {if hatched == 1 then "egg" else "eggs"} hatched while you were away!`, "good")
		BaseService.refresh(session)
	end
	local cash = math.floor(Rules.income(data) * away * Config.Offline.Rate)
	if away > 60 and cash > 0 then
		DataService.addCash(session, cash)
		NetServer.toast(session.player, `Your eggs earned {Format.cash(cash)} while you were away.`, "good")
	end
end

return RewardService
