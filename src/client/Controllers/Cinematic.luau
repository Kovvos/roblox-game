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
Cinematic.changed = nil -- set by Main: called whenever a scene starts or ends
function Cinematic.playing(): boolean
	return stage ~= nil and stage.Visible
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
	local ticks = 0
	return {
		length = 0.75 + #result.reels * 0.3 + 0.55,
		step = function(t)
			-- The reels tick, climbing the scale as they slow down.
			if t * 11 > ticks and t < columns[#columns].stopAt then
				ticks = math.floor(t * 11) + 1
				Sound.play("tick", 2 ^ (({ 0, 3, 5, 7, 10, 12, 15, 17 })[math.min(8, math.floor(t / columns[#columns].stopAt * 8) + 1)] / 12), 0.42)
			end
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
					Sound.play("lock", 2 ^ (({ 0, 3, 5, 7, 10, 12, 15 })[i] / 12), 0.6)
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

-- The opening: charge up the lane past roaring beasts, take a giant glove to the face, and meet the title.
-- ready() is called once the first frame is up, so the loading card can fade away.
function Cinematic.welcome(ready)
	scene(function()
		local Art = require(Shared.Art)
		local casts = {}
		local function cast(id, tall, at, offset)
			local size = ModelLibrary.bounds(id)
			local rig = Rig.new(id, { scale = tall / size.Y })
			rig.model.Parent = workspace
			table.insert(casts, { rig = rig, at = at, offset = offset })
		end
		local deep = -320
		cast("z3r7", 26, cf(-27, 0, -236) * ang(0, math.pi + 0.5, 0), 0.1)
		cast("z2r8", 24, cf(28, 0, -160) * ang(0, math.pi - 0.5, 0), 0.75)
		cast("z1r8", 30, cf(-28, 0, -84) * ang(0, math.pi + 0.5, 0), 1.35)
		local function play(now)
			for _, one in casts do
				local t = now - one.offset
				if t > 0 and t < 1.7 then
					Rig.act(one.rig, one.at, "roar", t, 1.7, now)
				else
					Rig.pose(one.rig, one.at, "idle", now)
				end
			end
		end
		skipLabel.Visible = false
		look(v(0, 9, deep), v(0, 12, deep + 60), 78)
		play(0)
		RunService.RenderStepped:Wait()
		if ready then
			ready()
		end
		Sound.play("bell", 1, 0.8)
		Sound.play("riser", 0.55, 0.45)
		task.delay(0.35, function()
			skipLabel.Visible = stage.Visible
		end)
		local roared = 0
		during(2.5, function(t, now)
			local e = t * t * 0.55 + t * 0.45
			local z = deep + 290 * e
			look(v(math.sin(t * 7) * 7, 8 + math.sin(t * 5) * 2, z), v(math.sin(t * 7 + 0.9) * 10, 13, z + 50), 78 + t * 12)
			play(now)
			if roared < #casts and now > casts[roared + 1].offset then
				roared += 1
				Sound.play("roar", 0.8 + roared * 0.12, 0.75)
				Fx.shake(0.5, 0.5)
			end
		end)
		-- The glove
		if not skipped then
			local glove = Gloves.build(1, 7)
			glove.Parent = workspace
			Sound.play("lunge", 0.7, 0.9)
			during(0.5, function(t)
				local eye = v(0, 10, -30)
				glove:PivotTo(CFrame.lookAt(v(0, 16 - 6 * t, 110 - 128 * t * t), eye) * ang(0, 0, t * 5))
				look(eye, v(0, 12, 20), 90 - t * 16)
			end)
			glove:Destroy()
		end
		for _, one in casts do
			one.rig.model:Destroy()
		end
		table.clear(casts)
		-- The title
		local line = Config.Hub.Length - Config.PenSize.Depth - 24
		for i, id in if State.setting("fast") then { "z1r4", "z1r8", "z4r5" } else { "z1r5", "z3r7", "z1r4", "z1r8", "z4r5", "z3r6" } do
			local n = if State.setting("fast") then 3 else 6
			cast(id, if i % 2 == 0 then 25 else 17, cf((i - (n + 1) / 2) * 31, 0, line + (i % 2) * -9), i * 0.28)
		end
		skipped = false
		whiteout(1)
		Sound.play("ko", 0.85, 1)
		Sound.play("win", 1, 0.8)
		Fx.shake(2.2, 0.6)
		local holder = make("Frame", { Name = "Logo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(800 * Kit.k, 469 * Kit.k), BackgroundTransparency = 1, ZIndex = 36, Parent = stage })
		if Art.logo then
			make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = Art.logo, ScaleType = Enum.ScaleType.Fit, ZIndex = 36, Parent = holder })
		else
			Kit.text("BOX AN", 110 * Kit.k, { Position = UDim2.fromScale(0, 0.1), Size = UDim2.fromScale(1, 0.32), ZIndex = 36, Parent = holder }, 10)
			Kit.text("ANIMAL!", 160 * Kit.k, { Position = UDim2.fromScale(0, 0.44), Size = UDim2.fromScale(1, 0.4), TextColor3 = C.Gold, ZIndex = 36, Parent = holder }, 12)
		end
		local zoom = make("UIScale", { Scale = 3.2, Parent = holder })
		Kit.tween(zoom, 0.34, { Scale = 1 }, Enum.EasingStyle.Back)
		Fx.confetti(v(0, 34, line - 30), 70)
		local said, LINES = 0, { { "TRAIN!", 0.2, C.Orange }, { "PUNCH!", 0.5, C.Red }, { "COLLECT!", 0.8, C.Green } }
		local function orbit(now)
			local a = -0.5 + now * 0.16
			look(v(math.sin(a) * 86, 15 + now * 1.4, line - math.cos(a) * 86), v(0, 22, line), 62)
			play(now)
			holder.Rotation = math.sin(now * 2) * 1.2
			if said < 3 and now > 0.7 + said * 0.42 then
				said += 1
				local item = LINES[said]
				local _, pop = words(item[1], 64, 0.82, item[3], { Position = UDim2.fromScale(item[2], 0.82), Size = UDim2.fromOffset(440, 80), Rotation = (said - 2) * 4 })
				pop(2.4, 0.2)
				Sound.punch(0.5 + said * 0.14)
				Fx.shake(0.6, 0.2)
			end
		end
		during(4.6, function(_, now)
			orbit(now)
		end)
		-- Down to you
		skipped = false
		Kit.tween(zoom, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		for _, child in stage:GetChildren() do
			if child ~= skipLabel and child ~= black and child ~= holder then
				child:Destroy()
			end
		end
		skipLabel.Visible = false
		Sound.play("swing", 0.6, 0.5)
		local eye, aim = workspace.CurrentCamera.CFrame.Position, v(0, 22, line)
		local patience = os.clock()
		local root
		repeat -- a slow phone may still be putting the player together
			root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not root then
				RunService.RenderStepped:Wait()
			end
		until root or os.clock() - patience > 8
		if root then
			local at = root.CFrame
			fly(1.1, { eye, aim, 62 }, { (at * cf(0, 9, 18)).Position, at.Position + v(0, 3, 0), 70 }, function(_, now)
				play(4.6 + now)
			end)
		end
		for _, one in casts do
			one.rig.model:Destroy()
		end
	end, true)
end

-- A new kind of bag: it drops onto its stand and shows off.
function Cinematic.bag(tier: number)
	local look0 = Config.Bags[tier]
	scene(function()
		local pens = game:GetService("ReplicatedStorage"):FindFirstChild("Pens")
		local plot = tostring(player:GetAttribute("Plot"))
		local pen = pens and pens:FindFirstChild(plot)
		if not pen then
			return
		end
		local at = pen:GetAttribute("Origin") * cf(33, 0, -Config.PenSize.Depth / 2 - 8)
		local function from(x, y, z)
			return (at * cf(x, y, -z)).Position
		end
		local stop = Fx.rays(from(0, 11, -4), look0.glow, 26, 14)
		Sound.play("riser", 1.3, 0.5)
		during(0.7, function(t)
			look(from(10 - t * 4, 5, 34 - t * 8), from(0, 10, 0), 62)
		end)
		whiteout(0.7)
		Sound.play("ko", 0.9, 0.9)
		Sound.play("level", 1, 0.8)
		Fx.shake(1.3, 0.5)
		Fx.ring(cf(from(0, 0.4, 0)), look0.glow, 34, 0.9, nil, 4)
		Fx.burst(from(0, 11, 0), { look0.glow, look0.band, C.White }, 30, 34, 1.3)
		local _, popA = words("NEW PUNCHING BAG", 38, 0.76, C.White)
		local _, popB = words(look0.name, 80, 0.86, look0.glow)
		popA(1.8)
		popB(2.6, 0.26)
		during(2.1, function(t, now)
			local a = -0.5 + t
			look(from(math.sin(a) * 24, 6 + t * 3, math.cos(a) * 24), from(0, 10.5, 0), 60)
			if now > 0.5 and now < 0.55 then
				World.knock(tonumber(plot) or 0, 7)
			end
		end)
		stop()
	end)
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

-- Hatching: the shell is twelve loose pieces round a ball of light. Easing them apart makes glowing cracks.
local function shell(scale)
	local model = ModelLibrary.build("egg", { scale = scale })
	local middle = v(0, 1.32 * scale, 0)
	local list = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local out = part.Position - middle
			table.insert(list, { part = part, rest = part.CFrame, out = if out.Magnitude > 0.01 then out.Unit else v(0, 1, 0), spin = v(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 14 })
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
				one.part.CFrame = at * cf(one.rest.Position + away) * one.rest.Rotation * ang(one.spin.X * now, one.spin.Y * now, one.spin.Z * now)
			end
		end,
	}
end

function Cinematic.hatch(list)
	Kit.closeAll()
	scene(function()
		-- On the grass in front of your own pen.
		local pens = game:GetService("ReplicatedStorage"):FindFirstChild("Pens")
		local pen = pens and pens:FindFirstChild(tostring(player:GetAttribute("Plot")))
		local spot = (if pen then pen:GetAttribute("Origin") else cf(0, 0, 60)) * cf(0, 0, -Config.PenSize.Depth / 2 - 30)
		local ground = spot.Position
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
			skipped = false
			ask("SKIP")
			if #list > 1 then
				words(`EGG {i} OF {#list}`, 30, 0.09, C.White)
			end
			-- It drops out of the sky and bounces.
			during(0.42, function(t)
				egg.set(spot * cf(0, (1 - t * t) * 46, 0) * ang(t * 5, 0, 0), 0)
				look(from(5, 4, 27), ground + v(0, high * 0.5 + 12 * (1 - t), 0), 62)
			end)
			Sound.play("thud", 0.9, 0.9)
			Fx.ring(cf(ground + v(0, 0.4, 0)), C.White, 15, 0.5)
			Fx.burst(ground + v(0, 1, 0), { C.White, rgb(190, 230, 255) }, 12, 18, 1)
			Fx.shake(0.7, 0.25)
			during(if quick then 0.2 else 0.45, function(t)
				egg.set(spot * cf(0, math.abs(math.sin(t * math.pi * 2)) * 2.4 * (1 - t), 0) * ang(0, 0, math.sin(t * 9) * 0.14 * (1 - t)), 0)
				look(from(5, 4, 27), ground + v(0, high * 0.5, 0), 62)
			end)
			-- Three knocks from inside. Every one opens the cracks wider.
			local gap, rays = 0, nil
			for knock = 1, if quick then 2 else 3 do
				if skipped then
					break
				end
				local size = knock / 3
				during(if quick then 0.16 else 0.5 - knock * 0.08, function(t, now) -- holding its breath
					egg.set(spot * ang(0, 0, math.sin(now * 5) * 0.03), gap)
					look(from(5 - knock, 4, 27 - knock * 3 - t * 1.5), ground + v(0, high * 0.5, 0), 62 - knock * 4)
				end)
				Sound.play("crack", 0.8 + knock * 0.14, 0.9)
				Sound.punch(0.3 + size * 0.5)
				Fx.shake(0.5 + size, 0.3)
				local hue = C.White:Lerp(rare.color, size)
				egg.light.Color, egg.lamp.Color, egg.lamp.Brightness = hue, hue, size * 4
				Fx.burst(ground + v(0, high * 0.6, 0), { hue, C.White }, 6 + knock * 5, 16 + knock * 6, 0.7)
				if knock >= 2 and not rays then
					rays = Fx.rays(ground + v(0, high * 0.5, 0), hue, 20, 12)
				end
				local before, after = gap, 0.02 + knock * 0.035
				during(if quick then 0.26 else 0.5, function(t, now)
					gap = before + (after - before) * math.min(1, t * 5)
					egg.set(spot * ang(math.sin(now * 47) * 0.07 * (1 - t) * (1 + knock), now * 0.4, math.sin(now * 38) * 0.14 * (1 - t) * (1 + size)), gap + math.sin(now * 30) * 0.006)
					look(from(5 - knock, 4, 25.5 - knock * 3), ground + v(0, high * 0.5, 0), 58 - knock * 3)
				end)
			end
			-- It lifts off, spins, and can't hold any longer.
			Sound.play("riser", 1.1, 0.5)
			during(if quick then 0.35 else 0.85, function(t, now)
				egg.set(spot * cf(math.sin(now * 70) * 0.12 * t, smooth(t) * 5, 0) * ang(0, now * now * 16, 0), gap + t * t * 0.16)
				egg.lamp.Brightness = 4 + t * 8
				look(from(2, 4 + t * 3, 17 + t * 5), ground + v(0, high * 0.5 + smooth(t) * 5, 0), 50 + t * 14)
			end)
			if rays then
				rays()
			end
			skipped = false
			egg.light:Destroy()
			whiteout(0.95)
			Sound.play("hatch", 1, 1)
			task.delay(0.5, Sound.play, "roar", 1.45 - animal.rarity * 0.07, 0.5)
			local burst = ground + v(0, high * 0.5 + 5, 0)
			Fx.flash(burst, rare.color, 34, 0.4)
			Fx.ring(cf(ground + v(0, 0.4, 0)), rare.color, 44, 0.9, nil, 4)
			Fx.ring(cf(burst), C.White, 24, 0.5, spot.Rotation * ang(math.pi / 2, 0, 0), 2)
			Fx.burst(burst, { rare.color, C.White, C.Gold }, 30, 40, 1.4)
			Fx.confetti(burst, 30 + animal.rarity * 6)
			Fx.shake(1.6, 0.5)
			if animal.rarity >= 6 then
				Sky.force("galaxy")
			end
			-- And there it is.
			local star = Rig.new(item.a, { scale = math.min(Rules.scale(item.a, 1, 30, (ModelLibrary.bounds(item.a))), 6) })
			star.model.Parent = workspace
			local _, extent = star.model:GetBoundingBox()
			local tall = math.max(extent.Y, extent.X * 0.7, 7)
			local stop = Fx.rays(ground + v(0, tall * 0.5, 0), rare.color, tall * 2.4 + 12, 14)
			local _, popA = words(string.upper(animal.name), if #animal.name > 16 then 60 else 76, 0.75, rare.color)
			local _, popB = words(`{rare.name}   +{Format.cash(item.income)}/s`, 32, 0.84, C.White)
			popA(2.6, 0.3)
			popB(1.6)
			ask("CONTINUE")
			local began, sparkle = os.clock(), 0
			while not (skipped and os.clock() - began > 0.4) and os.clock() - began < 9 do
				if skipped then
					skipped = false
				end
				local now = os.clock() - began
				if now < 1.6 then
					egg.fling(spot * cf(0, 5, 0), now)
				elseif egg.model.Parent then
					egg.model:Destroy()
				end
				local drop = math.max(0, 1 - now * 2.6)
				local seat = spot * cf(0, drop * drop * 7, 0) * ang(0, math.sin(now * 0.8) * 0.35 + drop * 6, 0)
				if now > 0.5 and now < 2.9 then
					Rig.act(star, seat, if animal.rarity >= 4 then "roar" else "jump", now - 0.5, 2.4, now)
				else
					Rig.pose(star, seat, "idle", now)
				end
				local far = tall * 1.35 + 10
				look(from(math.sin(now * 0.4) * far * 0.3, tall * 0.3 + 2, far + drop * 8), ground + v(0, tall * 0.42, 0), 60)
				if now > sparkle then
					sparkle = now + 0.25
					Fx.glint((spot * cf(math.random(-9, 9), math.random(2, 14), math.random(-3, 5))).Position, 2.4, C.White, 0.6)
				end
				RunService.RenderStepped:Wait()
			end
			stop()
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
