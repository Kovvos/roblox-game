--!strict
-- Sculpted props for the island. Same idea as Creatures: soft shapes that melt into smooth meshes.
local Creatures = require(script.Parent.Creatures)

local v, rgb = Vector3.new, Color3.fromRGB
type Shape = Creatures.Shape

local Scenery = {}
Scenery.Ids = {} :: { string }
Scenery.Names = {} :: { [string]: string }
local makers: { [string]: (any) -> () } = {}
local looksFor: { [string]: { [string]: any } } = {}
local cache: { [string]: any } = {}

local function define(id: string, looks: { [string]: any }, maker: (any) -> ())
	table.insert(Scenery.Ids, id)
	Scenery.Names[id] = id
	looksFor[id] = looks
	makers[id] = maker
end

local function pen(shapes: { Shape }): any
	local p = {}
	function p.ball(group: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, turn: CFrame?)
		table.insert(shapes, { group = group, kind = "ball", size = v(sx, sy, sz), cf = CFrame.new(x, y, z) * (turn or CFrame.identity) })
	end
	function p.box(group: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, turn: CFrame?)
		table.insert(shapes, { group = group, kind = "box", size = v(sx, sy, sz), cf = CFrame.new(x, y, z) * (turn or CFrame.identity) })
	end
	function p.cone(group: string, a: Vector3, b: Vector3, r0: number, r1: number)
		local up = if math.abs((b - a).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
		table.insert(shapes, { group = group, kind = "cone", size = v(r0, r1, (b - a).Magnitude), cf = CFrame.lookAt(a, b, up) })
	end
	-- A cone with a flat base, for pines, hills and floating rock.
	function p.taper(group: string, a: Vector3, b: Vector3, r0: number, r1: number)
		p.cone(group, a, b, r0, r1)
		shapes[#shapes].kind = "taper"
	end
	return p
end

local BARK = rgb(134, 88, 60)

local function leafy(id: string, leaf: Color3, light: Color3)
	define(id, { bark = BARK, leaf = leaf, light = light }, function(p)
		p.cone("bark", v(0, 0, 0), v(0.3, 4.2, 0), 1, 0.62)
		p.cone("bark", v(0.2, 3.2, 0), v(2, 5.6, 0.4), 0.5, 0.3)
		p.cone("bark", v(0, 3.4, 0), v(-1.8, 5.8, -0.3), 0.48, 0.28)
		p.ball("leaf", 0, 7.2, 0, 7, 5.6, 6.6)
		p.ball("leaf", 2.7, 6.4, 0.9, 4.6, 3.9, 4.4)
		p.ball("leaf", -2.7, 6.5, -0.6, 4.8, 4, 4.6)
		p.ball("leaf", 0.4, 6.4, -2.4, 4.4, 3.6, 4)
		p.ball("light", 0.3, 9.2, 0.2, 4.6, 3.1, 4.3)
		p.ball("light", -2.4, 7.9, -1.2, 2.8, 2, 2.7)
	end)
end
leafy("tree", rgb(72, 172, 82), rgb(130, 214, 96))
leafy("blossom", rgb(250, 146, 184), rgb(255, 200, 220))
leafy("autumn", rgb(240, 134, 58), rgb(255, 192, 82))

local function pine(id: string, leaf: Color3, light: Color3)
	define(id, { bark = BARK, leaf = leaf, light = light }, function(p)
		p.cone("bark", v(0, 0, 0), v(0, 3.4, 0), 0.8, 0.6)
		for i = 0, 3 do
			local r, y = 3.5 - i * 0.78, 2.3 + i * 2.1
			p.taper("leaf", v(0, y, 0), v(0, y + 3.3, 0), r, 0.35)
			p.taper("light", v(0, y + 1.7, 0), v(0, y + 3.5, 0), r * 0.62, 0.3)
		end
	end)
end
pine("pine", rgb(44, 132, 92), rgb(76, 168, 108))
pine("snowpine", rgb(66, 138, 150), rgb(240, 250, 255))

define("palm", { bark = rgb(186, 134, 88), leaf = rgb(92, 186, 92), nut = rgb(120, 76, 52) }, function(p)
	local pts = { v(0, 0, 0), v(0.4, 2.6, 0), v(1.1, 5, 0), v(2.2, 7.4, 0) }
	for i = 1, 3 do
		p.cone("bark", pts[i], pts[i + 1], 0.85 - i * 0.12, 0.75 - i * 0.12)
	end
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local o = v(2.2, 7.5, 0)
		local mid = o + v(math.cos(a) * 2, 0.75, math.sin(a) * 2)
		p.cone("leaf", o, mid, 0.35, 0.58)
		p.cone("leaf", mid, o + v(math.cos(a) * 3.9, -1, math.sin(a) * 3.9), 0.58, 0.08)
	end
	for i = 1, 3 do
		p.ball("nut", 2.2 + math.cos(i * 2.1) * 0.55, 7, math.sin(i * 2.1) * 0.55, 0.8, 0.85, 0.8)
	end
end)

define("cactus", { green = rgb(82, 170, 104), rib = rgb(128, 206, 124), bloom = rgb(255, 112, 152) }, function(p)
	p.cone("green", v(0, 0, 0), v(0, 6.2, 0), 1.15, 0.95)
	for s = -1, 1, 2 do
		p.cone("green", v(0, 2.4 + s * 0.5, 0), v(s * 2.3, 2.7 + s * 0.5, 0), 0.65, 0.7)
		p.cone("green", v(s * 2.3, 2.7 + s * 0.5, 0), v(s * 2.4, 5 + s * 0.5, 0), 0.7, 0.55)
	end
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		p.cone("rib", v(math.cos(a) * 1.02, 0.4, math.sin(a) * 1.02), v(math.cos(a) * 0.86, 6, math.sin(a) * 0.86), 0.17, 0.15)
	end
	p.ball("bloom", 0, 7.2, 0, 1.3, 0.8, 1.3)
end)

define("deadtree", { bark = rgb(74, 58, 64), ember = { rgb(255, 128, 48) } }, function(p)
	p.cone("bark", v(0, 0, 0), v(0.5, 4, 0.2), 1, 0.55)
	p.cone("bark", v(0.5, 4, 0.2), v(-0.5, 7.4, 0), 0.55, 0.15)
	p.cone("bark", v(0.4, 3.2, 0.2), v(3, 5.8, 0.6), 0.42, 0.1)
	p.cone("bark", v(0.4, 4.4, 0.2), v(-2.7, 6, -0.6), 0.4, 0.09)
	p.cone("bark", v(1.9, 4.7, 0.4), v(2, 6.7, 0.9), 0.22, 0.06)
	for i = 1, 5 do
		p.ball("ember", math.sin(i * 2) * 0.7, 0.8 + i * 0.6, math.cos(i * 2) * 0.72, 0.42, 0.75, 0.42)
	end
end)

define("mushroom", { stem = rgb(255, 240, 214), cap = rgb(232, 72, 84), dot = rgb(255, 250, 240), under = rgb(246, 206, 180) }, function(p)
	p.cone("stem", v(0, 0, 0), v(0.2, 3.4, 0), 1.05, 0.72)
	p.ball("cap", 0.2, 4.1, 0, 5.8, 3.3, 5.8)
	p.ball("under", 0.2, 3.35, 0, 4.9, 0.9, 4.9)
	for i = 1, 8 do
		local a, r = i * 2.4, 0.7 + (i % 3) * 0.75
		p.ball("dot", 0.2 + math.cos(a) * r, 4.1 + 1.62 * math.sqrt(math.max(0, 1 - (r / 2.9) ^ 2)), math.sin(a) * r, 0.95, 0.42, 0.95)
	end
end)

local function crystals(id: string, color: Color3, glow: Color3)
	define(id, { gem = color, core = { glow }, stone = rgb(98, 92, 120) }, function(p)
		p.ball("stone", 0, 0.2, 0, 5, 1.5, 4.6)
		for i, c: { number } in { { 0, 0, 7, 0.95 }, { 1.4, 0.5, 4.8, 0.7 }, { -1.4, 0.3, 5.2, 0.72 }, { 0.4, -1.4, 3.9, 0.6 }, { -0.7, 1.4, 3.6, 0.55 } } do
			local lean = v(c[1] * 0.62, c[3], c[2] * 0.62)
			local at = v(c[1], 0.2, c[2])
			p.cone(if i % 2 == 1 then "gem" else "core", at, at + lean * 0.72, c[4], c[4] * 0.92)
			p.cone(if i % 2 == 1 then "gem" else "core", at + lean * 0.72, at + lean, c[4] * 0.92, 0.06)
		end
	end)
end
crystals("crystal", rgb(128, 208, 255), rgb(190, 240, 255))
crystals("starcrystal", rgb(164, 104, 255), rgb(255, 160, 236))
crystals("embercrystal", rgb(214, 62, 48), rgb(255, 160, 60))

local function rocks(id: string, stone: Color3, top: Color3)
	define(id, { stone = stone, top = top }, function(p)
		p.ball("stone", 0, 1.3, 0, 5.4, 3.9, 4.6, CFrame.Angles(0, 0.4, 0.15))
		p.ball("stone", 2.3, 0.8, 0.9, 3.2, 2.5, 3)
		p.ball("stone", -2.1, 0.7, -0.9, 3, 2.2, 2.7)
		p.ball("top", -0.1, 2.85, 0, 3.8, 1.05, 3.2, CFrame.Angles(0, 0.4, 0.15))
	end)
end
rocks("rock", rgb(150, 156, 174), rgb(116, 200, 96))
rocks("sandrock", rgb(212, 128, 82), rgb(244, 184, 122))
rocks("snowrock", rgb(118, 150, 192), rgb(246, 252, 255))
rocks("ashrock", rgb(72, 58, 66), rgb(104, 88, 96))

define("bush", { leaf = rgb(84, 184, 88), light = rgb(140, 220, 104), berry = rgb(255, 98, 116) }, function(p)
	p.ball("leaf", 0, 1, 0, 3.6, 2.6, 3.2)
	p.ball("leaf", 1.5, 0.8, 0.3, 2.4, 1.9, 2.3)
	p.ball("leaf", -1.4, 0.8, -0.2, 2.5, 2, 2.4)
	p.ball("light", 0, 1.8, 0, 2.3, 1.3, 2.1)
	for i = 1, 6 do
		p.ball("berry", math.cos(i * 2.4) * 1.45, 1.2 + (i % 3) * 0.3, math.sin(i * 2.4) * 1.3, 0.42, 0.42, 0.42)
	end
end)

define("flowers", { stem = rgb(72, 160, 76), a = rgb(255, 122, 160), b = rgb(255, 214, 84), c = rgb(150, 136, 255), eye = rgb(255, 250, 230) }, function(p)
	for i = 1, 7 do
		local x, z, h = math.cos(i * 2.4) * (0.5 + i * 0.2), math.sin(i * 2.4) * (0.5 + i * 0.2), 1 + (i % 3) * 0.35
		local g = ({ "a", "b", "c" })[i % 3 + 1]
		p.cone("stem", v(x, 0, z), v(x * 1.08, h, z * 1.08), 0.1, 0.08)
		p.ball(g, x * 1.08, h + 0.1, z * 1.08, 1, 0.34, 1)
		p.ball("eye", x * 1.08, h + 0.26, z * 1.08, 0.36, 0.24, 0.36)
	end
end)

define("cloud", { puff = rgb(255, 255, 255) }, function(p)
	for _, c in { { 0, 0, 0, 14, 8 }, { 7, -0.6, 1, 10, 6 }, { -7, -0.8, -1, 11, 6 }, { 3, 2.6, -1, 9, 6.5 }, { -3, 2, 1.4, 9, 6 }, { 12, -1.4, 0, 6, 3.8 }, { -12.4, -1.6, 0, 6, 3.6 } } do
		p.ball("puff", c[1], c[2], c[3], c[4], c[5], c[4] * 0.75)
	end
end)

define("isle", { grass = rgb(124, 212, 92), dirt = rgb(174, 118, 76), stone = rgb(140, 128, 146), water = rgb(150, 224, 255), leaf = rgb(72, 172, 82), bark = BARK }, function(p)
	p.ball("grass", 0, 0, 0, 24, 4.4, 20)
	p.ball("grass", 6, 0.4, 3, 13, 4, 12)
	p.taper("dirt", v(0, -1.2, 0), v(0.6, -8, 0), 9, 3.6)
	p.taper("dirt", v(6, -1, 3), v(5, -5.4, 2.4), 4.6, 1.8)
	p.taper("stone", v(0.4, -6.4, 0), v(1, -13.5, 0.4), 4.2, 0.4)
	p.taper("stone", v(-5, -2.5, -2), v(-4.4, -7.8, -1.6), 2.6, 0.3)
	p.cone("water", v(-9.4, 1.9, 2), v(-11.4, 0.6, 2), 1.3, 1.3)
	p.cone("water", v(-11.4, 0.6, 2), v(-11.8, -24, 2), 1.3, 0.7)
	p.cone("bark", v(3, 1.8, -1), v(3.3, 6, -1), 0.9, 0.6)
	p.ball("leaf", 3.2, 8.2, -1, 7.4, 5.8, 7)
	p.ball("leaf", 5.8, 7.2, 0, 4.6, 3.8, 4.4)
end)

define("mesa", { a = rgb(222, 128, 78), b = rgb(246, 176, 112), c = rgb(188, 92, 62) }, function(p)
	for i, layer: { any } in { { "c", 0, 30, 7 }, { "a", 6, 27, 6 }, { "b", 11.4, 25.5, 3.4 }, { "a", 15.4, 23, 6 }, { "c", 20.6, 21.6, 3.4 }, { "b", 24, 20.5, 4.4 } } do
		p.box(layer[1], math.sin(i * 1.7), layer[2] + layer[4] / 2, math.cos(i * 2.1), layer[3], layer[4] + 0.6, layer[3] * 0.78, CFrame.Angles(0, i * 0.13, 0))
	end
end)

define("arch", { a = rgb(226, 134, 82), b = rgb(248, 182, 118) }, function(p)
	local last: Vector3? = nil
	for i = 0, 8 do
		local t = i / 8 * math.pi
		local at = v(math.cos(t) * 12, math.sin(t) * 15, math.sin(i) * 0.6)
		if last then
			p.cone(if i % 2 == 0 then "a" else "b", last, at, 3.6 - math.sin(t) * 0.8, 3.6 - math.sin(t) * 0.8)
		end
		last = at
	end
	p.ball("a", 12.5, 1, 0, 11, 7, 10)
	p.ball("a", -12.5, 1, 0, 10, 6, 10)
end)

define("spire", { ice = rgb(150, 212, 250), pale = rgb(224, 246, 255), glow = { rgb(170, 236, 255) } }, function(p)
	for i, c in { { 0, 0, 34, 5 }, { 6.5, 2, 24, 3.7 }, { -6.5, 1, 27, 3.9 }, { 2.5, -5, 18, 3.1 }, { -3.5, 5.5, 15, 2.8 }, { 10.5, -1.5, 12, 2.5 }, { -10.5, -1, 13, 2.5 } } do
		local g = if i % 3 == 0 then "glow" elseif i % 2 == 0 then "pale" else "ice"
		p.cone(g, v(c[1], -1, c[2]), v(c[1] * 1.14, c[3] * 0.62, c[2] * 1.14), c[4], c[4] * 0.74)
		p.cone(g, v(c[1] * 1.14, c[3] * 0.62, c[2] * 1.14), v(c[1] * 1.22, c[3], c[2] * 1.22), c[4] * 0.74, 0.12)
	end
end)

define("volcano", { rock = rgb(84, 64, 72), dark = rgb(56, 42, 52), lava = { rgb(255, 122, 36) }, hot = { rgb(255, 208, 84) }, smoke = rgb(150, 138, 150) }, function(p)
	p.taper("dark", v(0, 0, 0), v(0, 14, 0), 27, 17)
	p.taper("rock", v(0, 12, 0), v(0, 30, 0), 18, 8.6)
	p.ball("lava", 0, 29.8, 0, 15.5, 3, 15.5)
	p.ball("hot", 0, 30.8, 0, 10, 2, 10)
	for i = 1, 3 do
		local a = -1.57 + (i - 2) * 0.75
		local d = v(math.cos(a), 0, math.sin(a))
		p.cone("lava", d * 7.6 + v(0, 30, 0), d * 17 + v(0, 14, 0), 1.7, 2.1)
		p.cone("lava", d * 17 + v(0, 14, 0), d * 27.5 + v(0, 0.6, 0), 2.1, 3.1)
	end
	p.ball("smoke", 2, 40, 0, 11, 8, 10)
	p.ball("smoke", 6, 49, 1, 15, 10, 13)
	p.ball("smoke", 11, 60, 2, 20, 12, 17)
end)

define("bigtree", { bark = rgb(146, 98, 66), leaf = rgb(78, 180, 86), light = rgb(146, 224, 104), door = rgb(96, 62, 46), window = { rgb(255, 226, 130) }, wood = rgb(214, 158, 102) }, function(p)
	p.cone("bark", v(0, 0, 0), v(0, 26, 0), 7, 4.4)
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2 + 0.5
		p.cone("bark", v(math.cos(a) * 3, 3, math.sin(a) * 3), v(math.cos(a) * 11.5, 0, math.sin(a) * 11.5), 2.9, 0.9)
	end
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		p.cone("bark", v(0, 22, 0), v(math.cos(a) * 13, 32, math.sin(a) * 13), 2.6, 1.3)
		p.ball("leaf", math.cos(a) * 14, 36, math.sin(a) * 14, 22, 15, 21)
	end
	p.ball("leaf", 0, 42, 0, 30, 20, 29)
	p.ball("light", 0, 50, 0, 20, 10, 19)
	p.ball("light", -10, 43, -9, 12, 7, 12)
	p.ball("door", 0, 3.6, -6.5, 4.6, 7.4, 1.6)
	p.ball("window", 3.1, 11, -5.2, 2.2, 2.6, 1)
	p.ball("window", -2.8, 15, -4.9, 2, 2.4, 1)
	p.box("wood", 0, 19, 0, 17, 0.9, 17)
end)

define("balloon", { red = rgb(255, 98, 92), cream = rgb(255, 244, 220), basket = rgb(176, 118, 72), rope = rgb(110, 78, 62) }, function(p)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		p.ball(if i % 2 == 0 then "red" else "cream", math.cos(a) * 2.6, 13, math.sin(a) * 2.6, 6.4, 13, 6.4, CFrame.Angles(0, -a, 0))
	end
	p.cone("basket", v(0, 1, 0), v(0, 3, 0), 1.5, 1.8)
	for s = -1, 1, 2 do
		p.cone("rope", v(s * 1.4, 3, 0), v(s * 2.4, 7.4, 0), 0.12, 0.12)
		p.cone("rope", v(0, 3, s * 1.4), v(0, 7.4, s * 2.4), 0.12, 0.12)
	end
end)

define("ribs", { bone = rgb(250, 236, 206) }, function(p)
	for i = 0, 4 do
		local h = 9 - math.abs(i - 2) * 1.5
		for s = -1, 1, 2 do
			p.cone("bone", v(s * 0.6, 0.6, i * 4.4 - 8.8), v(s * h * 0.62, h * 0.55, i * 4.4 - 8.6), 0.85, 0.75)
			p.cone("bone", v(s * h * 0.62, h * 0.55, i * 4.4 - 8.6), v(s * h * 0.25, h * 1.12, i * 4.4 - 8), 0.75, 0.2)
		end
		p.ball("bone", 0, 0.6, i * 4.4 - 8.8, 2.2, 1.8, 3.4)
	end
	p.ball("bone", 0, 2.3, -15.4, 6, 5.2, 7.4)
	p.cone("bone", v(0, 1.6, -17.4), v(0, 1.1, -22), 2.4, 1.3)
end)

define("lantern", { post = rgb(74, 58, 76), glass = { rgb(255, 226, 140) }, cap = rgb(255, 196, 82) }, function(p)
	p.cone("post", v(0, 0, 0), v(0, 1, 0), 0.95, 0.5)
	p.cone("post", v(0, 0.8, 0), v(0, 8, 0), 0.38, 0.3)
	p.cone("post", v(0, 8, 0), v(1.7, 8.7, 0), 0.26, 0.22)
	p.ball("glass", 1.8, 7.2, 0, 1.6, 2, 1.6)
	p.ball("cap", 1.8, 8.3, 0, 1.9, 0.7, 1.9)
end)

function Scenery.get(id: string): any
	local spec = cache[id]
	if not spec then
		local shapes: { Shape } = {}
		makers[id](pen(shapes))
		local looks: { [string]: Creatures.Look } = {}
		for name, value in looksFor[id] do
			looks[name] = if typeof(value) == "Color3" then { color = value, glow = false } else { color = value[1], glow = true }
		end
		spec = { id = id, name = id, shapes = shapes, looks = looks, height = 0, hard = id == "mesa" }
		cache[id] = spec
	end
	return spec
end

return Scenery
