--!strict
-- Starts everything in order, then runs the shared loops.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Rules = require(Shared.Rules)

Players.CharacterAutoLoads = false

local Services = script.Parent:WaitForChild("Services")
local Sessions = require(Services.Sessions)
local NetServer = require(Services.NetServer)
local MapBuilder = require(Services.MapBuilder)
local DataService = require(Services.DataService)
local BaseService = require(Services.BaseService)
local CarryService = require(Services.CarryService)
local DigService = require(Services.DigService)
local StealService = require(Services.StealService)
local LairService = require(Services.LairService)
local TrainService = require(Services.TrainService)
local StoreService = require(Services.StoreService)
local ModelLoader = require(Services.ModelLoader)
local ShopService = require(Services.ShopService)
local GearService = require(Services.GearService)
local RewardService = require(Services.RewardService)
local LeaderboardService = require(Services.LeaderboardService)
local SecurityService = require(Services.SecurityService)

ModelLoader.start()
local map = MapBuilder.build()
BaseService.build(map)
DigService.build(map)
StealService.start()
LairService.start()
TrainService.start(map)
StoreService.start()
ShopService.start()
RewardService.start()
LeaderboardService.start(map)
NetServer.on("Dig", { "number" }, 20, 20, DigService.swing)
NetServer.on("Ready", {}, 1, 3, function(session)
	session.ready = true
	session.dirty = true
end)

local function onCharacter(session: Sessions.Session, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not humanoid or not root or not session.base then
		return
	end
	-- Wait for the engine's own spawn placement before moving the player home.
	task.wait()
	SecurityService.exempt(session, 4)
	session.training = false
	session.dash = nil
	session.player:SetAttribute("Training", nil)
	session.player:SetAttribute("DashPoint", nil)
	character:PivotTo(BaseService.spawnCFrame(session.base))
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 8.5
	GearService.equip(session)
	CarryService.redraw(session)
	humanoid.Died:Once(function()
		CarryService.loseSpecial(session, "You were knocked out.")
		task.wait(3)
		if session.player.Parent == Players and Sessions.get(session.player) == session then
			session.player:LoadCharacterAsync()
		end
	end)
end

local function onPlayer(player: Player)
	local session = DataService.load(player)
	if not session then
		return
	end
	-- A base frees up a moment after someone leaves, so allow a short wait.
	local tries = 0
	while not BaseService.assign(session) do
		tries += 1
		if tries > 20 or player.Parent ~= Players then
			player:Kick("This server is full. Please rejoin.")
			return
		end
		task.wait(0.5)
	end
	session.protectedUntil = os.clock() + math.max(45, Config.Steal.NewPlayerSeconds - session.data.play)
	player.CharacterAdded:Connect(function(character)
		onCharacter(session, character)
	end)
	DataService.publish(session)
	player:LoadCharacterAsync()
	StoreService.checkPasses(session)
	RewardService.welcome(session)
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

Players.PlayerRemoving:Connect(function(player)
	local session = Sessions.get(player)
	DigService.forget(player)
	if session then
		StealService.leaving(session)
		CarryService.bankDug(session)
		BaseService.release(session)
		DataService.unload(session)
	end
end)

-- Fast loop: movement checks, drop-offs, shields.
task.spawn(function()
	while true do
		local dt = task.wait(0.25)
		for _, session in Sessions.all() do
			local root = Sessions.root(session)
			if root and SecurityService.step(session, root, dt) then
				CarryService.step(session, root.Position)
			end
			TrainService.step(session, if root then root.Position else nil, dt)
			StealService.step(session)
			DataService.publish(session)
		end
	end
end)

-- Slow loop: income, hatching, tile refills, events.
task.spawn(function()
	local rushAt = os.clock() + Config.Dig.RushEvery / 2
	local nextIsStorm = false
	workspace:SetAttribute("RushAt", workspace:GetServerTimeNow() + Config.Dig.RushEvery / 2)
	while true do
		local dt = task.wait(1)
		for _, session in Sessions.all() do
			DataService.addCash(session, Rules.income(session.data) * dt)
			session.data.play += dt
			StoreService.hatch(session)
			CarryService.applySpeed(session)
		end
		DigService.step()
		-- Events take turns: Egg Rush doubles finds, Golden Storm gilds them.
		local now = os.clock()
		if now >= rushAt then
			local running = workspace:GetAttribute("Rush") == true or workspace:GetAttribute("Storm") == true
			local length = if running then Config.Dig.RushEvery / 2 else Config.Dig.RushLength
			rushAt = now + length
			if running then
				workspace:SetAttribute("Rush", nil)
				workspace:SetAttribute("Storm", nil)
				nextIsStorm = not nextIsStorm
			elseif nextIsStorm then
				workspace:SetAttribute("Storm", true)
				NetServer.sendAll("Fx", "announce", "Golden Storm! 1 in 4 eggs turns golden for 60 seconds.", 8)
			else
				workspace:SetAttribute("Rush", true)
				NetServer.sendAll("Fx", "announce", "Egg Rush! Twice as many eggs for 60 seconds.", 5)
			end
			workspace:SetAttribute("NextStorm", nextIsStorm)
			workspace:SetAttribute("RushAt", workspace:GetServerTimeNow() + length)
		end
	end
end)
