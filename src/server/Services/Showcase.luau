--!strict
-- The server only places an invisible core with a label; each player's device draws the model.
-- That keeps servers light and lets phones skip anything far away.
local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage").Shared
local ModelLibrary = require(Shared.ModelLibrary)

local Showcase = {}

function Showcase.place(look: string, cf: CFrame, size: Vector3, golden: boolean?): Part
	local natural, middle = ModelLibrary.bounds(look)
	local scale = math.min(size.X / natural.X, size.Y / natural.Y, size.Z / natural.Z)
	local core = Instance.new("Part")
	core.Name = "Shown"
	core.Size = Vector3.new(2, 2, 2)
	-- cf is where the bottom of the model rests.
	core.CFrame = cf * CFrame.new(0, natural.Y * scale / 2, 0)
	core.Transparency = 1
	core.Anchored = true
	core.CanCollide = false
	core.CanTouch = false
	core.CanQuery = false
	core.CastShadow = false
	core:SetAttribute("Look", look)
	core:SetAttribute("Scale", scale)
	core:SetAttribute("Golden", golden == true)
	core:SetAttribute("Drop", middle.Y * scale)
	CollectionService:AddTag(core, "Showcase")
	return core
end

return Showcase
