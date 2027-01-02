--!nonstrict
-- Building blocks for every effect: shock rings, rays, cracks, debris, confetti, sparkles and shake.
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Kit = require(script.Parent.Parent.UI.Kit)
local Input = require(script.Parent.Input)
local State = require(script.Parent.State)
local Fx = {}
local random = Random.new()
local v, cf, ang = Vector3.new, CFrame.new, CFrame.Angles
local folder = Instance.new("Folder")
folder.Name = "Effects"
folder.Parent = workspace
Fx.folder = folder

function Fx.part(size, at, color, props)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Size, p.CFrame, p.Color = size, if typeof(at) == "Vector3" then cf(at) else at, color
	for key, value in props or {} do
		p[key] = value
	end
	p.Parent = (props and props.Parent) or folder
	return p
end
local function ball(p)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- A ring of light that races outward, flat on the floor unless given a rotation.
function Fx.ring(at, color, radius, seconds, turn, thick)
	local frame = (if typeof(at) == "Vector3" then cf(at) else at) * (turn or CFrame.identity)
	local n = 20
	local parts = {}
	for i = 1, n do
		parts[i] = Fx.part(v(1, 1, 1), frame, color)
	end
	task.spawn(function()
		local started = os.clock()
		while true do
			local t = (os.clock() - started) / seconds
			if t >= 1 then
				break
			end
			local e = 1 - (1 - t) ^ 3
			local r = radius * e
			local w = (thick or 1.6) * (1 - t)
			for i, p in parts do
				p.Size = v(2 * math.pi * r / n * 1.12, w, w)
				p.CFrame = frame * ang(0, i / n * math.pi * 2, 0) * cf(0, 0, r)
				p.Transparency = t ^ 2
			end
			RunService.RenderStepped:Wait()
		end
		for _, p in parts do
			p:Destroy()
		end
	end)
end

function Fx.flash(at, color, size, seconds)
	local p = ball(Fx.part(v(size, size, size) * 0.3, at, color, { Transparency = 0.15 }))
	Kit.tween(p, seconds or 0.25, { Size = v(size, size, size), Transparency = 1 })
	Debris:AddItem(p, (seconds or 0.25) + 0.05)
end

-- Curved slashes of wind around a point.
function Fx.swirl(at, color, radius, count)
	for i = 1, count or 3 do
		local start, tilt = random:NextNumber(0, 6.28), ang(random:NextNumber(-0.8, 0.8), 0, random:NextNumber(-0.8, 0.8))
		local parts = {}
		for k = 1, 7 do
			parts[k] = Fx.part(v(radius * 0.36, 0.5, 0.25), at, color, { Transparency = 0.2 })
		end
		task.spawn(function()
			local began = os.clock()
			while os.clock() - began < 0.35 do
				local t = (os.clock() - began) / 0.35
				for k, p in parts do
					local w = math.sin(k / 8 * math.pi) * radius * 0.28 * (1 - t)
					p.Size = v(radius * 0.38, w, 0.2)
					p.CFrame = cf(at) * tilt * ang(0, start + k * 0.3 + t * 4, 0) * cf(0, 0, radius * (0.8 + t * 0.5))
					p.Transparency = 0.2 + t * 0.8
				end
				RunService.RenderStepped:Wait()
			end
			for _, p in parts do
				p:Destroy()
			end
		end)
	end
end

-- Things that fly, fall and shrink, moved here instead of by physics so they behave the same everywhere.
local flying = {}
local function fling(p, velocity, spin, life, gravity)
	table.insert(flying, { p = p, v = velocity, s = spin, born = os.clock(), life = life, size = p.Size, g = gravity or 70 })
end
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	for i = #flying, 1, -1 do
		local f = flying[i]
		local t = (now - f.born) / f.life
		if t >= 1 then
			f.p:Destroy()
			table.remove(flying, i)
		else
			f.v -= v(0, f.g * dt, 0)
			if f.floor and f.p.Position.Y < f.floor and f.v.Y < 0 then -- bounce and slow down
				f.v, f.s = v(f.v.X * 0.55, -f.v.Y * 0.42, f.v.Z * 0.55), f.s * 0.5
			end
			f.p.CFrame = (f.p.CFrame.Rotation * ang(f.s.X * dt, f.s.Y * dt, f.s.Z * dt)) + f.p.Position + f.v * dt
			f.p.Size = f.size * (1 - t ^ 3)
		end
	end
end)

local function few(count)
	return if State.setting("reduced") or State.setting("fast") then math.ceil(count / 3) elseif Kit.compact then math.ceil(count * 0.6) else count
end
function Fx.burst(at, color, count, speed, size, neon)
	for _ = 1, few(count) do
		if #flying > 160 then
			return
		end
		local s = (size or 1) * random:NextNumber(0.5, 1.2)
		local p = Fx.part(v(s, s, s), cf(at) * ang(random:NextNumber(0, 6), random:NextNumber(0, 6), 0), if typeof(color) == "table" then color[random:NextInteger(1, #color)] else color, { Material = if neon == false then Enum.Material.SmoothPlastic else Enum.Material.Neon })
		fling(p, v(random:NextNumber(-1, 1), random:NextNumber(0.3, 1.5), random:NextNumber(-1, 1)) * speed, v(random:NextNumber(-9, 9), random:NextNumber(-9, 9), 0), random:NextNumber(0.5, 1.1))
	end
end
-- Studded bricks that explode out of something, bounce on the ground and roll to a stop.
function Fx.bricks(at, colors, count, speed, size, floor)
	for _ = 1, few(count) do
		if #flying > 200 then
			return
		end
		local s = size * random:NextNumber(0.55, 1.1)
		local a, up = random:NextNumber(0, math.pi * 2), random:NextNumber(0.25, 1.5)
		local out = v(math.cos(a), 0, math.sin(a)) * random:NextNumber(0.35, 1.1)
		local p = Fx.part(v(s * 1.6, s * 0.7, s), cf(at + out * size) * ang(a, up * 4, 0), colors[random:NextInteger(1, #colors)], { Material = Enum.Material.Plastic, MaterialVariant = "Studs" })
		fling(p, (out + v(0, up, 0)) * speed, v(random:NextNumber(-12, 12), random:NextNumber(-12, 12), random:NextNumber(-12, 12)), random:NextNumber(1.5, 2.6), 82)
		flying[#flying].floor = floor and floor + s * 0.35
	end
end

-- A ring of pixel fire: pointed flames made of thin glowing columns that jump to a new height ten times a second.
-- Returns a handle: set `tall` (studs) and `radius` at any time, `tint` to recolour, `stop` to put it out.
-- Each column of a flame: how far from its middle, how tall, which shade.
local FLAME = { { -2, 0.36, 1 }, { -1, 0.72, 1 }, { 0, 1, 1 }, { 1, 0.62, 1 }, { 2, 0.3, 1 }, { -1, 0.36, 2 }, { 0, 0.66, 2 }, { 1, 0.3, 2 }, { 0, 0.32, 3 } }
function Fx.fire(at, radius, color, tall)
	local fire = { tall = tall or 0, radius = radius }
	local n = if State.setting("reduced") or State.setting("fast") then 5 elseif Kit.compact then 8 else 11
	local parts, alive, shades = {}, true, {}
	function fire.tint(hue)
		local h, s, b = hue:ToHSV()
		shades[1] = Color3.fromHSV((h + 0.09) % 1, math.clamp(s * 1.4, 0, 1), b * 0.62)
		shades[2] = Color3.fromHSV(h, math.clamp(s * 1.05, 0, 1), b)
		shades[3] = hue:Lerp(Color3.new(1, 1, 1), 0.6)
	end
	fire.tint(color)
	for i = 1, n * #FLAME do
		parts[i] = Fx.part(v(1, 1, 1), cf(at), color, { Transparency = 1 })
	end
	task.spawn(function()
		local nextAt = 0
		while alive do
			local now = os.clock()
			if now >= nextAt then
				nextAt = now + 0.1
				local w = 2 * math.pi * fire.radius / n * 0.135
				for i = 1, n do
					local frame = cf(at) * ang(0, (i + math.noise(i * 3.1, now) * 0.3) / n * math.pi * 2, 0) * cf(0, 0, fire.radius) * ang(0.16, 0, 0)
					local high = fire.tall * random:NextNumber(0.55, 1.15)
					local sway = random:NextInteger(-1, 1) * 0.35
					for k, column in FLAME do
						local p = parts[(i - 1) * #FLAME + k]
						local h = math.max(1, math.floor(high * column[2] * random:NextNumber(0.85, 1.15) / w + 0.5)) * w
						p.Transparency = if fire.tall < 0.2 then 1 else 0
						p.Color = shades[column[3]]
						p.Size = v(w, h, w * (0.7 + column[3] * 0.35))
						p.CFrame = frame * cf((column[1] + sway * column[2]) * w, h / 2, 0)
					end
				end
			end
			RunService.RenderStepped:Wait()
		end
		for _, p in parts do
			p:Destroy()
		end
	end)
	function fire.stop()
		alive = false
	end
	return fire
end

-- Thin see-through shafts of light of different widths, bursting from behind something and turning slowly.
function Fx.beams(at, color, radius, count)
	local parts, alive = {}, true
	for i = 1, count do
		parts[i] = { Fx.part(v(radius * random:NextNumber(0.003, 0.016), radius, 0.1), at, color, { Transparency = 0.8 }), (i + random:NextNumber(-0.35, 0.35)) / count * math.pi * 2, random:NextNumber(0.72, 0.9), random:NextNumber(0.06, 0.2) }
	end
	local began = os.clock()
	task.spawn(function()
		while alive do
			local now = os.clock() - began
			local face = CFrame.lookAt(at, workspace.CurrentCamera.CFrame.Position)
			local open = math.min(1, now * 4)
			for i, one in parts do
				one[1].CFrame = face * ang(0, 0, one[2] + now * one[4]) * cf(0, radius * (0.1 + 0.45 * open), if i % 3 == 0 then -3 else 5)
				one[1].Transparency = one[3] + math.sin(now * 3 + i * 1.7) * 0.08
			end
			RunService.RenderStepped:Wait()
		end
		for _, one in parts do
			one[1]:Destroy()
		end
	end)
	return function()
		alive = false
	end
end

-- A crescent that whips round a hit.
function Fx.slash(at, color, radius, side)
	local parts, n = {}, 13
	for i = 1, n do
		parts[i] = Fx.part(v(1, 1, 0.2), at, color)
	end
	local tilt = random:NextNumber(-0.6, 0.6)
	task.spawn(function()
		local began = os.clock()
		while true do
			local t = (os.clock() - began) / 0.36
			if t >= 1 then
				break
			end
			local face = CFrame.lookAt(at, workspace.CurrentCamera.CFrame.Position) * ang(0, 0, tilt)
			local e = 1 - (1 - t) ^ 3
			for i, p in parts do
				local k = (i - 1) / (n - 1)
				local a = (k * 2.3 + e * 2.6) * side
				p.Size = v(radius * 0.22, radius * 0.24 * math.sin(k * math.pi) * (1 - t * 0.7) + 0.02, 0.2)
				p.CFrame = face * ang(0, 0, a) * cf(0, radius * (0.75 + e * 0.35), -2)
				p.Transparency = t ^ 2
			end
			RunService.RenderStepped:Wait()
		end
		for _, p in parts do
			p:Destroy()
		end
	end)
end

-- A jagged star that flashes where a punch lands.
function Fx.spikes(at, color, size, seconds)
	local parts = {}
	for i = 1, 18 do
		parts[i] = Fx.part(v(0.1, 0.1, 0.1), at, if i > 9 then Color3.new(1, 1, 1) else color)
	end
	task.spawn(function()
		local began = os.clock()
		while true do
			local t = (os.clock() - began) / seconds
			if t >= 1 then
				break
			end
			local face = CFrame.lookAt(at, workspace.CurrentCamera.CFrame.Position)
			local e = 1 - (1 - t) ^ 3
			for i, p in parts do
				local long = size * (if i % 2 == 0 then 1 else 0.62) * (if i > 9 then 0.66 else 1) * (0.4 + e * 0.6)
				p.Size = v(size * 0.13 * (1 - t), long, 0.15)
				p.CFrame = face * ang(0, 0, i / 9 * math.pi * 2 + e * 0.5) * cf(0, long * 0.5, if i > 9 then -0.5 else 0)
			end
			RunService.RenderStepped:Wait()
		end
		for _, p in parts do
			p:Destroy()
		end
	end)
end

-- Puffs of blocky dust that roll outward along the ground.
function Fx.dust(at, count, size)
	for i = 1, few(count) do
		if #flying > 190 then
			return
		end
		local a = i / count * math.pi * 2 + random:NextNumber(-0.3, 0.3)
		local s = size * random:NextNumber(0.7, 1.3)
		local p = Fx.part(v(s, s, s), cf(at) * ang(a, a * 2, 0), Color3.fromRGB(236, 230, 222):Lerp(Color3.fromRGB(170, 158, 150), random:NextNumber()), { Material = Enum.Material.SmoothPlastic, Transparency = 0.12 })
		fling(p, v(math.cos(a), random:NextNumber(0.1, 0.5), math.sin(a)) * size * random:NextNumber(5, 9), v(random:NextNumber(-4, 4), random:NextNumber(-4, 4), 0), random:NextNumber(0.45, 0.85), 6)
	end
end

-- Round puffs of smoke that roll out of a blast, swell, and thin away.
function Fx.smoke(at, count, size, speed)
	for i = 1, few(count) do
		local a, lift = i / count * math.pi * 2 + random:NextNumber(-0.4, 0.4), random:NextNumber(-0.1, 0.8)
		local out = v(math.cos(a), lift, math.sin(a) * 0.6)
		local grey = random:NextNumber(0.62, 0.92)
		for k = 1, 3 do -- three lumps make one cloud
			local s = size * random:NextNumber(0.55, 1) * (if k == 1 then 1 else 0.7)
			local p = ball(Fx.part(v(s, s, s) * 0.4, at + out * size * 0.4, Color3.new(grey, grey, grey * 1.02), { Material = Enum.Material.SmoothPlastic, Transparency = 0.05 }))
			local life = random:NextNumber(0.7, 1.15)
			Kit.tween(p, life, { Position = at + out * speed + v(random:NextNumber(-1, 1), random:NextNumber(0, 1), random:NextNumber(-1, 1)) * size * 0.6, Size = v(s, s, s) }, Enum.EasingStyle.Quint)
			Kit.tween(p, life, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			Debris:AddItem(p, life + 0.05)
		end
	end
end
-- A white streak that hangs in the air behind something fast.
function Fx.streak(from, to, wide, color, seconds)
	local long = (to - from).Magnitude
	if long > 0.05 then
		local p = Fx.part(v(wide, wide, long), CFrame.lookAt((from + to) / 2, to), color, { Transparency = 0.45 })
		Kit.tween(p, seconds, { Size = v(0.05, 0.05, long), Transparency = 1 })
		Debris:AddItem(p, seconds + 0.05)
	end
end

-- A column of light that shoots up and thins out.
function Fx.pillar(at, color, width, seconds)
	for i, hue in { color, color:Lerp(Color3.new(1, 1, 1), 0.7) } do
		local w = width * (if i == 1 then 1 else 0.55)
		local p = Fx.part(v(260, w, w), cf(at + v(0, 128, 0)) * ang(0, 0, math.pi / 2), hue, { Shape = Enum.PartType.Cylinder, Transparency = if i == 1 then 0.45 else 0.1 })
		Kit.tween(p, seconds, { Size = v(260, 0.05, 0.05), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Debris:AddItem(p, seconds)
	end
end

function Fx.confetti(at, count)
	for _ = 1, few(count) do
		if #flying > 200 then
			return
		end
		local p = Fx.part(v(random:NextNumber(0.6, 1.5), 0.1, random:NextNumber(0.5, 1)), cf(at) * ang(random:NextNumber(0, 6), random:NextNumber(0, 6), 0), Color3.fromHSV(random:NextNumber(), 0.75, 1), { Material = Enum.Material.SmoothPlastic })
		fling(p, v(random:NextNumber(-26, 26), random:NextNumber(18, 46), random:NextNumber(-26, 26)), v(random:NextNumber(-14, 14), random:NextNumber(-14, 14), random:NextNumber(-14, 14)), random:NextNumber(1.8, 3.2), 26)
	end
end

function Fx.cracks(at, size)
	for i = 1, 11 do
		local a, spot = i / 11 * math.pi * 2 + random:NextNumber(-0.2, 0.2), cf(at + v(0, 0.12, 0))
		for k = 1, 3 do
			a += random:NextNumber(-0.35, 0.35)
			local len = size * random:NextNumber(0.28, 0.42)
			spot *= ang(0, if k == 1 then a else random:NextNumber(-0.7, 0.7), 0)
			local p = Fx.part(v(size * 0.09 / k, 0.1, len), spot * cf(0, 0, -len / 2), Color3.fromRGB(10, 6, 12), { Material = Enum.Material.SmoothPlastic })
			spot *= cf(0, 0, -len)
			Kit.tween(p, 1.8, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			Debris:AddItem(p, 1.8)
		end
	end
	Fx.burst(at, { Color3.fromRGB(110, 90, 80), Color3.fromRGB(80, 64, 60) }, 12, size * 2.6, size * 0.2, false)
end

-- Rotating rays that sit behind something.
function Fx.rays(at, color, radius, count)
	local parts, alive = {}, true
	for i = 1, count or 14 do
		parts[i] = Fx.part(v(radius * 0.05, radius, 0.1), at, color, { Transparency = 0.55 })
	end
	task.spawn(function()
		while alive do
			local camera = workspace.CurrentCamera
			local face = CFrame.lookAt(at, camera.CFrame.Position)
			for i, p in parts do
				p.CFrame = face * ang(0, 0, i / #parts * math.pi * 2 + os.clock() * 0.5) * cf(0, radius * 0.62, 6)
				p.Transparency = 0.55 + math.sin(os.clock() * 3 + i * 1.7) * 0.2
			end
			RunService.RenderStepped:Wait()
		end
		for _, p in parts do
			p:Destroy()
		end
	end)
	return function()
		alive = false
	end
end

-- Four-pointed glint that always faces the camera.
function Fx.glint(at, size, color, seconds)
	local anchor = Fx.part(v(0.1, 0.1, 0.1), at, color, { Transparency = 1 })
	local gui = Kit.make("BillboardGui", { Size = UDim2.fromScale(size, size), AlwaysOnTop = true, LightInfluence = 0, Parent = anchor })
	for i = 0, 1 do
		Kit.make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = if i == 0 then UDim2.fromScale(1, 0.09) else UDim2.fromScale(0.09, 1), BackgroundColor3 = color, Parent = gui }, {
			Kit.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Kit.make("UIGradient", { Rotation = i * 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }),
		})
	end
	local scale = Kit.make("UIScale", { Scale = 0.05, Parent = gui })
	Kit.tween(scale, seconds * 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(seconds * 0.5, function()
		Kit.tween(scale, seconds * 0.45, { Scale = 0 })
	end)
	Debris:AddItem(anchor, seconds)
end

-- Little numbers and words that float up.
function Fx.number(at, words, color, size, seconds)
	local long = seconds or 0.7
	local anchor = Fx.part(v(0.1, 0.1, 0.1), at, color, { Transparency = 1 })
	local gui = Kit.make("BillboardGui", { Size = UDim2.fromOffset(if seconds then 520 else 260, if seconds then 90 else 60), AlwaysOnTop = true, LightInfluence = 0, Parent = anchor })
	local label = Kit.fun(words, size or 30, { Size = UDim2.fromScale(1, 1), TextColor3 = color, Rotation = random:NextNumber(-9, 9), Parent = gui }, 4)
	Kit.tween(gui, long, { StudsOffsetWorldSpace = v(random:NextNumber(-1.5, 1.5), 4, 0) })
	task.delay(long - 0.3, function()
		Kit.fade(label, 0.3, 1)
	end)
	Debris:AddItem(anchor, long + 0.05)
end

-- Screen shake, added on top of whatever placed the camera this frame.
local power, untilAt, length = 0, 0, 1
function Fx.shake(amount, seconds)
	Input.rumble(amount * 0.7, math.min(seconds, 0.4))
	if not State.setting("reduced") then
		power, length, untilAt = amount, seconds, os.clock() + seconds
	end
end
function Fx.shaken(): CFrame
	local left = untilAt - os.clock()
	if left <= 0 then
		return CFrame.identity
	end
	local a = power * left / length
	return cf(random:NextNumber(-a, a), random:NextNumber(-a, a), 0) * ang(0, 0, random:NextNumber(-a, a) * 0.03)
end

function Fx.start()
	RunService:BindToRenderStep("Shake", Enum.RenderPriority.Camera.Value + 5, function()
		local camera = workspace.CurrentCamera
		if untilAt > os.clock() and camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CFrame *= Fx.shaken()
		end
	end)
end

return Fx
