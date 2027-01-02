--!strict
-- One way to get any animal or prop. Animals are always built here from plain studded bricks, so nothing has to
-- download before they show. Scenery uses its uploaded mesh when there is one, and boxes until then.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(script.Parent.Config)
local Shapes = require(script.Parent.Shapes) :: any
local Voxels = require(script.Parent.Voxels) :: any
local Bricks = {} :: { [string]: any }
for _, zone in script.Parent.Bricks:GetChildren() do
	for id, data in require(zone) :: any do
		Bricks[id] = data
	end
end

export type Options = { scale: number?, welded: boolean?, mutation: number?, fit: Vector3? }
type Box = { name: string, size: Vector3, at: Vector3 }

local ModelLibrary = {}
ModelLibrary.server = false -- the server's model loader turns this on for itself
local FACE = { eye = true, pupil = true, shine = true, dark = true, nose = true, tooth = true, cheek = true, iris = true, lid = true, tongue = true, whisker = true }
local RAINBOW = { M = 0, H = 0.12, FL = 0.55, FR = 0.62, BL = 0.72, BR = 0.8, T = 0.35, WL = 0.45, WR = 0.45 }
local boxes: { [string]: { Box } } = {}
local extents: { [string]: { Vector3 } } = {}

function ModelLibrary.has(id: string): boolean
	return (Bricks[id] or Voxels[id]) ~= nil
end

-- Animals come with the game as bricks.
function ModelLibrary.animal(id: string): boolean
	return Bricks[id] ~= nil
end

-- How it gets around: quad, biped, bird, serpent, bug, fins or floaty.
function ModelLibrary.move(id: string): string
	return if Shapes[id] then Shapes[id].move else "quad"
end

-- Moving parts of a model and the point each one turns around.
function ModelLibrary.joints(id: string): { [string]: { number } }
	return (Shapes[id] or Voxels[id]).joints
end

-- "FL_body" is the body colour on the front left leg.
function ModelLibrary.split(name: string): (string, string)
	local tag, key = string.match(name, "^(%a+)_(.+)$")
	return tag or "M", key or name
end

function ModelLibrary.look(id: string, key: string): (Color3, boolean)
	local c = (Bricks[id] or Voxels[id]).looks[key] or { 10, 8, 14, 0 }
	return Color3.fromRGB(c[1], c[2], c[3]), c[4] == 1
end

type Brick = { name: string, group: string, size: Vector3, at: CFrame, flesh: boolean, color: Color3, glow: boolean }
local piles: { [string]: { Brick } } = {}
local function pileOf(id: string): { Brick }
	local list = piles[id]
	if list then
		return list
	end
	list = {}
	local data = Bricks[id]
	local unit, origin = data.unit, Vector3.new(data.origin[1], data.origin[2], data.origin[3])
	local tall = ModelLibrary.bounds(id).Y
	local function put(tag: string, group: string, size: Vector3, at: CFrame, flesh: boolean)
		local color, glow = ModelLibrary.look(id, group)
		if flesh and not glow then
			-- Each brick is a hair lighter or darker than the next, and the belly side sits in a little shade.
			local p = at.Position / unit
			local wave = math.sin(p.X * 12.9 + p.Y * 78.2 + p.Z * 37.7) * 43758.5
			local k = 0.95 + (wave - math.floor(wave)) * 0.1 - math.max(0, 0.22 - p.Y * unit / tall) * 0.5
			color = Color3.new(math.min(1, color.R * k), math.min(1, color.G * k), math.min(1, color.B * k))
		end
		local role = if glow then group elseif FACE[group] then "face" elseif group == "body" then "solid" else "accent"
		table.insert(list, { name = `{tag}_{role}`, group = group, size = size, at = at, flesh = flesh, color = color, glow = glow })
	end
	for name, text in data.boxes do
		local tag, group = ModelLibrary.split(name)
		-- Moving parts sit a hair off the others, so two faces never share one place and flicker.
		local snug = if tag == "M" then 0 else (string.byte(tag, 1) % 7 + string.byte(tag, -1) % 5 + 2) * 0.004 * unit
		for x, y, z, w, h, d in string.gmatch(text, "(%d+) (%d+) (%d+) (%d+) (%d+) (%d+)") do
			local size = Vector3.new(tonumber(w) :: number, tonumber(h) :: number, tonumber(d) :: number) * unit
			local corner = Vector3.new(tonumber(x) :: number, tonumber(y) :: number, tonumber(z) :: number) * unit
			put(tag, group, size + Vector3.one * snug, CFrame.new(origin + corner + size / 2), true)
		end
	end
	for _, line in string.split(data.more, ";") do
		local w = string.split(line, " ")
		if #w < 17 then
			continue
		end
		local n = table.create(15, 0)
		for i = 1, 15 do
			n[i] = tonumber(w[i + 2]) :: number
		end
		put(w[1], w[2], Vector3.new(n[1], n[2], n[3]), CFrame.new(n[4], n[5], n[6], n[7], n[8], n[9], n[10], n[11], n[12], n[13], n[14], n[15]):Orthonormalize(), false)
	end
	piles[id] = list
	return list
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
	if not found and Shapes[id] then
		local a, b = Shapes[id].low, Shapes[id].high
		local lo, hi = Vector3.new(a[1], a[2], a[3]), Vector3.new(b[1], b[2], b[3])
		found = { hi - lo, (hi + lo) / 2 }
		extents[id] = found
	elseif not found then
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
		if coat and part.Material ~= Enum.Material.Neon and not string.find(name, "_face$") then
			part.Material, part.MaterialVariant = Enum.Material.SmoothPlastic, ""
		end
		local size = part.Size
		local volume = size.X * size.Y * size.Z * (if string.sub(name, 1, 2) == "M_" then 10 else 1)
		if volume > bulk then
			main, bulk = part, volume
		end
		part.Parent = model
	end

	-- The meshes have studs painted on. A mutation swaps that paint for one colour, so it borrows the stud material instead.
	local coat = if Shapes[id] then "Studs" else nil
	local mutation = if o.mutation and o.mutation > 1 then Config.Mutations[o.mutation] else nil
	-- A mutation recolours the body. Faces keep their own colours, and runes and gems keep most of theirs so they stand out.
	local function repaint(part: BasePart, role: string, glow: boolean, tag: string)
		if not mutation or role == "face" then
			return
		end
		part.Color = if glow then (ModelLibrary.look(id, role)):Lerp(mutation.glow, 0.3) elseif role == "accent" then mutation.color:Lerp(mutation.glow, 0.42) else mutation.color:Lerp(Color3.new(0, 0, 0), 0.06)
		if mutation.name == "Rainbow" and not glow then
			part.Color = Color3.fromHSV(((RAINBOW[tag] or 0) + (if role == "accent" then 0.14 else 0)) % 1, 0.75, 1)
		end
		part.Material = if glow then Enum.Material.Neon else Enum.Material.Plastic
		part.Reflectance = if not glow and mutation.name == "Golden" then 0.06 else 0
	end
	local folder = ReplicatedStorage:FindFirstChild("Models")
	-- On the server a model is whole the moment it is there. Players wait until the full set has reached them.
	local template = not Bricks[id] and folder and (ModelLibrary.server or folder:GetAttribute("Ready")) and folder:FindFirstChild(id)
	if template then
		for _, piece in template:GetChildren() do
			local source = piece :: MeshPart
			local part = source:Clone()
			part.Size = source.Size * scale
			part.CFrame = CFrame.new(source.Position * scale) * source.CFrame.Rotation
			keep(part, source.Name)
			local tag, role = ModelLibrary.split(source.Name)
			if mutation and role ~= "face" then
				part.TextureID = ""
				local skin = part:FindFirstChildOfClass("SurfaceAppearance")
				if skin then
					skin:Destroy()
				end
				repaint(part, role, role ~= "solid" and role ~= "accent", tag)
				if coat and (role == "solid" or role == "accent") then
					part.MaterialVariant = coat
				end
			end
		end
	elseif Bricks[id] then
		for _, brick in pileOf(id) do
			local tag, role = ModelLibrary.split(brick.name)
			local part = Instance.new("Part")
			part.Size = brick.size * scale
			part.CFrame = brick.at.Rotation + brick.at.Position * scale
			part.Color = brick.color
			part.Material = if brick.glow then Enum.Material.Neon elseif brick.flesh then Enum.Material.Plastic else Enum.Material.SmoothPlastic
			part.MaterialVariant = if brick.flesh and not brick.glow then "Studs" else ""
			part.CastShadow = brick.flesh and not brick.glow
			repaint(part, if brick.glow then brick.group else role, brick.glow, tag)
			keep(part, brick.name)
		end
	else
		for _, box in listOf(id) do
			local _, key = ModelLibrary.split(box.name)
			local color, glow = ModelLibrary.look(id, key)
			local part = Instance.new("Part")
			part.Size = box.size * scale
			part.CFrame = CFrame.new(box.at * scale)
			part.Color = color
			part.Material = if glow then Enum.Material.Neon elseif id == "egg" then Enum.Material.Plastic else Enum.Material.SmoothPlastic
			part.MaterialVariant = if id == "egg" and not glow then "Studs" else ""
			part.CastShadow = not glow and box.size.Magnitude * scale > 1.5
			keep(part, box.name)
		end
	end
	model:SetAttribute("Scale", scale)
	model:SetAttribute("Look", id)
	model:SetAttribute("Mutation", if mutation then o.mutation else nil)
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
