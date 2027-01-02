-- Plays the game from a first join the way a person would: follows the goals, punches, trains, buys, claims, opens menus,
-- lives through nights, events and the cavern, and fails on any error, dead end, or pile-up of leftover objects.
-- lune run tests/play.luau [minutes] [touch | gamepad | keyboard] [seed] [fast]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local rig = require("./rig")
local MINUTES, MODE = tonumber(process.args[1]) or 12, process.args[2] or "touch"
local FAST = process.args[4] ~= nil
math.randomseed(tonumber(process.args[3]) or 1)
local E, V3 = roblox.Enum, roblox.Vector3.new
rig.lastInput = ({ touch = E.UserInputType.Touch, gamepad = E.UserInputType.Gamepad1, keyboard = E.UserInputType.Keyboard })[MODE]
local Players = rig.game:GetService("Players")
rig.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(844, 390)
local Art = rig.require(rig.shared.Art)
for _, file in fs.readDir("assets/art") do
	Art[(string.gsub(file, "%.png$", ""))] = "assets/art/" .. file
end
rig.run(rig.server.Main)
rig.step(0.5)
local other = rig.join("Rival", 2)
local me = rig.join("Newbie", 1)
Players.LocalPlayer = me
rig.step(1)
local Sessions = rig.require(rig.server.Services.Sessions)
local Data = rig.require(rig.server.Services.DataService)
local Plots = rig.require(rig.server.Services.PlotService)
rig.run(rig.client.Main)
rig.step(0.2)
for _, g in me.PlayerGui:GetChildren() do
	g.AbsoluteSize = roblox.Vector2.new(844, 390)
end
local Config, Rules, Format = rig.require(rig.shared.Config), rig.require(rig.shared.Rules), rig.require(rig.shared.Format)
local Cinema, Lane = rig.require(rig.client.Controllers.Cinematic), rig.require(rig.client.Controllers.Lane)
local Hud, Kit, Panels = rig.require(rig.client.UI.Hud), rig.require(rig.client.UI.Kit), rig.require(rig.client.UI.Panels)
local State = rig.require(rig.client.Controllers.State)
local Input = rig.game:GetService("UserInputService")
local canvas = me.PlayerGui.Game.Canvas.Screen
local s = Sessions.get(me)
local began, notes, problems = rig.now, {}, 0
local function clock()
	local t = rig.now - began
	return string.format("%2d:%02d", t // 60, t % 60)
end
local function note(words)
	print(clock(), words)
end
local function problem(words)
	problems += 1
	note("PROBLEM  " .. words)
end
local seenErrors = 0
local function check(where)
	while #rig.warnings > 0 do
		local w = table.remove(rig.warnings)
		if string.find(w, "Cinematic") or string.find(w, "src/") then
			problem(`a scene broke while {where}: {w}`)
		end
	end
	while seenErrors < #rig.errors do
		seenErrors += 1
		problem(`error while {where}: {rig.errors[seenErrors]}`)
	end
end
local function count(root)
	local n = 0
	for _ in root:GetDescendants() do
		n += 1
	end
	return n
end
local function tap()
	Input.InputBegan:Fire({ UserInputType = E.UserInputType.MouseButton1, KeyCode = E.KeyCode.A, Position = V3(400, 200, 0) }, false)
end
-- A quick tap in the middle of the screen, as a finger does it.
local function touch()
	local input = { UserInputType = E.UserInputType.Touch, KeyCode = E.KeyCode.A, Position = V3(422, 195, 0) }
	Input.InputBegan:Fire(input, false)
	rig.step(0.07)
	Input.InputEnded:Fire(input, false)
end
local function walk(to)
	rig.moveTo(me, to)
	rig.step(0.3)
end
-- Waits for a scene to be over; taps now and then like an impatient player.
local function watch(what, patient)
	local t = 0
	while Cinema.playing() do
		rig.step(0.25)
		t += 0.25
		if t > (if patient then 14 else 1.5) and math.floor(t * 4) % 3 == 0 then
			tap()
		end
		if t > 60 then
			problem(`{what} never ended`)
			break
		end
	end
	check(what)
	return t
end
local pen = rig.game:GetService("ReplicatedStorage").Pens:FindFirstChild(tostring(me:GetAttribute("Plot")))
local home = me.Character.HumanoidRootPart.Position
watch("opening", true)
if not canvas.Hud.Visible then
	problem("no menus after the opening")
end
note(`first goal: {Hud.goal}  text: "{canvas.Hud.Goal.Text}"`)

local function box(times)
	walk(V3(0, 4, 8))
	rig.step(1.5)
	if not Lane.active then
		if not rig.workspace:GetAttribute("Closed") then
			rig.step(2)
			if not Lane.active and not rig.workspace:GetAttribute("Closed") then
				problem("stood in the punch zone and nothing happened")
			end
		end
		return 0
	end
	local got = 0
	for _ = 1, times do
		if not Lane.active then
			break
		end
		-- aims like a person: drags until something is under the cross
		local aimed = false
		for try = 1, 60 do
			if canvas.Aim.Visible and string.find(canvas.Aim:FindFirstChild("Hint") and canvas.Aim.Hint.Text or "", "PUNCH") then
				aimed = true
				break
			end
			rig.step(0.1)
		end
		local before = s.data.stats.punches
		touch()
		rig.step(0.6)
		if s.data.stats.punches > before then
			got += 1
			local long = watch("catch", math.random() < 0.3)
			notes.catch = math.max(notes.catch or 0, long)
			rig.step(0.8)
		else
			notes.miss = (notes.miss or 0) + 1
			rig.step(1)
			if not aimed then
				break
			end
		end
	end
	if Lane.active then
		canvas.Aim.Options.Exit.Activated:Fire()
		rig.step(1)
	end
	if rig.workspace.CurrentCamera.CameraType == E.CameraType.Scriptable and not Cinema.playing() then
		problem("camera still locked after leaving the zone")
	end
	if not canvas.Hud.Visible and not Cinema.playing() then
		problem("menus missing after boxing")
	end
	check("boxing")
	return got
end
local function train(seconds)
	walk(pen:GetAttribute("Train") + V3(0, 3, 0))
	rig.step(1)
	if not me:GetAttribute("Training") then
		problem("stood at the bag and training did not start")
	end
	local p = s.data.power
	for _ = 1, seconds * 4 do
		canvas.Hud.Bar.Glove.InputBegan:Fire({ UserInputType = E.UserInputType.Touch })
		rig.step(0.25)
		if Cinema.playing() then
			watch("zone scene")
		end
	end
	if s.data.power <= p then
		problem("training gave no power")
	end
	walk(pen:GetAttribute("Train") + V3(0, 3, -16))
	rig.step(0.8)
	if me:GetAttribute("Training") then
		problem("walked away and still training")
	end
	check("training")
end
local function plot()
	return rig.workspace.Map:FindFirstChild("Plot" .. tostring(me:GetAttribute("Plot")), true)
end
local function shop()
	local Net = rig.require(rig.shared.Net)
	for _ = 1, 30 do
		local d = s.data
		local nextGlove = Config.Gloves[d.gloves + 1]
		if nextGlove and d.cash >= nextGlove.cost then
			local offer = canvas.Hud:FindFirstChild("Offer1")
			if offer then
				offer.Take.Activated:Fire()
			else
				Net.fire("Buy", "glove")
			end
			rig.step(0.6)
			watch("glove scene")
			note(`bought {nextGlove.name}`)
			if s.data.glove ~= s.data.gloves then
				problem("a new glove was not put on")
			end
		elseif d.bag < Config.Bag.MaxLevel and d.cash >= Rules.bagCost(d.bag) then
			plot():FindFirstChild("BagPad", true):FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(me)
			rig.step(0.5)
		elseif d.slots < Config.Pen.Max and d.cash >= Rules.slotCost(d.slots) then
			plot():FindFirstChild("PenPad", true):FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(me)
			rig.step(0.5)
		else
			break
		end
		check("buying")
	end
	if s.data.cash >= Rules.rebirthCost(s.data.rebirths) then
		Net.fire("Rebirth")
		rig.step(0.6)
		watch("rebirth scene", true)
		note(`rebirth {s.data.rebirths}`)
	end
	check("shopping")
end
local sizes = {}
local lap = 0
while rig.now - began < MINUTES * 60 do
	lap += 1
	local closed = rig.workspace:GetAttribute("Closed")
	if Hud.goal == "Box" and not closed then
		box(4)
	else
		train(12)
		if not closed then
			box(3)
		end
	end
	walk(home)
	shop()
	if lap % 3 == 0 then
		for _, name in { "Shop", "Index", "Animals", "Gloves", "Potions", "Rebirth", "Rewards", "Settings", "Odds" } do
			Panels.made[name].open()
			rig.step(0.35)
			check("opening " .. name)
			if name == "Animals" then
				rig.require(rig.shared.Net).fire("Bulk", "best")
				rig.step(0.3)
				if #s.data.animals > 60 then
					rig.require(rig.shared.Net).fire("Bulk", "sell")
				end
			elseif name == "Rewards" then
				rig.require(rig.shared.Net).fire("Claim", "gift")
				rig.require(rig.shared.Net).fire("Claim", "daily")
			end
			rig.step(0.3)
			Panels.made[name].close()
			rig.step(0.25)
		end
	end
	if rig.workspace:GetAttribute("RaidOpen") and not notes.raid then
		notes.raid = true
		walk(Config.Hub.Portal + V3(0, 3, 0))
		rig.step(1)
		watch("boss entrance", true)
		if not me:GetAttribute("Raiding") then
			problem("walked into the open portal and nothing happened")
		end
		local raid = rig.require(rig.shared.Net)
		for _ = 1, 400 do
			if not me:GetAttribute("Raiding") or not rig.workspace:GetAttribute("RaidOpen") then
				break
			end
			rig.moveTo(me, Config.Raid.Center + V3(0, 5, 30))
			raid.fire("RaidHit")
			rig.step(0.16)
		end
		rig.step(7)
		note(`cavern done: crystals {s.data.crystals}, wins {s.data.stats.raids}, still inside: {me:GetAttribute("Raiding") == true}`)
		if me:GetAttribute("Raiding") then
			problem("stuck in the cavern")
		end
		walk(home)
	end
	-- Skips ahead through the long middle of the game, so every zone, glove and scene gets played.
	if FAST and lap % 2 == 0 then
		local d = s.data
		local goal = Config.Zones[math.min(#Config.Zones, Rules.zones(d.power) + 1)]
		d.power, d.best = math.max(d.power, goal.need), math.max(d.best, Rules.zones(goal.need))
		local glove = Config.Gloves[d.gloves + 1]
		d.cash += if glove then glove.cost * 1.3 else d.cash
		d.crystals += 30
		s.dirty = true
		if lap % 6 == 0 then
			rig.require(rig.shared.Net).fire("Potion", "crate")
			rig.step(1)
			watch("hatching", true)
		end
	end
	rig.step(2)
	watch("waiting")
	check("walking about")
	-- The animal list grows with the collection, so it is left out of the count.
	local world, gui, fx = count(rig.workspace), count(me.PlayerGui) - count(Panels.made.Animals.root), #rig.workspace.Effects:GetChildren()
	table.insert(sizes, { world, gui, fx })
	if lap % 4 == 1 then
		note(`cash {Format.cash(s.data.cash)} (+{Format.cash(Rules.totalIncome(s.data, os.time()))}/s) power {Format.number(s.data.power)} zone {Rules.zones(s.data.power)} catches {s.data.stats.punches} animals {#s.data.animals} bag {s.data.bag} pen {Rules.slots(s.data)} glove {s.data.gloves} | objects {world} gui {gui} effects {fx}`)
	end
end
local a, z = sizes[math.min(3, #sizes)], sizes[#sizes]
note(`gui objects {a[2]} -> {z[2]}, effects {a[3]} -> {z[3]}, world {a[1]} -> {z[1]}; longest catch scene {notes.catch}s; misses {notes.miss or 0}`)
if z[2] > a[2] * 1.5 + 600 then
	problem("the menus keep growing")
end
if z[3] > 260 then
	problem("effects pile up")
end
print(if problems == 0 then "ok: played through" else `{problems} problems`)
process.exit(if problems == 0 then 0 else 1)
