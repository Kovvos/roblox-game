--!strict
-- 3D icons made from parts, so every icon matches the game world.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local EggModel = require(Shared.EggModel)
local ModelLibrary = require(Shared.ModelLibrary)
local ShovelModel = require(Shared.ShovelModel)
local Kit = require(script.Parent.Kit)

local Icons = {}
local rgb = Color3.fromRGB

local function build(parts: { any }): Model
	local model = Instance.new("Model")
	for _, p in parts do
		local part = Instance.new("Part")
		part.Size = p[1]
		part.CFrame = p[2]
		part.Color = p[3]
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		if p[4] == "ball" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		elseif p[4] == "disc" then
			part.Shape = Enum.PartType.Cylinder
		end
		part.Parent = model
	end
	return model
end

local v, at, turn = Vector3.new, CFrame.new, function(x: number, y: number, z: number)
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local MODELS: { [string]: () -> (Model, number?, number?) } = {
	shop = function()
		local model = ShovelModel.build(5, true)
		model:PivotTo(turn(0, 0, 40))
		return model, 200, 5
	end,
	eggs = function()
		return EggModel.build("z1r4", false), 200, 10
	end,
	index = function()
		return build({
			{ v(3, 3.8, 0.9), at(), rgb(66, 156, 236) }, { v(2.8, 3.5, 0.66), at(0.2, 0, 0), rgb(255, 250, 236) },
			{ v(0.5, 3.8, 0.96), at(-1.3, 0, 0), rgb(40, 104, 178) }, { v(1.1, 1.4, 1), at(0.2, 0.2, 0), rgb(255, 214, 84), "ball" },
		}), 208, 14
	end,
	rebirth = function()
		local parts: { any } = {}
		for i = 1, 12 do
			parts[i] = { v(1.1, 0.55, 0.55), turn(0, 0, i * 30) * at(0, 1.7, 0), if i % 2 == 0 then rgb(190, 120, 255) else rgb(255, 214, 84) }
		end
		table.insert(parts, { v(1.5, 1.9, 1.5), at(), rgb(255, 255, 255), "ball" })
		return build(parts), 190, 6
	end,
	gift = function()
		return build({
			{ v(3, 2.2, 3), at(0, 0, 0), rgb(238, 84, 96) }, { v(3.4, 0.7, 3.4), at(0, 1.4, 0), rgb(255, 116, 126) }, { v(0.7, 3.1, 3.5), at(0, 0.3, 0), rgb(255, 220, 90) },
			{ v(3.5, 3.1, 0.7), at(0, 0.3, 0), rgb(255, 220, 90) }, { v(1.3, 0.7, 0.6), at(-0.6, 2.1, 0) * turn(0, 0, -30), rgb(255, 220, 90) }, { v(1.3, 0.7, 0.6), at(0.6, 2.1, 0) * turn(0, 0, 30), rgb(255, 220, 90) },
		}), 215, 20
	end,
	settings = function()
		local parts: { any } = { { v(0.8, 2.6, 2.6), turn(0, 90, 0), rgb(196, 204, 216), "disc" }, { v(0.9, 1.1, 1.1), turn(0, 90, 0), rgb(70, 62, 78), "disc" } }
		for i = 1, 8 do
			table.insert(parts, { v(0.7, 0.8, 0.8), turn(0, 0, i * 45) * at(0, 1.45, 0), rgb(196, 204, 216) })
		end
		return build(parts), 195, 6
	end,
	cash = function()
		return build({
			{ v(4, 0.5, 2.2), at(0, 0, 0), rgb(72, 172, 84) }, { v(4, 0.5, 2.2), at(0.15, 0.6, 0.1), rgb(92, 200, 100) }, { v(4, 0.5, 2.2), at(0, 1.2, 0), rgb(116, 222, 118) },
			{ v(0.8, 1.9, 2.3), at(0, 0.6, 0.05), rgb(255, 246, 220) },
		}), 215, 34
	end,
	speed = function()
		return build({ { v(1.1, 2.4, 0.7), at(0.5, 1, 0) * turn(0, 0, -20), rgb(255, 206, 64) }, { v(2.2, 0.8, 0.7), at(0, 0, 0), rgb(255, 206, 64) }, { v(1.1, 2.4, 0.7), at(-0.5, -1, 0) * turn(0, 0, -20), rgb(255, 176, 46) } }), 190, 5
	end,
	luck = function()
		local parts: { any } = { { v(0.35, 2, 0.35), at(0.3, -1.6, 0) * turn(0, 0, 14), rgb(62, 142, 62) } }
		for i = 0, 3 do
			table.insert(parts, { v(1.6, 1.6, 0.5), turn(0, 0, 45 + i * 90) * at(0, 1, 0), rgb(98, 206, 92), "ball" })
		end
		return build(parts), 192, 4
	end,
	carry = function()
		return build({
			{ v(2.8, 3.2, 1.6), at(), rgb(255, 134, 58) }, { v(2.2, 1.3, 0.6), at(0, -0.6, -1), rgb(255, 172, 96) }, { v(2.9, 0.9, 1.8), at(0, 1.3, -0.1), rgb(214, 98, 40) },
			{ v(0.5, 0.5, 0.5), at(0, 0.8, -1), rgb(255, 220, 90) }, { v(1, 0.5, 0.4), at(0, 1.95, 0), rgb(70, 54, 62) },
		}), 205, 12
	end,
	boots = function()
		return build({ { v(1.3, 2, 1.4), at(0, 0.6, 0.5), rgb(66, 156, 236) }, { v(1.4, 1, 2.6), at(0, -0.8, -0.1), rgb(66, 156, 236) }, { v(1.5, 0.4, 2.8), at(0, -1.4, -0.1), rgb(255, 250, 240) }, { v(1.45, 0.4, 1.55), at(0, 1.5, 0.5), rgb(255, 214, 84) } }), 245, 12
	end,
	slots = function()
		local model = EggModel.build("z1r1", false, 0.8)
		local stand = Instance.new("Part")
		stand.Size = v(3, 0.8, 3)
		stand.CFrame = at(0, -1.7, 0)
		stand.Color = rgb(255, 206, 64)
		stand.Material = Enum.Material.SmoothPlastic
		stand.Parent = model
		return model, 205, 14
	end,
	potion = function()
		return build({ { v(2.6, 2.6, 2.6), at(0, -0.4, 0), rgb(178, 110, 240), "ball" }, { v(1, 1.2, 1), at(0, 1.1, 0), rgb(226, 240, 255) }, { v(1.3, 0.5, 1.3), at(0, 1.8, 0), rgb(196, 134, 84) }, { v(0.7, 0.7, 0.3), at(-0.5, 0, -1.15), rgb(236, 206, 255), "ball" } }), 195, 8
	end,
	gem = function()
		return build({ { v(2, 2, 2), turn(0, 45, 0) * turn(45, 0, 0), rgb(72, 214, 160) }, { v(1.3, 1.3, 2.3), turn(0, 45, 0) * turn(45, 0, 0), rgb(160, 255, 214) }, { v(2.3, 1.2, 1.2), turn(0, 45, 0) * turn(45, 0, 0), rgb(120, 240, 190) } }), 205, 12
	end,
	shield = function()
		return build({ { v(2.8, 2, 0.6), at(0, 0.7, 0), rgb(84, 190, 255) }, { v(1.98, 1.98, 0.58), at(0, -0.3, 0) * turn(0, 0, 45), rgb(84, 190, 255) }, { v(0.6, 2.4, 0.7), at(0, 0.1, 0), rgb(255, 250, 240) }, { v(1.8, 0.6, 0.7), at(0, 0.4, 0), rgb(255, 250, 240) } }), 192, 5
	end,
}

function Icons.get(name: string, props: { [string]: any }?): ViewportFrame
	local model, yaw, pitch = MODELS[name]()
	return Kit.viewport(model, props, yaw, pitch)
end

function Icons.egg(id: string, golden: boolean?, props: { [string]: any }?, hidden: boolean?): ViewportFrame
	local view = Kit.viewport(EggModel.build(id, golden), props, 200, 10)
	if hidden then
		view.ImageColor3 = Color3.new(0, 0, 0)
		view.ImageTransparency = 0.45
	end
	return view
end

function Icons.animal(id: string, golden: boolean?, props: { [string]: any }?): ViewportFrame
	return Kit.viewport(ModelLibrary.build(id, { golden = golden }), props, 212, 12)
end

-- Ribbon swatch for a trail.
function Icons.trail(colors: { Color3 }, props: { [string]: any }?): ViewportFrame
	local parts: { any } = {}
	for i = 0, 11 do
		local color = colors[i * #colors // 12 + 1]
		table.insert(parts, { v(0.55, 1.5 - i * 0.07, 0.3), at(i * 0.48 - 2.6, math.sin(i * 0.7) * 0.5, 0) * turn(0, 0, math.cos(i * 0.7) * 18), color })
	end
	return Kit.viewport(build(parts), props, 180, 4)
end

function Icons.mill(tier: number, props: { [string]: any }?): ViewportFrame
	local info = Config.Treadmills[tier]
	local parts: { any } = {
		{ v(3, 0.6, 5), at(0, 0, 0), info.color }, { v(2.1, 0.3, 4.7), at(0, 0.4, 0), rgb(48, 38, 44) }, { v(0.3, 2.6, 0.3), at(-1.3, 1.5, -2), info.color }, { v(0.3, 2.6, 0.3), at(1.3, 1.5, -2), info.color },
		{ v(3, 1.1, 0.4), at(0, 2.9, -2.1), info.trim }, { v(0.4, 0.4, 5), at(-1.35, 0.5, 0), info.trim }, { v(0.4, 0.4, 5), at(1.35, 0.5, 0), info.trim },
	}
	return Kit.viewport(build(parts), props, 38, 22)
end

function Icons.potion(color: Color3, props: { [string]: any }?): ViewportFrame
	local view = Icons.get("potion", props)
	for _, part in view:GetDescendants() do
		if part:IsA("BasePart") and part.Size.X > 2 then
			part.Color = color
		end
	end
	return view
end

function Icons.shovel(tier: number, props: { [string]: any }?): ViewportFrame
	local model = ShovelModel.build(tier, true)
	model:PivotTo(turn(0, 0, 32))
	return Kit.viewport(model, props, 200, 5)
end

return Icons
