--!strict
-- Puts the right shovel in the player's hand. It is welded, not a Tool, so it can't be dropped.
local Shared = game:GetService("ReplicatedStorage").Shared
local ShovelModel = require(Shared.ShovelModel)
local Sessions = require(script.Parent.Sessions)

local GearService = {}

function GearService.equip(session: Sessions.Session)
	local character = session.player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("Shovel")
	if old then
		old:Destroy()
	end
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then
		return
	end
	local model = ShovelModel.build(session.data.shovel)
	local handle = model.PrimaryPart :: BasePart
	local weld = Instance.new("Weld")
	weld.Name = "Grip"
	weld.Part0 = hand
	weld.Part1 = handle
	local drop = if hand.Name == "RightHand" then -0.15 else -0.95
	weld.C0 = CFrame.new(0, drop, 0) * CFrame.Angles(math.rad(-65), 0, 0)
	weld.C1 = CFrame.new(0, -0.3, 0)
	weld.Parent = handle
	model.Parent = character
end

return GearService
