--!nonstrict
-- Everything that dresses up the lane: landmarks by the walls, clutter on the ground, shelves on the cliffs,
-- and a busy skyline. Nothing here can be touched, and each zone's lot is hidden when you are far away.
local ModelLibrary = require(game:GetService("ReplicatedStorage").Shared.ModelLibrary)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Scenery = {}
local v, rgb, cf, ang = Vector3.new, Color3.fromRGB, CFrame.new, CFrame.Angles
local random = Random.new(21)
local W, L, H = Config.Lane.HalfWidth, Config.Lane.ZoneLength, Config.Lane.WallHeight
local WHITE, WOOD, DARK, GOLD, STONE = rgb(250, 252, 255), rgb(140, 68, 34), rgb(40, 34, 48), rgb(255, 200, 40), rgb(128, 126, 146)
local BALL, ROUND = { Shape = Enum.PartType.Ball }, { Shape = Enum.PartType.Cylinder }
local GLOW = { Material = Enum.Material.Neon, MaterialVariant = "" }

local function part(parent, size, at, color, extra, more)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color = size, at, color
	p.Material, p.MaterialVariant = Enum.Material.Plastic, "Studs"
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for _, set in { extra or {}, more or {} } do
		for key, value in set do
			p[key] = value
		end
	end
	p.Parent = parent
	return p
end
local function prop(parent, id, at, scale, turn)
	local model = ModelLibrary.build(id, { scale = scale })
	model:PivotTo(at * ang(0, turn or random:NextNumber(0, 6.28), 0))
	model.Parent = parent
	return model
end
-- A flat round thing on the ground.
local function disc(parent, at, across, color, extra, tall)
	return part(parent, v(tall or 0.16, across, across), at * ang(0, 0, math.pi / 2), color, ROUND, extra)
end
local function sparks(parent, color, rate, speed, size)
	local e = Instance.new("ParticleEmitter")
	e.EmissionDirection, e.Rate, e.Lifetime, e.Speed = Enum.NormalId.Top, rate, NumberRange.new(1.5, 3), NumberRange.new(speed * 0.5, speed)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Color, e.LightEmission, e.SpreadAngle = ColorSequence.new(color), 1, Vector2.new(30, 30)
	e.Parent = parent
end

-- Landmarks. Each is built around `at`: its back is against the wall, and it looks along -Z into the lane.
local build = {}
-- Something pouring down the cliff into a pool.
local function falls(parent, at, a, b, foam, glow)
	local extra = if glow then GLOW else { Material = Enum.Material.SmoothPlastic, MaterialVariant = "" }
	part(parent, v(9, H - 2, 0.8), at * cf(0, H / 2, 7.6), a, extra)
	for i, x in { -3.2, -1, 1.6, 3.5 } do
		part(parent, v(0.9, H - 3 - i * 4, 0.5), at * cf(x, H / 2 + i * 1.6, 7.1), b, extra)
	end
	part(parent, v(12, 3, 7), at * cf(0, H + 0.2, 10), a, extra)
	for _, s in { -1, 1 } do
		part(parent, v(3.4, 6, 4.4), at * cf(s * 6, H - 1, 8.4) * ang(0, s * 0.3, 0), STONE)
		part(parent, v(3, 4, 4), at * cf(s * 6.4, 1.4, 6) * ang(0, s * 0.5, 0.1), STONE)
	end
	disc(parent, at * cf(0, 0.12, 0), 21, if glow then DARK else STONE, nil, 0.5)
	disc(parent, at * cf(0, 0.24, 0), 18, a, extra, 0.5)
	disc(parent, at * cf(0, 0.32, 0), 12, b, extra, 0.5)
	for i = 0, 8 do
		local r = i / 9 * math.pi * 2
		part(parent, v(2.4, 1.6 + i % 3 * 0.6, 2), at * cf(math.cos(r) * 10, 0.6, math.sin(r) * 10) * ang(0, -r, 0), if i % 2 == 0 then STONE else STONE:Lerp(DARK, 0.25))
	end
	for i = -1, 1 do
		part(parent, v(3.4, 3.4, 3.4), at * cf(i * 3, 0.8, 5.6), foam, BALL, extra)
	end
	local mist = part(parent, v(9, 1, 4), at * cf(0, 1.4, 5), foam, { Transparency = 1 })
	sparks(mist, foam, 9, 7, 1)
end
function build.waterfall(parent, at)
	falls(parent, at, rgb(44, 164, 255), rgb(150, 226, 255), WHITE)
	for i, p in { { -4, -3 }, { 3, -5 }, { 5, 1 } } do -- lily pads
		disc(parent, at * cf(p[1], 0.62, p[2]), 3, rgb(40, 190, 70), nil, 0.14)
		part(parent, v(0.9, 0.7, 0.9), at * cf(p[1], 1, p[2]), if i == 2 then rgb(255, 214, 60) else rgb(255, 130, 190))
	end
end
function build.icefall(parent, at)
	falls(parent, at, rgb(130, 214, 255), rgb(226, 250, 255), WHITE)
end
function build.lavafall(parent, at)
	falls(parent, at, rgb(255, 92, 10), rgb(255, 196, 40), rgb(255, 150, 30), true)
end
function build.starfall(parent, at)
	falls(parent, at, rgb(130, 40, 255), rgb(255, 130, 255), rgb(230, 170, 255), true)
end
function build.windmill(parent, at)
	for i = 0, 4 do
		part(parent, v(11 - i * 1.3, 5, 11 - i * 1.3), at * cf(0, 2.5 + i * 5, 0), if i % 2 == 0 then rgb(250, 240, 220) else rgb(232, 214, 186))
	end
	part(parent, v(8, 3, 8), at * cf(0, 26.2, 0), rgb(226, 50, 54))
	part(parent, v(5, 3, 5), at * cf(0, 29, 0), rgb(200, 34, 44))
	part(parent, v(3.4, 5.4, 0.6), at * cf(0, 2.8, -5.5), WOOD)
	for _, y in { 11, 17 } do
		part(parent, v(2.2, 2.6, 0.5), at * cf(0, y, -4.4 + (y - 11) * 0.13), rgb(90, 200, 255))
	end
	local hub = at * cf(0, 23.4, -5)
	part(parent, v(2, 2, 2.4), hub, GOLD)
	for i = 0, 3 do
		local arm = hub * ang(0, 0, i * math.pi / 2 + 0.4) * cf(0, 7, -1)
		part(parent, v(0.7, 12, 0.5), arm, WOOD)
		part(parent, v(3.2, 9.4, 0.3), arm * cf(1.5, 1, 0), if i % 2 == 0 then WHITE else rgb(255, 120, 120))
	end
end
function build.mushrooms(parent, at, a, b, glow) -- a village of them
	for i, m in { { 0, 1.5, 11, 9 }, { -7, -3, 6.4, 5 }, { 6.6, -3.4, 7.6, 6 } } do
		local stem = at * cf(m[1], 0, m[2])
		part(parent, v(m[4] * 0.5, m[3] * 0.62, m[4] * 0.5), stem * cf(0, m[3] * 0.3, 0), rgb(255, 240, 214))
		part(parent, v(m[4] * 1.15, m[3] * 0.2, m[4] * 1.15), stem * cf(0, m[3] * 0.64, 0), a or rgb(238, 44, 54))
		part(parent, v(m[4] * 0.84, m[3] * 0.18, m[4] * 0.84), stem * cf(0, m[3] * 0.82, 0), a or rgb(238, 44, 54))
		for k = 0, 3 do
			local r = k * math.pi / 2 + i
			part(parent, v(m[4] * 0.2, m[3] * 0.1, m[4] * 0.2), stem * cf(math.cos(r) * m[4] * 0.52, m[3] * 0.68, math.sin(r) * m[4] * 0.52), b or WHITE, if glow then GLOW else nil)
		end
		part(parent, v(m[4] * 0.2, m[3] * 0.24, 0.4), stem * cf(0, m[3] * 0.12, -m[4] * 0.26), WOOD)
		part(parent, v(m[4] * 0.13, m[4] * 0.13, 0.4), stem * cf(0, m[3] * 0.42, -m[4] * 0.26), rgb(255, 226, 110), GLOW)
	end
end
function build.farm(parent, at) -- hay, a fence and a flower bed
	for i, b in { { -5, 1.8, 1 }, { 0, 1.8, 2 }, { -2.6, 5.2, 1.6 } } do
		part(parent, v(4.6, 3.4, 3.4), at * cf(b[1], b[2], b[3]) * ang(0, i * 0.2, 0), rgb(246, 200, 70))
		part(parent, v(0.6, 3.6, 3.6), at * cf(b[1], b[2], b[3]) * ang(0, i * 0.2, 0), rgb(190, 110, 40))
	end
	for i = 0, 4 do
		part(parent, v(1, 5, 1), at * cf(-9 + i * 4.6, 2.5, -5), WOOD)
		if i < 4 then
			for _, y in { 1.8, 3.8 } do
				part(parent, v(4.6, 0.7, 0.5), at * cf(-6.7 + i * 4.6, y, -5), rgb(176, 92, 46))
			end
		end
	end
	for i = 0, 5 do
		prop(parent, "flowers", at * cf(-7 + i * 3, 0, -2.4), 0.9)
	end
	prop(parent, "lantern", at * cf(8, 0, 0), 1.1, 0)
end
function build.camp(parent, at, a, b) -- a striped tent and a fire
	for i = -2, 2 do
		for _, s in { -1, 1 } do
			part(parent, v(0.5, 11, 2.3), at * cf(s * 3.2, 4.3, 2 + i * 2.3) * ang(0, 0, s * 0.62), if i % 2 == 0 then a else b)
		end
	end
	part(parent, v(0.8, 9.6, 0.8), at * cf(0, 4.8, -3.6), WOOD)
	disc(parent, at * cf(-9, 0.2, -3), 5, STONE, nil, 0.5)
	for i = 0, 2 do
		part(parent, v(0.8, 0.8, 4), at * cf(-9, 0.8, -3) * ang(0.2, i * 2.1, 0), WOOD)
	end
	for i, s in { 3, 2, 1.1 } do
		part(parent, v(s, s * 1.1, s), at * cf(-9, 0.8 + i * 0.9, -3) * ang(0.6, i, 0.6), ({ rgb(255, 80, 10), rgb(255, 150, 20), rgb(255, 236, 90) })[i], GLOW)
	end
	part(parent, v(2.4, 3.4, 2.4), at * cf(7.6, 1.7, -3), rgb(190, 120, 60))
	part(parent, v(2.7, 0.5, 2.7), at * cf(7.6, 2.6, -3), DARK)
end
function build.ruins(parent, at, a, b)
	for i, c in { { -8, 13 }, { -2.6, 9 }, { 3, 16 }, { 8.6, 6 } } do
		part(parent, v(4.2, 1.4, 4.2), at * cf(c[1], 0.7, i % 2 * 2), b)
		for k = 0, math.floor(c[2] / 3) - 1 do
			part(parent, v(2.9 - k % 2 * 0.3, 3, 2.9 - k % 2 * 0.3), at * cf(c[1], 2.9 + k * 3, i % 2 * 2), if k % 2 == 0 then a else b)
		end
	end
	part(parent, v(14, 2, 3.4), at * cf(3.4, 1.4, -4) * ang(0, 0.24, 0.06), a) -- a fallen one
	part(parent, v(5, 1.6, 4.4), at * cf(3, 18.4, 2), b)
	part(parent, v(3, 3, 0.4), at * cf(-8, 8, -0.8) * ang(0, 0, math.pi / 4), GOLD)
end
function build.hoodoos(parent, at, a, b)
	for i, s in { { -7, 18, 6 }, { 1, 25, 7 }, { 8.4, 13, 5 } } do
		local n = 5
		for k = 0, n - 1 do
			local w = s[3] * ({ 1, 0.74, 0.6, 0.72, 1.05 })[k + 1]
			part(parent, v(w, s[2] / n + 0.1, w), at * cf(s[1], (k + 0.5) * s[2] / n, i % 2 * 2) * ang(0, k * 0.5 + i, 0), if k % 2 == 0 then a else b)
		end
	end
end
function build.oasis(parent, at)
	disc(parent, at * cf(0, 0.16, 0), 21, rgb(226, 168, 90), nil, 0.5)
	disc(parent, at * cf(0, 0.3, 0), 17, rgb(40, 190, 230), { Material = Enum.Material.SmoothPlastic, MaterialVariant = "" }, 0.5)
	disc(parent, at * cf(-1, 0.38, -1), 10, rgb(130, 236, 250), { Material = Enum.Material.SmoothPlastic, MaterialVariant = "" }, 0.5)
	for i, p in { { -9, 3, 1.9 }, { 9, 3, 2.2 }, { -6, 7, 2.4 } } do
		prop(parent, "palm", at * cf(p[1], 0, p[2]), p[3], i * 2)
	end
	for i = 0, 5 do
		prop(parent, "bush", at * cf(math.cos(i) * 10, 0, math.sin(i) * 8), 0.8)
	end
end
function build.igloo(parent, at)
	for ringAt, r in { { 0, 8, 4 }, { 4, 7, 3.4 }, { 7.2, 4.8, 3 } } do
		local n = 12
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2
			part(parent, v(2 * math.pi * r[2] / n + 0.3, r[3], 2.4), at * cf(0, r[1] + r[3] / 2, 2) * ang(0, a, 0) * cf(0, 0, r[2]), if (i + ringAt) % 2 == 0 then rgb(214, 238, 255) else WHITE)
		end
	end
	part(parent, v(6.4, 2.6, 6.4), at * cf(0, 10.8, 2), WHITE)
	for _, s in { -1, 1 } do
		part(parent, v(2, 6, 5), at * cf(s * 3.2, 3, -7.6), WHITE)
	end
	part(parent, v(8.4, 2, 5), at * cf(0, 6.6, -7.6), rgb(214, 238, 255))
	part(parent, v(4.6, 5.6, 0.4), at * cf(0, 2.8, -6), rgb(22, 44, 92))
	part(parent, v(1.2, 1.2, 1.2), at * cf(0, 4.8, -10.4), rgb(255, 214, 90), GLOW)
end
function build.lake(parent, at) -- a frozen one, with a fishing hole
	disc(parent, at * cf(0, 0.14, 0), 24, WHITE, nil, 0.5)
	disc(parent, at * cf(0, 0.26, 0), 20, rgb(120, 214, 255), { Material = Enum.Material.SmoothPlastic, MaterialVariant = "", Reflectance = 0.15 }, 0.5)
	for i = 0, 3 do
		part(parent, v(0.24, 0.1, 9 - i), at * cf(-3 + i * 2.4, 0.55, i) * ang(0, i * 0.9, 0), WHITE)
	end
	disc(parent, at * cf(4, 0.3, -2), 4, rgb(20, 60, 130), nil, 0.5)
	part(parent, v(3, 1, 2), at * cf(7.4, 1.6, 0), WOOD)
	part(parent, v(0.3, 7, 0.3), at * cf(5.6, 3.6, -1) * ang(0, 0, 0.5), WOOD)
	for i, s in { 4.4, 3.2, 2.2 } do
		part(parent, v(s, s, s), at * cf(-7, ({ 2, 5, 7.3 })[i], 4), WHITE, BALL)
	end
	part(parent, v(3, 0.4, 3), at * cf(-7, 8.4, 4), DARK)
	part(parent, v(1.9, 1.8, 1.9), at * cf(-7, 9.3, 4), DARK)
	part(parent, v(0.4, 0.4, 1.7), at * cf(-7, 7.3, 2.4), rgb(255, 130, 30))
end
function build.spikes(parent, at, a, b, glow) -- a cluster of pointed crystals
	for i, s in { { 0, 3, 19, 4.6, 0 }, { -5, 1, 13, 3.6, 0.3 }, { 5, 1.6, 15, 3.8, -0.26 }, { -8.6, -1, 8, 2.8, 0.55 }, { 9, -1, 9, 2.8, -0.5 }, { 2, -3, 7, 2.4, -0.1 } } do
		local stem = at * cf(s[1], 0, s[2]) * ang(0, 0, s[5]) * ang(0, math.pi / 4 + i, 0)
		part(parent, v(s[4], s[3] * 0.6, s[4]), stem * cf(0, s[3] * 0.3, 0), if i % 2 == 0 then a else b, if glow and i % 2 == 0 then GLOW else nil)
		part(parent, v(s[4] * 0.66, s[3] * 0.28, s[4] * 0.66), stem * cf(0, s[3] * 0.72, 0), b)
		part(parent, v(s[4] * 0.32, s[3] * 0.18, s[4] * 0.32), stem * cf(0, s[3] * 0.93, 0), WHITE)
	end
end
function build.gingerbread(parent, at)
	part(parent, v(13, 9, 10), at * cf(0, 4.5, 2), rgb(196, 112, 50))
	for i = 0, 5 do
		for _, s in { -1, 1 } do
			part(parent, v(2.2, 1, 12), at * cf(s * (1.2 + i * 1.25), 14.6 - i * 1.05, 2) * ang(0, 0, s * -0.7), if i % 2 == 0 then WHITE else rgb(255, 130, 180))
		end
	end
	part(parent, v(9, 5, 9.6), at * cf(0, 11, 2), rgb(182, 100, 44))
	part(parent, v(3.4, 5.6, 0.6), at * cf(0, 2.8, -3.2), rgb(120, 58, 28))
	part(parent, v(4.2, 0.9, 0.9), at * cf(0, 6, -3.3), WHITE)
	for _, s in { -1, 1 } do
		part(parent, v(2.6, 2.6, 0.5), at * cf(s * 4.2, 5, -3.2), rgb(255, 226, 120), GLOW)
		part(parent, v(3.2, 0.6, 0.8), at * cf(s * 4.2, 3.4, -3.3), WHITE)
		for k = 0, 3 do
			part(parent, v(1.2, 1.2, 1.2), at * cf(s * 6.2, 1.4 + k * 2, -3.2), ({ rgb(255, 60, 80), rgb(80, 220, 90), rgb(255, 214, 50), rgb(80, 170, 255) })[k + 1], BALL)
		end
	end
	part(parent, v(2.4, 5, 2.4), at * cf(3.6, 15.4, 4), rgb(230, 50, 70))
	part(parent, v(3, 1, 3), at * cf(3.6, 18, 4), WHITE)
end
function build.lollipops(parent, at)
	for i, l in { { -6.4, 15, 8, rgb(255, 70, 120) }, { 1, 21, 10, rgb(90, 200, 255) }, { 8, 12, 7, rgb(255, 196, 40) } } do
		part(parent, v(1, l[2], 1), at * cf(l[1], l[2] / 2, i % 2 * 2), WHITE)
		for k, r in { 1, 0.72, 0.44, 0.2 } do
			part(parent, v(1 + k * 0.3, l[3] * r, l[3] * r), at * cf(l[1], l[2], i % 2 * 2) * ang(0, math.pi / 2, 0), if k % 2 == 1 then l[4] else WHITE, ROUND)
		end
	end
	for i = 0, 5 do -- gumdrops
		part(parent, v(2.8, 2.6, 2.8), at * cf(-8 + i * 3.2, 1, -4 + i % 2 * 2), Color3.fromHSV(i / 6, 0.7, 1), BALL)
	end
end
function build.volcano(parent, at)
	local n = 6
	for i = 0, n - 1 do
		local w = 21 - i * 2.9
		part(parent, v(w, 3.6, w * 0.86), at * cf(0, 1.8 + i * 3.5, 1) * ang(0, i * 0.13, 0), if i % 2 == 0 then rgb(74, 42, 40) else rgb(56, 32, 34))
	end
	part(parent, v(5.4, 1, 4.6), at * cf(0, 21.6, 1), rgb(255, 120, 10), GLOW)
	for i, x in { -3, 0.6, 4 } do
		for k = 0, 3 do
			part(parent, v(1.5, 4.4, 1), at * cf(x * (1 + k * 0.24), 17.6 - k * 4.2 - i, -2.4 - k * 2) * ang(-0.48, 0, 0), if k % 2 == 0 then rgb(255, 84, 10) else rgb(255, 176, 30), GLOW)
		end
	end
	sparks(part(parent, v(4, 1, 4), at * cf(0, 22.5, 1), GOLD, { Transparency = 1 }), rgb(255, 130, 30), 14, 16, 1.2)
end
function build.skull(parent, at) -- a horned skull in the ash
	local bone, shade = rgb(236, 222, 196), rgb(204, 184, 156)
	part(parent, v(11, 9, 9), at * cf(0, 8, 2), bone)
	part(parent, v(8, 4.6, 7), at * cf(0, 2.6, 0.6), shade)
	for _, s in { -1, 1 } do
		part(parent, v(3, 3.2, 1), at * cf(s * 2.6, 8, -2.4), DARK)
		part(parent, v(1.4, 1.4, 1), at * cf(s * 2.6, 8, -2.7), rgb(255, 120, 10), GLOW)
		part(parent, v(6, 2.4, 2.4), at * cf(s * 7.4, 11, 2) * ang(0, 0, s * 0.35), shade)
		part(parent, v(2, 6, 2), at * cf(s * 10, 14.4, 2) * ang(0, 0, s * -0.2), bone)
	end
	part(parent, v(1.6, 2, 1), at * cf(0, 5.6, -2.4), DARK)
	for i = -2, 2 do
		part(parent, v(1.1, 2, 0.8), at * cf(i * 1.5, 3.6, -3), WHITE)
	end
end
function build.island(parent, at) -- a floating rock with a crystal on it
	local base = at * cf(0, 15, 0)
	for i, s in { 13, 10, 6.6, 3 } do
		part(parent, v(s, 3, s * 0.9), base * cf(0, -i * 2.7, 0) * ang(0, i * 0.4, 0), if i == 1 then rgb(176, 96, 255) elseif i % 2 == 0 then rgb(74, 50, 140) else rgb(92, 62, 166))
	end
	prop(parent, "starcrystal", base * cf(-1, -1.2, 1), 1.7)
	prop(parent, "mushroom", base * cf(4, -1.2, -2), 0.9)
	disc(parent, at * cf(0, 0.2, 0), 12, rgb(220, 120, 255), { Material = Enum.Material.Neon, MaterialVariant = "", Transparency = 0.5 }, 0.3)
	sparks(part(parent, v(9, 1, 9), at * cf(0, 1, 0), WHITE, { Transparency = 1 }), rgb(240, 180, 255), 8, 6, 0.6)
end
function build.planet(parent, at, a, b)
	local mid = at * cf(0, 15, 0)
	part(parent, v(11, 11, 11), mid, a or rgb(255, 150, 60), BALL)
	part(parent, v(11.4, 11.4, 4), mid * ang(0.3, 0.2, 0.2), b or rgb(255, 214, 130), BALL)
	local n = 18
	for i = 0, n - 1 do
		local r = i / n * math.pi * 2
		part(parent, v(3.3, 0.5, 1.8), mid * ang(0.42, 0, 0.3) * ang(0, r, 0) * cf(0, 0, 9), if i % 2 == 0 then rgb(255, 240, 200) else rgb(120, 230, 255), GLOW)
	end
	part(parent, v(6, 1.4, 6), at * cf(0, 0.7, 0), rgb(60, 42, 130))
	part(parent, v(2, 8, 2), at * cf(0, 5, 0), rgb(92, 62, 166))
end
function build.ring(parent, at) -- an old stone ring with a swirl of light in it
	local n = 14
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		part(parent, v(5, 3.2, 3.6), at * cf(math.cos(a) * 9.4, 10 + math.sin(a) * 9.4, 2) * ang(0, 0, a + math.pi / 2), if i % 2 == 0 then rgb(92, 84, 128) else rgb(118, 108, 160))
		if i % 2 == 0 then
			part(parent, v(1.2, 1.2, 0.6), at * cf(math.cos(a) * 9.4, 10 + math.sin(a) * 9.4, 0) * ang(0, 0, a), rgb(120, 240, 255), GLOW)
		end
	end
	for i, k in { 15, 10, 5 } do
		part(parent, v(0.3, k, k), at * cf(0, 10, 2.4 - i * 0.3) * ang(0, math.pi / 2, 0), ({ rgb(70, 40, 220), rgb(130, 80, 255), rgb(230, 190, 255) })[i], ROUND, { Material = Enum.Material.Neon, MaterialVariant = "", Transparency = 0.2 })
	end
end

Scenery.build = build

-- What goes where. `marks`: landmarks in order down each side. `low`: bigger plants by the wall. `small`: clutter.
local red, cream = rgb(226, 50, 54), rgb(255, 244, 224)
local sand, clay, ice, frost = rgb(236, 180, 104), rgb(206, 120, 60), rgb(110, 206, 255), rgb(190, 236, 255)
local KITS = {
	{
		marks = { { "windmill" }, { "waterfall" }, { "mushrooms" }, { "farm" }, { "camp", red, cream }, { "mushrooms", rgb(60, 130, 255) } },
		low = { "blossom", "tree", "bush", "tree", "blossom", "autumn" }, small = { "flowers", "bush", "rock", "flowers" }, top = { "tree", "blossom", "bush", "tree", "flowers" },
		dots = { rgb(255, 130, 180), rgb(255, 224, 70), rgb(250, 250, 255) }, shelf = { "flowers", "bush", "blossom" }, sky = "cloud",
	},
	{
		marks = { { "hoodoos", sand, clay }, { "oasis" }, { "ruins", sand, rgb(214, 150, 80) }, { "camp", rgb(40, 170, 190), cream }, { "ruins", rgb(250, 210, 140), sand }, { "hoodoos", clay, rgb(170, 84, 40) } },
		low = { "cactus", "palm", "cactus", "sandrock", "palm" }, small = { "sandrock", "cactus", "bush" }, top = { "palm", "cactus", "sandrock", "palm" },
		dots = { rgb(214, 150, 70), rgb(250, 226, 160) }, shelf = { "cactus", "sandrock" }, sky = "balloon",
	},
	{
		marks = { { "igloo" }, { "icefall" }, { "spikes", ice, frost }, { "lake" }, { "igloo" }, { "spikes", rgb(80, 150, 255), ice } },
		low = { "snowpine", "pine", "snowpine", "crystal", "snowrock" }, small = { "snowrock", "crystal", "snowrock" }, top = { "snowpine", "pine", "snowrock", "snowpine" },
		dots = { WHITE, rgb(190, 232, 255) }, shelf = { "crystal", "snowpine" }, sky = "cloud",
	},
	{
		marks = { { "gingerbread" }, { "lollipops" }, { "mushrooms", rgb(255, 110, 180), WHITE }, { "lollipops" }, { "gingerbread" }, { "camp", rgb(255, 90, 150), WHITE } },
		low = { "blossom", "snowpine", "blossom", "pine" }, small = { "flowers", "crystal", "flowers" }, top = { "blossom", "snowpine", "blossom" },
		dots = { rgb(255, 60, 110), rgb(90, 220, 255), rgb(255, 220, 70), WHITE }, shelf = { "blossom", "flowers" }, sky = "balloon",
	},
	{
		marks = { { "volcano" }, { "lavafall" }, { "skull" }, { "spikes", rgb(64, 42, 50), rgb(255, 106, 24) }, { "ruins", rgb(104, 72, 68), rgb(78, 50, 50) }, { "lavafall" } },
		low = { "deadtree", "embercrystal", "ashrock", "deadtree", "embercrystal" }, small = { "ashrock", "embercrystal", "ashrock" }, top = { "deadtree", "embercrystal", "ashrock" },
		dots = { rgb(255, 120, 20), rgb(36, 24, 26) }, shelf = { "embercrystal", "ashrock" },
	},
	{
		marks = { { "planet" }, { "starfall" }, { "ring" }, { "island" }, { "spikes", rgb(200, 90, 255), rgb(120, 70, 230), true }, { "planet", rgb(90, 210, 255), rgb(190, 250, 255) } },
		low = { "starcrystal", "mushroom", "crystal", "starcrystal", "mushroom" }, small = { "starcrystal", "mushroom", "crystal" }, top = { "starcrystal", "mushroom", "crystal" },
		dots = { rgb(255, 150, 255), rgb(140, 220, 255) }, shelf = { "starcrystal", "mushroom" }, sky = "isle",
	},
}

-- Dresses one zone. `extra` is the folder that is put away when nobody is near.
function Scenery.dress(extra, n, z1, looks)
	local kit = KITS[n]
	local glowing = n >= 5
	for _, side in { -1, 1 } do
		local function against(z, out) -- by the wall, looking across the lane
			return CFrame.lookAt(v(side * (W - out), 0, z), v(0, 0, z))
		end
		-- Three landmarks a side, in the gaps between the burrows, with planting between them.
		for k = 0, 2 do
			local mark = kit.marks[(k * 2 + (if side == 1 then 1 else 0)) % #kit.marks + 1]
			build[mark[1]](extra, against(z1 - 25 - k * 50, 9.5), mark[2], mark[3], mark[4])
		end
		for k = 0, 24 do
			local z = z1 - 3 - k * 6
			local near = math.abs((z1 - z - 25) % 50)
			if (near > 12 and near < 20) or (near > 30 and near < 38) then
				prop(extra, kit.low[(k + side + 1) % #kit.low + 1], against(z, random:NextNumber(5, 9)), random:NextNumber(1.3, 2))
				prop(extra, kit.small[k % #kit.small + 1], against(z + random:NextNumber(-4, 4), random:NextNumber(12, 17)), random:NextNumber(0.7, 1.1))
			end
		end
		-- Shelves sticking out of the cliff, with something growing on each and strands hanging under it.
		for k = 0, 4 do
			local look = looks[if k < 2.5 then 1 else 2]
			local wide, y = random:NextNumber(8, 13), 15 + (k * 7 + side * 3) % 15
			local at = CFrame.lookAt(v(side * W, 0, z1 - 12 - k * 30), v(0, 0, z1 - 12 - k * 30))
			part(extra, v(wide, 2, 6), at * cf(0, y, -2), look.top)
			part(extra, v(wide * 0.8, 2.4, 4.4), at * cf(0, y - 2, -1.4), look.wall2)
			for i = -1, 1 do
				part(extra, v(1.6, 3 + (i + k) % 3 * 2, 0.8), at * cf(i * wide * 0.32, y - 2 - (i + k) % 3, -4.9), look.top2)
			end
			prop(extra, kit.shelf[k % #kit.shelf + 1], at * cf(-wide * 0.2, y + 1, -2), 0.95)
			prop(extra, kit.small[(k + 1) % #kit.small + 1], at * cf(wide * 0.28, y + 1, -2.4), 0.6)
		end
		-- Lamps stuck to the wall.
		for k = 0, 3 do
			local at = CFrame.lookAt(v(side * W, 9, z1 - 37 - k * 31), v(0, 9, z1 - 37 - k * 31))
			part(extra, v(0.8, 0.8, 2.6), at * cf(0, 1.4, -1.2), DARK)
			part(extra, v(1.8, 2.4, 1.8), at * cf(0, 0, -2.4), if n == 3 or n == 6 then rgb(150, 236, 255) else rgb(255, 210, 100), GLOW)
			part(extra, v(2.3, 0.6, 2.3), at * cf(0, 1.4, -2.4), DARK)
			part(extra, v(2.3, 0.6, 2.3), at * cf(0, -1.4, -2.4), DARK)
		end
		-- The skyline: a full row of planting on the edge and a second one behind it.
		for k = 0, 9 do
			prop(extra, kit.top[(k + side + 1) % #kit.top + 1], cf(side * (W + random:NextNumber(4, 8)), H + 1.4, z1 - 7 - k * 15), random:NextNumber(1, 1.7))
			if k % 2 == 0 then
				prop(extra, kit.top[(k + 2) % #kit.top + 1], cf(side * (W + random:NextNumber(18, 30)), H + 1.4, z1 - 14 - k * 15), random:NextNumber(1.7, 2.5))
			end
		end
		if kit.sky then
			local up = cf(side * random:NextNumber(70, 100), H + random:NextNumber(44, 64), z1 - (if side == 1 then 45 else 105))
			prop(extra, kit.sky, up, if kit.sky == "cloud" then 1.3 elseif kit.sky == "isle" then 1 else 1.9)
		end
	end
	-- Flecks all over the floor: petals, pebbles, snow, embers or stardust.
	for k = 1, 34 do
		local color = kit.dots[k % #kit.dots + 1]
		local s = random:NextNumber(0.5, 1.3)
		part(extra, v(s, 0.14, s), cf(random:NextNumber(-W + 8, W - 8), 0.12, z1 - random:NextNumber(4, L - 4)) * ang(0, k, 0), color, if glowing and k % 2 == 1 then GLOW else nil)
	end
	-- Blades of grass, cracks or ripples in the floor's own colours.
	for k = 1, 22 do
		local z = random:NextNumber(4, L - 4)
		local look = looks[if z < L / 2 then 1 else 2]
		local at = cf(random:NextNumber(-W + 12, W - 12), 0, z1 - z)
		for i = -1, 1 do
			part(extra, v(0.45, 1.5 + i % 2 * 0.6, 0.45), at * cf(i * 0.6, 0.7, (i % 2) * 0.4) * ang(0, 0, i * -0.3), if n == 5 then rgb(44, 28, 28) else look.top)
		end
	end
	-- Lights strung from wall to wall where the zone begins.
	local bulbs = if n == 5 then { rgb(255, 110, 20), rgb(255, 200, 50) } elseif n == 6 then { rgb(255, 130, 255), rgb(120, 220, 255) } else { rgb(255, 60, 60), rgb(70, 240, 90), rgb(70, 170, 255), rgb(255, 214, 50), rgb(255, 100, 230) }
	for s = 0, 1 do
		local z, last = z1 - 50 - s * 50, nil
		for i = 0, 16 do
			local t = i / 16
			local spot = v(-W + t * W * 2, H - 10 - math.sin(t * math.pi) * 9, z)
			if last then
				part(extra, v(0.16, 0.16, (spot - last).Magnitude), CFrame.lookAt((spot + last) / 2, spot), DARK)
				if i < 16 then
					part(extra, v(1, 1.3, 1), cf(spot - v(0, 0.8, 0)), bulbs[i % #bulbs + 1], GLOW)
				end
			end
			last = spot
		end
	end
end

return Scenery
