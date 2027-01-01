--!strict
-- Builds any boxing glove out of chunky studded blocks. The knuckles point toward -Z.
local Config = require(script.Parent.Config)
local Gloves = {}
local v = Vector3.new

function Gloves.build(tier: number, scale: number?, welded: boolean?, override: any?): Model
	local look = override or Config.Gloves[tier]
	local k = scale or 1
	local model = Instance.new("Model")
	model.Name = "Glove"
	local core: BasePart
	local function add(name: string, size: Vector3, at: CFrame, color: Color3, glow: boolean?)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size * k
		part.CFrame = CFrame.new(at.Position * k) * at.Rotation
		part.Color = color
		part.Material = if glow then Enum.Material.Neon else Enum.Material.Plastic
		part.MaterialVariant = if glow then "" else "Studs"
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Anchored = not welded
		part.Massless = true
		part.Parent = model
		if name == "Fist" then
			core = part
		elseif welded then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = core, part
			weld.Parent = part
		end
	end
	-- Three crossed blocks make one chunky block with stepped corners.
	local function chunk(name: string, size: Vector3, at: CFrame, color: Color3, glow: boolean?, step: number?)
		local s = step or 0.34
		add(name, v(size.X, size.Y - s, size.Z - s), at, color, glow)
		add(name .. "Y", v(size.X - s, size.Y, size.Z - s), at, color, glow)
		add(name .. "Z", v(size.X - s, size.Y - s, size.Z), at, color, glow)
	end
	local shade = look.main:Lerp(Color3.new(0, 0, 0), 0.25)
	chunk("Fist", v(2.3, 2.1, 2.3), CFrame.new(0, 0.05, -0.1), look.main, false, 0.44)
	chunk("Knuckles", v(2.1, 1.3, 1), CFrame.new(0, 0.3, -1.05), look.main)
	add("Fold", v(1.9, 0.5, 0.9), CFrame.new(0, -0.55, -1.0), shade)
	chunk("Thumb", v(0.72, 0.8, 1.7), CFrame.new(-1.25, 0.1, -0.2) * CFrame.Angles(0, 0.12, 0), look.main, false, 0.26)
	chunk("Band", v(1.9, 1.8, 0.4), CFrame.new(0, 0, 1.15), look.trim, look.glow, 0.3)
	chunk("Cuff", v(1.7, 1.6, 1), CFrame.new(0, 0, 1.8), look.main, false, 0.3)
	chunk("Rim", v(1.9, 1.8, 0.34), CFrame.new(0, 0, 2.4), look.trim, look.glow, 0.3)
	add("Badge", v(1, 0.24, 1), CFrame.new(0, 1.12, -0.05), look.trim, look.glow)
	model.PrimaryPart = core
	return model
end

return Gloves
