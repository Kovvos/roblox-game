--!nonstrict
-- Brings a sculpted animal to life in code: joints, walking, and a set of acts for each body type.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelLibrary = require(Shared.ModelLibrary)
local Rig = {}
local cf, ang = CFrame.new, CFrame.Angles
local sin, cos, max, min, abs, pi = math.sin, math.cos, math.max, math.min, math.abs, math.pi

local function ease(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Joints that ride on another joint.
local PARENT = { J = "H", O = "H", FLk = "FL", FRk = "FR", BLk = "BL", BRk = "BR", WLt = "WL", WRt = "WR" }
local FEET = { FL = true, FR = true, BL = true, BR = true }
local BACK = { BL = true, BR = true }
local ORDER = { "H", "T", "FL", "FR", "BL", "BR", "WL", "WR", "A", "C", "J", "O", "FLk", "FRk", "BLk", "BRk", "WLt", "WRt" }

function Rig.new(look, options)
	local model = ModelLibrary.build(look, options)
	local scale = model:GetAttribute("Scale")
	local rig = { model = model, parts = {}, offsets = {}, tags = {}, joints = {}, back = {}, k = scale, kind = ModelLibrary.move(look), turns = {}, base = {}, whole = {} }
	for tag, at in ModelLibrary.joints(look) do
		rig.joints[tag] = cf(at[1] * scale, at[2] * scale, at[3] * scale)
		rig.back[tag] = rig.joints[tag]:Inverse()
	end
	rig.winged = rig.joints.WL ~= nil
	-- How far the body can sink before it sits on the ground.
	rig.drop = if rig.joints.BL then rig.joints.BL.Y / scale else 0
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(rig.parts, part)
			table.insert(rig.offsets, part.CFrame)
			table.insert(rig.tags, (ModelLibrary.split(part.Name)))
		end
	end
	-- Trunks and tusks hang low, so those heads nod less.
	local low = 1e6
	rig.girth = 0
	for i, tag in rig.tags do
		if tag ~= "O" and tag ~= "C" then
			rig.girth = max(rig.girth, abs(rig.offsets[i].X) / scale)
		end
		if tag == "H" then
			low = min(low, rig.offsets[i].Y / scale)
		end
	end
	rig.nod = if rig.joints.H and rig.joints.H.Y > 0 then math.clamp(low / (rig.joints.H.Y / scale) * 0.88, 0.05, 1) else 1
	-- Every joint is one brick with the rest of its bricks welded on, so an animal moves as a handful of pieces.
	local lead, parts, offsets, tags = {}, {}, {}, {}
	for i, part in rig.parts do
		local tag, size = rig.tags[i], part.Size
		if not lead[tag] or size.X * size.Y * size.Z > lead[tag].bulk then
			lead[tag] = { part = part, at = rig.offsets[i], bulk = size.X * size.Y * size.Z }
		end
	end
	for i, part in rig.parts do
		local main = lead[rig.tags[i]]
		if part == main.part then
			table.insert(parts, part)
			table.insert(offsets, main.at)
			table.insert(tags, rig.tags[i])
		else
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = main.part, part, main.at:ToObjectSpace(rig.offsets[i])
			weld.Parent = part
			part.Anchored, part.Massless = false, true
		end
	end
	rig.parts, rig.offsets, rig.tags = parts, offsets, tags
	return rig
end

-- Places every piece. root is an extra move of the whole body, in the animal's own size.
function Rig.apply(rig, at, turns, root, now)
	turns.O = ang(0, 0, now * 0.7)
	turns.C = cf(0, sin(now * 1.6) * 0.14 * rig.k, 0) * ang(0, now * 0.9, 0)
	local base = if root then at * cf(root.Position * rig.k) * root.Rotation else at
	-- Planted feet stay on the grass while the body moves over them.
	local plant = turns.plant or 0
	local ground = if plant > 0 then base:Lerp(at, min(1, plant)) else base
	local whole = rig.whole
	for _, tag in ORDER do
		local joint = rig.joints[tag]
		if joint then
			local up = PARENT[tag]
			local frame = if up and whole[up] then whole[up] elseif FEET[tag] and (rig.kind == "quad" or BACK[tag]) then ground else base
			local turn = turns[tag]
			whole[tag] = if turn then frame * joint * turn * rig.back[tag] else frame
		end
	end
	for i, offset in rig.offsets do
		rig.parts[i].CFrame = (whole[rig.tags[i]] or base) * offset
	end
end

-- 0 to 1, holds, then back to 0, so every act starts and ends in the standing pose.
local function hold(p, rise)
	rise = rise or 0.18
	return min(ease(p / rise), ease((1 - p) / rise))
end
local function wings(t, spread, beat, speed)
	local a = spread + sin(speed) * beat
	local b = sin(speed - 0.9) * beat * 0.7
	t.WL, t.WR = ang(0, 0, -a), ang(0, 0, a)
	t.WLt, t.WRt = ang(0, 0, -b), ang(0, 0, b)
end
local function legs(t, fl, fr, bl, br, kfl, kfr, kbl, kbr)
	t.FL, t.FR, t.BL, t.BR = ang(fl, 0, 0), ang(fr, 0, 0), ang(bl, 0, 0), ang(br, 0, 0)
	t.FLk, t.FRk, t.BLk, t.BRk = ang(kfl or 0, 0, 0), ang(kfr or 0, 0, 0), ang(kbl or 0, 0, 0), ang(kbr or 0, 0, 0)
end

-- Past the mark and back again, which gives a quick move its punch.
local function snap(t)
	t = math.clamp(t, 0, 1) - 1
	return 1 + 2.7 * t ^ 3 + 1.7 * t * t
end
-- Looks at something, holds it, then looks somewhere else, the way real animals do.
local function glance(now)
	local beat = now / 2.7
	local i = math.floor(beat)
	local from, to = sin((i - 1) * 12.99) * 0.5, sin(i * 12.99) * 0.5
	return from + (to - from) * ease((beat - i) * 5)
end

-- Standing: a deep breath, weight rolling from side to side, feet planted. Everything else is layered on this.
local function rest(rig, t, now)
	local breath, lag, sway = sin(now * 2), sin(now * 2 - 0.9), sin(now * 0.85)
	local look = glance(now)
	t.plant = 1
	t.H = ang(lag * 0.055, look, sway * 0.03)
	t.T = ang(lag * 0.07, sin(now * 1.9) * 0.34, 0)
	t.J = ang(-max(0, lag) * 0.05, 0, 0)
	wings(t, 0.04 + breath * 0.02, 0.07, now * 2 - 0.5)
	if rig.kind == "biped" then
		t.FL, t.FR = ang(lag * 0.07, 0, -0.04 - breath * 0.04), ang(lag * 0.07, 0, 0.04 + breath * 0.04)
	end
	return cf(sway * 0.07, breath * 0.055 - 0.03, 0) * ang(breath * 0.012, look * 0.08, -sway * 0.028)
end

-- Mixes the pose in rig.turns with the resting pose. w = 0 is all rest, 1 is all act.
local STILL = CFrame.identity
local function blend(rig, root, w, now)
	if w >= 1 then
		return root
	end
	local base = rig.base
	table.clear(base)
	local stand = rest(rig, base, now)
	for _, tag in ORDER do
		local a, b = base[tag], rig.turns[tag]
		if a or b then
			rig.turns[tag] = (a or STILL):Lerp(b or STILL, w)
		end
	end
	rig.turns.plant = base.plant * (1 - w) + (rig.turns.plant or 0) * w
	return stand:Lerp(root, w)
end

-- phase is how far it has walked, measured in its own body, so feet never skate.
function Rig.walk(rig, at, phase, now, pace, w)
	local t = rig.turns
	table.clear(t)
	local root = rest(rig, t, now)
	t.plant = 0
	local p = phase * 2.6
	local s, c = sin(p), cos(p)
	local big = min(1, 0.55 + (pace or 1) * 0.35)
	if rig.kind == "quad" then
		legs(t, s * 0.62 * big, -s * 0.62 * big, -s * 0.58 * big, s * 0.58 * big, -max(0, c) * 0.85 * big, -max(0, -c) * 0.85 * big, -max(0, -c) * 0.8 * big, -max(0, c) * 0.8 * big)
		t.plant = 0.6
		root = cf(0, abs(c) * 0.17 * big, 0) * ang(sin(p * 2) * 0.05, 0, s * 0.06)
		t.H = ang(sin(p * 2 - 0.9) * 0.12, 0, -s * 0.05)
		t.T = ang(0.1, sin(p + 0.8) * 0.4, 0)
	elseif rig.kind == "biped" then
		legs(t, -s * 0.5, s * 0.5, s * 0.55, -s * 0.55)
		root = cf(0, abs(c) * 0.12, 0) * ang(-0.06, s * 0.09, s * 0.09)
		t.H = ang(0.05, -s * 0.08, -s * 0.06)
	elseif rig.kind == "bird" then
		root = cf(0, abs(s) * 0.4, 0) * ang(-0.1, 0, s * 0.1)
		t.H = ang(c * 0.18, 0, 0)
		wings(t, 0.1, 0.35, p * 2)
	elseif rig.kind == "serpent" then
		root = cf(s * 0.14, 0, 0) * ang(0, s * 0.2, -s * 0.07)
	elseif rig.kind == "bug" then
		root = cf(0, abs(sin(p * 3)) * 0.07, 0) * ang(sin(p * 3) * 0.04, sin(p * 1.5) * 0.08, sin(p * 3 + 1) * 0.06)
	elseif rig.kind == "fins" then
		root = cf(0, abs(s) * 0.34, 0) * ang(c * 0.17, 0, s * 0.05)
		t.H = ang(-c * 0.2, 0, 0)
	else -- floaty
		root = cf(0, s * 0.12, 0) * ang(-0.16, 0, c * 0.08)
	end
	root = blend(rig, root, ease(w or 1), now)
	if rig.kind == "floaty" then
		root = cf(0, 0.25 + sin(now * 1.6) * 0.15, 0) * root
	end
	Rig.apply(rig, at, t, root, now)
end

-- Acts --------------------------------------------------------------------
-- A few strong moves, each built the same way: wind up, hit hard, settle.
-- Each one gets the pose table, progress p (0 to 1), seconds e since it began, and the clock.
local ACTS = {}
function ACTS.roar(rig, t, p, e, now)
	local wind = ease(p / 0.2) * (1 - ease((p - 0.2) / 0.05))
	local out = snap((p - 0.21) / 0.12) * (1 - ease((p - 0.7) / 0.3))
	if p < 0.21 then
		out = 0
	end
	local quake = sin(e * 48) * 0.03 * out * (1 - p)
	t.plant = 1
	t.H = ang((-0.34 * wind + 0.46 * out) * max(0.5, rig.nod) + quake, sin(e * 3) * 0.1 * out, 0)
	t.J = ang(-0.72 * out, 0, 0)
	t.T = ang(0.15 * wind - 0.5 * out, sin(e * 12) * 0.12 * out, 0)
	wings(t, -0.2 * wind + 0.62 * out, 0.06 * out, e * 20)
	if rig.kind == "biped" then
		t.FL, t.FR = ang(-0.4 * wind + 0.35 * out, 0, -0.95 * out), ang(-0.4 * wind + 0.35 * out, 0, 0.95 * out)
	end
	return cf(quake, -0.2 * wind + 0.1 * out, 0.14 * wind - 0.12 * out) * ang(-0.06 * wind + 0.09 * out, 0, quake)
end
function ACTS.stomp(rig, t, p, e, now) -- heaves up and slams both front feet down
	local up = ease((p - 0.08) / 0.34) * (1 - ease((p - 0.5) / 0.07))
	local hit = if p > 0.55 then (1 - ease((p - 0.55) / 0.35)) else 0
	local squat = ease(p / 0.1) * (1 - ease((p - 0.1) / 0.14))
	t.H = ang(-0.2 * squat + 0.1 * up - 0.3 * hit * rig.nod, 0, 0)
	t.J = ang(-0.3 * up, 0, 0)
	t.T = ang(-0.3 * up + 0.2 * hit, 0, 0)
	wings(t, 0.45 * up, 0.05, e * 8)
	if rig.kind == "biped" then
		t.plant = 1 - up
		t.FL, t.FR = ang(1.9 * up, 0, -0.2 * up), ang(1.9 * up, 0, 0.2 * up)
		return cf(0, 0.55 * up - 0.16 * squat - 0.2 * hit, 0) * ang(0.14 * up - 0.14 * hit, 0, 0)
	elseif rig.kind ~= "quad" then
		return cf(0, 0.7 * up - 0.1 * hit, 0) * ang(0.2 * up, 0, 0)
	end
	local tilt = 0.36 * up
	legs(t, 0.35 * up, 0.35 * up, -tilt, -tilt, -0.95 * up, -0.95 * up, 0, 0)
	t.plant = (squat + hit) * (1 - up)
	local z = rig.joints.BL.Z / rig.k
	return cf(0, -0.12 * squat - 0.18 * hit, z) * ang(tilt, 0, 0) * cf(0, 0, -z)
end
function ACTS.jump(rig, t, p, e, now) -- one happy hop
	local crouch = ease(p / 0.2) * (1 - ease((p - 0.2) / 0.08))
	local land = if p > 0.66 then sin(math.clamp((p - 0.66) / 0.34, 0, 1) * pi) else 0
	local air = math.clamp((p - 0.24) / 0.42, 0, 1)
	local up = sin(air * pi)
	if rig.kind == "quad" then
		legs(t, 0.5 * up, 0.5 * up, -0.45 * up, -0.45 * up, -0.7 * up, -0.7 * up, 0.5 * up, 0.5 * up)
	elseif rig.kind == "biped" then
		t.FL, t.FR = ang(0.3 * up, 0, -0.9 * up), ang(0.3 * up, 0, 0.9 * up)
	end
	t.plant = 1 - min(1, up * 6)
	t.H = ang(0.16 * up - 0.16 * (crouch + land) * rig.nod, 0, 0)
	t.T = ang(-0.45 * up, 0, 0)
	wings(t, 0.5 * up, 0.15 * up, e * 18)
	return cf(0, up * 1.05 - 0.2 * crouch - 0.16 * land, 0) * ang(cos(air * pi) * 0.14 * (if air > 0 and air < 1 then 1 else 0), 0, 0)
end
function ACTS.sniff(rig, t, p, e, now) -- nose to the grass, or pecking
	local h = hold(p, 0.16)
	local nod = if rig.kind == "bird" then max(0, sin(e * 8)) * 0.5 else sin(e * 6) * 0.06
	t.plant = 1
	t.H = ang((-0.62 - nod) * h * rig.nod, sin(e * 1.4) * 0.25 * h, 0)
	return cf(0, -0.08 * h, 0) * ang((if rig.kind == "bird" then -0.35 - nod * 0.25 else -0.06 * rig.nod) * h, 0, 0)
end
function ACTS.pound(rig, t, p, e, now) -- drums on its chest
	local h = hold(p, 0.15)
	local s = sin(e * 12)
	t.plant = 1
	t.FL, t.FR = ang((0.95 + s * 0.35) * h, 0, 0.5 * h), ang((0.95 - s * 0.35) * h, 0, -0.5 * h)
	t.H = ang(0.26 * h, s * 0.07 * h, 0)
	t.J = ang(-0.45 * h, 0, 0)
	return cf(s * 0.04 * h, 0.05 * h, 0) * ang(0.07 * h, 0, s * 0.03 * h)
end
function ACTS.fly(rig, t, p, e, now) -- big slow beats that lift it off the grass for a moment
	local h = hold(p, 0.2)
	local beat = e * 8 / rig.k ^ 0.3
	wings(t, 0.2 * h, 0.72 * h, beat)
	t.plant = 1 - min(1, h * 3)
	if rig.kind == "quad" then
		legs(t, 0.25 * h, 0.25 * h, -0.3 * h, -0.3 * h, -0.5 * h, -0.5 * h, 0.3 * h, 0.3 * h)
	end
	t.H = ang(0.1 * h - sin(beat - 0.6) * 0.05 * h, 0, 0)
	t.T = ang(0.15 * h, sin(e * 3) * 0.2, 0)
	return cf(0, h * 1.1 - sin(beat - 0.5) * 0.18 * h, 0) * ang(0.08 * h, 0, 0)
end
function ACTS.strike(rig, t, p, e, now) -- a serpent coils back and snaps forward
	local back = ease(p / 0.45) * (1 - ease((p - 0.45) / 0.06))
	local out = ease((p - 0.45) / 0.06) * (1 - ease((p - 0.56) / 0.4))
	wings(t, 0.4 * back + 0.2 * out, 0.1, e * 10)
	return cf(0, out * 0.1, back * 0.25 - out * 0.7) * ang(back * 0.2 - out * 0.45, 0, 0)
end
function ACTS.sway(rig, t, p, e, now) -- a slow, hypnotic dance
	local h = hold(p, 0.15)
	wings(t, 0.2 * h, 0.12 * h, e * 3)
	return cf(sin(e * 2.2) * 0.2 * h, abs(sin(e * 2.2)) * 0.1 * h, 0) * ang(0, sin(e * 1.1) * 0.35 * h, -sin(e * 2.2) * 0.15 * h)
end

-- What each body type likes to do: { act, seconds, how often }.
Rig.HABITS = {
	quad = { { "roar", 2.4, 2 }, { "stomp", 1.9, 2 }, { "jump", 1.1, 3 }, { "sniff", 3.4, 2 } },
	biped = { { "roar", 2.4, 2 }, { "stomp", 1.9, 3 }, { "pound", 2.2, 3 }, { "jump", 1.2, 1 } },
	bird = { { "sniff", 2.8, 3 }, { "jump", 1, 3 }, { "roar", 1.8, 1 } },
	serpent = { { "sway", 4.5, 3 }, { "strike", 1.8, 3 }, { "jump", 1.2, 1 } },
	bug = { { "jump", 1, 3 }, { "sway", 3, 2 }, { "stomp", 1.6, 1 } },
	fins = { { "jump", 1.2, 3 }, { "sway", 3, 2 }, { "stomp", 1.6, 1 } },
	floaty = { { "sway", 4.5, 3 }, { "jump", 1.4, 2 }, { "stomp", 1.8, 1 } },
}

function Rig.act(rig, at, name, elapsed, seconds, now)
	local t = rig.turns
	table.clear(t)
	local root = rest(rig, t, now)
	local fn = ACTS[name]
	if name == "stomp" and rig.kind == "quad" and not rig.joints.BL then
		fn = ACTS.roar
	end
	if fn then
		root = fn(rig, t, math.clamp(elapsed / seconds, 0, 1), elapsed, now) or root
		-- Eases in and out of the act, so nothing ever snaps.
		root = blend(rig, root, ease(min(elapsed, seconds - elapsed) / 0.16), now)
	end
	if rig.kind == "floaty" then
		root = cf(0, 0.25 + sin(now * 1.6) * 0.15, 0) * root
	end
	Rig.apply(rig, at, t, root, now)
end

-- mode: "idle", "run" or "still". Used by the lane, the cavern and the reveal.
function Rig.pose(rig, at, mode, now)
	if mode == "still" then
		table.clear(rig.turns)
		Rig.apply(rig, at, rig.turns, nil, now)
	elseif mode == "run" then
		Rig.walk(rig, at, now * 4.4, now, 1.2)
	else
		Rig.act(rig, at, "rest", 0, 1, now)
	end
end

return Rig
