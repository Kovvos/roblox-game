--!strict
-- Sculpts every animal and monster from soft shapes. Feet sit at y = 0 and faces look toward -Z.
-- tools/sculpt.py melts the same shapes into smooth meshes; until those are uploaded, the game
-- builds the animals directly from these shapes.

export type Shape = {
	group: string, -- shapes in one group share a colour and melt together
	kind: string, -- "ball" or "cone"
	size: Vector3, -- ball: full size. cone: start radius, end radius, length
	cf: CFrame, -- ball: centre. cone: start, pointing along -Z
}
export type Look = { color: Color3, glow: boolean }
export type Spec = { id: string, name: string, shapes: { Shape }, looks: { [string]: Look }, height: number }

local v, rgb = Vector3.new, Color3.fromRGB
local rad = math.rad
local WHITE, DARK = rgb(255, 252, 246), rgb(38, 30, 44)

local Sculpt: any = {}
Sculpt.__index = Sculpt

local PINK_CHEEK = rgb(255, 150, 160)
local function new(colors: { [string]: any }): any
	local looks: { [string]: Look } = {
		eye = { color = WHITE, glow = false }, pupil = { color = DARK, glow = false }, shine = { color = WHITE, glow = true }, tooth = { color = WHITE, glow = false }, dark = { color = DARK, glow = false },
	}
	for name, value in colors do
		if typeof(value) == "Color3" then
			looks[name] = { color = value, glow = false }
		else
			looks[name] = { color = value[1], glow = true }
		end
	end
	looks.nose = looks.nose or { color = rgb(44, 32, 44), glow = false }
	looks.cheek = looks.cheek or { color = PINK_CHEEK, glow = false }
	looks.tongue = { color = rgb(255, 120, 140), glow = false }
	looks.whisker = { color = if looks.body.color.R + looks.body.color.G + looks.body.color.B > 1.9 then rgb(90, 80, 100) else WHITE, glow = false }
	looks.tuft = looks.tuft or { color = looks.body.color:Lerp(WHITE, 0.45), glow = false }
	looks.lid = looks.lid or { color = looks.body.color:Lerp(DARK, 0.28), glow = false }
	looks.iris = looks.iris or { color = rgb(120, 70, 40), glow = false }
	return setmetatable({ shapes = {}, looks = looks, tag = "", joints = {} }, Sculpt)
end

-- Shapes drawn inside belong to a moving part that turns around the joint.
function Sculpt.limb(self: any, tag: string, joint: Vector3, draw: () -> ())
	local before = self.tag
	self.tag = tag
	self.joints[tag] = joint
	draw()
	self.tag = before
end

function Sculpt.ball(self: any, group: string, at: Vector3, size: Vector3, turn: CFrame?)
	table.insert(self.shapes, { tag = self.tag, group = group, kind = "ball", size = size, cf = CFrame.new(at) * (turn or CFrame.identity) })
end

function Sculpt.cone(self: any, group: string, from: Vector3, to: Vector3, r0: number, r1: number)
	local length = (to - from).Magnitude
	if length > 0.01 then
		local up = if math.abs((to - from).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
		table.insert(self.shapes, { tag = self.tag, group = group, kind = "cone", size = v(r0, r1, length), cf = CFrame.lookAt(from, to, up) })
	end
end

-- A tapering tube through a list of points: tails, necks, horns, tendrils.
function Sculpt.tube(self: any, group: string, points: { Vector3 }, r0: number, r1: number)
	for i = 1, #points - 1 do
		local a, b = (i - 1) / (#points - 1), i / (#points - 1)
		self:cone(group, points[i], points[i + 1], r0 + (r1 - r0) * a, r0 + (r1 - r0) * b)
	end
end

function Sculpt.both(self: any, draw: (side: number) -> ())
	draw(-1)
	draw(1)
end

function Sculpt.eyes(self: any, at: Vector3, r: number, mood: string?)
	self:both(function(s: number)
		local c = v(at.X * s, at.Y, at.Z)
		if mood == "glow" then
			self:ball("dark", c + v(0, 0, r * 0.12), v(r * 2.3, r * 1.75, r * 0.9), CFrame.Angles(0, s * -0.35, s * 0.35))
			self:ball("glow", c, v(r * 1.8, r * 1.15, r * 0.95), CFrame.Angles(0, s * -0.35, s * 0.35))
			return
		end
		local turn = CFrame.Angles(0, s * -0.3, 0)
		self:ball("eye", c, v(r * 1.8, r * 2.1, r), turn)
		self:ball("iris", c + v(s * -0.04 * r, -r * 0.04, -r * 0.2), v(r * 1.45, r * 1.75, r * 0.84), turn)
		self:ball("pupil", c + v(s * -0.06 * r, 0, -r * 0.38), v(r * (if mood == "fierce" then 0.62 else 0.95), r * 1.3, r * 0.66), turn)
		self:ball("shine", c + v(-r * 0.25, r * 0.42, -r * 0.64), v(r * 0.46, r * 0.46, r * 0.25))
		self:ball("shine", c + v(r * 0.24, -r * 0.4, -r * 0.62), v(r * 0.24, r * 0.24, r * 0.2))
		if mood == "fierce" then
			self:cone("lid", c + v(s * r * 1.15, r * 1.2, -r * 0.1), c + v(s * -r * 0.9, r * 0.5, -r * 0.4), r * 0.42, r * 0.3)
		else
			self:cone("lid", c + v(s * r * 0.95, r * 0.86, -r * 0.05), c + v(s * -r * 0.7, r * 0.84, -r * 0.22), r * 0.2, r * 0.16)
		end
	end)
end

-- Paired horns. style: "ram", "antler", "bull", "spike", "back"
function Sculpt.horns(self: any, at: Vector3, len: number, style: string, group: string?)
	local g = group or "horn"
	self:both(function(s: number)
		local o = v(at.X * s, at.Y, at.Z)
		local function p(x: number, y: number, z: number): Vector3
			return o + v(x * s, y, z) * len
		end
		if style == "ram" then
			self:tube(g, { o, p(0.35, 0.3, 0.2), p(0.7, 0.15, 0.4), p(0.8, -0.25, 0.3), p(0.7, -0.45, -0.05) }, len * 0.24, len * 0.07)
		elseif style == "antler" then
			self:tube(g, { o, p(0.25, 0.5, 0.1), p(0.6, 0.9, 0.1), p(0.65, 1.4, -0.05) }, len * 0.1, len * 0.05)
			self:cone(g, p(0.3, 0.55, 0.1), p(0.1, 0.95, -0.25), len * 0.07, len * 0.03)
			self:cone(g, p(0.55, 0.85, 0.1), p(1, 1.15, 0.1), len * 0.07, len * 0.03)
		elseif style == "bull" then
			self:tube(g, { o, p(0.5, 0.05, 0), p(0.85, 0.35, -0.1), p(0.85, 0.8, -0.2) }, len * 0.17, len * 0.03)
		elseif style == "back" then
			self:tube(g, { o, p(0.15, 0.35, 0.4), p(0.3, 0.5, 0.9), p(0.4, 0.85, 1.25) }, len * 0.17, len * 0.03)
		else
			self:tube(g, { o, p(0.12, 0.5, 0.05), p(0.3, 1, 0.25) }, len * 0.17, len * 0.02)
		end
	end)
end

-- Layered feather or membrane wings.
function Sculpt.wings(self: any, at: Vector3, span: number, style: string, group: string?)
	local g = group or "wing"
	self:both(function(s: number)
		local o = v(at.X * s, at.Y, at.Z)
		local function p(x: number, y: number, z: number): Vector3
			return o + v(x * s, y, z) * span
		end
		local before = self.tag
		self.tag = if s < 0 then "WL" else "WR"
		self.joints[self.tag] = o
		self.joints[self.tag .. "t"] = p(0.42, 0.48, 0.12)
		if style == "bat" then
			self:tube("horn", { o, p(0.3, 0.55, 0.1), p(0.95, 0.8, 0.25) }, span * 0.07, span * 0.035)
			for i = 0, 4 do
				local t = i / 4
				local tip = p(0.98 - t * 0.55, 0.72 - t * 0.85, 0.45 + t * 0.1)
				self:cone(g, p(0.32 - t * 0.16, 0.52 - t * 0.4, 0.14), tip, span * 0.09, span * 0.05)
				self:cone(g, p(0.62 - t * 0.4, 0.62 - t * 0.6, 0.2), tip, span * 0.1, span * 0.045)
			end
		else
			self:tube(g, { o, p(0.3, 0.42, 0.08), p(0.72, 0.6, 0.2) }, span * 0.11, span * 0.08)
			for i = 0, 5 do
				local t = i / 5
				self.tag = if i < 3 then (if s < 0 then "WLt" else "WRt") else (if s < 0 then "WL" else "WR")
				self:cone(if i % 2 == 0 then g else "wing2", p(0.72 - t * 0.58, 0.58 - t * 0.32, 0.18), p(1.18 - t * 0.72, 0.42 - t * 0.72, 0.42), span * 0.1, span * 0.05)
			end
		end
		self.tag = before
	end)
end

-- Four-legged animals: the workhorse. o holds the differences.
-- Faces --------------------------------------------------------------------
-- Every family has its own muzzle, nose and mouth. All of them get the head's centre and radius,
-- put the lower jaw on joint J so it can open, and return where fangs hang from.
local FACES: { [string]: (any, Vector3, number, any) -> Vector3 } = {}

local function jaw(b: any, head: Vector3, R: number, back: Vector3, tip: Vector3, wide: number, thick: number, group: string?)
	b.tag = "J"
	b.joints.J = head + v(0, back.Y - 0.05, back.Z * 0.4) * R
	b:cone("dark", head + (back + v(0, 0.04, 0)) * R, head + (tip + v(0, 0.04, 0.06)) * R, wide * 0.8 * R, thick * 0.9 * R)
	b:cone(group or "belly", head + (back - v(0, 0.06, 0)) * R, head + (tip - v(0, 0.04, 0)) * R, wide * R, thick * R)
	b.tag = "H"
end
local function grin(b: any, head: Vector3, R: number, points: { Vector3 }, thick: number?)
	for i = 1, #points - 1 do
		b:cone("dark", head + points[i] * R, head + points[i + 1] * R, (thick or 0.045) * R, (thick or 0.045) * R)
	end
end
local function nostrils(b: any, head: Vector3, R: number, at: Vector3, size: number)
	b:both(function(s: number)
		b:ball("dark", head + v(at.X * s, at.Y, at.Z) * R, v(size, size * 0.8, size * 0.6) * R)
	end)
end
local function whiskers(b: any, head: Vector3, R: number, at: Vector3, long: number)
	b:both(function(s: number)
		for i = -1, 1 do
			b:cone("whisker", head + v(at.X * s, at.Y + i * 0.05, at.Z) * R, head + v((at.X + long) * s, at.Y + i * 0.2 + 0.03, at.Z + 0.12) * R, 0.026 * R, 0.01 * R)
		end
	end)
end

function FACES.dog(b, head, R, o) -- a long, narrowing muzzle
	local len = o.muzzle or 0.6
	b:cone("body", head + v(0, -0.02, -0.55) * R, head + v(0, -0.14, -(0.72 + len)) * R, 0.36 * R, 0.17 * R)
	b:cone("belly", head + v(0, -0.26, -0.55) * R, head + v(0, -0.26, -(0.78 + len)) * R, 0.42 * R, 0.2 * R)
	b:ball("nose", head + v(0, -0.08, -(0.94 + len)) * R, v(0.3, 0.23, 0.24) * R)
	grin(b, head, R, { v(-0.34, -0.36, -0.9), v(-0.16, -0.46, -(0.76 + len)), v(0, -0.4, -(0.96 + len)), v(0.16, -0.46, -(0.76 + len)), v(0.34, -0.36, -0.9) }, 0.035)
	jaw(b, head, R, v(0, -0.5, -0.5), v(0, -0.5, -(0.62 + len)), 0.27, 0.12)
	return v(0.17, -0.42, -(0.72 + len))
end
function FACES.pup(b, head, R, o) -- short and soft, with its tongue out
	b:ball("belly", head + v(0, -0.28, -0.84) * R, v(0.86, 0.6, 0.66) * R)
	b:ball("nose", head + v(0, -0.1, -1.14) * R, v(0.34, 0.26, 0.2) * R)
	grin(b, head, R, { v(-0.3, -0.36, -1.02), v(-0.14, -0.48, -1.1), v(0, -0.38, -1.17), v(0.14, -0.48, -1.1), v(0.3, -0.36, -1.02) })
	jaw(b, head, R, v(0, -0.54, -0.5), v(0, -0.56, -0.86), 0.28, 0.2)
	b.tag = "J"
	b:ball("tongue", head + v(0.08, -0.66, -1.1) * R, v(0.24, 0.42, 0.1) * R, CFrame.Angles(0.25, 0, 0.1))
	b.tag = "H"
	return v(0.2, -0.45, -1.05)
end
function FACES.cat(b, head, R, o) -- two whisker pads and a tiny nose
	b:both(function(s: number)
		b:ball("belly", head + v(s * 0.17, -0.3, -0.92) * R, v(0.42, 0.34, 0.34) * R)
	end)
	b:cone("nose", head + v(0, -0.14, -1.04) * R, head + v(0, -0.26, -1.1) * R, 0.11 * R, 0.03 * R)
	grin(b, head, R, { v(-0.28, -0.36, -1.03), v(-0.15, -0.45, -1.08), v(0, -0.3, -1.11), v(0.15, -0.45, -1.08), v(0.28, -0.36, -1.03) }, 0.032)
	whiskers(b, head, R, v(0.3, -0.27, -0.98), 0.75)
	jaw(b, head, R, v(0, -0.46, -0.55), v(0, -0.5, -0.86), 0.2, 0.14)
	return v(0.15, -0.42, -1.02)
end
function FACES.panther(b, head, R, o) -- a big cat: a flat bridge and heavy pads
	b:cone("body", head + v(0, 0.12, -0.6) * R, head + v(0, -0.08, -1.12) * R, 0.3 * R, 0.2 * R)
	b:both(function(s: number)
		b:ball("belly", head + v(s * 0.2, -0.32, -1.06) * R, v(0.5, 0.42, 0.52) * R)
	end)
	b:ball("nose", head + v(0, -0.1, -1.32) * R, v(0.34, 0.18, 0.16) * R)
	grin(b, head, R, { v(-0.36, -0.4, -1.12), v(-0.18, -0.52, -1.24), v(0, -0.2, -1.36), v(0.18, -0.52, -1.24), v(0.36, -0.4, -1.12) }, 0.035)
	whiskers(b, head, R, v(0.38, -0.3, -1.08), 0.6)
	jaw(b, head, R, v(0, -0.52, -0.55), v(0, -0.58, -1.04), 0.28, 0.2)
	if o.mane then
		b.tag = "J"
		b:cone("mane2", head + v(0, -0.68, -0.98) * R, head + v(0, -1.15, -0.95) * R, 0.2 * R, 0.03 * R)
		b.tag = "H"
	end
	return v(0.2, -0.48, -1.18)
end
function FACES.bunny(b, head, R, o) -- puffy cheeks, a pink button nose and buck teeth
	b:both(function(s: number)
		b:ball("belly", head + v(s * 0.2, -0.33, -0.84) * R, v(0.46, 0.4, 0.36) * R)
		b:ball("tooth", head + v(s * 0.065, -0.54, -0.98) * R, v(0.13, 0.26, 0.08) * R)
	end)
	b:ball("nose", head + v(0, -0.17, -1.02) * R, v(0.22, 0.15, 0.14) * R)
	grin(b, head, R, { v(-0.16, -0.4, -1.01), v(0, -0.3, -1.05), v(0.16, -0.4, -1.01) }, 0.028)
	jaw(b, head, R, v(0, -0.56, -0.5), v(0, -0.62, -0.76), 0.2, 0.15)
	return v(0.1, -0.5, -0.95)
end
function FACES.mouse(b, head, R, o) -- a little pointed snout
	b:cone("belly", head + v(0, -0.22, -0.6) * R, head + v(0, -0.2, -1.22) * R, 0.44 * R, 0.13 * R)
	b:ball("nose", head + v(0, -0.17, -1.36) * R, v(0.25, 0.22, 0.22) * R)
	b:both(function(s: number)
		b:ball("tooth", head + v(s * 0.05, -0.46, -1.03) * R, v(0.1, 0.18, 0.07) * R)
	end)
	whiskers(b, head, R, v(0.16, -0.25, -1.08), 0.55)
	jaw(b, head, R, v(0, -0.46, -0.5), v(0, -0.42, -0.86), 0.24, 0.1)
	return v(0.12, -0.4, -1)
end
function FACES.hedgehog(b, head, R, o) -- turned up at the end, with a smile
	b:cone("belly", head + v(0, -0.3, -0.5) * R, head + v(0, -0.02, -1.42) * R, 0.5 * R, 0.13 * R)
	b:ball("nose", head + v(0, 0.06, -1.54) * R, v(0.3, 0.28, 0.26) * R)
	grin(b, head, R, { v(-0.4, -0.3, -0.92), v(-0.25, -0.44, -1.02), v(0, -0.4, -1.2), v(0.25, -0.44, -1.02), v(0.4, -0.3, -0.92) }, 0.035)
	jaw(b, head, R, v(0, -0.54, -0.45), v(0, -0.46, -0.85), 0.26, 0.12)
	return v(0.14, -0.4, -1)
end
function FACES.tube(b, head, R, o) -- an armadillo's long straw of a snout
	b:tube("belly", { head + v(0, -0.16, -0.6) * R, head + v(0, -0.3, -1.35) * R, head + v(0, -0.22, -2.05) * R }, 0.42 * R, 0.14 * R)
	b:ball("nose", head + v(0, -0.18, -2.18) * R, v(0.26, 0.24, 0.2) * R)
	grin(b, head, R, { v(-0.17, -0.42, -1.55), v(0, -0.47, -1.95), v(0.17, -0.42, -1.55) }, 0.03)
	jaw(b, head, R, v(0, -0.5, -0.55), v(0, -0.52, -1.3), 0.2, 0.09)
	return v(0.12, -0.4, -1.5)
end
function FACES.bear(b, head, R, o) -- broad, short and square, with a big nose
	b:ball("belly", head + v(0, -0.24, -0.86) * R, v(1.02, 0.74, 0.86) * R)
	b:ball("nose", head + v(0, -0.02, -1.24) * R, v(0.48, 0.32, 0.26) * R)
	grin(b, head, R, { v(-0.34, -0.42, -1.12), v(0, -0.36, -1.31), v(0.34, -0.42, -1.12) }, 0.045)
	grin(b, head, R, { v(0, -0.16, -1.29), v(0, -0.36, -1.31) }, 0.035)
	jaw(b, head, R, v(0, -0.54, -0.45), v(0, -0.58, -0.92), 0.36, 0.26)
	return v(0.26, -0.45, -1.12)
end
function FACES.deer(b, head, R, o) -- slim, in the body's own colour with a pale tip
	local len = o.muzzle or 0.55
	b:cone("body", head + v(0, -0.12, -0.5) * R, head + v(0, -0.36, -(0.8 + len)) * R, 0.52 * R, 0.27 * R)
	b:ball("belly", head + v(0, -0.42, -(0.84 + len)) * R, v(0.58, 0.46, 0.5) * R)
	b:ball("nose", head + v(0, -0.26, -(1.06 + len)) * R, (if o.nose then v(0.52, 0.48, 0.46) else v(0.36, 0.2, 0.18)) * R)
	grin(b, head, R, { v(-0.22, -0.5, -(0.9 + len)), v(0, -0.54, -(1.09 + len)), v(0.22, -0.5, -(0.9 + len)) }, 0.03)
	jaw(b, head, R, v(0, -0.5, -0.45), v(0, -0.66, -(0.68 + len)), 0.26, 0.17, "body")
	return v(0.15, -0.5, -(0.9 + len))
end
function FACES.lamb(b, head, R, o) -- a small rounded face with a heart-shaped nose
	b:cone("body", head + v(0, -0.1, -0.5) * R, head + v(0, -0.34, -1.08) * R, 0.56 * R, 0.32 * R)
	b:both(function(s: number)
		b:cone("nose", head + v(s * 0.1, -0.2, -1.33) * R, head + v(0, -0.36, -1.38) * R, 0.09 * R, 0.04 * R)
	end)
	grin(b, head, R, { v(-0.18, -0.48, -1.28), v(0, -0.38, -1.39), v(0.18, -0.48, -1.28) }, 0.035)
	jaw(b, head, R, v(0, -0.5, -0.45), v(0, -0.62, -0.98), 0.26, 0.18, "body")
	return v(0.16, -0.5, -1.2)
end
function FACES.horse(b, head, R, o) -- long, with flared nostrils
	b:cone("body", head + v(0, 0.02, -0.4) * R, head + v(0, -0.5, -1.62) * R, 0.56 * R, 0.33 * R)
	b:ball("belly", head + v(0, -0.56, -1.68) * R, v(0.72, 0.6, 0.6) * R)
	nostrils(b, head, R, v(0.2, -0.42, -1.92), 0.15)
	grin(b, head, R, { v(-0.3, -0.7, -1.68), v(0, -0.74, -1.95), v(0.3, -0.7, -1.68) }, 0.032)
	jaw(b, head, R, v(0, -0.48, -0.4), v(0, -0.88, -1.42), 0.32, 0.2, "body")
	return v(0.2, -0.66, -1.7)
end
function FACES.ram(b, head, R, o) -- a proud Roman nose and a beard
	b:tube("body", { head + v(0, 0.3, -0.6) * R, head + v(0, 0.05, -1.2) * R, head + v(0, -0.42, -1.42) * R }, 0.42 * R, 0.33 * R)
	b:ball("belly", head + v(0, -0.42, -1.3) * R, v(0.74, 0.46, 0.56) * R)
	nostrils(b, head, R, v(0.16, -0.28, -1.7), 0.14)
	grin(b, head, R, { v(-0.32, -0.52, -1.36), v(0, -0.5, -1.6), v(0.32, -0.52, -1.36) }, 0.04)
	jaw(b, head, R, v(0, -0.5, -0.45), v(0, -0.7, -1.12), 0.32, 0.22, "body")
	b.tag = "J"
	for i = -1, 1 do
		b:cone("tuft", head + v(i * 0.14, -0.82, -1.08) * R, head + v(i * 0.2, -1.55 + math.abs(i) * 0.2, -1.15) * R, 0.16 * R, 0.03 * R)
	end
	b.tag = "H"
	return v(0.24, -0.5, -1.4)
end
function FACES.seal(b, head, R, o) -- round whisker pads and a big soft smile
	b:both(function(s: number)
		b:ball("cheek", head + v(s * 0.24, -0.26, -0.98) * R, v(0.58, 0.46, 0.46) * R)
		for i = 0, 2 do
			b:ball("dark", head + v(s * (0.24 + i * 0.09), -0.2 - (i % 2) * 0.1, -1.19 + i * 0.05) * R, v(0.06, 0.06, 0.05) * R)
		end
	end)
	b:ball("nose", head + v(0, -0.03, -1.12) * R, v(0.38, 0.24, 0.24) * R)
	whiskers(b, head, R, v(0.42, -0.26, -1.08), 0.62)
	jaw(b, head, R, v(0, -0.5, -0.5), v(0, -0.56, -0.84), 0.28, 0.22)
	return v(0.2, -0.45, -1.05)
end
function FACES.whale(b, head, R, o) -- hardly any nose: one enormous smile over a pleated chin
	b:ball("body", head + v(0, 0, -0.42) * R, v(2.05, 1.5, 1.6) * R)
	grin(b, head, R, { v(-1, -0.05, -0.5), v(-0.78, -0.34, -0.9), v(-0.35, -0.44, -1.13), v(0.35, -0.44, -1.13), v(0.78, -0.34, -0.9), v(1, -0.05, -0.5) }, 0.045)
	b.tag = "J"
	b.joints.J = head + v(0, -0.4, 0) * R
	b:ball("belly", head + v(0, -0.62, -0.36) * R, v(1.86, 0.8, 1.55) * R)
	for i = -2, 2 do
		b:cone("mark", head + v(i * 0.3, -0.92 + math.abs(i) * 0.09, -0.86 + math.abs(i) * 0.09) * R, head + v(i * 0.26, -1, 0.05) * R, 0.05 * R, 0.03 * R)
	end
	b.tag = "H"
	return v(0.3, -0.4, -1.05)
end
function FACES.wide(b, head, R, o) -- a salamander's flat, ear-to-ear grin
	b:ball("body", head + v(0, -0.12, -0.5) * R, v(1.9, 1.05, 1.5) * R)
	nostrils(b, head, R, v(0.14, 0.02, -1.21), 0.08)
	grin(b, head, R, { v(-0.92, -0.08, -0.6), v(-0.66, -0.3, -0.96), v(0, -0.36, -1.24), v(0.66, -0.3, -0.96), v(0.92, -0.08, -0.6) }, 0.04)
	b.tag = "J"
	b.joints.J = head + v(0, -0.34, -0.1) * R
	b:ball("dark", head + v(0, -0.36, -0.55) * R, v(1.4, 0.3, 1.1) * R)
	b:ball("belly", head + v(0, -0.5, -0.48) * R, v(1.66, 0.56, 1.34) * R)
	b.tag = "H"
	return v(0.4, -0.32, -1.1)
end
function FACES.turtle(b, head, R, o) -- a blunt head that ends in a hooked beak
	b:ball("body", head + v(0, -0.08, -0.6) * R, v(1.3, 1.1, 1.2) * R)
	b:cone("horn", head + v(0, 0, -0.98) * R, head + v(0, -0.46, -1.4) * R, 0.36 * R, 0.05 * R)
	nostrils(b, head, R, v(0.13, 0.04, -1.27), 0.08)
	grin(b, head, R, { v(-0.66, -0.12, -0.7), v(-0.42, -0.38, -1.02), v(0, -0.4, -1.22), v(0.42, -0.38, -1.02), v(0.66, -0.12, -0.7) }, 0.04)
	jaw(b, head, R, v(0, -0.5, -0.35), v(0, -0.54, -0.95), 0.44, 0.24)
	return v(0.3, -0.4, -1)
end
function FACES.dragon(b, head, R, o) -- armoured: a broad wedge, brow ridges, nostrils and rows of teeth
	local len, wide = o.muzzle or 0.8, o.jawWide or 1
	b:both(function(s: number)
		b:cone("body", head + v(s * 0.22 * wide, -0.06, -0.45) * R, head + v(s * 0.14 * wide, -0.22, -(0.8 + len)) * R, 0.42 * wide * R, 0.24 * wide * R)
		b:ball("body", head + v(s * 0.2 * wide, -0.06, -(0.84 + len)) * R, v(0.28, 0.24, 0.3) * R)
		b:ball("dark", head + v(s * 0.2 * wide, -0.02, -(0.97 + len)) * R, v(0.12, 0.12, 0.08) * R)
		b:cone("horn", head + v(s * 0.3, 0.52, -0.78) * R, head + v(s * 0.88, 0.8, -0.2) * R, 0.13 * R, 0.03 * R)
		for i = 0, 3 do
			local z, x = -(0.74 + len * (0.25 + i * 0.24)), (0.42 - i * 0.055) * wide
			b:cone("tooth", head + v(s * x, -0.32, z) * R, head + v(s * x, -0.54 - (if i == 3 then 0.08 else 0), z - 0.02) * R, 0.075 * R, 0.012 * R)
		end
		if o.frill then
			for i = 0, 2 do
				b:cone(o.frill, head + v(s * 0.75, 0.1 - i * 0.3, 0.1) * R, head + v(s * (1.65 - i * 0.2), 0.3 - i * 0.42, 0.75) * R, 0.2 * R, 0.03 * R)
			end
		end
		if o.tendrils then
			b:tube(o.tendrils, { head + v(s * 0.3, -0.2, -(0.8 + len)) * R, head + v(s * 0.85, -0.1, -(0.95 + len)) * R, head + v(s * 1.25, -0.5, -(0.6 + len)) * R, head + v(s * 1.6, -0.35, -(0.2 + len)) * R }, 0.075 * R, 0.02 * R)
		end
	end)
	if o.noseHorn then
		b:cone("horn", head + v(0, 0.02, -(0.66 + len)) * R, head + v(0, o.noseHorn, -(0.86 + len)) * R, 0.15 * R, 0.02 * R)
	end
	jaw(b, head, R, v(0, -0.5, -0.3), v(0, -0.52, -(0.66 + len)), 0.42 * wide, 0.22 * wide, o.jawGroup)
	if o.chinSpikes then
		b.tag = "J"
		for i = 0, 2 do
			b:cone("horn", head + v(0, -0.74, -(0.5 + i * 0.3)) * R, head + v(0, -1.18 + i * 0.1, -(0.36 + i * 0.3)) * R, 0.12 * R, 0.02 * R)
		end
		b.tag = "H"
	end
	return v(0.3 * wide, -0.34, -(0.66 + len))
end
function FACES.beast(b, head, R, o) -- a heavy underbite with tusks pointing up
	b:ball("body", head + v(0, -0.06, -0.8) * R, v(1.14, 0.66, 0.9) * R)
	b:ball("nose", head + v(0, 0.12, -1.2) * R, v(0.5, 0.24, 0.24) * R)
	jaw(b, head, R, v(0, -0.46, -0.35), v(0, -0.44, -1.04), 0.56, 0.42)
	b.tag = "J"
	b:both(function(s: number)
		b:cone("tooth", head + v(s * 0.42, -0.36, -1.16) * R, head + v(s * 0.5, 0.16, -1.24) * R, 0.11 * R, 0.015 * R)
		for i = 0, 1 do
			b:cone("tooth", head + v(s * (0.1 + i * 0.15), -0.32, -1.36 + i * 0.05) * R, head + v(s * (0.1 + i * 0.15), -0.12, -1.38 + i * 0.05) * R, 0.06 * R, 0.012 * R)
		end
	end)
	b.tag = "H"
	return v(0.3, -0.2, -1.1)
end
function FACES.skull(b, head, R, o) -- a bone mask with a hollow nose and clenched teeth
	b:ball("accent", head + v(0, 0.06, -0.42) * R, v(1.7, 1.5, 1.35) * R)
	b:both(function(s: number)
		b:ball("dark", head + v(s * 0.36, 0.2, -0.98) * R, v(0.52, 0.56, 0.24) * R)
		b:cone("dark", head + v(s * 0.08, -0.1, -1.1) * R, head + v(s * 0.13, -0.28, -1.1) * R, 0.05 * R, 0.07 * R)
	end)
	b.tag = "J"
	b.joints.J = head + v(0, -0.4, -0.2) * R
	b:ball("dark", head + v(0, -0.5, -0.62) * R, v(1, 0.36, 0.84) * R)
	b:ball("accent", head + v(0, -0.74, -0.58) * R, v(1.1, 0.42, 0.95) * R)
	b.tag = "H"
	for i = -2, 2 do
		b:ball("tooth", head + v(i * 0.17, -0.47, -1.04 + math.abs(i) * 0.04) * R, v(0.16, 0.24, 0.12) * R)
	end
	return v(0.3, -0.4, -1)
end
function FACES.lava(b, head, R, o) -- no muzzle at all: a jagged crack glowing from inside
	b:ball("body", head + v(0, -0.45, -0.42) * R, v(1.6, 0.8, 1.2) * R)
	local last: Vector3? = nil
	for i = -3, 3 do
		local p = v(i * 0.21, -0.38 + (if i % 2 == 0 then 0.09 else -0.09), -1.05 + math.abs(i) * 0.07)
		if last then
			b:cone("glow", head + last * R, head + p * R, 0.075 * R, 0.075 * R)
		end
		last = p
	end
	b.tag = "J"
	b.joints.J = head + v(0, -0.5, -0.2) * R
	b:ball("sock", head + v(0, -0.8, -0.6) * R, v(1.05, 0.42, 0.85) * R)
	b.tag = "H"
	return v(0.42, -0.3, -1)
end
function FACES.cookie(b, head, R, o) -- piped icing: a nose dot, rosy cheeks and a smile
	b:ball("cheek", head + v(0, -0.08, -1) * R, v(0.24, 0.22, 0.18) * R)
	b:both(function(s: number)
		b:ball("cheek", head + v(s * 0.62, -0.24, -0.76) * R, v(0.3, 0.24, 0.2) * R)
	end)
	local last: Vector3? = nil
	for i = -4, 4 do
		local wave = if o.wavy then (if i % 2 == 0 then 0.05 else -0.05) else 0
		local p = v(i * 0.13, -0.5 + (i / 4) ^ 2 * 0.2 + wave, -0.93 + math.abs(i) * 0.045)
		if last then
			b:cone("accent", head + last * R, head + p * R, 0.06 * R, 0.06 * R)
		end
		last = p
	end
	b.tag = "J"
	b.joints.J = head + v(0, -0.5, -0.3) * R
	b:ball("body", head + v(0, -0.66, -0.5) * R, v(0.9, 0.4, 0.8) * R)
	b.tag = "H"
	return v(0.3, -0.42, -0.95)
end

-- These have skin, scales or stone instead of fur.
local SMOOTH: { [string]: boolean } = { seal = true, whale = true, wide = true, turtle = true, dragon = true, tube = true }

local function quad(colors: any, o: any): any
	local b = new(colors)
	local L, H, W = o.length or 2.6, o.leg or 1.1, o.width or 1.7
	local bodyY = H + W * 0.42
	local front = v(0, bodyY + (o.chest or 0.15), -L * 0.34)
	b:ball("body", v(0, bodyY, L * 0.12), v(W, W * 0.95, L))
	b:ball("body", front, v(W * 1.02, W * 1.02, L * 0.6))
	b:ball("belly", v(0, bodyY - W * 0.16, -L * 0.06), v(W * 0.84, W * 0.78, L * 0.98))
	if H > 0 then
		local r = o.legR or 0.27
		b:both(function(s: number)
			for _, z in { -L * 0.36, L * 0.38 } do
				local top = v(s * W * 0.33, bodyY - W * 0.15, z)
				b.tag = (if z < 0 then "F" else "B") .. (if s < 0 then "L" else "R")
				b.joints[b.tag] = top
				local front = z < 0
				local knee = v(s * W * 0.36, r * 1.1 + (top.Y - r * 1.1) * 0.46, z + (if front then r * 0.25 else -r * 0.35))
				b:ball("body", top + v(s * r * 0.25, -r * 0.1, 0), v(r * 2.5, r * 3.3, r * (if front then 2.9 else 3.7)))
				b:cone("body", top, knee, r * 1.35, r * 1.02)
				b.tag ..= "k"
				b.joints[b.tag] = knee
				b:cone("body", knee, v(s * W * 0.35, r * 1.1, z), r * 1.02, r * 0.86)
				b:ball(if o.sock then "sock" else "body", v(s * W * 0.35, r * 0.72, z - r * 0.35), v(r * 2.3, r * 1.45, r * 2.7))
				b.ankles = b.ankles or {}
				table.insert(b.ankles, { tag = b.tag, at = v(s * W * 0.35, r * 1.75, z - r * 0.02), r = r * 1.08 })
				for t = -1, 1 do
					b:ball(if o.sock then "sock" else "body", v(s * W * 0.35 + t * r * 0.68, r * 0.5, z - r * 1.45), v(r * 0.86, r * 0.95, r * 1.15))
				end
				for c = 1, if SMOOTH[o.face or "dog"] then 0 else 3 do -- a feather of fur behind the ankle
					b:cone("fur", v(s * W * 0.35 + (c - 2) * r * 0.5, r * (1.5 + c % 2 * 0.4), z + r * 0.4), v(s * W * 0.35 + (c - 2) * r * 0.9, r * 0.75, z + r * 1.7), r * 0.42, r * 0.05)
				end
				if o.claws then
					for c = -1, 1 do
						b:cone("horn", v(s * W * 0.35 + c * r * 0.6, r * 0.5, z - r * 1.85), v(s * W * 0.35 + c * r * 0.7, r * 0.15, z - r * (2 + o.claws)), r * 0.28, r * 0.06)
					end
				end
			end
		end)
	end
	b.tag = ""
	-- Neck and head
	local R = o.head or 0.95
	local neck = o.neck or 0.45
	local head = v(0, front.Y + W * 0.2 + neck, -L * 0.5 - R * 0.42 - (o.reach or 0))
	b:cone("body", front + v(0, W * 0.12, -0.1), head, W * 0.36, R * 0.62)
	b.tag = "H"
	b.joints.H = head + v(0, -R * 0.4, R * 0.7)
	b:ball("body", head, v(R * 2, R * 1.85, R * 1.85))
	local snout = o.snout or 0.5
	if o.beak then
		nostrils(b, head, R, v(0.13, -0.1, -1.22), 0.08)
		b:cone("horn", head + v(0, -R * 0.12, -R * 0.75), head + v(0, -R * 0.42, -R * (1.25 + snout)), R * 0.42, R * 0.08)
	elseif o.trunk then
		b:tube("body", { head + v(0, -R * 0.1, -R * 0.75), head + v(0, -R * 0.75, -R * 1.25), head + v(0, -R * 1.6, -R * 1.3), head + v(0, -R * 2.05, -R * 1.75) }, R * 0.42, R * 0.2)
		b:both(function(s: number)
			b:tube("horn", { head + v(s * R * 0.45, -R * 0.4, -R * 0.7), head + v(s * R * 0.65, -R * 0.95, -R * 1.2), head + v(s * R * 0.55, -R * 0.75, -R * 1.9) }, R * 0.17, R * 0.05)
		end)
	else
		local fang = FACES[o.face or "dog"](b, head, R, o)
		b.tag = "H"
		if o.fangs then
			b:both(function(s: number)
				local at = head + v(fang.X * s, fang.Y, fang.Z) * R
				b:cone("tooth", at, at - v(0, R * (0.2 + o.fangs), R * 0.05), R * 0.1, R * 0.015)
			end)
		end
	end
	b:eyes(head + v(R * (o.eyeX or 0.52), R * (o.eyeY or 0.24), -R * (o.eyeZ or 0.76)), R * (o.eye or 0.24), o.mood)
	if o.cheeks and o.face ~= "seal" then
		b:both(function(s: number)
			b:ball("cheek", head + v(s * R * 0.74, -R * 0.2, -R * 0.62), v(R * 0.34, R * 0.24, R * 0.2), CFrame.Angles(0, s * -0.7, 0))
		end)
	end
	-- Ears
	b:both(function(s: number)
		if o.ears == "long" then
			b:tube("body", { head + v(s * R * 0.4, R * 0.7, 0.05), head + v(s * R * 0.55, R * 1.6, 0.1), head + v(s * R * 0.75, R * 2.35, 0.3) }, R * 0.26, R * 0.16)
			b:tube("inner", { head + v(s * R * 0.42, R * 0.95, -R * 0.12), head + v(s * R * 0.56, R * 1.6, -R * 0.1), head + v(s * R * 0.72, R * 2.15, R * 0.12) }, R * 0.14, R * 0.09)
		elseif o.ears == "point" then
			b:cone("body", head + v(s * R * 0.55, R * 0.5, 0), head + v(s * R * 0.85, R * 1.45, 0.05), R * 0.36, R * 0.08)
			b:cone("inner", head + v(s * R * 0.57, R * 0.6, -R * 0.2), head + v(s * R * 0.8, R * 1.2, -R * 0.1), R * 0.2, R * 0.05)
		elseif o.ears == "round" then
			b:ball("body", head + v(s * R * 0.72, R * 0.72, 0.05), v(R * 0.72, R * 0.72, R * 0.36))
			b:ball("inner", head + v(s * R * 0.72, R * 0.72, -R * 0.14), v(R * 0.44, R * 0.44, R * 0.16))
		elseif o.ears == "flop" then
			b:ball("body", head + v(s * R * 0.98, R * 0.1, 0.05), v(R * 0.42, R * 1.05, R * 0.7), CFrame.Angles(0, 0, s * 0.35))
		elseif o.ears == "big" then
			b:ball("body", head + v(s * R * 1.15, R * 0.15, R * 0.2), v(R * 1.2, R * 1.5, R * 0.28), CFrame.Angles(0, s * -0.4, 0))
		end
	end)
	-- Tail
	local back = v(0, bodyY + W * 0.12, L * 0.58)
	b.tag = "T"
	b.joints.T = back
	local tl = o.tailLen or 1
	if o.tail == "puff" then
		b:ball("tuft", back + v(0, 0.1, 0.15), v(0.75, 0.75, 0.75))
	elseif o.tail == "brush" then
		for i = 1, o.tails or 1 do
			local a = (i - ((o.tails or 1) + 1) / 2) * 0.62
			local x = math.sin(a)
			b:tube("body", { back, back + v(x * 0.5, 0.4, 0.6) * tl, back + v(x * 1.1, 1.1, 1) * tl }, 0.2, 0.42)
			b:cone("tuft", back + v(x * 1.1, 1.1, 1) * tl, back + v(x * 1.55, 1.95, 1.05) * tl, 0.42, 0.1)
		end
	elseif o.tail == "thin" then
		b:tube("body", { back, back + v(0, 0.2, 0.7) * tl, back + v(0, 0.75, 1.15) * tl, back + v(0, 1.35, 1.1) * tl }, 0.15, 0.11)
		b:ball("tuft", back + v(0, 1.45, 1.1) * tl, v(0.5, 0.62, 0.5))
	elseif o.tail == "thick" then
		b:tube("body", { back - v(0, 0.1, 0.3), back + v(0, -0.45, 0.7) * tl, back + v(0.15, -0.62, 1.5) * tl, back + v(0.55, -0.45, 2.2) * tl }, W * 0.32, 0.1)
		if o.tailTip then
			b:cone("accent", back + v(0.5, -0.45, 2.1) * tl, back + v(0.95, -0.1, 2.75) * tl, 0.34, 0.04)
		end
	elseif o.tail == "hair" then
		b:tube("tuft", { back, back + v(0, 0.1, 0.55) * tl, back + v(0.1, -0.6, 0.95) * tl, back + v(0.2, -1.2, 0.85) * tl }, 0.24, 0.12)
	end
	b.tag = ""
	-- What it wears
	if o.back == "spikes" or o.back == "crystals" then
		for i = 0, 5 do
			local t = i / 5
			local z = -L * 0.32 + t * L * 0.85
			local h = (o.spike or 0.7) * math.sin(math.pi * (0.2 + t * 0.7))
			b:cone("accent", v(0, bodyY + W * 0.4, z), v(0, bodyY + W * 0.45 + h, z + 0.25), 0.22, 0.03)
			if o.back == "crystals" then
				b:both(function(s: number)
					b:cone("accent", v(s * W * 0.3, bodyY + W * 0.3, z), v(s * W * 0.55, bodyY + W * 0.4 + h * 0.6, z + 0.2), 0.17, 0.03)
				end)
			end
		end
	elseif o.back == "quills" then
		for ring = 0, 4 do
			for i = -3, 3 do
				local a, z = i * 0.42, -L * 0.25 + ring * L * 0.18
				local out = v(math.sin(a), math.cos(a), 0.35).Unit
				b:cone("accent", v(0, bodyY, z) + out * W * 0.38, v(0, bodyY, z) + out * W * 0.76, 0.13, 0.02)
			end
		end
	elseif o.back == "shell" then
		b:ball("accent", v(0, bodyY + W * 0.16, L * 0.1), v(W * 1.24, W * 1.15, L * 1.08))
		for ring = -1, 1 do
			for i = -1, 1 do
				b:ball("plate", v(i * W * 0.36, bodyY + W * (0.66 - math.abs(i) * 0.14 - math.abs(ring) * 0.08), L * (0.1 + ring * 0.27)), v(W * 0.34, W * 0.18, L * 0.24), CFrame.Angles(ring * 0.4, 0, i * -0.7))
			end
		end
	elseif o.back == "wool" then
		for i = 1, 22 do
			local y = 1 - 2 * (i - 0.5) / 22
			local r, a = math.sqrt(1 - y * y), i * 2.4
			b:ball("accent", v(r * math.cos(a) * W * 0.52, bodyY + 0.12 + y * W * 0.46, L * 0.1 + r * math.sin(a) * L * 0.46), v(0.85, 0.85, 0.85))
		end
		b.tag = "H"
		b:ball("accent", head + v(0, R * 0.8, 0.1), v(R * 1.2, R * 0.7, R))
		b.tag = ""
	elseif o.back == "plates" then
		for i = 0, 4 do
			b:ball("accent", v(0, bodyY + W * (0.44 - math.abs(i - 1.5) * 0.04), -L * 0.36 + i * L * 0.22), v(W * 0.92, W * 0.34, L * 0.24), CFrame.Angles(0.3, 0, 0))
		end
	end
	b.tag = "H"
	if o.mane then
		local count = if o.mane == "petal" then 12 else 14
		for layer = 0, 1 do
			for i = 1, count do
				local a = (i + layer * 0.5) / count * math.pi * 2
				local dir = v(math.cos(a), math.sin(a), 0)
				b:cone(if layer == 0 then "mane" else "mane2", head + dir * R * 0.72 + v(0, 0, R * (0.12 + layer * 0.3)), head + dir * R * (1.5 + layer * 0.22) + v(0, 0, R * (0.3 + layer * 0.4)), R * 0.26, R * (if o.mane == "petal" then 0.2 else 0.08))
			end
		end
	end
	b.tag = ""
	if o.crest then -- a hair or flame ridge down the neck
		for i = 0, 6 do
			local at = head:Lerp(front + v(0, W * 0.4, 0.2), i / 6) + v(0, R * (0.9 - i * 0.08), R * 0.25)
			b:cone("mane", at, at + v(0, 0.5, 0.42) * o.crest, 0.24 * o.crest, 0.05)
		end
	end
	b.tag = "H"
	if o.horns then
		b:horns(head + v(R * 0.45, R * 0.72, R * 0.05), o.hornLen or 1, o.horns)
	end
	if o.unicorn then
		b:tube("horn", { head + v(0, R * 0.7, -R * 0.45), head + v(0, R * 1.9, -R * 1.05) }, R * 0.2, R * 0.03)
	end
	b.tag = ""
	if o.wings then
		b:wings(v(W * 0.34, bodyY + W * 0.38, -L * 0.12), o.span or 2.6, o.wings)
	end
	if o.fins then
		b:both(function(s: number)
			b:ball("body", v(s * W * 0.72, bodyY - W * 0.3, -L * 0.2), v(1.25, 0.24, 0.72), CFrame.Angles(0, s * 0.4, s * -0.45))
			b:ball("body", v(s * 0.55, bodyY - W * 0.1, L * 0.7), v(1.15, 0.22, 0.7), CFrame.Angles(0, s * -0.5, 0))
		end)
	end
	if o.ring then
		for i = 1, 26 do
			local a, n = i / 26 * math.pi * 2, (i + 1) / 26 * math.pi * 2
			local function at(t: number): Vector3
				return v(math.cos(t) * W * 1.25, bodyY + math.cos(t) * 0.5, L * 0.12 + math.sin(t) * W * 1.25)
			end
			b:cone("ring", at(a), at(n), 0.13, 0.13)
		end
	end
	if o.spots then
		for i = 1, o.spots do
			local a = (i * 0.7549 % 1) * 2.7 - 1.35
			local z = -L * 0.2 + (i * 0.5698 % 1) * L * 0.72
			b:ball("spot", v(math.sin(a) * W * 0.48, bodyY + math.cos(a) * W * 0.45, z), v(0.44, 0.44, 0.44))
		end
	end
	local smooth = SMOOTH[o.face or "dog"]
	if not o.trunk and not o.beak and not smooth and o.face ~= "bunny" and o.face ~= "deer" and o.face ~= "horse" then
		b:both(function(s: number)
			for i = 0, 2 do -- ragged cheeks
				b:cone("fur", head + v(s * R * 0.72, -R * (0.05 + i * 0.24), R * 0.02), head + v(s * R * (1.28 - i * 0.12), -R * (0.22 + i * 0.36), R * (0.3 + i * 0.05)), R * 0.27, R * 0.03)
			end
		end)
	end
	b.tag = ""
	for row = 0, if smooth then -1 else 1 do -- chest ruff
		for i = -2 + row * 0.5, 2 - row * 0.5 do
			local a = front + v(i * W * 0.17, -W * (0.02 + row * 0.2) - math.abs(i) * 0.03, -L * 0.27 + math.abs(i) * W * 0.05)
			b:cone("fur", a, a + v(i * W * 0.07, -W * 0.34, -W * 0.07), W * 0.13, W * 0.015)
		end
	end
	local back = {}
	for i = 0, 4 do
		back[i + 1] = v(0, bodyY + W * (0.5 - math.abs(i - 1.6) * 0.035), -L * 0.3 + i * L * 0.2)
	end
	b.info = { face = o.face, ankles = b.ankles, kind = if (o.leg or 1.1) == 0 then "fins" else "quad", head = head, R = R, top = head + v(0, R * 0.9, 0), brow = head + v(0, R * 0.62, -R * 0.78), back = back, chest = front + v(0, -W * 0.12, -L * 0.33), center = v(0, bodyY, 0), W = W, L = L, shoulder = v(W * 0.46, bodyY + W * 0.3, -L * 0.3), wingAt = v(W * 0.3, bodyY + W * 0.4, -L * 0.1),
		flank = function(s: number, u: number, a: number): Vector3
			local k = math.sqrt(math.max(0, 1 - u * u))
			return v(s * math.sin(a) * W * 0.5 * k, bodyY + math.cos(a) * W * 0.475 * k, L * 0.12 + u * L * 0.5)
		end,
		horns = o.horns or o.unicorn, wings = o.wings, backed = o.back and o.back ~= "wool", shelled = o.back == "shell" or o.back == "wool" or o.back == "quills" }
	return b
end

local function bird(colors: any, o: any): any
	local b = new(colors)
	local S = o.size or 1
	b:ball("body", v(0, 1.75, 0) * S, v(1.95, 2.5, 1.9) * S)
	b:ball("belly", v(0, 1.6, -0.3) * S, v(1.55, 2.05, 1.5) * S)
	local head = v(0, 3.15 + (o.neck or 0), -0.25) * S
	b:cone("body", v(0, 2.3, 0) * S, head, 0.72 * S, 0.62 * S)
	b.tag = "H"
	b.joints.H = head - v(0, 0.5, 0) * S
	b:ball("body", head, v(1.7, 1.6, 1.6) * S)
	if o.mask then
		b:ball("belly", head + v(0, -0.08, -0.28) * S, v(1.35, 1.2, 1.15) * S)
	end
	local bill, deep = o.bill or 0.6, o.billDeep or 0.27
	if o.hook then -- a raptor's: straight, then sharply down
		b:cone("horn", head + v(0, -0.06, -0.6) * S, head + v(0, -0.1, -0.72 - bill) * S, deep * S, deep * 0.62 * S)
		b:cone("horn", head + v(0, -0.08, -0.72 - bill) * S, head + v(0, -0.3 - o.hook, -0.82 - bill) * S, deep * 0.6 * S, 0.02 * S)
	else
		b:cone("horn", head + v(0, -0.08, -0.6) * S, head + v(0, -0.18, -0.65 - bill) * S, deep * S, 0.04 * S)
	end
	nostrils(b, head, S, v(deep * 0.55, 0, -0.78 - bill * 0.3), 0.07)
	b.tag = "J"
	b.joints.J = head + v(0, -0.24, -0.5) * S
	b:cone("horn", head + v(0, -0.26, -0.55) * S, head + v(0, -0.28, -0.6 - bill * 0.75) * S, deep * 0.7 * S, 0.04 * S)
	b.tag = "H"
	b:eyes(head + v(0.42, 0.18, -0.66) * S, 0.23 * S, o.mood)
	b.tag = ""
	b:both(function(s: number)
		b:cone("horn", v(s * 0.45, 0.75, 0.05) * S, v(s * 0.48, 0.16, 0) * S, 0.17 * S, 0.14 * S)
		for t = -1, 1 do
			b:cone("horn", v(s * 0.48, 0.13, 0) * S, v(s * 0.48 + t * 0.26, 0.1, -0.52) * S, 0.14 * S, 0.08 * S)
		end
		if o.wings then
			return
		end
		b:cone("wing", v(s * 0.9, 2.3, 0.05) * S, v(s * 1.25, 0.95, 0.25) * S, 0.42 * S, 0.16 * S)
	end)
	if o.wings then
		b:wings(v(0.7, 2.35, 0.25) * S, o.wings * S, "feather")
	end
	for i = -2, 2 do
		local spread = o.fan or 0.25
		b:cone(if i % 2 == 0 then "wing" else "wing2", v(0, 1.2, 0.75) * S, v(i * spread * 1.7, 0.75 + (o.tailUp or 0), 1.6 + (o.tailLen or 0)) * S, 0.26 * S, 0.14 * S)
	end
	b.tag = "H"
	if o.crest then
		for i = -2, 2 do
			b:cone("mane", head + v(i * 0.13, 0.68, 0.1) * S, head + v(i * 0.36, 1.25 + o.crest - math.abs(i) * 0.16, 0.45) * S, 0.17 * S, 0.05 * S)
		end
	end
	if o.horns then
		b:horns(head + v(0.45, 0.6, 0.1) * S, 0.9 * S, o.horns)
	end
	if o.crown then
		for i = 1, 7 do
			local a = i / 7 * math.pi * 2
			b:cone("gold", head + v(math.cos(a) * 0.5, 0.68, math.sin(a) * 0.5) * S, head + v(math.cos(a) * 0.62, 1.18, math.sin(a) * 0.62) * S, 0.2 * S, 0.05 * S)
		end
	end
	b.tag = "H"
	b:both(function(s: number)
		for i = 0, 2 do
			b:cone("fur", head + v(s * 0.55, -0.05 - i * 0.2, 0.1) * S, head + v(s * (0.98 - i * 0.1), -0.25 - i * 0.28, 0.42) * S, 0.2 * S, 0.03 * S)
		end
	end)
	b.tag = ""
	for row = 0, 2 do -- layered breast feathers
		for i = -2 + row % 2 * 0.5, 2 - row % 2 * 0.5 do
			local at = v(i * 0.27, 2.3 - row * 0.34, -0.78 + math.abs(i) * 0.12 - row * 0.05) * S
			b:cone("fur", at, at + v(i * 0.05, -0.42, -0.1) * S, 0.19 * S, 0.04 * S)
		end
	end
	b.info = { kind = "bird", head = head, R = 0.82 * S, top = head + v(0, 0.75, 0) * S, brow = head + v(0, 0.5, -0.62) * S, back = { v(0, 2.7, 0.75) * S, v(0, 2.3, 0.92) * S, v(0, 1.85, 0.98) * S }, chest = v(0, 2.05, -0.98) * S, center = v(0, 1.8, 0) * S, W = 1.95 * S, L = 1.9 * S, shoulder = v(0.85, 2.65, 0) * S, wingAt = v(0.6, 2.3, 0.4) * S,
		flank = function(s: number, u: number, a: number): Vector3
			local k = math.sqrt(math.max(0, 1 - u * u))
			return v(s * math.cos(a - 0.9) * 0.98 * k, 1.75 + u * 1.25, math.sin(a - 0.9) * 0.95 * k) * S
		end,
		horns = o.horns or o.crown or o.crest, wings = true }
	return b
end

local function biped(colors: any, o: any): any
	local b = new(colors)
	local S = o.size or 1
	b:ball("body", v(0, 1.95, 0) * S, v(2.3, 2.5, 2) * S)
	b:ball("belly", v(0, 1.8, -0.36) * S, v(1.7, 1.95, 1.5) * S)
	local head = v(0, 3.55, -0.3) * S
	b:cone("body", v(0, 2.6, 0) * S, head, 0.95 * S, 0.8 * S)
	b.tag = "H"
	b.joints.H = head - v(0, 0.6, 0) * S
	b:ball("body", head, v(1.95, 1.75, 1.75) * S)
	local fang = FACES[o.face or "bear"](b, head, 0.95 * S, o)
	b.tag = "H"
	if o.face == "skull" then
		b:both(function(s: number)
			b:ball("glow", head + v(s * 0.34, 0.2, -1.04) * S, v(0.2, 0.2, 0.14) * S)
		end)
	else
		b:eyes(head + v(o.eyeX or 0.5, 0.24, -0.72) * S, (o.eye or 0.22) * S, o.mood)
	end
	if o.fangs and o.face ~= "beast" then
		b:both(function(s: number)
			local at = head + v(fang.X * s, fang.Y - 0.12, fang.Z) * 0.95 * S
			b:cone("tooth", at, at + v(s * 0.04, o.fangs + 0.12, -0.08) * S, 0.12 * S, 0.02 * S)
		end)
	end
	b:both(function(s: number)
		b.tag = if s < 0 then "FL" else "FR"
		b.joints[b.tag] = v(s * 0.95, 2.6, 0) * S
		b:tube("body", { v(s * 0.95, 2.6, 0) * S, v(s * 1.5, 1.85, -0.2) * S, v(s * 1.55, 1.1, -0.55) * S }, 0.46 * S, 0.4 * S * (o.fists or 1))
		b:ball(if o.sock then "sock" else "body", v(s * 1.55, 0.95, -0.62) * S, v(0.95, 0.95, 0.95) * S * (o.fists or 1))
		b.tag = if s < 0 then "BL" else "BR"
		b.joints[b.tag] = v(s * 0.6, 1.1, 0) * S
		b:cone("body", v(s * 0.6, 1.1, 0) * S, v(s * 0.65, 0.4, 0) * S, 0.56 * S, 0.46 * S)
		b:ball(if o.sock then "sock" else "body", v(s * 0.66, 0.3, -0.22) * S, v(1.05, 0.62, 1.4) * S)
		b.tag = "H"
		if o.ears == "round" then
			b:ball("body", head + v(s * 0.72, 0.72, 0.05) * S, v(0.7, 0.7, 0.36) * S)
			b:ball("inner", head + v(s * 0.72, 0.72, -0.12) * S, v(0.42, 0.42, 0.18) * S)
		end
	end)
	if o.horns then
		b:horns(head + v(0.6, 0.55, 0) * S, (o.hornLen or 1.1) * S, o.horns)
	end
	b.tag = ""
	if o.shaggy then
		for i = 1, 26 do
			local y = 1 - 2 * (i - 0.5) / 26
			local r, a = math.sqrt(1 - y * y), i * 2.4
			local at = v(r * math.cos(a) * 1.05, 2.05 + y * 1.1, 0.2 + r * math.sin(a) * 0.95) * S
			if at.Z > -0.45 * S then
				b:cone("accent", at, at + v(math.cos(a) * 0.28, -0.42, math.sin(a) * 0.28) * S, 0.34 * S, 0.07 * S)
			end
		end
	end
	if o.crystals then
		for i = 1, 11 do
			local a = -0.5 + i / 11 * 4.1
			local at = v(math.cos(a) * 0.95, 2.35 + (i % 3) * 0.32, math.sin(a) * 0.9) * S
			b:cone("accent", at, at * v(1.55, 1.22, 1.55), 0.27 * S, 0.04 * S)
		end
	end
	if o.vents then
		b:cone("accent", v(0, 3, 0.55) * S, v(0, 4.35, 1.05) * S, 0.62 * S, 0.4 * S)
		for i = 1, 8 do
			b:ball("glow", v(math.sin(i * 2.4) * 0.85, 1.1 + i * 0.2, -0.88 + (i % 3) * 0.1) * S, v(0.36, 0.5, 0.3) * S)
		end
	end
	b.tag = "H"
	local furry = o.face == "beast" or o.face == nil
	b:both(function(s: number)
		for i = 0, if furry then 2 else -1 do
			b:cone("fur", head + v(s * 0.72, -0.05 - i * 0.24, 0) * S, head + v(s * (1.3 - i * 0.12), -0.22 - i * 0.36, 0.25) * S, 0.27 * S, 0.03 * S)
		end
	end)
	b.tag = ""
	for i = -2, if furry then 2 else -3 do
		local at = v(i * 0.28, 2.75 - math.abs(i) * 0.05, -0.72 + math.abs(i) * 0.1) * S
		b:cone("fur", at, at + v(i * 0.12, -0.62, -0.12) * S, 0.24 * S, 0.03 * S)
	end
	b:both(function(s: number)
		b.tag = if s < 0 then "FL" else "FR"
		for i = 0, 2 do -- shaggy forearms and knuckles
			b:cone(if furry then "fur" else "accent", v(s * (1.75), 1.75 - i * 0.28, -0.2) * S, v(s * 2.15, 1.35 - i * 0.3, 0.12) * S, 0.24 * S, 0.03 * S)
			b:ball(if o.sock then "sock" else "body", v(s * (1.25 + i * 0.27) * (1 + ((o.fists or 1) - 1) * 0.1), 0.78, -1.05 * (1 + ((o.fists or 1) - 1) * 0.32)) * S, v(0.36, 0.42, 0.42) * S * (o.fists or 1))
		end
		b.tag = if s < 0 then "BL" else "BR"
		for t = -1, 1 do
			b:ball(if o.sock then "sock" else "body", v(s * 0.66 + t * 0.33, 0.24, -0.86) * S, v(0.4, 0.42, 0.5) * S)
		end
	end)
	b.tag = ""
	b.info = { face = o.face, kind = "biped", head = head, R = 0.95 * S, top = head + v(0, 0.85, 0) * S, brow = head + v(0, 0.55, -0.72) * S, back = { v(0, 3, 0.85) * S, v(0, 2.45, 1.02) * S, v(0, 1.9, 1.02) * S }, chest = v(0, 2.45, -1.05) * S, center = v(0, 2, 0) * S, W = 2.3 * S, L = 2 * S, shoulder = v(1.05, 2.95, 0) * S, wingAt = v(0.6, 2.7, 0.8) * S,
		flank = function(s: number, u: number, a: number): Vector3
			local k = math.sqrt(math.max(0, 1 - u * u))
			return v(s * math.cos(a - 1.1) * 1.16 * k, 1.95 + u * 1.25, math.sin(a - 1.1) * 1.01 * k) * S
		end,
		horns = o.horns, wings = false, backed = o.crystals }
	return b
end

local function serpent(colors: any, o: any): any
	local b = new(colors)
	local S = o.size or 1
	local points = {}
	for i = 0, 15 do -- a coil resting on the ground
		local a, r = i / 15 * math.pi * 3.1, 1.75 - i * 0.05
		table.insert(points, v(math.cos(a) * r, 0.42 + i * 0.045, 0.3 + math.sin(a) * r) * S)
	end
	b:tube("body", points, 0.16 * S, 0.58 * S)
	local heads = o.heads or 1
	for h = 1, heads do
		local lean = (h - (heads + 1) / 2) * 1.25
		local low = if heads > 1 and lean ~= 0 then 0.5 else 0
		local base = points[#points]
		local head = v(lean * 1.15, 4.1 - low, -0.85) * S
		b:tube("body", { base, v(lean * 0.3, 1.7, 0.75) * S, v(lean * 0.75, 2.8 - low * 0.5, 0.45) * S, head + v(0, -0.15, 0.35) * S }, 0.58 * S, 0.46 * S)
		b:tube("belly", { v(lean * 0.35, 1.7, 0.42) * S, v(lean * 0.75, 2.75 - low * 0.5, 0.12) * S, head + v(0, -0.35, 0.15) * S }, 0.4 * S, 0.32 * S)
		b:ball("body", head, v(1.35, 1.05, 1.5) * S)
		b:ball("body", head + v(0, -0.1, -0.7) * S, v(0.95, 0.66, 0.95) * S)
		b:eyes(head + v(0.46, 0.24, -0.5) * S, 0.2 * S, o.mood)
		b:both(function(s: number)
			b:cone("tooth", head + v(s * 0.24, -0.3, -1) * S, head + v(s * 0.25, -0.72, -1.05) * S, 0.09 * S, 0.02 * S)
		end)
		if o.hood then
			b:both(function(s: number)
				b:ball("accent", head + v(s * 0.75, -0.95, 0.42) * S, v(1.1, 2, 0.32) * S, CFrame.Angles(0.15, 0, s * 0.18))
				b:ball("glow", head + v(s * 0.78, -0.85, 0.26) * S, v(0.4, 0.62, 0.12) * S)
			end)
		end
		if o.horns then
			b:horns(head + v(0.38, 0.4, 0.15) * S, (o.hornLen or 0.9) * S, o.horns)
		end
		for i = 0, 5 do
			local t = i / 5
			local at = v(lean * (1.1 - t * 0.8), 4.35 - low - t * 2.4, -0.45 + t * 1.7) * S
			b:cone("accent", at, at + v(0, 0.42, 0.55) * S, 0.2 * S, 0.03 * S)
		end
	end
	if o.wings then
		b:wings(v(0.35, 2.7, 0.75) * S, o.wings * S, o.wingStyle or "bat")
	end
	if o.stars then
		for i = 1, 10 do
			local p = points[i + 4]
			b:ball("glow", p + v(0, 0.42, 0) * S, v(0.26, 0.26, 0.26) * S)
		end
	end
	local top = v(0, 4.1, -0.85) * S
	for i = 2, 15 do -- belly scutes and side scales on the coil
		local p = points[i]
		b:ball("fur", p + (p * v(1, 0, 1)).Unit * (0.16 + 0.42 * i / 16) * S, v(0.34, 0.3, 0.34) * S)
	end
	b.info = { kind = "serpent", head = top, R = 0.72 * S, top = top + v(0, 0.55, 0.1) * S, brow = top + v(0, 0.42, -0.55) * S, back = { v(0, 3.6, 0.35) * S, v(0, 2.9, 0.95) * S, v(0, 2.1, 1.3) * S }, chest = v(0, 2.6, -0.1) * S, center = v(0, 1.2, 0.3) * S, W = 2.6 * S, L = 3 * S, shoulder = v(0.55, 2.9, 0.5) * S, wingAt = v(0.35, 2.7, 0.8) * S,
		flank = function(s: number, u: number, a: number): Vector3
			local i = math.clamp(math.floor((u + 1) * 7) + 1, 1, 15)
			local p = points[i] + v(0, (0.2 + 0.4 * i / 16) * S, 0)
			return p + v(s * 0.05, 0, a * 0.05)
		end,
		horns = o.horns, wings = o.wings, backed = true }
	return b
end

local function bug(colors: any, o: any): any
	local b = new(colors)
	local S = o.size or 1
	b:ball("body", v(0, 1.1, 0.35) * S, v(2.3, 1.35, 2.7) * S)
	b:ball("body", v(0, 1.1, -1.1) * S, v(1.55, 1.15, 1.35) * S)
	b:ball("belly", v(0, 0.98, -1.35) * S, v(1.15, 0.8, 1.1) * S)
	b:eyes(v(0.42, 1.4, -1.6) * S, 0.24 * S, o.mood)
	b:both(function(s: number)
		for i = -1, 1 do
			local hip = v(s * 0.8, 0.9, i * 0.85) * S
			local knee = v(s * 1.75, 1.35, i * 1.2) * S
			b:cone("leg", hip, knee, 0.2 * S, 0.17 * S)
			b:cone("leg", knee, v(s * 2.15, 0.08, i * 1.5) * S, 0.17 * S, 0.06 * S)
		end
		if o.shell then
			b:ball("accent", v(s * 0.5, 1.35, 0.5) * S, v(1.3, 1.35, 2.75) * S, CFrame.Angles(0, s * 0.1, s * -0.2))
			b:ball("plate", v(s * 0.68, 1.85, 0.15) * S, v(0.42, 0.3, 0.8) * S, CFrame.Angles(0, 0, s * -0.5))
		end
		if o.claws then
			b:tube("body", { v(s * 0.7, 1, -1.4) * S, v(s * 1.7, 1.15, -2) * S, v(s * 1.75, 1.1, -2.7) * S }, 0.26 * S, 0.3 * S)
			b:ball("accent", v(s * 1.75, 1.15, -3.1) * S, v(0.95, 0.85, 1.25) * S)
			b:cone("accent", v(s * 1.98, 1.15, -3.5) * S, v(s * 1.62, 1.15, -4.35) * S, 0.27 * S, 0.05 * S)
			b:cone("accent", v(s * 1.52, 1.15, -3.5) * S, v(s * 1.3, 1.15, -4.15) * S, 0.2 * S, 0.05 * S)
		end
	end)
	if o.horns then
		b:horns(v(0.35, 1.55, -1.55) * S, 0.9 * S, o.horns)
	end
	if o.nose then
		b:tube("horn", { v(0, 1.35, -1.65) * S, v(0, 1.75, -2.3) * S, v(0, 2.45, -2.55) * S }, 0.24 * S, 0.06 * S)
	end
	if o.stinger then
		b.tag = "T"
		b.joints.T = v(0, 1.2, 1.5) * S
		b:tube("body", { v(0, 1.2, 1.5) * S, v(0, 2, 2.4) * S, v(0, 3.3, 2.5) * S, v(0, 4.2, 1.6) * S, v(0, 4.3, 0.7) * S }, 0.55 * S, 0.32 * S)
		b:ball("glow", v(0, 4.25, 0.45) * S, v(0.85, 0.85, 0.95) * S)
		b:cone("horn", v(0, 4.1, 0.1) * S, v(0, 3.4, -0.45) * S, 0.24 * S, 0.03 * S)
		b.tag = ""
		for i = 0, 4 do
			b:ball("accent", v(0, 1.75, -0.6 + i * 0.5) * S, v(1.7 - math.abs(i - 1.5) * 0.18, 0.45, 0.42) * S)
		end
	end
	b.info = { kind = "bug", head = v(0, 1.15, -1.3) * S, R = 0.72 * S, top = v(0, 1.75, -1.2) * S, brow = v(0, 1.6, -1.7) * S, back = { v(0, 1.95, -0.3) * S, v(0, 2.05, 0.4) * S, v(0, 1.9, 1.1) * S }, chest = v(0, 0.7, -1.7) * S, center = v(0, 1.1, 0.2) * S, W = 2.3 * S, L = 2.7 * S, shoulder = v(0.9, 1.5, -0.6) * S, wingAt = v(0.5, 1.9, 0.3) * S,
		flank = function(s: number, u: number, a: number): Vector3
			local k = math.sqrt(math.max(0, 1 - u * u))
			return v(s * (0.42 + math.sin(a) * 0.7 * k), 1.36 + math.cos(a) * 0.68 * k, 0.5 + u * 1.35) * S
		end,
		horns = o.horns or o.nose, wings = false, shelled = true }
	return b
end

local function floaty(colors: any, o: any): any
	local b = new(colors)
	b:ball("body", v(0, 3.1, 0), v(2.7, 2.3, 2.7))
	b:ball("belly", v(0, 2.75, -0.32), v(2.1, 1.45, 2.1))
	b:eyes(v(0.52, 2.95, -1.22), 0.27, o.mood)
	b:tube("dark", { v(-0.2, 2.52, -1.36), v(0, 2.44, -1.38), v(0.2, 2.52, -1.36) }, 0.05, 0.05)
	if o.arms then
		b:tube("body", { v(0, 2.4, 0), v(0.25, 1.5, 0.2), v(-0.2, 0.85, 0.4), v(0.35, 0.3, 0.2) }, 0.95, 0.06)
		b:both(function(s: number)
			b:tube("body", { v(s * 1.1, 2.75, 0), v(s * 1.85, 2.25, -0.3), v(s * 1.75, 2.75, -0.95) }, 0.4, 0.3)
			b:ball("gold", v(s * 1.82, 2.42, -0.55), v(0.85, 0.36, 0.85), CFrame.Angles(0.9, 0, 0))
		end)
		b:ball("mane", v(0, 4.25, 0.1), v(1.5, 0.75, 1.5))
		b:ball("gold", v(0, 4.3, -0.62), v(0.5, 0.5, 0.35))
		b:cone("mane", v(0, 4.35, 0.1), v(0.25, 5.35, 0.45), 0.5, 0.08)
	else
		for i = 1, 9 do
			local a = i / 9 * math.pi * 2
			local r = 0.88
			local pts = {}
			for k = 0, 4 do
				local sway = math.sin(k * 1.3 + i) * 0.22
				table.insert(pts, v(math.cos(a) * (r + sway), 2.3 - k * 0.48, math.sin(a) * (r + sway)))
			end
			b:tube(if i % 2 == 0 then "accent" else "mane", pts, 0.22, 0.05)
		end
		for i = 1, 9 do
			local a = i * 2.4
			b:ball("glow", v(math.cos(a) * 0.95, 3.72 + (i % 3) * 0.14, math.sin(a) * 0.95 + 0.1), v(0.3, 0.3, 0.3))
		end
	end
	b.info = { kind = "floaty", head = v(0, 3.1, 0), R = 1.3, top = v(0, 4.3, 0), brow = v(0, 3.75, -1.05), back = { v(0, 4.05, 0.7), v(0, 3.5, 1.2), v(0, 2.9, 1.3) }, chest = v(0, 2.3, -1.1), center = v(0, 2.8, 0), W = 2.7, L = 2.7, shoulder = v(1.2, 3.5, 0), wingAt = v(0.9, 3.1, 0.8),
		flank = function(s: number, u: number, a: number): Vector3
			local k = math.sqrt(math.max(0, 1 - u * u))
			return v(s * math.sin(a) * 1.35 * k, 3.1 + math.cos(a) * 1.15 * k, u * 1.35)
		end,
		horns = o.arms, wings = false, shelled = true }
	return b
end

-- Fantasy layer -----------------------------------------------------------
-- Each home gives its animals one kind of magic. Rarer animals carry more of it.
type Theme = { gem: Color3, trim: Color3, a: Color3, b: Color3, iris: Color3, motif: string }
local THEMES: { [string]: Theme } = {
	z1 = { gem = rgb(70, 255, 90), trim = rgb(150, 104, 62), a = rgb(255, 146, 196), b = rgb(86, 196, 84), iris = rgb(64, 170, 74), motif = "bloom" },
	z2 = { gem = rgb(30, 232, 220), trim = rgb(255, 198, 60), a = rgb(255, 198, 60), b = rgb(222, 92, 48), iris = rgb(222, 140, 30), motif = "sun" },
	z3 = { gem = rgb(70, 220, 255), trim = rgb(196, 224, 250), a = rgb(120, 206, 255), b = rgb(236, 250, 255), iris = rgb(48, 150, 240), motif = "ice" },
	z4 = { gem = rgb(255, 112, 16), trim = rgb(58, 42, 50), a = rgb(255, 96, 34), b = rgb(58, 42, 50), iris = rgb(255, 120, 20), motif = "ember" },
	z5 = { gem = rgb(255, 80, 240), trim = rgb(232, 214, 255), a = rgb(120, 230, 255), b = rgb(150, 96, 255), iris = rgb(168, 80, 255), motif = "star" },
	z6 = { gem = rgb(255, 80, 160), trim = rgb(255, 255, 255), a = rgb(236, 48, 70), b = rgb(255, 255, 255), iris = rgb(220, 60, 120), motif = "candy" },
	z7 = { gem = rgb(255, 208, 50), trim = rgb(255, 206, 60), a = rgb(226, 40, 54), b = rgb(36, 150, 76), iris = rgb(40, 150, 90), motif = "winter" },
	bo = { gem = rgb(80, 226, 255), trim = rgb(206, 232, 255), a = rgb(120, 206, 255), b = rgb(240, 252, 255), iris = rgb(60, 190, 255), motif = "ice" },
}

-- What the skin is made of. Decides the pattern painted on it.
local COATS: { [string]: string } = { dragon = "scale", wide = "scale", turtle = "scale", tube = "scale", skull = "stone", lava = "stone", cookie = "stone", seal = "sleek", whale = "sleek" }
local function coatOf(info: any): string
	return if info.kind == "bird" then "feather" elseif info.kind == "serpent" or info.kind == "bug" then "scale" elseif info.kind == "floaty" then "sleek" else COATS[info.face or ""] or "fur"
end

local function adorn(b: any, id: string)
	local theme, i = THEMES[string.sub(id, 1, 2)], b.info
	local rarity = tonumber(string.sub(id, 4, 4)) or 8
	if string.sub(id, 1, 2) == "z7" then
		rarity += 2
	end
	local function give(name: string, color: Color3, glow: boolean?)
		b.looks[name] = { color = color, glow = glow == true }
	end
	give("iris", theme.iris)
	give("gem", theme.gem, true)
	give("rune", theme.gem, true)
	give("trim", theme.trim)
	give("ma", theme.a)
	give("mb", theme.b)
	local body = b.looks.body.color
	local bright = body.R + body.G + body.B > 1.5
	give("fur", if b.looks.fur then b.looks.fur.color else (if bright then body:Lerp(DARK, 0.12) else body:Lerp(WHITE, 0.2)):Lerp(theme.b, 0.12))
	give("mark", body:Lerp(if bright then theme.b else theme.a, 0.55))
	local R, W = i.R, i.W
	local motif = theme.motif

	-- One piece of the home's magic, growing out of `at` along `dir`.
	local function grow(at: Vector3, dir: Vector3, len: number)
		local d = dir.Unit
		local side = d:Cross(if math.abs(d.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit
		if motif == "bloom" then
			b:cone("mb", at, at + d * len * 0.7, len * 0.13, len * 0.08)
			for k = 0, 4 do
				local a = k / 5 * math.pi * 2
				local out = side * math.cos(a) + d:Cross(side) * math.sin(a)
				b:ball("ma", at + d * len * 0.78 + out * len * 0.22, v(1, 0.6, 1) * len * 0.36)
			end
			b:ball("gem", at + d * len * 0.92, Vector3.one * len * 0.28)
			b:cone("mb", at + d * len * 0.2, at + d * len * 0.35 + side * len * 0.6, len * 0.15, len * 0.02)
		elseif motif == "sun" then
			b:cone("trim", at, at + d * len, len * 0.2, len * 0.02)
			b:ball("gem", at + d * len * 0.18, Vector3.one * len * 0.34)
			b:cone("trim", at + side * len * 0.12, at + d * len * 0.62 + side * len * 0.42, len * 0.12, len * 0.015)
			b:cone("trim", at - side * len * 0.12, at + d * len * 0.62 - side * len * 0.42, len * 0.12, len * 0.015)
		elseif motif == "ice" then
			b:cone("ma", at, at + d * len * 0.6, len * 0.17, len * 0.2)
			b:cone("ma", at + d * len * 0.6, at + d * len * 1.15, len * 0.2, len * 0.015)
			b:cone("gem", at + side * len * 0.12, at + d * len * 0.7 + side * len * 0.42, len * 0.12, len * 0.015)
			b:cone("mb", at - side * len * 0.12, at + d * len * 0.55 - side * len * 0.4, len * 0.12, len * 0.015)
		elseif motif == "ember" then
			b:cone("trim", at, at + d * len * 0.75, len * 0.26, len * 0.13)
			b:cone("gem", at + d * len * 0.6, at + d * len * 1.15, len * 0.14, len * 0.015)
			b:cone("trim", at + side * len * 0.1, at + d * len * 0.55 + side * len * 0.35, len * 0.15, len * 0.02)
		elseif motif == "star" then
			b:cone("mb", at, at + d * len * 0.35, len * 0.08, len * 0.07)
			b:cone("gem", at + d * len * 0.66, at + d * len * 0.3, len * 0.21, len * 0.015)
			b:cone("gem", at + d * len * 0.66, at + d * len * 1.15, len * 0.21, len * 0.015)
		elseif motif == "candy" then
			for k = 0, 3 do
				b:cone(if k % 2 == 0 then "ma" else "mb", at + d * len * k * 0.2, at + d * len * (k + 1) * 0.2, len * 0.13, len * 0.13)
			end
			b:cone("ma", at + d * len * 0.8, at + d * len * 0.98 + side * len * 0.2, len * 0.13, len * 0.13)
			b:cone("mb", at + d * len * 0.98 + side * len * 0.2, at + d * len * 0.8 + side * len * 0.42, len * 0.13, len * 0.12)
		else
			b:cone("trim", at, at + d * len * 0.35, len * 0.1, len * 0.12)
			b:ball(if math.floor(at.Z * 7) % 2 == 0 then "ma" else "mb", at + d * len * 0.62, Vector3.one * len * 0.6)
			b:ball("gem", at + d * len * 0.98, Vector3.one * len * 0.24)
		end
	end

	-- Glowing runes down the sides, and a magic band on every ankle.
	local paint = "rune"
	b.tag = ""
	if not i.shelled and i.kind ~= "serpent" then
		b:both(function(s: number)
			for n = 0, 2 do
				local u = if i.kind == "quad" or i.kind == "fins" then 0.05 + n * 0.26 else -0.35 + n * 0.32
				local last: Vector3? = nil
				for k = 0, 3 do
					local p = i.flank(s, u + (k % 2) * 0.09, 0.62 + k * 0.27)
					if last then
						b:cone(paint, last, p, W * (0.062 - k * 0.007), W * (0.054 - k * 0.009))
					end
					last = p
				end
			end
			if rarity >= 4 then -- a sigil on the shoulder
				for k = 0, 5 do
					local a0, a1 = k / 6 * math.pi * 2, (k + 1) / 6 * math.pi * 2
					local function at(a: number): Vector3
						return if i.kind == "quad" or i.kind == "fins" then i.flank(s, -0.52 + math.cos(a) * 0.12, 1.12 + math.sin(a) * 0.25) + v(s * W * 0.1, 0, 0) else i.flank(s, 0.62 + math.cos(a) * 0.12, 1.1 + math.sin(a) * 0.2)
					end
					b:cone("rune", at(a0), at(a1), W * 0.026, W * 0.026)
				end
			end
		end)
	end

	-- Head: a gem on the brow, themed horns, and a crown for the rarest.
	for _, leg in i.ankles or {} do
		b.tag = leg.tag
		for k = 0, 7 do
			local a0, a1 = k / 8 * math.pi * 2, (k + 1) / 8 * math.pi * 2
			b:cone(if rarity >= 4 then "trim" else "rune", leg.at + v(math.cos(a0), 0, math.sin(a0)) * leg.r, leg.at + v(math.cos(a1), 0, math.sin(a1)) * leg.r, leg.r * 0.16, leg.r * 0.16)
		end
		b:ball("gem", leg.at - v(0, 0, leg.r * 1.02), Vector3.one * leg.r * 0.46)
	end
	b.tag = "H"
	do
		b:cone("gem", i.brow + v(0, R * 0.2, -R * 0.02), i.brow + v(0, -R * 0.12, -R * 0.12), R * 0.12, R * 0.02)
		b:cone("trim", i.brow + v(-R * 0.3, R * 0.2, R * 0.06), i.brow + v(0, R * 0.02, -R * 0.06), R * 0.055, R * 0.055)
		b:cone("trim", i.brow + v(R * 0.3, R * 0.2, R * 0.06), i.brow + v(0, R * 0.02, -R * 0.06), R * 0.055, R * 0.055)
	end
	if not i.horns then
		b:both(function(s: number)
			grow(i.top + v(s * R * 0.42, -R * 0.12, R * 0.05), v(s * 0.45, 1, 0.25), R * (0.86 + rarity * 0.03))
		end)
	else
		b:both(function(s: number)
			grow(i.top + v(s * R * 0.78, -R * 0.35, R * 0.35), v(s * 1, 0.55, 0.55), R * 0.55)
		end)
	end
	if rarity >= 7 then
		for k = -2, 2 do
			b:cone("trim", i.top + v(k * R * 0.17, -R * 0.02, -R * 0.42), i.top + v(k * R * 0.24, R * (0.62 - math.abs(k) * 0.12), -R * 0.5), R * 0.11, R * 0.015)
		end
	end

	-- Back and shoulders.
	b.tag = ""
	if not i.backed or rarity >= 6 then
		for n, p in i.back do
			local size = W * (0.34 + rarity * 0.008) * (1 - math.abs(n - 2) * 0.13)
			if i.kind == "quad" or i.kind == "fins" then
				grow(p - v(0, W * 0.06, 0), v(if n % 2 == 0 then 0.25 else -0.25, 1, 0.45), size)
			else
				grow(p, v(if n % 2 == 0 then 0.3 else -0.3, 0.75, 1), size)
			end
		end
	end
	if rarity >= 5 and i.kind ~= "serpent" and i.kind ~= "floaty" and i.kind ~= "bug" then
		b:both(function(s: number) -- layered shoulder armour with a gem
			local p = i.shoulder * v(s, 1, 1)
			for k = 0, 2 do
				b:ball(if k == 1 then "ma" else "trim", p + v(s * W * 0.05 * k, -W * 0.1 * k, 0), v(W * 0.34, W * 0.17, W * 0.46), CFrame.Angles(0, 0, s * (-0.55 - k * 0.22)))
			end
			b:ball("gem", p + v(s * W * 0.12, W * 0.06, 0), Vector3.one * W * 0.13)
			grow(p + v(s * W * 0.04, W * 0.04, W * 0.1), v(s * 0.9, 0.8, 0.5), W * 0.3)
		end)
		b:ball("trim", i.chest, v(W * 0.34, W * 0.34, W * 0.16))
		b:ball("gem", i.chest + v(0, 0, -W * 0.06), v(W * 0.2, W * 0.24, W * 0.14))
	end

	-- Spirit wings for the great beasts that have none.
	if rarity >= 7 and not i.wings then
		b:both(function(s: number)
			local o = i.wingAt * v(s, 1, 1)
			b.tag = if s < 0 then "WL" else "WR"
			b.joints[b.tag] = o
			for k = 0, 4 do
				local a = 0.95 - k * 0.32
				b:cone(if k % 2 == 0 then "gem" else "ma", o, o + v(s * math.cos(a), math.sin(a), 0.42) * W * (1.25 - k * 0.12), W * 0.1, W * 0.02)
			end
		end)
	end

	-- A spiked disc of light turning behind the head, and shards that circle the body.
	if rarity >= 6 then
		b.tag = "O"
		local hub = i.head + v(0, R * 0.35, R * 0.95)
		b.joints.O = hub
		local function on(a: number, far: number): Vector3
			return hub + v(math.cos(a), math.sin(a), 0) * R * far
		end
		for k = 0, 23 do
			local a0, a1 = k / 24 * math.pi * 2, (k + 1) / 24 * math.pi * 2
			b:cone(if k % 3 == 0 then "trim" else "gem", on(a0, 1.75), on(a1, 1.75), R * 0.075, R * 0.075)
		end
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			b:cone("gem", on(a, 1.7), on(a, if k % 2 == 0 then 2.55 else 2.15), R * 0.15, R * 0.012)
			b:ball("trim", on(a, 1.76), Vector3.one * R * 0.24)
		end
	end
	if rarity >= 7 then
		b.tag = "C"
		b.joints.C = i.center
		local count = if rarity >= 8 then 5 else 3
		for k = 1, count do
			local a = k / count * math.pi * 2
			local p = i.center + v(math.cos(a) * W * 1.35, math.sin(a * 2) * W * 0.18 + W * 0.1, math.sin(a) * math.max(W, i.L * 0.62) * 1.15)
			b:cone("gem", p, p + v(0, W * 0.27, 0), W * 0.1, W * 0.01)
			b:cone("gem", p, p - v(0, W * 0.2, 0), W * 0.1, W * 0.01)
			b:ball("trim", p, v(W * 0.24, W * 0.05, W * 0.24))
		end
	end
	b.tag = ""
	return b
end

local GOLD, IVORY, PINK = rgb(255, 204, 72), rgb(255, 242, 214), rgb(255, 156, 170)

-- id = the egg it hatches from (zone, rarity).
local LIST: { { any } } = {
	-- Sunny Meadow
	{ "z1r1", "Daisy Bunny", function() return quad({ nose = PINK, body = rgb(255, 250, 238), belly = rgb(255, 255, 255), inner = PINK, tuft = rgb(255, 224, 96), cheek = PINK }, { length = 2, leg = 0.55, width = 1.6, head = 1.05, ears = "long", tail = "puff", cheeks = true, snout = 0.2, eye = 0.27, face = "bunny" }) end },
	{ "z1r2", "Clover Lamb", function() return quad({ nose = rgb(255, 170, 170), body = rgb(92, 74, 78), belly = rgb(112, 92, 94), accent = rgb(150, 222, 124), tuft = rgb(150, 222, 124) }, { length = 2.1, leg = 0.85, width = 1.5, head = 0.8, ears = "flop", tail = "puff", back = "wool", snout = 0.35, eye = 0.29, face = "lamb" }) end },
	{ "z1r3", "Honey Bear", function() return biped({ body = rgb(255, 178, 64), belly = rgb(255, 230, 160), inner = rgb(255, 230, 160) }, { ears = "round" }) end },
	{ "z1r4", "Sunflower Lion", function() return quad({ nose = rgb(150, 70, 60), body = rgb(222, 150, 74), belly = rgb(250, 212, 148), mane = rgb(255, 208, 52), mane2 = rgb(255, 160, 36), tuft = rgb(255, 178, 40), inner = rgb(250, 212, 148) }, { mane = "petal", tail = "thin", ears = "round", head = 1, face = "panther" }) end },
	{ "z1r5", "Golden Stag", function() return quad({ body = rgb(196, 124, 70), belly = rgb(255, 232, 196), horn = GOLD, spot = rgb(255, 236, 206), inner = rgb(255, 232, 196), tuft = WHITE, sock = rgb(96, 60, 46) }, { leg = 1.75, legR = 0.21, width = 1.45, neck = 0.95, head = 0.78, horns = "antler", hornLen = 1.75, ears = "flop", tail = "puff", spots = 9, sock = true, face = "deer", muzzle = 0.6, eyeX = 0.6 }) end },
	{ "z1r6", "Thunder Unicorn", function() return quad({ body = rgb(98, 96, 190), belly = rgb(158, 156, 232), mane = { rgb(255, 236, 92) }, tuft = { rgb(255, 236, 92) }, horn = { rgb(255, 250, 190) }, inner = rgb(158, 156, 232), sock = rgb(255, 226, 90) }, { leg = 1.7, legR = 0.24, width = 1.5, neck = 1.1, head = 0.82, unicorn = true, crest = 1.25, tail = "hair", tailLen = 1.35, ears = "point", snout = 0.75, sock = true, face = "horse", eyeX = 0.62, eyeY = 0.3 }) end },
	{ "z1r7", "Moon Fox", function() return quad({ body = rgb(66, 74, 146), belly = rgb(206, 230, 255), tuft = { rgb(150, 240, 255) }, inner = { rgb(150, 240, 255) }, glow = { rgb(150, 240, 255) }, spot = { rgb(150, 240, 255) }, sock = rgb(34, 38, 86) }, { leg = 1.1, legR = 0.22, width = 1.35, ears = "point", tail = "brush", tails = 5, tailLen = 1.25, snout = 0.7, head = 0.88, spots = 6, sock = true, face = "dog", muzzle = 0.55 }) end },
	{ "z1r8", "Evergarden Dragon", function() return quad({ body = rgb(94, 190, 112), belly = rgb(255, 244, 200), wing = rgb(255, 158, 190), wing2 = rgb(255, 206, 224), horn = GOLD, accent = rgb(255, 132, 172), mane = GOLD }, { length = 3, leg = 1.15, legR = 0.34, width = 1.85, neck = 1.7, reach = 0.35, head = 0.95, horns = "back", hornLen = 1.25, wings = "feather", span = 3.3, tail = "thick", tailTip = true, tailLen = 1.25, back = "spikes", claws = 0.5, snout = 0.7, face = "dragon", muzzle = 0.62, jawWide = 1.1, frill = "wing" }) end },
	-- Clay Canyon
	{ "z2r1", "Clay Armadillo", function() return quad({ nose = PINK, body = rgb(232, 164, 124), belly = rgb(255, 212, 178), accent = rgb(198, 108, 72), plate = rgb(238, 150, 100), inner = PINK }, { length = 2.1, leg = 0.45, width = 1.55, head = 0.72, ears = "point", back = "shell", tail = "thick", tailLen = 0.6, snout = 0.8, face = "tube", eye = 0.2, eyeX = 0.6 }) end },
	{ "z2r2", "Cactus Hedgehog", function() return quad({ body = rgb(250, 220, 176), belly = rgb(255, 240, 212), accent = rgb(84, 180, 104), inner = PINK, cheek = PINK }, { length = 2, leg = 0.4, width = 1.6, head = 0.92, ears = "round", back = "quills", cheeks = true, snout = 0.5, face = "hedgehog" }) end },
	{ "z2r3", "Bone Brute", function() return biped({ glow = { rgb(90, 255, 230) }, body = rgb(178, 142, 106), belly = IVORY, accent = IVORY, tooth = WHITE, horn = IVORY, sock = IVORY }, { size = 0.95, horns = "back", crystals = true, sock = true, mood = "fierce", fists = 0.75, face = "skull" }) end },
	{ "z2r4", "Jewel Scarab", function() return bug({ body = rgb(34, 84, 104), belly = rgb(66, 140, 156), accent = rgb(38, 190, 176), plate = GOLD, leg = rgb(28, 54, 72), horn = GOLD }, { shell = true, nose = true }) end },
	{ "z2r5", "Sand Cobra", function() return serpent({ body = rgb(230, 178, 98), belly = rgb(255, 236, 190), accent = rgb(176, 98, 56), glow = { rgb(255, 214, 88) }, tooth = WHITE }, { hood = true, mood = "fierce" }) end },
	{ "z2r6", "Sun Sphinx", function() return quad({ nose = rgb(150, 70, 60), body = rgb(222, 168, 92), belly = rgb(255, 228, 170), horn = IVORY, mane = rgb(44, 84, 170), mane2 = GOLD, wing = rgb(206, 72, 52), wing2 = GOLD, tuft = GOLD, inner = PINK }, { length = 2.8, mane = "fur", wings = "feather", span = 2.7, tail = "thin", ears = "round", claws = 0.3, face = "panther" }) end },
	{ "z2r7", "Mirage Djinn", function() return floaty({ body = rgb(108, 226, 214), belly = rgb(186, 250, 240), mane = rgb(250, 150, 92), gold = GOLD }, { arms = true }) end },
	{ "z2r8", "Canyon Thunderbird", function() return bird({ body = rgb(176, 62, 48), belly = rgb(255, 214, 132), wing = rgb(255, 178, 62), wing2 = rgb(60, 188, 196), horn = GOLD, mane = { rgb(255, 232, 110) } }, { size = 1.15, wings = 3.4, crest = 0.75, fan = 0.55, tailLen = 0.7, hook = 0.22, mood = "fierce", horns = "spike", bill = 0.5, billDeep = 0.34 }) end },
	-- Frost Hollow
	{ "z3r1", "Snow Seal", function() return quad({ body = rgb(224, 238, 250), belly = WHITE, cheek = rgb(178, 212, 240) }, { length = 2.7, leg = 0, width = 1.75, head = 1.05, neck = 0.35, fins = true, snout = 0.25, eye = 0.3, cheeks = true, face = "seal", eyeX = 0.6 }) end },
	{ "z3r2", "Frost Fox", function() return quad({ body = rgb(158, 214, 246), belly = WHITE, tuft = WHITE, inner = WHITE, sock = rgb(86, 142, 196) }, { leg = 0.85, legR = 0.22, width = 1.35, ears = "point", tail = "brush", tailLen = 1.2, snout = 0.65, sock = true, face = "dog", muzzle = 0.42 }) end },
	{ "z3r3", "Royal Penguin", function() return bird({ body = rgb(50, 64, 98), belly = WHITE, wing = rgb(40, 52, 84), wing2 = rgb(40, 52, 84), horn = rgb(255, 166, 58), gold = GOLD }, { mask = true, crown = true, fan = 0.1, tailLen = -0.5, bill = 0.75, billDeep = 0.2 }) end },
	{ "z3r4", "Ice Bear", function() return quad({ tuft = IVORY, body = rgb(206, 232, 250), belly = WHITE, accent = rgb(104, 192, 246), inner = rgb(150, 196, 230), horn = rgb(96, 128, 168) }, { length = 3, leg = 0.95, legR = 0.42, width = 2.2, head = 1.05, ears = "round", back = "crystals", spike = 0.95, claws = 0.3, tail = "puff", face = "bear" }) end },
	{ "z3r5", "Woolly Mammoth", function() return quad({ body = rgb(146, 94, 68), belly = rgb(178, 122, 88), accent = rgb(118, 72, 54), horn = IVORY, tuft = rgb(118, 72, 54) }, { length = 2.9, leg = 1.05, legR = 0.45, width = 2.25, head = 1.15, trunk = true, ears = "big", back = "wool", tail = "thin", tailLen = 0.6 }) end },
	{ "z3r6", "Aurora Wolf", function() return quad({ body = rgb(58, 72, 132), belly = rgb(176, 204, 246), mane = { rgb(92, 255, 192) }, mane2 = { rgb(188, 128, 255) }, tuft = { rgb(92, 255, 192) }, inner = { rgb(188, 128, 255) }, horn = WHITE, tooth = WHITE }, { length = 2.8, leg = 1.35, legR = 0.27, width = 1.6, head = 0.95, ears = "point", mane = "fur", tail = "brush", tailLen = 1.35, snout = 0.85, mood = "fierce", fangs = 0.2, claws = 0.3, face = "dog", muzzle = 0.85 }) end },
	{ "z3r7", "Yeti Titan", function() return biped({ body = rgb(126, 176, 222), belly = rgb(200, 228, 248), accent = rgb(240, 250, 255), horn = rgb(72, 92, 142), tooth = WHITE, sock = rgb(96, 142, 198) }, { size = 1.15, shaggy = true, horns = "ram", hornLen = 1.45, fangs = 0.42, fists = 1.35, sock = true, mood = "fierce", face = "beast" }) end },
	{ "z3r8", "Winter Wyrm", function() return quad({ body = rgb(218, 240, 255), belly = rgb(166, 210, 250), wing = rgb(128, 196, 255), horn = rgb(92, 150, 236), accent = { rgb(156, 236, 255) }, tooth = WHITE }, { length = 3.1, leg = 1.2, legR = 0.35, width = 1.85, neck = 1.9, reach = 0.45, head = 0.98, horns = "back", hornLen = 1.5, wings = "bat", span = 3.5, tail = "thick", tailTip = true, tailLen = 1.35, back = "crystals", spike = 0.8, claws = 0.5, snout = 0.9, mood = "fierce", fangs = 0.25, face = "dragon", muzzle = 1.05, jawWide = 0.85, chinSpikes = true, noseHorn = 0.5 }) end },
	-- Ember Rift
	{ "z4r1", "Coal Pup", function() return quad({ body = rgb(78, 72, 84), belly = rgb(124, 116, 128), inner = rgb(255, 146, 80), tuft = { rgb(255, 146, 60) }, spot = { rgb(255, 126, 50) } }, { length = 2.1, leg = 0.7, width = 1.45, head = 1, ears = "flop", tail = "thin", tailLen = 0.7, spots = 6, eye = 0.28, face = "pup" }) end },
	{ "z4r2", "Ember Salamander", function() return quad({ body = rgb(240, 98, 46), belly = rgb(255, 208, 120), accent = { rgb(255, 196, 66) }, spot = rgb(255, 178, 60) }, { length = 3, leg = 0.45, width = 1.4, head = 0.95, tail = "thick", tailTip = true, tailLen = 1.15, spots = 9, snout = 0.45, eye = 0.29, neck = 0.15, face = "wide", eyeX = 0.7, eyeY = 0.42, eyeZ = 0.62 }) end },
	{ "z4r3", "Obsidian Panther", function() return quad({ nose = rgb(150, 112, 214), body = rgb(52, 44, 70), belly = rgb(82, 70, 108), accent = rgb(150, 112, 214), inner = rgb(150, 112, 214), glow = { rgb(206, 140, 255) }, tuft = rgb(150, 112, 214), horn = rgb(196, 170, 240) }, { length = 2.9, leg = 1.15, legR = 0.28, width = 1.45, head = 0.88, ears = "point", tail = "thin", tailLen = 1.25, back = "crystals", spike = 0.6, mood = "glow", claws = 0.35, face = "panther" }) end },
	{ "z4r4", "Magma Turtle", function() return quad({ body = rgb(126, 84, 78), belly = rgb(168, 118, 100), accent = rgb(62, 46, 52), plate = { rgb(255, 128, 42) }, horn = rgb(62, 46, 52) }, { length = 2.7, leg = 0.55, legR = 0.4, width = 2, head = 0.9, back = "shell", tail = "thick", tailLen = 0.5, reach = 0.3, claws = 0.25, snout = 0.35, face = "turtle", eyeX = 0.6, eyeY = 0.36, eyeZ = 0.82 }) end },
	{ "z4r5", "Fire Drake", function() return quad({ body = rgb(198, 48, 48), belly = rgb(255, 190, 112), wing = rgb(255, 128, 54), horn = rgb(66, 46, 54), accent = rgb(255, 156, 60), tooth = WHITE }, { length = 2.8, leg = 1.1, legR = 0.32, width = 1.7, neck = 1.35, reach = 0.25, head = 0.92, horns = "back", hornLen = 1.1, wings = "bat", span = 2.8, tail = "thick", tailTip = true, tailLen = 1.15, back = "spikes", claws = 0.4, snout = 0.8, fangs = 0.2, face = "dragon", muzzle = 0.85, noseHorn = 0.85, frill = "accent" }) end },
	{ "z4r6", "Volcano Golem", function() return biped({ body = rgb(90, 66, 70), belly = rgb(116, 84, 84), accent = rgb(62, 44, 50), glow = { rgb(255, 122, 34) }, horn = rgb(50, 36, 42), sock = rgb(62, 44, 50), tooth = { rgb(255, 176, 74) } }, { size = 1.15, vents = true, fists = 1.55, sock = true, horns = "bull", hornLen = 1.2, mood = "glow", fangs = 0.35, face = "lava" }) end },
	{ "z4r7", "Ashwing Phoenix", function() return bird({ body = rgb(222, 72, 40), belly = rgb(255, 190, 84), wing = { rgb(255, 136, 42) }, wing2 = { rgb(255, 214, 90) }, horn = rgb(72, 48, 56), mane = { rgb(255, 222, 104) } }, { size = 1.1, wings = 3.5, crest = 0.95, fan = 0.5, tailLen = 1.7, tailUp = 0.35, neck = 0.3, bill = 0.5 }) end },
	{ "z4r8", "Sunforge Griffin", function() return quad({ body = rgb(236, 178, 72), belly = rgb(255, 240, 200), mane = rgb(255, 250, 236), mane2 = rgb(255, 224, 140), wing = rgb(255, 250, 236), wing2 = { rgb(255, 186, 62) }, horn = rgb(255, 146, 44), tuft = { rgb(255, 170, 54) }, inner = IVORY }, { length = 3, leg = 1.45, legR = 0.34, width = 1.85, neck = 0.9, head = 0.98, beak = true, mane = "fur", ears = "point", wings = "feather", span = 3.7, tail = "thin", tailLen = 1.3, claws = 0.6, mood = "fierce" }) end },
	-- Star Core
	{ "z5r1", "Moonrock Cub", function() return quad({ nose = PINK, body = rgb(186, 186, 208), belly = rgb(222, 222, 238), inner = PINK, spot = rgb(142, 142, 170), tuft = rgb(142, 142, 170) }, { length = 1.8, leg = 0.45, width = 1.4, head = 1, ears = "big", tail = "thin", tailLen = 0.9, spots = 6, eye = 0.27, face = "mouse" }) end },
	{ "z5r2", "Comet Cat", function() return quad({ nose = PINK, body = rgb(78, 118, 216), belly = rgb(196, 226, 255), inner = PINK, tuft = { rgb(172, 240, 255) }, spot = { rgb(255, 246, 180) }, sock = WHITE }, { length = 2.3, leg = 0.95, legR = 0.21, width = 1.3, ears = "point", tail = "brush", tailLen = 1.3, snout = 0.25, spots = 6, eye = 0.28, sock = true, face = "cat" }) end },
	{ "z5r3", "Ringworld Whale", function() return quad({ body = rgb(86, 112, 196), belly = rgb(236, 206, 164), ring = rgb(236, 178, 118), spot = rgb(130, 160, 232) }, { length = 3.6, leg = 0, width = 2.1, head = 1.15, neck = 0, fins = true, ring = true, spots = 8, snout = 0.35, face = "whale", eyeX = 0.92, eyeY = 0.12, eyeZ = 0.5, eye = 0.2 }) end },
	{ "z5r4", "Nebula Jelly", function() return floaty({ body = rgb(150, 88, 224), belly = rgb(255, 158, 224), accent = rgb(255, 130, 214), mane = rgb(116, 200, 255), glow = { rgb(255, 224, 250) } }, {}) end },
	{ "z5r5", "Eclipse Raven", function() return bird({ body = rgb(46, 36, 62), belly = rgb(76, 60, 98), wing = rgb(38, 28, 52), wing2 = { rgb(255, 176, 62) }, horn = GOLD, mane = { rgb(255, 188, 72) }, glow = { rgb(255, 196, 84) } }, { wings = 3, crest = 0.5, fan = 0.42, tailLen = 0.6, hook = 0.15, mood = "glow", bill = 0.8, billDeep = 0.26 }) end },
	{ "z5r6", "Quasar Serpent", function() return serpent({ body = rgb(52, 48, 140), belly = rgb(128, 226, 255), accent = { rgb(255, 106, 214) }, horn = { rgb(120, 236, 255) }, glow = { rgb(255, 255, 255) }, tooth = WHITE, wing = rgb(110, 80, 214) }, { horns = "antler", hornLen = 0.95, stars = true, mood = "fierce" }) end },
	{ "z5r7", "Void Hydra", function() return serpent({ body = rgb(40, 26, 68), belly = rgb(122, 62, 190), accent = { rgb(190, 96, 255) }, horn = rgb(206, 180, 255), glow = { rgb(226, 150, 255) }, tooth = WHITE }, { size = 1.1, heads = 3, horns = "back", hornLen = 0.85, mood = "glow", stars = true }) end },
	{ "z5r8", "Genesis Dragon", function() return quad({ body = rgb(255, 252, 244), belly = rgb(255, 226, 150), wing = rgb(255, 255, 255), wing2 = { rgb(140, 224, 255) }, horn = GOLD, accent = { rgb(255, 170, 226) }, mane = GOLD, mane2 = { rgb(140, 224, 255) } }, { length = 3.2, leg = 1.35, legR = 0.35, width = 1.9, neck = 2.05, reach = 0.4, head = 1, horns = "antler", hornLen = 1.3, wings = "feather", span = 4.1, tail = "thick", tailTip = true, tailLen = 1.45, back = "spikes", spike = 0.9, claws = 0.5, snout = 0.75, crest = 0.9, face = "dragon", muzzle = 0.95, jawWide = 0.8, tendrils = "mane" }) end },
	-- Candy Cane Lane
	{ "z6r1", "Gumdrop Bunny", function() return quad({ nose = rgb(255, 90, 130), body = rgb(120, 226, 150), belly = rgb(214, 255, 214), inner = PINK, tuft = rgb(255, 120, 150), cheek = PINK, spot = rgb(255, 255, 255) }, { length = 2, leg = 0.55, width = 1.65, head = 1.05, ears = "long", tail = "puff", cheeks = true, snout = 0.2, eye = 0.27, spots = 9, face = "bunny" }) end },
	{ "z6r2", "Peppermint Cat", function() return quad({ nose = rgb(255, 120, 140), body = rgb(255, 252, 250), belly = WHITE, inner = rgb(232, 52, 66), tuft = rgb(232, 52, 66), spot = rgb(232, 52, 66), sock = rgb(232, 52, 66) }, { length = 2.3, leg = 0.9, legR = 0.22, width = 1.35, ears = "point", tail = "brush", tailLen = 1.2, snout = 0.25, spots = 10, eye = 0.28, sock = true, face = "cat" }) end },
	{ "z6r3", "Cookie Bear", function() return biped({ body = rgb(192, 116, 58), belly = rgb(236, 172, 104), inner = rgb(255, 250, 240), accent = rgb(255, 250, 240), sock = rgb(255, 250, 240) }, { ears = "round", sock = true, face = "cookie" }) end },
	{ "z6r4", "Jingle Reindeer", function() return quad({ body = rgb(156, 96, 58), belly = rgb(255, 230, 190), horn = GOLD, nose = { rgb(255, 60, 50) }, inner = rgb(255, 230, 190), tuft = WHITE, sock = rgb(226, 48, 58), accent = rgb(226, 48, 58) }, { leg = 1.6, legR = 0.24, width = 1.55, neck = 0.85, head = 0.85, horns = "antler", hornLen = 1.65, ears = "flop", tail = "puff", nose = true, sock = true, back = "plates", face = "deer", muzzle = 0.45, eyeX = 0.6 }) end },
	{ "z6r5", "Snowcone Owl", function() return bird({ body = rgb(120, 196, 255), belly = WHITE, wing = rgb(255, 128, 190), wing2 = rgb(255, 224, 110), horn = rgb(255, 170, 60), mane = rgb(255, 128, 190) }, { size = 1.15, mask = true, wings = 2.6, crest = 0.5, fan = 0.35, horns = "spike", bill = 0.16, billDeep = 0.22, hook = 0.2 }) end },
	{ "z6r6", "Nutcracker Ram", function() return quad({ body = rgb(214, 40, 56), belly = rgb(255, 240, 220), horn = GOLD, accent = rgb(32, 64, 150), tuft = WHITE, inner = PINK, sock = rgb(34, 30, 44), tooth = WHITE }, { length = 2.7, leg = 1.2, legR = 0.33, width = 1.95, head = 1, horns = "ram", hornLen = 1.6, ears = "flop", tail = "puff", back = "plates", mood = "fierce", sock = true, face = "ram", eyeX = 0.6, eyeY = 0.32 }) end },
	{ "z6r7", "Gingerbread Golem", function() return biped({ body = rgb(176, 100, 48), belly = rgb(214, 144, 78), accent = rgb(255, 92, 128), horn = rgb(255, 250, 240), sock = rgb(255, 250, 240), tooth = WHITE }, { size = 1.2, crystals = true, fists = 1.5, sock = true, horns = "bull", hornLen = 1.2, mood = "fierce", fangs = 0.35, face = "cookie", wavy = true }) end },
	{ "z6r8", "Sugarplum Dragon", function() return quad({ body = rgb(150, 84, 214), belly = rgb(255, 214, 240), wing = rgb(255, 120, 190), wing2 = rgb(255, 214, 236), horn = WHITE, accent = { rgb(255, 130, 200) }, tooth = WHITE, mane = WHITE }, { length = 3.1, leg = 1.2, legR = 0.35, width = 1.9, neck = 1.8, reach = 0.4, head = 1, horns = "ram", hornLen = 1.4, wings = "feather", span = 3.6, tail = "thick", tailTip = true, tailLen = 1.35, back = "spikes", spike = 0.9, claws = 0.5, snout = 0.75, face = "dragon", muzzle = 0.42, jawWide = 1.05, frill = "wing2" }) end },
	-- Snowglobe crate
	{ "z7r1", "Ornament Crab", function() return bug({ body = rgb(220, 40, 54), belly = rgb(255, 150, 140), accent = GOLD, plate = WHITE, leg = rgb(170, 26, 42), horn = GOLD }, { claws = true, shell = true }) end },
	{ "z7r2", "Mitten Seal", function() return quad({ body = rgb(70, 178, 122), belly = WHITE, cheek = PINK, spot = rgb(236, 60, 70) }, { length = 2.7, leg = 0, width = 1.75, head = 1.05, neck = 0.35, fins = true, snout = 0.25, eye = 0.3, cheeks = true, spots = 10, face = "seal", eyeX = 0.6 }) end },
	{ "z7r3", "Tinsel Fox", function() return quad({ body = rgb(226, 52, 60), belly = WHITE, tuft = { rgb(255, 226, 120) }, inner = WHITE, sock = rgb(40, 110, 72), glow = { rgb(255, 226, 120) } }, { leg = 1, legR = 0.22, width = 1.35, ears = "point", tail = "brush", tails = 3, tailLen = 1.3, snout = 0.65, sock = true, face = "dog", muzzle = 0.68 }) end },
	{ "z7r4", "Sleigh Bear", function() return quad({ body = rgb(250, 250, 255), belly = WHITE, accent = rgb(206, 34, 50), inner = PINK, horn = GOLD, tuft = WHITE, sock = rgb(40, 130, 78) }, { length = 3, leg = 0.95, legR = 0.42, width = 2.25, head = 1.08, ears = "round", back = "plates", claws = 0.25, tail = "puff", sock = true, face = "bear" }) end },
	{ "z7r5", "Chimney Phoenix", function() return bird({ body = rgb(150, 40, 44), belly = rgb(255, 206, 120), wing = { rgb(255, 150, 60) }, wing2 = rgb(56, 150, 88), horn = GOLD, mane = { rgb(255, 226, 120) } }, { size = 1.15, wings = 3.4, crest = 0.9, fan = 0.5, tailLen = 1.5, tailUp = 0.3, neck = 0.3, bill = 0.35, billDeep = 0.36, hook = 0.3 }) end },
	{ "z7r6", "Polaris Serpent", function() return serpent({ body = rgb(24, 70, 130), belly = rgb(170, 240, 255), accent = { rgb(120, 236, 255) }, horn = { rgb(255, 250, 200) }, glow = { rgb(255, 250, 200) }, tooth = WHITE, wing = rgb(150, 214, 255) }, { size = 1.1, horns = "antler", hornLen = 1.1, stars = true, wings = 2.8, mood = "glow" }) end },
	-- The guardians
	{ "boss1", "Burrowback", function() return quad({ body = rgb(134, 92, 74), belly = rgb(206, 160, 122), accent = rgb(230, 148, 92), horn = IVORY, nose = rgb(255, 142, 150), tooth = WHITE, inner = PINK }, { length = 3.3, leg = 0.7, legR = 0.5, width = 2.4, head = 1.15, neck = 0.1, ears = "round", back = "plates", tail = "thick", tailLen = 0.5, claws = 1.3, snout = 0.85, nose = true, mood = "fierce", fangs = 0.3, face = "beast" }) end },
	{ "boss2", "Sandsting", function() return bug({ body = rgb(192, 92, 54), belly = rgb(240, 164, 102), accent = rgb(118, 44, 44), leg = rgb(118, 44, 44), horn = IVORY, glow = { rgb(166, 255, 92) } }, { size = 1.15, claws = true, stinger = true, mood = "glow", horns = "spike" }) end },
	{ "boss3", "Frostmaw", function() return quad({ body = rgb(108, 160, 214), belly = rgb(224, 242, 255), mane = rgb(242, 250, 255), mane2 = rgb(178, 216, 246), accent = { rgb(136, 228, 255) }, horn = rgb(66, 86, 142), tooth = WHITE, tuft = WHITE, glow = { rgb(150, 240, 255) }, inner = WHITE }, { length = 3.4, leg = 1.35, legR = 0.45, width = 2.2, head = 1.3, mane = "fur", horns = "ram", hornLen = 1.5, back = "crystals", spike = 1.1, claws = 0.6, fangs = 0.6, snout = 0.9, mood = "glow", tail = "brush", tailLen = 1.2, ears = "point", face = "beast" }) end },
	{ "boss4", "Cinderwyrm", function() return quad({ body = rgb(70, 48, 58), belly = { rgb(255, 128, 40) }, wing = rgb(206, 58, 40), horn = rgb(38, 28, 36), accent = { rgb(255, 170, 56) }, glow = { rgb(255, 226, 110) }, tooth = WHITE }, { length = 3.6, leg = 1.4, legR = 0.45, width = 2.2, neck = 1.9, reach = 0.6, head = 1.2, horns = "bull", hornLen = 1.6, wings = "bat", span = 4.2, tail = "thick", tailTip = true, tailLen = 1.6, back = "spikes", spike = 1.2, claws = 0.7, snout = 1, mood = "glow", fangs = 0.4, face = "dragon", muzzle = 1, jawWide = 1.2, chinSpikes = true }) end },
	{ "boss5", "Astralisk", function() return serpent({ body = rgb(62, 40, 138), belly = { rgb(255, 146, 226) }, accent = { rgb(126, 236, 255) }, horn = { rgb(255, 240, 170) }, wing = rgb(140, 92, 240), glow = { rgb(255, 250, 200) }, tooth = WHITE }, { size = 1.35, hood = true, horns = "antler", hornLen = 1.2, wings = 3.2, stars = true, mood = "glow" }) end },
}

local Creatures = {}
Creatures.Ids = {} :: { string }
Creatures.Names = {} :: { [string]: string }
local makers: { [string]: () -> any } = {}
local cache: { [string]: Spec } = {}
for _, row in LIST do
	table.insert(Creatures.Ids, row[1])
	Creatures.Names[row[1]] = row[2]
	makers[row[1]] = row[3]
end

function Creatures.get(id: string): Spec
	local spec = cache[id]
	if not spec then
		local made = adorn(makers[id](), id)
		local top = 0
		for _, shape in made.shapes do
			local reach = if shape.kind == "ball" then math.max(shape.size.X, shape.size.Y, shape.size.Z) / 2 else shape.size.X
			top = math.max(top, shape.cf.Y + reach)
			if not made.looks[shape.group] then
				error(`{id} has no colour for {shape.group}`)
			end
		end
		spec = { id = id, name = Creatures.Names[id], shapes = made.shapes, looks = made.looks, joints = made.joints, height = top, kind = made.info.kind, coat = coatOf(made.info) } :: any
		cache[id] = spec
	end
	return spec
end

return Creatures
