--!nonstrict
-- Builds any boxing glove out of chunky studded blocks. The knuckles point toward -Z and the back of the hand is +Y.
-- Better gloves carry more: spikes, stripes, flames, orbiting bolts and planets, sparks and a trail.
local Art = require(script.Parent.Art)
local Config = require(script.Parent.Config)
local Gloves = {}
local v, cf, ang = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local RAINBOW = { rgb(255, 70, 80), rgb(255, 160, 40), rgb(255, 232, 60), rgb(90, 230, 90), rgb(70, 190, 255), rgb(130, 100, 255), rgb(255, 110, 230) }
-- What floats off each glove: colours, how many a second, and whether it rises.
local MOTES = {
	[2] = { rgb(255, 255, 255), rgb(190, 230, 255), 5, -2 }, [3] = { rgb(255, 210, 70), rgb(255, 150, 20), 4, -2 }, [4] = { rgb(255, 150, 200), rgb(255, 255, 255), 5, 1 },
	[5] = { rgb(235, 252, 255), rgb(100, 210, 255), 9, -1 }, [6] = { rgb(255, 60, 70), rgb(70, 220, 90), 8, 1 }, [7] = { rgb(255, 250, 200), rgb(255, 196, 30), 11, 1 },
	[8] = { rgb(255, 210, 50), rgb(255, 60, 0), 16, 7 }, [9] = { rgb(255, 255, 200), rgb(255, 226, 30), 15, 0 }, [10] = { rgb(90, 255, 190), rgb(120, 130, 255), 15, 3 },
	[11] = { rgb(255, 170, 255), rgb(120, 70, 255), 18, 1 }, [12] = { rgb(255, 255, 255), rgb(255, 200, 40), 20, 3 },
}

-- `worn` is 1 for a right hand and -1 for a left: a shorter glove with the thumb on the right side.
-- Returns the model, and for worn gloves a function that moves the parts that circle and flicker.
function Gloves.build(tier: number, scale: number?, welded: boolean?, override: any?, worn: number?)
	local look = override or Config.Gloves[tier]
	local k = scale or 1
	local flip = worn or 1
	local model = Instance.new("Model")
	model.Name = "Glove"
	local core
	local moving = {}
	-- Mirrored for the left hand.
	local function at(x, y, z, rx, ry, rz)
		return cf(x * flip, y, z) * ang(rx or 0, (ry or 0) * flip, (rz or 0) * flip)
	end
	local function add(name, size, where, color, glow, shape, move)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size * k
		local rest = cf(where.Position * k) * where.Rotation
		part.CFrame = rest
		part.Color = color
		if shape then
			part.Shape = shape
		end
		part.Material = if glow then Enum.Material.Neon else Enum.Material.Plastic
		part.MaterialVariant = if glow then "" else "Studs"
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Anchored = not welded
		part.Massless = true
		part.Parent = model
		if name == "Fist" then
			core = part
			core:SetAttribute("Tier", tier)
		elseif welded then
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = core, part
			weld.C0 = core.CFrame:Inverse() * rest
			weld.Parent = part
			if move then
				table.insert(moving, { weld = weld, rest = weld.C0, move = move, part = part, size = part.Size })
			end
		end
		return part
	end
	-- Three crossed blocks make one chunky block with stepped corners.
	local function chunk(name, size, where, color, glow, step)
		local s = step or 0.34
		add(name, v(size.X, size.Y - s, size.Z - s), where, color, glow)
		add(name .. "Y", v(size.X - s, size.Y, size.Z - s), where, color, glow)
		add(name .. "Z", v(size.X - s, size.Y - s, size.Z), where, color, glow)
	end
	local main, trim = look.main, look.trim
	local shade = main:Lerp(Color3.new(0, 0, 0), 0.25)
	local light = main:Lerp(Color3.new(1, 1, 1), 0.3)
	chunk("Fist", v(2.3, 2.1, 2.2), at(0, 0.05, -0.1), main, false, 0.44)
	chunk("Knuckles", v(2.1, 1.4, 1), at(0, 0.24, -1.0), main)
	add("Fold", v(1.9, 0.5, 0.9), at(0, -0.6, -0.95), shade)
	chunk("Thumb", v(0.72, 0.8, 1.6), at(-1.22, -0.05, -0.15, 0, 0.12), main, false, 0.26)
	if worn then -- a short padded cuff that the arm slides into
		chunk("Band", v(2, 1.95, 0.42), at(0, 0, 1.1), trim, look.glow, 0.24)
		chunk("Cuff", v(1.86, 1.8, 0.5), at(0, 0, 1.5), main, false, 0.24)
		chunk("Rim", v(2, 1.95, 0.22), at(0, 0, 1.8), trim, look.glow, 0.24)
	else
		chunk("Band", v(1.9, 1.8, 0.4), at(0, 0, 1.15), trim, look.glow, 0.3)
		chunk("Cuff", v(1.7, 1.6, 1), at(0, 0, 1.8), main, false, 0.3)
		chunk("Rim", v(1.9, 1.8, 0.34), at(0, 0, 2.4), trim, look.glow, 0.3)
	end
	local Ball, Cylinder = Enum.PartType.Ball, Enum.PartType.Cylinder
	-- Things that circle over the back of the hand, clear of the body.
	local function circle(name, n, radius, height, speed, make)
		for i = 1, n do
			local turn = (i - 1) / n * math.pi * 2
			local size, color, glow, shape, twist = make(i)
			local offset = cf(0, 0, radius) * (twist or CFrame.identity)
			add(name .. i, size, cf(0, height, -0.1) * ang(0, turn, 0) * offset, color, glow, shape, function(one, now)
				one.weld.C0 = cf((v(0, height, -0.1) - v(0, 0.05, -0.1)) * k) * ang(0, turn + now * speed * flip, 0) * cf(offset.Position * k) * offset.Rotation
			end)
		end
	end
	local function spike(x, y, z, rx, rz, long, color)
		local base = at(x, y, z, rx, 0, rz)
		for i = 0, 2 do
			add("Spike", v(0.46 - i * 0.14, long * 0.42, 0.46 - i * 0.14), base * cf(0, long * (0.12 + i * 0.3), 0), color, i > 0)
		end
	end
	-- A zigzag of three bars.
	local function bolt(base, size, color)
		for i, seg in { { 0.16, 0.42, -0.5 }, { 0, 0, 0.9 }, { -0.16, -0.42, -0.5 } } do
			add("Bolt", v(0.2, if i == 2 then 0.5 else 0.66, 0.12) * size, base * cf(seg[1] * size, seg[2] * size, 0) * ang(0, 0, seg[3]), color, true)
		end
	end
	local flat = ang(-math.pi / 2, 0, 0) -- lays things on the back of the hand
	if override or tier == 1 then
		add("Badge", v(1, 0.24, 1), at(0, 1.08, -0.05), trim, look.glow)
	elseif tier == 2 then
		for _, s in { { 0, 1.1, 0.1, 1.5 }, { -0.5, 1, -0.9, 0.9 }, { 0.55, 1.02, -0.75, 1 }, { 0.5, 1.02, 0.6, 0.7 } } do
			chunk("Snow", v(s[4], 0.44, s[4] * 0.8), at(s[1], s[2], s[3]), rgb(255, 255, 255), false, 0.2)
		end
		add("Flake", v(1, 0.16, 0.2), at(0, 1.38, 0.1), trim, true)
		add("Flake", v(0.2, 0.17, 1), at(0, 1.38, 0.1), trim, true)
	elseif tier == 3 then
		for i = 0, 2 do
			add("Stripe", v(2.36, 2.16, 0.2), at(0, 0.05, -0.7 + i * 0.62), trim)
		end
		for i, x in { -0.7, 0, 0.7 } do
			add("Drip", v(0.36, 0.3, 0.5 + i % 2 * 0.5), at(x, 1.1, 0.5 - i % 2 * 0.2), rgb(255, 214, 90), true)
		end
	elseif tier == 4 then
		for i = 0, 3 do
			add("Stripe", v(0.26, 2.16, 2), at(-0.78 + i * 0.52, 0.06, -0.1, 0, 0.3), if i % 2 == 0 then trim else rgb(255, 50, 90))
		end
		add("Sweet", v(0.36, 1.1, 1.1), at(0, 1.15, -0.2, 0, 0, math.pi / 2), rgb(255, 50, 90), false, Cylinder)
		add("Sweet", v(0.4, 0.66, 0.66), at(0, 1.15, -0.2, 0, 0, math.pi / 2), trim, true, Cylinder)
	elseif tier == 5 then
		for i = -1, 1 do
			spike(i * 0.62, 0.95, -0.9 + math.abs(i) * 0.2, -0.75, -i * 0.25, 1.2, trim)
			spike(i * 0.5, 1, 0.3, 0.35, -i * 0.35, if i == 0 then 1.3 else 0.9, rgb(150, 226, 255))
		end
		circle("Shard", 4, 1, 1.9, 1.4, function()
			return v(0.2, 0.5, 0.2), trim, true, nil, ang(0.4, 0.8, 0)
		end)
	elseif tier == 6 then
		for i = 0, 3 do
			add("Leaf", v(0.5, 0.18, 1.2), at(0, 1.14 + i * 0.02, -0.1, 0, i * math.pi / 2 + 0.6) * cf(0, 0, 0.55), rgb(20, 110, 50))
			add("Vein", v(0.1, 0.2, 1), at(0, 1.16 + i * 0.02, -0.1, 0, i * math.pi / 2 + 0.6) * cf(0, 0, 0.5), rgb(120, 255, 120), true)
		end
		for i = 0, 2 do
			add("Berry", v(0.52, 0.52, 0.52), at(math.cos(i * 2.1) * 0.3, 1.4, -0.1 + math.sin(i * 2.1) * 0.3), trim, true, Ball)
		end
	elseif tier == 7 then
		for i = 0, 3 do
			chunk("Stud", v(0.44, 0.44, 0.44), at(-0.75 + i * 0.5, 0.4, -1.6), trim, true, 0.16)
		end
		for i = 0, 1 do
			add("Star", v(1, 0.3, 1), at(0, 1.12 + i * 0.03, -0.1, 0, i * math.pi / 4), trim, true)
		end
		circle("Coin", 5, 1.05, 1.75, 1.8, function()
			return v(0.12, 0.46, 0.46), rgb(255, 214, 50), true, Cylinder, ang(0, math.pi / 2, 0)
		end)
	elseif tier == 8 then
		for _, c in { { -0.5, -0.7, 0.5, 1.3 }, { 0.3, -0.2, -0.7, 1.4 }, { -0.3, 0.5, 0.3, 1.2 }, { 0.75, 0.55, 0.9, 0.8 } } do
			add("Crack", v(0.16, 2.17, c[4]), at(c[1], 0.05, c[2], 0, c[3]), trim, true)
		end
		for i, f in { { 0, -0.1, 1.5, 0.5, 3 }, { -0.45, 0.1, 1, 0.42, 2 }, { 0.45, 0.05, 1.1, 0.42, 2 }, { 0.1, -0.6, 0.9, 0.42, 2 }, { -0.1, 0.55, 0.7, 0.42, 1 }, { 0, -0.12, 0.8, 0.56, 4 } } do
			local color = ({ rgb(255, 46, 0), rgb(255, 92, 0), rgb(255, 150, 10), rgb(255, 232, 90) })[f[5]]
			add("Flame", v(f[4], f[3], f[4]), at(f[1], 1 + f[3] / 2, f[2]), color, true, nil, function(one, now)
				local high = 0.65 + math.abs(math.noise(i * 3.3, math.floor(now * 12) * 0.37)) * 1.5
				one.part.Size = v(one.size.X, one.size.Y * high, one.size.Z)
				one.weld.C0 = one.rest * cf(0, one.size.Y * (high - 1) / 2, 0)
			end)
		end
	elseif tier == 9 then
		bolt(at(0, 1.16, -0.1) * flat, 1.5, trim)
		bolt(at(1.18, 0, 0, 0, math.pi / 2), 1, trim)
		circle("Spark", 6, 1.15, 1.7, 5, function(i)
			return v(0.14, 0.14, 0.62), if i % 2 == 0 then trim else rgb(255, 255, 240), true, nil, ang(if i % 2 == 0 then 0.7 else -0.7, math.pi / 2, 0)
		end)
	elseif tier == 10 then
		local band = { rgb(80, 255, 190), rgb(70, 220, 255), rgb(140, 120, 255), rgb(220, 110, 255) }
		for i = 1, 3 do
			add("Wave", v(2.36, 2.16, 0.18), at(0, 0.05, -1.2 + i * 0.52, 0, 0.16 * (i % 2 * 2 - 1)), band[i], true)
		end
		for layer = 0, 1 do
			circle("Veil" .. layer, 8, 0.8 + layer * 0.4, 1.5 + layer * 0.45, if layer == 0 then 1.6 else -1.2, function(i)
				return v(0.66 + layer * 0.3, 0.3 + (i % 3) * 0.2, 0.08), band[i % 4 + 1], true
			end)
		end
	elseif tier == 11 then
		chunk("Planet", v(0.95, 0.95, 0.95), at(0, 1.75, -0.1), rgb(150, 60, 255), true, 0.3)
		circle("Ring", 10, 1.05, 1.75, 1.2, function(i)
			return v(0.6, 0.1, 0.24), if i % 2 == 0 then trim else rgb(255, 220, 255), true
		end)
		circle("Moon", 2, 1.45, 2.05, -2.4, function(i)
			return v(0.3, 0.3, 0.3), if i == 1 then rgb(120, 230, 255) else rgb(255, 240, 150), true, Ball
		end)
		for i, s in { { -0.7, -0.8 }, { 0.75, 0.5 }, { 0.6, -0.9 }, { -0.7, 0.6 } } do
			add("Star", v(0.5, 0.14, 0.14), at(s[1], 1.12, s[2]), rgb(255, 255, 255), true)
			add("Star", v(0.14, 0.15, 0.5), at(s[1], 1.12, s[2]), rgb(255, 255, 255), true)
		end
	elseif tier >= 12 then
		for i = 0, 4 do -- a crown
			local a = i / 5 * math.pi * 2
			add("Crown", v(0.5, 0.5 + 0.3, 0.24), at(0, 1.35, -0.1, 0, a) * cf(0, 0, 0.55), trim)
			add("Point", v(0.22, 0.5, 0.22), at(0, 1.9, -0.1, 0, a) * cf(0, 0, 0.55), rgb(255, 244, 170), true)
		end
		add("Jewel", v(0.66, 0.66, 0.66), at(0, 1.6, -0.1), rgb(255, 60, 90), true, Ball)
		for i, color in RAINBOW do
			add("Stripe", v(0.26, 2.14, 2.24), at(-0.78 + (i - 1) * 0.26, 0.05, -0.1), color:Lerp(Color3.new(1, 1, 1), 0.1))
		end
		circle("Halo", 14, 1.25, 2, 1.5, function(i)
			return v(0.56, 0.12, 0.16), RAINBOW[(i - 1) % 7 + 1], true
		end)
	end
	model.PrimaryPart = core
	-- Sparks, light and a streak behind every swing.
	local motes = MOTES[tier]
	if motes and not override and welded then
		local p = Instance.new("ParticleEmitter")
		p.Texture = Art.ember or p.Texture
		p.Color = ColorSequence.new(motes[1], motes[2])
		p.LightEmission, p.LightInfluence = 0.7, 0
		p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.2, 0.3 * k), NumberSequenceKeypoint.new(1, 0) })
		p.Lifetime, p.Speed, p.Rate = NumberRange.new(0.5, 1), NumberRange.new(0.5, 1.6), motes[3]
		p.Acceleration, p.SpreadAngle = v(0, motes[4], 0), Vector2.new(180, 180)
		p.Parent = core
		if tier >= 5 then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.Name, b.Name = "TrailA", "TrailB"
			a.Position, b.Position = v(0, 0.9, -1) * k, v(0, -0.9, -1) * k
			a.Parent, b.Parent = core, core
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = a, b
			trail.Color = if tier >= 12 then ColorSequence.new({ ColorSequenceKeypoint.new(0, RAINBOW[1]), ColorSequenceKeypoint.new(0.33, RAINBOW[3]), ColorSequenceKeypoint.new(0.66, RAINBOW[5]), ColorSequenceKeypoint.new(1, RAINBOW[7]) }) else ColorSequence.new(motes[1], motes[2])
			trail.Transparency = NumberSequence.new(0.35, 1)
			trail.LightEmission, trail.LightInfluence, trail.Lifetime, trail.MinLength = 0.6, 0, 0.22, 0.25
			trail.Parent = core
		end
		if tier >= 7 then
			local lamp = Instance.new("PointLight")
			lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = motes[2], 7, 0.8, false
			lamp.Parent = core
		end
	end
	local function spin(now: number)
		for _, one in moving do
			one.move(one, now)
		end
	end
	return model, if #moving > 0 then spin else nil
end

-- Puts a glove on a hand or a blocky arm, sized to fit it. side: 1 right, -1 left.
function Gloves.wear(limb, tier: number, side: number)
	local wide = math.clamp(limb.Size.X, 0.7, 1.4)
	local k = 0.6 * wide
	local glove, spin = Gloves.build(tier, k, true, nil, side)
	-- A blocky arm ends 1 stud below its middle; a hand is the end.
	local whole = limb.Size.Y > 1.2
	local y = if whole then -limb.Size.Y / 2 + 0.28 * wide else -0.12 * wide
	-- Knuckles down, back of the hand facing out, thumb to the front, and nudged out so it clears the legs.
	local fit = CFrame.fromMatrix(v(side * 0.17 * wide, y, 0), v(0, 0, side), v(side, 0, 0), v(0, 1, 0))
	glove:PivotTo(limb.CFrame * fit)
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0, weld.Parent = limb, glove.PrimaryPart, fit, glove
	glove.Name = "WornGlove"
	return glove, spin
end

return Gloves
