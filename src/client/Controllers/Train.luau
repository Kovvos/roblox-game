--!nonstrict
-- Punching your own bag: step into the ring, tap to swing, watch the power bar fill.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Rules = require(Shared.Rules)
local StoreIds = require(Shared.StoreIds)
local Hud = require(script.Parent.Parent.UI.Hud)
local Kit = require(script.Parent.Parent.UI.Kit)
local Fx = require(script.Parent.Fx)
local Input = require(script.Parent.Input)
local Lane = require(script.Parent.Lane)
local Sound = require(script.Parent.Sound)
local State = require(script.Parent.State)
local World = require(script.Parent.World)
local Train = { active = false }
local make, C, rgb = Kit.make, Kit.Color, Color3.fromRGB
local player = Players.LocalPlayer
local ui, fill, label, nextLabel, gain
local arm, punchAt = 0, -10

function Train.build(gui)
	ui = make("Frame", { Name = "Train", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })
	local top = make("Frame", { Name = "Top", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 74), Size = UDim2.fromOffset(460, 100), BackgroundTransparency = 1, Parent = ui })
	label = Kit.text("", 31, { Italic = true, TextColor3 = rgb(255, 176, 30), Parent = top }, 4)
	nextLabel = Kit.text("", 19, { Italic = true, Position = UDim2.fromOffset(0, 38), Parent = top }, 3)
	local bar
	bar, fill = Kit.bar(UDim2.new(1, 0, 0, 26), C.Red)
	bar.Position, bar.Parent = UDim2.fromOffset(0, 66), top
	gain = Kit.text("", 17, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = bar })
	local big = make("TextButton", { Name = "Punch", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -150, 1, -100), Size = UDim2.fromOffset(150, 150), BackgroundColor3 = C.White, Parent = ui }, { Kit.corner(75), Kit.stroke(6), Kit.gradient(rgb(200, 110, 255), rgb(100, 20, 210)) })
	Kit.icon("glove", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(84, 84), Parent = big })
	Kit.text("HIT!", 27, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Parent = big }, 4)
	local scale = make("UIScale", { Parent = big })
	big.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			scale.Scale = 0.86
			Kit.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
			Net.fire("Tap")
			Train.swing()
		end
	end)
	local stop = Kit.button("STOP", C.Red, UDim2.fromOffset(170, 54), function()
		Train.leave()
	end, 26)
	stop.root.Name, stop.root.AnchorPoint, stop.root.Position, stop.root.Parent = "Stop", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -24), ui
	local double = Kit.button("x2 POWER", C.Orange, UDim2.fromOffset(190, 54), function()
		Lane.pass("power2")
	end, 21, "power")
	double.root.Name, double.root.AnchorPoint, double.root.Position, double.root.Parent = "Double", Vector2.new(0.5, 1), UDim2.new(0.5, 196, 1, -24), ui
	local K = Enum.KeyCode
	Input.bind("train", K.ButtonR2, K.Space, function()
		Net.fire("Tap")
		Train.swing()
	end)
	Input.bind("train", K.ButtonB, K.Q, function()
		Train.leave()
	end)
	Input.bind("train", K.ButtonY, K.T, function()
		if double.root.Visible then
			Lane.pass("power2")
		end
	end)
	Kit.hint(big, "train", K.ButtonR2, { Position = UDim2.fromScale(0.12, 0.14), Size = 48 })
	Kit.hint(stop.root, "train", K.ButtonB)
	Kit.hint(double.root, "train", K.ButtonY)
	State.onChange(function(data)
		double.root.Visible = not data.passes.power2
	end)
end

function Train.swing()
	punchAt = os.clock()
	arm = 1 - arm
end

-- The TRAIN button: takes you to your own bag from anywhere.
function Train.go()
	local pens = ReplicatedStorage:FindFirstChild("Pens")
	local pen = pens and pens:FindFirstChild(tostring(player:GetAttribute("Plot")))
	if pen and player.Character and not Lane.active and not player:GetAttribute("Raiding") then
		Kit.closeAll()
		player.Character:PivotTo(pen:GetAttribute("Origin").Rotation + pen:GetAttribute("Train") + Vector3.new(0, 4, 0))
	end
end

function Train.leave()
	if Train.active then
		Net.fire("Train", false)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local pen = ReplicatedStorage.Pens:FindFirstChild(tostring(player:GetAttribute("Plot")))
		if root and pen then
			player.Character:PivotTo(pen:GetAttribute("Origin").Rotation + pen:GetAttribute("Train") + pen:GetAttribute("Origin").LookVector * 12 + Vector3.new(0, 4, 0))
		end
	end
end

-- Turns a shoulder on the real character, after its own animation has run.
local function throw(character, side, angle)
	local upper, torso = character:FindFirstChild(side .. "UpperArm"), character:FindFirstChild("Torso")
	local joint = (upper and upper:FindFirstChild(side .. "Shoulder")) or (torso and torso:FindFirstChild(side .. " Shoulder"))
	if joint then
		joint.Transform = if upper then CFrame.Angles(math.rad(angle), 0, 0) else CFrame.Angles(0, 0, math.rad(if side == "Right" then angle else -angle))
	end
	local lower = character:FindFirstChild(side .. "LowerArm")
	local elbow = lower and lower:FindFirstChild(side .. "Elbow")
	if elbow then
		elbow.Transform = CFrame.Angles(math.rad(math.max(0, 92 - angle)), 0, 0)
	end
end

function Train.start()
	Net.listen("Fx", function(kind, amount, hits)
		if kind == "hit" then
			local bag = World.knock(player:GetAttribute("Plot") or 0, 3 + hits)
			if os.clock() - punchAt > 0.25 then
				Train.swing()
			end
			if bag then
				local at = bag:GetPivot().Position - Vector3.new(0, 8, 0)
				Fx.number(at + Vector3.new(0, 4, 0), `+{Format.number(amount)}`, rgb(255, 176, 30), math.min(44, 28 + hits * 4))
				Fx.burst(at, { C.White, C.Gold }, 3 + hits, 13, 0.55)
				Fx.shake(0.1 + hits * 0.04, 0.12)
			end
			Sound.punch(math.min(0.5, 0.15 + hits * 0.08))
		end
	end)
	UserInputService.InputBegan:Connect(function(input, taken)
		if Train.active and not taken and input.UserInputType == Enum.UserInputType.MouseButton1 then
			Net.fire("Tap")
			Train.swing()
		end
	end)
	RunService.PreSimulation:Connect(function()
		if Train.active and player.Character then
			local t = math.clamp((os.clock() - punchAt) / 0.22, 0, 1)
			local out = math.sin(t * math.pi) * 48
			throw(player.Character, "Right", 44 + (if arm == 0 then out else 0))
			throw(player.Character, "Left", 44 + (if arm == 1 then out else 0))
		end
	end)
	task.spawn(function()
		local armed = true
		while true do
			task.wait(0.1)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local pens = ReplicatedStorage:FindFirstChild("Pens")
			local pen = pens and pens:FindFirstChild(tostring(player:GetAttribute("Plot")))
			if not root or not pen or not State.data then
				continue
			end
			local spot = pen:GetAttribute("Train")
			local gap = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(spot.X, 0, spot.Z)).Magnitude
			if gap < 6.6 and armed and not Lane.active and not Kit.anyOpen() then
				armed = false
				Net.fire("Train", true)
				local face = (pen:GetAttribute("Origin").Rotation * CFrame.Angles(0, math.pi, 0)) + spot + Vector3.new(0, 3.6, 0)
				player.Character:PivotTo(face)
				workspace.CurrentCamera.CFrame = CFrame.lookAt((face * CFrame.new(9, 7, 17)).Position, face.Position)
			elseif gap > 9 then
				armed = true
			end
			local on = player:GetAttribute("Training") == true
			if on ~= Train.active then
				Train.active, ui.Visible = on, on
				local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid.WalkSpeed, humanoid.JumpHeight = if on then 0 else 32, if on then 0 else 8.5
				end
				GuiService.TouchControlsEnabled = not on
			end
			if on then
				local power = player:GetAttribute("Power") or 0
				local zone = Rules.zones(power)
				local goal = Config.Zones[zone + 1]
				label.Text = `POWER: {Format.number(power)}`
				nextLabel.Text = if goal then `NEXT: {goal.name}` else "NEXT: THE FAR WALL"
				local need = if goal then goal.need else Config.FullPower
				gain.Text = `{Format.number(power)} / {Format.number(need)}`
				fill(power / need)
			end
		end
	end)
end

return Train
