--!nonstrict
-- Everything alive outside the menus: animals in their pens, gloves on hands, punching bags and shop circles.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Animals = require(Shared.Animals)
local Art = require(Shared.Art)
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Gloves = require(Shared.Gloves)
local ModelLibrary = require(Shared.ModelLibrary)
local Rules = require(Shared.Rules)
local Kit = require(script.Parent.Parent.UI.Kit)
local Fx = require(script.Parent.Fx)
local Rig = require(script.Parent.Rig)
local Sound = require(script.Parent.Sound)
local State = require(script.Parent.State)
local World = { busy = false, bodies = nil }
local player = Players.LocalPlayer
local v, cf, ang = Vector3.new, CFrame.new, CFrame.Angles

-- Stands a pen's animals in rows, giants at the back and little ones up front by the fence.
-- Every player works it out from the same list, so everyone sees the same pen.
local function arrange(list, shrink)
	local width, depth = Config.PenSize.Width - 10, Config.PenSize.Depth - 8
	local items = {}
	for _, owned in list do
		local natural = ModelLibrary.bounds(owned[2])
		local k = Rules.scale(owned[2], owned[3], 66, natural)
		if shrink and natural.Y * k > 20 then
			k = math.max(20 / natural.Y, k * shrink)
		end
		table.insert(items, { owned = owned, k = k, long = natural.Z * k, wide = natural.X * k, w = natural.X * k * 0.8 + 2, d = natural.Z * k * 0.62 + 2, tall = natural.Y * k })
	end
	table.sort(items, function(p, q)
		return if p.tall == q.tall then p.owned[1] < q.owned[1] else p.tall > q.tall
	end)
	local rows, row = {}, nil
	for _, item in items do
		if not row or row.w + item.w > width then
			row = { w = 0, d = 0, items = {} }
			table.insert(rows, row)
		end
		table.insert(row.items, item)
		row.w += item.w
		row.d = math.max(row.d, item.d)
	end
	local total = 0
	for _, r in rows do
		total += r.d
	end
	-- Too many giants for one pen: all of them come down a size, so each still has room to move.
	if total > depth * 1.05 and not shrink then
		return arrange(list, math.clamp((depth / total) ^ 0.42, 0.68, 1))
	end
	-- A pen full of giants overlaps a little instead of spilling over the fence.
	local squeeze = math.min(1, depth / math.max(1, total))
	local z = depth / 2
	for i, r in rows do
		local spread = if r.w < width then (width - r.w) / (#r.items + 1) else 0
		local x = -math.min(r.w, width) / 2 - (if r.w < width then (width - r.w) / 2 - spread else 0)
		local fit = math.min(1, width / r.w)
		for _, item in r.items do
			local side = if i % 2 == 0 then -1 else 1
			local across = (x + item.w * fit / 2) * side
			if #r.items == 1 then -- lone giants step left and right so they don't hide each other
				across = side * math.clamp((width - item.wide) / 2, 6, 20)
			end
			-- Nobody's nose hangs over the front fence.
			item.at = v(across, 0, math.max(z - r.d * squeeze / 2, math.min(depth / 2, item.long / 2 - depth / 2)))
			x += item.w * fit + spread
		end
		z -= r.d * squeeze
	end
	return items
end
World.arrange = arrange

-- Only for showing what you are aiming at. Animals have no outline otherwise.
function World.outline(model, color: Color3)
	local h = Instance.new("Highlight")
	h.FillTransparency, h.OutlineColor, h.DepthMode = 1, color, Enum.HighlightDepthMode.Occluded
	h.Parent = model
	return h
end

local function tag(owned, income, tall)
	local f = math.clamp(tall / 11, 1, 3.4)
	local animal, size, mutation = Animals.ById[owned[2]], Config.Sizes[owned[3]], Config.Mutations[owned[4]]
	local gui = Kit.make("BillboardGui", { Name = "Tag", Size = UDim2.fromScale(11 * f, 4 * f), MaxDistance = 90 * f, LightInfluence = 0 })
	local top = string.upper(`{size.name} {mutation.name}`)
	for i, line in { { top, if owned[4] > 1 then mutation.glow else size.color }, { animal.name, Config.Rarities[animal.rarity].color }, { `{Format.cash(income)}/s`, Color3.fromRGB(120, 255, 80) } } do
		local label = Kit.text(line[1], 20, { TextScaled = true, Size = UDim2.fromScale(1, 0.33), Position = UDim2.fromScale(0, (i - 1) * 0.33), TextColor3 = line[2], Parent = gui }, 2.5)
		if i == 3 and animal.rarity >= 7 then -- the best ones earn in rainbow
			Kit.rainbowText(label)
		end
	end
	return gui
end

-- Magic that drifts off the rarer animals, coloured by where they come from.
local MAGIC = { z1 = { Color3.fromRGB(120, 255, 110), Color3.fromRGB(255, 160, 210) }, z2 = { Color3.fromRGB(255, 214, 90), Color3.fromRGB(60, 240, 226) }, z3 = { Color3.fromRGB(210, 246, 255), Color3.fromRGB(90, 214, 255) }, z4 = { Color3.fromRGB(255, 190, 60), Color3.fromRGB(255, 70, 20) }, z5 = { Color3.fromRGB(255, 130, 250), Color3.fromRGB(110, 200, 255) }, z6 = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 100, 170) }, z7 = { Color3.fromRGB(255, 236, 130), Color3.fromRGB(255, 90, 90) }, bo = { Color3.fromRGB(230, 250, 255), Color3.fromRGB(90, 214, 255) } }

local function aura(rig, id, mutation, tall)
	local rarity = Animals.ById[id].rarity
	if rarity < 4 and mutation < 4 then
		return nil
	end
	local pair = MAGIC[string.sub(id, 1, 2)]
	local a, b = pair[1], pair[2]
	if mutation > 1 then
		a, b = Config.Mutations[mutation].glow, Config.Mutations[mutation].color:Lerp(a, 0.3)
	end
	local core = rig.model.PrimaryPart
	local motes = Instance.new("ParticleEmitter")
	local ember = string.sub(id, 1, 2) == "z4"
	motes.Color = ColorSequence.new(a, b)
	motes.LightEmission, motes.LightInfluence = 0.9, 0
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.25 + tall * 0.022), NumberSequenceKeypoint.new(1, 0) })
	motes.Lifetime, motes.Speed = NumberRange.new(1.4, 2.6), NumberRange.new(tall * 0.06, tall * 0.16)
	motes.Acceleration = v(0, (if ember then 0.22 else 0.07) * tall, 0)
	motes.SpreadAngle, motes.Rotation, motes.RotSpeed = Vector2.new(180, 180), NumberRange.new(0, 360), NumberRange.new(-90, 90)
	motes.Rate = 3 + rarity * 1.5
	if rarity >= 6 then -- square embers off the fire at its feet
		motes.Texture = Art.ember or motes.Texture
		motes.Rotation, motes.RotSpeed = NumberRange.new(0), NumberRange.new(0)
		motes.Acceleration, motes.Rate = v(0, 0.24 * tall, 0), 8 + rarity * 2
	end
	motes.Enabled = false
	motes.Parent = core
	if rarity >= 7 then
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = b, math.min(60, tall * 1.1), 1.1
		light.Parent = core
	end
	return motes
end

-- Words and hearts that float up from an animal.
local function puff(body, words, color)
	Fx.number(body.at.Position + v(0, body.tall * 1.05, 0), words, color, 26 + math.min(26, body.tall * 0.6))
end

-- Behaviour ---------------------------------------------------------------
-- Every animal holds its own spot and faces the fence. It breathes and looks about, and now and then shows off.
-- Positions are flat points in the pen: x across, y toward the back.
local HALF = Vector2.new(Config.PenSize.Width / 2 - 3, Config.PenSize.Depth / 2 - 3)
local function flat(body): Vector2
	return Vector2.new(body.x, body.z)
end
local function inside(body, at: Vector2): Vector2
	local r = math.min(body.reach, 34)
	return Vector2.new(math.clamp(at.X, r - HALF.X, HALF.X - r), math.clamp(at.Y, r - HALF.Y, HALF.Y - r))
end

local function decide(body, mates, now)
	local was = body.act
	body.act, body.since, body.done, body.arrived = nil, now, false, false
	body.want = Vector2.new(body.x + body.turned * 16, -HALF.Y - 40) -- faces the people at the fence
	-- A hop for its owner when they come up close.
	local guest = body.guest
	if guest and now > (body.hello or 0) then
		body.hello = now + math.random(16, 30)
		body.act, body.length, body.want = if body.tall > 24 then "roar" else "jump", if body.tall > 24 then 2.4 else 1.1, guest
		puff(body, if math.random() < 0.5 then "<3" else "HI!", Color3.fromRGB(255, 110, 170))
		return
	end
	-- Someone new moved in, so its own spot has shifted.
	local away = (body.home - flat(body)).Magnitude
	if away > 12 then
		body.act, body.spot, body.length, body.trot = "walk", inside(body, body.home), 14, false
		return
	end
	-- Most of the time it simply stands there and breathes.
	if was ~= "rest" then
		body.act, body.length = "rest", math.random(35, 80) / 10
		return
	end
	-- Little ones wander a few steps around their own spot. Giants hold their ground.
	if body.tall < 16 and math.random() < 0.55 then
		for _ = 1, 6 do
			local spot = inside(body, body.home + Vector2.new(math.random(-10, 10), math.random(-8, 8)))
			local free = (spot - flat(body)).Magnitude > 3
			for _, mate in mates do
				if mate ~= body and (flat(mate) - spot).Magnitude < (mate.reach + body.reach) * 0.62 then
					free = false
				end
			end
			if free then
				body.act, body.spot, body.length, body.trot = "walk", spot, 14, math.random() < 0.4
				return
			end
		end
	end
	local total, list = 0, {}
	for _, habit in Rig.HABITS[body.rig.kind] or Rig.HABITS.quad do
		local weight = habit[3]
		if body.tall > 20 then
			weight *= if habit[1] == "jump" or habit[1] == "sniff" then 0 else 2
		end
		total += weight
		table.insert(list, { habit, weight })
	end
	if body.rig.winged then
		total += 3
		table.insert(list, { { "fly", 3.2 }, 3 })
	end
	local roll = math.random() * total
	local pick = list[1][1]
	for _, item in list do
		roll -= item[2]
		if roll <= 0 then
			pick = item[1]
			break
		end
	end
	body.act = pick[1]
	body.length = pick[2] * math.clamp((body.k / 2.4) ^ 0.35, 0.9, 1.5)
end

local function live(body, mates, now, dt)
	local e = now - body.since
	if not body.act or e > body.length then
		decide(body, mates, now)
		e = 0
	end
	local face = nil
	body.stride = if body.act == "walk" and not body.arrived and e < body.length - 0.35 then math.min(1, body.stride + dt * 3.5) else math.max(0, body.stride - dt * 3.5)
	if body.act == "walk" then
		local gap = body.spot - flat(body)
		if body.arrived or gap.Magnitude < 0.6 + body.k * 0.2 then
			-- Slows to a stand before choosing what to do next.
			body.arrived = true
			if body.stride <= 0 then
				body.length = 0
			end
		else
			local pace = if body.trot then 1.9 else 1
			local speed = 3.4 * math.sqrt(body.k) * pace * body.stride
			local step = gap.Unit * math.min(gap.Magnitude, speed * dt)
			face = gap.Unit
			-- Turns first, then sets off, so it never slides sideways.
			local ahead = Vector2.new(math.sin(body.yaw), math.cos(body.yaw))
			local ready = math.max(0, ahead:Dot(face))
			body.x += step.X * ready
			body.z += step.Y * ready
			body.phase += step.Magnitude * ready / body.k
		end
	elseif body.want then
		local gap = body.want - flat(body)
		face = if gap.Magnitude > 0.1 then gap.Unit else nil
	end
	-- Nudged out of the way of anything bigger.
	for _, mate in mates do
		if mate ~= body and (mate.tall > body.tall or (mate.tall == body.tall and mate.seed > body.seed)) then
			local apart = flat(body) - flat(mate)
			local room = (mate.reach + body.reach) * 0.62
			if apart.Magnitude < room and apart.Magnitude > 0.01 then
				local shove = apart.Unit * (room - apart.Magnitude) * math.min(1, dt * 3)
				local to = inside(body, flat(body) + shove)
				body.phase += (to - flat(body)).Magnitude / body.k
				body.x, body.z = to.X, to.Y
			end
		end
	end
	if face then
		local goal = math.atan2(face.X, face.Y)
		local turn = (goal - body.yaw + math.pi) % (2 * math.pi) - math.pi
		body.yaw += turn * math.min(1, dt * 3.2 / math.max(1, body.k / 3))
		body.phase += math.abs(turn) * dt * 0.5
	end
	-- yaw 0 looks toward the back of the pen (+Z), and animals are sculpted facing -Z.
	local at = body.origin * cf(body.x, 0, body.z) * ang(0, body.yaw + math.pi, 0)
	body.at = at
	if body.shade.Parent then
		body.shade.CFrame = at * cf(0, 0.12, 0) * ang(0, 0, math.pi / 2)
	end
	body.anchor.WorldPosition = at.Position
	local clock = (now + body.seed) * math.clamp((2.6 / body.k) ^ 0.6, 0.5, 1.15)
	local pop = (now - body.born) / 0.6
	if pop < 1 then
		at *= cf(0, (1 - math.max(0, pop) ^ 2) * (24 + body.tall), 0) * ang(0, pop * math.pi * 2, 0) -- falls in from above
	end
	if body.act == "walk" then
		Rig.walk(body.rig, at, body.phase, clock, if body.trot then 1.6 else 1, body.stride)
	else
		Rig.act(body.rig, at, body.act, e, body.length, clock)
		-- The big moments shake the ground.
		local p = e / body.length
		if not body.done and p > (if body.act == "stomp" then 0.56 else 0.24) and (body.act == "roar" or body.act == "pound" or body.act == "stomp" or body.act == "strike") then
			body.done = true
			local near = (workspace.CurrentCamera.CFrame.Position - at.Position).Magnitude < 60 + body.tall * 2
			if near and not State.setting("fast") then
				Fx.ring(at * cf(0, 0.4, 0), body.glow, body.tall * 0.9 + 4, 0.7, nil, 0.4 + body.tall * 0.05)
				if body.act == "roar" then
					puff(body, if body.tall > 20 then "ROOOAR!" else "RAWR!", body.glow)
					Sound.play("bass", math.clamp(1.5 - body.tall / 40, 0.4, 1.5), math.min(0.35, body.tall / 90))
				end
				if body.tall > 24 then
					Fx.shake(0.12, 0.35)
				end
			end
		end
	end
end

local bodies = {}
World.bodies = bodies
local function pens()
	local folder = ReplicatedStorage:WaitForChild("Pens")
	local function watch(pen)
		local shown = {}
		local function draw()
			local origin, want = pen:GetAttribute("Origin"), {}
			for _, item in arrange(HttpService:JSONDecode(pen:GetAttribute("Pen") or "[]")) do
				want[item.owned[1]] = item
			end
			for uid, body in shown do
				local item = want[uid]
				-- Swaps the simple stand-in for the real thing if its mesh turned up late.
				local better = body.rig.model:GetAttribute("Plain") and ModelLibrary.ready(body.rig.model.Name)
				if item and not better and math.abs(item.k / body.k - 1) < 0.02 then
					body.home = Vector2.new(item.at.X, item.at.Z)
					body.gui:GetChildren()[3].Text = `{Format.cash(item.owned[5])}/s`
				else
					if item then -- same animal, new size: it carries on from where it stood
						item.from = body
					end
					body.rig.model:Destroy()
					body.anchor:Destroy()
					body.shade:Destroy()
					table.remove(bodies, table.find(bodies, body))
					shown[uid] = nil
				end
			end
			for uid, item in want do
				if shown[uid] then
					continue
				end
				local owned = item.owned
				local rig = Rig.new(owned[2], { scale = item.k, mutation = owned[4] })
				local at = origin * cf(item.at)
				local anchor = Instance.new("Attachment")
				anchor.WorldPosition = at.Position
				anchor.Parent = workspace.Terrain
				local gui = tag(owned, owned[5], item.tall)
				gui.StudsOffsetWorldSpace = v(0, item.tall + 2 + item.tall * 0.12, 0)
				gui.Adornee = anchor
				gui.Parent = rig.model
				rig.model.Parent = workspace
				Rig.pose(rig, at, "still", 0)
				local wide = math.min(item.wide, item.long) * 0.8
				local shade = Fx.part(v(0.06, wide, wide), v(0, 0, 0), Color3.fromRGB(0, 40, 0), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.SmoothPlastic, Transparency = 0.62 })
				local id = owned[2]
				local magic = MAGIC[string.sub(id, 1, 2)]
				local body = {
					turned = math.random(-10, 10) / 10, shade = shade, rig = rig, at = at, anchor = anchor, gui = gui, tall = item.tall, k = item.k, seed = (string.byte(uid, -1) + string.byte(uid, -2) * 3) * 0.37, born = os.clock(), made = os.clock(), pen = pen, origin = origin,
					x = item.at.X, z = item.at.Z, home = Vector2.new(item.at.X, item.at.Z), stride = 0, yaw = math.pi, phase = 0, since = 0, length = 0, reach = math.min(item.wide, item.long) * 0.4 + 0.5,
					rare = Animals.ById[id].rarity >= 5 or owned[4] >= 4, glow = if owned[4] > 1 then Config.Mutations[owned[4]].glow else magic[2], motes = aura(rig, id, owned[4], item.tall),
				}
				if item.from then
					body.x, body.z, body.yaw, body.born, body.made = item.from.x, item.from.z, item.from.yaw, 0, item.from.made
				end
				shown[uid] = body
				table.insert(bodies, body)
			end
		end
		pen:GetAttributeChangedSignal("Pen"):Connect(draw)
		-- On a brand new server the animals may still be arriving. Better to wait a moment than to show stand-ins.
		local models = ReplicatedStorage:WaitForChild("Models")
		local began = os.clock()
		while not models:GetAttribute("Ready") and os.clock() - began < 15 do
			task.wait(0.1)
		end
		models:GetAttributeChangedSignal("Ready"):Connect(draw)
		draw()
	end
	for _, pen in folder:GetChildren() do
		task.spawn(watch, pen)
	end
	-- The nearest animals move every frame and the rest a little less often, so big servers stay smooth on phones.
	local lively = {}
	task.spawn(function()
		while true do
			local eye = workspace.CurrentCamera.CFrame.Position
			local list = table.clone(bodies)
			table.sort(list, function(a, b)
				return (a.at.Position - eye).Magnitude < (b.at.Position - eye).Magnitude
			end)
			lively = {}
			for i, body in list do
				local most = if State.setting("fast") then 6 elseif Kit.compact then 12 else 24
				local seen = (body.at.Position - eye).Magnitude < 260 + body.tall * 3
				local near = i <= most and seen
				-- Animals behind you still live, just at a third of the speed.
				local away = body.at.Position - eye
				local behind = away.Magnitude > 40 + body.tall and away.Unit:Dot(workspace.CurrentCamera.CFrame.LookVector) < 0.15
				body.skip = if near and not behind then 1 elseif seen then 3 else 0
				if seen then
					table.insert(lively, body)
				end
				if body.motes then
					body.motes.Enabled = near and not State.setting("fast")
				end
			end
			task.wait(0.6)
		end
	end)
	-- The best animals glitter.
	task.spawn(function()
		while true do
			task.wait(if State.setting("fast") then 1.2 else 0.3)
			local body = if #lively > 0 and not World.busy then lively[math.random(1, #lively)] else nil
			if body and body.rare then
				local h = body.tall
				Fx.glint(body.at.Position + v(math.random(-50, 50) / 100 * h, math.random(25, 100) / 100 * h, math.random(-50, 50) / 100 * h), 2 + h * 0.13, body.glow, 0.9)
			end
		end
	end)
	local tick = 0
	RunService.RenderStepped:Connect(function(dt)
		if World.busy then
			return
		end
		local now = os.clock()
		dt = math.min(dt, 0.1)
		-- Animals greet the player whose pen it is.
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local flock = {}
		for _, body in bodies do
			flock[body.pen] = flock[body.pen] or {}
			table.insert(flock[body.pen], body)
		end
		tick += 1
		for i, body in lively do
			-- Distant ones take turns: each moves every third frame.
			body.owed = math.min(0.2, (body.owed or 0) + dt)
			if body.rig.model.Parent and (body.skip == 1 or (tick + i) % 3 == 0) then
				local dt = body.owed
				body.owed = 0
				body.guest = nil
				if root and body.pen:GetAttribute("Owner") == player.UserId then
					local at = body.origin:PointToObjectSpace(root.Position)
					if (Vector2.new(at.X, at.Z) - flat(body)).Magnitude < 26 + body.reach then
						body.guest = Vector2.new(at.X, at.Z)
					end
				end
				live(body, flock[body.pen], now, dt)
			end
		end
	end)
end

-- Everyone wears the gloves they have equipped.
local spinning = {} -- [glove] = the function that moves its circling parts
local function dress(who)
	local worn = {}
	local function put()
		for _, glove in worn do
			spinning[glove] = nil
			glove:Destroy()
		end
		worn = {}
		local character = who.Character
		if not character then
			return
		end
		for name, side in { RightHand = 1, LeftHand = -1, ["Right Arm"] = 1, ["Left Arm"] = -1 } do
			local limb = character:FindFirstChild(name)
			if limb then
				local glove, spin = Gloves.wear(limb, who:GetAttribute("Glove") or 1, side)
				glove.Parent = character
				spinning[glove] = spin
				table.insert(worn, glove)
			end
		end
	end
	who:GetAttributeChangedSignal("Glove"):Connect(put)
	who.CharacterAdded:Connect(function(character)
		character:WaitForChild("Humanoid", 10)
		task.wait(0.3)
		put()
		-- The avatar is resized once its looks arrive, so fit the gloves again.
		local limb = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
		local size = limb and limb.Size
		for _ = 1, 12 do
			task.wait(0.5)
			if not limb or not limb.Parent then
				return
			end
			if (limb.Size - size).Magnitude > 0.02 then
				size = limb.Size
				put()
			end
		end
	end)
	put()
end
Players.PlayerRemoving:Connect(function(who)
	for glove in spinning do
		if not glove.Parent or glove.Parent == who.Character then
			spinning[glove] = nil
		end
	end
end)
local beat = 0
RunService.RenderStepped:Connect(function()
	local eye, now = workspace.CurrentCamera.CFrame.Position, os.clock()
	beat += 1
	for glove, spin in spinning do
		local fist = glove.PrimaryPart
		if not fist or not glove.Parent then
			spinning[glove] = nil
		elseif (beat % 2 == 0 or not Kit.compact) and (fist.Position - eye).Magnitude < (if State.setting("fast") then 24 else 70) then
			spin(now)
		end
	end
end)

-- Drops the animals caught since `since` into the player's own pen. Returns where the first one lands.
function World.arrive(since: number)
	local first = nil
	World.newest = nil
	for _, body in bodies do
		if body.pen:GetAttribute("Owner") == player.UserId and body.made >= since then
			body.born, body.made = os.clock() + 0.5, 0
			first = first or body.at.Position + v(0, body.tall * 0.4, 0)
			if body.rare and not World.newest then
				World.newest = { at = body.at.Position + v(0, body.tall * 0.45, 0), tall = body.tall, glow = body.glow }
			end
			task.delay(1.1, function()
				if body.rig.model.Parent then
					puff(body, "NEW!", Color3.fromRGB(120, 255, 90))
					Fx.ring(body.at * cf(0, 0.4, 0), body.glow, body.tall + 6, 0.8, nil, 1)
					Sound.chime(4, 1.1)
				end
			end)
		end
	end
	return first
end

-- Scenery far down the lane is taken out until the camera gets near it.
local function cull()
	local lane = workspace:WaitForChild("Map"):WaitForChild("Lane")
	local far = {}
	for _, zone in lane:GetChildren() do
		local details = zone:FindFirstChild("Details")
		if details then
			table.insert(far, { home = zone, details = details, z = details:GetAttribute("Z"), edge = details:GetAttribute("Z") + Config.Lane.ZoneLength / 2, words = (function()
				local label = zone:FindFirstChild("ZoneName", true)
				return label and label.Parent
			end)() })
		end
	end
	while true do
		local z = workspace.CurrentCamera.CFrame.Position.Z
		local sight = if State.setting("fast") then 190 elseif Kit.compact then 260 else 360
		for _, item in far do
			local want = if math.abs(z - item.z) < sight then item.home else nil
			if item.details.Parent ~= want then
				item.details.Parent = want
			end
			-- The zone's name steps aside when you are right on top of it, or it would fill the screen.
			if item.words then
				item.words.Enabled = math.abs(z - item.edge) > 55 and item.words:GetAttribute("Off") ~= true
			end
		end
		task.wait(0.25)
	end
end

local swings = {}
-- Gives a punching bag a shove. Local -Z of the plot is where the boxer stands.
function World.knock(plot: number, power: number)
	local folder = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild(`Plot{plot}`)
	local bag = folder and folder:FindFirstChild("BagStand") and folder.BagStand:FindFirstChild("Bag")
	if bag then
		local s = swings[plot]
		if s and s.bag ~= bag then -- it was upgraded while still swinging
			s = nil
		end
		s = s or { bag = bag, home = bag:GetPivot(), a = 0, w = 0 }
		s.w = math.min(9, s.w + power)
		-- Ouch: crosses for eyes for a moment.
		s.ouch = os.clock() + 0.28
		if not s.hurt then
			s.hurt = true
			for _, p in bag:GetChildren() do
				if p.Name == "Calm" or p.Name == "Hurt" then
					p.Transparency = if p.Name == "Calm" then 1 else 0
				end
			end
		end
		swings[plot] = s
		return bag
	end
	return nil
end
local function bags()
	RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.05)
		for plot, s in swings do
			if s.hurt and os.clock() > s.ouch then
				s.hurt = false
				for _, p in s.bag:GetChildren() do
					if p.Name == "Calm" or p.Name == "Hurt" then
						p.Transparency = if p.Name == "Calm" then 0 else 1
					end
				end
			end
			s.w += (-s.a * 90 - s.w * 5) * dt
			s.a = math.clamp(s.a + s.w * dt, -0.7, 0.7)
			s.bag:PivotTo(s.home * ang(-s.a, 0, math.sin(os.clock() * 9) * s.a * 0.12))
			if not s.hurt and math.abs(s.a) < 0.002 and math.abs(s.w) < 0.02 then
				s.bag:PivotTo(s.home)
				swings[plot] = nil
			end
		end
	end)
	-- Whatever circles the better bags keeps turning.
	task.spawn(function()
		local list, looked = {}, 0
		while true do
			if os.clock() - looked > 1 then
				list, looked = {}, os.clock()
				for _, folder in workspace.Map:GetChildren() do
					local orbit = folder:FindFirstChild("BagStand") and folder.BagStand:FindFirstChild("Orbit")
					if orbit then
						table.insert(list, { orbit = orbit, home = orbit:GetPivot().Position })
					end
				end
			end
			for i, item in list do
				if item.orbit.Parent then
					item.orbit:PivotTo(cf(item.home + v(0, math.sin(os.clock() * 1.6 + i) * 0.5, 0)) * ang(0, os.clock() * 1.5, 0))
				end
			end
			RunService.Heartbeat:Wait()
		end
	end)
	-- Other players' bags swing too while they train.
	task.spawn(function()
		while true do
			task.wait(0.45)
			for _, who in Players:GetPlayers() do
				if who ~= player and who:GetAttribute("Training") then
					World.knock(who:GetAttribute("Plot") or 0, 3)
				end
			end
		end
	end)
end

-- Step into a shop's circle to open it. Step out to close it.
local function stations(open, panels)
	local folder = workspace:WaitForChild("Map"):WaitForChild("Stations")
	local inside = nil
	task.spawn(function()
		while true do
			task.wait(0.12)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not root or World.busy then
				continue
			end
			local now = nil
			for _, pad in folder:GetChildren() do
				local radius = pad:GetAttribute("Radius")
				if radius and (v(root.Position.X, 0, root.Position.Z) - v(pad.Position.X, 0, pad.Position.Z)).Magnitude < radius then
					now = pad:GetAttribute("Panel")
				end
			end
			if now ~= inside then
				if now and not panels[now].visible then
					open[now]()
				elseif inside and panels[inside].visible then
					panels[inside].close()
				end
				inside = now
			end
		end
	end)
end

-- The shopkeepers breathe, look about, and hop or wave when you come near.
local function keepers()
	local HELLO = { "HI!", "WELCOME!", "PSST!", "<3", "BIG PUNCH!" }
	local crew = {}
	for _, d in workspace:WaitForChild("Map"):GetDescendants() do
		if d.Name == "KeeperSpot" then
			local id, tall = d:GetAttribute("Animal"), d.Size.Y
			local rig = Rig.new(id, { scale = tall / (ModelLibrary.bounds(id)).Y })
			rig.model.Name, rig.model.Parent = "Shopkeeper", workspace
			table.insert(crew, { rig = rig, at = d.CFrame * cf(0, -tall / 2, 0), tall = tall, act = 0, next = 0 })
			Rig.pose(rig, crew[#crew].at, "idle", 0)
			local still = d.Parent:FindFirstChild("Keeper")
			if still then
				still:Destroy()
			end
		end
	end
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local eye = workspace.CurrentCamera.CFrame.Position
		for _, one in crew do
			if (one.at.Position - eye).Magnitude < 220 then
				if root and now > one.next and (root.Position - one.at.Position).Magnitude < 60 then
					one.act, one.next = now, now + math.random(7, 12)
					Fx.number(one.at.Position + v(0, one.tall * 1.05, 0), HELLO[math.random(#HELLO)], Color3.fromRGB(255, 236, 120), 30)
				end
				if now - one.act < 1.2 then
					Rig.act(one.rig, one.at, "jump", now - one.act, 1.2, now)
				else
					Rig.pose(one.rig, one.at, "idle", now)
				end
			end
		end
	end)
end

function World.start(open, panels)
	pens()
	bags()
	stations(open, panels)
	task.spawn(cull)
	task.spawn(keepers)
	for _, who in Players:GetPlayers() do
		task.spawn(dress, who)
	end
	Players.PlayerAdded:Connect(dress)
end

return World
