--!nonstrict
-- The big moment: wind-up, rocket glove, luck reels, the knockout, the box growing, and the reveal.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Animals = require(Shared.Animals)
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Gloves = require(Shared.Gloves)
local ModelLibrary = require(Shared.ModelLibrary)
local Rules = require(Shared.Rules)
local Kit = require(script.Parent.Parent.UI.Kit)
local Fx = require(script.Parent.Fx)
local Input = require(script.Parent.Input)
local Music = require(script.Parent.Music)
local Rig = require(script.Parent.Rig)
local Sky = require(script.Parent.Sky)
local Sound = require(script.Parent.Sound)
local State = require(script.Parent.State)
local World = require(script.Parent.World)
local Cinematic = {}
local make, C, rgb = Kit.make, Kit.Color, Color3.fromRGB
local v, cf, ang = Vector3.new, CFrame.new, CFrame.Angles
local player = Players.LocalPlayer
local stage, black, skipLabel
local skipped, listening = false, false

function Cinematic.build(gui)
	stage = make("Frame", { Name = "Cinema", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 30, Parent = gui })
	black = make("Frame", { Name = "Black", Size = UDim2.new(1, 4000, 1, 4000), Position = UDim2.fromOffset(-2000, -2000), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 30, Parent = stage })
	stage:GetPropertyChangedSignal("Visible"):Connect(function()
		if Cinematic.changed then
			Cinematic.changed()
		end
	end)
	skipLabel = Kit.text("TAP TO SKIP", 22, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), ZIndex = 40, Parent = stage })
	Kit.hint(skipLabel, "cinema", Enum.KeyCode.ButtonA, { Position = UDim2.new(0.5, -158, 0.5, 0), Size = 38 })
	UserInputService.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if listening and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA) then
			skipped = true
		end
	end)
end

-- Runs fn every frame with progress from 0 to 1. Stops early when the player skips.
local function during(seconds, fn)
	local started = os.clock()
	while not skipped do
		local t = (os.clock() - started) / seconds
		if t >= 1 then
			break
		end
		fn(t, os.clock() - started)
		RunService.RenderStepped:Wait()
	end
	fn(1, seconds)
end

-- Every shot feels held by a person: it breathes, drifts a little, and jolts when something lands.
local jolt, joltAt = 0, 0
local function kick(amount)
	jolt, joltAt = amount, os.clock()
end
local function look(from, to, fov)
	local camera, now = workspace.CurrentCamera, os.clock()
	local calm = if State.setting("reduced") then 0 else 1
	local sway = ang(math.noise(now * 0.7, 1.3) * 0.014 * calm, math.noise(now * 0.6, 7.7) * 0.018 * calm, math.noise(now * 0.5, 4.1) * 0.016 * calm)
	local since = now - joltAt
	local punch = jolt * math.exp(-since * 9) * math.cos(since * 26) * calm
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(from, to) * sway * ang(0, 0, punch * 0.006) * Fx.shaken()
	camera.FieldOfView = math.clamp((fov or 70) - punch, 20, 110)
end

-- "Tap", "Click" or "Press", to match how they're playing.
local function ask(what)
	skipLabel.Text = (if Input.mode == "touch" then "TAP" elseif Input.mode == "keyboard" then "CLICK" else "PRESS") .. " TO " .. what
end
Cinematic.changed = nil -- set by Main: called whenever a scene starts or ends
function Cinematic.playing(): boolean
	return stage ~= nil and stage.Visible
end

local function words(text, size, y, color, props)
	size *= Kit.k
	local label = Kit.fun(text, size, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.new(1, 0, 0, size + 10), TextColor3 = color, ZIndex = 36, Parent = stage }, math.max(4, size / 10))
	for key, value in props or {} do
		label[key] = value
	end
	local scale = make("UIScale", { Parent = label })
	return label, function(from, seconds)
		scale.Scale = from
		Kit.tween(scale, seconds or 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

-- A copy of the player that we can pose freely.
local function double()
	local character = player.Character
	if not character then
		return nil
	end
	character.Archivable = true
	local copy = character:Clone()
	copy.Name = "Boxer"
	local joints = {}
	for _, d in copy:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			joints[(string.gsub(d.Name, " ", ""))] = d
		elseif d:IsA("BasePart") then
			d.CanCollide = false
		end
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.EvaluateStateMachine = false
	end
	local root = copy:FindFirstChild("HumanoidRootPart")
	root.Anchored = true
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = 1
		end
	end
	copy.Parent = workspace
	local function pose(name, turn)
		local joint = joints[name]
		if joint then
			pcall(function()
				joint.Transform = turn
			end)
		end
	end
	return {
		model = copy, root = root, pose = pose,
		done = function()
			copy:Destroy()
			for _, part in character:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = 0
				end
			end
		end,
	}
end

local function stripCorner(): CFrame
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local x = if root then math.clamp(root.Position.X, -40, 40) else 0
	return cf(x, 3.6, 8) -- looks down the lane, along -Z
end

-- Over your shoulder for a beat, then the camera tears down the lane to your biome and pulls up there.
function Cinematic.intro(goal, zone)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local home = stripCorner()
	stage.Visible, skipped, listening = true, false, false
	skipLabel.Visible = false
	root.CFrame = home
	local start = workspace.CurrentCamera.CFrame
	local behind = CFrame.lookAt((home * cf(2.6, 2.4, 6.5)).Position, (home * cf(0, 1.6, -30)).Position)
	Sound.play("windup", 1, 0.5)
	during(0.34, function(t)
		local e = t * t * (3 - 2 * t)
		local at = start:Lerp(behind, e)
		look(at.Position, at.Position + at.LookVector * 20, 70 - e * 14)
	end)
	local long = math.abs(goal.Position.Z - behind.Position.Z)
	Sound.play("lunge", 0.9, 0.7)
	local streaks = 0
	during(0.45 + math.min(0.75, long / 900), function(t)
		local e = if t < 0.5 then 4 * t ^ 3 else 1 - (-2 * t + 2) ^ 3 / 2
		local at = behind.Position:Lerp(goal.Position, e) + v(0, math.sin(e * math.pi) * math.min(10, long * 0.05), 0)
		look(at, at + v(0, -2.4 - math.sin(e * math.pi) * 2, -24), 56 + math.sin(t * math.pi) * 42 + e * 14)
		if t > streaks and long > 60 then
			streaks += 0.07
			for i = -1, 1, 2 do
				local side = at + v(i * math.random(9, 20), math.random(-7, 7), -40)
				Fx.streak(side, side + v(0, 0, -30), 0.14, C.White, 0.25)
			end
		end
	end)
	Sound.play("thud", 0.8, 0.5)
	kick(9)
	-- The name of the place lands with the camera.
	local name = Kit.text(zone.name, 74 * Kit.k, { Name = "Place", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.new(1, 0, 0, 90), TextColor3 = zone.top, ZIndex = 36, Parent = stage }, 8 * Kit.k)
	local size = make("UIScale", { Scale = 1.5, Parent = name })
	Kit.tween(size, 0.18, { Scale = 1 }, Enum.EasingStyle.Quint)
	during(0.5, function()
		look(goal.Position, goal.Position + v(0, -2.4, -24), 70)
	end)
	name:Destroy()
	stage.Visible = false
end

local REEL = { [2] = rgb(120, 255, 80), [3] = rgb(90, 190, 255), [4] = rgb(255, 206, 70), [5] = rgb(196, 100, 255), [6] = rgb(255, 110, 200), [20] = rgb(255, 255, 255) }

-- The slot reels. Returns a step function driven by the flight.
local function reels(result)
	local Art = require(Shared.Art)
	local K = Kit.k
	local count = #result.reels
	local WIDE, TALL, GAP, ROW = 140, 350, 20, 96
	-- The world goes a shade darker so the machine stands out.
	local shade = make("Frame", { Name = "Shade", Size = UDim2.new(1, 4000, 1, 4000), Position = UDim2.fromOffset(-2000, -2000), BackgroundColor3 = rgb(10, 4, 30), BackgroundTransparency = 1, ZIndex = 31, Parent = stage })
	Kit.tween(shade, 0.3, { BackgroundTransparency = 0.62 })
	local holder = make("Frame", { Name = "Reels", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 1.5), Size = UDim2.fromOffset(count * (WIDE + GAP), TALL), BackgroundTransparency = 1, ZIndex = 33, Parent = stage }, { make("UIScale", { Scale = K }) })
	Kit.tween(holder, 0.35, { Position = UDim2.fromScale(0.5, 0.645) }, Enum.EasingStyle.Back)
	-- Title: clovers with turning beams on both sides of the luck.
	local title = make("Frame", { Name = "Luck", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.15), Size = UDim2.fromOffset(1000 * K, 130 * K), BackgroundTransparency = 1, ZIndex = 34, Parent = stage })
	local label = Kit.text(`Luck x{Format.commas(math.max(1, result.base))}`, 104 * K, { Name = "Value", Size = UDim2.fromScale(1, 1), TextColor3 = rgb(138, 232, 92), ZIndex = 36, Parent = title }, 11 * K)
	local titleScale = make("UIScale", { Parent = title })
	local clovers = {}
	for i = 1, 2 do
		local spot = make("Frame", { Name = "Clover" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(132 * K, 132 * K), BackgroundTransparency = 1, ZIndex = 34, Parent = title })
		local beams = make("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(2.7, 2.7), Image = Art.beams or "", ImageColor3 = rgb(190, 255, 150), ImageTransparency = 0.35, ZIndex = 34, Parent = spot })
		local leaf = Kit.icon("luck", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 36, Parent = spot })
		local stars = {}
		for s = 1, 3 do
			stars[s] = make("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26 * K, 26 * K), Image = Art.star4 or "", ImageColor3 = rgb(236, 255, 190), ZIndex = 37, Parent = spot })
		end
		clovers[i] = { spot = spot, beams = beams, leaf = leaf, stars = stars, side = if i == 1 then -1 else 1 }
	end
	local function spread() -- the clovers sit right beside the words, however long they get
		local half = (#label.Text * 0.3 * 104 + 92) * K
		for _, c in clovers do
			c.spot.Position = UDim2.new(0.5, c.side * half, 0.5, 0)
		end
	end
	spread()
	local function glossy(cell, value)
		cell.TextColor3 = REEL[value]
		local mine = cell:FindFirstChild("Rainbow")
		if value >= 6 and not mine then
			local paint = Kit.rainbow(20)
			paint.Name, paint.Parent = "Rainbow", cell
			if cell:FindFirstChild("Light") then
				cell.Light.Enabled = false
			end
			cell.TextColor3 = C.White
		elseif value >= 6 then
			cell.TextColor3 = C.White
		elseif mine then
			mine:Destroy()
			if cell:FindFirstChild("Light") then
				cell.Light.Enabled = true
			end
		end
	end
	local columns = {}
	for i, value in result.reels do
		local bonus = i > 3
		local metal = if bonus then rgb(67, 217, 200) else rgb(255, 166, 60)
		local x = (i - 0.5) * (WIDE + GAP)
		local frame = make("Frame", { Name = "Reel" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(WIDE, TALL), BackgroundTransparency = 1, ZIndex = 32, Parent = holder })
		-- A soft glow behind, the barrel, the numbers, then the metal frame and its glass on top.
		for g = 1, 3 do
			make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, g * 14 - 12, 1, g * 14 - 12), BackgroundColor3 = metal, BackgroundTransparency = 0.8, ZIndex = 32, Parent = frame }, { Kit.corner(28 + g * 5) })
		end
		if Art.barrel then
			make("ImageLabel", { Name = "Barrel", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = Art.barrel, ImageColor3 = metal:Lerp(C.White, 0.45), ZIndex = 33, Parent = frame })
		else
			make("Frame", { Name = "Barrel", Size = UDim2.new(1, -20, 1, -20), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = rgb(16, 16, 24), ZIndex = 33, Parent = frame }, { Kit.corner(20) })
		end
		local window = make("Frame", { Name = "Window", Size = UDim2.new(1, -28, 1, -32), Position = UDim2.fromOffset(14, 16), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 34, Parent = frame })
		local cells, bursts = {}, {}
		for k = 1, 5 do
			cells[k] = Kit.text("", 58, { Name = "Cell" .. k, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(1, 30, 0, 66), ZIndex = 35, Parent = window }, 5.5)
			bursts[k] = make("ImageLabel", { Name = "Burst", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(112, 112), BackgroundTransparency = 1, Image = Art.star4 or "", Visible = false, ZIndex = 34, Parent = window }, { Kit.rainbow(60) })
		end
		if Art.reel1 then
			make("ImageLabel", { Name = "Metal", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = if bonus then Art.reel2 else Art.reel1, ZIndex = 36, Parent = frame })
		else
			make("Frame", { Name = "Metal", Size = UDim2.new(1, -14, 1, -14), Position = UDim2.fromOffset(7, 7), BackgroundTransparency = 1, ZIndex = 36, Parent = frame }, { Kit.corner(22), Kit.stroke(8, metal) })
		end
		local gleam = make("Frame", { Name = "Gleam", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, -0.2), Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = C.White, BackgroundTransparency = 0.55, Visible = false, ZIndex = 36, Parent = window }, { make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }) })
		local arrow = make("ImageLabel", { Name = "Arrow", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -20, 0.5, 0), Size = UDim2.fromOffset(44, 33), Image = Art.arrow or "", ZIndex = 38, Parent = frame })
		columns[i] = { frame = frame, cells = cells, bursts = bursts, value = value, stopAt = 0.85 + i * 0.3, done = false, arrow = arrow, gleam = gleam, scale = make("UIScale", { Parent = frame }), click = -1 }
	end
	local base = math.max(1, result.base)
	local product, options, ticks = base, Config.Reels, 0
	local last = columns[count].stopAt
	local total, totalScale = nil, nil
	local merged = false
	return {
		length = last + 1.25,
		step = function(t)
			local now = os.clock()
			if t * 11 > ticks and t < last then
				ticks = math.floor(t * 11) + 1
				Sound.play("tick", 2 ^ (({ 0, 3, 5, 7, 10, 12, 15, 17 })[math.min(8, math.floor(t / last * 8) + 1)] / 12), 0.42)
			end
			for _, c in clovers do
				c.beams.Rotation = now * 26 * c.side
				c.leaf.Rotation = c.side * 12 + math.sin(now * 3 + c.side) * 9
				for s, star in c.stars do
					local life = (now * 0.9 + s * 0.37 + (if c.side > 0 then 0.2 else 0)) % 1
					local a = s * 2.1 + math.floor(now * 0.9 + s * 0.37) * 1.9
					star.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.62, 0.5 + math.sin(a) * 0.55)
					star.Size = UDim2.fromOffset(34 * K * math.sin(life * math.pi), 34 * K * math.sin(life * math.pi))
				end
			end
			for i, column in columns do
				local left = math.max(0, column.stopAt - t)
				local roll = left * (9 + i) -- slows into place
				if left > 0.18 then
					roll += t * 3
				else
					roll = left / 0.18 * 0.5
				end
				for k, cell in column.cells do
					local row = k - 3 + roll % 1
					cell.Position = UDim2.new(0.5, 0, 0.5, row * ROW)
					local pick = if left <= 0.18 and k == 3 then column.value else options[(math.floor(roll) * 7 + k * 5 + i * 3) % #options + 1].value
					cell.Text, cell.TextSize = `x{pick}`, if pick >= 10 then 45 else 58
					glossy(cell, pick)
					local burst = column.bursts[k]
					burst.Visible, burst.Position = pick == 20, cell.Position
					local far = math.abs(row)
					cell.TextTransparency = if far < 0.45 then 0 else math.clamp(0.25 + far * 0.25, 0, 0.8)
					burst.ImageTransparency = 0.15 + cell.TextTransparency * 0.6
				end
				-- The arrow ticks against every number that passes.
				if math.floor(roll) ~= column.click and left > 0 then
					column.click = math.floor(roll)
					column.arrow.Rotation = -22
				end
				column.arrow.Rotation *= 0.8
				if left <= 0 and not column.done then
					column.done = true
					product *= column.value
					column.scale.Scale, column.frame.Rotation = 1.16, if i % 2 == 0 then 5 else -5
					Kit.tween(column.scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
					Kit.tween(column.frame, 0.3, { Rotation = 0 }, Enum.EasingStyle.Back)
					column.gleam.Visible, column.gleam.Position = true, UDim2.fromScale(0.5, -0.1)
					Kit.tween(column.gleam, 0.45, { Position = UDim2.fromScale(0.5, 1.1) })
					-- The number leaps out of the reel, then drops into the running total.
					local from = (i - (count + 1) / 2) * (WIDE + GAP) * K
					local fly = Kit.text(`x{column.value}`, 190 * K, { Name = "Fly", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, from, 0.645, 0), Size = UDim2.fromOffset(460 * K, 200 * K), ZIndex = 40, Parent = stage }, 17 * K)
					glossy(fly, column.value)
					local grow = make("UIScale", { Scale = 0.35, Parent = fly })
					Kit.tween(grow, 0.14, { Scale = 1 }, Enum.EasingStyle.Back)
					task.delay(0.16, function()
						Kit.tween(fly, 0.2, { Position = UDim2.fromScale(0.5, 0.33) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
						Kit.tween(grow, 0.2, { Scale = 0.5 })
					end)
					local so = math.floor(product / base + 0.5)
					task.delay(0.36, function()
						fly:Destroy()
						if not title.Parent or merged then
							return
						end
						if not total then
							total = Kit.text("", 104 * K, { Name = "Total", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.33), Size = UDim2.fromOffset(900 * K, 112 * K), ZIndex = 39, Parent = stage }, 11 * K)
							totalScale = make("UIScale", { Parent = total })
						end
						total.Text = `x{Format.commas(so)}`
						glossy(total, if so >= 60 then 20 elseif so >= 20 then 5 elseif so >= 6 then 4 else 3)
						totalScale.Scale = 1.35
						Kit.tween(totalScale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
					end)
					Sound.play("lock", 2 ^ (({ 0, 3, 5, 7, 10, 12, 15 })[i] / 12), 0.6)
				end
			end
			-- At the end the total slams into the title and the whole line turns rainbow.
			if not merged and t > last + 0.62 then
				merged = true
				if total then
					local gone = total
					Kit.tween(gone, 0.14, { Position = UDim2.fromScale(0.5, 0.16) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					task.delay(0.15, function()
						gone:Destroy()
					end)
				end
				task.delay(0.14, function()
					if not title.Parent then
						return
					end
					label.Text = `Luck x{Format.commas(product)}`
					glossy(label, if product >= 200 then 20 elseif product >= 40 then 5 else 2)
					spread()
					for c = 1, 2 do
						clovers[c].beams.ImageColor3, clovers[c].beams.ImageTransparency = rgb(140, 230, 255), 0.1
					end
					titleScale.Scale = 1.4
					Kit.tween(titleScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
					Sound.chime(6, 1)
					Fx.shake(0.5, 0.2)
				end)
			end
			local shine = merged and label:FindFirstChild("Rainbow")
			if shine then
				shine.Offset = Vector2.new(math.sin(now * 2.4) * 0.35, 0)
			end
		end,
		fold = function()
			merged = true
			Kit.tween(shade, 0.25, { BackgroundTransparency = 1 })
			Kit.tween(holder, 0.22, { Position = UDim2.fromScale(0.5, 1.5) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			if total then
				total:Destroy()
			end
			task.delay(0.8, function()
				holder:Destroy()
				title:Destroy()
				shade:Destroy()
			end)
		end,
	}
end

-- The crate an animal gets packed into: courses of studded bricks in its own colour, a pale band, and light
-- inside that breaks through more cracks with every hit.
local function makeBox(color, band)
	local model = Instance.new("Model")
	model.Name = "Crate"
	local function add(name, size, at, hue, neon)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, if typeof(at) == "CFrame" then at else cf(at), hue
		p.Material, p.MaterialVariant = if neon then Enum.Material.Neon else Enum.Material.Plastic, if neon then "" else "Studs"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Parent = model
		return p
	end
	model.PrimaryPart = add("Side", v(7.4, 7.2, 7.4), v(0, 3.7, 0), color:Lerp(C.Ink, 0.12))
	-- Steps in at the top and bottom, like something stacked by hand.
	for i, row in { { 7.0, 0.9, 0.45 }, { 8.0, 1.5, 1.6 }, { 8.4, 1.5, 3.05 }, { 8.4, 1.4, 5.3 }, { 7.8, 1.2, 6.5 }, { 6.4, 0.9, 7.45 }, { 4.2, 0.8, 8.2 } } do
		add("Side", v(row[1], row[2], row[1]), v(0, row[3], 0), color:Lerp(if i % 2 == 0 then C.White else C.Ink, 0.05 + i % 3 * 0.02))
	end
	add("Band", v(8.7, 0.95, 8.7), v(0, 4.15, 0), band)
	-- Jagged lines of light on the front and both sides, hidden until the crate starts to give.
	for face = 0, 2 do
		local turn = ang(0, ({ 0, math.pi / 2, -math.pi / 2 })[face + 1], 0)
		for c = 1, 3 do -- each one is a single zigzag that runs the whole way across, thick in the middle
			local points, count = {}, 9
			for k = 0, count do
				points[k] = v(-3.9 + k / count * 7.8, ({ 2.1, 3.7, 5.7 })[c] + math.sin(k * 2.7 + c * 1.9 + face) * 0.62 + (if k % 2 == 0 then 0.34 else -0.34), 0)
			end
			for k = 1, count do
				local from, to = points[k - 1], points[k]
				local mid, gap = (from + to) / 2, to - from
				local p = add("Crack", v(gap.Magnitude + 0.12, 0.14 + 0.26 * math.sin(k / (count + 1) * math.pi), 0.16), turn * cf(mid.X, mid.Y, 4.3) * ang(0, 0, math.atan2(gap.Y, gap.X)), C.White, true)
				p.Transparency = 1
				p:SetAttribute("At", ((c * 2) % 3) / 3 * 0.66 + math.abs(k - (count + 1) / 2) / (count / 2) * 0.34) -- spreads out from the middle
			end
		end
	end
	local lamp = Instance.new("PointLight")
	lamp.Name, lamp.Brightness, lamp.Range, lamp.Shadows, lamp.Parent = "Glow", 0, 30, false, model.PrimaryPart
	model.PrimaryPart.PivotOffset = model.PrimaryPart.CFrame:Inverse()
	model.Parent = workspace
	return model
end
local function tint(box, color, glow)
	for i, p in box:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "Crack" then
			p.Color = if p.Name == "Band" then glow else color:Lerp(C.Ink, i % 3 * 0.06)
		end
	end
end

-- The egg an animal drops when it is knocked out: studded bricks in its own colour with a pale pattern, and three
-- zigzag cracks that wrap round the front, hidden until it starts to give.
local EGG = 3.26 -- as tall as the crate
local TONE = { snow = 0.3, ice = 0.14, sky = 0, deep = -0.2 }
local function shade(part, color, pattern)
	local _, key = ModelLibrary.split(part:GetAttribute("Look") or part.Name)
	local tone = TONE[key]
	part.Color = if not tone then pattern elseif tone >= 0 then color:Lerp(C.White, tone) else color:Lerp(C.Ink, -tone)
end
local function makeEgg(color, pattern)
	local model = ModelLibrary.build("egg", { scale = EGG })
	model.Name = "Egg"
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			shade(p, color, pattern)
			p.Material, p.MaterialVariant = Enum.Material.Plastic, "Studs"
		end
	end
	local function skin(angle, y)
		local r = 3.4 * math.sqrt(math.max(0.05, 1 - ((y - 3.9) / (if y > 3.9 then 4.9 else 4.3)) ^ 2))
		return v(math.sin(angle) * r, y, math.cos(angle) * r)
	end
	for c = 1, 3 do
		local count, last = 9, nil
		for k = 0, count do
			local spot = skin(-1.25 + k / count * 2.5, ({ 2.3, 4.1, 5.9 })[c] + math.sin(k * 2.7 + c * 1.9) * 0.5 + (if k % 2 == 0 then 0.38 else -0.38))
			if last then
				local mid = (last + spot) / 2
				local p = Instance.new("Part")
				p.Name, p.Material, p.Color, p.Transparency = "Crack", Enum.Material.Neon, C.White, 1
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
				p.Size = v(0.5, 0.16 + 0.26 * math.sin(k / (count + 1) * math.pi), (spot - last).Magnitude + 0.1)
				p.CFrame = CFrame.lookAt(mid, spot)
				p:SetAttribute("At", ((c * 2) % 3) / 3 * 0.66 + math.abs(k - (count + 1) / 2) / (count / 2) * 0.34)
				p.Parent = model
			end
			last = spot
		end
	end
	local lamp = Instance.new("PointLight")
	lamp.Name, lamp.Brightness, lamp.Range, lamp.Shadows, lamp.Parent = "Glow", 0, 30, false, model.PrimaryPart
	model.Parent = workspace
	return model
end
-- The shell flies apart in twelve big pieces that tumble, bounce once and shrink away.
local function burst(egg, ground, big)
	local pieces = {}
	for _, p in egg:GetChildren() do
		if p.Name == "Crack" then
			p:Destroy()
		elseif p:IsA("BasePart") then
			local tag = ModelLibrary.split(p.Name)
			pieces[tag] = pieces[tag] or { parts = {}, sum = Vector3.zero }
			table.insert(pieces[tag].parts, { part = p, at = p.CFrame, size = p.Size })
			pieces[tag].sum += p.Position
		end
	end
	local middle = egg:GetPivot().Position + v(0, 4 * big, 0)
	for _, piece in pieces do
		piece.mid = piece.sum / #piece.parts
		local out = piece.mid - middle
		out = if out.Magnitude > 0.1 then out.Unit else v(0, 1, 0)
		piece.v = (out * v(1, 0.6, 0.7) + v(0, 0.75, -0.25)) * (17 + math.random() * 9) * math.sqrt(big)
		piece.spin = v(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 13
	end
	task.spawn(function()
		local began, last = os.clock(), 0
		while egg.Parent do
			local now = os.clock() - began
			local dt = math.min(0.05, now - last)
			last = now
			if now > 1.25 then
				break
			end
			local small = 1 - math.clamp((now - 0.75) / 0.5, 0, 1)
			for _, piece in pieces do
				piece.v -= v(0, 62 * dt, 0)
				piece.now = (piece.now or piece.mid) + piece.v * dt
				if piece.now.Y < ground.Y + big and piece.v.Y < 0 then
					piece.v = piece.v * v(0.5, -0.38, 0.5)
				end
				local move = cf(piece.now) * ang(piece.spin.X * now, piece.spin.Y * now, piece.spin.Z * now) * cf(-piece.mid)
				for _, one in piece.parts do
					local at = move * one.at
					one.part.CFrame = at.Rotation + piece.now:Lerp(at.Position, small)
					one.part.Size = one.size * math.max(0.02, small)
				end
			end
			RunService.RenderStepped:Wait()
		end
		egg:Destroy()
	end)
end
-- open runs from 0 to 1: how much light is getting out.
local function crack(box, open, color)
	for _, p in box:GetChildren() do
		if p.Name == "Crack" then
			p.Transparency = if p:GetAttribute("At") < open then 0 else 1
			p.Color = color:Lerp(C.White, 0.25)
		end
	end
	local lamp = box.PrimaryPart.Glow
	lamp.Color, lamp.Brightness, lamp.Range = color, open * 5, 24 + open * 36
end

local function blackout(to, seconds)
	Kit.tween(black, seconds, { BackgroundTransparency = to })
end

-- target: { rig, at } for the animal being punched. quick: skips the slow parts for Auto Box.
function Cinematic.play(result, target, quick: boolean?)
	local best = result.results[1]
	local animal, size, mutation = Animals.ById[best.a], Config.Sizes[best.s], Config.Mutations[best.m]
	local rare = Config.Rarities[animal.rarity]
	local tier = Rules.catch(best.oneIn)
	local home, spot = stripCorner(), target.at.Position
	local big = math.clamp(rare.scale / 2.4, 0.85, 2.8) -- rarer animals get a bigger box
	local ground = v(spot.X, 0, spot.Z)
	local boxer = double()
	stage.Visible, skipped, listening = true, false, true
	skipLabel.Visible = true
	ask("SKIP")
	Music.ducked = true
	local trash = {}

	-- 1. Wind-up
	if boxer then
		boxer.root.CFrame = home
		Sound.play("windup", 0.95, 0.7)
		during(if quick then 0.35 else 0.62, function(t)
			local e = 1 - (1 - t) ^ 2
			boxer.root.CFrame = home * cf(0, -0.35 * e, 0) * ang(0, math.rad(-42 * e), 0)
			boxer.pose("RightShoulder", ang(math.rad(-62 * e), 0, math.rad(22 * e)))
			boxer.pose("RightElbow", ang(math.rad(104 * e), 0, 0))
			boxer.pose("LeftShoulder", ang(math.rad(88 * e), 0, 0))
			boxer.pose("LeftElbow", ang(math.rad(40 * e), 0, 0))
			look((home * cf(8.5 - e * 1.6, 1.2, -3.5)).Position, (home * cf(0, 0.8, 0)).Position, 60 - e * 12)
		end)
		Fx.cracks(home.Position * v(1, 0, 1) + v(0, 0.35, 0), 6)
		Fx.dust(home.Position * v(1, 0, 1) + v(0, 0.6, 0), 9, 2.6)
		Fx.bricks(home.Position * v(1, 0, 1) + v(0, 0.6, 0), { rgb(255, 190, 40), rgb(240, 140, 30) }, 9, 20, 1, 0.2)
		Fx.shake(0.9, 0.4)
		Sound.play("lunge", 1, 0.8)
		Sound.play("thud", 0.8, 0.8)
		kick(12)
		during(0.2, function(t)
			boxer.root.CFrame = home * cf(0, 0, -t * 2.4) * ang(0, math.rad(-42 + 78 * t), 0)
			boxer.pose("RightShoulder", ang(math.rad(-62 + 152 * t), 0, 0))
			boxer.pose("RightElbow", ang(math.rad(104 * (1 - t)), 0, 0))
			look((home * cf(6.9, 1.2, -3.5 - t * 2)).Position, (home * cf(0, 0.8, -t * 5)).Position, 48 + t * 26)
		end)
	end

	-- 2. The rocket glove flies down the lane while the reels spin.
	local glove = Gloves.build(State.data.glove, 2.1)
	glove.Parent = workspace
	table.insert(trash, glove)
	local spin = reels(result)
	local from, to = home.Position + v(0, 1.6, -6), spot + v(0, math.max(3.6, target.tall * 0.5), 0)
	local length = if quick then math.min(1.5, spin.length) else spin.length
	local puff, swirl, last = 0, 0, from
	during(length, function(t, now)
		-- Cruise for the reels, then dive at the target.
		local along = if t < 0.86 then t / 0.86 * 0.5 else 0.5 + ((t - 0.86) / 0.14) ^ 2 * 0.5
		local at = from:Lerp(to, along) + v(math.sin(now * 3) * 1.6 * (1 - t), math.sin(t * math.pi) * 15, 0)
		local ahead = from:Lerp(to, math.min(1, along + 0.02)) + v(0, math.sin(math.min(1, t + 0.02) * math.pi) * 15, 0)
		glove:PivotTo(CFrame.lookAt(at, if (ahead - at).Magnitude > 0.05 then ahead else to + v(0, 0, -5)) * ang(0, 0, now * 9))
		spin.step(now * (spin.length / length))
		local side = cf(at) * ang(0, math.rad(24 - t * 30), 0)
		look((side * cf(9 - 6 * t, 4.5, 16)).Position, at + v(0, 0, -10), 74 + 12 * math.max(0, t - 0.8) * 5)
		Fx.streak(last, at, 1.5, C.White, 0.5) -- one long ribbon of air behind it
		last = at
		if now > puff then
			puff = now + 0.09
			local ring = Fx.part(v(2.6, 2.6, 2.6), at + v(0, 0, 3), if math.floor(now * 14) % 2 == 0 then C.White else Config.Gloves[State.data.glove].trim, { Transparency = 0.25, Shape = Enum.PartType.Ball })
			Kit.tween(ring, 0.4, { Size = v(0.2, 0.2, 0.2), Transparency = 1 })
			game:GetService("Debris"):AddItem(ring, 0.42)
		end
		if now > swirl then
			swirl = now + 0.3
			local worn = State.data.glove
			Fx.swirl(at, if worn >= 5 then Config.Gloves[worn].trim else C.White, 4.4, 1)
			if worn >= 5 then -- better gloves throw sparks in their own colour
				Fx.burst(at, { Config.Gloves[worn].trim, C.White }, worn - 2, 12, 1)
			end
			Sound.play("swing", 1.2, 0.12)
		end
	end)
	spin.fold()

	-- 3. Knockout
	local rig, seat = target.rig, target.at
	if not skipped then
		Sound.punch(1)
		Fx.flash(to, C.White, 26, 0.3)
		Fx.ring(cf(to), C.White, 20, 0.45, ang(math.pi / 2, 0, 0), 2.4)
		Fx.burst(to, { C.Gold, C.White, C.Orange }, 24, 30, 1.2)
		Fx.shake(1.5, 0.45)
		Fx.spikes(to, C.White, 9 * math.max(1, target.tall / 11), 0.3)
		kick(16)
		local eye = ground + v(13, 6, 22) * math.max(1, target.tall / 11)
		during(0.16, function() -- the freeze that makes a hit feel heavy
			look(eye, to, 58)
		end)
		Sound.play("swing", 0.7, 0.4)
		during(0.7, function(t)
			local up = math.sin(t * math.pi) * 15
			Rig.pose(rig, seat * cf(0, up, 5 * t) * ang(-t * math.pi * 4, 0, t * 2), "still", 0)
			glove:PivotTo(cf(to + v(0, up * 0.3, 6 * t)) * ang(0.4, 0, t * 6))
			look(eye + v(-6 * t, 2 * t, 0), ground + v(0, 4 + up * 0.6, 0), 58)
		end)
	end

	-- 4. Boxed! You run in and hit the egg yourself. Every hit makes it bigger, up to the size that was really rolled.
	-- Night falls around it, so the only light is what gets out through the cracks.
	if not quick then
		Sky.grade({ Brightness = -0.04, Contrast = 0.2, Saturation = 0.25 }, 0.3)
		Sky.force("dark")
	end
	glove.Parent = nil
	local box = makeEgg(if animal.rarity == 1 then rgb(206, 60, 52) else rare.color:Lerp(C.Ink, 0.25), if animal.rarity == 5 then C.Red else rgb(236, 232, 246))
	table.insert(trash, box)
	rig.model.Parent = nil
	local center = ground + v(0, 4 * big, 0)
	local oneIn = Kit.text("", 46 * Kit.k, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.17), Size = UDim2.new(1, 0, 0, 56), ZIndex = 36, Parent = stage }, 5)
	local sizeLabel, sizePop = words("", 52, 0.86, C.White)
	local catchLabel, catchPop = words("", 66, 0.26, C.White, { Rotation = -3 })
	local scaleNow, shownOdds = 0.9 * big, animal.odds
	local lens = 60
	local function camera(extra)
		local reach = 18 + scaleNow * 13 + (extra or 0)
		look(ground + v(math.sin(os.clock() * 0.4) * 2.4, 3.4 + scaleNow * 3.6, reach), ground + v(0, 3.9 * scaleNow, 0), lens)
	end
	-- Where you stand for a hit: beside the egg, a step toward the camera, facing it.
	local function stand(side, away)
		local out = (4.4 * scaleNow + 1.8 + (away or 0))
		local at = ground + v(side * out, 3, 3 * scaleNow)
		return CFrame.lookAt(at, v(center.X, at.Y, center.Z))
	end
	local function strike(t, side) -- t: 0 cocked, 1 landed
		if boxer then
			local lead, rest = if side > 0 then "Left" else "Right", if side > 0 then "Right" else "Left"
			boxer.pose(lead .. "Shoulder", ang(math.rad(-50 + 145 * t), 0, 0))
			boxer.pose(lead .. "Elbow", ang(math.rad(100 * (1 - t)), 0, 0))
			boxer.pose(rest .. "Shoulder", ang(math.rad(70 - 60 * t), 0, 0))
			boxer.pose(rest .. "Elbow", ang(math.rad(70), 0, 0))
			boxer.pose("RightHip", ang(math.rad(38 * (1 - t) - 24 * t), 0, 0))
			boxer.pose("LeftHip", ang(math.rad(-30 * (1 - t) + 20 * t), 0, 0))
			boxer.pose("Waist", ang(0, math.rad((if side > 0 then -1 else 1) * (30 - 60 * t)), 0))
		end
	end
	local base = 1
	local function setBox(k, turn, squash)
		if math.abs(k / base - 1) > 1e-3 then
			box:ScaleTo(k)
			base = k
		end
		box:PivotTo(cf(ground + v(0, squash or 0, 0)) * ang(0, turn or 0, 0))
	end
	local spotNow = stand(-1, 22)
	during(0.24, function(t)
		setBox(scaleNow, 0, (1 - t * t) * 22)
		if boxer then
			boxer.root.CFrame = spotNow
		end
		camera()
	end)
	Sound.play("boxed", 1, 0.9)
	Fx.ring(ground + v(0, 0.4, 0), rare.color, 16, 0.5)
	Fx.smoke(ground + v(0, 0.8, 0), 6, 3 * big, 9 * big)
	Fx.shake(0.8, 0.3)
	kick(8)
	during(0.2, function(t) -- it squashes, then settles
		setBox(scaleNow, math.sin(t * 16) * (1 - t) * 0.05, math.sin(t * math.pi) * 0.5)
		camera()
	end)
	local steps = math.min(6, best.s + (if best.m > 1 then 1 else 0) + (if tier >= 5 then 1 else 0))
	if quick then
		steps = math.min(steps, 2)
	end
	for step = 1, steps do
		if skipped then
			break
		end
		local tierNow = math.min(best.s, if quick and step == steps then best.s else step)
		local info = Config.Sizes[tierNow]
		local last = step == steps
		local goal = (0.9 + (info.scale - 1) * 0.62) * big
		local before, oddsFrom = scaleNow, shownOdds
		shownOdds = if last then best.oneIn else animal.odds * info.base
		local side = if step % 2 == 0 then 1 else -1
		-- You dash in from wherever the last hit left you, over the top of the blast, and hit it from the other side.
		local leave, arrive = if boxer then boxer.root.CFrame else spotNow, stand(-side)
		Sound.play("swing", 0.9 + step * 0.05, 0.4)
		during(math.max(0.16, 0.3 - step * 0.025), function(t)
			local e = t ^ 1.6
			if boxer then
				boxer.root.CFrame = leave:Lerp(arrive, e) + v(0, math.sin(t * math.pi) * (2 + scaleNow * 2.4), 0)
			end
			strike(math.max(0, (t - 0.7) / 0.3), -side)
			camera(-2 * t)
		end)
		if boxer then
			boxer.root.CFrame = arrive
		end
		strike(1, -side)
		local color = if last and best.m > 1 then mutation.glow else info.color
		Sound.punch(0.4 + step / steps * 0.6)
		Sound.play("crack", 1.1 - step * 0.05, 0.5)
		Sound.play("ping", 2 ^ (({ 0, 2, 4, 7, 9, 12 })[step] / 12) * 0.8, 0.3)
		kick(6 + step * 2.4)
		crack(box, step / steps, if last and best.m > 1 then mutation.glow else color)
		local touch = center + v(-side * 4 * scaleNow, 0, 2.6 * scaleNow)
		Fx.flash(touch, C.White, 7 + step * 2, 0.16)
		Fx.ring(ground + v(0, 0.4, 0), color, (22 + step * 7) * math.max(1, big), 0.6, nil, 0.7 + step * 0.12)
		Fx.swirl(center, color, 8 * goal, 2)
		Fx.slash(center, C.White, 7 * goal + 3, side)
		Fx.slash(center, color, 9 * goal + 4, -side)
		Fx.spikes(touch + v(0, 0, 1), C.White, 3.4 * goal + 2, 0.26)
		Fx.smoke(touch, 3 + step // 2, 1.6 * goal + 0.6, 4 * goal + 3)
		Fx.bricks(touch, { box.PrimaryPart.Color, color }, 4 + step * 2, 16 + step * 3, 0.5 + goal * 0.3, 0.2)
		Fx.burst(center, { color, C.White }, 12 + step * 4, 24 + step * 5, 1 + step * 0.12)
		Fx.shake(0.5 + step * 0.22, 0.35)
		if last and best.m > 1 then
			for _, p in box:GetChildren() do
				if p:IsA("BasePart") and p.Name ~= "Crack" then
					shade(p, mutation.color, mutation.glow)
				end
			end
		end
		if last and tier >= 2 and not quick then
			Sky.force("galaxy")
		end
		during(0.05 + step * 0.008, camera) -- held for a blink on contact
		if tierNow > 1 then
			sizeLabel.Text, sizeLabel.TextColor3 = string.upper(info.name) .. "!", info.color
			sizePop(1.9)
		end
		if last and best.m > 1 then
			sizeLabel.Text, sizeLabel.TextColor3 = string.upper(`{mutation.name} {info.name}!`), mutation.glow
			sizePop(2.2)
		end
		local title = Rules.catch(shownOdds)
		if title > 0 then
			catchLabel.Text, catchLabel.TextColor3 = Config.Catches[title].name, Config.Catches[title].color
			catchPop(1.7)
		end
		during(if last then 0.75 else 0.42, function(t)
			local wobble = math.sin(t * 22) * (1 - t) * 0.16
			scaleNow = before + (goal - before) * (1 - (1 - t) ^ 3) * (1 + math.sin(t * math.pi) * 0.14)
			setBox(scaleNow, wobble * side)
			if boxer then -- the blast throws you back a little, and you land on your feet
				boxer.root.CFrame = stand(-side, t * 2.2) + v(0, math.sin(math.min(1, t * 1.4) * math.pi) * 1.6, 0)
			end
			strike(1 - math.min(1, t * 1.5), -side)
			local n = oddsFrom + (shownOdds - oddsFrom) * math.min(1, t * 1.6)
			oneIn.Text = `[1 in {Format.commas(n)}]`
			oneIn.TextColor3 = if title > 0 then Config.Catches[title].color else C.White
			camera()
		end)
		scaleNow = goal
	end
	glove:Destroy()

	-- It rocks on the grass, faster and faster, with light pouring out of every crack. Something wants out.
	if not skipped and not quick then
		oneIn.Visible, sizeLabel.Visible = false, false
		crack(box, 1, if best.m > 1 then mutation.glow else rare.color)
		local knock = 0
		during(0.95, function(t, now)
			local fast = 9 + t * 26
			box:PivotTo(cf(ground + v(0, math.abs(math.sin(now * fast)) * 0.35 * big * t, 0)) * ang(math.sin(now * fast * 0.7) * 0.03, 0, math.sin(now * fast) * (0.05 + t * 0.1)))
			if now > knock then
				knock = now + 0.27 - t * 0.17
				Sound.play("crack", 1 + t * 0.35, 0.35 + t * 0.3)
				Fx.bricks(center + v(0, 1, 3 * scaleNow), { box.PrimaryPart.Color }, 2, 14, 0.5 + 0.3 * scaleNow, 0.2)
				Fx.shake(0.15 + t * 0.35, 0.15)
				Input.rumble(0.2 + t * 0.4, 0.1)
			end
			lens = 60 - t * 12 -- the camera leans in
			camera()
		end)
	end

	-- 5. Lights out for the rarest ones
	if tier >= 4 and not skipped and not quick then
		blackout(0, 0.35)
		oneIn.Visible, sizeLabel.Visible, catchLabel.Visible = false, false, false
		-- One point of light in the dark. It beats like a heart, a thin ring leaves it every time, and each beat is bigger.
		local glow = if best.m > 1 then mutation.glow else rare.color
		local K = Kit.k
		local home = make("Frame", { Name = "Heart", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, ZIndex = 34, Parent = stage })
		local lights = {}
		for i, share in { 1, 0.62, 0.34 } do
			lights[i] = make("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Image = require(Shared.Art).glow or "", ImageColor3 = glow:Lerp(C.White, (i - 1) * 0.5), ZIndex = 34, Parent = home })
			lights[i]:SetAttribute("Share", share)
		end
		local function size(px)
			for _, light in lights do
				local s = px * light:GetAttribute("Share") * K
				light.Size = UDim2.fromOffset(s, s)
			end
		end
		size(0)
		for beat = 1, 4 do
			if skipped then
				break
			end
			Sound.play("heart", 0.9 + beat * 0.06, 0.5 + beat * 0.12)
			Input.rumble(0.3 + beat * 0.12, 0.12)
			local hoop = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, ZIndex = 33, Parent = home }, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }), make("UIStroke", { Thickness = 2.5 * K, Color = glow, Transparency = 0.2 }) })
			Kit.tween(hoop, 0.9, { Size = UDim2.fromOffset(1100 * K, 1100 * K) })
			Kit.tween(hoop.UIStroke, 0.9, { Transparency = 1 })
			during(0.62 - beat * 0.06, function(t)
				size((70 + beat ^ 1.7 * 42) * (1 + math.exp(-t * 7) * 0.7))
			end)
		end
		Sound.play("tunnel", 1, 0.8)
		during(0.22, function(t)
			size(520 + t ^ 2 * 2600)
		end)
		home:Destroy()
	end

	-- 6. The reveal. First a split second of pure white with its shadow bursting out of speed lines.
	skipped = false
	local function silhouette()
		local Art = require(Shared.Art)
		local page = make("Frame", { Name = "Shadow", Size = UDim2.new(1, 600, 1, 600), Position = UDim2.fromOffset(-300, -300), BackgroundColor3 = rgb(4, 6, 14), ZIndex = 36, Parent = stage })
		local hue = (if best.m > 1 then mutation.glow else rare.color):Lerp(C.White, 0.15)
		local lines = make("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = Art.rush or "", ImageColor3 = hue, ImageTransparency = 0.45, ZIndex = 36, Parent = page })
		local halo = make("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(900 * Kit.k, 900 * Kit.k), BackgroundTransparency = 1, Image = Art.glow or "", ImageColor3 = hue, ZIndex = 36, Parent = page })
		local span = 560 * Kit.k
		local hoop = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(span * 0.5, span * 0.5), BackgroundTransparency = 1, ZIndex = 36, Parent = page }, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Kit.stroke(13 * Kit.k, hue) })
		local shape = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(span * 1.05, span * 1.05), BackgroundTransparency = 1, ZIndex = 37, Parent = page })
		if Art["pet_" .. best.a] then
			make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = Art["pet_" .. best.a], ImageColor3 = rgb(0, 0, 0), ScaleType = Enum.ScaleType.Fit, ZIndex = 37, Parent = shape })
		else
			local view = Kit.viewport(ModelLibrary.build(best.a), { ZIndex = 37, Parent = shape }, 200, 8)
			view.ImageColor3 = rgb(0, 0, 0)
		end
		_ = halo
		Sound.play("slam", 1, 0.9)
		during(0.62, function(t)
			local e = 1 - (1 - t) ^ 4
			shape.Size = UDim2.fromOffset(span * (0.5 + e * 0.5 + t * 0.14), span * (0.5 + e * 0.5 + t * 0.14))
			hoop.Size = UDim2.fromOffset(span * (0.3 + e * 0.85), span * (0.3 + e * 0.85))
			lines.Size = UDim2.fromScale(1 + t * 0.35, 1 + t * 0.35)
			lines.Rotation = math.floor(t * 12) % 2 * 3
		end)
		page:Destroy()
	end
	if tier >= 2 and not quick then
		oneIn.Visible, sizeLabel.Visible, catchLabel.Visible = false, false, false
		black.BackgroundTransparency = 1
		silhouette()
		skipped = false
	end
	local flash = make("Frame", { Size = UDim2.new(1, 600, 1, 600), Position = UDim2.fromOffset(-300, -300), BackgroundColor3 = C.White, BackgroundTransparency = if State.setting("reduced") then 0.8 else 0.25, ZIndex = 37, Parent = stage })
	Kit.tween(flash, 0.3, { BackgroundTransparency = 1 })
	black.BackgroundTransparency = 1
	oneIn:Destroy()
	sizeLabel:Destroy()
	catchLabel:Destroy()
	burst(box, ground, scaleNow) -- it hatches right here, where it was hit
	Sound.play("hatch", 1, 0.8)
	task.delay(0.35, Sound.play, "win", 1, 0.5)
	if tier >= 4 then
		task.delay(0.5, Sound.play, "cheer", 1, 0.5)
	end
	kick(14)
	-- It bursts: a ball of fire, clouds rolling out of it, and the shell in pieces.
	Fx.flash(center + v(0, 2, -2), rgb(255, 150, 40), 26 * big, 0.32)
	Fx.flash(center + v(0, 2, 0), rgb(255, 232, 150), 15 * big, 0.2)
	Fx.smoke(center, 9, 5 * big, 15 * big)
	Fx.bricks(center, { rare.color, rare.color:Lerp(C.Ink, 0.3), rgb(236, 232, 246) }, 16, 30, 1.4, 0.2)
	Fx.shake(0.9, 0.4)
	Fx.confetti(center + v(0, 3, 0), 26 + tier * 9)
	Fx.burst(center, { rare.color, C.White, C.Gold }, 20 + tier * 4, 34, 1.4)
	local star = Rig.new(best.a, { scale = Rules.scale(best.a, best.s, 58, (ModelLibrary.bounds(best.a))), mutation = best.m })
	star.model.Parent = workspace
	local _, extent = star.model:GetBoundingBox()
	local tall = math.max(extent.Y, extent.X * 0.75, extent.Z * 0.55)
	local stopRays = Fx.beams(ground + v(0, tall * 0.55, 0), C.White:Lerp(if best.m > 1 then mutation.glow else rare.color, 0.25), tall * 3.4 + 20, 26)
	Sky.grade({ Brightness = -0.03, Contrast = 0.2, Saturation = 0.3 })
	Fx.ring(ground + v(0, 0.4, 0), if best.m > 1 then mutation.glow else rare.color, tall * 2.2 + 8, 0.8, nil, 3)
	Fx.dust(ground + v(0, 0.8, 0), 12, math.min(2.4, tall * 0.08 + 1))
	local title = string.upper(Rules.title(best))
	local name = words("", if #title > 26 then 52 else 68, 0.74, if best.m > 1 then mutation.glow else rare.color)
	local rarity = words("", 32, 0.815, rare.color)
	local cash = words("", 38, 0.872, rgb(110, 255, 80))
	local chance = words(`1 in {Format.commas(best.oneIn)}`, 34, 0.055, if tier > 0 then Config.Catches[tier].color else C.White)
	if tier > 0 then
		words(Config.Catches[tier].name, 42, 0.115, Config.Catches[tier].color)
	end
	if #result.results > 1 then
		words(`TRIPLE PUNCH: also caught {Rules.title(result.results[2])} and {Rules.title(result.results[3])}`, 18, 0.165, C.White)
	end
	if best.isNew then
		local new = words("NEW!", 44, 0.68, C.Gold, { Rotation = 12, Position = UDim2.fromScale(0.78, 0.67), Size = UDim2.fromOffset(180, 60) })
		new.Name = "New"
	end
	ask("CONTINUE")
	local typed, sparkle = 0, 0
	local function pose(now)
		local drop = math.max(0, 1 - now * 3.2)
		Rig.pose(star, cf(ground + v(0, drop ^ 2 * 9 + math.abs(math.sin(now * 3)) * 0.5, 0)) * ang(0, math.pi + math.sin(now * 0.9) * 0.4, 0), "idle", now)
		if now > 0.35 and now < 2.95 then -- it shows off the moment it bursts out
			Rig.act(star, cf(ground) * ang(0, math.pi, 0), "roar", now - 0.35, 2.6, now)
		end
		local far = tall * 1.95 + 9 + math.max(0, 1 - now * 1.6) ^ 2 * 14 -- the camera is still arriving as it lands
		look(ground + v(math.sin(now * 0.35) * far * 0.2, tall * 0.35 + 2.4, far + 6 * drop), ground + v(0, tall * 0.46, 0), 62)
		local count = math.min(#title, math.floor(now * 30))
		if count > typed then
			typed = count
			name.Text = string.sub(title, 1, typed)
			if typed % 2 == 0 then
				Sound.play("type", 1 + math.random() * 0.15, 0.4)
			end
		end
		if now > #title / 30 + 0.1 and rarity.Text == "" then
			rarity.Text, cash.Text = rare.name, `+{Format.cash(best.income)}/s`
			Sound.play("cash", 1, 0.45)
		end
		if now > sparkle then
			sparkle = now + 0.22
			Fx.glint(ground + v(math.random(-10, 10), math.random(2, 16), math.random(-4, 6)), 2.4, C.White, 0.6)
		end
	end
	local started = os.clock()
	local hold = if quick then 1.9 else 60
	while not (skipped and os.clock() - started > 0.35) and os.clock() - started < hold do
		if skipped then
			skipped = false
		end
		pose(os.clock() - started)
		RunService.RenderStepped:Wait()
	end

	-- Clean up
	listening, skipped = false, false
	stopRays()
	star.model:Destroy()
	Sky.grade(nil)
	Sky.force(nil)
	for _, item in trash do
		item:Destroy()
	end
	if boxer then
		boxer.done()
	end
	for _, child in stage:GetChildren() do
		if child.Name == "TextLabel" and child ~= skipLabel or child.Name == "New" or child.Name == "Reels" or child.Name == "Luck" then
			child:Destroy()
		end
	end
	flash:Destroy()
	stage.Visible = false
	Music.ducked = false
	workspace.CurrentCamera.FieldOfView = 70
	return best
end

-- Scenes around the game ---------------------------------------------------
local function clean()
	for _, child in stage:GetChildren() do
		if child ~= skipLabel and child ~= black then
			child:Destroy()
		end
	end
end
local function whiteout(strength)
	local flash = make("Frame", { Name = "Flash", Size = UDim2.new(1, 4000, 1, 4000), Position = UDim2.fromOffset(-2000, -2000), BackgroundColor3 = C.White, BackgroundTransparency = if State.setting("reduced") then 0.75 else 1 - strength, ZIndex = 37, Parent = stage })
	Kit.tween(flash, 0.55, { BackgroundTransparency = 1 })
	task.delay(0.6, function()
		flash:Destroy()
	end)
end
local function smooth(t)
	return t * t * (3 - 2 * t)
end
-- Flies the camera from one view to another. Each view is { eye, target, field of view }.
local function fly(seconds, a, b, extra)
	during(seconds, function(t, now)
		local e = smooth(t)
		look(a[1]:Lerp(b[1], e), a[2]:Lerp(b[2], e), a[3] + (b[3] - a[3]) * e)
		if extra then
			extra(t, now)
		end
	end)
end
-- Sets up and tidies away one scene. The player stands still while it plays.
local function scene(fn, early)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if (not root and not early) or stage.Visible then
		return
	end
	local camera = workspace.CurrentCamera
	local held = root ~= nil and root.Anchored
	stage.Visible, skipped, listening, skipLabel.Visible = true, false, true, true
	black.BackgroundTransparency = 1
	if root then
		root.Anchored = true
	end
	Music.ducked = true
	ask("SKIP")
	local ok, problem = pcall(fn, root)
	clean()
	black.BackgroundTransparency = 1
	listening, skipped, stage.Visible = false, false, false
	Sky.force(nil)
	Music.ducked = false
	root = root or (player.Character and player.Character:FindFirstChild("HumanoidRootPart"))
	if root and root.Parent then
		root.Anchored = held
		camera.CFrame = CFrame.lookAt((root.CFrame * cf(0, 9, 18)).Position, root.Position + v(0, 3, 0))
	end
	camera.CameraType, camera.FieldOfView = Enum.CameraType.Custom, 70
	if not ok then
		warn(problem)
	end
end

-- The opening: one slow glide over the pens with the name of the game, then down to you. Nothing else.
-- ready() is called once the first frame is up, so the black can lift.
function Cinematic.welcome(ready)
	scene(function()
		local Art = require(Shared.Art)
		local line = Config.Hub.Length - Config.PenSize.Depth
		local function glide(t)
			look(v(-40 + 30 * t, 34 - 6 * t, line - 88 + 8 * t), v(0, 17, line + 14), 72)
		end
		skipLabel.Visible = false
		glide(0)
		RunService.RenderStepped:Wait()
		if ready then
			ready()
		end
		local holder = make("Frame", { Name = "Logo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(800 * Kit.k, 469 * Kit.k), BackgroundTransparency = 1, ZIndex = 36, Parent = stage })
		if Art.logo then
			make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = Art.logo, ScaleType = Enum.ScaleType.Fit, ZIndex = 36, Parent = holder })
		else
			Kit.text("BOX AN", 110 * Kit.k, { Position = UDim2.fromScale(0, 0.1), Size = UDim2.fromScale(1, 0.32), ZIndex = 36, Parent = holder }, 10)
			Kit.text("ANIMAL!", 160 * Kit.k, { Position = UDim2.fromScale(0, 0.44), Size = UDim2.fromScale(1, 0.4), TextColor3 = C.Gold, ZIndex = 36, Parent = holder }, 12)
		end
		local zoom = make("UIScale", { Scale = 0, Parent = holder })
		Kit.tween(zoom, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
		Sound.play("win", 1, 0.6)
		during(2.3, glide)
		Kit.tween(zoom, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		local root, patience = nil, os.clock()
		repeat -- a slow phone may still be putting the player together
			root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not root then
				RunService.RenderStepped:Wait()
			end
		until root or os.clock() - patience > 8
		if root then
			local at = root.CFrame
			fly(0.9, { workspace.CurrentCamera.CFrame.Position, v(0, 17, line + 14), 72 }, { (at * cf(0, 9, 18)).Position, at.Position + v(0, 3, 0), 70 })
		end
	end, true)
end

-- Somewhere new is in reach: fly through its gate.
function Cinematic.zone(n: number)
	local zone = Config.Zones[n]
	scene(function()
		local z = -(n - 1) * Config.Lane.ZoneLength
		black.BackgroundTransparency = 0
		blackout(1, 0.3)
		Sound.play("bass", 0.6, 0.6)
		fly(1.1, { v(0, 9, z + 92), v(0, 30, z), 58 }, { v(0, 12, z + 62), v(0, 30, z), 62 })
		if not skipped then
			whiteout(0.45)
			Sound.play("win", 1, 0.6)
			Fx.shake(0.9, 0.4)
			Fx.ring(cf(0, 28, z + 6), zone.top, 46, 0.8, ang(math.pi / 2, 0, 0), 5)
			for _, s in { -1, 1 } do
				Fx.burst(v(s * 50, 40, z + 6), { zone.top, C.White, C.Gold }, 20, 36, 1.8)
			end
			Fx.confetti(v(0, 46, z + 20), 40)
		end
		local _, popA = words("NEW ZONE", 46, 0.27, C.White)
		local _, popB = words(zone.name, 92, 0.4, zone.top)
		popA(2)
		popB(2.6, 0.28)
		fly(1.9, { v(0, 12, z + 62), v(0, 30, z), 62 }, { v(0, 17, z + 16), v(0, 14, z - 70), 76 })
		clean()
		fly(0.9, { v(0, 17, z + 16), v(0, 14, z - 70), 76 }, { v(0, 17, z - 34), v(0, 14, z - 130), 84 }, function(t)
			black.BackgroundTransparency = 1 - math.max(0, t - 0.6) * 2.5
		end)
	end)
end

-- New gloves: hold them up to the sky.
function Cinematic.glove(tier: number)
	local info = Config.Gloves[tier]
	scene(function(root)
		local boxer = double()
		if not boxer then
			return
		end
		task.delay(0.75, Sound.play, "shine", 1, 0.7)
		local home = root.CFrame
		boxer.root.CFrame = home
		local glove = Gloves.build(tier, 0.85)
		glove.Parent = workspace
		local top = (home * cf(0.9, 5.4, -0.6)).Position
		local stop = Fx.rays((home * cf(0.9, 5.4, 2)).Position, info.trim, 11, 12)
		Sound.play("swing", 0.7, 0.5)
		local shown = false
		during(2.5, function(t, now)
			local e = math.min(1, smooth(math.min(1, t * 3.2)))
			boxer.pose("RightShoulder", ang(math.rad(172 * e), 0, math.rad(-8 * e)))
			boxer.pose("LeftShoulder", ang(0, 0, math.rad(-18 * e)))
			glove:PivotTo(cf(home.Position:Lerp(top, e)) * ang(0, now * 2.6, 0) * ang(math.pi / 2, 0, 0))
			local a = -0.55 + t * 1.1
			look((home * ang(0, a, 0) * cf(0, 2 + e, -13 + t * 1.5)).Position, (home * cf(0, 2.4, 0)).Position, 62 - t * 8)
			if e >= 1 and not shown then
				shown = true
				whiteout(0.35)
				Sound.chime(7, 1)
				Fx.glint(top, 9, C.White, 0.7)
				Fx.ring(cf(top), info.trim, 10, 0.6, ang(math.pi / 2, home.Rotation.Y, 0), 1.4)
				Fx.burst(top, { info.trim, C.Gold, C.White }, 18, 20, 0.8)
				local _, popA = words("NEW GLOVES", 40, 0.74, C.White)
				local _, popB = words(string.upper(info.name), 72, 0.84, C.Gold)
				popA(1.8)
				popB(2.2)
			end
		end)
		stop()
		glove:Destroy()
		boxer.done()
	end)
end

-- Rebirth: float up in a pillar of light, then come down like a hammer.
function Cinematic.rebirth(count: number)
	scene(function(root)
		local boxer = double()
		if not boxer then
			return
		end
		local home = root.CFrame
		local floor = home.Position - v(0, 2.7, 0)
		local pillar = Fx.part(v(90, 7, 7), cf(floor + v(0, 45, 0)) * ang(0, 0, math.pi / 2), C.Gold, { Shape = Enum.PartType.Cylinder, Transparency = 0.6 })
		local core = Fx.part(v(90, 3.4, 3.4), cf(floor + v(0, 45, 0)) * ang(0, 0, math.pi / 2), C.White, { Shape = Enum.PartType.Cylinder, Transparency = 0.35 })
		Sky.force("galaxy")
		Sound.play("bass", 0.45, 0.8)
		local pulse = 0
		during(2, function(t, now)
			local e = smooth(t)
			boxer.root.CFrame = home * cf(0, e * 13, 0) * ang(0, now * now * 5, 0)
			boxer.pose("RightShoulder", ang(0, 0, math.rad(95 * e)))
			boxer.pose("LeftShoulder", ang(0, 0, math.rad(-95 * e)))
			pillar.Size = v(90, 7 + math.sin(now * 20) * 0.8, 7 + math.sin(now * 20) * 0.8)
			look((home * ang(0, 0.5 + t * 1.4, 0) * cf(0, 1 + e * 5, -17 + e * 2)).Position, home.Position + v(0, 1 + e * 11, 0), 64)
			if now > pulse then
				pulse = now + 0.24
				Fx.ring(cf(floor + v(0, 0.4, 0)), if math.floor(now * 4) % 2 == 0 then C.Gold else C.White, 13, 0.7, nil, 1.4)
				Fx.swirl(boxer.root.Position, C.Gold, 5, 1)
			end
		end)
		during(0.22, function(t)
			boxer.root.CFrame = home * cf(0, 13 * (1 - t * t), 0)
			boxer.pose("RightShoulder", ang(math.rad(170 * (1 - t)), 0, 0))
			boxer.pose("LeftShoulder", ang(0, 0, 0))
			look((home * cf(7, 2, -16)).Position, home.Position + v(0, 2 + 9 * (1 - t), 0), 64)
		end)
		pillar:Destroy()
		core:Destroy()
		whiteout(0.9)
		Sound.punch(1)
		Sound.play("win", 0.9, 0.6)
		Fx.cracks(floor + v(0, 0.35, 0), 15)
		Fx.shake(2, 0.6)
		Fx.ring(cf(floor + v(0, 0.4, 0)), C.Gold, 54, 1, nil, 5)
		Fx.confetti(home.Position + v(0, 5, 0), 70)
		local _, popA = words(`REBIRTH {count}!`, 104, 0.3, C.Gold)
		local _, popB = words("Everything earns faster now", 34, 0.42, C.White)
		popA(3, 0.3)
		popB(1.6)
		boxer.pose("RightShoulder", ang(math.rad(165), 0, 0))
		during(1.9, function(t)
			look((home * cf(7 - t * 3, 1.4 + t, -16 + t * 4)).Position, home.Position + v(0, 1.6, 0), 60)
		end)
		boxer.done()
	end)
end

-- Frostmaw drops into its cave.
function Cinematic.boss(rig, at: Vector3, tall: number)
	scene(function()
		rig.scene = true
		local face = CFrame.lookAt(at, at + v(0, 0, 10))
		local front = at + v(0, 0, 1) * (tall * 1.95)
		black.BackgroundTransparency = 0
		blackout(1, 0.5)
		Rig.pose(rig, face * cf(0, 90, 0), "still", 0)
		Sound.play("bass", 0.4, 0.8)
		fly(0.9, { front + v(-14, 4, 8), at + v(0, 26, 0), 62 }, { front + v(-9, 3, 4), at + v(0, 34, 0), 66 })
		during(0.3, function(t)
			Rig.pose(rig, face * cf(0, 90 * (1 - t * t), 0), "still", 0)
			look(front + v(-9, 3, 4), at + v(0, 34 - 22 * t, 0), 66)
		end)
		Sound.punch(1)
		Sound.play("thud", 0.5, 1)
		Fx.cracks(at + v(0, 0.3, 0), 26)
		Fx.ring(cf(at + v(0, 0.5, 0)), C.Cyan, 60, 0.9, nil, 6)
		Fx.burst(at + v(0, 4, 0), { C.White, C.Cyan }, 30, 50, 2.4)
		Fx.shake(2.4, 0.7)
		local named = false
		during(2.6, function(t, now)
			Rig.act(rig, face, "roar", now, 2.6, now)
			local e = smooth(t)
			look(front + v(-9 + e * 9, 3 + e * 4, 4 - e * 5), at + v(0, tall * 0.5 + e * 3, 0), 66 - e * 12)
			if now > 0.45 and not named then
				named = true
				whiteout(0.3)
				Fx.shake(1.4, 1)
				Sound.play("roar", 0.7, 1)
				local _, popA = words("FROSTMAW", 116, 0.76, C.Cyan)
				local _, popB = words("GUARDIAN OF THE FROST CAVERN", 30, 0.87, C.White)
				popA(2.8, 0.25)
				popB(1.5)
			end
		end)
		rig.scene = nil
	end)
	rig.scene = nil
end

-- Frostmaw goes down: time crawls on the last punch, it topples, and crystals rain.
function Cinematic.victory(rig, at: Vector3, tall: number)
	scene(function(root)
		rig.scene = true
		local face = CFrame.lookAt(at, at + v(0, 0, 10))
		local chin = at + v(0, tall * 0.55, 8)
		local boxer = double()
		if boxer then
			boxer.root.CFrame = cf(at + v(0, tall * 0.42, 15)) * ang(0, 0, 0)
			boxer.pose("RightShoulder", ang(math.rad(165), 0, 0))
			boxer.pose("LeftShoulder", ang(math.rad(-40), 0, math.rad(-20)))
		end
		whiteout(0.9)
		Sound.punch(1)
		Fx.spikes(chin, C.Gold, 20, 0.9)
		Fx.slash(chin, C.White, 20, 1)
		during(1, function(t) -- the slow one
			Rig.pose(rig, face * cf(0, t * 1.5, -t * 2) * ang(t * 0.16, 0, 0), "still", 0)
			if boxer then
				boxer.root.CFrame = cf(at + v(0, tall * 0.42 + t * 2.4, 15 + t)) * ang(0, t * 0.3, 0)
			end
			look(at + v(50 - t * 6, tall * 0.5, 40 - t * 4), at + v(0, tall * 0.5, 6), 56 - t * 8)
		end)
		if boxer then
			boxer.done()
		end
		Sound.play("swing", 0.5, 0.8)
		during(0.75, function(t) -- over it goes
			Rig.pose(rig, face * cf(0, math.sin(t * math.pi) * 12, -14 * t) * ang(t * math.pi * 0.5, 0, 0), "still", 0)
			look(at + v(58, 12 + t * 6, 30), at + v(0, 14 - t * 6, -8 * t), 62)
		end)
		Sound.play("thud", 0.45, 1)
		Fx.shake(2.4, 0.7)
		Fx.cracks(at + v(0, 0.3, -18), 26)
		Fx.dust(at + v(0, 1, -18), 16, 4)
		Fx.ring(cf(at + v(0, 0.5, -14)), C.Cyan, 60, 0.9, nil, 6)
		Fx.bricks(at + v(0, 3, -16), { C.Cyan, C.White, rgb(120, 190, 255) }, 40, 46, 2.4, at.Y)
		local _, pop = words("KNOCKOUT!", 130, 0.3, C.Gold, { Rotation = -4 })
		pop(2.8, 0.25)
		local rain = 0
		during(2.3, function(t, now)
			Rig.pose(rig, face * cf(0, 0, -14) * ang(math.pi * 0.5, 0, 0), "still", 0)
			local a = 1.25 + t * 0.9
			look(at + v(math.sin(a) * 58, 22 - t * 5, math.cos(a) * 58), at + v(0, 8, -6), 60)
			if now > rain then
				rain = now + 0.12
				Fx.bricks(at + v(math.random(-26, 26), 44, math.random(-20, 26)), { rgb(190, 110, 255), C.Cyan }, 2, 6, 2.2, at.Y)
				Fx.confetti(at + v(math.random(-20, 20), 26, 0), 4)
			end
		end)
		rig.scene = nil
	end)
	rig.scene = nil
end

-- A whole new kind of punching bag: the old one shakes itself to pieces and the new one drops in.
function Cinematic.bag(plot, look2, name: string)
	-- Looked up now: another upgrade may have swapped the bag while this waited its turn.
	local stand = plot:FindFirstChild("BagStand")
	local bag = stand and stand:FindFirstChild("Bag")
	if not bag then
		return
	end
	scene(function()
		local middle, size = bag:GetBoundingBox()
		local base = v(middle.Position.X, 0, middle.Position.Z)
		local tall = math.max(14, middle.Position.Y + size.Y / 2 + 2)
		local glow = look2.glow
		-- The server has already swapped the bag, so it hides behind a pillar of light until the big moment.
		local column = Fx.part(v(tall * 2, 11, 11), cf(base + v(0, tall, 0)) * ang(0, 0, math.pi / 2), glow, { Shape = Enum.PartType.Cylinder, Transparency = 0.05 })
		local fire = Fx.fire(base + v(0, 0.1, 0), 9, glow, 4)
		Sound.play("riser", 1.2, 0.5)
		during(0.95, function(t, now)
			column.Size = v(tall * 2, 11 + math.sin(now * 40) * 0.7, 11 + math.sin(now * 40) * 0.7)
			fire.tall = 4 + t * 9
			look(base + v(16 - t * 9, 6 + t * 3, -30 + t * 4), base + v(0, tall * 0.5, 0), 62 - t * 6)
		end)
		column:Destroy()
		whiteout(0.9)
		Sound.punch(1)
		Sound.play("level", 1, 0.8)
		Fx.pillar(base, glow, 14, 0.9)
		Fx.ring(cf(base + v(0, 0.5, 0)), glow, 34, 0.8, nil, 3)
		Fx.bricks(base + v(0, tall * 0.5, 0), { look2.main, look2.band, glow }, 34, 34, 1.5, 0)
		Fx.shake(1.5, 0.5)
		local stop = Fx.beams(base + v(0, tall * 0.5, 0), C.White:Lerp(glow, 0.4), 50, 18)
		local _, popA = words("NEW BAG!", 44, 0.7, C.White)
		local _, popB = words(name, 84, 0.81, glow)
		popA(1.8)
		popB(2.6, 0.28)
		during(2, function(t)
			fire.tall = 13 * (1 - t) ^ 2
			local a = -0.5 + t * 1
			look(base + v(math.sin(a) * 27, 7, -math.cos(a) * 27), base + v(0, tall * 0.48, 0), 60)
		end)
		stop()
		fire.stop()
	end)
end

-- A present from the game: it drops, wobbles and bursts open.
function Cinematic.gift(title: string, reward: string)
	scene(function(root)
		-- Plays toward the middle of the lawn, so no wall, pen or animal is ever in the camera's way.
		local here, lawn = root.Position * v(1, 0, 1), v(0, 0, 66)
		local facing = if (lawn - here).Magnitude > 14 then CFrame.lookAt(here, lawn) else CFrame.lookAt(here, here + v(1, 0, 0))
		local at = (facing * cf(0, 0, -11)).Position
		local box = makeBox(rgb(255, 60, 150), rgb(255, 214, 60))
		box:ScaleTo(0.7)
		local yaw = facing.Rotation
		local function from(x, y, z)
			return at + (yaw * cf(x, y, z)).Position
		end
		during(0.4, function(t)
			box:PivotTo(cf(at + v(0, (1 - t * t) * 40, 0)) * ang(t * 3, t * 4, 0))
			look(from(7, 5, -19), at + v(0, 3 + 20 * (1 - t), 0), 62)
		end)
		Sound.play("thud", 1, 0.8)
		Fx.dust(at + v(0, 0.6, 0), 9, 1.8)
		Fx.ring(cf(at + v(0, 0.4, 0)), C.White, 15, 0.45, nil, 1.6)
		Fx.shake(0.7, 0.25)
		for knock = 1, 2 do
			Sound.play("crack", 0.8 + knock * 0.2, 0.7)
			during(0.34, function(t)
				box:PivotTo(cf(at + v(0, math.sin(t * math.pi) * 2.2, 0)) * ang(0, t * 0.6, math.sin(t * 24) * 0.16 * (1 - t)))
				look(from(7 - knock, 5, -18 + knock), at + v(0, 3, 0), 60 - knock * 3)
			end)
		end
		box:Destroy()
		whiteout(0.7)
		Sound.play("win", 1.1, 0.6)
		Fx.bricks(at + v(0, 4, 0), { rgb(255, 60, 150), rgb(255, 214, 60), C.White }, 26, 34, 1.5, 0)
		Fx.confetti(at + v(0, 5, 0), 46)
		Fx.pillar(at, C.Gold, 7, 0.7)
		local stop = Fx.beams(at + v(0, 5, 0), C.White:Lerp(C.Gold, 0.5), 34, 16)
		local _, popA = words(title, 82, 0.4, C.Gold)
		local _, popB = words(reward, if #reward > 34 then 34 else 46, 0.54, C.White)
		popA(2.6, 0.26)
		popB(1.7)
		during(1.7, function(t)
			look(from(5 - t * 9, 6, -19), at + v(0, 4.5, 0), 58)
		end)
		stop()
	end)
end

-- Something rare moves in: the camera swings through the pen to meet it.
function Cinematic.arrival(at: Vector3, tall: number, glow, name: string, line: string)
	scene(function(root)
		local out = Vector3.new(0, 0, -1)
		local far = tall * 1.9 + 18
		Sound.play("riser", 1.3, 0.35)
		fly(0.7, { (root.CFrame * cf(0, 9, 18)).Position, at, 70 }, { at + out * far + v(far * 0.5, tall * 0.25 + 3, 0), at, 62 })
		Fx.ring(cf(v(at.X, 0.5, at.Z)), glow, tall + 10, 0.8, nil, 2.4)
		Fx.pillar(v(at.X, 0, at.Z), glow, math.min(18, tall * 0.5 + 3), 0.9)
		Fx.confetti(at, 24)
		Sound.chime(6, 1)
		local _, popA = words(name, if #name > 24 then 46 else 62, 0.78, glow)
		local _, popB = words(line, 30, 0.87, C.White)
		popA(2.2, 0.25)
		popB(1.5)
		during(1.7, function(t)
			local a = 0.5 - t * 0.9
			look(at + out * far * math.cos(a) + v(math.sin(a) * far, tall * 0.25 + 3 - t * 2, 0), at, 60)
		end)
	end)
end

-- Hatching: the shell is twelve loose pieces round a ball of light. Easing them apart makes glowing cracks.
local function shell(scale)
	local model = ModelLibrary.build("egg", { scale = scale })
	local middle = v(0, 1.32 * scale, 0)
	local list, pieces = {}, {}
	for _, part in model:GetChildren() do -- the bricks are sorted into twelve pieces by name, and a piece moves as one
		if part:IsA("BasePart") then
			local tag = ModelLibrary.split(part.Name)
			local piece = pieces[tag] or { sum = Vector3.zero, n = 0 }
			piece.sum, piece.n, pieces[tag] = piece.sum + part.Position, piece.n + 1, piece
		end
	end
	for _, piece in pieces do
		piece.mid = piece.sum / piece.n
		local out = piece.mid - middle
		piece.out = if out.Magnitude > 0.01 then out.Unit else v(0, 1, 0)
		piece.spin = v(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 14
	end
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local piece = pieces[ModelLibrary.split(part.Name)]
			table.insert(list, { part = part, rest = part.CFrame, mid = piece.mid, near = cf(-piece.mid) * part.CFrame, out = piece.out, spin = piece.spin })
		end
	end
	local light = Fx.part(v(1.7, 2.1, 1.7) * scale, v(0, 0, 0), C.White, { Shape = Enum.PartType.Ball })
	local lamp = make("PointLight", { Range = scale * 5, Brightness = 0, Shadows = false, Parent = light })
	model.Parent = workspace
	return {
		model = model, light = light, lamp = lamp,
		-- gap: how far the pieces have come apart, in egg sizes
		set = function(at, gap)
			for _, one in list do
				one.part.CFrame = at * (one.rest + one.out * gap * scale)
			end
			light.CFrame = at * cf(middle)
		end,
		fling = function(at, now)
			for _, one in list do
				local away = one.out * (20 + math.abs(one.spin.X)) * scale * 0.3 * now + v(0, 14 * now - 34 * now * now, 0)
				one.part.CFrame = at * cf(one.mid + away) * ang(one.spin.X * now, one.spin.Y * now, one.spin.Z * now) * one.near
			end
		end,
	}
end

local SHELL = { rgb(150, 226, 255), rgb(122, 74, 255), C.White, rgb(255, 79, 190), C.Gold }
local TURF = { rgb(96, 190, 62), rgb(74, 160, 50), rgb(140, 98, 62) }
function Cinematic.hatch(list)
	Kit.closeAll()
	scene(function()
		-- On the grass in front of your own pen.
		local pens = game:GetService("ReplicatedStorage"):FindFirstChild("Pens")
		local pen = pens and pens:FindFirstChild(tostring(player:GetAttribute("Plot")))
		local spot = (if pen then pen:GetAttribute("Origin") else cf(0, 0, 60)) * cf(0, 0, -Config.PenSize.Depth / 2 - 30)
		local ground = spot.Position
		local floor = ground.Y
		local function from(x, y, z)
			return (spot * cf(x, y, -z)).Position
		end
		for i, item in list do
			local animal = Animals.ById[item.a]
			local rare = Config.Rarities[animal.rarity]
			local quick = i > 1
			local k = 3.6
			local egg = shell(k)
			local high = k * 2.64
			local middle = ground + v(0, high * 0.5, 0)
			skipped = false
			ask("SKIP")
			local count
			if #list > 1 then
				count = words(`EGG {i} OF {#list}`, 30, 0.09, C.White)
			end
			-- It falls out of the sky like a comet, throwing sparks, and digs in.
			local trail = 0
			during(0.55, function(t, now)
				local at = spot * cf(0, (1 - t * t) * 90, 0) * ang(t * 9, 0, t * 2)
				egg.set(at, 0)
				if now > trail then
					trail = now + 0.04
					Fx.burst(at.Position + v(0, high, 0), { C.White, rgb(130, 220, 255), rgb(60, 150, 255) }, 3, 9, 2)
				end
				look(from(6, 3 + 5 * (1 - t), 29), ground + v(0, high * 0.5 + 62 * (1 - t * t), 0), 68 - t * 6)
			end)
			Sound.play("thud", 0.75, 1)
			Fx.ring(cf(ground + v(0, 0.4, 0)), C.White, 22, 0.55, nil, 2.4)
			Fx.cracks(ground, 11)
			Fx.bricks(ground + v(0, 1, 0), TURF, 16, 26, 1.5, floor)
			Fx.shake(1.3, 0.35)
			during(if quick then 0.22 else 0.5, function(t)
				egg.set(spot * cf(0, math.abs(math.sin(t * math.pi * 2)) * 3.2 * (1 - t), 0) * ang(0, 0, math.sin(t * 9) * 0.2 * (1 - t)), 0)
				look(from(6 - t, 3, 29 - t * 3), middle, 62)
			end)
			-- Every knock from inside opens the cracks, lifts the fire and moves the colour one step nearer to the truth.
			local fire = Fx.fire(ground + v(0, 0.1, 0), 7.5, Config.Rarities[1].color, 0)
			local gap, rays = 0, nil
			local knocks = if quick then 2 else 4
			for knock = 1, knocks do
				if skipped then
					break
				end
				local size = knock / knocks
				local side = if knock % 2 == 0 then 1 else -1
				local hue = Config.Rarities[math.max(1, math.ceil(animal.rarity * size))].color
				during(if quick then 0.14 else 0.48 - knock * 0.09, function(t, now) -- holding its breath: it squeezes together
					egg.set(spot * ang(0, 0, math.sin(now * 40) * 0.012 * size), gap * (1 - t * 0.7))
					look(from(side * (6 - knock), 8 + knock * 0.7, 26 - knock * 2 - t * 2), middle, 62 - knock * 3)
				end)
				Sound.play("crack", 0.72 + size * 0.5, 1)
				Sound.punch(0.35 + size * 0.5)
				Fx.shake(0.5 + size * 1.2, 0.3)
				egg.light.Color, egg.lamp.Color, egg.lamp.Brightness = hue, hue, size * 6
				fire.tint(hue)
				fire.tall = 1.2 + size * 3.6
				Fx.ring(cf(ground + v(0, 0.4, 0)), hue, 12 + size * 12, 0.45, nil, 1 + size)
				Fx.burst(middle, { hue, C.White }, 5 + math.floor(size * 12), 18 + size * 20, 0.9)
				Fx.bricks(middle, SHELL, 2 + math.floor(size * 7), 24, 0.9, floor)
				if size >= 0.5 then
					if rays then
						rays()
					end
					rays = Fx.rays(middle, hue, 14 + size * 14, 12)
				end
				local before, after = gap, 0.02 + size * 0.12
				during(if quick then 0.24 else 0.46, function(t, now)
					gap = before + (after - before) * math.min(1, t * 6)
					egg.set(spot * cf(0, math.sin(math.min(1, t * 1.6) * math.pi) * size * 2.6, 0) * ang(math.sin(now * 47) * 0.08 * (1 - t) * (1 + size * 2), now * 0.5, math.sin(now * 38) * 0.16 * (1 - t) * (1 + size)), gap + math.sin(now * 30) * 0.008)
					look(from(side * (6 - knock), 8 + knock * 0.7, 24 - knock * 2), middle + v(0, size, 0), 54 - knock * 2)
				end)
			end
			-- It tears itself out of the ground, spinning up inside the fire, with broken bits circling it.
			Sound.play("riser", 1, 0.6)
			fire.tint(rare.color)
			local bits = {}
			for n = 1, if Kit.compact then 8 else 14 do
				bits[n] = Fx.part(v(1.3, 0.6, 0.9), spot, SHELL[n % #SHELL + 1], { Material = Enum.Material.Plastic, MaterialVariant = "Studs" })
			end
			during(if quick then 0.45 else 1.15, function(t, now)
				local lift = smooth(t) * 7
				fire.tall, fire.radius = 4.8 + t * 4, 7.5 - t * 1.2
				egg.set(spot * cf(math.sin(now * 70) * 0.2 * t, lift, math.sin(now * 61) * 0.2 * t) * ang(0, t * t * 26, 0), gap + t * t * 0.3)
				egg.lamp.Brightness = 6 + t * 10
				for n, bit in bits do
					local a = n * 2.4 + t * t * 14
					local r = 11 - t * 6.5
					bit.CFrame = spot * cf(math.cos(a) * r, 1 + lift + (n % 5) * 1.9 * (1 - t * 0.4), math.sin(a) * r) * ang(a, a * 1.3, 0)
				end
				look(from(3 * (1 - t), 10 - t * 5, 20 + t * 9), middle + v(0, lift, 0), 48 + t * 20)
			end)
			for _, bit in bits do
				bit:Destroy()
			end
			if rays then
				rays()
			end
			skipped = false
			egg.light:Destroy()
			local burst = middle + v(0, 7, 0)
			local began, sparkle = os.clock(), 0
			whiteout(0.95)
			fire.tall = 0
			Sound.play("hatch", 1, 1)
			Fx.pillar(ground, rare.color, 15, 1.1)
			Fx.flash(burst, rare.color, 40, 0.4)
			Fx.ring(cf(ground + v(0, 0.4, 0)), rare.color, 50, 0.9, nil, 4)
			Fx.ring(cf(burst), C.White, 28, 0.5, spot.Rotation * ang(math.pi / 2, 0, 0), 2)
			Fx.bricks(burst, { SHELL[1], SHELL[2], SHELL[4], rare.color, rare.color }, 46, 40, 1.7, floor)
			Fx.burst(burst, { rare.color, C.White, C.Gold }, 20, 44, 1.5)
			Fx.shake(2, 0.55)
			if animal.rarity >= 6 then
				Sky.force("galaxy")
			end
			-- And there it is: it drops out of the light and lands hard.
			local star = Rig.new(item.a, { scale = math.min(Rules.scale(item.a, 1, 30, (ModelLibrary.bounds(item.a))), 6) })
			star.model.Parent = workspace
			local _, extent = star.model:GetBoundingBox()
			local tall = math.max(extent.Y, extent.X * 0.7, 7)
			local LAND = 0.5
			local stop, landed = nil, false
			ask("CONTINUE")
			while not (skipped and os.clock() - began > 0.9) and os.clock() - began < 9.5 do
				if skipped then
					skipped = false
				end
				local now = os.clock() - began
				if now < 1.6 then
					egg.fling(spot * cf(0, 7, 0), now)
				elseif egg.model.Parent then
					egg.model:Destroy()
				end
				local drop = math.max(0, 1 - now / LAND)
				local seat = spot * cf(0, (1 - (1 - drop) ^ 2) * 24, 0) * ang(0, math.sin(now * 0.8) * 0.35 + drop * 5, 0)
				if now >= LAND and not landed then
					landed = true
					if count then
						count:Destroy()
					end
					Sound.play("thud", 0.6, 1)
					task.delay(0.25, Sound.play, "roar", 1.45 - animal.rarity * 0.07, 0.6)
					Fx.shake(1.2 + animal.rarity * 0.12, 0.4)
					Fx.cracks(ground, math.min(tall, 11))
					Fx.ring(cf(ground + v(0, 0.4, 0)), rare.color, tall * 2.2, 0.7, nil, 3)
					Fx.ring(cf(ground + v(0, 0.6, 0)), C.White, tall * 1.5, 0.5, nil, 1.6)
					Fx.bricks(ground + v(0, 1, 0), TURF, 14, 24, 1.3, floor)
					Fx.confetti(burst, 24 + animal.rarity * 6)
					fire.radius, fire.tall = tall * 0.55 + 2, tall * 0.3
					stop = Fx.rays(ground + v(0, tall * 0.5, 0), rare.color, tall * 2.4 + 12, 14)
					local _, popA = words(string.upper(animal.name), if #animal.name > 16 then 62 else 84, 0.74, rare.color)
					local _, popB = words(string.upper(rare.name), 32, 0.13, rare.color)
					local cash, popC = words(`+{Format.cash(item.income)}/s`, 46, 0.85, C.White)
					Kit.rainbowText(cash)
					popA(3, 0.3)
					popB(2)
					popC(1.6)
				end
				if landed then -- one last leap of fire, then it dies down
					fire.tall = tall * 0.3 * math.max(0, 1 - (now - LAND) * 0.8)
				end
				if now > LAND + 0.2 and now < LAND + 2.6 then
					Rig.act(star, seat, if animal.rarity >= 4 then "roar" else "jump", now - LAND - 0.2, 2.4, now)
				else
					Rig.pose(star, seat, "idle", now)
				end
				local far = tall * 1.2 + 9
				look(from(math.sin(now * 0.4) * far * 0.3, tall * 0.4 + 2, far + drop * 10), ground + v(0, tall * 0.42 + drop * 7, 0), 60)
				if now > sparkle then
					sparkle = now + 0.25
					Fx.glint((spot * cf(math.random(-9, 9), math.random(2, 14), math.random(-3, 5))).Position, 2.4, C.White, 0.6)
				end
				RunService.RenderStepped:Wait()
			end
			if stop then
				stop()
			end
			fire.stop()
			star.model:Destroy()
			if egg.model.Parent then
				egg.model:Destroy()
			end
			clean()
			Sky.force(nil)
		end
	end)
end

return Cinematic
