--!nonstrict
-- Rolls the punch zone's shutter down for the night and back up in the morning, and keeps its sign up to date.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local Hud = require(script.Parent.Parent.UI.Hud)
local Fx = require(script.Parent.Fx)
local Lane = require(script.Parent.Lane)
local Sound = require(script.Parent.Sound)
local Night = {}
local player = Players.LocalPlayer
local HEIGHT = 44

function Night.left(): number
	return math.max(0, math.ceil((workspace:GetAttribute("OpensAt") or 0) - workspace:GetServerTimeNow()))
end

function Night.start()
	local hub = workspace:WaitForChild("Map"):WaitForChild("Hub")
	local slats, sign = {}, hub:WaitForChild("ZoneSign"):WaitForChild("Gui"):WaitForChild("Words")
	for _, slat in hub:WaitForChild("Shutter"):GetChildren() do
		table.insert(slats, { part = slat, row = slat:GetAttribute("Row"), home = slat.CFrame })
	end
	local down = if workspace:GetAttribute("Closed") then 1 else 0 -- 0 rolled up, 1 on the floor
	local placed = -1
	local function place()
		if down == placed then
			return
		end
		placed = down
		for _, slat in slats do
			-- Each slat waits behind the sign until it's its turn to come down.
			local y = slat.home.Position.Y + (1 - down) * HEIGHT
			slat.part.Transparency = if y > HEIGHT + 1 then 1 else 0
			slat.part.CanCollide = y < HEIGHT and down > 0.5
			slat.part.CFrame = slat.home + Vector3.new(0, math.min(y, HEIGHT + 3) - slat.home.Position.Y, 0)
		end
	end
	place()
	RunService.Heartbeat:Connect(function(dt)
		local goal = if workspace:GetAttribute("Closed") then 1 else 0
		if down ~= goal then
			down = if goal > down then math.min(1, down + dt / 1.5) else math.max(0, down - dt / 1.9)
			place()
		end
	end)
	local function change()
		local closed = workspace:GetAttribute("Closed") == true
		if closed then
			Sound.play("gate", 0.85, 0.7)
			task.delay(0.3, Sound.play, "night", 1, 0.55)
			Hud.announce("power", "PUNCH ZONE", "is closed!", "Good night! Training gives x2 power", Color3.fromRGB(150, 190, 255))
			task.delay(1.5, function()
				Fx.ring(CFrame.new(0, 0.5, 19), Color3.fromRGB(200, 210, 255), 26, 0.6)
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if workspace:GetAttribute("Closed") and root and not Lane.active and root.Position.Z < 20 and math.abs(root.Position.X) < Config.Lane.HalfWidth + 2 then
					Lane.home() -- nobody gets locked in
				end
			end)
		else
			Sound.play("gate", 1.15, 0.5)
			task.delay(1, Sound.play, "bell", 1, 0.8)
			Hud.announce("glove", "PUNCH ZONE", "is open!", "Ding ding! Good morning", Color3.fromRGB(255, 224, 90))
			task.delay(1.9, function()
				Fx.confetti(Vector3.new(0, 30, 24), 40)
			end)
		end
	end
	workspace:GetAttributeChangedSignal("Closed"):Connect(change)
	task.spawn(function()
		while true do
			sign.Text = if workspace:GetAttribute("Closed") then `OPENS IN 0:{string.format("%02d", Night.left())}` else "PUNCH ZONE"
			if workspace:GetAttribute("Closed") and Lane.active then
				Lane.closing()
			end
			task.wait(0.25)
		end
	end)
end

return Night
