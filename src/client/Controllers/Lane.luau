--!nonstrict
-- Aiming down the boxing lane: drag to look, slide to move forward, press BOX.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Animals = require(Shared.Animals)
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local ModelLibrary = require(Shared.ModelLibrary)
local Net = require(Shared.Net)
local Rules = require(Shared.Rules)
local StoreIds = require(Shared.StoreIds)
local Hud = require(script.Parent.Parent.UI.Hud)
local Kit = require(script.Parent.Parent.UI.Kit)
local Cinematic = require(script.Parent.Cinematic)
local Fx = require(script.Parent.Fx)
local Input = require(script.Parent.Input)
local Rig = require(script.Parent.Rig)
local Sound = require(script.Parent.Sound)
local State = require(script.Parent.State)
local World = require(script.Parent.World)
local Lane = { active = false }
local make, C, rgb = Kit.make, Kit.Color, Color3.fromRGB
local v, cf, ang = Vector3.new, CFrame.new, CFrame.Angles
local player = Players.LocalPlayer

local lines = {}
local ui, crosshair, tagLabel, tagSmall, hint, knob, slider, luckyButton, tripleButton, autoButton, powerText
local wild, reach = {}, 100
local yaw, pitch, forward, wantForward = 0, -0.12, 0, 0
local aiming, playing, waiting, auto, lucky, triple = false, false, 0, false, false, false
local target, wall, eyeX = nil, nil, 0
local dragging, sliding = nil, nil
local entered, wantAuto = 0, -100
local arriving, snapTo, snap = false, 0, nil -- flying out to your biome; turning to an animal picked with a bumper

local function motion(one, now)
	local s = one.seed
	local x = one.x + math.sin(now * 0.45 + s) * 7
	local z = one.z + math.cos(now * 0.33 + s * 2) * 6
	local dx, dz = math.cos(now * 0.45 + s) * 7 * 0.45, -math.sin(now * 0.33 + s * 2) * 6 * 0.33
	return CFrame.lookAt(v(x, math.abs(math.sin(now * 5 + s)) * 0.5, z), v(x + dx, math.abs(math.sin(now * 5 + s)) * 0.5, z + dz - 1e-3))
end

-- Rarer animals are bigger out here too, up to a size that still fits between the walls.
local function body(one)
	local natural = ModelLibrary.bounds(one.a)
	local k = Rules.scale(one.a, 1, 34, natural) * 0.92
	one.tall = natural.Y * k
	return Rig.new(one.a, { scale = k })
end

local function clearWild()
	for _, one in wild do
		if one.rig then
			one.rig.model:Destroy()
		end
	end
	wild = {}
end

local function drawWall()
	if wall then
		wall:Destroy()
	end
	wall = Instance.new("Model")
	wall.Name = "RangeWall"
	local z = -reach
	-- One sheet of red light from wall to wall, with a bright line where it meets the floor.
	Fx.part(v(108, 50, 0.3), v(0, 25, z), rgb(255, 0, 60), { Transparency = 0.72, Parent = wall })
	Fx.part(v(108, 0.7, 1), v(0, 0.5, z), rgb(255, 190, 210), { Parent = wall })
	Fx.part(v(108, 0.12, 7), v(0, 0.3, z + 3), rgb(255, 40, 90), { Transparency = 0.75, Parent = wall })
	local sign = Fx.part(v(60, 12, 0.2), v(0, 13, z + 0.6), C.White, { Transparency = 1, Parent = wall })
	local gui = make("SurfaceGui", { Face = Enum.NormalId.Back, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 16, LightInfluence = 0, Parent = sign })
	Kit.text("MAX RANGE", 150, { Size = UDim2.fromScale(1, 0.72), TextColor3 = rgb(255, 50, 70), Parent = gui }, 12)
	Kit.text("Train at your punching bag to go further", 36, { Position = UDim2.fromScale(0, 0.72), Size = UDim2.fromScale(1, 0.28), Parent = gui }, 5)
	wall.Parent = workspace
end

local function freeze(on)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if humanoid and root then
		root.Anchored = on
	end
	GuiService.TouchControlsEnabled = not on -- the thumbstick would swallow half the screen while aiming
end

local function exit()
	if not Lane.active then
		return
	end
	aiming, auto = false, false
	clearWild()
	if wall then
		wall:Destroy()
		wall = nil
	end
	Net.fire("Lane", false)
	freeze(false)
	ui.Visible = false
	Hud.show(true)
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	workspace.CurrentCamera.FieldOfView = 70
	World.busy, Lane.active = false, false
	Lane.home()
end
Lane.exit = exit

-- Stands you in front of your own pen, looking in at your animals.
function Lane.home()
	local pens = ReplicatedStorage:FindFirstChild("Pens")
	local pen = pens and pens:FindFirstChild(tostring(player:GetAttribute("Plot")))
	if not pen or not player.Character then
		return
	end
	local at = pen:GetAttribute("Origin") * cf(0, 4, -Config.PenSize.Depth / 2 - 26) * ang(0, math.pi, 0)
	player.Character:PivotTo(at)
	local look = World.arrive(entered) or (at * cf(0, 6, -40)).Position
	workspace.CurrentCamera.CFrame = CFrame.lookAt((at * cf(0, 13, 20)).Position, look)
end

-- Takes you to the start line from anywhere.
function Lane.go()
	if Lane.active or not player.Character or player:GetAttribute("Raiding") then
		return
	end
	if workspace:GetAttribute("Closed") then
		return Hud.toast("The punch zone is closed for the night", "info")
	end
	Kit.closeAll()
	player.Character:PivotTo(cf(math.random(-14, 14), 4, 8))
end
-- The AUTO button in the hub: goes to the lane and starts punching.
function Lane.auto()
	local data = State.data
	if not data then
		return
	elseif not data.passes.auto then
		return Lane.pass("auto")
	end
	Lane.go()
	if not workspace:GetAttribute("Closed") then
		wantAuto = os.clock()
	end
end
-- Night has fallen. Whoever is between punches goes home; a punch in flight gets to finish.
function Lane.closing()
	if Lane.active and not playing then
		auto = false
		exit()
	end
end

local function resume()
	aiming, playing = true, false
	ui.Visible = true
end

local function enter()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	Lane.active, World.busy = true, true
	Kit.closeAll()
	Hud.show(false)
	freeze(true)
	eyeX = math.clamp(root.Position.X, -34, 34)
	yaw, pitch, forward, wantForward = 0, -0.1, 0, 0
	entered = os.clock()
	Hud.pick(1, true) -- gloves on
	Net.fire("Lane", true)
	-- Straight out to the furthest biome you have unlocked. Nobody has to drag themselves there.
	local zone = Rules.zones(player:GetAttribute("Power") or 0)
	local far = Rules.range(player:GetAttribute("Power") or 0)
	local out = math.clamp((zone - 1) * Config.Lane.ZoneLength + 6, 0, math.max(0, far - 34))
	arriving = true
	Cinematic.intro(cf(eyeX * (1 - math.min(1, out / 60)), 12, 14 - out), Config.Zones[zone])
	arriving = false
	forward, wantForward = out, out
	for _ = 1, 4 do -- the server may not have seen us arrive yet
		if next(wild) or not Lane.active then
			break
		end
		Net.fire("Lane", true)
		task.wait(0.5)
	end
	if Lane.active then
		drawWall()
		-- Starts out looking at the nearest animal in that biome.
		local near = nil
		for _, one in wild do
			if -one.z > out + 8 and (not near or one.z > near.z) then
				near = one
			end
		end
		if near then
			forward = math.clamp(math.max(out, -near.z - 46), 0, math.max(0, reach - 34))
			wantForward = forward
			local eye = v(eyeX * (1 - math.min(1, forward / 60)), 12, 14 - forward)
			local rx, ry = CFrame.lookAt(eye, motion(near, os.clock()).Position + v(0, 4, 0)):ToOrientation()
			yaw, pitch = ry, rx
		end
		auto = os.clock() - wantAuto < 15
		wantAuto = -100
		Lane.refresh()
		resume()
	else -- reset or sent home during the wind-up: hand the camera back
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		workspace.CurrentCamera.FieldOfView = 70
	end
end

local function punch()
	if not aiming or os.clock() < waiting then
		return
	end
	if not target then
		Kit.tween(hint, 0.08, { Rotation = 4 })
		task.delay(0.08, function()
			Kit.tween(hint, 0.2, { Rotation = 0 }, Enum.EasingStyle.Back)
		end)
		return
	end
	waiting = os.clock() + 1.4
	Net.fire("Punch", target.u, lucky and State.data.lucky > 0, triple)
end

-- The animal nearest a point on the screen, or nearest the crosshair.
local function pickTarget(camera, point)
	local best, score = nil, camera.ViewportSize.Y * (if Input.mode == "keyboard" then 0.14 else 0.22)
	local mid = point or camera.ViewportSize / 2
	for _, one in wild do
		if one.rig and one.rig.model.Parent then
			local spot, onScreen = camera:WorldToViewportPoint(one.at.Position + v(0, one.tall * 0.5, 0))
			if onScreen and spot.Z > 6 then
				local d = (Vector2.new(spot.X, spot.Y) - mid).Magnitude
				if d < score then
					best, score = one, d
				end
			end
		end
	end
	return best
end

-- A tap on an animal turns to it and punches. A tap anywhere else punches whatever is under the crosshair.
local function tap(at: Vector2)
	if not aiming then
		return
	end
	local camera = workspace.CurrentCamera
	local found = pickTarget(camera, at + GuiService:GetGuiInset())
	if found then
		if found ~= target then
			if target and target.line then
				target.line:Destroy()
				target.line = nil
			end
			target = found
		end
		pitch, yaw = CFrame.lookAt(camera.CFrame.Position, found.at.Position + v(0, found.tall * 0.5, 0)):ToOrientation()
	end
	punch()
end

-- Animals are built as you get near them and parked again when far away.
local function herd(camera, now)
	local eye = camera.CFrame.Position
	for _, one in wild do
		one.at = motion(one, now)
		local far = eye.Z - one.at.Position.Z
		local near = far > -12 and far < 240
		if near and not one.rig then
			one.rig = body(one)
			one.rig.model.Parent = workspace
		elseif one.rig then
			one.rig.model.Parent = if near then workspace else nil
		end
		if near then
			Rig.pose(one.rig, one.at, "run", now * 0.6 + one.seed)
		end
	end
end

-- The bumpers jump the aim from one animal to the next, left or right, and then to the ones further off.
local function hop(by)
	if not aiming or auto then
		return
	end
	local camera, list = workspace.CurrentCamera, {}
	for _, one in wild do
		if one.at then
			local away = camera.CFrame.Position.Z - one.at.Position.Z
			if away > 14 and away < 150 then
				table.insert(list, { one = one, x = math.atan2(one.at.Position.X - camera.CFrame.Position.X, away) })
			end
		end
	end
	if #list == 0 then
		return
	end
	table.sort(list, function(a, b)
		return a.x < b.x
	end)
	local at = nil
	for i, item in list do
		if item.one == target or item.one == snap then
			at = i
		end
	end
	local pick = if at then (at - 1 + by) % #list + 1 elseif by > 0 then 1 else #list
	snap, snapTo = list[pick].one, os.clock() + 0.45
	Sound.play("zip", 1.3, 0.25)
end

local function step(dt)
	local camera = workspace.CurrentCamera
	local now = os.clock()
	if arriving and Lane.active then
		herd(camera, now)
	end
	if not aiming then
		return
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.W) then
		wantForward += dt * 90
	elseif UserInputService:IsKeyDown(Enum.KeyCode.S) then
		wantForward -= dt * 90
	end
	-- Controller: left stick moves along the lane, right stick aims. Aim slows down over an animal and leans toward it.
	local move, aim = Input.stick(Enum.KeyCode.Thumbstick1), Input.stick(Enum.KeyCode.Thumbstick2)
	if not auto then
		wantForward += move.Y * dt * 120
		local slow = if target then 0.5 else 1
		yaw -= aim.X * math.abs(aim.X) ^ 0.5 * dt * 1.9 * slow
		pitch += aim.Y * math.abs(aim.Y) ^ 0.5 * dt * 1.3 * slow
		if target and Input.mode == "gamepad" and (aim.Magnitude > 0 or move.Magnitude > 0) then
			local rx, ry = CFrame.lookAt(camera.CFrame.Position, target.at.Position + v(0, target.tall * 0.5, 0)):ToOrientation()
			yaw += (ry - yaw) * math.min(1, dt * 1.8)
			pitch += (rx - pitch) * math.min(1, dt * 1.8)
		end
	end
	if snap and now < snapTo and snap.at and aim.Magnitude == 0 then
		local rx, ry = CFrame.lookAt(camera.CFrame.Position, snap.at.Position + v(0, (snap.tall or 6) * 0.5, 0)):ToOrientation()
		yaw += (ry - yaw) * math.min(1, dt * 14)
		pitch += (rx - pitch) * math.min(1, dt * 14)
	else
		snap = nil
	end
	if auto then
		-- Slides toward the most valuable animal in range, then lines it up.
		local goal, value = nil, -1
		for _, one in wild do
			local worth = Animals.ById[one.a].base
			if worth > value then
				goal, value = one, worth
			end
		end
		if goal then
			wantForward = 14 - goal.z - 42
			local at = motion(goal, now).Position
			local turn = CFrame.lookAt(camera.CFrame.Position, at + v(0, 3.5, 0))
			local rx, ry = turn:ToOrientation()
			yaw += (ry - yaw) * math.min(1, dt * 7)
			pitch += (rx - pitch) * math.min(1, dt * 7)
			if target == goal and math.abs(wantForward - forward) < 9 then
				punch()
			end
		end
	end
	local most = math.max(0, reach - 34)
	wantForward = math.clamp(wantForward, 0, most)
	forward += (wantForward - forward) * math.min(1, dt * 7)
	yaw, pitch = math.clamp(yaw, -1, 1), math.clamp(pitch, -0.6, 0.35)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 70
	camera.CFrame = cf(eyeX * (1 - math.min(1, forward / 60)), 12 + math.sin(now * 1.3) * 0.12, 14 - forward) * ang(0, yaw, 0) * ang(pitch, 0, 0) * Fx.shaken()
	knob.Position = UDim2.new(0.5, 0, 1 - forward / math.max(1, most), 0)
	herd(camera, now)
	local found = pickTarget(camera)
	if found ~= target then
		if target and target.line then
			target.line:Destroy()
			target.line = nil
		end
		target = found
		if target then
			target.line = World.outline(target.rig.model, C.White)
			Sound.play("click", 1.8, 0.2)
		end
	end
	hint.Text = if not target then "AIM AT AN ANIMAL" elseif Input.mode == "gamepad" then "PUNCH!" elseif Input.mode == "touch" then "TAP TO PUNCH!" else "CLICK TO PUNCH!"
	hint.TextColor3 = if target then C.Gold else C.White
	tagLabel.Visible, tagSmall.Visible = target ~= nil, target ~= nil
	if target then
		local animal = Animals.ById[target.a]
		local rare = Config.Rarities[animal.rarity]
		tagLabel.Text, tagLabel.TextColor3 = string.upper(rare.name), rare.color
		tagSmall.Text = string.upper(animal.name)
	end
	for _, line in lines do
		line.BackgroundColor3 = if target then C.Red else C.White
	end
end

local function touching(input): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

function Lane.build(gui)
	ui = make("Frame", { Name = "Aim", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 10, Parent = gui })
	-- A spotlight: dark edges, bright middle.
	make("ImageLabel", { Name = "Vignette", BackgroundTransparency = 1, Size = UDim2.new(1, 400, 1, 300), Position = UDim2.fromOffset(-200, -150), Image = require(Shared.Art).vignette or "", ImageTransparency = 0.12, ZIndex = 0, Parent = ui })
	make("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(0, 900, 0, 74), BackgroundColor3 = C.White, BorderSizePixel = 0, ZIndex = 0, Parent = ui }, { make("UIGradient", { Color = ColorSequence.new(rgb(0, 0, 0)), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) }) }) })
	hint = Kit.text("AIM AT AN ANIMAL", 38, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 74), Size = UDim2.fromOffset(700, 46), Parent = ui }, 5)
	crosshair = make("Frame", { Name = "Crosshair", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(64, 64), BackgroundTransparency = 1, Parent = ui })
	for i = 0, 3 do
		lines[i + 1] = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(({ 0.5, 0.5, 0.12, 0.88 })[i + 1], ({ 0.12, 0.88, 0.5, 0.5 })[i + 1]), Size = if i < 2 then UDim2.fromOffset(5, 22) else UDim2.fromOffset(22, 5), BackgroundColor3 = C.White, Parent = crosshair }, { Kit.stroke(2) })
	end
	tagSmall = Kit.text("", 21, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, -96), Size = UDim2.fromOffset(500, 28), Parent = ui }, 3)
	tagLabel = Kit.text("", 48, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, -44), Size = UDim2.fromOffset(700, 56), Parent = ui }, 5)

	-- Distance slider
	slider = make("TextButton", { Name = "Slider", Text = "", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 26, 0.48, 0), Size = UDim2.fromOffset(74, 300), BackgroundTransparency = 1, Parent = ui })
	make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = rgb(255, 64, 64), Parent = slider }, { Kit.corner(3), Kit.stroke(2) })
	knob = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = C.White, Parent = slider }, { Kit.corner(13), Kit.stroke(4, rgb(255, 50, 50)) })
	Kit.text("FAR", 18, { Position = UDim2.new(0, 0, 0, -46), Parent = slider })
	Kit.text("NEAR", 18, { Position = UDim2.new(0, 0, 1, 26), Parent = slider })

	local row = make("Frame", { Name = "Options", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), Size = UDim2.fromOffset(780, 60), BackgroundTransparency = 1, Parent = ui }, { Kit.list(12, true, Enum.HorizontalAlignment.Center) })
	local function toggleLucky()
		if State.data.lucky < 1 then
			lucky = false
		else
			lucky = not lucky
		end
		Lane.refresh()
	end
	local function toggleTriple()
		if State.data.passes.triple then
			triple = not triple
		else
			Lane.pass("triple")
		end
		Lane.refresh()
	end
	local function toggleAuto()
		if State.data.passes.auto then
			auto = not auto
		else
			Lane.pass("auto")
		end
		Lane.refresh()
	end
	-- A soft dark strip, then plain words with a switch beside them.
	local function option(name, words, width, onClick)
		local home = make("Frame", { Name = name, Size = UDim2.fromOffset(width + 84, 56), BackgroundTransparency = 1, Parent = row })
		local label = Kit.text(words, 25, { Name = "Words", Size = UDim2.new(0, width, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = home }, 3.5)
		local switch = Kit.switch(38, onClick)
		switch.root.AnchorPoint, switch.root.Position, switch.root.Parent = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), home
		return { root = home, label = label, set = switch.set, switch = switch.root }
	end
	luckyButton = option("Lucky", "LUCKY", 150, toggleLucky)
	tripleButton = option("Triple", "TRIPLE PUNCH", 196, toggleTriple)
	local more = Kit.button("DETAILS", C.Blue, UDim2.fromOffset(110, 38), function()
		Lane.pass("triple")
	end, 20)
	autoButton = Kit.tile("spin", "AUTO", rgb(240, 62, 62), 60, toggleAuto)
	local leave = Kit.tile("home", "HOME", rgb(70, 120, 210), 60, exit)
	for i, button in { luckyButton, tripleButton, more, autoButton, leave } do
		button.root.Name = ({ "Lucky", "Triple", "Details", "Auto", "Exit" })[i]
		button.root.LayoutOrder, button.root.Parent = i, row
	end
	powerText = Kit.text("", 20, { Name = "Power", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 50, 1, -14), Size = UDim2.fromOffset(200, 28), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(255, 196, 30), Parent = ui }, 3)
	Kit.icon("arm", { Position = UDim2.fromOffset(-32, 0), Size = UDim2.fromOffset(28, 28), Parent = powerText })

	local K = Enum.KeyCode
	for _, item in { { luckyButton.switch, K.ButtonX, K.One, toggleLucky }, { tripleButton.switch, K.ButtonY, K.Two, toggleTriple }, { autoButton.root, K.ButtonL2, K.Three, toggleAuto }, { leave.root, K.ButtonB, K.Q, exit } } do
		Input.bind("lane", item[2], item[3], item[4])
		Kit.hint(item[1], "lane", item[2], { Position = UDim2.fromOffset(6, 2), Size = 38 })
	end
	-- There is no punch button: you tap the animal. A controller shows its trigger beside the words.
	Input.bind("lane", { K.ButtonR2, K.ButtonA }, K.Space, punch)
	for by, code in { [-1] = K.ButtonL1, [1] = K.ButtonR1 } do
		Input.bind("lane", code, if by < 0 then K.Left else K.Right, function()
			hop(by)
		end)
		Kit.hint(crosshair, "lane", code, { Position = UDim2.new(0.5, by * 190, 0.5, 0), Size = 44 })
	end
	Kit.hint(tagLabel, "lane", K.ButtonR2, { Position = UDim2.new(0.5, 0, 1, 118), Size = 56 })
	Kit.hint(slider, "lane", K.Thumbstick1, { Position = UDim2.new(1, 14, 0.5, 0), Size = 48 })
	Kit.hint(hint, "lane", K.Thumbstick2, { Position = UDim2.new(0.5, 250, 0.5, 0), Size = 46 })
	Kit.onLayout(function(compact)
		row.Position = UDim2.new(0.5, 0, 1, if compact then -12 else -20)
		slider.Size = if compact then UDim2.fromOffset(74, 220) else UDim2.fromOffset(74, 300)
		hint.Position = UDim2.new(0.5, 0, 0, if compact then 18 else 74)
	end)

	slider.InputBegan:Connect(function(input)
		if touching(input) then
			sliding = input
		end
	end)
	UserInputService.InputBegan:Connect(function(input, taken)
		if not aiming then
			return
		end
		if not taken and touching(input) and input ~= sliding then
			local at = Vector2.new(input.Position.X, input.Position.Y)
			dragging = { input = input, last = at, from = at, began = os.clock(), far = 0 }
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		local mouse = input.UserInputType == Enum.UserInputType.MouseMovement
		if sliding and (input == sliding or mouse) then
			local t = 1 - (input.Position.Y - slider.AbsolutePosition.Y) / math.max(1, slider.AbsoluteSize.Y)
			wantForward = math.clamp(t, 0, 1) * math.max(0, reach - 34)
		elseif dragging and (input == dragging.input or mouse) then
			local at = Vector2.new(input.Position.X, input.Position.Y)
			local move = at - dragging.last
			dragging.last = at
			dragging.far = math.max(dragging.far, (at - dragging.from).Magnitude)
			yaw -= move.X * 0.0034
			pitch -= move.Y * 0.0034
		elseif aiming and input.UserInputType == Enum.UserInputType.MouseWheel then
			wantForward += input.Position.Z * 14
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if sliding and (input == sliding or input.UserInputType == Enum.UserInputType.MouseButton1) then
			sliding = nil
		end
		if dragging and (input == dragging.input or input.UserInputType == Enum.UserInputType.MouseButton1) then
			-- A quick touch that didn't wander is a punch; anything else was aiming.
			local quick = dragging.far < 16 and os.clock() - dragging.began < 0.35
			local at = dragging.from
			dragging = nil
			if quick then
				tap(at)
			end
		end
	end)
end

function Lane.pass(key)
	if StoreIds.passes[key] then
		Net.fire("Prompt", "pass", key)
	else
		Hud.toast("This pass isn't on sale yet. Check back soon!", "info")
	end
end

function Lane.refresh()
	local data = State.data
	if data then
		lucky = lucky and data.lucky > 0
		luckyButton.label.Text = `LUCKY x{data.lucky}`
		luckyButton.set(lucky)
		tripleButton.set(triple)
		-- Lucky Punches only show once you have some. New boxers get a clear screen.
		local known = data.stats.punches >= 3
		luckyButton.root.Visible = data.lucky > 0
		tripleButton.root.Visible, autoButton.root.Visible = known or data.passes.triple == true, known or data.passes.auto == true
		ui.Options.Details.Visible = known and not data.passes.triple
		autoButton.ready(if auto then "ON" else nil)
		powerText.Text = `{Format.number(player:GetAttribute("Power") or 0)} (x{Format.number(Config.Gloves[data.glove].power)})`
	end
end

function Lane.start()
	Net.listen("Wild", function(list, range)
		if not Lane.active then
			return
		end
		local moved = range ~= reach
		reach = range
		if wall and moved then
			drawWall()
		end
		local fresh = {}
		for _, one in list do
			local old = wild[one.u]
			fresh[one.u] = old or one
			wild[one.u] = nil
		end
		clearWild()
		wild = fresh
	end)
	Net.listen("Caught", function(result)
		local one = wild[result.u]
		if not one or not Lane.active then
			return
		end
		wild[result.u] = nil
		aiming, playing, target = false, true, nil
		ui.Visible = false
		if one.line then
			one.line:Destroy()
		end
		one.rig = one.rig or body(one)
		one.rig.model.Parent = workspace
		one.at = one.at or motion(one, os.clock())
		local ok, problem = pcall(Cinematic.play, result, { rig = one.rig, at = one.at, tall = one.tall }, auto)
		if not ok then
			warn("[Cinematic] " .. tostring(problem))
		end
		one.rig.model:Destroy()
		if Lane.active then
			if auto then
				resume()
			else
				exit() -- home, to watch it land in the pen
				local new, best = World.newest, result.results[1]
				if new and best.placed and ok then
					task.wait(0.75)
					if not Lane.active and not Cinematic.playing() then
						Hud.show(false)
						Cinematic.arrival(new.at, new.tall, new.glow, string.upper(Rules.title(best)), "HAS MOVED INTO YOUR PEN!")
						Hud.show(true)
					end
				end
			end
			if not result.results[1].placed then
				Hud.toast("Your pen is full. Open Animals to swap it in.", "info")
			end
		end
	end)
	State.onChange(Lane.refresh)
	RunService:BindToRenderStep("Aim", Enum.RenderPriority.Camera.Value + 1, step)
	player.CharacterAdded:Connect(function()
		if Lane.active and not playing then
			exit()
		end
	end)
	-- Stepping onto the orange strip starts aiming. You have to step off before it can start again.
	task.spawn(function()
		local armed = true
		while true do
			task.wait(0.1)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and State.data and not Lane.active then
				local on = math.abs(root.Position.X) < Config.Lane.HalfWidth and root.Position.Z < 14 and root.Position.Z > -20
				if on and armed and not player:GetAttribute("Raiding") and not workspace:GetAttribute("Closed") and not Cinematic.playing() then
					armed = false
					enter()
				elseif not on then
					armed = true
				end
			end
		end
	end)
end

return Lane
