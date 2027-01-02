--!nonstrict
-- Builds the whole world: the boxing lane, the hub, one plot per player, the shops and the Frost Cavern.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Gloves = require(Shared.Gloves)
local Rules = require(Shared.Rules)
local ModelLibrary = require(Shared.ModelLibrary)
local Art = require(Shared.Art)
local Scenery = require(script.Parent.Scenery)

local MapBuilder = {}
local v, rgb, cf, ang = Vector3.new, Color3.fromRGB, CFrame.new, CFrame.Angles
local random = Random.new(7)
local W, L, H = Config.Lane.HalfWidth, Config.Lane.ZoneLength, Config.Lane.WallHeight
-- Four pens stand in a U around the lawn: two across from the lane and one down each side, all facing in.
-- Anyone past the fourth is sent to a server of their own (see Main).
local PLOTS = Config.MaxPlayers
local HW, HL = Config.Hub.HalfWidth, Config.Hub.Length
local SNOW, WOOD, DARK, GOLD, RED = rgb(248, 252, 255), rgb(150, 74, 40), rgb(34, 30, 46), rgb(255, 196, 40), rgb(228, 36, 48)
local TILE = 12.5
local PW, PD = Config.PenSize.Width, Config.PenSize.Depth

local function part(parent, size, at, color, extra)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = if typeof(at) == "Vector3" then cf(at) else at
	p.Color = color
	-- "Studs" is a material defined in default.project.json. It is tinted by each part's colour.
	p.Material, p.MaterialVariant = Enum.Material.Plastic, "Studs"
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for key, value in extra or {} do
		p[key] = value
	end
	p.Parent = parent
	return p
end
local DECOR = { CanCollide = false, CanQuery = false, CanTouch = false }
local FLAT = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
local NEON = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, MaterialVariant = "" }

local function prop(parent, id, at, scale, turn)
	local model = ModelLibrary.build(id, { scale = scale })
	model:PivotTo(cf(at) * ang(0, turn or random:NextNumber(0, 6.28), 0))
	model.Parent = parent
	return model
end

local function text(parent, words, size, color, props)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	label.Text = words
	label.TextScaled = true
	label.TextColor3 = color
	label.Size = size
	for key, value in props or {} do
		label[key] = value
	end
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 5
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	local _, rich = label.TextColor3:ToHSV()
	stroke.Color = if rich > 0.3 then label.TextColor3:Lerp(rgb(18, 12, 30), 0.84) else rgb(18, 12, 30)
	stroke.Parent = label
	local light = Instance.new("UIGradient")
	light.Rotation = 90
	light.Color = ColorSequence.new(Color3.new(1, 1, 1), rgb(190, 182, 204))
	light.Parent = label
	label.Parent = parent
	return label
end
MapBuilder.text = text

-- Builds something at the origin, then sizes and places it as one piece.
local function scaled(parent, at, k, name, fn)
	local group = Instance.new("Folder")
	group.Name = name
	fn(group)
	for _, d in group:GetDescendants() do
		if d:IsA("BasePart") then
			d.Size *= k
			d.CFrame = at * (cf(d.Position * k) * d.CFrame.Rotation)
			local pivot = d.PivotOffset
			d.PivotOffset = cf(pivot.Position * k) * pivot.Rotation
		elseif d:IsA("Model") and d:GetAttribute("Scale") then
			d:SetAttribute("Scale", d:GetAttribute("Scale") * k)
		elseif d:IsA("BillboardGui") then
			d.Size = UDim2.fromScale(d.Size.X.Scale * k, d.Size.Y.Scale * k)
			d.MaxDistance *= k
		end
	end
	group.Parent = parent
	return group
end

-- A picture lying on the floor that is never darkened by the light.
local function floorArt(parent, image, at, size, color, clear)
	local flat = part(parent, v(size.X, 0.05, size.Y), at, color, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.Brightness = Enum.NormalId.Top, Enum.SurfaceGuiSizingMode.PixelsPerStud, 16, 0, 1.3
	gui.Parent = flat
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency, label.Size, label.Image, label.ImageColor3, label.ImageTransparency = 1, UDim2.fromScale(1, 1), image, color, clear or 0
	label.Parent = gui
	return flat
end
-- A glowing circle on the floor: a thick soft band of light with a faint wash inside it.
local function ring(parent, at, radius, color, floor)
	if Art.ring then
		floorArt(parent, Art.ring, at + v(0, 0.12, 0), Vector2.new(radius * 2.5, radius * 2.5), color)
	else
		local n = 24
		for i = 1, n do
			local a = i / n * math.pi * 2
			part(parent, v(2 * math.pi * radius / n + 0.12, 0.22, 0.42), cf(at) * ang(0, a, 0) * cf(0, 0.14, radius), color:Lerp(SNOW, 0.35), NEON)
		end
	end
	local motes = part(parent, v(radius * 1.6, 0.2, radius * 1.6), at + v(0, 0.4, 0), color, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.EmissionDirection = Enum.NormalId.Top
	sparkle.Rate, sparkle.Lifetime, sparkle.Speed = radius, NumberRange.new(1.2, 2.2), NumberRange.new(1.5, 4)
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Color, sparkle.LightEmission = ColorSequence.new(color:Lerp(SNOW, 0.5)), 1
	sparkle.Parent = motes
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, radius * 1.8, 1
	light.Shadows = false
	light.Parent = motes
end
MapBuilder.ring = ring
-- A bar of white light across the floor, with its glow spilling to both sides.
local function beamLine(parent, z, width)
	part(parent, v(width, 0.55, 1.1), v(0, 0.3, z), rgb(255, 255, 255), NEON)
	if Art.line then
		floorArt(parent, Art.line, v(0, 0.14, z), Vector2.new(width, 13), rgb(226, 234, 255), 0.1)
	end
end

local function billboard(parent, at, words, color, size, height)
	local anchor = part(parent, v(0.2, 0.2, 0.2), at, color, { Transparency = 1, CanCollide = false, CanQuery = false })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(size or 16, height or 4)
	gui.MaxDistance = 260
	gui.LightInfluence = 0
	gui.Parent = anchor
	return text(gui, words, UDim2.fromScale(1, 1), color), gui
end
MapBuilder.billboard = billboard

-- Checkered ground: one slab, with every other tile laid on top.
-- Two-tone squares as one picture on one part, instead of hundreds of thin tiles.
local function checker(p, face, color, across, down)
	local texture = Instance.new("Texture")
	texture.Texture, texture.Face, texture.Color3, texture.Transparency = Art.checker, face, color, 0.15
	texture.StudsPerTileU, texture.StudsPerTileV = across * 2, down * 2
	texture.Parent = p
end
local function ground(parent, x0, x1, z0, z1, a, b)
	local size = v(x1 - x0, 4, z1 - z0)
	local slab = part(parent, size, v((x0 + x1) / 2, -2, (z0 + z1) / 2), a)
	local nx, nz = math.floor(size.X / TILE + 0.5), math.floor(size.Z / TILE + 0.5)
	local w, d = size.X / nx, size.Z / nz
	if Art.checker then
		checker(slab, Enum.NormalId.Top, b, w, d)
		return
	end
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			if (i + j) % 2 == 0 then
				part(parent, v(w, 0.08, d), v(x0 + (i + 0.5) * w, 0.02, z0 + (j + 0.5) * d), b, FLAT)
			end
		end
	end
end

-- Dirt cliff with ragged grass hanging over the edge. The cliff's face looks along -Z of `at`.
local function cliff(parent, at, length, look)
	local slab = part(parent, v(length, H, 12), at * cf(0, H / 2, 6), look.wall)
	local cols = math.max(1, math.floor(length / 10 + 0.5))
	local rows = math.floor(H / 10 + 0.5)
	local w = length / cols
	if Art.checker then
		checker(slab, Enum.NormalId.Front, look.wall2, w, H / rows)
	end
	for i = 0, if Art.checker then -1 else cols - 1 do
		for j = 0, rows - 1 do
			if (i + j) % 2 == 0 then
				part(parent, v(w, H / rows, 0.3), at * cf(-length / 2 + (i + 0.5) * w, (j + 0.5) * H / rows, -0.1), look.wall2, FLAT)
			end
		end
	end
	local n = math.max(1, math.floor(length / 6.2 + 0.5))
	local step = length / n
	-- Land carries on behind the edge, so the world never looks sliced off.
	part(parent, v(length + 0.2, 4, 150), at * cf(0, H - 1 - random:NextNumber(0, 0.7), 84), look.top, { CanQuery = false, CastShadow = false })
	for i = 0, n - 1 do
		local drop = 9 + ({ 0, 8, 3, 14, 9, 1, 19, 6 })[(i + random:NextInteger(0, 2)) % 8 + 1] + random:NextNumber(0, 3)
		local x = -length / 2 + (i + 0.5) * step
		part(parent, v(step, drop, 13.5), at * cf(x, H + 1.5 - drop / 2, 5.6), if i % 2 == 0 then look.top else look.top2, { CanQuery = false })
	end
end

-- Little ice-framed burrows that the animals come out of.
local function burrow(parent, at, frame)
	part(parent, v(7, 8.6, 0.6), at * cf(0, 4.3, -0.2), frame:Lerp(rgb(20, 30, 90), 0.72), FLAT)
	for _, s in { -1, 1 } do
		part(parent, v(1.5, 8.6, 1.6), at * cf(s * 3.6, 4.3, -0.5), frame, DECOR)
		part(parent, v(1.6, 1.6, 1.7), at * cf(s * 2.6, 8.1, -0.5), frame, DECOR)
	end
	part(parent, v(6, 1.6, 1.6), at * cf(0, 9.3, -0.5), frame, DECOR)
end

local BULBS = { rgb(255, 60, 60), rgb(70, 240, 90), rgb(70, 170, 255), rgb(255, 214, 50), rgb(255, 100, 230) }
local function lights(parent, a, b, count, sag)
	local last = a
	for i = 1, count do
		local t = i / count
		local at = a:Lerp(b, t) - v(0, math.sin(t * math.pi) * sag, 0)
		part(parent, v(0.16, 0.16, (at - last).Magnitude), CFrame.lookAt((at + last) / 2, at), rgb(24, 60, 34), FLAT)
		if i < count then
			part(parent, v(0.9, 1.15, 0.9), at - v(0, 0.7, 0), BULBS[i % #BULBS + 1], NEON)
		end
		last = at
	end
end

local function gift(parent, at, size, box, ribbon)
	part(parent, v(size, size * 0.8, size), at * cf(0, size * 0.4, 0), box)
	part(parent, v(size * 1.1, size * 0.22, size * 1.1), at * cf(0, size * 0.86, 0), box:Lerp(Color3.new(1, 1, 1), 0.18))
	part(parent, v(size * 0.2, size, size * 1.13), at * cf(0, size * 0.49, 0), ribbon, DECOR)
	part(parent, v(size * 1.13, size, size * 0.2), at * cf(0, size * 0.49, 0), ribbon, DECOR)
	for _, s in { -1, 1 } do
		part(parent, v(size * 0.42, size * 0.24, size * 0.2), at * cf(s * size * 0.2, size * 1.1, 0) * ang(0, 0, s * 0.5), ribbon, DECOR)
	end
end

local function cane(parent, at, height)
	local y = 0
	for i = 1, 7 do
		part(parent, v(1.1, height / 8, 1.1), at * cf(0, y + height / 16, 0), if i % 2 == 0 then RED else SNOW, DECOR)
		y += height / 8
	end
	for i, o in { { 0.5, 0.5, -0.5 }, { 1.5, 0.9, -1.4 }, { 2.4, 0.2, -2.4 }, { 2.6, -0.9, -3.1 } } do
		part(parent, v(1.1, 1.5, 1.1), at * cf(o[1], y + o[2], 0) * ang(0, 0, o[3]), if i % 2 == 0 then SNOW else RED, DECOR)
	end
end

local function drift(parent, at, size)
	for _, o in { { 0, 0, 1 }, { 0.5, 0.2, 0.65 }, { -0.5, -0.2, 0.7 } } do
		local lump = part(parent, v(size, size * 0.42, size * 0.8) * o[3], at + v(o[1] * size, 0, o[2] * size), SNOW, DECOR)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = lump
	end
end

local function snowman(parent, at)
	for _, b in { { 2.2, 5 }, { 5.6, 3.8 }, { 8.3, 2.8 } } do
		part(parent, v(b[2], b[2], b[2]), at * cf(0, b[1], 0), SNOW, { Shape = Enum.PartType.Ball })
	end
	part(parent, v(0.5, 0.5, 1.6), at * cf(0, 8.3, -1.9), rgb(255, 130, 30), DECOR)
	for _, s in { -1, 1 } do
		part(parent, v(0.45, 0.55, 0.3), at * cf(s * 0.6, 8.9, -1.25), DARK, DECOR)
		local mitt = Gloves.build(1, 0.8)
		mitt:PivotTo(at * cf(s * 3, 6.4, -1.4) * ang(0.5, s * -0.3, 0))
		mitt.Parent = parent
	end
	part(parent, v(3.2, 0.7, 3.2), at * cf(0, 6.9, 0), RED, DECOR)
	part(parent, v(3.6, 0.35, 3.6), at * cf(0, 9.6, 0), DARK, DECOR)
	part(parent, v(2.3, 2, 2.3), at * cf(0, 10.6, 0), DARK, DECOR)
end

local GIFTS = { { rgb(236, 50, 70), GOLD }, { rgb(60, 170, 250), SNOW }, { rgb(50, 200, 90), RED }, { rgb(170, 80, 240), GOLD } }

-- The way in is open. At night a gate of red light bars comes down across it (see the client's Night controller).
local function entrance(parent)
	local shutter = Instance.new("Folder")
	shutter.Name = "Shutter"
	for i = 0, 10 do
		local bar = part(shutter, v(W * 2 - 1, 0.7, 0.7), v(0, 1.4 + i * 2.6, 17.6), if i % 2 == 0 then rgb(255, 40, 60) else rgb(255, 130, 150), { Name = `Slat{i}`, CanCollide = false, Transparency = 1, Material = Enum.Material.Neon, MaterialVariant = "", CastShadow = false })
		bar:SetAttribute("Row", i)
	end
	shutter.Parent = parent
	for _, s in { -1, 1 } do -- the posts it runs between
		part(parent, v(3, 9, 3), v(s * (W + 0.2), 4.5, 17.6), rgb(26, 24, 38))
		part(parent, v(3.6, 1, 3.6), v(s * (W + 0.2), 9.4, 17.6), GOLD)
		part(parent, v(1.2, 6, 3.2), v(s * (W + 0.2), 4.6, 17.6), rgb(255, 60, 80), NEON)
	end
	local words, gui = billboard(parent, v(0, 21, 12), "PUNCH ZONE", SNOW, 46, 7.5)
	words.Name, gui.Name, gui.Parent.Name, gui.MaxDistance = "Words", "Gui", "ZoneSign", 330
end

-- A sealed gate with a swirl of light behind it.
local function nextWorld(parent, at)
	for i = 0, 10 do
		local a = i / 10 * math.pi
		part(parent, v(7 + i % 2 * 2, 5.6, 7), at * cf(math.cos(a) * 14, 4 + math.sin(a) * 15, 0) * ang(0, 0, a), if i % 2 == 0 then rgb(90, 80, 130) else rgb(118, 104, 164))
	end
	for i, k in { 1, 0.74, 0.48, 0.22 } do
		part(parent, v(0.4, 24 * k, 24 * k), at * cf(0, 8, 1.6 - i * 0.5) * ang(0, math.pi / 2, 0), rgb(120, 70, 255):Lerp(rgb(255, 190, 255), i / 4), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, MaterialVariant = "", CanCollide = false, CastShadow = false })
	end
	billboard(parent, v(0, 25, 0), "NEXT WORLD COMING SOON", rgb(220, 180, 255), 30, 4)
end

local function lane(map)
	local folder = Instance.new("Folder")
	folder.Name = "Lane"
	folder.Parent = map
	for n, zone in Config.Zones do
		local z1 = -(n - 1) * L
		local z0 = z1 - L
		local home = Instance.new("Folder")
		home.Name = `Zone{n}`
		home.Parent = folder
		-- Small scenery is kept apart, so each device can hide what is too far away to see.
		local extra = Instance.new("Folder")
		extra.Name = "Details"
		extra:SetAttribute("Z", (z0 + z1) / 2)
		extra.Parent = home
		-- Each zone changes colour halfway, so the walls step through the rainbow all the way down.
		local middle = (z0 + z1) / 2
		ground(home, -W, W, middle, z1, zone.floor, zone.floor2)
		ground(home, -W, W, z0, middle, zone.far.floor, zone.far.floor2)
		for _, side in { -1, 1 } do
			local face = CFrame.lookAt(v(side * W, 0, (z0 + z1) / 2), v(0, 0, (z0 + z1) / 2))
			for half, look in { zone, zone.far } do
				cliff(home, CFrame.lookAt(v(side * (W + (half - 1) * 0.15), 0, z1 - (half - 0.5) * L / 2), v(0, 0, z1 - (half - 0.5) * L / 2)), L / 2, look)
			end
			for k = 0, 1 do
				burrow(extra, face * cf(-25 + k * 50, 0, 0), if n >= 5 then zone.top2 else rgb(140, 220, 255))
			end
		end
		Scenery.dress(extra, n, z1, { zone, zone.far })
		if n == 5 then
			for k = 1, 5 do
				part(home, v(0.3, 7 + k % 3 * 2, 7 + k % 3 * 2), cf(random:NextNumber(-30, 30), 0.06, z1 - k * 26) * ang(0, 0, math.pi / 2), rgb(255, 116, 24), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, MaterialVariant = "", CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
			end
		elseif n == 3 or n == 4 then
			for k = 1, 5 do
				drift(extra, v((k % 2 * 2 - 1) * random:NextNumber(44, 52), 0.3, z1 - k * 27), random:NextNumber(7, 12))
			end
		end
		-- The bright line you cross into the next zone.
		if n > 1 then
			beamLine(home, z1, W * 2)
			local label = billboard(home, v(0, 26, z1), zone.name, zone.top, 44, 7)
			label.Name = "ZoneName"
			label.Parent.MaxDistance = 230
			label.Size = UDim2.fromScale(1, 0.62)
			text(label.Parent, `{Format.number(zone.need)} POWER`, UDim2.fromScale(1, 0.36), SNOW, { Position = UDim2.fromScale(0, 0.64), Name = "Need" })
		end
	end
	-- The far end: mountains, and a sealed gate to whatever comes next.
	local last = Config.Zones[#Config.Zones]
	local finish = -#Config.Zones * L
	cliff(folder, CFrame.lookAt(v(0, 0, finish), v(0, 0, 0)), W * 2, last.far)
	for i = -4, 4 do
		local tall = 150 + (i * 37 % 5) * 16 - math.abs(i) * 9
		part(folder, v(78, tall, 78), cf(i * 62, H - 30, finish - 140 - (i * 53 % 4) * 18) * ang(0, i, 0) * ang(math.rad(38), 0, math.rad(45)), if i % 2 == 0 then last.wall else last.wall2, FLAT)
		part(folder, v(30, tall * 0.4, 30), cf(i * 62, H - 30 + tall * 0.44, finish - 140 - (i * 53 % 4) * 18) * ang(0, i, 0) * ang(math.rad(38), 0, math.rad(45)), SNOW, FLAT)
	end
	scaled(folder, cf(0, 0, finish + 9) * ang(0, math.pi, 0), 2.1, "NextWorld", function(group)
		nextWorld(group, CFrame.identity)
	end)
end
local function stall(parent, at, words, stripe, goods)
	local stone, rail = rgb(92, 84, 118), rgb(150, 146, 168)
	for _, s in { -1, 1 } do
		for _, z in { -3.6, 3.6 } do
			part(parent, v(1.1, 11.4, 1.1), at * cf(s * 6.6, 5.7, z), rgb(116, 44, 22))
			part(parent, v(1.9, 1.5, 1.9), at * cf(s * 6.6, 0.75, z), stone)
		end
		part(parent, v(0.9, 0.9, 7.4), at * cf(s * 6.6, 3.7, 0), rail)
		part(parent, v(0.7, 0.7, 7.4), at * cf(s * 6.6, 1.9, 0), rgb(116, 44, 22))
	end
	part(parent, v(15, 0.8, 3), at * cf(0, 3.9, -3.9), rail)
	part(parent, v(13, 0.25, 2.2), at * cf(0, 4.35, -3.9), rgb(14, 16, 34), FLAT)
	part(parent, v(13.4, 0.9, 0.9), at * cf(0, 1.9, -3.6), rgb(116, 44, 22))
	part(parent, v(12.4, 7.4, 0.5), at * cf(0, 7, 3.5), rgb(14, 16, 42))
	for _, y in { 5.6, 8 } do
		part(parent, v(12.6, 0.4, 1.4), at * cf(0, y, 3), rgb(116, 44, 22))
	end
	local roof = at * cf(0, 12.4, 0) * ang(-0.3, 0, 0)
	for i = 0, 8 do
		local color = if i % 2 == 0 then stripe else SNOW
		local x = -7.6 + i * 1.9
		part(parent, v(1.9, 0.6, 11.6), roof * cf(x, 0, 0), color)
		part(parent, v(1.34, 1.34, 0.5), roof * cf(x, -0.3, -5.9) * ang(0.3, 0, math.pi / 4), color, DECOR) -- the points along the front
		part(parent, v(1.9, 0.9, 0.52), roof * cf(x, 0, -5.9) * ang(0.3, 0, 0), color, DECOR)
	end
	billboard(parent, (at * cf(0, 18.4, 0)).Position, words, stripe, 19, 4.4)
	goods(at * cf(0, 4.5, -3.9))
end

local function station(folder, at, radius, color, panel)
	ring(folder, at, radius, color)
	local pad = part(folder, v(1, 1, 1), at + v(0, 1, 0), color, { Transparency = 1, CanCollide = false, CanQuery = false, Name = panel })
	pad:SetAttribute("Panel", panel)
	pad:SetAttribute("Radius", radius)
end

local function board(parent, at, name, title, color)
	part(parent, v(38, 28, 1.6), at, GOLD)
	local face = part(parent, v(35.4, 25.4, 0.6), at * cf(0, 0, -0.8), rgb(10, 11, 24), { Name = name })
	for _, s in { -1, 1 } do
		for _, y in { -1, 1 } do
			part(parent, v(4, 4, 2.6), at * cf(s * 18, y * 13, 0), rgb(255, 214, 90))
		end
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Board"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Parent = face
	text(gui, title, UDim2.new(1, -20, 0, 64), color, { Position = UDim2.fromOffset(10, 6) })
	for row = 1, 8 do
		text(gui, `{row}.`, UDim2.new(1, -40, 0, 42), if row == 1 then GOLD elseif row == 2 then rgb(210, 226, 240) elseif row == 3 then rgb(236, 150, 84) else SNOW, { Name = `Row{row}`, Position = UDim2.fromOffset(20, 72 + (row - 1) * 51), TextXAlignment = Enum.TextXAlignment.Left })
	end
end

local function bigTree(parent, at)
	part(parent, v(4, 8, 4), at + v(0, 4, 0), WOOD)
	local greens = { rgb(18, 150, 64), rgb(28, 176, 78) }
	for tier = 0, 5 do
		local width, y = 25 - tier * 4, 7 + tier * 6
		for turn = 0, 1 do
			part(parent, v(width, 4.2, width), cf(at + v(0, y + turn * 0.6, 0)) * ang(0, turn * math.pi / 4, 0), greens[turn + 1])
			part(parent, v(width * 0.93, 1, width * 0.93), cf(at + v(0, y + 2.4 + turn * 0.6, 0)) * ang(0, turn * math.pi / 4, 0), SNOW, DECOR)
		end
		local n = 12 - tier
		for i = 1, n do
			local a = i / n * math.pi * 2 + tier
			part(parent, v(1.6, 1.6, 1.6), at + v(math.cos(a) * width * 0.56, y - 1.6, math.sin(a) * width * 0.56), BULBS[(i + tier) % #BULBS + 1], { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CastShadow = false })
		end
	end
	for i = 0, 4 do -- star
		part(parent, v(2, 6.4, 1.4), cf(at + v(0, 45.5, 0)) * ang(0, 0, i * math.pi * 2 / 5) * cf(0, 2, 0), rgb(255, 226, 70), NEON)
	end
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2
		local look = GIFTS[i % #GIFTS + 1]
		gift(parent, cf(at + v(math.cos(a) * 15, 0, math.sin(a) * 15)) * ang(0, a * 2, 0), random:NextNumber(2.6, 5), look[1], look[2])
	end
	drift(parent, at + v(0, 0, 0), 15)
end

-- A spike of crystal: stacked blocks that narrow to a point, leaning whichever way `at` leans.
local function shard(parent, at, long, wide, color)
	for i, k in { 1, 0.74, 0.44, 0.2 } do
		part(parent, v(wide * k, long * (if i == 1 then 0.5 else 0.26), wide * k), at * cf(0, long * ({ 0.25, 0.58, 0.79, 0.95 })[i], 0) * ang(0, math.pi / 4, 0), color:Lerp(rgb(214, 170, 255), (i - 1) * 0.16), DECOR)
	end
end
-- The cavern mouth: a stone arch stuffed with crystal, a glowing band round the opening, a lit tunnel behind it,
-- steps down, a cart on its rails, and a black and gold sign on top.
local function portal(parent, at, words)
	local DEEP, BRIGHT = rgb(134, 40, 255), rgb(176, 84, 255)
	local n = 13
	for i = 0, n do
		local a = -0.14 + i / n * (math.pi + 0.28)
		local spot = at * cf(math.cos(a) * 13.4, 5.4 + math.sin(a) * 13.6, 0) * ang(0, 0, a)
		part(parent, v(5.6 + i % 3 * 0.9, 4.1, 8 + i % 2), spot, if i % 2 == 0 then rgb(74, 70, 92) else rgb(58, 54, 74))
		part(parent, v(1.3, 3.9, 7), at * cf(math.cos(a) * 10.2, 5.4 + math.sin(a) * 10.4, -1.4) * ang(0, 0, a), rgb(190, 150, 255), DECOR)
		part(parent, v(0.9, 3.7, 1), at * cf(math.cos(a) * 9.5, 5.4 + math.sin(a) * 9.7, -4.6) * ang(0, 0, a), rgb(255, 130, 30), NEON)
		part(parent, v(0.7, 3.9, 0.8), at * cf(math.cos(a) * 10.6, 5.4 + math.sin(a) * 10.8, -5) * ang(0, 0, a), rgb(178, 90, 255), NEON)
		if i % 2 == 1 and i < n then -- small crystals biting into the opening
			shard(parent, at * cf(math.cos(a) * 9.6, 5.4 + math.sin(a) * 9.8, -2.6) * ang(0, 0, a + math.pi / 2), 2.8, 1.3, BRIGHT)
		end
	end
	for i, s in { { -15, 3, 9, 3, 0.5 }, { -17.5, 9, 12, 3.4, 0.9 }, { -14, 15, 11, 3, 0.62 }, { -8, 19.5, 9, 2.6, 0.3 }, { 8, 19.5, 9, 2.6, -0.3 }, { 14, 15, 12, 3.2, -0.66 }, { 17.5, 8, 11, 3.2, -1 }, { 15, 2, 8, 2.8, -0.5 }, { -18, 1, 6, 2.4, 0.8 }, { 18.5, 1, 6, 2.4, -0.8 }, { -11, 17.5, 13, 3.6, 0.45 }, { 11.5, 17.5, 13, 3.6, -0.46 }, { -18.5, 5.5, 9, 3, 1.15 }, { 18.5, 5, 9, 3, -1.2 }, { -16, 12, 13, 3.6, 0.78 }, { 16.6, 11.6, 13, 3.6, -0.84 } } do
		shard(parent, at * cf(s[1], s[2], -1 - i % 2 * 2) * ang(-0.16, 0, s[5]), s[3], s[4], if i % 2 == 0 then DEEP else BRIGHT)
	end
	-- The tunnel: each layer further in is smaller and hotter.
	for i, k in { 1, 0.86, 0.72, 0.56 } do
		part(parent, v(19 * k, 19.5 * k, 0.5), at * cf(0, 9.2 * k, 1.6 + i * 0.3 - 1.6), ({ rgb(92, 30, 16), rgb(140, 46, 18), rgb(196, 70, 22), rgb(52, 14, 14) })[i])
	end
	local veil = part(parent, v(17, 17, 0.4), at * cf(0, 8.6, -3), rgb(255, 120, 40), { Name = "Veil", Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
	local heat = Instance.new("PointLight")
	heat.Color, heat.Range, heat.Brightness, heat.Shadows = rgb(255, 130, 50), 34, 1.6, false
	heat.Parent = veil
	for _, s in { -1, 1 } do
		for k = 0, 1 do
			part(parent, v(1.5, 1.7, 1), at * cf(s * (5.6 - k * 2.4), 2.6 + k * 0.4, -0.9), rgb(255, 176, 40), NEON)
		end
	end
	for _, c in { { -4, 12, 0.5, 5 }, { 3, 13, -0.7, 6 }, { 5.6, 8.6, 0.2, 4 }, { -6.4, 7.4, -0.3, 4 } } do
		part(parent, v(0.35, c[4], 0.3), at * cf(c[1], c[2], -0.7) * ang(0, 0, c[3]), rgb(255, 130, 30), NEON)
	end
	-- Nobody walks into the rock: a solid, unseen wall fills the mouth. The ring in front of it is what takes you inside.
	part(parent, v(27, 24, 5), at * cf(0, 12, 0.6), rgb(0, 0, 0), { Transparency = 1, CastShadow = false, Name = "Solid" })
	-- While it is shut, planks, chains and a lock hang across it. RaidService takes them away.
	local door = Instance.new("Folder")
	door.Name = "PortalDoor"
	for k, plank in { { 3.2, 0.04, 19 }, { 6.8, -0.05, 20 }, { 10.4, 0.03, 19.4 }, { 14, -0.04, 16.6 } } do
		part(door, v(plank[3], 2.9, 0.9), at * cf(0, plank[1], -4.6) * ang(0, 0, plank[2]), if k % 2 == 0 then rgb(150, 84, 42) else rgb(126, 66, 32))
		for _, s in { -1, 1 } do
			part(door, v(0.7, 0.7, 0.5), at * cf(s * (plank[3] / 2 - 1.2), plank[1], -5.2), rgb(200, 206, 224))
		end
	end
	for _, s in { -1, 1 } do
		for k = -4, 4 do
			part(door, if k % 2 == 0 then v(2, 0.7, 0.4) else v(2, 0.4, 0.7), at * cf(k * 1.75, 8.6 + k * s * 1.3, -5.5) * ang(0, 0, s * 0.64), rgb(150, 158, 184))
		end
	end
	part(door, v(4.2, 3.8, 1.3), at * cf(0, 7.9, -6.1), GOLD)
	part(door, v(0.9, 1.7, 0.3), at * cf(0, 7.8, -6.8), DARK)
	for _, s in { -1, 1 } do
		part(door, v(0.7, 2.4, 0.7), at * cf(s * 1.2, 10.6, -6.1), rgb(210, 216, 232))
	end
	part(door, v(3.1, 0.7, 0.7), at * cf(0, 11.9, -6.1), rgb(210, 216, 232))
	door.Parent = parent
	-- Steps, rocks and rails.
	for i = 0, 2 do
		part(parent, v(15 + i * 2, 1.5 - i * 0.45, 3.4), at * cf(0, 0.75 - i * 0.22, -6 - i * 3), if i % 2 == 0 then rgb(118, 92, 132) else rgb(96, 78, 116))
	end
	for _, r in { { -9.5, -9, 3 }, { -11, -6, 4 }, { 10, -7, 4 }, { -8, -12, 2 }, { 12.5, -4.6, 5 } } do
		part(parent, v(r[3], r[3] * 0.8, r[3]), at * cf(r[1], r[3] * 0.34, r[2]) * ang(0.2, r[1], 0.1), rgb(66, 62, 84))
	end
	local rails = at * cf(8.5, 0, -12) * ang(0, -0.62, 0)
	for k = -3, 3 do
		part(parent, v(6.4, 0.5, 1.2), rails * cf(0, 0.3, k * 2.4), rgb(104, 42, 24), DECOR)
	end
	for _, s in { -1, 1 } do
		part(parent, v(0.6, 0.6, 17.6), rails * cf(s * 2, 0.8, 0), rgb(150, 152, 176), DECOR)
	end
	local cart = rails * cf(0, 0, 1)
	part(parent, v(4.8, 3, 7), cart * cf(0, 3.6, 0), rgb(122, 58, 26))
	for _, z in { -3.6, 0, 3.6 } do
		part(parent, v(5.3, 3.4, 0.7), cart * cf(0, 3.6, z), rgb(70, 74, 98))
	end
	part(parent, v(5.4, 0.6, 7.8), cart * cf(0, 5.3, 0), rgb(84, 88, 114))
	for _, s in { -1, 1 } do
		for _, z in { -2.3, 2.3 } do
			part(parent, v(0.7, 2.2, 2.2), cart * cf(s * 2.2, 1.7, z), rgb(44, 44, 62), { Shape = Enum.PartType.Cylinder })
		end
	end
	for k = 1, 5 do
		shard(parent, cart * cf((k % 3 - 1) * 1.4, 4.9, -2.6 + k * 0.9) * ang(k * 0.3 - 0.8, k, 0.2), 2.6, 1.2, if k % 2 == 0 then BRIGHT else DEEP)
	end
	-- The sign.
	part(parent, v(21, 11, 1.4), at * cf(0, 27, -3.4), GOLD)
	for _, s in { -1, 1 } do
		for _, y in { -1, 1 } do
			part(parent, v(2.6, 2.6, 2.2), at * cf(s * 10, 27 + y * 5, -3.4), rgb(255, 222, 110))
		end
	end
	local face = part(parent, v(18.8, 8.8, 0.5), at * cf(0, 27, -4.1), rgb(10, 10, 22), { Name = "PortalSign" })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.Parent = face
	text(gui, words, UDim2.fromScale(0.9, 0.32), GOLD, { Position = UDim2.fromScale(0.05, 0.1) })
	text(gui, "OPENS SOON", UDim2.fromScale(0.94, 0.5), GOLD, { Position = UDim2.fromScale(0.03, 0.43), Name = "Status" })
end

-- The rebirth statue: a robot boxing champion in black and gold, gloves up, belt on, grinning in neon.
local function champion(parent, at)
	local INK, INK2, PURPLE, SUN = rgb(20, 18, 30), rgb(36, 32, 52), rgb(104, 34, 230), rgb(255, 224, 40)
	part(parent, v(17, 1.6, 17), at * cf(0, 0.8, 0), GOLD)
	part(parent, v(15.6, 1.8, 15.6), at * cf(0, 1.3, 0), PURPLE)
	part(parent, v(12, 1.6, 12), at * cf(0, 2.8, 0), INK)
	part(parent, v(12.6, 0.5, 12.6), at * cf(0, 3.5, 0), GOLD)
	for _, s in { -1, 1 } do
		part(parent, v(3.6, 6.4, 4), at * cf(s * 2.4, 6.8, 0), INK)
		part(parent, v(3.9, 0.7, 4.3), at * cf(s * 2.4, 6.4, 0), GOLD)
		part(parent, v(4, 1.6, 5.4), at * cf(s * 2.4, 4.5, -0.6), PURPLE)
		-- Arms up in a guard, with our big gloves on.
		part(parent, v(4.4, 3.4, 5), at * cf(s * 6.9, 17.4, 0), INK2)
		part(parent, v(4.8, 0.8, 5.4), at * cf(s * 6.9, 18.9, 0), GOLD)
		part(parent, v(3, 5.6, 3), at * cf(s * 7.4, 14, -0.6) * ang(0.3, 0, s * 0.1), INK)
		part(parent, v(3, 3, 5), at * cf(s * 6.6, 12.4, -3.6), INK)
		part(parent, v(3.4, 3.4, 0.8), at * cf(s * 6.6, 12.4, -5), GOLD)
		local mitt = Gloves.build(7, 1.9)
		mitt:PivotTo(at * cf(s * 5.4, 15.4, -7) * ang(math.pi / 2 - 0.25, 0, s * 0.25))
		mitt.Parent = parent
	end
	part(parent, v(9.4, 9.6, 5.6), at * cf(0, 14.4, 0), INK)
	part(parent, v(6.4, 6, 0.9), at * cf(0, 15.4, -2.7), PURPLE)
	for _, s in { -1, 1 } do
		part(parent, v(0.7, 8.8, 0.8), at * cf(s * 3.9, 14.6, -2.9) * ang(0, 0, s * 0.16), GOLD)
	end
	-- The champion's belt.
	part(parent, v(10, 1.9, 6.2), at * cf(0, 10.4, 0), rgb(150, 24, 40))
	part(parent, v(4.6, 3.4, 0.9), at * cf(0, 10.5, -3.2), GOLD)
	part(parent, v(2, 2, 0.5), at * cf(0, 10.5, -3.8) * ang(0, 0, math.pi / 4), rgb(255, 60, 80), NEON)
	for k = 0, 1 do
		part(parent, v(2.6, 2.6, 0.5), at * cf(0, 15.6, -3.3) * ang(0, 0, k * math.pi / 4), SUN, NEON)
	end
	part(parent, v(7.4, 6.4, 6.2), at * cf(0, 22.8, 0), INK)
	part(parent, v(7.8, 1, 6.6), at * cf(0, 25.6, 0), GOLD)
	part(parent, v(6.2, 4.4, 0.4), at * cf(0, 22.7, -3.2), rgb(8, 7, 14))
	for _, s in { -1, 1 } do -- round eyes and a toothy grin
		part(parent, v(1.5, 1.7, 0.4), at * cf(s * 1.5, 23.6, -3.4), SUN, NEON)
		part(parent, v(2, 0.5, 0.6), at * cf(s * 1.55, 24.8, -3.5) * ang(0, 0, s * 0.35), INK)
		part(parent, v(1.6, 2.6, 2.6), at * cf(s * 4.3, 22.8, 0), GOLD)
	end
	for k = -2, 2 do
		part(parent, v(0.8, if k % 2 == 0 then 0.9 else 0.6, 0.4), at * cf(k * 1, 21.5, -3.4), SUN, NEON)
	end
	part(parent, v(1, 2.4, 5), at * cf(0, 27.2, 0), rgb(255, 50, 70)) -- a red crest
	part(parent, v(1, 1.6, 3), at * cf(0, 29, 0.4), rgb(255, 110, 90))
end

-- A pile of presents for the free gift corner.
local function presents(parent, at)
	gift(parent, at * cf(-2.6, 0, 0) * ang(0, 0.3, 0), 6.4, rgb(255, 40, 150), rgb(255, 214, 30))
	gift(parent, at * cf(3.6, 0, 1) * ang(0, -0.4, 0), 7.6, rgb(60, 190, 250), rgb(255, 214, 30))
	gift(parent, at * cf(0.6, 6.6, 0.8) * ang(0, 0.9, 0), 4.2, rgb(150, 70, 250), rgb(255, 214, 30))
end

local function hub(map)
	local folder = Instance.new("Folder")
	folder.Name = "Hub"
	folder.Parent = map
	local look = Config.Zones[1]
	ground(folder, -HW, HW, 0, HL, look.floor, look.floor2)
	for _, side in { -1, 1 } do
		cliff(folder, CFrame.lookAt(v(side * HW, 0, HL / 2), v(0, 0, HL / 2)), HL, look)
		cliff(folder, CFrame.lookAt(v(side * (HW + W + 0.7) / 2, 0, 0.7), v(side * (HW + W + 0.7) / 2, 0, 10)), HW - W - 0.7, look) -- a hair clear of the lane wall, so the two never flicker
		for k = 0, 5 do
			prop(folder, if k % 2 == 0 then "snowpine" else "tree", v(side * (HW + 6), H + 2, 20 + k * (HL - 40) / 5), 2)
		end
	end
	cliff(folder, CFrame.lookAt(v(0, 0, HL), v(0, 0, 0)), HW * 2, look)
	-- Flowers and bushes along the walls and fences, clear of every path and ring. You walk straight through them.
	local beds = { v(-178, 0, 138), v(178, 0, 138), v(-62, 0, 5), v(-112, 0, 5), v(-178, 0, 6), v(178, 0, 6), v(-100, 0, 246), v(100, 0, 246) }
	for i, spot in beds do
		for k = 1, 3 do
			local at = spot + v(random:NextNumber(-5, 5), 0, random:NextNumber(0, 5))
			local bed = prop(folder, if (i + k) % 3 == 0 then "bush" else "flowers", v(math.clamp(at.X, 3 - HW, HW - 3), 0, at.Z), random:NextNumber(0.9, 1.5))
			for _, p in bed:GetDescendants() do
				if p:IsA("BasePart") then
					p.CanCollide, p.CanQuery, p.CastShadow = false, false, false
				end
			end
		end
	end
	-- The orange line-up strip.
	local cols = 12
	local w = W * 2 / cols
	for i = 0, cols - 1 do
		for j = 0, 1 do
			part(folder, v(w, 0.5, 7.5), v(-W + (i + 0.5) * w, 0.05, 4.2 + j * 7.5), if (i + j) % 2 == 0 then rgb(255, 200, 0) else rgb(255, 136, 0))
		end
	end
	beamLine(folder, 15.8, W * 2)
	entrance(folder)
	scaled(folder, cf(-138, 0, 214), 1.15, "Tree", function(group)
		bigTree(group, Vector3.zero)
	end)
	local stations = Instance.new("Folder")
	stations.Name = "Stations"
	stations.Parent = map
	local function shop(at, words, stripe, goods, keeper, panel)
		scaled(folder, at, 1.8, words, function(group)
			stall(group, CFrame.identity, words, stripe, function(counter)
				goods(group, counter)
			end)
			-- The shopkeeper stands behind the counter.
			local size = ModelLibrary.bounds(keeper)
			local animal = ModelLibrary.build(keeper, { scale = 8.6 / size.Y })
			animal:PivotTo(cf(0, 0.6, 0.2))
			animal.Name = "Keeper"
			animal.Parent = group
			-- Marks where it stands, so each device can bring it to life.
			local spot = part(group, v(1, 8.6, 1), v(0, 4.9, 0.4), SNOW, { Transparency = 1, CanCollide = false, CanQuery = false, Name = "KeeperSpot" })
			spot:SetAttribute("Animal", keeper)
		end)
		station(stations, (at * cf(0, 0, -12)).Position, 13, stripe, panel)
	end
	shop(cf(141, 0, 15) * ang(0, math.pi, 0), "SELL", RED, function(group, at)
		for i = -1, 1 do
			part(group, v(3, 0.6, 1.7), at * cf(i * 3.8, 0.3, 0), rgb(60, 190, 80))
			part(group, v(0.7, 0.7, 1.8), at * cf(i * 3.8, 0.3, 0), rgb(255, 246, 210))
		end
	end, "z3r3", "Sell")
	shop(cf(148, 0, 151) * ang(0, math.pi / 2, 0), "GLOVE SHOP", rgb(50, 170, 255), function(group, at)
		for i, tier in { 3, 5, 9 } do
			local glove = Gloves.build(tier, 0.9)
			glove:PivotTo(at * cf((i - 2) * 4.2, 1.1, 0) * ang(0.2, 0.5, 0))
			glove.Parent = group
		end
	end, "z1r3", "Gloves")
	scaled(folder, cf(-82, 0, 18) * ang(0, math.pi, 0), 1.45, "Champion", function(group)
		champion(group, CFrame.identity)
		billboard(group, v(0, 35, 0), "REBIRTH", GOLD, 18, 4.4)
	end)
	station(stations, v(-82, 0, 43), 11, rgb(255, 232, 20), "Rebirth")
	-- The free gift corner.
	scaled(folder, cf(171, 0, 14) * ang(0, 0.3, 0), 1, "Gifts", function(group)
		presents(group, CFrame.identity)
		billboard(group, v(0, 19, 0), "FREE GIFT!", rgb(190, 60, 255), 17, 4)
		billboard(group, v(0, 15.4, 0), "Cash, power and crystals", rgb(70, 240, 255), 17, 2.3)
	end)
	station(stations, v(169, 0, 29), 9, rgb(255, 236, 20), "Rewards")
	scaled(folder, cf(-146, 0, 16) * ang(0, math.pi, 0), 1.3, "Snowman", function(group)
		snowman(group, CFrame.identity)
	end)
	-- The egg stand, which opens the shop.
	local nest = v(-148, 0, 151)
	part(folder, v(2, 25, 25), cf(nest + v(0, 1, 0)) * ang(0, 0, math.pi / 2), rgb(44, 110, 230), { Shape = Enum.PartType.Cylinder })
	part(folder, v(1.2, 21, 21), cf(nest + v(0, 2.4, 0)) * ang(0, 0, math.pi / 2), SNOW, { Shape = Enum.PartType.Cylinder })
	part(folder, v(0.5, 26, 26), cf(nest + v(0, 1.9, 0)) * ang(0, 0, math.pi / 2), GOLD, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, MaterialVariant = "", CanCollide = false })
	local egg = ModelLibrary.build("egg", { scale = 8.5 })
	egg.Name = "StandEgg"
	egg:PivotTo(cf(nest + v(0, 3, 0)))
	for i = 0, 5 do -- presents and snow round its foot
		local a = i / 6 * math.pi * 2 + 0.4
		local look2 = GIFTS[i % #GIFTS + 1]
		gift(folder, cf(nest + v(math.cos(a) * 9.4, 3, math.sin(a) * 9.4)) * ang(0, a, 0), 2.6 + i % 2, look2[1], look2[2])
	end
	egg.Parent = folder
	billboard(folder, nest + v(0, 32, 0), "HATCH EGGS", rgb(140, 226, 255), 26, 5)
	station(stations, nest + v(28, 0, 0), 13, rgb(90, 190, 255), "Shop")
	scaled(folder, cf(Config.Hub.Portal.X, 0, 5) * ang(0, math.pi, 0), 1.5, "Portal", function(group)
		portal(group, CFrame.identity, "FROST CAVERN")
	end)
	local boards = Instance.new("Folder")
	boards.Name = "Leaderboards"
	boards.Parent = map
	scaled(boards, CFrame.lookAt(v(-125, 24, 3), v(-125, 24, 40)), 0.76, "EarnedBoard", function(group)
		board(group, CFrame.identity, "Earned", "TOP CASH", rgb(90, 255, 100))
	end)
	scaled(boards, CFrame.lookAt(v(-162, 24, 3), v(-162, 24, 40)), 0.76, "RarestBoard", function(group)
		board(group, CFrame.identity, "Rarest", "RAREST CATCH", rgb(255, 120, 246))
	end)
	-- The middle stays clear. Only the two back corners are planted.
	Scenery.build.windmill(folder, cf(140, 0, 222) * ang(0, math.pi / 4, 0))
	Scenery.build.mushrooms(folder, cf(168, 0, 196) * ang(0, math.pi / 2, 0))
	Scenery.build.farm(folder, cf(-170, 0, 182) * ang(0, -math.pi / 2, 0))
	for _, spot in { { "blossom", 106, 232, 2 }, { "tree", 174, 240, 2.2 }, { "tree", -174, 240, 2.2 }, { "blossom", -104, 236, 2 }, { "blossom", 172, 168, 1.6 } } do
		prop(folder, spot[1], v(spot[2], 0, spot[3]), spot[4])
	end
	local spawnAt = Instance.new("SpawnLocation")
	spawnAt.Anchored, spawnAt.Transparency, spawnAt.CanCollide, spawnAt.Neutral = true, 1, false, true
	spawnAt.Size, spawnAt.CFrame = v(10, 1, 10), cf(0, 1, 80)
	spawnAt.Parent = folder
end

-- An upgrade: a round gold pad to stand on, with a black and gold price sign on a post behind it.
local function upgrade(parent, at, name, what)
	local upright = ang(0, 0, math.pi / 2)
	local face = part(parent, v(0.5, 6.4, 6.4), at * cf(0, 0.42, -5.6) * upright, rgb(255, 176, 30), { Shape = Enum.PartType.Cylinder, Name = name, CanCollide = false })
	part(parent, v(0.5, 7.4, 7.4), at * cf(0, 0.25, -5.6) * upright, rgb(52, 32, 104), { Shape = Enum.PartType.Cylinder, CanCollide = false })
	local lean = at * cf(0, 4.5, 0) * ang(0.14, 0, 0)
	part(parent, v(2.6, 0.4, 2), at * cf(0, 0.2, 0.5), rgb(30, 30, 42))
	part(parent, v(0.7, 2.6, 0.7), at * cf(0, 1.3, 0.5), rgb(160, 170, 190))
	part(parent, v(9.6, 5.4, 0.6), lean * cf(0, 0, 0.16), GOLD)
	local board = part(parent, v(8.7, 4.5, 0.5), lean * cf(0, 0, -0.06), rgb(8, 9, 20))
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 46
	gui.LightInfluence = 0
	gui.Parent = board
	local slant = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
	text(gui, "", UDim2.fromScale(0.92, 0.3), rgb(96, 240, 70), { Name = "Level", Position = UDim2.fromScale(0.04, 0.12), FontFace = slant })
	text(gui, "", UDim2.fromScale(0.92, 0.46), SNOW, { Name = "Cost", Position = UDim2.fromScale(0.04, 0.45), FontFace = slant })
	-- A red mark over the sign when you can pay. Each player's own game turns it on.
	local _, alert = billboard(parent, lean * cf(0, 4.4, 0), "!", rgb(255, 40, 44), 3, 3.4)
	alert.Name, alert.Enabled, alert.Parent.Name = "Alert", false, name .. "Alert"
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Upgrade"
	prompt.ObjectText = what
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by Prompts
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = face
	board.Name = name .. "Sign"
	return { face = face, prompt = prompt, gui = gui }
end

-- Builds the punching bag for a level, replacing the old one. Later bags are bigger and carry more magic.
function MapBuilder.bag(plot, level: number)
	local old = plot.folder:FindFirstChild("BagStand")
	if old then
		old:Destroy()
	end
	local tier = Rules.bagTier(level)
	local look = Config.Bags[tier]
	local k = 1.3 + 0.78 * (level - 1) / (Config.Bag.MaxLevel - 1)
	local at = plot.cf * cf(33, 0, -PD / 2 - 8)
	local up = ang(0, 0, math.pi / 2)
	local METAL = { CanCollide = false, Material = Enum.Material.Metal, MaterialVariant = "" }
	local swing
	local stand = scaled(plot.folder, at, k, "BagStand", function(bag)
		local base = if tier <= 2 then rgb(44, 110, 230) else look.main:Lerp(rgb(30, 30, 60), 0.35)
		part(bag, v(6.4, 0.8, 6.4), v(0, 0.4, 0), base)
		part(bag, v(6.8, 0.3, 6.8), v(0, 0.2, 0), look.glow, NEON)
		part(bag, v(1.1, 13, 1.1), v(0, 6.5, 2.6), rgb(96, 104, 126))
		part(bag, v(1.1, 1.1, 4.2), v(0, 12.6, 1), rgb(96, 104, 126))
		part(bag, v(1.6, 1.6, 1.6), v(0, 12.6, 2.6), look.band)
		if tier >= 3 then
			part(bag, v(0.5, 11, 0.3), v(0, 6.5, 1.95), look.glow, NEON)
		end
		swing = Instance.new("Model")
		swing.Name = "Bag"
		swing.Parent = bag
		local core = part(swing, v(6, 3.6, 3.6), cf(0, 6.6, -0.4) * up, look.main, { Shape = Enum.PartType.Cylinder, Name = "Core" })
		for i, y in { 3.8, 6.6, 9.4 } do
			part(swing, v(0.7, 3.8, 3.8), cf(0, y, -0.4) * up, look.band, if tier >= 4 and i ~= 2 then { Shape = Enum.PartType.Cylinder, Name = "Band", Material = Enum.Material.Neon, MaterialVariant = "" } else { Shape = Enum.PartType.Cylinder, Name = "Band" })
		end
		-- A face: it glares at you, and its eyes turn to crosses when it gets hit (World.knock swaps them).
		local function feature(name, size, spot, color, glow)
			local p = part(swing, size, spot, color, if glow then NEON else FLAT)
			p.Name, p.CanCollide = name, false
			if name == "Hurt" then
				p.Transparency = 1
			end
		end
		local eye, ink = if tier >= 5 then look.glow else SNOW, rgb(14, 10, 24)
		for _, s in { -1, 1 } do
			feature("Calm", v(1.25, 1.25, 0.4), cf(s * 0.86, 8, -2.25), ink)
			feature("Calm", v(1, 1, 0.5), cf(s * 0.86, 8, -2.27), eye, tier >= 5)
			feature("Calm", v(0.5, 0.62, 0.2), cf(s * 0.66, 7.86, -2.52), ink)
			feature("Calm", v(1.6, 0.46, 0.6), cf(s * 0.88, 8.7, -2.4) * ang(0, 0, s * 0.42), ink)
			for _, turn in { math.pi / 4, -math.pi / 4 } do
				feature("Hurt", v(1.7, 0.44, 0.5), cf(s * 0.88, 8, -2.4) * ang(0, 0, turn), ink)
			end
			feature("Calm", v(0.46, 0.44, 0.6), cf(s * 0.55, 4.95, -2.34), SNOW)
		end
		feature("Calm", v(2.2, 0.5, 0.5), cf(0, 5.3, -2.25), ink)
		feature("Hurt", v(1.5, 1.4, 0.5), cf(0, 5.2, -2.25), ink)
		feature("Hurt", v(0.95, 0.5, 0.55), cf(0, 4.9, -2.3), rgb(255, 90, 110))
		part(swing, v(0.4, 3, 0.4), v(0, 11.2, -0.4), rgb(200, 206, 220), { Name = "Chain" })
		local function around(n, radius, y, fn)
			for i = 1, n do
				local a = i / n * math.pi * 2 + 0.3
				if math.cos(a) < 0.7 or y < 4.5 or y > 8.6 then -- leaves room for its face
					fn(cf(0, y, -0.4) * ang(0, a, 0) * cf(0, 0, -radius), i)
				end
			end
		end
		if tier == 2 then
			for _, y in { 5.2, 8 } do
				around(8, 1.82, y, function(spot)
					part(swing, v(0.45, 0.45, 0.3), spot, GOLD, METAL)
				end)
			end
		elseif tier == 3 then
			for _, y in { 5.2, 8 } do
				around(7, 2.05, y, function(spot)
					part(swing, v(0.75, 0.75, 0.7), spot * ang(0, 0, math.pi / 4), rgb(214, 222, 240), METAL)
					part(swing, v(0.4, 0.4, 0.8), spot * cf(0, 0, -0.6) * ang(0, 0, math.pi / 4), look.band, METAL)
				end)
			end
		elseif tier == 4 then
			around(9, 1.9, 9.9, function(spot, i)
				part(swing, v(0.7, 2 + i % 3 * 0.6, 0.7), spot * ang(-0.5, 0.6, 0), rgb(190, 244, 255), { CanCollide = false, Material = Enum.Material.Glass, MaterialVariant = "", Transparency = 0.15 })
			end)
			around(7, 1.8, 3.3, function(spot, i)
				part(swing, v(0.6, 1.6 + i % 2 * 0.8, 0.6), spot * ang(0.4, 0.6, math.pi), rgb(150, 228, 255), { CanCollide = false, Material = Enum.Material.Glass, MaterialVariant = "", Transparency = 0.15 })
			end)
		elseif tier == 5 then
			for _, y in { 4.6, 5.6, 7.6, 8.5 } do
				around(5, 1.78, y, function(spot, i)
					part(swing, v(1.5, 0.2, 0.2), spot * ang(0, 0, if i % 2 == 0 then 0.7 else -0.6), look.glow, NEON)
				end)
			end
			around(6, 1.5, 10.2, function(spot, i)
				part(swing, v(0.8, 1.6 + i % 2 * 0.7, 0.8), spot * ang(-0.25, 0.7, 0), if i % 2 == 0 then look.glow else rgb(255, 214, 60), NEON)
			end)
		elseif tier >= 6 then
			around(6, 1.85, 6.6, function(spot, i)
				part(swing, v(0.24, 2.2, 0.2), spot * cf(0, 0.9, 0) * ang(0, 0, 0.35), look.glow, NEON)
				part(swing, v(0.24, 2.2, 0.2), spot * cf(0.1, -0.9, 0) * ang(0, 0, 0.35), look.glow, NEON)
			end)
		end
		if tier >= 4 then -- things that circle the bag; each device turns them
			local orbit = Instance.new("Model")
			orbit.Name = "Orbit"
			orbit.Parent = bag
			local hub = part(orbit, v(0.2, 0.2, 0.2), v(0, 6.6, -0.4), look.glow, { Transparency = 1, CanCollide = false, CanQuery = false })
			orbit.PrimaryPart = hub
			local n = tier - 1
			for i = 1, n do
				local spot = cf(0, 6.6 + math.sin(i * 2) * 1.6, -0.4) * ang(0, i / n * math.pi * 2, 0) * cf(0, 0, -3.4)
				if tier == 7 then
					part(orbit, v(1, 1, 0.3), spot * ang(0, 0, math.pi / 4), rgb(255, 240, 140), NEON)
					part(orbit, v(0.9, 0.9, 0.34), spot, rgb(255, 240, 140), NEON)
				else
					part(orbit, v(0.7, 1.5, 0.7), spot * ang(0.4, 0.8, 0.3), look.glow, NEON)
				end
			end
			if tier >= 6 then
				for i = 1, 20 do
					part(orbit, v(1.2, 0.16, 0.16), cf(0, 6.6, -0.4) * ang(0.32, 0, 0) * ang(0, i / 20 * math.pi * 2, 0) * cf(0, 0, -3.7), look.band, NEON)
				end
			end
		end
		swing.PrimaryPart = core
	end)
	local _, gain = billboard(stand, at * cf(0, 15.6 * k, 0), "", rgb(255, 255, 255), 14, 2.6)
	gain.Name, gain.MaxDistance = "Gain", 130
	local core = swing.PrimaryPart
	core.PivotOffset = core.CFrame:Inverse() * at * cf(0, 12.4 * k, -0.4 * k)
	if tier >= 3 then
		local motes = Instance.new("ParticleEmitter")
		motes.Color = ColorSequence.new(look.glow:Lerp(SNOW, 0.35), look.glow)
		motes.LightEmission, motes.LightInfluence = 1, 0
		motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5 + tier * 0.08), NumberSequenceKeypoint.new(1, 0) })
		motes.Lifetime, motes.Speed = NumberRange.new(0.8, 1.8), NumberRange.new(2, 6)
		motes.SpreadAngle = Vector2.new(180, 180)
		motes.Acceleration = v(0, if tier == 4 then -5 elseif tier == 5 then 11 else 3, 0)
		motes.Rate = tier * 5
		motes.Parent = core
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = look.glow, 7 + tier, 0.25 + tier * 0.05, false
		light.Parent = core
	end
	stand:SetAttribute("Tier", tier)
	return stand
end

-- One player's pen, with its punching bag and upgrades out front. Local -Z faces the boxing lane.
local function plot(map, index)
	local side = if index % 2 == 1 then -1 else 1
	local at = if index <= 2 then cf(side * 46, 0, HL - PD / 2 - 1) else cf(side * (HW - PD / 2 - 1), 0, 88) * ang(0, side * math.pi / 2, 0)
	local folder = Instance.new("Folder")
	folder.Name = `Plot{index}` -- PlotService puts it in the world when somebody moves in
	-- The fence is always there. An empty pen is a little garden until somebody moves in.
	local yard = Instance.new("Folder")
	yard.Name = `Fence{index}`
	yard.Parent = map
	local rope, band = rgb(176, 74, 34), rgb(92, 34, 20)
	local upright = ang(0, 0, math.pi / 2)
	local function fence(a, b, joined) -- joined: another fence already has the first post
		local d = b - a
		local n = math.max(1, math.floor(d.Magnitude / 11 + 0.5))
		for i = 0, n do
			local p = a + d * (i / n)
			if i > 0 or not joined then
				part(yard, v(8.4, 2.3, 2.3), at * cf(p + v(0, 4.2, 0)) * upright, WOOD, { Shape = Enum.PartType.Cylinder })
				for _, y in { 2.6, 6.2 } do
					part(yard, v(0.6, 2.6, 2.6), at * cf(p + v(0, y, 0)) * upright, band, { Shape = Enum.PartType.Cylinder, CanCollide = false })
				end
			end
			if i < n then
				local q = a + d * ((i + 1) / n)
				for _, y in { 2.2, 4.4, 6.6 } do -- three ropes that sag between the posts
					local last = p + v(0, y, 0)
					for k = 1, 3 do
						local spot = p:Lerp(q, k / 3) + v(0, y - math.sin(k / 3 * math.pi) * 0.9, 0)
						part(yard, v(0.42, 0.42, (spot - last).Magnitude + 0.1), at * CFrame.lookAt((spot + last) / 2, spot), rope, DECOR)
						last = spot
					end
				end
			end
		end
		part(yard, v(1.6, 1.2, d.Magnitude), at * CFrame.lookAt(a + d / 2 + v(0, 0.5, 0), b + v(0, 0.5, 0)), rgb(112, 48, 26))
	end
	local x0, z0 = PW / 2 - 1.5, PD / 2
	-- Open in the middle, so you can walk in among your animals.
	fence(v(-x0, 0, -z0), v(-11, 0, -z0))
	fence(v(11, 0, -z0), v(x0, 0, -z0))
	part(yard, v(22, 0.5, 2.6), at * cf(0, 0.2, -z0), rgb(112, 48, 26))
	fence(v(-x0, 0, -z0), v(-x0, 0, z0 - 1), true)
	fence(v(x0, 0, -z0), v(x0, 0, z0 - 1), true)
	local vacant = Instance.new("Folder")
	vacant.Name = `Vacant{index}`
	local mark = ({ "farm", "mushrooms", "oasis", "camp" })[index]
	Scenery.build[mark](vacant, at * cf(0, 0, 22), if mark == "camp" then rgb(40, 120, 240) else nil, if mark == "camp" then rgb(255, 255, 255) else nil)
	for _, spot in { { "tree", -34, 32 }, { "blossom", 34, 32 } } do
		prop(vacant, spot[1], (at * cf(spot[2], 0, spot[3])).Position, 1.7)
	end
	billboard(vacant, (at * cf(0, 20, -PD / 2 + 8)).Position, "EMPTY PEN", SNOW, 26, 5)
	billboard(vacant, (at * cf(0, 15.6, -PD / 2 + 8)).Position, "Play with a friend!", rgb(120, 255, 100), 26, 3)
	vacant.Parent = map
	-- The owner's name floats over the pen.
	local post = part(folder, v(1, 1, 1), at * cf(0, 58, 10), SNOW, { Transparency = 1, CanCollide = false, CanQuery = false })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(46, 11)
	gui.MaxDistance = 420
	gui.LightInfluence = 0
	gui.Parent = post
	local owner = text(gui, "", UDim2.fromScale(1, 0.6), SNOW)
	local income = text(gui, "", UDim2.fromScale(1, 0.4), rgb(110, 255, 90), { Position = UDim2.fromScale(0, 0.6) })
	-- What you earned while you were away, big and green above the way in.
	local held = part(folder, v(1, 1, 1), at * cf(0, 25, -PD / 2 + 6), SNOW, { Transparency = 1, CanCollide = false, CanQuery = false, Name = "Offline" })
	local offline = Instance.new("BillboardGui")
	offline.Name = "OfflineSign"
	offline.Size, offline.MaxDistance, offline.LightInfluence, offline.AlwaysOnTop, offline.Enabled = UDim2.fromScale(38, 15), 300, 0, true, false
	offline.Parent = held
	text(offline, "WHILE YOU WERE AWAY", UDim2.fromScale(1, 0.24), SNOW)
	local amount = text(offline, "", UDim2.fromScale(1, 0.5), rgb(96, 255, 80), { Position = UDim2.fromScale(0, 0.23), Name = "Amount" })
	text(offline, "Walk in to collect!", UDim2.fromScale(1, 0.22), rgb(255, 222, 70), { Position = UDim2.fromScale(0, 0.76) })
	local front = -PD / 2
	local train = (at * cf(33, 0, front - 16)).Position
	ring(folder, train, 7.5, rgb(255, 255, 255))
	local slots, level
	slots = upgrade(folder, at * cf(-27, 0, front - 4), "PenPad", "Bigger Pen")
	level = upgrade(folder, at * cf(17.5, 0, front - 4), "BagPad", "Better Bag")
	return { index = index, map = map, cf = at, folder = folder, vacant = vacant, offline = { gui = offline, amount = amount }, owner = owner, income = income, slots = slots, level = level, train = train, spawn = at * cf(0, 4, front - 26) }
end

local function cavern(map)
	local folder = Instance.new("Folder")
	folder.Name = "Cavern"
	folder.Parent = map
	local at, r = Config.Raid.Center, Config.Raid.Radius
	part(folder, v(6, r * 2, r * 2), cf(at - v(0, 3, 0)) * ang(0, 0, math.pi / 2), rgb(176, 222, 250), { Shape = Enum.PartType.Cylinder })
	part(folder, v(0.2, r * 1.5, r * 1.5), cf(at + v(0, 0.05, 0)) * ang(0, 0, math.pi / 2), rgb(120, 190, 240), { Shape = Enum.PartType.Cylinder, CanCollide = false })
	ring(folder, at, 30, rgb(120, 236, 255), rgb(120, 190, 240))
	for i = 1, 22 do
		local a = i / 22 * math.pi * 2
		local h = random:NextNumber(34, 60)
		part(folder, v(19, h, 12), cf(at) * ang(0, a, 0) * cf(0, h / 2 - 2, r + 4), if i % 2 == 0 then rgb(74, 108, 168) else rgb(92, 132, 196))
		part(folder, v(20, 4, 13), cf(at) * ang(0, a, 0) * cf(0, h - 1, r + 4), SNOW)
		for k = -1, 1 do -- icicles hanging from the snow on top
			local long = random:NextNumber(4, 11)
			local root = cf(at) * ang(0, a, 0) * cf(k * 5.6, h - 3, r - 2.6)
			part(folder, v(2.6, long, 1.4), root * cf(0, -long / 2, 0), if k == 0 then rgb(150, 232, 255) else rgb(206, 240, 255), DECOR)
			part(folder, v(1.3, long * 0.5, 0.9), root * cf(0, -long * 1.2, 0), rgb(236, 252, 255), DECOR)
		end
		if i % 2 == 0 then
			local spot = (cf(at) * ang(0, a, 0) * cf(0, 0, r - 7)).Position
			if i ~= 22 then -- the way out is there
				prop(folder, if i % 4 == 0 then "crystal" else "spire", spot, if i % 4 == 0 then 1.7 else 0.55)
			end
		end
	end
	-- Glowing runes round the ring, snow heaps, and torches of blue fire.
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2
		local spot = cf(at) * ang(0, a, 0)
		for _, s in { -1, 1 } do
			part(folder, v(0.7, 0.16, 4), spot * cf(s * 1.3, 0.16, 37) * ang(0, s * 0.6, 0), rgb(90, 236, 255), NEON)
		end
		spot *= ang(0, math.pi / 12, 0) -- keeps the way out clear
		if i % 2 == 0 then
			part(folder, v(3, 9, 3), spot * cf(0, 4.5, r - 20), rgb(58, 74, 120))
			part(folder, v(4, 1.2, 4), spot * cf(0, 9.4, r - 20), SNOW)
			for k, f in { { 2.4, 3, rgb(40, 130, 255) }, { 1.6, 4.6, rgb(90, 220, 255) }, { 0.9, 3.2, SNOW } } do
				part(folder, v(f[1], f[2], f[1]), spot * cf(0, 10 + f[2] / 2, r - 20) * ang(0, k * 0.5, 0), f[3], NEON)
			end
		else
			drift(folder, (spot * cf(0, 0, r - 10)).Position, 7)
		end
	end
	local light = part(folder, v(1, 1, 1), at + v(0, 40, 0), SNOW, { Transparency = 1, CanCollide = false })
	local glow = Instance.new("PointLight")
	glow.Range, glow.Brightness, glow.Color = 60, 2, rgb(150, 220, 255)
	glow.Parent = light
	local out = at + v(0, 0, r - 12)
	ring(folder, out, 6, rgb(255, 90, 90), rgb(120, 190, 240))
	billboard(folder, out + v(0, 9, 0), "EXIT", rgb(255, 90, 90), 9, 3.4)
	local exit = part(folder, v(1, 1, 1), out + v(0, 2, 0), SNOW, { Transparency = 1, CanCollide = false, Name = "Exit" })
	exit:SetAttribute("Radius", 6)
end

function MapBuilder.build()
	local map = Instance.new("Folder")
	map.Name = "Map"
	hub(map)
	lane(map)
	cavern(map)
	local plots = {}
	for i = 1, PLOTS do
		plots[i] = plot(map, i)
	end
	map.Parent = workspace
	return map, plots
end

return MapBuilder
