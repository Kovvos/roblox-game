--!strict
-- A shovel along +Y: grip at the origin, blade at the top. Parts are welded to "Handle".
local Config = require(script.Parent.Config)

local ShovelModel = {}

function ShovelModel.build(tier: number, anchored: boolean?): Model
	local info = Config.Shovels[tier] or Config.Shovels[1]
	local model = Instance.new("Model")
	model.Name = "Shovel"
	local handle: Part? = nil

	local function add(class: string, size: Vector3, cf: CFrame, color: Color3, glow: boolean?)
		local part = Instance.new(class :: any) :: any
		part.Size = size
		part.CFrame = cf
		part.Color = color
		part.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Anchored = anchored == true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.Parent = model
		if not handle then
			part.Name = "Handle"
			handle = part
			model.PrimaryPart = part
		elseif not anchored then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = part
			weld.Parent = part
		end
	end

	local dark = info.handle:Lerp(Color3.new(0, 0, 0), 0.25)
	add("Part", Vector3.new(0.24, 3.4, 0.24), CFrame.new(0, 0.5, 0), info.handle)
	add("Part", Vector3.new(0.95, 0.26, 0.28), CFrame.new(0, -1.2, 0), dark)
	add("Part", Vector3.new(0.42, 0.5, 0.36), CFrame.new(0, 2.2, 0), dark)
	add("Part", Vector3.new(1.25, 1.05, 0.2), CFrame.new(0, 2.85, 0), info.blade, info.neon)
	-- Two wedges meet to form the point.
	add("WedgePart", Vector3.new(0.2, 0.7, 0.625), CFrame.new(-0.3125, 3.72, 0) * CFrame.Angles(0, math.rad(90), 0), info.blade, info.neon)
	add("WedgePart", Vector3.new(0.2, 0.7, 0.625), CFrame.new(0.3125, 3.72, 0) * CFrame.Angles(0, math.rad(-90), 0), info.blade, info.neon)
	if tier >= 5 then
		add("Part", Vector3.new(1.45, 0.18, 0.3), CFrame.new(0, 2.42, 0), Color3.fromRGB(255, 212, 92))
	end
	if tier >= 8 then
		add("Part", Vector3.new(0.42, 0.42, 0.42), CFrame.new(0, 2.9, 0) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 255, 255), true)
	end
	return model
end

return ShovelModel
