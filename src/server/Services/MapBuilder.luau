--!strict
-- Builds the whole island when the server starts: pit, paths, nests, landmarks and scenery.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local EggModel = require(Shared.EggModel)
local Eggs = require(Shared.Eggs)
local Grid = require(Shared.Grid)
local ModelLibrary = require(Shared.ModelLibrary)
local ShovelModel = require(Shared.ShovelModel)

local MapBuilder = {}
local rgb = Color3.fromRGB
local INK, CREAM = rgb(48, 38, 44), rgb(255, 246, 228)
local SAND, SAND_EDGE = rgb(246, 220, 164), rgb(222, 184, 124)
local WOOD, WOOD_DARK = rgb(186, 126, 78), rgb(132, 84, 56)

MapBuilder.WORLD = 300

-- Each side of the island is its own biome. Side 0 faces +Z and they run counter-clockwise.
local BIOMES = {
	{ ground = rgb(128, 212, 92), alt = rgb(118, 201, 84), cliff = rgb(178, 122, 80), cliff2 = rgb(150, 100, 70), cap = rgb(112, 196, 80),
		trees = { "tree", "blossom", "tree", "pine", "autumn" }, small = { "flowers", "bush", "flowers", "rock", "mushroom" } },
	{ ground = rgb(246, 206, 138), alt = rgb(238, 194, 122), cliff = rgb(222, 128, 78), cliff2 = rgb(190, 98, 64), cap = rgb(250, 196, 128),
		trees = { "palm", "cactus", "cactus", "palm" }, small = { "sandrock", "cactus", "sandrock", "bush" } },
	{ ground = rgb(236, 246, 255), alt = rgb(218, 234, 250), cliff = rgb(122, 162, 214), cliff2 = rgb(96, 134, 190), cap = rgb(248, 252, 255),
		trees = { "snowpine", "snowpine", "pine", "snowpine" }, small = { "snowrock", "crystal", "snowrock", "snowrock" } },
	{ ground = rgb(116, 96, 104), alt = rgb(104, 84, 94), cliff = rgb(78, 60, 70), cliff2 = rgb(60, 46, 56), cap = rgb(98, 78, 88),
		trees = { "deadtree", "deadtree", "embercrystal", "deadtree" }, small = { "ashrock", "embercrystal", "ashrock", "ashrock" } },
}

function MapBuilder.part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for key, value in props do
			(part :: any)[key] = value
		end
	end
	part.Parent = parent
	return part
end
local part = MapBuilder.part

function MapBuilder.sign(face: BasePart, text: string, color: Color3?, side: Enum.NormalId?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = side or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = face
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(0.94, 0.86)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.LuckiestGuy
	label.Text = text
	label.TextColor3 = color or CREAM
	label.TextScaled = true
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 5
	stroke.Parent = label
	return label
end

function MapBuilder.prompt(parent: Instance, name: string, action: string, object: string, hold: number?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = hold or 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

-- Scenery that never collides, so nobody gets stuck. Trees get a simple solid trunk.
local function prop(id: string, cf: CFrame, parent: Instance, scale: number, trunk: boolean?): Model
	local model = ModelLibrary.build(id, { scale = scale })
	model:PivotTo(cf)
	model.Parent = parent
	if trunk then
		part(parent, "Trunk", Vector3.new(2, 8, 2) * scale, cf * CFrame.new(0, 4 * scale, 0), INK, { Transparency = 1 })
	end
	return model
end

local function display(model: Model, cf: CFrame, parent: Instance)
	model:PivotTo(cf)
	model.Parent = parent
end

-- Eight machines, each with its own silhouette. Faces -Z, sits on the origin.
function MapBuilder.treadmill(tier: number): Model
	local info = Config.Treadmills[tier]
	local model = Instance.new("Model")
	model.Name = "Treadmill"
	local glow = tier >= 5
	local neon = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local deck = part(model, "Deck", Vector3.new(7.4, 1, 11), CFrame.new(0, 0.5, 0), info.color)
	model.PrimaryPart = deck
	deck.PivotOffset = CFrame.new(0, -0.5, 0)
	part(model, "Belt", Vector3.new(5, 0.4, 10.4), CFrame.new(0, 1.2, 0), INK)
	for i = 0, 5 do
		part(model, "Slat", Vector3.new(4.6, 0.12, 0.5), CFrame.new(0, 1.44, -4.4 + i * 1.75), info.trim, { Material = neon, CanCollide = false })
	end
	for side = -1, 1, 2 do
		part(model, "Rail", Vector3.new(0.9, 0.9, 11), CFrame.new(side * 3.3, 1.4, 0), info.trim, { Material = neon })
		part(model, "Arm", Vector3.new(0.5, 4.6, 0.5), CFrame.new(side * 3.2, 3.6, -4.4) * CFrame.Angles(0.18, 0, 0), info.color)
		part(model, "Grip", Vector3.new(0.5, 0.5, 3), CFrame.new(side * 3.2, 5.3, -3.2), INK)
	end
	local screen = part(model, "Screen", Vector3.new(6.8, 2.6, 0.7), CFrame.new(0, 6.3, -4.9) * CFrame.Angles(-0.3, 0, 0), INK)
	MapBuilder.sign(screen, `+{info.rate}/s`, info.trim, Enum.NormalId.Back)
	if tier == 2 or tier == 4 or tier == 6 or tier == 8 then
		-- A wheel that wraps around the runner.
		local segments, radius = 18, 7.4
		for i = 1, segments do
			local cf = CFrame.new(0, 6.6, 0.4) * CFrame.Angles(i / segments * math.pi * 2, 0, 0) * CFrame.new(0, radius, 0)
			for side = -1, 1, 2 do
				if tier ~= 6 or side == -1 or i % 3 ~= 0 then
					part(model, "Wheel", Vector3.new(0.7, 0.8, 2.75), cf * CFrame.new(side * 4.3, 0, 0), if i % 2 == 0 then info.color else info.trim, { Material = if glow and i % 2 == 1 then Enum.Material.Neon else Enum.Material.SmoothPlastic, CanCollide = false })
				end
			end
		end
	elseif tier == 3 then
		for side = -1, 1, 2 do
			for i = 0, 3 do
				part(model, "Roller", Vector3.new(0.6, 1.9, 1.9), CFrame.new(side * 4, 1, -4 + i * 2.7), if i % 2 == 0 then info.trim else info.color, { Shape = Enum.PartType.Cylinder, CanCollide = false })
			end
		end
	elseif tier == 5 then
		for i = 1, 6 do
			part(model, "Blade", Vector3.new(0.5, 3.6, 1.3), CFrame.new(0, 4.4, 6.2) * CFrame.Angles(0, 0, i / 6 * math.pi * 2) * CFrame.new(0, 2.1, 0) * CFrame.Angles(0, 0.6, 0), if i % 2 == 0 then info.trim else info.color, { CanCollide = false })
		end
	elseif tier == 7 then
		for side = -1, 1, 2 do
			for i = 0, 2 do
				part(model, "Flare", Vector3.new(1, 3.4 - i * 0.6, 1), CFrame.new(side * 4.2, 1.8, 4 - i * 3) * CFrame.Angles(0.2, 0.8, side * -0.35), info.trim, { Material = Enum.Material.Neon, CanCollide = false })
			end
		end
	end
	if tier == 8 then
		for i = 1, 3 do
			part(model, "Star", Vector3.new(1.2, 1.2, 1.2), CFrame.new(math.cos(i * 2.1) * 5.6, 8 + i, math.sin(i * 2.1) * 4) * CFrame.Angles(0.6, 0.8, 0), info.trim, { Material = Enum.Material.Neon, CanCollide = false })
		end
	end
	return model
end

-- A square ring made of four boxes that never overlap.
local function ring(parent: Instance, name: string, outer: number, inner: number, top: number, thick: number, color: Color3)
	local y = top - thick / 2
	local width = outer - inner
	local mid = (outer + inner) / 2
	part(parent, name, Vector3.new(outer * 2, thick, width), CFrame.new(0, y, mid), color)
	part(parent, name, Vector3.new(outer * 2, thick, width), CFrame.new(0, y, -mid), color)
	part(parent, name, Vector3.new(width, thick, inner * 2), CFrame.new(mid, y, 0), color)
	part(parent, name, Vector3.new(width, thick, inner * 2), CFrame.new(-mid, y, 0), color)
end

local function buildPit(map: Folder)
	local pit = Instance.new("Folder")
	pit.Name = "Pit"
	pit.Parent = map
	local depth = Config.Tile.Layers * Config.Tile.LayerHeight
	for zone, info in Config.Zones do
		local outer = Grid.half(zone)
		local inner = if zone < #Config.Zones then Grid.half(zone + 1) else 0
		local surface = Grid.surface(zone)
		if inner > 0 then
			ring(pit, "Bedrock", outer, inner, surface - depth, 12, info.rock)
		else
			part(pit, "Bedrock", Vector3.new(outer * 2, 12, outer * 2), CFrame.new(0, surface - depth - 6, 0), info.rock)
		end
		-- Four path strips cross each ring, with a ramp down from the ring above.
		local pathColor = info.top:Lerp(CREAM, 0.55)
		for side = 0, 3 do
			local turn = CFrame.Angles(0, side * math.pi / 2, 0)
			local length = outer - inner
			part(pit, "Path", Vector3.new(12, depth, length), turn * CFrame.new(0, surface - depth / 2, inner + length / 2), pathColor)
			if zone > 1 then
				local ramp = Instance.new("WedgePart")
				ramp.Name = "Ramp"
				ramp.Size = Vector3.new(12, Config.Tile.Drop, 14)
				ramp.CFrame = turn * CFrame.new(0, surface + Config.Tile.Drop / 2, outer - 7)
				ramp.Color = pathColor:Lerp(info.rock, 0.12)
				ramp.Material = Enum.Material.SmoothPlastic
				ramp.Anchored = true
				ramp.Parent = pit
				for x = -1, 1, 2 do
					local post = part(pit, "Marker", Vector3.new(1.4, 6, 1.4), turn * CFrame.new(x * 7.4, surface + Config.Tile.Drop + 3, outer + 1.5), INK)
					part(pit, "MarkerGem", Vector3.new(1.9, 1.9, 1.9), post.CFrame * CFrame.new(0, 3.6, 0) * CFrame.Angles(0, math.pi / 4, 0), info.top, { Material = Enum.Material.Neon })
				end
			end
		end
	end

	for zone, guard in Config.Lairs do
		local info = Config.Zones[zone]
		local center = Grid.lairCenter(zone)
		local out = Vector3.new(math.sign(center.X), 0, math.sign(center.Z)).Unit
		part(pit, "LairFloor", Vector3.new(18, depth, 18), CFrame.new(center - Vector3.new(0, depth / 2, 0)), info.rock:Lerp(info.top, 0.25))
		part(pit, "LairMat", Vector3.new(13, 0.3, 13), CFrame.new(center) * CFrame.Angles(0, math.pi / 4, 0), info.rock, { CanCollide = false })
		-- The nest: a ring of twigs around the egg.
		local nest = center - out * 5
		for i = 1, 14 do
			local cf = CFrame.new(nest) * CFrame.Angles(0, i / 14 * math.pi * 2, 0) * CFrame.new(0, 0.7, -3.2) * CFrame.Angles(0, math.rad(12 * (i % 3 - 1)), math.rad(i % 2 * 8))
			part(pit, "Twig", Vector3.new(2.2, 1.3, 1), cf, if i % 2 == 0 then WOOD else WOOD_DARK, { CanCollide = false })
		end
		local flank = Vector3.new(-out.Z, 0, out.X)
		for side = -1, 1, 2 do
			prop(({ "mushroom", "sandrock", "crystal", "embercrystal", "starcrystal" })[zone], CFrame.new(center + out * 6.5 + flank * side * 6), pit, 0.8)
			local pole = part(pit, "LairPole", Vector3.new(1, 11, 1), CFrame.new(center - out * 10.5 + flank * side * 6 + Vector3.new(0, 5.5, 0)), INK)
			part(pit, "LairFlame", Vector3.new(1.8, 1.8, 1.8), pole.CFrame * CFrame.new(0, 6.2, 0) * CFrame.Angles(0, math.pi / 4, 0), info.top, { Material = Enum.Material.Neon })
		end
		local at = center - out * 10.5 + Vector3.new(0, 10, 0)
		local board = part(pit, "LairSign", Vector3.new(13, 3.6, 0.8), CFrame.lookAt(at, at - out), INK)
		MapBuilder.sign(board, string.upper(guard.name), info.top)
	end
	-- The heart of the pit: a floating crown of crystal that can be seen from every base.
	local heart = Vector3.new(0, 34, 0)
	display(EggModel.build("z5r8", true, 5), CFrame.new(heart), pit)
	for i = 1, 20 do
		local turn = CFrame.new(heart) * CFrame.Angles(0.35, i / 20 * math.pi * 2, 0)
		part(pit, "Halo", Vector3.new(4.4, 0.7, 1.1), turn * CFrame.new(0, 0, -14), if i % 2 == 0 then rgb(255, 206, 84) else rgb(214, 140, 255), { Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	end
	part(pit, "Beam", Vector3.new(70, 5, 5), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(206, 150, 255), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Transparency = 0.82, CanCollide = false, CastShadow = false })
end

local function buildGround(map: Folder)
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = map
	local pit = Grid.half(1)
	local lawn = pit + 22
	ring(ground, "Road", lawn, pit, 0, 14, SAND)
	for side, biome in BIOMES do
		local turn = CFrame.Angles(0, (side - 1) * math.pi / 2, 0)
		local wide = MapBuilder.WORLD - lawn
		-- Each biome owns one strip and the corner beside it.
		part(ground, "Lawn", Vector3.new(lawn * 2 + wide, 14, wide), turn * CFrame.new(wide / 2, -7, lawn + wide / 2), biome.ground)
		for gx = 0, 10 do
			for gz = 0, 2 do
				if (gx + gz) % 2 == 0 then
					part(ground, "Check", Vector3.new(42, 0.1, 42), turn * CFrame.new(-lawn + 21 + gx * 42, 0, lawn + 25 + gz * 42), biome.alt, { CanCollide = false, CastShadow = false })
				end
			end
		end
		part(ground, "Kerb", Vector3.new(pit * 2 + 4, 0.8, 2), turn * CFrame.new(0, 0.1, pit + 21), SAND_EDGE, { CanCollide = false })
		part(ground, "Limit", Vector3.new(MapBuilder.WORLD * 2, 160, 2), turn * CFrame.new(0, 80, MapBuilder.WORLD - 1), INK, { Transparency = 1 })
		-- Layered cliffs, tall at the corners and low behind the bases so the landmarks show.
		for i = 0, 15 do
			local x = -MapBuilder.WORLD + 20 + i * 40
			local edge = math.abs(i - 7.5) / 7.5
			local height = 10 + edge * 26 + (i * 7 + side * 5) % 4 * 4
			local z = MapBuilder.WORLD + 6 - (i * 5 + side) % 3 * 3
			part(ground, "Cliff", Vector3.new(41, height, 26), turn * CFrame.new(x, height / 2, z), if i % 2 == 0 then biome.cliff else biome.cliff2)
			part(ground, "Ledge", Vector3.new(36, height * 0.45, 8), turn * CFrame.new(x + 2, height * 0.225, z - 15), biome.cliff2:Lerp(biome.cliff, 0.6))
			part(ground, "LedgeCap", Vector3.new(37, 1.4, 9), turn * CFrame.new(x + 2, height * 0.45 + 0.7, z - 15), biome.cap)
			part(ground, "CliffCap", Vector3.new(42.4, 3, 27.4), turn * CFrame.new(x, height + 1.5, z), biome.cap)
			if i % 2 == 0 then
				prop(biome.trees[i // 2 % #biome.trees + 1], turn * CFrame.new(x + 4, height + 3, z), ground, 1.5)
			end
		end
	end
	part(ground, "Sea", Vector3.new(2400, 4, 2400), CFrame.new(0, -40, 0), rgb(72, 190, 236), { CanCollide = false, CastShadow = false })
end

local function buildScenery(map: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "Scenery"
	folder.Parent = map
	local random = Random.new(11)
	for side, biome in BIOMES do
		local turn = CFrame.Angles(0, (side - 1) * math.pi / 2, 0)
		-- A tree line behind the bases, and small things wherever there is a gap.
		for i = 0, 10 do
			local x = -150 + i * 30 + random:NextNumber(-7, 7)
			local z = random:NextNumber(246, 270)
			prop(biome.trees[random:NextInteger(1, #biome.trees)], turn * CFrame.new(x, 0, z) * CFrame.Angles(0, random:NextNumber(0, 6), 0), folder, random:NextNumber(0.95, 1.5), true)
		end
		for _, x in { -118, -96, 96, 118 } do
			prop(biome.trees[random:NextInteger(1, #biome.trees)], turn * CFrame.new(x, 0, random:NextNumber(190, 232)) * CFrame.Angles(0, random:NextNumber(0, 6), 0), folder, random:NextNumber(0.9, 1.25), true)
		end
		for _ = 1, 16 do
			local x = random:NextNumber(-140, 140)
			local z = if math.abs(x) > 84 then random:NextNumber(176, 270) else random:NextNumber(238, 272)
			prop(biome.small[random:NextInteger(1, #biome.small)], turn * CFrame.new(x, 0, z) * CFrame.Angles(0, random:NextNumber(0, 6), 0), folder, random:NextNumber(0.7, 1.3))
		end
		for _, x in { -110, -78, -18, 18, 78, 110 } do
			prop("lantern", turn * CFrame.new(x, 0, 170) * CFrame.Angles(0, if x < 0 then 0 else math.pi, 0), folder, 1.15)
		end
	end

	-- One landmark per biome, rising behind the cliffs.
	local function behind(side: number, x: number, z: number, y: number?): CFrame
		return CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(x, y or 0, z)
	end
	prop("bigtree", behind(0, 0, 352, -4), folder, 2.1)
	prop("mesa", behind(1, -58, 356, -2), folder, 1.7)
	prop("mesa", behind(1, 74, 366, -2) * CFrame.Angles(0, 1, 0), folder, 2.2)
	prop("arch", behind(1, 6, 338, 4), folder, 2.2)
	prop("ribs", behind(1, 0, 262, 0) * CFrame.Angles(0, 1.2, 0), folder, 1.1, true)
	prop("spire", behind(2, -48, 346, 2), folder, 2.1)
	prop("spire", behind(2, 56, 356, 2) * CFrame.Angles(0, 2, 0), folder, 2.6)
	prop("spire", behind(2, 4, 338, 6) * CFrame.Angles(0, 4, 0), folder, 1.3)
	prop("volcano", behind(3, 0, 376, -6), folder, 2.5)
	-- Lava creeps down the slope behind the ember bases.
	for i = 0, 5 do
		part(folder, "Lava", Vector3.new(7 - i % 2 * 2, 0.4, 9), behind(3, math.sin(i * 1.4) * 5, 282 - i * 7.6, 0.1), rgb(255, 128, 40), { Material = Enum.Material.Neon, CanCollide = false })
	end
	-- A pond in the meadow and a frozen one in the snow.
	for _, pond in { { 0, rgb(92, 200, 240) }, { 2, rgb(186, 232, 255) } } do
		local cf = behind(pond[1] :: number, 0, 254, 0)
		part(folder, "PondRim", Vector3.new(0.8, 32, 32), cf * CFrame.Angles(0, 0, math.pi / 2), SAND_EDGE, { Shape = Enum.PartType.Cylinder, CanCollide = false })
		part(folder, "Pond", Vector3.new(1, 28, 28), cf * CFrame.Angles(0, 0, math.pi / 2), pond[2] :: Color3, { Shape = Enum.PartType.Cylinder, CanCollide = false, Material = Enum.Material.Glass })
	end

	-- The sky: floating isles with waterfalls, balloons and slow clouds.
	for i, isle in { { -210, 96, 210, 1.5 }, { 230, 120, 130, 1.9 }, { 180, 104, -230, 1.4 }, { -240, 132, -110, 2.1 }, { 20, 160, -300, 2.4 } } do
		prop("isle", CFrame.new(isle[1], isle[2], isle[3]) * CFrame.Angles(0, i * 1.3, 0), folder, isle[4])
	end
	for i, b in { { -120, 70, 120 }, { 150, 92, 60 }, { 70, 110, -150 } } do
		prop("balloon", CFrame.new(b[1], b[2], b[3]) * CFrame.Angles(0, i, 0), folder, 1.5).Name = "Drift"
	end
	for i = 1, 14 do
		local a, r = i / 14 * math.pi * 2, 250 + i % 3 * 90
		prop("cloud", CFrame.new(math.cos(a) * r, 150 + i % 4 * 18, math.sin(a) * r) * CFrame.Angles(0, i, 0), folder, 2.2 + i % 3 * 0.8).Name = "Drift"
	end
end

local function plaza(parent: Instance, x: number, z: number, color: Color3, name: string): CFrame
	-- Local -Z faces the pit.
	local center = Vector3.new(x, 0, z)
	local cf = CFrame.lookAt(center, Vector3.zero)
	part(parent, "Plaza", Vector3.new(46, 0.6, 46), cf * CFrame.new(0, 0.3, 0), SAND)
	part(parent, "PlazaInlay", Vector3.new(38, 0.7, 38), cf * CFrame.new(0, 0.35, 0), color:Lerp(CREAM, 0.6))
	part(parent, "Lane", Vector3.new(14, 0.3, 34), cf * CFrame.new(0, 0.06, -39), SAND, { CanCollide = false })
	for sx = -1, 1, 2 do
		part(parent, "ArchPost", Vector3.new(2.4, 17, 2.4), cf * CFrame.new(sx * 13, 8.5, -19), color:Lerp(INK, 0.25))
		part(parent, "ArchFoot", Vector3.new(3.6, 2, 3.6), cf * CFrame.new(sx * 13, 1, -19), INK)
	end
	local board = part(parent, "ArchSign", Vector3.new(30, 6, 1.6), cf * CFrame.new(0, 18, -19), color)
	part(parent, "ArchTrim", Vector3.new(31.4, 7.4, 1), cf * CFrame.new(0, 18, -18.6), INK)
	MapBuilder.sign(board, name, CREAM, Enum.NormalId.Front)
	return cf
end

local function buildShop(map: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "Shop"
	folder.Parent = map
	local cf = plaza(folder, 200, 200, rgb(255, 122, 82), "SHOVEL SHOP")
	part(folder, "Counter", Vector3.new(22, 4.4, 4), cf * CFrame.new(0, 2.8, 4), WOOD)
	part(folder, "CounterTop", Vector3.new(24, 0.8, 5.4), cf * CFrame.new(0, 5.4, 4), CREAM)
	part(folder, "Wall", Vector3.new(26, 14, 1.4), cf * CFrame.new(0, 7.6, 12), WOOD_DARK)
	for i = 0, 6 do
		part(folder, "Awning", Vector3.new(4, 0.7, 12), cf * CFrame.new(-12 + i * 4, 14.6, 7) * CFrame.Angles(math.rad(-14), 0, 0), if i % 2 == 0 then rgb(255, 92, 82) else CREAM)
	end
	for i = 1, 5 do
		display(ShovelModel.build(i * 2, true), cf * CFrame.new(-10 + (i - 1) * 5, 6.8, 11) * CFrame.Angles(0, 0, 0), folder)
	end
	local pad = part(folder, "Pad", Vector3.new(12, 0.5, 8), cf * CFrame.new(0, 0.9, -4), rgb(255, 202, 74))
	MapBuilder.prompt(pad, "OpenShop", "Browse", "Shovel Shop")
end

local function buildRebirth(map: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "Rebirth"
	folder.Parent = map
	local cf = plaza(folder, -200, 200, rgb(166, 92, 232), "REBIRTH")
	for i, w in { 24, 18, 12 } do
		part(folder, "Step", Vector3.new(w, 1.2, w), cf * CFrame.new(0, 0.6 + i * 1.2, 4), if i % 2 == 1 then rgb(120, 78, 190) else rgb(214, 180, 255))
	end
	for i = 1, 16 do
		part(folder, "Portal", Vector3.new(3, 1.3, 1.3), cf * CFrame.new(0, 12, 6) * CFrame.Angles(0, 0, i / 16 * math.pi * 2) * CFrame.new(0, 6.5, 0), if i % 2 == 0 then rgb(255, 214, 96) else rgb(198, 126, 255), { Material = Enum.Material.Neon })
	end
	display(EggModel.build("z5r8", false, 2), cf * CFrame.new(0, 11.5, 6), folder)
	local pad = part(folder, "Pad", Vector3.new(8, 0.5, 8), cf * CFrame.new(0, 5, 0.5), rgb(255, 214, 96), { Material = Enum.Material.Neon })
	MapBuilder.prompt(pad, "OpenRebirth", "Look inside", "Rebirth Portal")
end

local function buildBoards(map: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "Leaderboards"
	folder.Parent = map
	local cf = plaza(folder, -200, -200, rgb(66, 156, 236), "TOP DIGGERS")
	for i, info in { { "Earned", "MOST CASH EARNED" }, { "Found", "MOST EGGS FOUND" }, { "Speed", "FASTEST FEET" } } do
		local place = cf * CFrame.new((i - 2) * 14.5, 8.6, 10 - math.abs(i - 2) * 3) * CFrame.Angles(0, (i - 2) * -0.3, 0)
		part(folder, "Frame", Vector3.new(14, 17, 1), place * CFrame.new(0, 0, 0.5), INK)
		local face = part(folder, info[1], Vector3.new(13, 16, 1), place, rgb(42, 70, 112))
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Board"
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.Parent = face
		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, 0, 0, 80)
		title.BackgroundColor3 = rgb(66, 156, 236)
		title.BorderSizePixel = 0
		title.Font = Enum.Font.LuckiestGuy
		title.Text = info[2]
		title.TextColor3 = CREAM
		title.TextSize = 42
		title.Parent = gui
		for row = 1, 10 do
			local line = Instance.new("TextLabel")
			line.Name = `Row{row}`
			line.Size = UDim2.new(1, -40, 0, 50)
			line.Position = UDim2.fromOffset(20, 40 + row * 53)
			line.BackgroundTransparency = 1
			line.Font = Enum.Font.FredokaOne
			line.Text = `{row}.`
			line.TextColor3 = if row == 1 then rgb(255, 214, 84) elseif row == 2 then rgb(220, 230, 240) elseif row == 3 then rgb(238, 164, 104) else CREAM
			line.TextSize = 32
			line.TextXAlignment = Enum.TextXAlignment.Left
			line.TextTruncate = Enum.TextTruncate.AtEnd
			line.Parent = gui
		end
	end
end

local function buildRewards(map: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "Rewards"
	folder.Parent = map
	local cf = plaza(folder, 200, -200, rgb(82, 196, 110), "DAILY GIFTS")
	part(folder, "Gift", Vector3.new(11, 9, 11), cf * CFrame.new(0, 5.2, 5), rgb(255, 92, 112))
	part(folder, "GiftLid", Vector3.new(12.4, 2.4, 12.4), cf * CFrame.new(0, 10.6, 5), rgb(255, 122, 138))
	part(folder, "Ribbon", Vector3.new(2.2, 12, 12.7), cf * CFrame.new(0, 6, 5), rgb(255, 226, 110))
	part(folder, "Ribbon", Vector3.new(12.7, 12, 2.2), cf * CFrame.new(0, 6, 5), rgb(255, 226, 110))
	for side = -1, 1, 2 do
		part(folder, "Bow", Vector3.new(4.6, 2.2, 2.2), cf * CFrame.new(side * 2.4, 13.2, 5) * CFrame.Angles(0, 0, side * 0.5), rgb(255, 226, 110))
	end
	local pad = part(folder, "Pad", Vector3.new(12, 0.5, 6), cf * CFrame.new(0, 0.9, -5), rgb(255, 202, 74))
	MapBuilder.prompt(pad, "OpenRewards", "Open", "Daily Gifts")
	for i = 1, 4 do
		local side = if i <= 2 then -1 else 1
		local z = if i % 2 == 1 then 0 else 10
		part(folder, "Plinth", Vector3.new(4, 3, 4), cf * CFrame.new(side * 14, 2, z), CREAM)
		display(EggModel.build(Eggs.idFor(i, 5), false, 1.1), cf * CFrame.new(side * 14, 5.2, z), folder)
	end
end

-- A small stall between two bases. Local -Z faces the pit.
local function stall(folder: Folder, side: number, name: string, color: Color3, promptName: string, action: string): CFrame
	local cf = CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(0, 0, 204) * CFrame.Angles(0, 0, 0)
	part(folder, "Floor", Vector3.new(26, 0.6, 24), cf * CFrame.new(0, 0.3, 0), SAND)
	part(folder, "Lane", Vector3.new(12, 0.3, 30), cf * CFrame.new(0, 0.06, -25), SAND, { CanCollide = false })
	part(folder, "Counter", Vector3.new(18, 3.6, 3), cf * CFrame.new(0, 2.4, 2), color:Lerp(INK, 0.3))
	part(folder, "CounterTop", Vector3.new(19.4, 0.7, 4), cf * CFrame.new(0, 4.5, 2), CREAM)
	part(folder, "Back", Vector3.new(20, 13, 1), cf * CFrame.new(0, 7, 9), color:Lerp(CREAM, 0.35))
	for sx = -1, 1, 2 do
		part(folder, "Pole", Vector3.new(1.2, 14, 1.2), cf * CFrame.new(sx * 10, 7, -2), color:Lerp(INK, 0.3))
	end
	for i = 0, 6 do
		part(folder, "Awning", Vector3.new(3.3, 0.7, 13), cf * CFrame.new(-9.9 + i * 3.3, 14.4, 3) * CFrame.Angles(math.rad(-12), 0, 0), if i % 2 == 0 then color else CREAM)
	end
	local board = part(folder, "Sign", Vector3.new(19, 4, 1), cf * CFrame.new(0, 18, -2.4), color)
	part(folder, "SignTrim", Vector3.new(20.2, 5.2, 0.7), cf * CFrame.new(0, 18, -2), INK)
	MapBuilder.sign(board, name, CREAM)
	local pad = part(folder, "Pad", Vector3.new(14, 0.4, 6), cf * CFrame.new(0, 0.7, -5), rgb(255, 202, 74))
	MapBuilder.prompt(pad, promptName, action, name)
	return cf
end

local function buildStalls(map: Folder)
	local trails = Instance.new("Folder")
	trails.Name = "TrailShop"
	trails.Parent = map
	local cf = stall(trails, 0, "TRAIL SHOP", rgb(255, 112, 168), "OpenSpeed", "Browse")
	for i = 0, 4 do
		local colors = Config.Trails[i + 3] and Config.Trails[i + 3].colors or Config.Trails[1].colors
		part(trails, "Ribbon", Vector3.new(2.4, 8, 0.4), cf * CFrame.new(-7.2 + i * 3.6, 8.6, 8.2), colors[1], { Material = Enum.Material.Neon })
		part(trails, "Ribbon", Vector3.new(1, 8, 0.5), cf * CFrame.new(-7.2 + i * 3.6, 8.6, 8.1), colors[2], { Material = Enum.Material.Neon })
	end

	local potions = Instance.new("Folder")
	potions.Name = "PotionShop"
	potions.Parent = map
	cf = stall(potions, 1, "POTION HUT", rgb(120, 92, 226), "OpenPotions", "Browse")
	for i, potion in Config.Potions do
		local at = cf * CFrame.new(-7.8 + (i - 1) * 3.9, 4.9, 2)
		part(potions, "Flask", Vector3.new(2.1, 2.1, 2.1), at * CFrame.new(0, 1, 0), potion.color, { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
		part(potions, "Neck", Vector3.new(1.3, 0.9, 0.9), at * CFrame.new(0, 2.3, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(226, 244, 255), { Shape = Enum.PartType.Cylinder })
		part(potions, "Cork", Vector3.new(0.6, 1, 1), at * CFrame.new(0, 3.1, 0) * CFrame.Angles(0, 0, math.pi / 2), WOOD, { Shape = Enum.PartType.Cylinder })
	end

	-- The Dash start line, over the road on the snow side.
	local dash = Instance.new("Folder")
	dash.Name = "Dash"
	dash.Parent = map
	cf = CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, Grid.half(1) + 11)
	for i = 0, 10 do
		for row = 0, 1 do
			part(dash, "Check", Vector3.new(2, 0.2, 2), cf * CFrame.new(-1 + row * 2, 0.1, -10 + i * 2), if (i + row) % 2 == 0 then INK else CREAM, { CanCollide = false })
		end
	end
	for _, z in { -11.5, 11.5 } do
		part(dash, "Post", Vector3.new(2, 16, 2), cf * CFrame.new(0, 8, z), rgb(255, 92, 82))
		part(dash, "Foot", Vector3.new(3.4, 1.6, 3.4), cf * CFrame.new(0, 0.8, z), INK)
	end
	local banner = part(dash, "Banner", Vector3.new(1.2, 5, 25), cf * CFrame.new(0, 16, 0), rgb(255, 92, 82))
	MapBuilder.sign(banner, "THE DASH", CREAM, Enum.NormalId.Right)
	MapBuilder.sign(banner, "THE DASH", CREAM, Enum.NormalId.Left)
	local pad = part(dash, "Pad", Vector3.new(12, 0.4, 9), cf * CFrame.new(0, 0.2, 19), rgb(255, 202, 74), { CanCollide = false })
	MapBuilder.prompt(pad, "DashPrompt", "Race a lap", "The Dash")
	for i, medal in Config.Dash.Medals do
		local at = cf * CFrame.new(-7.5 + (i - 1) * 5, 0, 27)
		part(dash, "Plinth", Vector3.new(4, 5 - i * 0.8, 4), at * CFrame.new(0, (5 - i * 0.8) / 2, 0), CREAM)
		part(dash, "Medal", Vector3.new(0.7, 3, 3), at * CFrame.new(0, 6.8 - i * 0.8, 0) * CFrame.Angles(0, math.pi / 2, 0), medal.color, { Shape = Enum.PartType.Cylinder })
	end
end

function MapBuilder.build(): Folder
	local map = Instance.new("Folder")
	map.Name = "Map"
	buildGround(map)
	buildPit(map)
	buildScenery(map)
	buildShop(map)
	buildRebirth(map)
	buildBoards(map)
	buildRewards(map)
	buildStalls(map)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(0, 0.1, 156)
	spawn.Color = SAND
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = map
	map.Parent = workspace
	return map
end

return MapBuilder
