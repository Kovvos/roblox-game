--!strict
-- The feel of speed: running on the treadmill, tapping for the bonus, and the Dash.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)
local Rules = require(Shared.Rules)
local Kit = require(script.Parent.Parent.UI.Kit)
local Sound = require(script.Parent.Sound)
local State = require(script.Parent.State)

local Speed = {}
local player = Players.LocalPlayer
local make, C = Kit.make, Kit.Color
local LANE = Grid.half(1) + 11
local POINTS = {
	Vector3.new(LANE, 3, -LANE), Vector3.new(LANE, 3, 0), Vector3.new(LANE, 3, LANE), Vector3.new(0, 3, LANE),
	Vector3.new(-LANE, 3, LANE), Vector3.new(-LANE, 3, 0), Vector3.new(-LANE, 3, -LANE), Vector3.new(0, 3, -LANE),
}

local function treadmill(gui: Instance)
	local card = Kit.card(UDim2.fromOffset(430, 150), C.Cream, { Name = "Training", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -84), Visible = false, Parent = gui })
	local total = Kit.text("0 Speed", 34, { Position = UDim2.fromOffset(0, 8), TextColor3 = Color3.fromRGB(110, 210, 255) }, 4)
	total.Parent = card
	local rate = Kit.text("", 20, { Position = UDim2.fromOffset(0, 48) })
	rate.Parent = card
	local tap = Kit.button("TAP FASTER", C.Orange, UDim2.fromOffset(250, 58), function() end, 24)
	tap.root.Position = UDim2.fromOffset(16, 80)
	tap.root.Parent = card
	local off = Kit.button("Get off", C.Blue, UDim2.fromOffset(132, 58), function()
		Net.fire("Train", false)
	end, 20)
	off.root.Position = UDim2.fromOffset(282, 80)
	off.root.Parent = card

	local lastTap, tapped = 0, 0
	local function pump()
		local now = os.clock()
		tapped = now
		if player:GetAttribute("Training") and now - lastTap > 0.2 then
			lastTap = now
			Net.fire("Tap")
			Sound.play("hit", 1.2, 0.2)
		end
	end
	tap.root.Activated:Connect(pump)
	UserInputService.InputBegan:Connect(function(input, taken)
		if not taken and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonR2) then
			pump()
		end
	end)
	UserInputService.JumpRequest:Connect(function()
		if player:GetAttribute("Training") then
			Net.fire("Train", false)
		end
	end)

	-- The body is held in place by the server, so the run is played by hand here.
	local tracks: { [Player]: AnimationTrack } = {}
	local function run(who: Player)
		local on = who:GetAttribute("Training") == true
		if who == player then
			card.Visible = on
		end
		if tracks[who] then
			tracks[who]:Stop(0.15)
			tracks[who] = nil
		end
		local character = who.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		local animate = character and character:FindFirstChild("Animate")
		local folder = animate and animate:FindFirstChild("run")
		local clip = folder and folder:FindFirstChildOfClass("Animation")
		if on and animator and clip then
			local track = animator:LoadAnimation(clip)
			track.Priority = Enum.AnimationPriority.Action
			track.Looped = true
			track:Play(0.15)
			track:AdjustSpeed(1.4)
			tracks[who] = track
		end
	end
	local function watch(who: Player)
		who:GetAttributeChangedSignal("Training"):Connect(function()
			run(who)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, who in Players:GetPlayers() do
		watch(who)
	end
	task.spawn(function()
		while true do
			local data = State.data()
			if data and card.Visible then
				local bonus = os.clock() - tapped < Config.Train.TapHold
				total.Text = `{Format.number((player:GetAttribute("Speed") or 0) :: number)} Speed`
				rate.Text = `+{Format.number(Rules.trainRate(data) * (if bonus then Config.Train.TapBonus else 1))} per second{if bonus then "  x1.5!" else ""}`
			end
			task.wait(0.1)
		end
	end)

	-- Belts slide while somebody runs on them.
	local bases = workspace:WaitForChild("Map"):WaitForChild("Bases")
	RunService.RenderStepped:Connect(function()
		for _, who in Players:GetPlayers() do
			local id = who:GetAttribute("Training") and who:GetAttribute("Base")
			local base = id and bases:FindFirstChild(`Base{id}`)
			local mill = base and base:FindFirstChild("Treadmill") :: Model?
			local deck = mill and mill.PrimaryPart
			if mill and deck then
				local slide, n = (os.clock() * 9) % 1.75, 0
				for _, slat in mill:GetChildren() do
					if slat.Name == "Slat" then
						(slat :: BasePart).CFrame = deck.CFrame * CFrame.new(0, 0.94, -5.1 + (n * 1.75 + slide) % 10.5)
						n += 1
					end
				end
			end
		end
	end)
end

local function dash(gui: Instance)
	local clock = Kit.text("", 44, { Name = "DashClock", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 112), Size = UDim2.fromOffset(400, 50), Visible = false }, 5)
	clock.Parent = gui
	local folder = Instance.new("Folder")
	folder.Name = "DashGate"
	folder.Parent = workspace
	local ring = {}
	for i = 1, 16 do
		ring[i] = make("Part", { Size = Vector3.new(4.6, 1, 1), Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Color = C.Gold, Transparency = 1, Parent = folder })
	end
	local started = 0
	player:GetAttributeChangedSignal("DashPoint"):Connect(function()
		local at = player:GetAttribute("DashPoint") :: number?
		if at == 1 then
			started = os.clock()
		end
		clock.Visible = at ~= nil
		for i, part in ring do
			part.Transparency = if at then 0.1 else 1
			if at then
				local before = POINTS[(at - 2) % #POINTS + 1]
				local gate = CFrame.lookAt(POINTS[at] + Vector3.new(0, 7, 0), before + Vector3.new(0, 7, 0))
				part.CFrame = gate * CFrame.Angles(0, 0, i / 16 * math.pi * 2) * CFrame.new(0, 10.5, 0)
				part.Color = if at == #POINTS then C.Green else C.Gold
			end
		end
	end)
	RunService.RenderStepped:Connect(function()
		if clock.Visible then
			local t = os.clock() - started
			local place = Rules.medal(t)
			local medal = place and Config.Dash.Medals[place]
			clock.Text = string.format("%.1f", t)
			clock.TextColor3 = if medal then medal.color else C.White
		end
	end)
end

-- The sky changes with the event so everyone notices.
local function sky()
	local tint = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	local function update()
		if tint then
			local color = if workspace:GetAttribute("Storm") then Color3.fromRGB(255, 236, 178) elseif workspace:GetAttribute("Rush") then Color3.fromRGB(226, 255, 226) else C.White
			Kit.tween(tint, 1.5, { TintColor = color })
		end
	end
	workspace:GetAttributeChangedSignal("Storm"):Connect(update)
	workspace:GetAttributeChangedSignal("Rush"):Connect(update)
end

function Speed.start(gui: Instance)
	treadmill(gui)
	dash(gui)
	sky()
end

return Speed
