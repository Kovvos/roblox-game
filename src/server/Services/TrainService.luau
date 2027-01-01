--!nonstrict
-- Punching the bag. The server counts every hit; the client only asks to swing.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Rules = require(Shared.Rules)
local EventService = require(script.Parent.EventService)
local NightService = require(script.Parent.NightService)
local Grants = require(script.Parent.Grants)
local NetServer = require(script.Parent.NetServer)
local Sessions = require(script.Parent.Sessions)
local TrainService = {}

function TrainService.stop(session)
	session.training = false
	session.player:SetAttribute("Training", nil)
end

function TrainService.step(session, dt: number)
	if not session.training then
		return
	end
	local root = Sessions.root(session)
	if not root or not session.plot or (root.Position - session.plot.train).Magnitude > Config.Train.Radius then
		return TrainService.stop(session)
	end
	session.trainAt += dt
	local hits = session.taps
	session.taps = 0
	while session.trainAt >= Config.Train.AutoEvery do
		session.trainAt -= Config.Train.AutoEvery
		hits += 1
	end
	if hits > 0 then
		local gain = Rules.hit(session.data, os.time(), EventService.power() * NightService.power()) * hits
		Grants.power(session, gain)
		NetServer.send(session.player, "Fx", "hit", gain, hits)
	end
end

function TrainService.start()
	NetServer.on("Train", { "boolean" }, 4, 6, function(session, on)
		if not on then
			return TrainService.stop(session)
		end
		local root = Sessions.root(session)
		if root and session.plot and not session.wild and (root.Position - session.plot.train).Magnitude < Config.Train.Radius then
			session.training, session.trainAt, session.taps = true, 0, 0
			session.player:SetAttribute("Training", true)
		end
	end)
	NetServer.on("Tap", {}, Config.Train.TapsPerSecond, 2, function(session)
		if session.training then
			session.taps += 1
		end
	end)
end

return TrainService
