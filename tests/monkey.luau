-- Mashes everything at random, resets and dies at the worst moments, then checks the game always comes back to normal.
-- lune run tests/monkey.luau [minutes] [touch | gamepad | keyboard] [seed]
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

local Net = rig.require(rig.shared.Net)
rig.game:GetService("Lighting").Blur.Size = 0 -- as default.project.json has it
local d = s.data
d.cash, d.power, d.crystals, d.gloves, d.glove, d.lucky = 5e9, 3e6, 500, 6, 6, 20
s.dirty = true
rig.step(1)
local function root()
	return me.Character and me.Character:FindFirstChild("HumanoidRootPart")
end
local PANELS = { "Shop", "Index", "Animals", "Gloves", "Potions", "Rebirth", "Rewards", "Settings", "Odds" }
local function prompt(name)
	plot():FindFirstChild(name, true):FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(me)
end
local acts = {
	zone = function() if root() then rig.moveTo(me, V3(math.random(-20, 20), 4, math.random(2, 12))) end end,
	bag = function() if root() then rig.moveTo(me, pen:GetAttribute("Train") + V3(0, 3, 0)) end end,
	home = function() if root() then rig.moveTo(me, home) end end,
	portal = function() if root() then rig.moveTo(me, Config.Hub.Portal + V3(0, 3, 0)) end end,
	shopring = function() local r = rig.workspace.Map.Stations:GetChildren() if root() then rig.moveTo(me, r[math.random(#r)].Position + V3(0, 3, 0)) end end,
	tap = tap,
	taps = function() for _ = 1, 6 do tap() rig.step(0.05) end end,
	punch = function() touch() end,
	swing = function() canvas.Hud.Bar.Glove.InputBegan:Fire({ UserInputType = E.UserInputType.Touch }) end,
	leave = function() canvas.Aim.Options.Exit.Activated:Fire() end,
	lucky = function() canvas.Aim.Options.Lucky.Activated:Fire() end,
	open = function() Panels.made[PANELS[math.random(#PANELS)]].open() end,
	close = function() Kit.closeAll() end,
	glove = function() Net.fire("Buy", "glove") end,
	pen = function() prompt("PenPad") end,
	bagup = function() prompt("BagPad") end,
	egg = function() Net.fire("Potion", "crate") end,
	best = function() Net.fire("Bulk", "best") end,
	sell = function() if #s.data.animals > 30 then Net.fire("Bulk", "sell") end end,
	rebirth = function() if math.random() < 0.2 then s.data.cash = 1e12 Net.fire("Rebirth") end end,
	rich = function() s.data.cash += 1e9 s.data.crystals += 20 s.dirty = true end,
	strong = function() s.data.power = math.random() * 10 ^ math.random(0, 12) s.dirty = true end,
	reset = function() if math.random() < 0.4 and me.Character then me.Character.Humanoid.Died:Fire() end end,
	respawn = function() if math.random() < 0.3 then me:LoadCharacterAsync() end end,
	raid = function() Net.fire("RaidHit") end,
	rival = function() local o = Sessions.get(other) if o then o.data.glove = math.random(1, 12) o.dirty = true other:SetAttribute("Glove", o.data.glove) end end,
	pad = function() rig.lastInput = ({ E.UserInputType.Touch, E.UserInputType.Gamepad1, E.UserInputType.Keyboard })[math.random(3)] Input.LastInputTypeChanged:Fire(rig.lastInput) end,
	claim = function() Net.fire("Claim", "gift") Net.fire("Claim", "daily") end,
}
local names = {}
for name in acts do table.insert(names, name) end
table.sort(names)
local trail = {}
local rounds = 0
while rig.now - began < MINUTES * 60 do
	rounds += 1
	for _ = 1, 25 do
		local name = names[math.random(#names)]
		table.insert(trail, name)
		if #trail > 14 then table.remove(trail, 1) end
		local ok, why = pcall(acts[name])
		if not ok and not string.find(tostring(why), "nil") then
			problem(`{name}: {why}`)
		end
		rig.step(math.random() ^ 2 * 1.6)
		local before = problems
		check(`doing {table.concat(trail, " ")}`)
		if problems - before > 0 and problems > 6 then
			print("stopping, too many problems")
			process.exit(1)
		end
	end
	-- Hands off. Within a while everything must be back to normal.
	rig.step(3)
	local t = 0
	while Cinema.playing() and t < 90 do
		rig.step(0.5)
		t += 0.5
		if t % 3 == 0 then tap() end
	end
	if Cinema.playing() then problem("a scene never ended: " .. table.concat(trail, " ")) end
	Kit.closeAll()
	rig.step(0.5)
	if not root() then me:LoadCharacterAsync() rig.step(1) end
	if Lane.active then acts.leave() rig.step(1.5) end
	if me:GetAttribute("Raiding") then
		rig.step(1)
	else
		acts.home()
		rig.step(2.5)
		local function want(what, ok)
			if not ok then
				problem(`{what} after: {table.concat(trail, " ")}`)
			end
		end
		if not Cinema.playing() then
			want("menus hidden", canvas.Visible and canvas.Hud.Visible)
			want("side buttons hidden", canvas.Hud.Left.Visible and canvas.Hud.Right.Visible)
			want("glove hidden", canvas.Hud.Bar.Visible)
			want("aim screen stuck", not canvas.Aim.Visible and not Lane.active)
			want("still training", not me:GetAttribute("Training"))
			want("still boxing", not me:GetAttribute("Boxing"))
			want("frozen in place", not root().Anchored and me.Character.Humanoid.WalkSpeed == 32)
			want("camera locked", rig.workspace.CurrentCamera.CameraType ~= E.CameraType.Scriptable)
			want("blurred", rig.game:GetService("Lighting").Blur.Size == 0)
			want("colours stuck dark", math.abs(rig.game:GetService("Lighting").Color.Brightness) < 0.02)
			want("invisible", (me.Character.HumanoidRootPart.LocalTransparencyModifier or 0) < 1)
			local gloves = 0
			for _, c in me.Character:GetChildren() do if c.Name == "WornGlove" then gloves += 1 end end
			want(`wearing {gloves} gloves on one hand`, gloves == 1)
			local boxers = 0
			for _, c in rig.workspace:GetChildren() do if c.Name == "Boxer" then boxers += 1 end end
			want("a double left behind", boxers == 0)
			want("effects pile up " .. #rig.workspace.Effects:GetChildren(), #rig.workspace.Effects:GetChildren() < 120)
		end
	end
	if problems > 12 then break end
end
note(`{rounds} rounds, animals {#s.data.animals}, rebirths {s.data.rebirths}`)
print(if problems == 0 then "ok: survived" else `{problems} problems`)
process.exit(if problems == 0 then 0 else 1)
