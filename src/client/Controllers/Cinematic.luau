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
	black = make("Frame", { Name = "Black", Size = UDim2.new(1, 600, 1, 600), Position = UDim2.fromOffset(-300, -300), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 30, Parent = stage })
	for i, name in { "BarTop", "BarBottom" } do
		make("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, i - 1), Position = UDim2.new(0.5, 0, i - 1, if i == 1 then -270 else 270), Size = UDim2.new(1, 600, 0, 262), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 31, Parent = stage })
	end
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

local function look(from, to, fov)
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(from, to) * Fx.shaken()
	camera.FieldOfView = fov or 70
end

-- "Tap", "Click" or "Press", to match how they're playing.
local function ask(what)
	skipLabel.Text = (if Input.mode == "touch" then "TAP" elseif Input.mode == "keyboard" then "CLICK" else "PRESS") .. " TO " .. what
end
function Cinematic.playing(): boolean
	return stage ~= nil and stage.Visible
end

local function bars(on)
	for i, name in { "BarTop", "BarBottom" } do
		Kit.tween(stage[name], 0.25, { Position = UDim2.new(0.5, 0, i - 1, (if on then (if Kit.compact then 214 else 188) else 270) * (if i == 1 then -1 else 1)) })
	end
end
local function words(text, size, y, color, props)
	size *= Kit.k
	local label = Kit.text(text, size, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.new(1, 0, 0, size + 10), TextColor3 = color, ZIndex = 36, Parent = stage }, math.max(4, size / 10))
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

-- Glove salute, then the camera swings round behind the shoulder.
function Cinematic.intro()
	local home = stripCorner()
	local boxer = double()
	if not boxer then
		return
	end
	stage.Visible, skipped, listening = true, false, true
	skipLabel.Visible = false
	boxer.root.CFrame = home
	Sound.play("swing", 0.8, 0.4)
	local glinted = false
	during(0.85, function(t)
		local e = 1 - (1 - t) ^ 3
		boxer.root.CFrame = home
		boxer.pose("RightShoulder", ang(math.rad(150 * e), 0, math.rad(-22 * e)))
		boxer.pose("RightElbow", ang(math.rad(38 * e), 0, 0))
		boxer.pose("LeftShoulder", ang(math.rad(64 * e), 0, math.rad(24 * e)))
		boxer.pose("LeftElbow", ang(math.rad(88 * e), 0, 0))
		look((home * cf(1.8 - e * 0.8, 1.4, -8.4 + e * 1.4)).Position, (home * cf(0, 1.5, 0)).Position, 62 - e * 8)
		if t > 0.5 and not glinted then
			glinted = true
			Fx.glint((home * cf(1.6, 4.4, -0.8)).Position, 5, C.White, 0.6)
			Sound.play("ping", 1.8, 0.4)
		end
	end)
	during(0.5, function(t)
		local e = t * t * (3 - 2 * t)
		local a = math.rad(180 * e)
		local eye = home * ang(0, a, 0) * cf(0, 1.6 + 5 * e, -7 - e * 3)
		look(eye.Position, (home * cf(0, 1.5, -30 * e)).Position, 54 + e * 16)
	end)
	boxer.done()
	listening, stage.Visible = false, false
end

local REEL = { [2] = rgb(120, 255, 80), [3] = rgb(90, 190, 255), [4] = rgb(255, 206, 70), [5] = rgb(196, 100, 255), [6] = rgb(255, 110, 200), [20] = rgb(255, 255, 255) }

-- The slot reels. Returns a step function driven by the flight.
local function reels(result)
	local holder = make("Frame", { Name = "Reels", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.57), Size = UDim2.fromOffset(#result.reels * 134, 300), BackgroundTransparency = 1, ZIndex = 33, Parent = stage }, { Kit.list(18, true, Enum.HorizontalAlignment.Center), make("UIScale", { Scale = Kit.k }) })
	local title = make("Frame", { Name = "Luck", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.19), Size = UDim2.fromOffset(900, 90), BackgroundTransparency = 1, ZIndex = 34, Parent = stage })
	local label = Kit.text(`Luck x{Format.commas(math.max(1, result.base))}`, 66 * Kit.k, { Size = UDim2.fromScale(1, 1), TextColor3 = rgb(130, 255, 80), ZIndex = 35, Parent = title }, 7)
	local titleScale = make("UIScale", { Parent = title })
	for i, x in { 0.08, 0.92 } do
		Kit.icon("luck", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.5), Size = UDim2.fromOffset(100, 100), Rotation = if i == 1 then -14 else 14, ZIndex = 35, Parent = title })
	end
	local columns = {}
	for i, value in result.reels do
		local bonus = i > 3
		local frame = make("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(112, 280), BackgroundColor3 = rgb(16, 16, 24), BackgroundTransparency = 0.12, ClipsDescendants = false, ZIndex = 33, Parent = holder }, { Kit.corner(20), Kit.stroke(7, if bonus then C.Cyan else C.Orange) })
		make("Frame", { Size = UDim2.new(1, -14, 1, -14), Position = UDim2.fromOffset(7, 7), BackgroundTransparency = 1, ZIndex = 33, Parent = frame }, { Kit.corner(15), Kit.stroke(2.5, if bonus then rgb(200, 255, 250) else rgb(255, 232, 160)) })
		local window = make("Frame", { Size = UDim2.new(1, 0, 1, -20), Position = UDim2.fromOffset(0, 10), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 34, Parent = frame })
		local cells = {}
		for k = 1, 4 do
			cells[k] = Kit.text("", 38, { Size = UDim2.new(1, 0, 0, 86), ZIndex = 34, Parent = window }, 4)
		end
		Kit.text("<", 34, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 14, 0.5, 0), Size = UDim2.fromOffset(28, 40), TextColor3 = C.Red, ZIndex = 35, Parent = frame }, 4)
		columns[i] = { frame = frame, cells = cells, value = value, stopAt = 0.75 + i * 0.3, done = false, scale = make("UIScale", { Parent = frame }) }
	end
	local product = math.max(1, result.base)
	local options = Config.Reels
	return {
		length = 0.75 + #result.reels * 0.3 + 0.55,
		step = function(t)
			for i, column in columns do
				local left = math.max(0, column.stopAt - t)
				local roll = left * (9 + i) -- slows into place
				if left > 0.18 then
					roll += (t * 3)
				else
					roll = left / 0.18 * 0.5
				end
				for k, cell in column.cells do
					local row = k - 2 + roll % 1
					cell.Position = UDim2.new(0, 0, 0.5, -43 + row * 84)
					local pick = if left <= 0.18 and k == 2 then column.value else options[(math.floor(roll) * 7 + k * 5 + i * 3) % #options + 1].value
					cell.Text, cell.TextColor3 = `x{pick}`, REEL[pick]
					cell.TextTransparency = if math.abs(row) > 0.6 then 0.55 else 0
				end
				if left <= 0 and not column.done then
					column.done = true
					product *= column.value
					column.scale.Scale = 1.18
					Kit.tween(column.scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
					-- The number leaps out of the reel into the total.
					local fly, pop = words(`x{column.value}`, 74, 0.5, REEL[column.value], { Position = UDim2.new(0.5, (i - (#columns + 1) / 2) * 130 * Kit.k, 0.57, 0), ZIndex = 38 })
					pop(1.7, 0.16)
					Kit.tween(fly, 0.3, { Position = UDim2.fromScale(0.5, 0.21) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					local shownProduct = product
					task.delay(0.3, function()
						fly:Destroy()
						if label.Parent then
							label.Text = `Luck x{Format.commas(shownProduct)}`
							titleScale.Scale = 1.25
							Kit.tween(titleScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
							if shownProduct >= 200 then
								label.TextColor3 = C.White
								if not label:FindFirstChildOfClass("UIGradient") then
									Kit.rainbow().Parent = label
								end
							end
						end
					end)
					Sound.play("ping", 0.8 + i * 0.14, 0.45)
					Sound.play("click", 0.8, 0.6)
				end
			end
			local shine = label:FindFirstChildOfClass("UIGradient")
			if shine then
				shine.Offset = Vector2.new(math.sin(os.clock() * 2.4) * 0.35, 0)
			end
		end,
		fold = function()
			Kit.tween(holder, 0.22, { Position = UDim2.fromScale(0.5, 1.4) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			task.delay(0.8, function()
				holder:Destroy()
				title:Destroy()
			end)
		end,
	}
end

-- The gift box an animal gets packed into.
local function makeBox(color, ribbon)
	local model = Instance.new("Model")
	model.Name = "Crate"
	local function add(name, size, at, tint, neon)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, cf(at), tint
		p.Material, p.MaterialVariant = if neon then Enum.Material.Neon else Enum.Material.Plastic, if neon then "" else "Studs"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Parent = model
		return p
	end
	model.PrimaryPart = add("Side", v(8, 6.6, 8), v(0, 3.3, 0), color)
	add("Lid", v(8.8, 1.9, 8.8), v(0, 7.3, 0), color:Lerp(C.White, 0.16))
	for i = 0, 3 do -- corner posts
		add("Edge", v(1.1, 6.7, 1.1), v(if i % 2 == 0 then 3.8 else -3.8, 3.35, if i < 2 then 3.8 else -3.8), color:Lerp(C.Ink, 0.3))
	end
	add("Ribbon", v(1.7, 8.4, 9), v(0, 4.2, 0), ribbon, true)
	add("Ribbon", v(9, 8.4, 1.7), v(0, 4.2, 0), ribbon, true)
	for _, s in { -1, 1 } do
		add("Ribbon", v(3.1, 1.7, 1.5), v(s * 1.7, 9.2, 0), ribbon, true)
		add("Ribbon", v(1.3, 1.1, 1.3), v(s * 3.1, 9.8, 0), ribbon, true)
	end
	model.PrimaryPart.PivotOffset = model.PrimaryPart.CFrame:Inverse()
	World.outline(model)
	model.Parent = workspace
	return model
end
local function tint(box, color, glow)
	for _, p in box:GetChildren() do
		if p:IsA("BasePart") then
			p.Color = if p.Name == "Ribbon" then glow elseif p.Name == "Edge" then color:Lerp(C.Ink, 0.3) elseif p.Name == "Lid" then color:Lerp(C.White, 0.16) else color
		end
	end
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
	bars(true)
	Music.ducked = true
	local trash = {}

	-- 1. Wind-up
	if boxer then
		boxer.root.CFrame = home
		Sound.play("bass", 0.6, 0.5)
		local charge = 0
		during(if quick then 0.35 else 0.62, function(t)
			local e = 1 - (1 - t) ^ 2
			boxer.root.CFrame = home * cf(0, -0.35 * e, 0) * ang(0, math.rad(-42 * e), 0)
			boxer.pose("RightShoulder", ang(math.rad(-62 * e), 0, math.rad(22 * e)))
			boxer.pose("RightElbow", ang(math.rad(104 * e), 0, 0))
			boxer.pose("LeftShoulder", ang(math.rad(88 * e), 0, 0))
			boxer.pose("LeftElbow", ang(math.rad(40 * e), 0, 0))
			look((home * cf(8.5 - e * 1.6, 1.2, -3.5)).Position, (home * cf(0, 0.8, 0)).Position, 60 - e * 12)
			if t > charge then
				charge += 0.2
				Fx.ring(home * cf(1.6, 0, 1.4), Config.Gloves[State.data.glove].trim, 4.5, 0.3, ang(math.pi / 2, 0, 0), 0.4)
			end
		end)
		Fx.cracks(home.Position * v(1, 0, 1) + v(0, 0.35, 0), 6)
		Fx.shake(0.5, 0.35)
		Sound.play("lunge", 0.8, 0.7)
		Sound.play("thud", 0.6, 0.8)
		during(0.2, function(t)
			boxer.root.CFrame = home * cf(0, 0, -t * 2.4) * ang(0, math.rad(-42 + 78 * t), 0)
			boxer.pose("RightShoulder", ang(math.rad(-62 + 152 * t), 0, 0))
			boxer.pose("RightElbow", ang(math.rad(104 * (1 - t)), 0, 0))
			look((home * cf(6.9, 1.2, -3.5 - t * 2)).Position, (home * cf(0, 0.8, -t * 5)).Position, 48 + t * 26)
		end)
	end

	-- 2. The rocket glove flies down the lane while the reels spin.
	local glove = Gloves.build(State.data.glove, 2.1)
	World.outline(glove)
	glove.Parent = workspace
	table.insert(trash, glove)
	local spin = reels(result)
	local from, to = home.Position + v(0, 1.6, -6), spot + v(0, math.max(3.6, target.tall * 0.5), 0)
	local length = if quick then math.min(1.5, spin.length) else spin.length
	local puff, swirl = 0, 0
	during(length, function(t, now)
		-- Cruise for the reels, then dive at the target.
		local along = if t < 0.86 then t / 0.86 * 0.5 else 0.5 + ((t - 0.86) / 0.14) ^ 2 * 0.5
		local at = from:Lerp(to, along) + v(math.sin(now * 3) * 1.6 * (1 - t), math.sin(t * math.pi) * 15, 0)
		local ahead = from:Lerp(to, math.min(1, along + 0.02)) + v(0, math.sin(math.min(1, t + 0.02) * math.pi) * 15, 0)
		glove:PivotTo(CFrame.lookAt(at, if (ahead - at).Magnitude > 0.05 then ahead else to + v(0, 0, -5)) * ang(0, 0, now * 9))
		spin.step(now * (spin.length / length))
		local side = cf(at) * ang(0, math.rad(24 - t * 30), 0)
		look((side * cf(9 - 6 * t, 4.5, 16)).Position, at + v(0, 0, -10), 74 + 12 * math.max(0, t - 0.8) * 5)
		if now > puff then
			puff = now + 0.045
			local ring = Fx.part(v(2.6, 2.6, 2.6), at + v(0, 0, 3), if math.floor(now * 14) % 2 == 0 then C.White else Config.Gloves[State.data.glove].trim, { Transparency = 0.25, Shape = Enum.PartType.Ball })
			Kit.tween(ring, 0.4, { Size = v(0.2, 0.2, 0.2), Transparency = 1 })
			game:GetService("Debris"):AddItem(ring, 0.42)
		end
		if now > swirl then
			swirl = now + 0.3
			Fx.swirl(at, C.White, 4.4, 1)
			Sound.play("swing", 1.4, 0.16)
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
		local pow, pop = words("POW!", 120, 0.4, C.Gold, { Rotation = -9 })
		pop(0.2, 0.18)
		local eye = ground + v(13, 6, 22) * math.max(1, target.tall / 11)
		during(0.13, function() -- the freeze that makes a hit feel heavy
			look(eye, to, 58)
		end)
		task.delay(0.35, function()
			pow:Destroy()
		end)
		during(0.7, function(t)
			local up = math.sin(t * math.pi) * 15
			Rig.pose(rig, seat * cf(0, up, 5 * t) * ang(-t * math.pi * 4, 0, t * 2), "still", 0)
			glove:PivotTo(cf(to + v(0, up * 0.3, 6 * t)) * ang(0.4, 0, t * 6))
			look(eye + v(-6 * t, 2 * t, 0), ground + v(0, 4 + up * 0.6, 0), 58)
		end)
	end

	-- 4. Boxed! Every punch makes the box bigger, up to the size that was really rolled.
	local box = makeBox(if animal.rarity == 1 then rgb(228, 36, 48) else rare.color:Lerp(C.Ink, 0.12), if animal.rarity == 5 then C.Red else C.White)
	table.insert(trash, box)
	rig.model.Parent = nil
	local center = ground + v(0, 4 * big, 0)
	local oneIn = Kit.text("", 46 * Kit.k, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.new(1, 0, 0, 56), ZIndex = 36, Parent = stage }, 5)
	local sizeLabel, sizePop = words("", 54, 0.29, C.White)
	local catchLabel, catchPop = words("", 66, 0.36, C.White, { Rotation = -3 })
	local scaleNow, shownOdds = 0.9 * big, animal.odds
	local function camera(extra)
		local reach = 17 + scaleNow * 12 + (extra or 0)
		look(ground + v(math.sin(os.clock() * 0.5) * 3, 5 + scaleNow * 4.5, reach), ground + v(0, 3.6 * scaleNow, 0), 64)
	end
	local base = 1
	local function setBox(k, turn, squash)
		if math.abs(k / base - 1) > 1e-3 then
			box:ScaleTo(k)
			base = k
		end
		box:PivotTo(cf(ground + v(0, squash or 0, 0)) * ang(0, turn or 0, 0))
	end
	Sound.play("thud", 0.7, 0.9)
	Fx.ring(ground + v(0, 0.4, 0), rare.color, 16, 0.5)
	Fx.shake(0.8, 0.3)
	during(0.3, function(t)
		setBox(scaleNow, 0, (1 - t) ^ 2 * 16)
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
		during(0.3, function(t) -- glove winds in
			glove:PivotTo(CFrame.lookAt(center + v(side * (16 - 10 * t ^ 3) * math.max(1, scaleNow * 0.8), 5 * (1 - t), 8 * (1 - t)), center) * ang(0, 0, t * 3))
			camera()
		end)
		local color = if last and best.m > 1 then mutation.glow else info.color
		Sound.punch(0.4 + step / steps * 0.6)
		Sound.play("ping", 0.7 + step * 0.13, 0.5)
		Fx.flash(center + v(side * 4 * scaleNow, 0, 0), C.White, 16 + step * 4, 0.24)
		Fx.ring(ground + v(0, 0.4, 0), color, (22 + step * 7) * math.max(1, big), 0.6, nil, 2 + step * 0.5)
		Fx.swirl(center, color, 8 * goal, 2)
		Fx.burst(center, { color, C.White }, 12 + step * 4, 24 + step * 5, 1 + step * 0.12)
		Fx.shake(0.5 + step * 0.22, 0.35)
		if last and best.m > 1 then
			tint(box, mutation.color, mutation.glow)
		end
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
			glove:PivotTo(CFrame.lookAt(center + v(side * (6 + 12 * t) * scaleNow, 6 * t, 4 * t), center))
			local n = oddsFrom + (shownOdds - oddsFrom) * math.min(1, t * 1.6)
			oneIn.Text = `[1 in {Format.commas(n)}]`
			oneIn.TextColor3 = if title > 0 then Config.Catches[title].color else C.White
			camera()
		end)
		scaleNow = goal
	end
	glove:Destroy()

	-- 5. Lights out for the rarest ones
	if tier >= 5 and not skipped and not quick then
		blackout(0, 0.18)
		Sound.play("bass", 0.4, 0.9)
		oneIn.Visible, sizeLabel.Visible, catchLabel.Visible = false, false, false
		local star = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(300, 300), BackgroundTransparency = 1, ZIndex = 34, Parent = stage })
		for i = 0, 1 do
			make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = if i == 0 then UDim2.new(1, 0, 0, 13) else UDim2.new(0, 13, 1, 0), BackgroundColor3 = C.White, ZIndex = 34, Parent = star }, { make("UIGradient", { Rotation = i * 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }) })
		end
		local core = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = mutation.glow, ZIndex = 35, Parent = star }, { Kit.corner(40) })
		local zoom = make("UIScale", { Scale = 0.1, Parent = star })
		during(1.35, function(t)
			zoom.Scale = 0.1 + math.abs(math.sin(t * math.pi * 2.5)) * 0.4 + t ^ 5 * 5
			star.Rotation = t * 90
			core.BackgroundColor3 = mutation.glow:Lerp(rare.color, math.abs(math.sin(t * 9)))
		end)
		star:Destroy()
	end

	-- 6. The reveal
	skipped = false
	local flash = make("Frame", { Size = UDim2.new(1, 600, 1, 600), Position = UDim2.fromOffset(-300, -300), BackgroundColor3 = C.White, BackgroundTransparency = if State.setting("reduced") then 0.7 else 0.05, ZIndex = 37, Parent = stage })
	Kit.tween(flash, 0.5, { BackgroundTransparency = 1 })
	black.BackgroundTransparency = 1
	oneIn:Destroy()
	sizeLabel:Destroy()
	catchLabel:Destroy()
	box:Destroy()
	Sound.play("win", 1, 0.55)
	Sound.chime(3 + tier, 0.9)
	Fx.shake(0.9, 0.4)
	Fx.confetti(center + v(0, 3, 0), 26 + tier * 9)
	Fx.burst(center, { rare.color, C.White, C.Gold }, 20 + tier * 4, 34, 1.4)
	local star = Rig.new(best.a, { scale = Rules.scale(best.a, best.s, 58, (ModelLibrary.bounds(best.a))), mutation = best.m })
	World.outline(star.model)
	star.model.Parent = workspace
	local _, extent = star.model:GetBoundingBox()
	local tall = math.max(extent.Y, extent.X * 0.75, extent.Z * 0.55)
	local stopRays = Fx.rays(ground + v(0, tall * 0.5, 0), if best.m > 1 then mutation.glow else rare.color, tall * 2.6 + 12, 16)
	if tier >= 6 then
		Sky.force("galaxy")
	end
	local title = string.upper(Rules.title(best))
	local name = words("", if #title > 26 then 46 else 58, 0.74, if best.m > 1 then mutation.glow else rare.color)
	local rarity = words("", 32, 0.815, rare.color)
	local cash = words("", 30, 0.865, rgb(110, 255, 80))
	local chance = words(`1 in {Format.commas(best.oneIn)}`, 40, 0.15, if tier > 0 then Config.Catches[tier].color else C.White)
	if tier > 0 then
		words(Config.Catches[tier].name, 48, 0.215, Config.Catches[tier].color)
	end
	if #result.results > 1 then
		words(`TRIPLE PUNCH: also caught {Rules.title(result.results[2])} and {Rules.title(result.results[3])}`, 20, 0.275, C.White)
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
		local far = tall * 1.45 + 9
		look(ground + v(math.sin(now * 0.35) * far * 0.2, tall * 0.35 + 2.4, far + 6 * drop), ground + v(0, tall * 0.4, 0), 62)
		local count = math.min(#title, math.floor(now * 30))
		if count > typed then
			typed = count
			name.Text = string.sub(title, 1, typed)
			if typed % 2 == 0 then
				Sound.play("click", 1.6, 0.25)
			end
		end
		if now > #title / 30 + 0.1 and rarity.Text == "" then
			rarity.Text, cash.Text = rare.name, `+{Format.cash(best.income)}/s`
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
	bars(false)
	stage.Visible = false
	Music.ducked = false
	workspace.CurrentCamera.FieldOfView = 70
	return best
end

-- Opening Snowglobe Crates.
function Cinematic.crates(list)
	listening, skipped = true, false
	stage.Visible, skipLabel.Visible = true, true
	ask("CONTINUE")
	Kit.closeAll()
	blackout(0.25, 0.2)
	for i, item in list do
		local animal = Animals.ById[item.a]
		local rare = Config.Rarities[animal.rarity]
		local holder = make("Frame", { Name = "New", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(420 * Kit.k, 420 * Kit.k), BackgroundTransparency = 1, ZIndex = 34, Parent = stage })
		local scale = make("UIScale", { Parent = holder })
		local globe = Kit.icon("crate", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(250, 260), ZIndex = 35, Parent = holder })
		skipped = false
		during(1.1, function(t)
			globe.Rotation = math.sin(t * 40) * 14 * t
			scale.Scale = 1 + t * 0.35
			if math.floor(t * 10) % 3 == 0 then
				Sound.play("click", 0.8 + t, 0.15)
			end
		end)
		globe:Destroy()
		Sound.punch(0.8)
		Sound.chime(3 + animal.rarity, 0.9)
		local rays, turn = Kit.rays(holder, rare.color, 12, { ZIndex = 33, ClipsDescendants = false })
		local art = require(Shared.Art)["pet_" .. item.a]
		if art then
			make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = art, ScaleType = Enum.ScaleType.Fit, ZIndex = 35, Parent = holder })
		else
			Kit.viewport(ModelLibrary.build(item.a, {}), { ZIndex = 35, Parent = holder }, 212, 10)
		end
		Kit.text(string.upper(animal.name), 48, { Position = UDim2.new(-0.5, 0, 1, -30), Size = UDim2.new(2, 0, 0, 56), TextColor3 = rare.color, ZIndex = 36, Parent = holder }, 5)
		Kit.text(`{rare.name}   +{Format.cash(item.income)}/s`, 27, { Position = UDim2.new(-0.5, 0, 1, 26), Size = UDim2.new(2, 0, 0, 34), ZIndex = 36, Parent = holder }, 3)
		Kit.text(if #list > 1 then `{i}/{#list}` else "", 24, { Position = UDim2.fromOffset(0, -40), ZIndex = 36, Parent = holder })
		scale.Scale = 0.3
		Kit.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		skipped = false
		local started = os.clock()
		while not (skipped and os.clock() - started > 0.35) and os.clock() - started < 20 do
			if skipped then
				skipped = false
			end
			turn.Rotation = os.clock() * 30
			RunService.RenderStepped:Wait()
		end
		rays:Destroy()
		holder:Destroy()
	end
	listening, skipped = false, false
	blackout(1, 0.2)
	stage.Visible = false
end

return Cinematic
