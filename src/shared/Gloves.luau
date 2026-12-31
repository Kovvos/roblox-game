--!strict
-- Builds any boxing glove out of rounded parts. The knuckles point toward -Z.
local Config = require(script.Parent.Config)
local Gloves = {}
local v = Vector3.new

function Gloves.build(tier: number, scale: number?, welded: boolean?, override: any?): Model
	local look = override or Config.Gloves[tier]
	local k = scale or 1
	local model = Instance.new("Model")
	model.Name = "Glove"
	local core: BasePart
	local function add(name: string, size: Vector3, at: CFrame, color: Color3, glow: boolean?, shape: string?)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size * k
		part.CFrame = CFrame.new(at.Position * k) * at.Rotation
		part.Color = color
		part.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Anchored = not welded
		part.Massless = true
		if shape == "ball" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		elseif shape == "disc" then
			part.Shape = Enum.PartType.Cylinder
		end
		part.Parent = model
		if name == "Fist" then
			core = part
		elseif welded then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = core, part
			weld.Parent = part
		end
	end
	local side = CFrame.Angles(0, math.pi / 2, 0)
	local shade = look.main:Lerp(Color3.new(0, 0, 0), 0.22)
	add("Fist", v(2.3, 2.2, 2.5), CFrame.new(), look.main, false, "ball")
	add("Knuckles", v(2.36, 1.5, 1.7), CFrame.new(0, 0.28, -0.62), look.main, false, "ball")
	add("Fold", v(2.0, 0.8, 1.5), CFrame.new(0, -0.62, -0.45), shade, false, "ball")
	add("Thumb", v(0.85, 0.9, 1.8), CFrame.new(-1.05, 0.2, -0.05) * CFrame.Angles(0, 0.2, 0), look.main, false, "ball")
	add("Band", v(0.4, 1.95, 1.95), CFrame.new(0, 0, 1.05) * side, look.trim, look.glow, "disc")
	add("Cuff", v(1.1, 1.75, 1.75), CFrame.new(0, 0, 1.7) * side, look.main, false, "disc")
	add("Rim", v(0.3, 1.95, 1.95), CFrame.new(0, 0, 2.3) * side, look.trim, look.glow, "disc")
	add("Badge", v(1.1, 0.3, 1.1), CFrame.new(0, 1, 0.15), look.trim, look.glow, "ball")
	model.PrimaryPart = core
	return model
end

return Gloves
