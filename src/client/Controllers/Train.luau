--!nonstrict
-- Punching your own bag: walk into the ring to start, tap your glove to hit faster, walk out to stop.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Rules = require(Shared.Rules)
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
local ui, fill, nextLabel, gain
local arm, punchAt = 0, -10

function Train.build(gui)
	ui = make("Frame", { Name = "Train", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })
	-- No buttons: walk in to start, walk out to stop. Just a slim bar towards the next zone, over your glove.
	local base = make("Frame", { Name = "Progress", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -76), Size = UDim2.fromOffset(340, 46), BackgroundTransparency = 1, Parent = ui })
	nextLabel = Kit.text("", 18, { Italic = true, Size = UDim2.new(1, 0, 0, 22), Parent = base }, 3)
	local bar
	bar, fill = Kit.bar(UDim2.new(1, 0, 0, 20), C.Red)
	bar.Position, bar.Parent = UDim2.fromOffset(0, 25), base
	gain = Kit.text("", 14, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = bar })
	Input.bind("train", Enum.KeyCode.ButtonR2, Enum.KeyCode.Z, function()
		Train.swing()
	end)
end

local function jab() -- just the arm
	punchAt = os.clock()
	arm = 1 - arm
	Hud.jab()
end
-- One punch, from the glove on screen or a button. At the bag it counts; anywhere else it's just for show.
function Train.swing()
	jab()
	if Train.active then
		Net.fire("Tap")
	else
		Sound.play("swing", 1.15, 0.3)
	end
end

-- Takes you to your own bag from anywhere.
function Train.go()
	local pens = ReplicatedStorage:FindFirstChild("Pens")
	local pen = pens and pens:FindFirstChild(tostring(player:GetAttribute("Plot")))
	if pen and player.Character and not Lane.active and not player:GetAttribute("Raiding") then
		Kit.closeAll()
		player.Character:PivotTo(pen:GetAttribute("Origin").Rotation + pen:GetAttribute("Train") + Vector3.new(0, 4, 0))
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

Train.arm = throw

function Train.start()
	Net.listen("Fx", function(kind, amount, hits)
		if kind == "hit" then
			local bag = World.knock(player:GetAttribute("Plot") or 0, 3 + hits)
			if os.clock() - punchAt > 0.25 then
				jab()
			end
			if bag then
				local at = bag:GetPivot().Position - Vector3.new(0, 8, 0)
				Fx.number(at + Vector3.new(0, 4, 0), `+{Format.number(amount)}`, rgb(255, 176, 30), math.min(44, 28 + hits * 4))
				local look = Config.Bags[Rules.bagTier(State.data.bag)]
				Fx.burst(at, { C.White, look.glow }, 3 + hits, 13 + Rules.bagTier(State.data.bag) * 2, 0.55)
				local worn = Config.Gloves[State.data.glove]
				if State.data.glove >= 5 then
					Fx.burst(at, { worn.trim }, math.floor(State.data.glove / 2), 20, 0.7)
					Fx.ring(CFrame.new(at), worn.trim, 3 + State.data.glove * 0.4, 0.28, CFrame.Angles(math.pi / 2, 0, 0), 0.5)
				end
				Fx.shake(0.1 + hits * 0.04, 0.12)
			end
			Sound.punch(math.min(0.5, 0.15 + hits * 0.08))
		end
	end)
	UserInputService.InputBegan:Connect(function(input, taken)
		if Train.active and not taken and input.UserInputType == Enum.UserInputType.MouseButton1 then
			Train.swing()
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(_, taken) -- on a phone, tap anywhere
		if Train.active and not taken then
			Train.swing()
		end
	end)
	RunService.PreSimulation:Connect(function()
		if (Train.active or os.clock() - punchAt < 0.24) and player.Character then
			local t = math.clamp((os.clock() - punchAt) / 0.22, 0, 1)
			local out = math.sin(t * math.pi) * 48
			throw(player.Character, "Right", 44 + (if arm == 0 then out else 0))
			throw(player.Character, "Left", 44 + (if arm == 1 then out else 0))
		end
	end)
	task.spawn(function()
		local asked = 0
		while true do
			task.wait(0.1)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local pens = ReplicatedStorage:FindFirstChild("Pens")
			local pen = pens and pens:FindFirstChild(tostring(player:GetAttribute("Plot")))
			if not root or not pen or not State.data then
				continue
			end
			-- Standing in the ring is training. Walking out of it stops.
			local spot = pen:GetAttribute("Train")
			local gap = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(spot.X, 0, spot.Z)).Magnitude
			local on = player:GetAttribute("Training") == true
			local inside = gap < (if on then 9 else 7) and not Lane.active
			if inside ~= on and os.clock() - asked > 0.5 then
				asked = os.clock()
				Net.fire("Train", inside)
			end
			if on ~= Train.active then
				Train.active, ui.Visible = on, on
				if on then
					Hud.pick(1, true)
				end
			end
			if on then -- standing still, you turn to face the bag
				local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.MoveDirection.Magnitude < 0.1 then
					local ahead = -pen:GetAttribute("Origin").LookVector
					local look = root.CFrame.LookVector
					if look:Dot(ahead) < 0.98 then
						Kit.tween(root, 0.18, { CFrame = CFrame.lookAt(root.Position, root.Position + ahead) })
					end
				end
			end
			if on then
				local power = player:GetAttribute("Power") or 0
				local zone = Rules.zones(power)
				local goal = Config.Zones[zone + 1]
				nextLabel.Text = if goal then `NEXT: {goal.name}` else "NEXT: THE FAR WALL"
				local need = if goal then goal.need else Config.FullPower
				gain.Text = `{Format.number(power)} / {Format.number(need)}`
				fill(power / need)
			end
		end
	end)
end

return Train
