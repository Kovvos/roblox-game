--!strict
-- Living things, drawn on each player's own screen so they move smoothly: guardians and pets,
-- plus everything on display and every egg being carried.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local ModelLibrary = require(Shared.ModelLibrary)
local Rig = require(script.Parent.Rig)

local Creatures = {}
type Body = { rig: Rig.Rig, at: CFrame, id: string }

local function guardians()
	local folder = workspace:WaitForChild("Beasts")
	local bodies: { [Instance]: Body } = {}
	local function add(server: Instance)
		local zone = server:GetAttribute("Zone") :: number
		local rig = Rig.new(`boss{zone}`, { fit = Vector3.new(17, 10 + zone, 17) })
		rig.model.Parent = workspace
		bodies[server] = { rig = rig, at = (server :: BasePart).CFrame, id = "" }
	end
	for _, server in folder:GetChildren() do
		add(server)
	end
	folder.ChildAdded:Connect(add)
	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		for server, body in bodies do
			local state = server:GetAttribute("State")
			local target = (server :: BasePart).CFrame
			if state == "sleep" and (body.at.Position - target.Position).Magnitude < 0.05 and now % 0.1 > dt * 1.5 then
				continue -- sleeping guardians only need a few updates a second
			end
			body.at = body.at:Lerp(target, math.min(1, dt * 12))
			if state == "sleep" then
				Rig.pose(body.rig, body.at * CFrame.new(0, math.sin(now * 1.5) * 0.12, 0), "sleep", now)
			elseif state == "wake" then
				Rig.pose(body.rig, body.at * CFrame.new(math.sin(now * 55) * 0.2, 0.8, 0) * CFrame.Angles(0.22, 0, 0), "run", now)
			else
				Rig.pose(body.rig, body.at * CFrame.new(0, math.abs(math.sin(now * 12)) * 0.9, 0), "run", now)
			end
		end
	end)
end

local function pets()
	local bodies: { [Player]: Body } = {}
	local function drop(player: Player)
		if bodies[player] then
			bodies[player].rig.model:Destroy()
			bodies[player] = nil
		end
	end
	Players.PlayerRemoving:Connect(drop)
	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local want = player:GetAttribute("Pet") :: string?
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local body = bodies[player]
			if not want or not root then
				drop(player)
				continue
			end
			local ground = root.CFrame * CFrame.new(3.4, -2.9, 3.2)
			if not body or body.id ~= want then
				drop(player)
				local split = string.split(want, "|")
				local rig = Rig.new(split[1], { golden = split[2] == "gold", fit = Vector3.new(5, 4, 5) })
				rig.model.Parent = workspace
				body = { rig = rig, at = ground, id = want }
				bodies[player] = body
			end
			local gap = (ground.Position - body.at.Position).Magnitude
			if gap > 40 then
				body.at = ground
			end
			body.at = body.at:Lerp(ground, math.min(1, dt * 7))
			if gap > 0.8 then
				Rig.pose(body.rig, body.at * CFrame.new(0, math.abs(math.sin(now * 12)) * 0.35, 0), "run", now)
			else
				Rig.pose(body.rig, body.at, "idle", now + player.UserId % 7)
			end
		end
	end)
end

-- Draws whatever the server has placed nearby, nearest first, and lets the closest ones move.
local function showcases()
	type Item = { core: BasePart, rig: Rig.Rig, at: CFrame, seed: number, egg: boolean }
	local drawn: { [Instance]: Item } = {}
	local moving: { Item } = {}
	task.spawn(function()
		while true do
			local camera = workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else Vector3.zero
			local folder = ReplicatedStorage:FindFirstChild("Models")
			local fine = folder ~= nil and #folder:GetChildren() > 0
			local range, most, lively = if fine then 150 else 120, if fine then 60 else 34, if fine then 24 else 9
			local near: { { core: BasePart, far: number } } = {}
			for _, core in CollectionService:GetTagged("Showcase") do
				local far = ((core :: BasePart).Position - eye).Magnitude
				if far < range and core:IsDescendantOf(workspace) then
					table.insert(near, { core = core :: BasePart, far = far })
				end
				local hatchAt = core:GetAttribute("HatchAt") :: number?
				local tag = if hatchAt and far < 60 then core:FindFirstChild("Tag") else nil
				local timer = tag and tag:FindFirstChild("Timer") :: TextLabel?
				if timer and hatchAt then
					local left = hatchAt - workspace:GetServerTimeNow()
					timer.Text = if left > 0 then `Hatches in {Format.time(left)}` else "Hatching!"
				end
			end
			table.sort(near, function(a: any, b: any): boolean
				return a.far < b.far
			end)
			local keep: { [Instance]: boolean } = {}
			local list: { Item } = {}
			local built = 0
			for i, entry in near do
				if i > most then
					break
				end
				local core = entry.core
				local item = drawn[core]
				if not item and built < 4 then -- a few per pass, so arriving at a base never stutters
					built += 1
					local look = core:GetAttribute("Look") :: string
					local scale, drop = core:GetAttribute("Scale") :: number, core:GetAttribute("Drop") :: number
					local rig = Rig.new(look, { scale = scale, golden = core:GetAttribute("Golden") == true })
					item = { core = core, rig = rig, at = core.CFrame * CFrame.new(0, -drop, 0), seed = (core.Position.X + core.Position.Z) % 7, egg = string.sub(look, 1, 4) == "egg_" }
					Rig.pose(item.rig, item.at, "still", 0)
					rig.model.Parent = workspace
					drawn[core] = item
				end
				if item then
					keep[core] = true
					if #list < lively then
						table.insert(list, item)
					end
				end
			end
			for core, item in drawn do
				if not keep[core] then
					item.rig.model:Destroy()
					drawn[core] = nil
				end
			end
			moving = list
			task.wait(if built > 0 then 0.1 else 0.4)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for _, item in moving do
			if item.egg then
				local wobble = math.sin(now * 9 + item.seed) * 0.07 * math.max(0, math.sin(now * 1.3 + item.seed))
				Rig.pose(item.rig, item.at * CFrame.Angles(0, 0, wobble), "still", now)
			else
				Rig.pose(item.rig, item.at, "idle", now + item.seed)
			end
		end
	end)
end

-- Eggs on your back, or a prize held over your head.
local function loads()
	local function draw(player: Player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local old = character and character:FindFirstChild("EggStack")
		if old then
			old:Destroy()
		end
		local text = player:GetAttribute("Load") :: string?
		if not character or not root or not text then
			return
		end
		local stack = Instance.new("Folder")
		stack.Name = "EggStack"
		local onBack = 0
		for _, entry in string.split(text, ";") do
			local bits = string.split(entry, "|")
			local held = bits[1] ~= "dug"
			if not held and onBack >= 4 then
				continue
			end
			local fit = if held then Vector3.new(5.5, 4.4, 5.5) else Vector3.new(1.9, 1.9, 1.9)
			local model = ModelLibrary.build(bits[2], { welded = true, golden = bits[3] == "1", fit = fit })
			local size, middle = ModelLibrary.bounds(bits[2])
			local scale = model:GetAttribute("Scale") :: number
			local bottom = (middle.Y - size.Y / 2) * scale
			local offset = CFrame.new(0, 2.9 - bottom, 0)
			if not held then
				offset = CFrame.new(if onBack % 2 == 0 then -0.65 else 0.65, -0.4 + onBack // 2 * 1.5 - middle.Y * scale, 1.35)
				onBack += 1
			end
			model:PivotTo(root.CFrame * offset)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = model.PrimaryPart
			weld.Parent = model.PrimaryPart
			model.Parent = stack
		end
		stack.Parent = character
	end
	local function watch(player: Player)
		player:GetAttributeChangedSignal("Load"):Connect(function()
			draw(player)
		end)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			draw(player)
		end)
		draw(player)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

-- Ribbons behind anyone wearing a trail.
local function trails()
	local function wear(player: Player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		local old = root:FindFirstChild("Ribbon")
		if old then
			old:Destroy()
		end
		local info = Config.Trails[(player:GetAttribute("Trail") or 0) :: number]
		if not info then
			return
		end
		local folder = Instance.new("Folder")
		folder.Name = "Ribbon"
		local top, low = Instance.new("Attachment"), Instance.new("Attachment")
		top.Position, low.Position = Vector3.new(0, 1.1, 0.5), Vector3.new(0, -1.7, 0.5)
		top.Parent, low.Parent = root, root
		local keys = {}
		for i, color in info.colors do
			table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#info.colors - 1), color))
		end
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = top, low
		trail.Color = ColorSequence.new(keys)
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		trail.Lifetime = 0.75
		trail.LightEmission = 0.5
		trail.FaceCamera = true
		trail.Parent = folder
		folder.Parent = root
		folder.Destroying:Connect(function()
			top:Destroy()
			low:Destroy()
		end)
	end
	local function watch(player: Player)
		player:GetAttributeChangedSignal("Trail"):Connect(function()
			wear(player)
		end)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			wear(player)
		end)
		wear(player)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

function Creatures.start()
	guardians()
	pets()
	showcases()
	loads()
	trails()
end

return Creatures
