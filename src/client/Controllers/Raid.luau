--!nonstrict
-- The Frost Cavern fight: Frostmaw, its health bar, the punch button and the ice slam to jump over.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Kit = require(script.Parent.Parent.UI.Kit)
local Fx = require(script.Parent.Fx)
local Input = require(script.Parent.Input)
local Rig = require(script.Parent.Rig)
local Sound = require(script.Parent.Sound)
local World = require(script.Parent.World)
local Cinematic = require(script.Parent.Cinematic)
local Hud = require(script.Parent.Parent.UI.Hud)
local Raid = {}
local make, C, rgb = Kit.make, Kit.Color, Color3.fromRGB
local player = Players.LocalPlayer
local at = Config.Raid.Center
local ui, fill, health
local boss, hurt, falling = nil, 0, nil

local function rootPart()
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local last = 0
local function hit()
	local root = rootPart()
	if not player:GetAttribute("Raiding") or not root or os.clock() - last < 1 / Config.Raid.HitsPerSecond then
		return
	end
	last = os.clock()
	if (root.Position - at).Magnitude > 40 then
		return Fx.number(root.Position + Vector3.new(0, 4, 0), "GET CLOSER!", C.White, 26)
	end
	Net.fire("RaidHit")
	hurt = os.clock()
	local spot = at + (root.Position - at).Unit * 17 + Vector3.new(0, 9, 0)
	Sound.punch(0.45)
	Fx.flash(spot, C.White, 8, 0.18)
	Fx.burst(spot, { C.Cyan, C.White }, 6, 20, 1)
	Fx.number(spot, ({ "POW!", "BAM!", "WHAM!", "BONK!" })[math.random(1, 4)], ({ C.Gold, C.Cyan, C.Orange, C.Pink })[math.random(1, 4)], 38)
	Fx.shake(0.25, 0.15)
end

-- A ring of ice spreads from the boss. Jump, or get pushed back.
local function slam()
	Sound.play("bass", 0.5, 0.9)
	Fx.ring(at + Vector3.new(0, 1, 0), C.Cyan, 74, 1.7, nil, 5)
	Fx.shake(0.7, 0.4)
	local started, struck = os.clock(), false
	while os.clock() - started < 1.7 do
		local t = (os.clock() - started) / 1.7
		local r = 74 * (1 - (1 - t) ^ 3)
		local root = rootPart()
		if root and not struck and player:GetAttribute("Raiding") then
			local flat = Vector3.new(root.Position.X - at.X, 0, root.Position.Z - at.Z)
			if math.abs(flat.Magnitude - r) < 2.5 then
				struck = true
				if root.Position.Y < 5.4 then
					root.AssemblyLinearVelocity = flat.Unit * 75 + Vector3.new(0, 40, 0)
					Sound.punch(0.8)
				end
			end
		end
		RunService.RenderStepped:Wait()
	end
end

function Raid.build(gui)
	ui = make("Frame", { Name = "Raid", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })
	local top = make("Frame", { Name = "Top", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, -60, 1, -30), Size = UDim2.fromOffset(460, 104), BackgroundTransparency = 1, Parent = ui })
	Kit.text("FROSTMAW", 36, { TextColor3 = C.Cyan, Parent = top }, 5)
	local bar
	bar, fill = Kit.bar(UDim2.new(1, 0, 0, 34), C.Blue)
	bar.Position, bar.Parent = UDim2.fromOffset(0, 46), top
	health = Kit.text("", 20, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = bar })
	Kit.text("Punch fast. Jump over the ice waves!", 18, { Position = UDim2.fromOffset(0, 84), Parent = top })
	local big = make("TextButton", { Name = "Punch", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -200, 1, -40), Size = UDim2.fromOffset(170, 170), BackgroundColor3 = C.White, Parent = ui }, { Kit.corner(85), Kit.stroke(7), Kit.gradient(rgb(255, 84, 74), rgb(176, 0, 18)) })
	Kit.icon("glove", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(94, 94), Parent = big })
	Kit.text("PUNCH!", 27, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Parent = big }, 4)
	big.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			hit()
		end
	end)
	Input.bind("raid", Enum.KeyCode.ButtonR2, Enum.KeyCode.F, hit)
	Kit.hint(big, "raid", Enum.KeyCode.ButtonR2, { Position = UDim2.fromScale(0.12, 0.14), Size = 52 })
	UserInputService.InputBegan:Connect(function(input, taken)
		if not taken and input.UserInputType == Enum.UserInputType.MouseButton1 then
			hit()
		end
	end)
end

function Raid.knockout()
	falling = os.clock()
	Fx.confetti(at + Vector3.new(0, 12, 0), 60)
	Fx.ring(at + Vector3.new(0, 1, 0), C.Gold, 50, 1, nil, 5)
	Sound.play("win", 1, 0.6)
end

local met = false -- seen its entrance this visit
function Raid.start()
	task.spawn(function()
		while true do
			local open = workspace:GetAttribute("RaidOpen")
			if open and not boss then
				boss, falling = Rig.new("boss3", { fit = Vector3.new(48, 32, 48) }), nil
				boss.model.Parent = workspace
			elseif not open and boss then
				task.wait(5)
				boss.model:Destroy()
				boss = nil
			end
			task.wait(0.5)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			if boss and not falling and not Cinematic.playing() and player:GetAttribute("Raiding") then
				slam()
			end
		end
	end)
	RunService.RenderStepped:Connect(function()
		local raiding = player:GetAttribute("Raiding") == true
		ui.Visible = raiding and not Cinematic.playing()
		local hp, most = workspace:GetAttribute("BossHealth") or 0, math.max(1, workspace:GetAttribute("BossMax") or 1)
		if raiding then
			health.Text = `{Format.number(hp)} / {Format.number(most)}`
			fill(hp / most)
		end
		if raiding and boss and not met then
			met = true
			task.spawn(function()
				Hud.show(false)
				Cinematic.boss(boss, at, 32)
				Hud.show(true)
			end)
		elseif not raiding then
			met = false
		end
		if boss and raiding and not boss.scene then
			local now = os.clock()
			local root = rootPart()
			local toward = if root then Vector3.new(root.Position.X, 0, root.Position.Z) else at + Vector3.new(0, 0, 10)
			local face = CFrame.lookAt(at, if (toward - at).Magnitude > 1 then toward else at + Vector3.new(0, 0, 10))
			local jolt = math.max(0, 1 - (now - hurt) * 6)
			if falling then
				local t = math.min(1, (now - falling) / 1.2)
				Rig.pose(boss, face * CFrame.new(0, math.sin(t * math.pi) * 12, 10 * t) * CFrame.Angles(0, 0, t * math.pi), "still", now)
			else
				Rig.pose(boss, face * CFrame.new(math.sin(now * 60) * jolt * 0.5, math.abs(math.sin(now * 2.4)) * 1.1, jolt * 1.6), "run", now * 0.4)
			end
		end
	end)
end

return Raid
