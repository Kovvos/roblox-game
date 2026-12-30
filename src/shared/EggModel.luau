--!strict
-- Builds every egg out of simple parts, for the world and for UI viewports.
-- Eggs are 3 studs tall before scaling, centred on the "Shell" part.
local Config = require(script.Parent.Config)
local Eggs = require(script.Parent.Eggs)

local EggModel = {}
local GOLD = Color3.fromRGB(255, 205, 64)

-- Radius of the shell at height y. Two overlapping ellipsoids give a real egg profile.
local function radiusAt(y: number): number
	local function ellipse(center: number, half: number, wide: number): number
		local k = (y - center) / half
		return if math.abs(k) >= 1 then 0 else wide * math.sqrt(1 - k * k)
	end
	return math.max(ellipse(-0.25, 1.25, 1.18), ellipse(0.1, 1.42, 1.04))
end

local function around(angle: number, y: number, radius: number): CFrame
	-- Looks outward from the egg's axis.
	return CFrame.Angles(0, angle, 0) * CFrame.new(0, y, -radius)
end

function EggModel.build(id: string, golden: boolean?, scale: number?, welded: boolean?): Model
	local egg = Eggs.get(id)
	local size = scale or 1
	local model = Instance.new("Model")
	model.Name = egg.id

	local function add(name: string, dims: Vector3, cf: CFrame, color: Color3, kind: string?, glow: boolean?): BasePart
		local part = Instance.new("Part")
		part.Name = name
		part.Size = dims * size
		part.CFrame = CFrame.new(cf.Position * size) * cf.Rotation
		part.Color = color
		part.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = name == "Shell"
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if kind == "ball" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		elseif kind == "disc" then
			part.Shape = Enum.PartType.Cylinder
		end
		part.Parent = model
		return part
	end

	local shell = add("Shell", Vector3.new(2.36, 2.5, 2.36), CFrame.new(0, -0.25, 0), egg.shell, "ball")
	add("ShellTop", Vector3.new(2.08, 2.84, 2.08), CFrame.new(0, 0.1, 0), egg.shell, "ball")
	model.PrimaryPart = shell

	local function accent(color: Color3): Color3
		return if golden then color:Lerp(GOLD, 0.75) else color
	end

	local TAU = math.pi * 2
	for _, f in egg.features do
		local kind = f[1]
		if kind == "spots" then
			local count, color, spot, glow = f[2], accent(f[3]), f[4], f[5]
			for i = 1, count do
				local y = -0.95 + 2.05 * (i - 0.5) / count
				add("Spot", Vector3.new(spot, spot, 0.16), around(i * 2.4, y, radiusAt(y) - 0.03), color, "ball", glow)
			end
		elseif kind == "bands" then
			for _, y in f[2] do
				local w = (radiusAt(y) + 0.05) * 2
				add("Band", Vector3.new(0.2, w, w), CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2), accent(f[3]), "disc", f[4])
			end
		elseif kind == "petals" then
			local y, count = f[2], f[3]
			for i = 1, count do
				local cf = around(i / count * TAU, y, radiusAt(y) + 0.22) * CFrame.Angles(math.rad(35), 0, 0)
				add("Petal", Vector3.new(0.5, 0.16, 0.86), cf, accent(f[4]), "ball", f[5])
			end
		elseif kind == "leaves" then
			for i = 0, 1 do
				local cf = CFrame.new(0, 1.5, 0) * CFrame.Angles(0, i * math.pi, 0) * CFrame.new(0, 0.16, -0.36) * CFrame.Angles(math.rad(28), 0, 0)
				add("Leaf", Vector3.new(0.46, 0.14, 0.95), cf, accent(f[2]), "ball")
			end
		elseif kind == "cap" then
			add("Cap", Vector3.new(0.95, 0.42, 0.95), CFrame.new(0, 1.42, 0), accent(f[2]), "ball")
		elseif kind == "spikes" then
			local count, len = f[2], f[4]
			for i = 1, count do
				local y = -0.85 + 1.9 * (i - 0.5) / count
				add("Spike", Vector3.new(0.24, 0.24, len * 1.6), around(i * 2.4, y, radiusAt(y) + len * 0.35), accent(f[3]), "ball")
			end
		elseif kind == "crystals" then
			local count, len = f[2], f[4]
			for i = 1, count do
				local y = -0.8 + 1.75 * (i - 0.5) / count
				local cf = around(i * 2.4, y, radiusAt(y) + len * 0.2) * CFrame.Angles(math.rad(22), 0, math.pi / 4)
				add("Crystal", Vector3.new(0.3, 0.3, len), cf, accent(f[3]), nil, egg.rarity >= 6)
			end
		elseif kind == "crown" then
			local count = f[2]
			for i = 1, count do
				local cf = around(i / count * TAU, 1.2, 0.62) * CFrame.Angles(math.rad(70), 0, 0)
				add("Crown", Vector3.new(0.28, 0.28, 0.95), cf, accent(f[3]), "ball", f[4])
			end
		elseif kind == "horns" then
			for side = -1, 1, 2 do
				local cf = CFrame.new(side * 0.72, 0.95, 0) * CFrame.Angles(0, 0, side * -0.95)
				for step = 1, 4 do
					cf *= CFrame.new(0, 0.3, 0)
					local thick = 0.44 - step * 0.07
					add("Horn", Vector3.new(thick, 0.52, thick), cf, accent(f[2]), "ball")
					if f[3] and step == 3 then
						add("Tine", Vector3.new(0.16, 0.5, 0.16), cf * CFrame.new(side * 0.2, 0.1, 0) * CFrame.Angles(0, 0, side * -0.9), accent(f[2]), "ball")
					end
					cf *= CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, side * 0.3)
				end
			end
		elseif kind == "ring" then
			local tilt = CFrame.Angles(math.rad(f[3]), 0, math.rad(f[3] * 0.5))
			for i = 1, 14 do
				add("Ring", Vector3.new(0.84, 0.13, 0.24), tilt * around(i / 14 * TAU, 0, 1.78), accent(f[2]), nil, f[4])
			end
		elseif kind == "halo" then
			for i = 1, 10 do
				add("Halo", Vector3.new(0.52, 0.13, 0.13), around(i / 10 * TAU, 2.3, 0.76), accent(f[2]), nil, true)
			end
		elseif kind == "wings" then
			for side = -1, 1, 2 do
				for feather = 0, 2 do
					local cf = CFrame.new(side * (1.35 + feather * 0.12), 0.45 - feather * 0.42, 0.35) * CFrame.Angles(0, side * -0.4, side * (0.75 - feather * 0.35))
					add("Feather", Vector3.new(1.35 - feather * 0.2, 0.42, 0.16), cf, accent(f[2]), "ball", f[3])
				end
			end
		elseif kind == "belly" then
			add("Belly", Vector3.new(1.6, 1.9, 0.6), CFrame.new(0, -0.25, -0.95), f[2], "ball")
			for side = -1, 1, 2 do
				add("Eye", Vector3.new(0.22, 0.28, 0.14), CFrame.new(side * 0.34, 0.72, -0.92), Color3.fromRGB(255, 255, 255), "ball")
			end
		elseif kind == "beak" then
			add("Beak", Vector3.new(0.42, 0.22, 0.5), CFrame.new(0, 0.48, -1.12), accent(f[2]), "ball")
		end
	end

	if golden then
		local w = (radiusAt(-0.7) + 0.06) * 2
		add("GoldBand", Vector3.new(0.26, w, w), CFrame.new(0, -0.7, 0) * CFrame.Angles(0, 0, math.pi / 2), GOLD, "disc")
	end

	if welded then
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				part.Anchored = false
				part.Massless = true
				if part ~= shell then
					local weld = Instance.new("WeldConstraint")
					weld.Part0 = shell
					weld.Part1 = part
					weld.Parent = part
				end
			end
		end
	end
	return model
end

-- Rarity glow. Only for eggs in the world, never in viewports.
function EggModel.addAura(model: Model, golden: boolean?)
	local egg = Eggs.get(model.Name)
	local shell = model.PrimaryPart
	if not shell or (egg.rarity < 3 and not golden) then
		return
	end
	local color = if golden and egg.rarity < 3 then GOLD else Config.Rarities[egg.rarity].color
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Aura"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.8
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.32), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(0.9, 1.5)
	emitter.Rate = 1 + egg.rarity
	emitter.Speed = NumberRange.new(0.6, 1.6)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = shell
	if egg.rarity >= 5 then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 8 + egg.rarity
		light.Brightness = 0.9
		light.Parent = shell
	end
end

return EggModel
