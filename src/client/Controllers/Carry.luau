--!nonstrict
-- The animal you picked in your bar, held over your head for everyone to see.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelLibrary = require(Shared.ModelLibrary)
local Fx = require(script.Parent.Fx)
local Rig = require(script.Parent.Rig)
local Sound = require(script.Parent.Sound)
local Train = require(script.Parent.Train)
local Carry = {}
local held = {} -- [player] = { rig, tall, since, show }

local function drop(who)
	if held[who] then
		held[who].rig.model:Destroy()
		held[who] = nil
	end
end
local function lift(who)
	drop(who)
	local id, mutation = string.match(who:GetAttribute("Hold") or "", "^(%w+):(%d+)$")
	if not id or not ModelLibrary.animal(id) then
		return
	end
	local size = ModelLibrary.bounds(id)
	local k = math.min(3.4 / size.Y, 4.6 / size.Z, 4.2 / size.X)
	local rig = Rig.new(id, { scale = k, mutation = tonumber(mutation) })
	rig.model.Name, rig.model.Parent = "Carried", workspace
	held[who] = { rig = rig, tall = size.Y * k, since = os.clock(), show = -10 }
end

-- The animal you are holding hops for the crowd.
function Carry.show()
	local mine = held[Players.LocalPlayer]
	if mine and os.clock() - mine.show > 1.1 then
		mine.show = os.clock()
		Sound.play("pop", 1, 0.5)
		if mine.at then
			Fx.number(mine.at.Position + Vector3.new(0, mine.tall + 0.6, 0), "<3", Color3.fromRGB(255, 110, 170), 34)
		end
	end
end

function Carry.start()
	local function follow(who)
		who:GetAttributeChangedSignal("Hold"):Connect(function()
			lift(who)
		end)
		lift(who)
	end
	for _, who in Players:GetPlayers() do
		follow(who)
	end
	Players.PlayerAdded:Connect(follow)
	Players.PlayerRemoving:Connect(drop)
	RunService.PreSimulation:Connect(function()
		for who in held do
			if who.Character then
				Train.arm(who.Character, "Right", 172)
				Train.arm(who.Character, "Left", 172)
			end
		end
	end)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local camera = workspace.CurrentCamera
		for who, one in held do
			local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
			local head = who.Character and (who.Character:FindFirstChild("Head") or root)
			-- Out of the way while you are aiming, and while anything fills the screen.
			local hidden = not head or not root or root.Anchored or camera.CameraType == Enum.CameraType.Scriptable
			one.rig.model.Parent = if hidden then nil else workspace
			if not hidden then
				local pop = math.min(1, (now - one.since) / 0.25)
				local rise = (1 - pop) ^ 2 * 2
				one.at = CFrame.new(head.Position + Vector3.new(0, head.Size.Y / 2 + 1.1 + rise, 0)) * root.CFrame.Rotation
				if now - one.show < 1.1 then
					Rig.act(one.rig, one.at, "jump", now - one.show, 1.1, now)
				else
					Rig.pose(one.rig, one.at, "idle", now)
				end
			end
		end
	end)
end

return Carry
