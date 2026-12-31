--!nonstrict
-- Everything alive outside the menus: animals in their pens, gloves on hands, punching bags and shop circles.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Animals = require(Shared.Animals)
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Gloves = require(Shared.Gloves)
local ModelLibrary = require(Shared.ModelLibrary)
local Rules = require(Shared.Rules)
local Kit = require(script.Parent.Parent.UI.Kit)
local Fx = require(script.Parent.Fx)
local Rig = require(script.Parent.Rig)
local State = require(script.Parent.State)
local World = { busy = false }
local player = Players.LocalPlayer
local v, cf, ang = Vector3.new, CFrame.new, CFrame.Angles

-- Stands a pen's animals in rows, giants at the back and little ones up front by the fence.
-- Every player works it out from the same list, so everyone sees the same pen.
local function arrange(list)
	local width, depth = Config.PenSize.Width - 10, Config.PenSize.Depth - 8
	local items = {}
	for _, owned in list do
		local natural = ModelLibrary.bounds(owned[2])
		local k = Rules.scale(owned[2], owned[3], 66, natural)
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

function World.outline(model, color: Color3?)
	if not color and model:GetAttribute("Inked") then
		return Instance.new("Folder") -- its outline is part of the mesh
	end
	local h = Instance.new("Highlight")
	h.FillTransparency, h.OutlineColor, h.DepthMode = 1, color or Color3.new(0, 0, 0), Enum.HighlightDepthMode.Occluded
	h.Parent = model
	return h
end

local function tag(owned, income, tall)
	local f = math.clamp(tall / 11, 1, 3.4)
	local animal, size, mutation = Animals.ById[owned[2]], Config.Sizes[owned[3]], Config.Mutations[owned[4]]
	local gui = Kit.make("BillboardGui", { Name = "Tag", Size = UDim2.fromScale(11 * f, 4 * f), MaxDistance = 90 * f, LightInfluence = 0 })
	local top = string.upper(`{size.name} {mutation.name}`)
	for i, line in { { top, if owned[4] > 1 then mutation.glow else size.color }, { animal.name, Config.Rarities[animal.rarity].color }, { `{Format.cash(income)}/s`, Color3.fromRGB(120, 255, 80) } } do
		Kit.text(line[1], 20, { TextScaled = true, Size = UDim2.fromScale(1, 0.33), Position = UDim2.fromScale(0, (i - 1) * 0.33), TextColor3 = line[2], Parent = gui }, 2.5)
	end
	return gui
end

local bodies = {}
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
				if item then
					body.goal = origin * cf(item.at)
					body.gui:GetChildren()[3].Text = `{Format.cash(item.owned[5])}/s`
				else
					body.rig.model:Destroy()
					body.anchor:Destroy()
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
				local body = { rig = rig, at = at, goal = at, anchor = anchor, gui = gui, tall = item.tall, k = item.k, seed = (string.byte(uid, -1) + string.byte(uid, -2) * 3) * 0.37, born = os.clock(), rare = Animals.ById[owned[2]].rarity >= 6 or owned[4] >= 4, glow = if owned[4] > 1 then Config.Mutations[owned[4]].glow else Color3.new(1, 1, 1) }
				shown[uid] = body
				table.insert(bodies, body)
			end
		end
		pen:GetAttributeChangedSignal("Pen"):Connect(draw)
		draw()
	end
	for _, pen in folder:GetChildren() do
		task.spawn(watch, pen)
	end
	-- Only the nearest animals move or get an outline, so big servers stay smooth on phones.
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
				local most = if State.setting("fast") then 5 elseif Kit.compact then 9 else 14
				local near = i <= most and (body.at.Position - eye).Magnitude < 170 + body.tall * 2
				if near then
					table.insert(lively, body)
				end
				if near and not body.line then
					body.line = World.outline(body.rig.model)
				elseif not near and body.line then
					body.line:Destroy()
					body.line = nil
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
	RunService.RenderStepped:Connect(function(dt)
		if World.busy then
			return
		end
		local now = os.clock()
		for _, body in lively do
			if body.rig.model.Parent then
				local pop = math.clamp((now - body.born) / 0.5, 0, 1)
				-- Giants breathe slowly, little ones bounce. When the pen is rearranged they stroll to their new spot.
				local pace = 2.2 / math.sqrt(body.k)
				local hop = if pop < 1 then math.sin(pop * math.pi) * 5 * body.k ^ 0.5 else math.abs(math.sin(now * pace + body.seed)) * 0.12 * body.k
				if (body.goal.Position - body.at.Position).Magnitude > 0.05 then
					body.at = body.at:Lerp(body.goal, math.min(1, dt * 4))
					body.anchor.WorldPosition = body.at.Position
				end
				Rig.pose(body.rig, body.at * cf(0, hop, 0) * ang(0, math.sin(now * 0.4 + body.seed) * 0.35, 0), "idle", (now + body.seed) * math.clamp(2.4 / body.k, 0.35, 1.2))
			end
		end
	end)
end

-- Everyone wears the gloves they have equipped.
local function dress(who)
	local worn = {}
	local function put()
		for _, glove in worn do
			glove:Destroy()
		end
		worn = {}
		local character = who.Character
		if not character then
			return
		end
		for _, hand in { "RightHand", "LeftHand", "Right Arm", "Left Arm" } do
			local limb = character:FindFirstChild(hand)
			if limb then
				local glove = Gloves.build(who:GetAttribute("Glove") or 1, 0.78, true)
				local drop = if string.find(hand, "Arm") then -1.1 else -0.35
				glove:PivotTo(limb.CFrame * cf(0, drop, 0) * ang(-math.pi / 2, 0, 0) * (if string.sub(hand, 1, 1) == "L" then ang(0, 0, math.pi) else CFrame.identity))
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1, weld.Parent = limb, glove.PrimaryPart, glove
				glove.Name = "WornGlove"
				glove.Parent = character
				table.insert(worn, glove)
			end
		end
	end
	who:GetAttributeChangedSignal("Glove"):Connect(put)
	who.CharacterAdded:Connect(function(character)
		character:WaitForChild("Humanoid", 10)
		task.wait(0.3)
		put()
	end)
	put()
end

local swings = {}
-- Gives a punching bag a shove. Local -Z of the plot is where the boxer stands.
function World.knock(plot: number, power: number)
	local folder = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild(`Plot{plot}`)
	local bag = folder and folder:FindFirstChild("BagStand") and folder.BagStand:FindFirstChild("Bag")
	if bag then
		local s = swings[plot] or { bag = bag, home = bag:GetPivot(), a = 0, w = 0 }
		s.w = math.min(9, s.w + power)
		swings[plot] = s
		return bag
	end
	return nil
end
local function bags()
	RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.05)
		for plot, s in swings do
			s.w += (-s.a * 90 - s.w * 5) * dt
			s.a = math.clamp(s.a + s.w * dt, -0.7, 0.7)
			s.bag:PivotTo(s.home * ang(-s.a, 0, math.sin(os.clock() * 9) * s.a * 0.12))
			if math.abs(s.a) < 0.002 and math.abs(s.w) < 0.02 then
				s.bag:PivotTo(s.home)
				swings[plot] = nil
			end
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

function World.start(open, panels)
	pens()
	bags()
	stations(open, panels)
	for _, who in Players:GetPlayers() do
		task.spawn(dress, who)
	end
	Players.PlayerAdded:Connect(dress)
end

return World
