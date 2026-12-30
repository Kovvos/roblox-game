--!strict
-- World things only this player sees: zone walls, the arrow home, drifting sky, prompts.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)
local Kit = require(script.Parent.Parent.UI.Kit)
local State = require(script.Parent.State)

local World = {}
local player = Players.LocalPlayer
local rgb = Color3.fromRGB

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?): BasePart
	local p = Kit.make("Part", { Size = size, CFrame = cf, Color = color, Material = Enum.Material.SmoothPlastic, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	for key, value in props or {} do
		p[key] = value
	end
	p.Parent = parent
	return p
end

-- Locked zones have a solid wall for you alone. The server also refuses digs beyond it.
local function buildWalls()
	local folder = Instance.new("Folder")
	folder.Name = "ZoneWalls"
	folder.Parent = workspace
	local shownFor = 0
	State.onChange(function(snapshot)
		local zones = snapshot.data.zones
		if zones == shownFor then
			return
		end
		shownFor = zones
		folder:ClearAllChildren()
		local nextZone = zones + 1
		local info = Config.Zones[nextZone]
		if not info then
			return
		end
		local half = Grid.half(nextZone)
		local top = Grid.surface(zones)
		for side = 0, 3 do
			local turn = CFrame.Angles(0, side * math.pi / 2, 0)
			part(folder, Vector3.new(half * 2, 40, 1), turn * CFrame.new(0, top + 10, half), info.top, { Transparency = 1, CanCollide = true })
			part(folder, Vector3.new(half * 2, 5, 0.4), turn * CFrame.new(0, top + 2.5, half), info.top, { Transparency = 0.55, Material = Enum.Material.Neon })
			local gate = part(folder, Vector3.new(14, 9, 1), turn * CFrame.new(0, top + 4.5, half + 0.4) * CFrame.Angles(0, math.pi, 0), rgb(44, 34, 46))
			local gui = Kit.make("SurfaceGui", { Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 40, LightInfluence = 0, Parent = gate })
			Kit.text(string.upper(info.name), 72, { Size = UDim2.fromScale(0.92, 0.45), Position = UDim2.fromScale(0.04, 0.08), TextScaled = true, TextColor3 = info.top }, 5).Parent = gui
			Kit.text(Format.cash(info.cost), 100, { Size = UDim2.fromScale(0.9, 0.4), Position = UDim2.fromScale(0.05, 0.54), TextScaled = true, TextColor3 = rgb(150, 246, 120) }, 5).Parent = gui
			local prompt = Kit.make("ProximityPrompt", { ActionText = `Unlock {Format.cash(info.cost)}`, ObjectText = info.name, HoldDuration = 0.4, MaxActivationDistance = 14, RequiresLineOfSight = false, Parent = gate })
			prompt.Triggered:Connect(function()
				Net.fire("Buy", "zone")
			end)
		end
	end)
end

-- A line on the ground that leads home while your bag has something in it.
local function buildGuide()
	local beam = Kit.make("Beam", { Width0 = 1.4, Width1 = 1.4, FaceCamera = true, LightEmission = 0.6, Color = ColorSequence.new(rgb(140, 246, 130)), Transparency = NumberSequence.new(0.3), Segments = 2, Enabled = false, Parent = workspace.Terrain })
	local goal = Kit.make("Attachment", { Parent = workspace.Terrain })
	beam.Attachment1 = goal
	local mine: Attachment? = nil
	local function hook(character: Model)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if root then
			mine = Kit.make("Attachment", { Position = Vector3.new(0, -2, 0), Parent = root })
			beam.Attachment0 = mine
		end
	end
	player.CharacterAdded:Connect(hook)
	if player.Character then
		task.spawn(hook, player.Character)
	end
	local bases = workspace:WaitForChild("Map"):WaitForChild("Bases")
	task.spawn(function()
		while true do
			local snapshot = State.now
			local id = player:GetAttribute("Base")
			local model = id and bases:FindFirstChild(`Base{id}`)
			local pad = model and model:FindFirstChild("DropPad") :: BasePart?
			if pad then
				goal.WorldPosition = pad.Position + Vector3.new(0, 1, 0)
			end
			beam.Enabled = snapshot ~= nil and pad ~= nil and (player:GetAttribute("Carrying") ~= nil or (snapshot.carried > 0 and (snapshot.data.stats.found == 0 or snapshot.carried >= 3)))
			task.wait(0.3)
		end
	end)
end

-- Clouds and balloons drift around the island.
local function buildDrift()
	local movers: { { model: Model, home: CFrame, pace: number } } = {}
	for _, model in workspace:WaitForChild("Map"):WaitForChild("Scenery"):GetChildren() do
		if model.Name == "Drift" and model:IsA("Model") then
			table.insert(movers, { model = model, home = model:GetPivot(), pace = 0.004 + #movers % 4 * 0.0015 })
		end
	end
	local turn = 0
	RunService.Heartbeat:Connect(function()
		-- One mover per frame is plenty for something this slow.
		turn = turn % math.max(1, #movers) + 1
		local mover = movers[turn]
		if mover then
			local now = os.clock()
			mover.model:PivotTo(CFrame.Angles(0, now * mover.pace, 0) * mover.home * CFrame.new(0, math.sin(now * 0.5 + turn) * 1.5, 0))
		end
	end)
end

function World.start(open: { [string]: () -> () })
	buildWalls()
	buildGuide()
	buildDrift()
	-- You can't steal from yourself, and only the owner sees their shield lever.
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.Name == "StealPrompt" and prompt:GetAttribute("OwnerId") == player.UserId then
			prompt.Enabled = false
		elseif prompt.Name == "ShieldPrompt" or prompt.Name == "TrainPrompt" then
			local base = prompt:FindFirstAncestorOfClass("Model")
			if base and base.Name == "Treadmill" then
				base = base.Parent :: Model
			end
			if base and base:GetAttribute("Owner") ~= player.UserId then
				prompt.Enabled = false
				task.delay(5, function()
					prompt.Enabled = true
				end)
			end
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local panel = string.match(prompt.Name, "^Open(%a+)$")
		if panel and open[panel] then
			open[panel]()
		end
	end)
end

return World
