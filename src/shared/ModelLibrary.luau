--!strict
-- One way to get any animal, egg, monster or prop. Uses the uploaded fine-pixel mesh when there is
-- one, and builds a chunkier version of the same model from boxes when there isn't.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Voxels = require(script.Parent.Voxels) :: any

export type Options = { scale: number?, welded: boolean?, golden: boolean?, fit: Vector3? }
type Box = { name: string, size: Vector3, at: Vector3 }

local ModelLibrary = {}
local GOLD = Color3.fromRGB(255, 205, 64)
local boxes: { [string]: { Box } } = {}
local extents: { [string]: { Vector3 } } = {}

function ModelLibrary.has(id: string): boolean
	return Voxels[id] ~= nil
end

-- Moving parts of a model and the point each one turns around.
function ModelLibrary.joints(id: string): { [string]: { number } }
	return Voxels[id].joints
end

-- "FL_body" is the body colour on the front left leg.
function ModelLibrary.split(name: string): (string, string)
	local tag, key = string.match(name, "^(%a+)_(.+)$")
	return tag or "M", key or name
end

local function look(id: string, key: string): (Color3, boolean)
	local c = Voxels[id].looks[key]
	return Color3.fromRGB(c[1], c[2], c[3]), c[4] == 1
end

local function listOf(id: string): { Box }
	local list = boxes[id]
	if list then
		return list
	end
	list = {}
	local data = Voxels[id]
	local unit, origin = data.unit, Vector3.new(data.origin[1], data.origin[2], data.origin[3])
	for name, text in data.boxes do
		for x, y, z, w, h, d in string.gmatch(text, "(%d+) (%d+) (%d+) (%d+) (%d+) (%d+)") do
			local size = Vector3.new(tonumber(w) :: number, tonumber(h) :: number, tonumber(d) :: number) * unit
			local corner = Vector3.new(tonumber(x) :: number, tonumber(y) :: number, tonumber(z) :: number) * unit
			table.insert(list, { name = name, size = size, at = origin + corner + size / 2 })
		end
	end
	boxes[id] = list
	return list
end

-- Natural size and centre of a model before scaling.
function ModelLibrary.bounds(id: string): (Vector3, Vector3)
	local found = extents[id]
	if not found then
		local lo, hi = Vector3.one * 1e6, Vector3.one * -1e6
		for _, box in listOf(id) do
			lo = lo:Min(box.at - box.size / 2)
			hi = hi:Max(box.at + box.size / 2)
		end
		found = { hi - lo, (hi + lo) / 2 }
		extents[id] = found
	end
	return found[1], found[2]
end

local function dress(part: BasePart, options: Options)
	part.Anchored = not options.welded
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = options.welded == true
end

function ModelLibrary.build(id: string, options: Options?): Model
	local o: Options = options or {}
	local scale = o.scale or 1
	if o.fit then
		local size = ModelLibrary.bounds(id)
		scale = math.min(o.fit.X / size.X, o.fit.Y / size.Y, o.fit.Z / size.Z)
	end
	local model = Instance.new("Model")
	model.Name = id
	local main, bulk = nil :: BasePart?, 0
	local function keep(part: BasePart, name: string)
		part.Name = name
		dress(part, o)
		local size = part.Size
		local volume = size.X * size.Y * size.Z * (if string.sub(name, 1, 2) == "M_" then 10 else 1)
		if volume > bulk then
			main, bulk = part, volume
		end
		part.Parent = model
	end

	local folder = ReplicatedStorage:FindFirstChild("Models")
	local template = folder and folder:GetAttribute("Ready") and folder:FindFirstChild(id)
	if template then
		for _, piece in template:GetChildren() do
			local source = piece :: MeshPart
			local part = source:Clone()
			part.Size = source.Size * scale
			part.CFrame = CFrame.new(source.Position * scale) * source.CFrame.Rotation
			keep(part, source.Name)
		end
		if o.golden then
			local shine = Instance.new("Highlight")
			shine.FillColor = GOLD
			shine.FillTransparency = 0.5
			shine.OutlineColor = Color3.fromRGB(255, 244, 190)
			shine.DepthMode = Enum.HighlightDepthMode.Occluded
			shine.Parent = model
		end
	else
		for _, box in listOf(id) do
			local _, key = ModelLibrary.split(box.name)
			local color, glow = look(id, key)
			local part = Instance.new("Part")
			part.Size = box.size * scale
			part.CFrame = CFrame.new(box.at * scale)
			part.Color = if o.golden then color:Lerp(GOLD, 0.62) else color
			part.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			part.CastShadow = not glow and box.size.Magnitude * scale > 1.5
			keep(part, box.name)
		end
	end
	model:SetAttribute("Scale", scale)
	model:SetAttribute("Look", id)
	local core = main :: BasePart
	model.PrimaryPart = core
	-- Pivot on the sculpt's own origin: the feet of an animal, the middle of an egg.
	core.PivotOffset = core.CFrame:Inverse()
	if o.welded then
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") and part ~= core then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = core
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end
	return model
end

return ModelLibrary
