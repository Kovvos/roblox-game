--!nonstrict
-- Starts everything in order, then runs the shared loops.
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Rules = require(Shared.Rules)
Players.CharacterAutoLoads = false

local Services = script.Parent:WaitForChild("Services")
local Sessions = require(Services.Sessions)
local NetServer = require(Services.NetServer)
local ModelLoader = require(Services.ModelLoader)
local MapBuilder = require(Services.MapBuilder)
local DataService = require(Services.DataService)
local PlotService = require(Services.PlotService)
local EventService = require(Services.EventService)
local NightService = require(Services.NightService)
local GuardService = require(Services.GuardService)
local BoxService = require(Services.BoxService)
local TrainService = require(Services.TrainService)
local RaidService = require(Services.RaidService)
local ShopService = require(Services.ShopService)
local StoreService = require(Services.StoreService)
local RewardService = require(Services.RewardService)
local LeaderboardService = require(Services.LeaderboardService)

-- Saves start loading the moment somebody arrives, while the map is still going up.
local built = false

local function onCharacter(session, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not root or not session.plot then
		return
	end
	task.wait() -- let the engine finish its own spawn placement first
	TrainService.stop(session)
	BoxService.leave(session)
	RaidService.leave(session)
	character:PivotTo(session.plot.spawn)
	GuardService.moved(session)
	GuardService.character(character)
	humanoid.WalkSpeed = 32
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 8.5
	humanoid.Died:Once(function()
		task.wait(2)
		if session.player.Parent == Players and Sessions.get(session.player) == session then
			session.player:LoadCharacterAsync()
		end
	end)
end

-- Roblox may let more people in than there are pens. Everyone extra goes on together to a second server.
local spare = nil
local function overflow(player)
	local ok = pcall(function()
		spare = spare or TeleportService:ReserveServerAsync(game.PlaceId)
		local options = Instance.new("TeleportOptions")
		options.ReservedServerAccessCode = spare
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
	task.delay(if ok then 20 else 0, function()
		if player.Parent == Players then
			player:Kick("All four pens here are taken. Please join again!")
		end
	end)
end

local function onPlayer(player)
	local session = DataService.load(player)
	if not session then
		return
	end
	while not built do
		task.wait()
	end
	local tries = 0
	while not PlotService.assign(session) do
		tries += 1
		if tries > 4 or player.Parent ~= Players then -- all four pens are taken
			overflow(player)
			return
		end
		task.wait(0.5)
	end
	player.CharacterAdded:Connect(function(character)
		onCharacter(session, character)
	end)
	DataService.publish(session)
	player:LoadCharacterAsync()
	StoreService.join(session)
	RewardService.welcome(session)
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	local session = Sessions.get(player)
	if session then
		RaidService.leave(session)
		PlotService.release(session)
		DataService.unload(session)
	end
end)

ModelLoader.start()
local map, plots = MapBuilder.build()
PlotService.start(plots)
PlotService.prompts(ShopService.buy)
GuardService.start()
EventService.start()
NightService.start()
BoxService.start()
TrainService.start()
RaidService.start(map)
ShopService.start()
StoreService.start()
RewardService.start()
LeaderboardService.start(map)
NetServer.on("Ready", {}, 1, 3, function(session)
	session.ready, session.dirty = true, true
end)
built = true

task.spawn(function()
	local second = 0
	while true do
		local dt = task.wait(0.25)
		second += dt
		for _, session in Sessions.all() do
			TrainService.step(session, dt)
			RewardService.collect(session)
			if second >= 1 then
				DataService.addCash(session, Rules.totalIncome(session.data, os.time()) * second)
				session.data.play += second
			end
			DataService.publish(session)
		end
		if second >= 1 then
			second = 0
		end
	end
end)
