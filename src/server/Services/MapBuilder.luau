--!nonstrict
-- Builds the whole world: the boxing lane, the hub, one plot per player, the shops and the Frost Cavern.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Gloves = require(Shared.Gloves)
local Rules = require(Shared.Rules)
local ModelLibrary = require(Shared.ModelLibrary)
local Art = require(Shared.Art)

local MapBuilder = {}
local v, rgb, cf, ang = Vector3.new, Color3.fromRGB, CFrame.new, CFrame.Angles
local random = Random.new(7)
local W, L, H = Config.Lane.HalfWidth, Config.Lane.ZoneLength, Config.Lane.WallHeight
-- The pens stand in one row along the back wall, straight across from the boxing lane.
-- The hub is as wide as that row, with a pen for everyone the server can hold.
local PLOTS = math.clamp(game:GetService("Players").MaxPlayers or 4, Config.MaxPlayers, 8)
Config.Hub.HalfWidth = math.ceil(PLOTS / 2) * 92
Config.Hub.Portal = Vector3.new(Config.Hub.HalfWidth - 14, 0, 54)
local HW, HL = Config.Hub.HalfWidth, Config.Hub.Length
local BOARD = rgb(38, 96, 196)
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

-- A glowing circle on the floor.
local function ring(parent, at, radius, color, floor)
	local n = 24
	for i = 1, n do
		local a = i / n * math.pi * 2
		part(parent, v(2 * math.pi * radius / n + 0.12, 0.22, 0.42), cf(at) * ang(0, a, 0) * cf(0, 0.14, radius), color:Lerp(SNOW, 0.35), NEON)
	end
	-- The light fades toward the middle in soft steps.
	for i, k in { 1, 0.93, 0.85, 0.75 } do
		part(parent, v(0.05, radius * 2 * k, radius * 2 * k), cf(at + v(0, 0.08 + i * 0.012, 0)) * ang(0, 0, math.pi / 2), if i == 4 then floor or Config.Zones[1].floor else color, { Shape = Enum.PartType.Cylinder, Transparency = if i == 4 then 0.62 else 0.8, Material = Enum.Material.SmoothPlastic, MaterialVariant = "", CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	end
	local motes = part(parent, v(radius * 1.6, 0.2, radius * 1.6), at + v(0, 0.4, 0), color, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.EmissionDirection = Enum.NormalId.Top
	sparkle.Rate, sparkle.Lifetime, sparkle.Speed = radius, NumberRange.new(1.2, 2.2), NumberRange.new(1.5, 4)
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Color, sparkle.LightEmission = ColorSequence.new(color:Lerp(SNOW, 0.5)), 1
	sparkle.Parent = motes
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, radius * 2.2, 1.4
	light.Shadows = false
	light.Parent = motes
end
MapBuilder.ring = ring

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
local function cliff(parent, at, length, look, snowy)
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
	local n = math.max(1, math.floor(length / 9 + 0.5))
	local step = length / n
	-- Land carries on behind the edge, so the world never looks sliced off.
	part(parent, v(length + 24, 4, 150), at * cf(0, H - 1 - random:NextNumber(0, 0.7), 84), look.top, { CanQuery = false, CastShadow = false })
	for i = 0, n - 1 do
		local drop = 12 + ({ 0, 9, 4, 20, 13, 2, 26, 8 })[(i + random:NextInteger(0, 2)) % 8 + 1] + random:NextNumber(0, 4)
		local x = -length / 2 + (i + 0.5) * step
		part(parent, v(step, drop, 13.5), at * cf(x, H + 1.5 - drop / 2, 5.6), if i % 2 == 0 then look.top else look.top2, { CanQuery = false })
		if snowy then
			local cap = random:NextNumber(2, 6)
			part(parent, v(step + 0.05, cap, 14.3), at * cf(x, H + 2.2 - cap / 2, 5.5), SNOW, DECOR)
		end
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

local PROPS = {
	{ low = { "blossom", "tree", "bush", "flowers", "snowpine" }, high = { "tree", "blossom", "snowpine" } },
	{ low = { "cactus", "palm", "sandrock", "ribs" }, high = { "palm", "cactus" } },
	{ low = { "snowpine", "crystal", "snowrock", "pine" }, high = { "snowpine", "spire" } },
	{ low = { "cane", "gift", "snowpine", "blossom" }, high = { "blossom", "cane" } },
	{ low = { "embercrystal", "deadtree", "ashrock" }, high = { "deadtree", "embercrystal" } },
	{ low = { "starcrystal", "crystal", "mushroom" }, high = { "starcrystal", "autumn" } },
}
local GIFTS = { { rgb(236, 50, 70), GOLD }, { rgb(60, 170, 250), SNOW }, { rgb(50, 200, 90), RED }, { rgb(170, 80, 240), GOLD } }

local function scatter(parent, id, at)
	if id == "cane" then
		cane(parent, cf(at) * ang(0, random:NextNumber(0, 6), 0), 15)
	elseif id == "gift" then
		local look = GIFTS[random:NextInteger(1, #GIFTS)]
		gift(parent, cf(at) * ang(0, random:NextNumber(0, 6), 0), random:NextNumber(4, 8), look[1], look[2])
	else
		prop(parent, id, at, if id == "spire" then 0.95 elseif id == "ribs" then 0.9 else random:NextNumber(1.2, 1.9))
	end
end

-- A stone arch in the colours of the zone behind it, covering the seam where two zones meet.
local function gate(parent, z, zone)
	for _, s in { -1, 1 } do
		part(parent, v(9, 50, 9), v(s * (W - 2.5), 25, z), zone.wall)
		part(parent, v(11, 4, 11), v(s * (W - 2.5), 2, z), zone.wall2)
		part(parent, v(11, 4, 11), v(s * (W - 2.5), 50, z), zone.top)
		part(parent, v(1, 34, 1.2), v(s * (W - 2.5), 25, z + 4.6), zone.top, NEON)
		for i = 0, 2 do -- banners of the zone's grass hanging from the corners
			part(parent, v(5, 15 - i * 4, 2), v(s * (W - 9 - i * 5), 53 - (15 - i * 4) / 2, z), if i % 2 == 0 then zone.top else zone.top2, DECOR)
		end
	end
	part(parent, v(W * 2 - 2, 6, 8), v(0, 55, z), zone.wall)
	part(parent, v(W * 2, 3, 10), v(0, 59, z), zone.top)
	part(parent, v(W * 2 - 16, 0.8, 1), v(0, 52.4, z + 4), zone.top, NEON)
end

-- The way in: a raised boxing ring with corner posts, ropes and a big sign.
local function entrance(parent)
	local corners = { { RED, -1, 1 }, { rgb(40, 110, 255), 1, 1 }, { SNOW, -1, -1 }, { SNOW, 1, -1 } }
	local x, z0, z1 = W - 2, 1.2, 15.6
	for _, c in corners do
		local at = v(c[2] * x, 0, if c[3] == 1 then z1 else z0)
		part(parent, v(2.6, 15, 2.6), at + v(0, 7.5, 0), c[1])
		part(parent, v(3.4, 1.2, 3.4), at + v(0, 15.4, 0), GOLD)
		for _, y in { 4.5, 8.3, 12.1 } do -- turnbuckle pads
			part(parent, v(3.3, 1.9, 3.3), at + v(0, y, 0), if c[1] == SNOW then RED else SNOW)
		end
	end
	for _, s in { -1, 1 } do -- ropes down both sides, and a short way across the front
		for i, y in { 4.5, 8.3, 12.1 } do
			local color = ({ RED, SNOW, rgb(40, 110, 255) })[i]
			part(parent, v(0.55, 0.55, z1 - z0), v(s * x, y, (z0 + z1) / 2), color, DECOR)
			part(parent, v(13, 0.55, 0.55), v(s * (x - 6.5), y, z1), color, DECOR)
		end
		part(parent, v(1.8, 11, 1.8), v(s * (x - 13), 7, z1), GOLD)
		part(parent, v(3, 46, 3), v(s * (x + 0.5), 23, z1 + 3.2), rgb(70, 78, 104))
		for k = 1, 4 do
			part(parent, v(3.4, 0.7, 3.4), v(s * (x + 0.5), k * 10, z1 + 3.2), GOLD, DECOR)
		end
		-- Spotlights on the crossbar.
		for k = 0, 2 do
			local lamp = part(parent, v(4, 4, 5), cf(s * (16 + k * 13), 42.5, z1 + 3.2) * ang(-0.75, 0, 0), rgb(50, 54, 74))
			part(parent, v(3.2, 3.2, 0.4), lamp.CFrame * cf(0, 0, -2.6), rgb(255, 244, 190), NEON)
			part(parent, v(0.1, 26, 4), lamp.CFrame * cf(0, 0, -18) * ang(math.pi / 2, 0, 0), rgb(255, 246, 200), { Material = Enum.Material.Neon, MaterialVariant = "", Transparency = 0.96, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
		end
	end
	part(parent, v(W * 2, 3, 3), v(0, 45, z1 + 3.2), rgb(70, 78, 104))
	part(parent, v(W * 2 - 4, 0.7, 3.4), v(0, 46.8, z1 + 3.2), GOLD, NEON)
	part(parent, v(64, 15, 1.6), v(0, 47, z1 + 4.8), GOLD)
	-- The night shutter: eleven slats that each device rolls down and up (see the client's Night controller).
	local shutter = Instance.new("Folder")
	shutter.Name = "Shutter"
	for i = 0, 10 do
		local slat = part(shutter, v(x * 2 - 2, 4, 1.2), v(0, 2 + i * 4, z1 + 3.2), if i == 0 then GOLD elseif i % 2 == 0 then rgb(84, 104, 168) else rgb(104, 126, 196), { Name = `Slat{i}`, CanCollide = false, Transparency = 1 })
		slat:SetAttribute("Row", i)
	end
	shutter.Parent = parent
	local face = part(parent, v(61, 12.4, 1), v(0, 47, z1 + 5.6), RED)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence = Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud, 20, 0
	gui.Parent = face
	face.Name = "ZoneSign"
	gui.Name = "Gui"
	text(gui, "PUNCH ZONE", UDim2.fromScale(0.94, 0.8), SNOW, { Position = UDim2.fromScale(0.03, 0.1), Name = "Words" })
	for _, s in { -1, 1 } do
		local glove = Gloves.build(if s < 0 then 3 else 5, 4.6)
		glove:PivotTo(cf(s * 39, 47, z1 + 6) * ang(0, s * math.pi / 2, 0))
		glove.Parent = parent
	end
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
		ground(home, -W, W, z0, z1, zone.floor, zone.floor2)
		for _, side in { -1, 1 } do
			local face = CFrame.lookAt(v(side * W, 0, (z0 + z1) / 2), v(0, 0, (z0 + z1) / 2))
			cliff(home, face, L, zone, n == 1 or n == 3)
			for k = 0, 1 do
				burrow(extra, face * cf(-L / 4 + k * L / 2 + 6, 0, 0), if n >= 5 then zone.top2 else rgb(140, 220, 255))
			end
			for k = 1, 5 do
				local list = PROPS[n].low
				scatter(extra, list[(k + side) % #list + 1], v(side * random:NextNumber(38, 47), 0, z1 - (k - 0.5) * L / 5 + random:NextNumber(-7, 7)))
			end
			for k = 1, 2 do
				local list = PROPS[n].high
				scatter(extra, list[k % #list + 1], v(side * (W + 6), H + 2, z1 - (k - 0.4) * L / 2))
			end
		end
		if n == 5 then
			for k = 1, 5 do
				part(home, v(random:NextNumber(4, 9), 0.12, random:NextNumber(4, 9)), cf(random:NextNumber(-30, 30), 0.06, z1 - k * 26) * ang(0, k, 0), rgb(255, 116, 24), NEON)
			end
		elseif n <= 4 and n ~= 2 then
			for k = 1, 5 do
				drift(extra, v((k % 2 * 2 - 1) * random:NextNumber(44, 52), 0.3, z1 - k * 27), random:NextNumber(7, 12))
			end
		end
		-- The bright line you cross into the next zone.
		part(home, v(W * 2, 0.5, 0.9), v(0, 0.3, z1), rgb(255, 255, 255), NEON)
		if n > 1 then
			gate(home, z1, zone)
			local label = billboard(home, v(0, 47, z1 + 4), zone.name, zone.top, 60, 9)
			label.Name = "ZoneName"
			label.Parent.MaxDistance = 420
			label.Size = UDim2.fromScale(1, 0.62)
			text(label.Parent, `{Format.number(zone.need)} POWER`, UDim2.fromScale(1, 0.36), SNOW, { Position = UDim2.fromScale(0, 0.64), Name = "Need" })
		end
	end
	-- The far end: mountains, and a sealed gate to whatever comes next.
	local last = Config.Zones[#Config.Zones]
	local finish = -#Config.Zones * L
	cliff(folder, CFrame.lookAt(v(0, 0, finish), v(0, 0, 0)), W * 2, last, false)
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
	for _, s in { -1, 1 } do
		for _, z in { -3.5, 3.5 } do
			part(parent, v(1, 11, 1), at * cf(s * 6.5, 5.5, z), WOOD)
		end
	end
	part(parent, v(15, 3.6, 2), at * cf(0, 1.8, -3.5), WOOD)
	part(parent, v(16, 0.7, 3), at * cf(0, 3.9, -3.6), rgb(206, 120, 66))
	part(parent, v(13, 8, 0.6), at * cf(0, 6, 3.7), rgb(104, 50, 30))
	for i = 0, 7 do
		local color = if i % 2 == 0 then stripe else SNOW
		part(parent, v(2.2, 0.6, 11), at * cf(-7.7 + i * 2.2, 12, 0) * ang(-0.22, 0, 0), color)
		part(parent, v(2.2, 1.5, 0.5), at * cf(-7.7 + i * 2.2, 10.2, -5.35), color)
	end
	for i = 0, 5 do
		part(parent, v(3.1, random:NextNumber(0.9, 1.7), 11.4), at * cf(-7.6 + i * 3.05, 12.9, 0.2) * ang(-0.22, 0, 0), SNOW, DECOR)
	end
	lights(parent, (at * cf(-8.6, 10.9, -5.9)).Position, (at * cf(8.6, 10.9, -5.9)).Position, 9, 0.5)
	billboard(parent, (at * cf(0, 18, 0)).Position, words, stripe, 20, 4.6)
	goods(at * cf(0, 4.3, -3.6))
end

local function station(folder, at, radius, color, panel)
	ring(folder, at, radius, color)
	local pad = part(folder, v(1, 1, 1), at + v(0, 1, 0), color, { Transparency = 1, CanCollide = false, CanQuery = false, Name = panel })
	pad:SetAttribute("Panel", panel)
	pad:SetAttribute("Radius", radius)
end

local function board(parent, at, name, title, color)
	part(parent, v(38, 28, 1.6), at, WOOD)
	local face = part(parent, v(35, 25, 0.6), at * cf(0, 0, -0.8), BOARD, { Name = name })
	for i = 0, 5 do
		part(parent, v(6.7, random:NextNumber(1.4, 3), 2.6), at * cf(-16.2 + i * 6.5, 14, 0), SNOW, DECOR)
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

local function portal(parent, at, words, stone, glow)
	for i = 0, 10 do
		local a = i / 10 * math.pi
		local out = at * cf(math.cos(a) * 13.5, 4 + math.sin(a) * 15, 0) * ang(0, 0, a)
		part(parent, v(6 + (i % 2) * 1.5, 5.4, 7), out, stone)
		if i % 2 == 0 then
			prop(parent, "crystal", (out * cf(2.8, 0, -1.5)).Position, 1.15)
		end
		part(parent, v(1, 4.9, 1), at * cf(math.cos(a) * 9.9, 4 + math.sin(a) * 11.4, -3.2) * ang(0, 0, a), glow, NEON)
	end
	for _, s in { -1, 1 } do
		part(parent, v(7, 7, 7), at * cf(s * 13.6, 2, 0), stone)
	end
	part(parent, v(20, 18, 0.5), at * cf(0, 8, 1.5), glow, { Name = "Veil", Material = Enum.Material.Neon, Transparency = 0.35, CanCollide = false, CastShadow = false })
	part(parent, v(22, 6.4, 1.2), at * cf(0, 24.5, -3.4), WOOD)
	local face = part(parent, v(20.6, 5, 0.4), at * cf(0, 24.5, -4), BOARD, { Name = "PortalSign" })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.Parent = face
	text(gui, words, UDim2.fromScale(1, 0.5), rgb(150, 230, 255))
	text(gui, "OPENS SOON", UDim2.fromScale(1, 0.46), GOLD, { Position = UDim2.fromScale(0, 0.5), Name = "Status" })
end

local function champion(parent, at)
	-- A gold trophy glove on a podium: the rebirth statue.
	part(parent, v(16, 2, 16), at * cf(0, 1, 0), rgb(70, 44, 170))
	part(parent, v(13, 2, 13), at * cf(0, 3, 0), rgb(88, 40, 190))
	part(parent, v(13.4, 0.5, 13.4), at * cf(0, 3.9, 0), GOLD, NEON)
	part(parent, v(6, 7, 6), at * cf(0, 7, 0), rgb(70, 44, 170))
	for _, s in { -1, 1 } do
		part(parent, v(0.6, 7, 6.4), at * cf(s * 2.4, 7, 0), GOLD)
	end
	local trophy = Gloves.build(7, 4.2)
	trophy:PivotTo(at * cf(0, 20.5, 0) * ang(math.pi / 2, 0, 0))
	trophy.Name = "Trophy"
	trophy.Parent = parent
end

local function hub(map)
	local folder = Instance.new("Folder")
	folder.Name = "Hub"
	folder.Parent = map
	local look = Config.Zones[1]
	ground(folder, -HW, HW, 0, HL, look.floor, look.floor2)
	for _, side in { -1, 1 } do
		cliff(folder, CFrame.lookAt(v(side * HW, 0, HL / 2), v(0, 0, HL / 2)), HL, look, true)
		cliff(folder, CFrame.lookAt(v(side * (HW + W + 0.7) / 2, 0, 0.7), v(side * (HW + W + 0.7) / 2, 0, 10)), HW - W - 0.7, look, true) -- a hair clear of the lane wall, so the two never flicker
		for k = 0, 5 do
			prop(folder, if k % 2 == 0 then "snowpine" else "tree", v(side * (HW + 6), H + 2, 20 + k * (HL - 40) / 5), 2)
		end
	end
	cliff(folder, CFrame.lookAt(v(0, 0, HL), v(0, 0, 0)), HW * 2, look, true)
	-- Flowers and bushes along the walls and fences, clear of every path and ring. You walk straight through them.
	local front = HL - PD - 4
	local beds = { v(-1.5, 0, front + 6), v(93, 0, front - 1), v(-93, 0, front - 1), v(180, 0, front - 8), v(-180, 0, front - 8), v(-180, 0, 96), v(180, 0, 92), v(-60, 0, 6), v(-120, 0, 5), v(-140, 0, 6), v(-172, 0, 8), v(62, 0, 6), v(176, 0, 10), v(-181, 0, 72), v(181, 0, 78) }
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
	local cols = 14
	local w = W * 2 / cols
	for i = 0, cols - 1 do
		for j = 0, 1 do
			part(folder, v(w, 0.5, 7.5), v(-W + (i + 0.5) * w, 0.05, 4.2 + j * 7.5), if (i + j) % 2 == 0 then rgb(255, 176, 24) else rgb(255, 138, 14))
		end
	end
	part(folder, v(W * 2, 0.7, 0.9), v(0, 0.3, 15.8), rgb(255, 255, 255), NEON)
	entrance(folder)
	scaled(folder, cf(-92, 0, 36), 1.25, "Tree", function(group)
		bigTree(group, Vector3.zero)
	end)
	local stations = Instance.new("Folder")
	stations.Name = "Stations"
	stations.Parent = map
	local function shop(at, words, stripe, goods, keeper, panel)
		scaled(folder, at, 2.3, words, function(group)
			stall(group, CFrame.identity, words, stripe, function(counter)
				goods(group, counter)
			end)
			-- The shopkeeper stands behind the counter.
			local size = ModelLibrary.bounds(keeper)
			local animal = ModelLibrary.build(keeper, { scale = 9.4 / size.Y })
			animal:PivotTo(cf(0, 0.6, 0.2))
			animal.Name = "Keeper"
			animal.Parent = group
			-- Marks where it stands, so each device can bring it to life.
			local spot = part(group, v(1, 9.4, 1), v(0, 5.3, 0.2), SNOW, { Transparency = 1, CanCollide = false, CanQuery = false, Name = "KeeperSpot" })
			spot:SetAttribute("Animal", keeper)
		end)
		station(stations, (at * cf(0, 0, -25)).Position, 14, stripe, panel)
	end
	shop(cf(-(HW - 36), 0, 34) * ang(0, -math.pi / 2, 0), "SELL", RED, function(group, at)
		for i = -1, 1 do
			part(group, v(3, 0.6, 1.7), at * cf(i * 3.8, 0.3, 0), rgb(60, 190, 80))
			part(group, v(0.7, 0.7, 1.8), at * cf(i * 3.8, 0.3, 0), rgb(255, 246, 210))
		end
	end, "z3r3", "Sell")
	shop(cf(-(HW - 36), 0, 92) * ang(0, -math.pi / 2, 0), "GLOVE SHOP", rgb(50, 170, 255), function(group, at)
		for i, tier in { 3, 5, 9 } do
			local glove = Gloves.build(tier, 0.9)
			glove:PivotTo(at * cf((i - 2) * 4.2, 1.1, 0) * ang(0.2, 0.5, 0))
			glove.Parent = group
		end
	end, "z1r3", "Gloves")
	scaled(folder, cf(90, 0, 30), 2, "Champion", function(group)
		champion(group, CFrame.identity)
		billboard(group, v(0, 33, 0), "REBIRTH", GOLD, 18, 4.4)
	end)
	station(stations, v(90, 0, 64), 14, rgb(255, 214, 40), "Rebirth")
	scaled(folder, cf(-68, 0, 26) * ang(0, math.pi, 0), 1.1, "Snowman", function(group)
		snowman(group, CFrame.identity)
	end)
	-- The egg stand, which opens the shop.
	local nest = v(146, 0, 30)
	part(folder, v(2, 30, 30), cf(nest + v(0, 1, 0)) * ang(0, 0, math.pi / 2), rgb(44, 110, 230), { Shape = Enum.PartType.Cylinder })
	part(folder, v(1.2, 25, 25), cf(nest + v(0, 2.4, 0)) * ang(0, 0, math.pi / 2), SNOW, { Shape = Enum.PartType.Cylinder })
	part(folder, v(0.5, 31.5, 31.5), cf(nest + v(0, 1.9, 0)) * ang(0, 0, math.pi / 2), GOLD, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, MaterialVariant = "", CanCollide = false })
	local egg = ModelLibrary.build("egg", { scale = 10.5 })
	egg.Name = "StandEgg"
	egg:PivotTo(cf(nest + v(0, 3, 0)))
	egg.Parent = folder
	billboard(folder, nest + v(0, 38, 0), "HATCH EGGS", rgb(140, 226, 255), 26, 5)
	station(stations, nest + v(0, 0, 33), 14, rgb(90, 190, 255), "Shop")
	scaled(folder, cf(Config.Hub.Portal + v(8, 0, 0)) * ang(0, math.pi / 2, 0), 2, "Portal", function(group)
		portal(group, CFrame.identity, "FROST CAVERN", rgb(62, 60, 92), rgb(150, 90, 255))
	end)
	local boards = Instance.new("Folder")
	boards.Name = "Leaderboards"
	boards.Parent = map
	scaled(boards, CFrame.lookAt(v(-138, 34, 4), v(-138, 34, 40)), 0.95, "EarnedBoard", function(group)
		board(group, CFrame.identity, "Earned", "TOP CASH", rgb(90, 255, 100))
	end)
	scaled(boards, CFrame.lookAt(v(138, 34, 4), v(138, 34, 40)), 0.95, "RarestBoard", function(group)
		board(group, CFrame.identity, "Rarest", "RAREST CATCH", rgb(255, 120, 246))
	end)
	for i = 1, 16 do
		drift(folder, v((i % 2 * 2 - 1) * random:NextNumber(70, HW - 12), 0.2, random:NextNumber(4, 10)), random:NextNumber(8, 15))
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
	-- The first two are in the middle, the rest fill outward.
	local side = if index % 2 == 1 then -1 else 1
	local at = cf(side * (46 + (index - 1) // 2 * 92), 0, HL - PD / 2 - 1)
	local folder = Instance.new("Folder")
	folder.Name = `Plot{index}` -- PlotService puts it in the world when somebody moves in
	-- The fence is always there, so the row of pens looks complete. Extra pens on big servers appear when needed.
	local yard = Instance.new("Folder")
	yard.Name = `Fence{index}`
	yard.Parent = if index <= Config.MaxPlayers then map else folder
	local rope, band = rgb(176, 74, 34), rgb(92, 34, 20)
	local upright = ang(0, 0, math.pi / 2)
	local function fence(a, b, joined) -- joined: another fence already has the first post
		local d = b - a
		local n = math.max(1, math.floor(d.Magnitude / 11 + 0.5))
		for i = 0, n do
			local p = a + d * (i / n)
			if i > 0 or not joined then
				part(yard, v(8.4, 2.3, 2.3), at * cf(p + v(0, 4.2, 0)) * upright, WOOD, { Shape = Enum.PartType.Cylinder })
				for _, y in { 5.6 } do
					part(yard, v(0.6, 2.6, 2.6), at * cf(p + v(0, y, 0)) * upright, band, { Shape = Enum.PartType.Cylinder, CanCollide = false })
				end
				part(yard, v(1.1, 2.7, 2.7), at * cf(p + v(0, 8.7, 0)) * upright, SNOW, { Shape = Enum.PartType.Cylinder, CanCollide = false })
			end
			if i < n then
				local q = a + d * ((i + 1) / n)
				for _, y in { 2.9, 6 } do -- two ropes that sag between the posts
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
	-- The owner's name floats over the pen.
	local post = part(folder, v(1, 1, 1), at * cf(0, 58, 10), SNOW, { Transparency = 1, CanCollide = false, CanQuery = false })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(46, 11)
	gui.MaxDistance = 420
	gui.LightInfluence = 0
	gui.Parent = post
	local owner = text(gui, "", UDim2.fromScale(1, 0.6), SNOW)
	local income = text(gui, "", UDim2.fromScale(1, 0.4), rgb(110, 255, 90), { Position = UDim2.fromScale(0, 0.6) })
	local front = -PD / 2
	local train = (at * cf(33, 0, front - 16)).Position
	ring(folder, train, 7.5, rgb(255, 255, 255))
	local slots, level
	slots = upgrade(folder, at * cf(-27, 0, front - 4), "PenPad", "Bigger Pen")
	level = upgrade(folder, at * cf(17.5, 0, front - 4), "BagPad", "Better Bag")
	return { index = index, map = map, cf = at, folder = folder, owner = owner, income = income, slots = slots, level = level, train = train, spawn = at * cf(0, 4, front - 26) }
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
