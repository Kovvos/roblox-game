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
local ORDER = { "H", "T", "FL", "FR", "BL", "BR", "WL", "WR", "A", "C", "J", "O", "FLk", "FRk", "BLk", "BRk", "WLt", "WRt" }

function Rig.new(look, options)
	local model = ModelLibrary.build(look, options)
	local scale = model:GetAttribute("Scale")
	local rig = { model = model, parts = {}, offsets = {}, tags = {}, joints = {}, back = {}, goals = {}, k = scale, kind = ModelLibrary.move(look), turns = {}, base = {}, whole = {} }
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
	return rig
end

-- Places every piece. root is an extra move of the whole body, in the animal's own size.
function Rig.apply(rig, at, turns, root, now)
	turns.O = ang(0, 0, now * 0.7)
	turns.C = cf(0, sin(now * 1.6) * 0.14 * rig.k, 0) * ang(0, now * 0.9, 0)
	local base = if root then at * cf(root.Position * rig.k) * root.Rotation else at
	local whole = rig.whole
	for _, tag in ORDER do
		local joint = rig.joints[tag]
		if joint then
			local up = PARENT[tag]
			local frame = if up and whole[up] then whole[up] else base
			local turn = turns[tag]
			whole[tag] = if turn then frame * joint * turn * rig.back[tag] else frame
		end
	end
	for i, offset in rig.offsets do
		rig.goals[i] = (whole[rig.tags[i]] or base) * offset
	end
	workspace:BulkMoveTo(rig.parts, rig.goals, Enum.BulkMoveMode.FireCFrameChanged)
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

-- Breathing, looking around, a lazy tail. Everything else is layered on top of this.
local function rest(rig, t, now)
	t.H = ang(sin(now * 1.5) * 0.05, sin(now * 0.55) * 0.3 + sin(now * 0.23) * 0.2, sin(now * 0.4) * 0.05)
	t.T = ang(sin(now * 1.1) * 0.08, sin(now * 2.3) * 0.3, 0)
	t.J = ang(-max(0, sin(now * 0.7)) * 0.05, 0, 0)
	wings(t, 0.05, 0.09, now * 1.7)
	return cf(0, sin(now * 1.9) * 0.02, 0)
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
	return stand:Lerp(root, w)
end

-- phase is how far it has walked, measured in its own body, so feet never skate.
function Rig.walk(rig, at, phase, now, pace, w)
	local t = rig.turns
	table.clear(t)
	local root = rest(rig, t, now)
	local p = phase * 2.6
	local s, c = sin(p), cos(p)
	local big = min(1, 0.55 + (pace or 1) * 0.35)
	if rig.kind == "quad" then
		legs(t, s * 0.62 * big, -s * 0.62 * big, -s * 0.58 * big, s * 0.58 * big, -max(0, c) * 0.85 * big, -max(0, -c) * 0.85 * big, -max(0, -c) * 0.8 * big, -max(0, c) * 0.8 * big)
		root = cf(0, abs(c) * 0.09, 0) * ang(sin(p * 2) * 0.025, 0, s * 0.035)
		t.H = ang(sin(p * 2 + 0.6) * 0.09, s * 0.06, 0)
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
-- Each one gets the pose table, progress p (0 to 1), seconds e since it began, and the clock.
local ACTS = {}
function ACTS.roar(rig, t, p, e, now)
	local h = hold(p, 0.2)
	local quake = if h > 0.8 then sin(e * 55) * 0.035 else 0
	local lean = if rig.kind == "biped" then 0.12 else 0.1
	t.H = ang((if p < 0.22 then -0.35 * ease(p / 0.18) else 0.42 * h) + quake, sin(e * 5) * 0.16 * h, quake)
	t.J = ang(-0.62 * h, 0, 0)
	t.T = ang(-0.4 * h, sin(e * 14) * 0.16 * h, 0)
	wings(t, 0.55 * h, 0.12 * h, e * 16)
	if rig.kind == "quad" then
		legs(t, 0.28 * h, 0.28 * h, -0.16 * h, -0.16 * h, -0.1 * h, -0.1 * h, 0, 0)
	elseif rig.kind == "biped" then
		t.FL, t.FR = ang(0.3 * h, 0, -0.75 * h), ang(0.3 * h, 0, 0.75 * h)
	end
	return cf(quake, -0.04 * h, 0) * ang(lean * h, 0, 0)
end
function ACTS.rear(rig, t, p, e, now) -- up on the back legs, front paws boxing the air
	local h = hold(p, 0.24)
	local paw = sin(e * 11) * 0.5 * h
	legs(t, 0.75 * h + paw, 0.75 * h - paw, -0.74 * h, -0.74 * h, -0.9 * h - paw * 0.5, -0.9 * h + paw * 0.5, 0, 0)
	t.H = ang(-0.42 * h, sin(e * 3) * 0.15, 0)
	t.J = ang(-0.4 * h, 0, 0)
	t.T = ang(-0.95 * h, sin(e * 6) * 0.2 * h, 0)
	wings(t, 0.6 * h, 0.4 * h, e * 12)
	local z = rig.joints.BL.Z / rig.k
	-- Turns about the back feet instead of the middle.
	return cf(0, 0, z) * ang(0.74 * h, 0, 0) * cf(0, 0, -z)
end
function ACTS.sit(rig, t, p, e, now)
	local h = hold(p, 0.12)
	if rig.kind == "quad" then
		legs(t, -0.5 * h, -0.5 * h, 1 * h, 1 * h, 0, 0, -1.05 * h, -1.05 * h)
		t.H = ang(-0.36 * h + sin(now * 1.4) * 0.05, sin(now * 0.8) * 0.45 * h, sin(now * 0.6) * 0.12 * h)
		t.T = ang(-0.75 * h, sin(now * 5) * 0.6 * h, 0)
		return cf(0, -rig.drop * 0.36 * h, 0) * ang(0.5 * h, 0, 0)
	end
	legs(t, 0.25 * h, 0.25 * h, 1.35 * h, 1.35 * h)
	t.H = ang(0.05, sin(now * 0.8) * 0.45 * h, sin(now * 2) * 0.08 * h)
	return cf(0, -rig.drop * 0.62 * h, 0) * ang(0.05 * h, 0, sin(now * 2) * 0.03 * h)
end
function ACTS.sleep(rig, t, p, e, now)
	local h = hold(p, 0.08)
	local breath = sin(now * 1.3) * 0.03 * h
	t.H = ang(-0.42 * h * rig.nod + breath * 2, 0.5 * h, -0.1 * h)
	t.T = ang(-0.1 * h, 0.9 * h, 0)
	t.J = ang(-max(0, breath) * 3, 0, 0)
	wings(t, -0.32 * h, 0.03, now)
	if rig.kind == "quad" then
		legs(t, 1.5 * h, 1.5 * h, 1.45 * h, 1.45 * h) -- paws stretched out in front
		return cf(0, -rig.drop * (0.36 + 0.3 * rig.nod) * h + breath, 0)
	elseif rig.kind == "biped" then
		legs(t, 0.3 * h, 0.3 * h, 1.4 * h, 1.4 * h)
		return cf(0, -rig.drop * 0.62 * h + breath, 0) * ang(-0.12 * h, 0, 0)
	end
	return cf(0, (if rig.kind == "floaty" then -0.2 * h else -0.06 * h) + breath, 0) * ang(0, 0, 0.08 * h)
end
function ACTS.sniff(rig, t, p, e, now) -- nose to the ground, or pecking
	local h = hold(p, 0.16)
	local nod = if rig.kind == "bird" then max(0, sin(e * 9)) * 0.55 else sin(e * 7) * 0.09
	t.H = ang((-0.75 - nod) * h * rig.nod, sin(e * 1.6) * 0.35 * h, 0)
	t.J = ang(-max(0, sin(e * 8)) * 0.16 * h, 0, 0)
	if rig.kind == "quad" then
		legs(t, 0.36 * h, 0.12 * h, -0.05 * h, -0.05 * h, -0.42 * h, -0.2 * h, 0, 0)
		return cf(0, -0.1 * h * rig.nod, 0) * ang(-0.17 * h * rig.nod, 0, 0)
	end
	return ang((if rig.kind == "bird" then -0.45 - nod * 0.3 else -0.2) * h, 0, 0)
end
function ACTS.shake(rig, t, p, e, now) -- like a dog out of a pond
	local h = hold(p, 0.2)
	local s = sin(e * 30)
	t.H = ang(-0.1 * h, 0, -s * 0.42 * h)
	t.T = ang(0, sin(e * 30 + 1) * 0.7 * h, 0)
	wings(t, 0.3 * h, 0.2 * h, e * 30)
	if rig.kind == "quad" then
		legs(t, 0.1 * h, 0.1 * h, -0.12 * h, -0.12 * h)
	end
	return cf(s * 0.03 * h, -0.04 * h, 0) * ang(0, s * 0.05 * h, s * 0.17 * h)
end
function ACTS.jump(rig, t, p, e, now) -- crouch, leap, land
	local crouch = ease(p / 0.2) * (1 - ease((p - 0.2) / 0.1)) + hold(math.clamp((p - 0.72) / 0.28, 0, 1), 0.4)
	local air = math.clamp((p - 0.24) / 0.5, 0, 1)
	local up = sin(air * pi)
	legs(t, 0.9 * up + 0.5 * crouch, 0.9 * up + 0.5 * crouch, -0.8 * up + 0.5 * crouch, -0.8 * up + 0.5 * crouch, -0.5 * up - crouch, -0.5 * up - crouch, 0.1 * up - crouch, 0.1 * up - crouch)
	t.H = ang(0.3 * up - 0.2 * crouch * rig.nod, 0, 0)
	t.T = ang(-0.5 * up, sin(e * 12) * 0.3, 0)
	wings(t, 0.4 * up, 0.5 * up, e * 20)
	return cf(0, up * 1.5 - 0.16 * crouch, 0) * ang(cos(air * pi) * 0.3 * (if air > 0 and air < 1 then 1 else 0), 0, 0)
end
function ACTS.twirl(rig, t, p, e, now) -- chasing its tail, or spinning on the spot
	local h = hold(p, 0.15)
	local q = e * 9
	legs(t, sin(q) * 0.5 * h, -sin(q) * 0.5 * h, -sin(q) * 0.5 * h, sin(q) * 0.5 * h, -max(0, cos(q)) * 0.6 * h, -max(0, -cos(q)) * 0.6 * h, -max(0, -cos(q)) * 0.6 * h, -max(0, cos(q)) * 0.6 * h)
	t.H = ang(0, 0.65 * h, 0)
	t.T = ang(0, -0.7 * h + sin(e * 10) * 0.2, 0)
	wings(t, 0.2 * h, 0.2 * h, e * 12)
	return cf(0, abs(sin(q)) * 0.12 * h + (if rig.kind == "floaty" then 0.4 * h else 0), 0) * ang(0, ease(p) * pi * 4, -0.12 * h)
end
function ACTS.stomp(rig, t, p, e, now) -- lifts one paw high and slams it, twice
	local q = (p * 2) % 1
	local lift = sin(min(1, q / 0.55) * pi / 2) * (if q < 0.55 then 1 else max(0, 1 - (q - 0.55) / 0.1))
	local left = p < 0.5
	local k = lift * hold(p, 0.1)
	if rig.kind == "biped" then
		t.BL, t.BR = ang(if left then 0.9 * k else 0, 0, 0), ang(if left then 0 else 0.9 * k, 0, 0)
		t.FL, t.FR = ang(0, 0, -0.4 * k), ang(0, 0, 0.4 * k)
	else
		legs(t, if left then 1.05 * k else 0, if left then 0 else 1.05 * k, 0, 0, if left then -1.1 * k else 0, if left then 0 else -1.1 * k, 0, 0)
	end
	t.H = ang(0.22 * k - (if q > 0.6 then 0.2 * (1 - q) else 0), 0, 0)
	return cf(0, if q > 0.62 then -0.08 * (1 - q) else 0, 0) * ang(0.09 * k, 0, (if left then -1 else 1) * 0.1 * k)
end
function ACTS.pound(rig, t, p, e, now) -- drums on its chest
	local h = hold(p, 0.15)
	local s = sin(e * 13)
	t.FL, t.FR = ang((0.95 + s * 0.35) * h, 0, 0.55 * h), ang((0.95 - s * 0.35) * h, 0, -0.55 * h)
	t.H = ang(0.3 * h, s * 0.08 * h, 0)
	t.J = ang(-0.42 * h, 0, 0)
	return cf(0, abs(s) * 0.05 * h, 0) * ang(0.1 * h, 0, s * 0.03 * h)
end
function ACTS.wave(rig, t, p, e, now) -- says hello
	local h = hold(p, 0.15)
	if rig.kind == "biped" then
		t.FR = ang(0, 0, (2.3 + sin(e * 10) * 0.35) * h)
	elseif rig.kind == "quad" then
		legs(t, 0, (1.1 + sin(e * 10) * 0.25) * h, 0, 0, 0, (-0.7 + sin(e * 10) * 0.4) * h, 0, 0)
	else
		wings(t, 0.35 * h, 0.4 * h, e * 12)
	end
	t.H = ang(0.12 * h, 0, sin(e * 5) * 0.2 * h)
	t.J = ang(-0.2 * h, 0, 0)
	t.T = ang(0, sin(e * 13) * 0.6 * h, 0)
	return cf(0, abs(sin(e * 5)) * 0.08 * h, 0) * ang(0, 0, if rig.kind == "quad" or rig.kind == "biped" then 0 else sin(e * 7) * 0.16 * h)
end
function ACTS.fly(rig, t, p, e, now) -- takes off, circles, lands
	local h = hold(p, 0.22)
	local beat = e * 9 / rig.k ^ 0.3
	wings(t, 0.12 * h, 0.75 * h, beat)
	legs(t, -0.4 * h, -0.4 * h, -0.7 * h, -0.7 * h, -0.8 * h, -0.8 * h, 0, 0)
	t.H = ang(0.08 * h, sin(e * 1.4) * 0.3, 0)
	t.T = ang(0.12 * h, sin(e * 3) * 0.25, 0)
	local round = ease((p - 0.15) / 0.7) * pi * 2
	local swing = 0.9 * h
	return cf(sin(round) * swing, h * 2.1 + sin(beat - 0.6) * 0.12 * h, (1 - cos(round)) * swing) * ang(-0.12 * h, round, -0.2 * h)
end
function ACTS.strike(rig, t, p, e, now) -- a serpent coils back and snaps forward
	local back = ease(p / 0.45) * (1 - ease((p - 0.45) / 0.06))
	local out = ease((p - 0.45) / 0.06) * (1 - ease((p - 0.56) / 0.4))
	wings(t, 0.4 * back + 0.2 * out, 0.1, e * 10)
	return cf(0, out * 0.1, back * 0.25 - out * 0.7) * ang(back * 0.2 - out * 0.45, sin(e * 6) * 0.12 * back, 0)
end
function ACTS.sway(rig, t, p, e, now) -- a slow, hypnotic dance
	local h = hold(p, 0.15)
	wings(t, 0.25 * h, 0.2 * h, e * 3)
	return cf(sin(e * 2.2) * 0.22 * h, abs(sin(e * 2.2)) * 0.12 * h, 0) * ang(sin(e * 4.4) * 0.08 * h, sin(e * 1.1) * 0.55 * h, -sin(e * 2.2) * 0.19 * h)
end
function ACTS.roll(rig, t, p, e, now) -- over on its back and up again
	local a = ease(math.clamp((p - 0.1) / 0.8, 0, 1)) * pi * 2
	t.H = ang(0.2 * hold(p), 0, 0)
	return cf(sin(a) * 0.5, (1 - cos(a)) * max(1.5, rig.girth * 1.4), 0) * ang(0, 0, -a)
end

-- What each body type likes to do: { act, seconds, how often }.
Rig.HABITS = {
	quad = { { "sit", 6, 3 }, { "sniff", 4, 4 }, { "shake", 1.5, 2 }, { "jump", 1.3, 3 }, { "roar", 2.6, 2 }, { "rear", 2.6, 2 }, { "twirl", 2.4, 1 }, { "sleep", 8, 1 }, { "wave", 2, 1 } },
	biped = { { "sit", 6, 2 }, { "pound", 2.4, 3 }, { "roar", 2.6, 2 }, { "stomp", 2, 2 }, { "wave", 2.4, 2 }, { "jump", 1.4, 2 }, { "sleep", 8, 1 } },
	bird = { { "sniff", 3, 4 }, { "shake", 1.4, 2 }, { "fly", 5.5, 4 }, { "jump", 1.2, 2 }, { "roar", 1.8, 1 }, { "twirl", 2.2, 1 }, { "sleep", 10, 1 } },
	serpent = { { "sway", 5, 4 }, { "strike", 1.8, 4 }, { "twirl", 2.6, 1 }, { "sleep", 10, 1 } },
	bug = { { "shake", 1.2, 2 }, { "jump", 1.2, 3 }, { "twirl", 2, 2 }, { "sway", 3, 2 }, { "sleep", 9, 1 } },
	fins = { { "roll", 2.4, 3 }, { "jump", 1.4, 3 }, { "wave", 2, 2 }, { "shake", 1.2, 1 }, { "sway", 3, 2 }, { "sleep", 8, 1 } },
	floaty = { { "twirl", 2.6, 3 }, { "sway", 5, 4 }, { "jump", 1.6, 2 }, { "wave", 2, 1 }, { "sleep", 9, 1 } },
}

function Rig.act(rig, at, name, elapsed, seconds, now)
	local t = rig.turns
	table.clear(t)
	local root = rest(rig, t, now)
	local fn = ACTS[name]
	if name == "rear" and not rig.joints.BL then
		fn = ACTS.roar
	end
	if fn then
		root = fn(rig, t, math.clamp(elapsed / seconds, 0, 1), elapsed, now) or root
		-- Eases in and out of the act, so nothing ever snaps.
		root = blend(rig, root, ease(min(elapsed, seconds - elapsed) / 0.25), now)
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
