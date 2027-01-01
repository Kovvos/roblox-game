-- Every act of every body type, then two minutes of life in a full pen.
-- lune run tests/pens.luau [act names to draw into build/scene_acts.json]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local rig = require("./rig")
local pose = require("./pose")
local V3, CF = roblox.Vector3, roblox.CFrame
local Rig = rig.require(rig.client.Main.Parent.Controllers.Rig)
local Animals = rig.require(rig.shared.Animals)
local Config = rig.require(rig.shared.Config)
local passed, failed = 0, 0
local function check(name, ok, extra)
	if ok then
		passed += 1
	else
		failed += 1
		print("  FAIL " .. name .. (if extra ~= nil then "  -> " .. tostring(extra) else ""))
	end
end

local stage = CF.new(0, 0, 0)
local function places(r)
	local list = {}
	for i, part in r.parts do
		list[i] = part.CFrame
	end
	return list
end
local seen = {}
for _, animal in Animals.List do
	local r = Rig.new(animal.id, { scale = 1 })
	seen[r.kind] = true
	local habits = table.clone(Rig.HABITS[r.kind] or {})
	check(animal.name .. " has habits", #habits >= 3, r.kind)
	if r.winged then
		table.insert(habits, { "fly", 5, 1 })
	end
	table.insert(habits, { "stomp", 2, 1 })
	local span = 0
	for _, habit in habits do
		local name, seconds = habit[1], habit[2]
		Rig.act(r, stage, "rest", 0, 1, 5)
		local before = places(r)
		local moved, ends, low = 0, 0, 0
		for step = 0, 30 do
			Rig.act(r, stage, name, step / 30 * seconds, seconds, 5)
			for i, part in r.parts do
				local tag = r.tags[i]
				if tag ~= "O" and tag ~= "C" then
					local d = (part.Position - before[i].Position).Magnitude
					if d ~= d or d > 40 then
						check(`{animal.name} {name} stays together`, false, d)
						return
					end
					moved = math.max(moved, d, (part.CFrame.LookVector - before[i].LookVector).Magnitude, (part.CFrame.RightVector - before[i].RightVector).Magnitude)
					if step == 0 or step == 30 then
						ends = math.max(ends, d)
					end
					low = math.min(low, part.Position.Y)
				end
			end
		end
		check(`{animal.name}: {name} moves`, moved > 0.1, moved)
		check(`{animal.name}: {name} starts and ends standing`, ends < 0.35, ends)
		check(`{animal.name}: {name} stays above ground`, low > -0.6, low)
	end
	r.model:Destroy()
end
for _, kind in { "quad", "biped", "bird", "serpent", "bug", "fins", "floaty" } do
	check("there is a " .. kind, seen[kind])
end

-- A full pen.
rig.run(rig.server.Main)
rig.step(0.5)
local me = rig.join("Kovvos", 1)
rig.game:GetService("Players").LocalPlayer = me
rig.step(1.5)
local S = rig.require(rig.server.Services.Sessions)
local Data = rig.require(rig.server.Services.DataService)
local Plots = rig.require(rig.server.Services.PlotService)
local a = S.get(me)
a.data.slots = 12
for _, pet in { { "z3r8", 1, 5 }, { "z2r8", 3, 2 }, { "z3r5", 3, 1 }, { "z1r8", 2, 4 }, { "z2r3", 2, 3 }, { "z3r2", 1, 1 }, { "z1r5", 1, 4 }, { "z6r4", 1, 1 }, { "z1r1", 1, 6 }, { "z2r5", 1, 1 }, { "z1r3", 1, 2 }, { "z5r7", 1, 1 } } do
	Data.give(a, pet[1], pet[2], pet[3])
end
Plots.refresh(a)
rig.run(rig.client.Main)
rig.step(0.5)
local World = rig.require(rig.client.Main.Parent.Controllers.World)
local mine = {}
for _, body in World.bodies do
	if body.pen:GetAttribute("Owner") == 1 then
		table.insert(mine, body)
	end
end
check("the pen is full", #mine == 12, #mine)
local acts, walked, worst, crowded, jumps = {}, {}, 0, 0, 0
local last, pairsSeen = {}, {}
for tick = 1, 120 * 30 do
	-- Keep the camera on the pen, the way a player standing at the fence would.
	rig.workspace.CurrentCamera.CFrame = mine[1].origin * CF.new(0, 30, -90)
	rig.step(1 / 30)
	for i, body in mine do
		if body.act then
			acts[body.act] = (acts[body.act] or 0) + 1
		end
		worst = math.max(worst, math.abs(body.x) - Config.PenSize.Width / 2, math.abs(body.z) - Config.PenSize.Depth / 2)
		local was = last[body]
		if was then
			local d = math.sqrt((was[1] - body.x) ^ 2 + (was[2] - body.z) ^ 2)
			walked[body] = (walked[body] or 0) + d
			if d > 2 then
				jumps += 1
			end
		end
		last[body] = { body.x, body.z }
		for j = i + 1, #mine do
			local other = mine[j]
			if tick % 30 == 0 and tick > 300 and math.sqrt((other.x - body.x) ^ 2 + (other.z - body.z) ^ 2) < (other.reach + body.reach) * 0.4 then
				crowded += 1
				local key = `{other.rig.model.Name}/{body.rig.model.Name}`
				pairsSeen[key] = (pairsSeen[key] or 0) + 1
			end
		end
	end
end
check("nobody leaves the pen", worst <= 0, worst)
check("nobody teleports", jumps == 0, jumps)
check("nobody stands inside another", crowded < 120 * 66 * 0.01, crowded)
local kinds, movers = 0, 0
for _ in acts do
	kinds += 1
end
for _, d in walked do
	movers += if d > 8 then 1 else 0
end
check("a good mix of acts", kinds >= 6, kinds)
check("mostly calm", (acts.rest or 0) > 0.45 * 120 * 30 * 12, acts.rest)
check("the little ones stroll", movers >= 2, movers)
for _, body in mine do
	check("giants hold their spot", body.tall < 16 or (body.home - roblox.Vector2.new(body.x, body.z)).Magnitude < 14)
end
if crowded > 0 then
	for key, n in pairsSeen do
		print("  close together:", key, n)
	end
end
for _, e in rig.errors do
	failed += 1
	print("  ERROR " .. e)
end
local text = {}
for name, n in acts do
	table.insert(text, `{name} {math.floor(n / 36 / 12)}%`)
end
print("acts: " .. table.concat(text, ", "), `crowded {crowded}, movers {movers}`)

-- Optional picture of chosen poses: id:act:progress
if #process.args > 0 then
	local models = {}
	for i, arg in process.args do
		local id, act, p = string.match(arg, "(%w+):(%w+):([%d%.]+)")
		p = tonumber(p)
		local r = Rig.new(id, { scale = 1 })
		local at = CF.new(((i - 1) % 4) * 11 - 16.5, (1 - (i - 1) // 4) * 11, 0) * CF.Angles(0, math.pi - 0.75, 0)
		if act == "walk" then
			Rig.walk(r, at, p, 3, 1.2)
		else
			Rig.act(r, at, act, p * 3, 3, 3)
		end
		table.insert(models, { id = id, s = 1, m = { at:GetComponents() }, tags = pose(rig, r.model) })
	end
	fs.writeFile("build/scene_acts.json", serde.encode("json", { parts = {}, models = models }))
end
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
