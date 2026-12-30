--!strict
-- World things only this player sees: zone walls, the arrow home, Burrowback's body, prompts.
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

local function buildBeast(): Model
	local model = Instance.new("Model")
	model.Name = "BurrowbackBody"
	local fur, dark, clay = rgb(126, 88, 72), rgb(84, 58, 52), rgb(226, 146, 92)
	local function ball(size: Vector3, at: CFrame, color: Color3, glow: boolean?)
		local p = part(model, size, at, color, { CastShadow = true, Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic })
		Kit.make("SpecialMesh", { MeshType = Enum.MeshType.Sphere, Parent = p })
		return p
	end
	local body = ball(Vector3.new(7.5, 6, 9.5), CFrame.new(0, 3.4, 0), fur)
	model.PrimaryPart = body
	ball(Vector3.new(5, 4.4, 4.6), CFrame.new(0, 3.4, -5), fur)
	ball(Vector3.new(1.7, 1.4, 1.6), CFrame.new(0, 3.5, -7.4), rgb(255, 146, 150))
	for side = -1, 1, 2 do
		local eye = ball(Vector3.new(0.8, 0.9, 0.5), CFrame.new(side * 1.2, 4.6, -6.7), rgb(255, 214, 72), true)
		eye.Name = "Eye"
		part(model, Vector3.new(1.5, 0.4, 0.5), CFrame.new(side * 1.2, 5.25, -6.7) * CFrame.Angles(0, 0, side * 0.35), dark)
		ball(Vector3.new(2.6, 1.8, 3.6), CFrame.new(side * 3.6, 1, -3.8), dark)
		ball(Vector3.new(2.4, 1.8, 3), CFrame.new(side * 3, 1, 3), dark)
		for claw = -1, 1 do
			part(model, Vector3.new(0.45, 0.45, 1.6), CFrame.new(side * 3.6 + claw * 0.7, 0.7, -5.8) * CFrame.Angles(-0.25, 0, 0), rgb(255, 244, 218))
		end
		part(model, Vector3.new(0.7, 1.2, 0.5), CFrame.new(side * 0.5, 2, -7), rgb(255, 250, 236))
	end
	-- Clay plates down its back.
	for i = 0, 4 do
		part(model, Vector3.new(4.4 - math.abs(i - 1.5) * 0.6, 1.2, 1.5), CFrame.new(0, 6.3 - math.abs(i - 1.5) * 0.45, -2.6 + i * 1.7) * CFrame.Angles(0.35, 0, 0), if i % 2 == 0 then clay else clay:Lerp(rgb(255, 246, 228), 0.35))
	end
	return model
end

local function buildBeastController()
	local body: Model? = nil :: Model?
	local shown = CFrame.identity
	RunService.RenderStepped:Connect(function(dt: number)
		local server = workspace:FindFirstChild("Burrowback") :: BasePart?
		if not server then
			if body then
				body:Destroy()
				body = nil
			end
			return
		end
		if not body then
			local made = buildBeast()
			made.Parent = workspace
			body = made
			shown = server.CFrame
		end
		local beast = body :: Model
		shown = shown:Lerp(server.CFrame, math.min(1, dt * 12))
		local state = server:GetAttribute("State")
		local now = os.clock()
		local pose = CFrame.identity
		if state == "sleep" then
			pose = CFrame.new(0, -1 + math.sin(now * 1.6) * 0.18, 0)
		elseif state == "wake" then
			pose = CFrame.new(math.sin(now * 50) * 0.18, 0.6, 0) * CFrame.Angles(0.15, 0, 0)
		elseif state == "chase" or state == "return" then
			pose = CFrame.new(0, math.abs(math.sin(now * 9)) * 2, 0) * CFrame.Angles(math.sin(now * 9) * 0.16, 0, 0)
		end
		beast:PivotTo(shown * pose * CFrame.new(0, 3.4, 0))
		for _, eye in beast:GetChildren() do
			if eye.Name == "Eye" then
				(eye :: BasePart).Transparency = if state == "sleep" then 1 else 0
			end
		end
	end)
end

function World.start(open: { [string]: () -> () })
	buildWalls()
	buildGuide()
	buildBeastController()
	-- You can't steal from yourself, and only the owner sees their shield lever.
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.Name == "StealPrompt" and prompt:GetAttribute("OwnerId") == player.UserId then
			prompt.Enabled = false
		elseif prompt.Name == "ShieldPrompt" then
			local base = prompt:FindFirstAncestorOfClass("Model")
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
