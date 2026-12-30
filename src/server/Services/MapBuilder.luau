--!strict
-- Builds the whole island when the server starts: pit, paths, nests, landmarks and scenery.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local EggModel = require(Shared.EggModel)
local Eggs = require(Shared.Eggs)
local Grid = require(Shared.Grid)
local ShovelModel = require(Shared.ShovelModel)

local MapBuilder = {}
local rgb = Color3.fromRGB
local INK, CREAM = rgb(48, 38, 44), rgb(255, 246, 228)
local GRASS, GRASS_ALT, SAND, SAND_EDGE = rgb(128, 212, 92), rgb(118, 201, 84), rgb(246, 220, 164), rgb(222, 184, 124)
local WOOD, WOOD_DARK = rgb(186, 126, 78), rgb(132, 84, 56)

MapBuilder.WORLD = 300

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

	for corner = 1, 4 do
		local center = Grid.nestCenter(corner)
		local stand = part(pit, "NestStand", Vector3.new(18, depth, 18), CFrame.new(center - Vector3.new(0, depth / 2, 0)), rgb(196, 104, 70))
		stand:SetAttribute("Corner", corner)
		for i = 1, 14 do
			local cf = CFrame.new(center) * CFrame.Angles(0, i / 14 * math.pi * 2, 0) * CFrame.new(0, 0.7, -5) * CFrame.Angles(0, math.rad(12 * (i % 3 - 1)), math.rad(i % 2 * 8))
			part(pit, "Twig", Vector3.new(3, 1.3, 1.1), cf, if i % 2 == 0 then WOOD else WOOD_DARK, { CanCollide = false })
		end
	end
end

local function buildGround(map: Folder)
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = map
	local pit = Grid.half(1)
	ring(ground, "Road", pit + 22, pit, 0, 14, SAND)
	ring(ground, "Lawn", MapBuilder.WORLD, pit + 22, 0, 14, GRASS)
	-- A soft checker ties the lawn to the dig tiles.
	for gx = -7, 6 do
		for gz = -7, 6 do
			local x, z = gx * 42 + 21, gz * 42 + 21
			if (gx + gz) % 2 == 0 and math.max(math.abs(x), math.abs(z)) > pit + 43 then
				part(ground, "Check", Vector3.new(42, 0.1, 42), CFrame.new(x, 0, z), GRASS_ALT, { CanCollide = false, CastShadow = false })
			end
		end
	end
	for side = 0, 3 do
		local turn = CFrame.Angles(0, side * math.pi / 2, 0)
		part(ground, "Kerb", Vector3.new(pit * 2 + 4, 0.8, 2), turn * CFrame.new(0, 0.1, pit + 21), SAND_EDGE, { CanCollide = false })
		-- Edge of the island.
		part(ground, "Limit", Vector3.new(MapBuilder.WORLD * 2, 80, 2), turn * CFrame.new(0, 40, MapBuilder.WORLD - 1), INK, { Transparency = 1 })
		for i = 0, 11 do
			local height = 12 + (i * 7 + side * 5) % 4 * 5
			local x = -275 + i * 50
			part(ground, "Hill", Vector3.new(50, height, 16), turn * CFrame.new(x, height / 2, MapBuilder.WORLD - 8), rgb(178, 122, 80))
			part(ground, "HillTop", Vector3.new(50.6, 3, 17), turn * CFrame.new(x, height + 1.5, MapBuilder.WORLD - 8), GRASS_ALT)
		end
	end
	part(ground, "Sea", Vector3.new(1800, 4, 1800), CFrame.new(0, -60, 0), rgb(78, 186, 232), { CanCollide = false, CastShadow = false })
end

local function tree(parent: Instance, at: Vector3, height: number, color: Color3)
	part(parent, "Trunk", Vector3.new(2.2, height, 2.2), CFrame.new(at + Vector3.new(0, height / 2, 0)), WOOD_DARK)
	for i, w in { 10, 8, 5 } do
		local y = height + (i - 1) * 3.4
		part(parent, "Leaves", Vector3.new(w, 3.6, w), CFrame.new(at + Vector3.new(0, y, 0)) * CFrame.Angles(0, i * 0.5, 0), color:Lerp(CREAM, (i - 1) * 0.1), { CanCollide = false })
	end
end

local function buildScenery(map: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "Scenery"
	folder.Parent = map
	local random = Random.new(7)
	local greens = { rgb(72, 168, 88), rgb(96, 186, 82), rgb(255, 164, 186) }
	for side = 0, 3 do
		local turn = CFrame.Angles(0, side * math.pi / 2, 0)
		for _, x in { -92, 0, 92, -118, 118 } do
			local at = (turn * CFrame.new(x + random:NextNumber(-3, 3), 0, random:NextNumber(244, 262))).Position
			tree(folder, at, random:NextNumber(8, 12), greens[random:NextInteger(1, 3)])
		end
		for i = 1, 12 do
			local x = random:NextNumber(-135, 135)
			local spot = turn * CFrame.new(x, 0, random:NextNumber(239, 278))
			if i % 3 == 0 then
				local s = random:NextNumber(2, 4.5)
				part(folder, "Rock", Vector3.new(s * 1.3, s, s), spot * CFrame.Angles(0.2, random:NextNumber(0, 6), 0.15), rgb(168, 174, 188))
			else
				part(folder, "Stem", Vector3.new(0.3, 1.6, 0.3), spot * CFrame.new(0, 0.8, 0), rgb(72, 158, 72), { CanCollide = false })
				part(folder, "Bloom", Vector3.new(1.3, 0.6, 1.3), spot * CFrame.new(0, 1.8, 0), if i % 2 == 0 then rgb(255, 120, 150) else rgb(255, 214, 84), { CanCollide = false })
			end
		end
		-- Lamps along the road.
		for x = -110, 110, 55 do
			if x ~= 0 then
				local base = turn * CFrame.new(x, 0, 162.5)
				part(folder, "Lamp", Vector3.new(0.9, 9, 0.9), base * CFrame.new(0, 4.5, 0), INK)
				part(folder, "LampHead", Vector3.new(2.2, 2.2, 2.2), base * CFrame.new(0, 10, 0), rgb(255, 226, 150), { Material = Enum.Material.Neon })
			end
		end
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

local function display(model: Model, cf: CFrame, parent: Instance)
	model:PivotTo(cf)
	model.Parent = parent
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
	for i, info in { { "Earned", "MOST CASH EARNED" }, { "Found", "MOST EGGS FOUND" }, { "Rebirths", "MOST REBIRTHS" } } do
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
