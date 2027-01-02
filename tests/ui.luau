-- Runs the real client against the real server, opens every menu, plays a full catch, and writes the screens for previews.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local rig = require("./rig")
local pose = require("./pose")
local MESHLESS, spot = require("./bricks").meshless, require("./bricks").spot
-- lune run tests/ui.luau [width] [height] [touch | gamepad | keyboard]
local W, H, MODE = tonumber(process.args[1]) or 1180, tonumber(process.args[2]) or 760, process.args[3] or "touch"
rig.lastInput = ({ touch = roblox.Enum.UserInputType.Touch, gamepad = roblox.Enum.UserInputType.Gamepad1, keyboard = roblox.Enum.UserInputType.Keyboard })[MODE]
for _, file in fs.readDir("tests/pad") do
	rig.pictures[(string.gsub(file, "%.png$", ""))] = "tests/pad/" .. file
end
local Players = rig.game:GetService("Players")
rig.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(W, H)
local Art = rig.require(rig.shared.Art)
for _, file in fs.readDir("assets/art") do
	Art[(string.gsub(file, "%.png$", ""))] = "assets/art/" .. file
end
local Ids = rig.require(rig.shared.StoreIds)
for i, item in rig.require(rig.shared.Config).Passes do
	Ids.passes[item.key] = i
end
for i, item in rig.require(rig.shared.Config).Products do
	Ids.products[item.key] = 100 + i
end
rig.run(rig.server.Main)
rig.step(0.5)
local me = rig.join("Kovvos", 1)
Players.LocalPlayer = me
rig.step(1.5)
local S = rig.require(rig.server.Services.Sessions)
local Data = rig.require(rig.server.Services.DataService)
local Plots = rig.require(rig.server.Services.PlotService)
local Config = rig.require(rig.shared.Config)
local a = S.get(me)
a.data.cash, a.data.power, a.data.best, a.data.crystals, a.data.lucky = 4.5e6, 261200, 3, 32, 4
a.data.gloves, a.data.glove, a.data.bag, a.data.slots = 5, 5, 9, 9
for i, pet in { { "z3r8", 4, 6 }, { "z2r8", 3, 2 }, { "z3r5", 3, 1 }, { "z1r8", 2, 5 }, { "z2r3", 2, 3 }, { "z3r2", 1, 1 }, { "z1r5", 1, 4 }, { "z6r4", 2, 1 }, { "z1r1", 5, 7 }, { "z2r5", 1, 1 }, { "z1r3", 1, 2 } } do
	Data.give(a, pet[1], pet[2], pet[3])
end
a.data.boosts.luck = rig.game.GetService and 0 or 0
a.data.boosts = { luck = math.floor(rig.now + 1.7e9) + 512, cash = math.floor(rig.now + 1.7e9) + 90 }
Plots.refresh(a)
rig.run(rig.client.Main)
rig.step(0.2)
for _, g in me.PlayerGui:GetChildren() do
	g.AbsoluteSize = roblox.Vector2.new(W, H)
end
rig.step(2)
local canvas = me.PlayerGui.Game.Canvas.Screen

-- Two-tone floors and walls are one textured part in the game. Previews draw the squares.
local function squares(o, out)
	local t = o:FindFirstChildOfClass("Texture")
	if not t then
		return
	end
	local top = tostring(t.Face):find("Top") ~= nil
	local w, d = t.StudsPerTileU / 2, t.StudsPerTileV / 2
	local high = if top then o.Size.Z else o.Size.Y
	for i = 0, math.floor(o.Size.X / w + 0.5) - 1 do
		for j = 0, math.floor(high / d + 0.5) - 1 do
			if (i + j) % 2 == 0 then
				local x, y = -o.Size.X / 2 + (i + 0.5) * w, -high / 2 + (j + 0.5) * d
				local at = o.CFrame * (if top then roblox.CFrame.new(x, o.Size.Y / 2, y) else roblox.CFrame.new(x, y, -o.Size.Z / 2))
				table.insert(out, { s = if top then { w, 0.08, d } else { w, d, 0.2 }, m = { at:GetComponents() }, c = { t.Color3.R, t.Color3.G, t.Color3.B }, k = "box", n = false, t = 0, v = true })
			end
		end
	end
end
local function rgb(c)
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end
local function u2(u)
	return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end
local function parts(root)
	local out = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.98 then
			local shape = tostring(rawget(d, "_props").Shape or "")
			local mesh = d:FindFirstChildOfClass("SpecialMesh")
			table.insert(out, { s = { d.Size.X, d.Size.Y, d.Size.Z }, m = { d.CFrame:GetComponents() }, c = rgb(d.Color), k = if mesh or shape:find("Ball") then "ball" elseif shape:find("Cylinder") then "disc" else "box" })
		end
	end
	return out
end
local function dump(o)
	local class = o.ClassName
	local n = { class = class, name = o.Name, kids = {} }
	if o:IsA("GuiObject") then
		if not o.Visible then
			return nil
		end
		n.size, n.pos, n.anchor = u2(o.Size), u2(o.Position), { o.AnchorPoint.X, o.AnchorPoint.Y }
		n.bg, n.bgt, n.z, n.order, n.rot, n.clip = rgb(o.BackgroundColor3), o.BackgroundTransparency, o.ZIndex, o.LayoutOrder, o.Rotation, o.ClipsDescendants
		n.autox = tostring(o.AutomaticSize):find("X") ~= nil
		if class == "TextLabel" or class == "TextButton" or class == "TextBox" then
			n.text, n.ts, n.tc, n.tt = if class == "TextBox" and o.Text == "" then o.PlaceholderText else o.Text, o.TextSize, rgb(o.TextColor3), o.TextTransparency
			n.wrap, n.scaled, n.align = o.TextWrapped == true, o.TextScaled == true, tostring(o.TextXAlignment):match("%w+$")
			local face = rawget(o, "_props").FontFace
			n.italic, n.round = face and tostring(face.Style):find("Italic") ~= nil, face and tostring(face.Family):find("Fredoka") ~= nil
		elseif class == "ImageLabel" then
			n.tint = rawget(o, "_props").ImageColor3 ~= nil and rgb(o.ImageColor3) or nil
			n.shadow, n.image, n.tile, n.it = rawget(o, "_props").ImageColor3 ~= nil and o.ImageColor3.R == 0, o.Image, tostring(o.ScaleType):find("Tile") ~= nil and o.TileSize.X.Offset or nil, o.ImageTransparency
			n.stretch = tostring(o.ScaleType):find("Stretch") ~= nil and (o.Name == "Backdrop" or o.Name == "Foil" or o.Name == "Pool")
		elseif class == "ViewportFrame" then
			n.parts, n.cam, n.dark = parts(o), { o:FindFirstChildOfClass("Camera").CFrame:GetComponents() }, rawget(o, "_props").ImageColor3 ~= nil
			return n
		end
	elseif class == "UIStroke" then
		n.w, n.c, n.onText, n.t = o.Thickness, rgb(o.Color), tostring(o.ApplyStrokeMode):find("Contextual") ~= nil, o.Transparency
	elseif class == "UICorner" then
		n.r, n.rs = o.CornerRadius.Offset, o.CornerRadius.Scale
	elseif class == "UIGradient" then
		n.rot, n.stops = o.Rotation, {}
		for _, k in o.Color.Keypoints do
			table.insert(n.stops, { k.Time, rgb(k.Value) })
		end
		local fade = rawget(o, "_props").Transparency
		if fade then
			n.fade = {}
			for _, k in fade.Keypoints do
				table.insert(n.fade, { k.Time, k.Value })
			end
		end
	elseif class == "UIListLayout" then
		n.gap, n.h, n.al, n.va = o.Padding.Offset, tostring(o.FillDirection):find("Horizontal") ~= nil, tostring(o.HorizontalAlignment):match("%w+$"), tostring(o.VerticalAlignment):match("%w+$")
	elseif class == "UIGridLayout" then
		n.cell, n.gapg, n.al = u2(o.CellSize), u2(o.CellPadding), tostring(o.HorizontalAlignment):match("%w+$")
	elseif class == "UIPadding" then
		n.p = { o.PaddingLeft.Offset, o.PaddingTop.Offset }
	elseif class == "UIScale" then
		n.s = o.Scale
	end
	if rig.game:GetService("GuiService").SelectedObject == o then
		table.insert(n.kids, { class = "UIStroke", w = 8, c = { 255, 204, 32 }, onText = false, kids = {} })
	end
	for _, c in o:GetChildren() do
		local k = dump(c)
		if k then
			table.insert(n.kids, k)
		end
	end
	return n
end
local shots = {}
local function world()
	local out = { labels = {}, pictures = {}, cam = { rig.workspace.CurrentCamera.CFrame:GetComponents() }, fov = rig.workspace.CurrentCamera.FieldOfView, parts = {}, models = {} }
	local function walk(o)
		if o.ClassName == "Terrain" or o.Name == "Snowfall" then
			return
		end
		if o:IsA("Model") and o:GetAttribute("Look") and o:GetAttribute("Look") ~= "egg" and not MESHLESS(rig, o:GetAttribute("Look")) then
			table.insert(out.models, { id = o:GetAttribute("Look"), s = o:GetAttribute("Scale"), mu = (function()
				local mutation = Config.Mutations[o:GetAttribute("Mutation") or 0]
				return if mutation then { { mutation.color.R, mutation.color.G, mutation.color.B }, { mutation.glow.R, mutation.glow.G, mutation.glow.B }, mutation.name } else nil
			end)(), m = { o:GetPivot():GetComponents() }, tags = pose(rig, o) })
			return
		end
		if o:IsA("BasePart") and o.Transparency < 0.98 then
			local shape = tostring(rawget(o, "_props").Shape or "")
			table.insert(out.parts, { s = { o.Size.X, o.Size.Y, o.Size.Z }, m = { spot(o):GetComponents() }, c = { o.Color.R, o.Color.G, o.Color.B }, k = if o:FindFirstChildOfClass("SpecialMesh") or shape:find("Ball") then "ball" elseif shape:find("Cylinder") then "disc" else "box", n = tostring(o.Material):find("Neon") ~= nil, t = o.Transparency, v = o.MaterialVariant == "Studs" })
		end
		if o:IsA("BasePart") then
			squares(o, out.parts)
			for _, gui in o:GetChildren() do
				if (gui.ClassName == "BillboardGui" or gui.ClassName == "SurfaceGui") and gui.Enabled ~= false then
					for _, d in gui:GetDescendants() do
						if d.ClassName == "ImageLabel" and gui.ClassName == "SurfaceGui" and tostring(gui.Face):find("Top") then
							table.insert(out.pictures, { s = { o.Size.X, o.Size.Z }, m = { o.CFrame:GetComponents() }, i = d.Image, c = { d.ImageColor3.R, d.ImageColor3.G, d.ImageColor3.B }, t = d.ImageTransparency })
						elseif d.ClassName == "TextLabel" and d.Visible and d.Text ~= "" and d.Parent == gui then
							local board = gui.ClassName == "BillboardGui"
							local w, h = if board then gui.Size.X.Scale else o.Size.X, if board then gui.Size.Y.Scale else o.Size.Y
							local reach = if board then gui.MaxDistance else 400
							if h > 0 and (o.Position - rig.workspace.CurrentCamera.CFrame.Position).Magnitude < (reach or 400) then
								local per = if board then 1 else gui.PixelsPerStud or 20
								table.insert(out.labels, { p = { o.Position.X, o.Position.Y, o.Position.Z }, w = w * d.Size.X.Scale + d.Size.X.Offset / per, h = h * d.Size.Y.Scale + d.Size.Y.Offset / per, x = w * (d.Position.X.Scale + d.Size.X.Scale / 2 - 0.5) + (d.Position.X.Offset + d.Size.X.Offset / 2) / per, y = h * (0.5 - d.Position.Y.Scale - d.Size.Y.Scale / 2) - (d.Position.Y.Offset + d.Size.Y.Offset / 2) / per, t = d.Text, c = rgb(d.TextColor3), flat = not board, r = { (o.CFrame.LookVector):Dot((rig.workspace.CurrentCamera.CFrame.Position - o.Position)) } })
							end
						end
					end
				end
			end
		end
		for _, c in o:GetChildren() do
			walk(c)
		end
	end
	walk(rig.workspace)
	return out
end
local function shot(name, scene)
	table.insert(shots, { name = name, tree = { { class = "Frame", name = "Below", size = { 0, W, 0, H }, pos = { 0, 0, 0, 58 }, anchor = { 0, 0 }, bg = { 0, 0, 0 }, bgt = 1, z = 1, order = 0, rot = 0, clip = false, kids = dump(me.PlayerGui.Game).kids }, me.PlayerGui.Top.Enabled and dump(me.PlayerGui.Top) or nil } })
	if scene then
		fs.writeFile(`build/scene_{name}.json`, serde.encode("json", world()))
	end
end
local function fail(where)
	for _, e in rig.errors do
		print(`ERROR ({where}) {e}`)
	end
	for _, w in rig.warnings do
		if string.find(w, "Cinematic") or string.find(w, "src/") then -- a scene that broke off is a bug too
			table.insert(rig.errors, w)
			print(`ERROR ({where}) {w}`)
		end
	end
	if #rig.errors > 0 then
		process.exit(1)
	end
end
fail("start")
fs.writeDir("build")
rig.workspace.CurrentCamera.CFrame = roblox.CFrame.lookAt(roblox.Vector3.new(-18, 17, 66), roblox.Vector3.new(-130, 22, 50))
-- The punch zone shuts for a short night now and then. Waits for morning.
function awaken()
	local n = 0
	while rig.workspace:GetAttribute("Closed") and n < 120 do
		rig.step(0.5)
		n += 1
	end
	rig.step(0.5)
end
local Cinema = rig.require(rig.client.Controllers.Cinematic)
-- Waits for a scene to finish by itself. Afterwards the player must be free to move again.
local function settle(where)
	local n = 0
	repeat
		rig.step(0.5)
		n += 1
	until (not Cinema.playing() and n > 1) or n > 60
	rig.step(0.6)
	assert(not Cinema.playing(), `{where} never ended`)
	assert(canvas.Visible and canvas.Hud.Visible, `no HUD after {where}`)
	assert(not me.Character.HumanoidRootPart.Anchored, `stuck after {where}`)
	fail(where)
end
assert(Cinema.playing(), "no opening")
assert(not canvas.Visible, "menus showing during the opening")
shot("title", true)
settle("welcome")
shot("hud", true)
local seenOffer = false
do -- the whole screen, once you know your way around
	local punches, index = a.data.stats.punches, a.data.index.z2r8
	a.data.stats.punches, a.data.index.z2r8, a.dirty = 12, nil, true
	rig.step(1)
	a.data.index.z2r8, a.dirty = index or 1, true
	local hud = canvas.Hud
	for _ = 1, 4 do rig.step(0.25) seenOffer = seenOffer or hud:FindFirstChild("Offer2") ~= nil end
	assert(hud.Luck.Visible and hud.Auto.Visible and hud.Stats.Double.Visible and hud.Left.Index.Visible, "the full screen is not there")
	shot("full", true)
	seenOffer = seenOffer or hud:FindFirstChild("Offer2") ~= nil
	a.data.stats.punches, a.dirty = punches, true
	rig.step(1)
end
do -- money for new gloves and a rebirth: the tiles light up and the cards slide out
	local cash = a.data.cash
	a.data.cash, a.data.gloves, a.data.rebirths, a.dirty = 9e9, 6, 1, true
	local older, met = canvas.Hud:FindFirstChild("Offer2"), seenOffer
	for _ = 1, 80 do rig.step(0.25) local two = canvas.Hud:FindFirstChild("Offer2") met = met or (two ~= nil and two ~= older) if canvas.Hud:FindFirstChild("Offer1") then break end end
	assert(canvas.Hud:FindFirstChild("Offer1"), "no good news")
	assert(me.PlayerGui.Top.Strip.Buttons.Gloves.Badge.Visible and me.PlayerGui.Top.Strip.Buttons.Rebirth.Badge.Visible, "buttons did not light up")
	shot("alerts", true)
	canvas.Hud.Offer1.Close.Activated:Fire()
	for _ = 1, 60 do rig.step(0.25) if canvas.Hud:FindFirstChild("Offer2") then break end end -- either one may go first
	assert(not canvas.Hud:FindFirstChild("Offer1") and (met or canvas.Hud:FindFirstChild("Offer2")), "the pop-ups do not take turns")
	shot("alerts2", true)
	local Hud = rig.require(rig.client.UI.Hud)
	Hud.banner("KOVVOS CAUGHT", "COLOSSAL GALAXY HONEY BEAR", "1 in 66.3M", roblox.Color3.fromRGB(180, 90, 255), "IMPOSSIBLE CATCH!!!")
	rig.step(1)
	shot("caught", true)
	rig.step(14)
	assert(not canvas.Hud:FindFirstChild("Offer2"), "the pop-up never left")
	a.data.cash, a.dirty = cash, true
	rig.step(0.5)
end
do -- what somebody sees the first time they join
	local d = a.data
	local keep = { cash = d.cash, power = d.power, crystals = d.crystals, gloves = d.gloves, lucky = d.lucky, passes = d.passes, stats = d.stats, boosts = d.boosts }
	d.cash, d.power, d.crystals, d.gloves, d.lucky, d.passes, d.stats, d.boosts = 0, 0, 0, 1, 0, {}, { punches = 0, rarest = 0, raids = 0 }, {}
	a.dirty = true
	rig.step(1)
	shot("fresh")
	for key, value in keep do
		d[key] = value
	end
	a.dirty = true
	rig.step(1)
end
local Panels = rig.require(rig.client.UI.Panels)
for _, name in { "Shop", "Index", "Animals", "Gloves", "Potions", "Rebirth", "Rewards", "Settings", "Odds" } do
	Panels.made[name].open()
	rig.step(0.4)
	fail(name)
	shot(name)
	-- The long lists again, further along.
	local pages = ({ Shop = { { "FrostPack", "Passes" }, { "PassGrid" }, { "Lucky", "Power" }, { "Cash", "Free" } }, Gloves = { { "Glove7" }, { "Glove10" } } })[name]
	if pages then
		local list = Panels.made[name].root.Body.Scroll
		local was = {}
		for _, o in list:GetChildren() do
			if o:IsA("GuiObject") then
				was[o] = { o.Visible, o.LayoutOrder }
			end
		end
		for n, page in pages do
			local from = list[page[1]].LayoutOrder
			for o, old in was do
				o.Visible = old[1] and o.LayoutOrder >= from
			end
			rig.step(0.05)
			shot(name .. n + 1)
		end
		for o, old in was do
			o.Visible = old[1]
		end
	end
	Panels.made[name].close()
	rig.step(0.3)
end
do -- sending a gift
	local pal = rig.join("Buddy", 9)
	rig.step(2)
	a.data.week = { id = rig.require(rig.shared.Rules).week(1700000000 + math.floor(rig.now)), spent = 420, claimed = {} }
	a.dirty = true
	local shop = Panels.made.Shop
	shop.open()
	rig.step(0.6)
	shot("Goal")
	shop.root.Gift.Activated:Fire()
	rig.step(0.3)
	assert(shop.root.Picker.Visible and shop.root.Picker.People:FindFirstChild("Friend"), "nobody to give to")
	shot("Picker")
	shop.root.Picker.People.Friend.Activated:Fire()
	rig.step(0.3)
	shot("Gifting")
	shop.root.Body.Scroll.Mega.Buy_luck20.Activated:Fire()
	rig.step(0.3)
	assert(rig.prompted[#rig.prompted] == Ids.products.gift_luck20, "the gift did not open a purchase")
	shop.root.Close.Activated:Fire()
	rig.step(0.4)
	assert(shop.title.Text == "Shop" and not shop.root.Picker.Visible, "gifting did not end with the window")
	rig.leave(pal)
	rig.step(1)
end
-- Train
local pen = rig.game:GetService("ReplicatedStorage").Pens:FindFirstChild(tostring(me:GetAttribute("Plot")))
rig.moveTo(me, pen:GetAttribute("Train") + roblox.Vector3.new(0, 3, 0))
rig.step(3)
fail("train")
assert(me:GetAttribute("Training"), "training did not start")
do -- hits the bag does by itself must not count as taps; tapping the glove must
	a.taps = 0
	local most = 0
	for _ = 1, 30 do rig.step(0.1); most = math.max(most, a.taps) end
	assert(most == 0, "automatic hits are counted as taps")
	canvas.Hud.Bar.Glove.InputBegan:Fire({ UserInputType = roblox.Enum.UserInputType.Touch })
	assert(a.taps == 1, "tapping the glove did not count")
end
shot("train", true)
do -- you can walk, and there is nothing to press but your glove
	assert(me.Character.Humanoid.WalkSpeed == 32, "stuck in the ring")
	local function shown(o)
		while o ~= canvas do
			if o:IsA("GuiObject") and not o.Visible then
				return false
			end
			o = o.Parent
		end
		return true
	end
	for _, o in canvas:GetDescendants() do
		if o:IsA("TextButton") and shown(o) and not table.find({ "Glove", "Luck", "Gear" }, o.Name) then
			error("a button is showing while training: " .. o:GetFullName())
		end
	end
end
rig.moveTo(me, pen:GetAttribute("Train") + roblox.Vector3.new(0, 3, -14)) -- a few steps out is enough
rig.step(1)
assert(not me:GetAttribute("Training"), "training did not stop")
-- Box
rig.moveTo(me, roblox.Vector3.new(0, 4, 8))
rig.step(0.6)
shot("intro", true)
rig.step(2.2)
fail("aim")
shot("aim", true)
local Input = rig.game:GetService("UserInputService")
local before = a.data.stats.punches
local E = roblox.Enum
a.data.passes.auto = true
a.dirty = true
rig.step(0.5)
canvas.Aim.Options.Auto.Activated:Fire()
local got = nil
for i = 1, 200 do
	rig.step(0.1)
	if a.data.stats.punches > before then
		got = i
		break
	end
end
fail("auto")
assert(got, "auto box never punched")
canvas.Aim.Options.Auto.Activated:Fire()
rig.step(12)
fail("quick cinematic")
assert(canvas.Hud.Visible, "a catch should end at home")
canvas.Hud.Bar.Glove.InputBegan:Fire({ UserInputType = roblox.Enum and roblox.Enum.UserInputType.Touch }) -- throws a punch into thin air
awaken()
rig.moveTo(me, roblox.Vector3.new(0, 4, 8))
rig.step(4)
assert(a.wild and next(a.wild), "could not get back into the lane")
-- One staged catch so every branch of the full cinematic plays.
local remotes = rig.game:GetService("ReplicatedStorage").Remotes
local wildId
for u in a.wild do
	wildId = u
end
local id = a.wild[wildId].a
remotes.Caught:FireClient(me, { u = wildId, reels = { 5, 4, 20, 6, 3, 4 }, base = 5, luck = 144000, results = { { a = id, s = 6, m = 6, oneIn = 48e9, isNew = true, placed = false, income = 5e9 }, { a = id, s = 1, m = 1, oneIn = 4, placed = true, income = 5 }, { a = id, s = 2, m = 1, oneIn = 48, placed = true, income = 5 } } })
for i, t in { 0.5, 1.2, 0.9, 0.5, 1.3, 1.3, 1.5, 2.4, 1.1, 0.8, 1.5, 1.55, 0.35, 2.2 } do
	rig.step(t)
	fail("cinematic " .. i)
	shot("cine" .. i, true)
end
Input.InputBegan:Fire({ UserInputType = E.UserInputType.MouseButton1, KeyCode = E.KeyCode.A }, false)
rig.step(1)
fail("cinematic end")
rig.step(6)
assert(not me:GetAttribute("Boxing"), "a catch should end at home")
do -- the pads draw their own label, and tapping it buys
	local prompt = rig.workspace.Map:FindFirstChild("Plot" .. tostring(me:GetAttribute("Plot")), true):FindFirstChild("BagPad", true):FindFirstChildOfClass("ProximityPrompt")
	local service = rig.game:GetService("ProximityPromptService")
	local level = a.data.bag
	service.PromptShown:Fire(prompt, roblox.Enum.ProximityPromptInputType.Touch)
	local tap = me.PlayerGui.Prompts.Prompt.Tap
	tap.InputBegan:Fire({ UserInputType = roblox.Enum.UserInputType.Touch })
	assert(a.data.bag == level + 1, "tapping the upgrade label did nothing")
	rig.step(0.6)
	service.PromptHidden:Fire(prompt)
	assert(not me.PlayerGui.Prompts:FindFirstChild("Prompt"), "the upgrade label stayed")
end
shot("home", true)
fail("exit")
assert(canvas.Hud.Visible, "HUD did not come back")
-- The scenes around the game, each with a picture at its best moment.
local function film(name, args, times)
	remotes.Fx:FireClient(me, table.unpack(args))
	for i, seconds in times do
		rig.step(seconds)
		fail(name)
		assert(Cinema.playing(), `{name} did not play`)
		shot(`{name}{i}`, true)
	end
end
film("zone", { "zone", 3 }, { 1.9 })
settle("zone")
-- Night falls: the shutter drops, the sign counts down, and the zone opens again in the morning.
do
	local n = 0
	while not rig.workspace:GetAttribute("Closed") and n < 1200 do
		rig.step(0.5)
		n += 1
	end
	rig.moveTo(me, roblox.Vector3.new(0, 4, 8))
	rig.step(3)
	local shutter = rig.workspace.Map.Hub.Shutter
	for _, slat in shutter:GetChildren() do
		assert(slat.CanCollide and slat.Transparency == 0, "the shutter did not close")
	end
	assert(me.Character.HumanoidRootPart.Position.Z > 20, "locked inside the punch zone")
	assert(string.find(rig.workspace.Map.Hub.ZoneSign.Gui.Words.Text, "OPENS IN"), "no countdown")
	rig.workspace.CurrentCamera.CFrame = roblox.CFrame.lookAt(roblox.Vector3.new(20, 16, 84), roblox.Vector3.new(0, 20, 18))
	shot("night", true)
	rig.workspace.CurrentCamera.CFrame = roblox.CFrame.lookAt(roblox.Vector3.new(-18, 17, 66), roblox.Vector3.new(-130, 22, 50))
	awaken()
	rig.step(2.5)
	for _, slat in shutter:GetChildren() do
		assert(not slat.CanCollide, "the shutter stayed shut")
	end
	fail("night")
end
film("glove", { "glove", 9 }, { 1.6 })
settle("glove")
film("rebirth", { "rebirth", 2 }, { 1.7, 1.3 })
settle("rebirth")
film("bag", { "bag", Config.Bags[6].level }, { 0.7, 0.55, 0.9 })
settle("bag")
film("gift", { "reward", "FREE GIFT", "+$28.9M  +1 Crystals" }, { 0.9, 0.55 })
settle("gift")
film("hatch", { "crate", { { a = "z7r5", s = 1, m = 1, income = 5000, isNew = true }, { a = "z7r1", s = 1, m = 1, income = 50, isNew = true } } }, { 0.42, 2.95, 1.45, 0.4, 0.5, 2 })
settle("hatch")
-- Every message once, so a typo in a rare one can't hide.
for _, e in {
	{ "banner", "BLIZZARD RUSH", "Every catch is at least Frosted!", roblox.Color3.new(0.5, 0.8, 1) }, { "zone", 4 }, { "upgrade", "BAG LEVEL 3" }, { "sold", 500, 2 }, { "reward", "FREE GIFT", "+$500" }, { "offline", 5e5, roblox.Vector3.new(0, 0, 150) }, { "rebirth", 2 }, { "raidLost" }, { "raidWon", 12, true }, { "caught", "Kovvos", "z3r8", 4, 6, 3.2e6, 1 },
} do
	remotes.Fx:FireClient(me, table.unpack(e))
	rig.step(0.4)
	fail(e[1])
end
rig.step(0.6)
shot("banner")
remotes.Toast:FireClient(me, "You need $500 more", "bad")
settle("messages")
settle("messages")
settle("messages")
-- Raid
rig.moveTo(me, roblox.Vector3.new(0, 4, 100))
for _ = 1, 500 do
	rig.step(1)
	if rig.workspace:GetAttribute("RaidOpen") then
		break
	end
end
fail("long idle")
assert(rig.workspace:GetAttribute("RaidOpen"), "raid never opened")
rig.moveTo(me, Config.Hub.Portal + roblox.Vector3.new(0, 4, 0))
rig.step(1)
assert(me:GetAttribute("Raiding"), "portal did not work")
rig.moveTo(me, Config.Raid.Center + roblox.Vector3.new(0, 3, 14))
local crystals = a.data.crystals
rig.step(1.2)
assert(Cinema.playing(), "no boss entrance")
shot("boss", true)
rig.step(6)
assert(not Cinema.playing(), "the boss entrance never ended")
rig.workspace.CurrentCamera.CFrame = roblox.CFrame.lookAt(Config.Raid.Center + roblox.Vector3.new(8, 16, 42), Config.Raid.Center + roblox.Vector3.new(0, 8, 0))
for i = 1, 800 do
	rig.game:GetService("UserInputService").TouchTapInWorld:Fire(roblox.Vector2.new(400, 200), false)
	rig.step(0.1)
	if i == 60 then
		shot("raid", true)
	end
	if not rig.workspace:GetAttribute("RaidOpen") then
		break
	end
end
rig.step(8)
fail("raid")
assert(a.data.crystals > crystals, "no raid reward")
assert(not me:GetAttribute("Raiding"), "raid did not send players home")

-- Play with only a controller, then only a keyboard.
local E = roblox.Enum
local K = E.KeyCode
local Lane = rig.require(rig.client.Controllers.Lane)
local Kit = rig.require(rig.client.UI.Kit)
local Control = rig.require(rig.client.Controllers.Input)
local made = Panels.made
for _, device in { "gamepad", "keyboard" } do
	local kind = if device == "gamepad" then E.UserInputType.Gamepad1 else E.UserInputType.Keyboard
	Input.LastInputTypeChanged:Fire(kind)
	local function press(code, taken)
		Input.InputBegan:Fire({ UserInputType = kind, KeyCode = code }, taken == true)
		rig.step(0.3)
		fail(`{device} {code.Name}`)
	end
	local function push(code, x, y)
		Input.InputChanged:Fire({ UserInputType = kind, KeyCode = code, Position = roblox.Vector3.new(x, y, 0) })
	end
	local close = if device == "gamepad" then K.ButtonB else K.X
	rig.moveTo(me, roblox.Vector3.new(0, 4, 100))
	rig.step(1)
	assert(Control.context() == "hub", Control.context())
	for name, codes in { Shop = { K.DPadLeft, K.B }, Index = { K.DPadDown, K.N }, Gloves = { K.ButtonY, K.G }, Rebirth = { K.ButtonB, K.R }, Animals = { K.DPadRight, K.F }, Rewards = { K.DPadUp, K.H }, Potions = { K.ButtonL3, K.P }, Settings = { K.ButtonSelect, K.K }, Odds = { K.ButtonL2, K.L } } do
		press(codes[if device == "gamepad" then 1 else 2])
		assert(made[name].visible, `{device}: {name} did not open`)
		if device == "gamepad" then
			local at = rig.game:GetService("GuiService").SelectedObject
			assert((at and at:IsDescendantOf(made[name].root)), `nothing highlighted in {name}`)
			if name == "Shop" then
				press(K.ButtonR1, true)
				press(K.ButtonL1, true)
			end
		end
		press(close, device == "gamepad")
		assert(not made[name].visible, `{device}: {name} did not close`)
	end
	-- The bar: bumpers or numbers switch what you hold, and the gloves go back on for the punch zone.
	rig.require(rig.server.Services.DataService).give(a, "z1r7", 2, 1)
	a.dirty = true
	awaken()
	rig.step(1)
	assert(canvas.Hud.Bar.Best.Visible, "no animal in the bar")
	press(if device == "gamepad" then K.ButtonR1 else K.Two)
	rig.step(0.5)
	assert((me:GetAttribute("Hold") or "") ~= "" and rig.workspace:FindFirstChild("Carried"), `{device}: the animal is not in your hands`)
	local stand = me.Character:GetPivot().Position
	rig.workspace.CurrentCamera.CFrame = roblox.CFrame.lookAt(stand + roblox.Vector3.new(7, 5, -15), stand + roblox.Vector3.new(0, 2.5, 0))
	rig.step(0.1)
	rig.workspace.CurrentCamera.CFrame = roblox.CFrame.lookAt(stand + roblox.Vector3.new(7, 5, -15), stand + roblox.Vector3.new(0, 2.5, 0))
	shot("hold_" .. device, true)
	press(if device == "gamepad" then K.ButtonR2 else K.Z)
	press(if device == "gamepad" then K.ButtonL1 else K.One)
	rig.step(0.5)
	assert(me:GetAttribute("Hold") == "" and not rig.workspace:FindFirstChild("Carried"), "the animal was not put away")
	-- Chatting must never open menus.
	press(if device == "gamepad" then K.DPadLeft else K.B, true)
	assert(not made.Shop.visible, "a claimed press opened the shop")
	-- Train
	rig.moveTo(me, pen:GetAttribute("Train") + roblox.Vector3.new(0, 3, 0))
	rig.step(1)
	assert(Control.context() == "train", Control.context())
	local power = a.data.power
	press(if device == "gamepad" then K.ButtonR2 else K.Z)
	assert(a.data.power > power, "no hit")
	rig.moveTo(me, pen:GetAttribute("Train") + roblox.Vector3.new(0, 3, -14)) -- just walk out
	rig.step(1)
	assert(not me:GetAttribute("Training"), "could not stop training")
	-- Box
	a.data.animals = {}
	awaken()
	rig.moveTo(me, roblox.Vector3.new(0, 4, 8))
	rig.step(4)
	assert(Control.context() == "lane", Control.context())
	shot("aim_" .. device, true)
	if device == "gamepad" then
		press(K.ButtonR1)
		press(K.ButtonL1)
	end
	local start, tries = a.data.stats.punches, 0
	while a.data.stats.punches == start and tries < 200 do
		tries += 1
		if device == "gamepad" then
			push(K.Thumbstick1, 0, if tries % 40 < 20 then 0.8 else -0.8)
			push(K.Thumbstick2, math.sin(tries / 6) * 0.7, 0)
			press(K.ButtonR2)
		else
			press(K.Space)
			Input.InputBegan:Fire({ UserInputType = E.UserInputType.MouseButton1, KeyCode = K.F15, Position = roblox.Vector3.new(400, 300, 0) }, false)
			Input.InputChanged:Fire({ UserInputType = E.UserInputType.MouseMovement, KeyCode = K.F15, Position = roblox.Vector3.new(400 + math.sin(tries) * 90, 300, 0) })
			Input.InputEnded:Fire({ UserInputType = E.UserInputType.MouseButton1, KeyCode = K.F15 })
		end
	end
	assert(a.data.stats.punches > start, `{device} could not box an animal`)
	push(K.Thumbstick1, 0, 0)
	push(K.Thumbstick2, 0, 0)
	for _ = 1, 60 do
		press(if device == "gamepad" then K.ButtonA else K.Space)
		if Control.context() == "hub" then
			break
		end
	end
	assert(Control.context() == "hub", "a catch should end at home")
	rig.step(1)
	assert(a.carry and (me:GetAttribute("Hold") or "") ~= "", `{device}: the catch is not in your hands`)
	assert(canvas.Hud.Bar.Best.Fresh.Visible, "the catch is not first in the bar")
	shot("carry_" .. device, true)
	local gap = me.Character:GetPivot().Position - pen:GetAttribute("Origin").Position
	assert(gap.Magnitude < 90, `not back at the pen: {gap}`)
	local caught = a.carry
	rig.moveTo(me, pen:GetAttribute("Origin").Position + roblox.Vector3.new(0, 3, 0))
	rig.step(2)
	local inside = false
	for _, owned in a.data.animals do inside = inside or (owned.u == caught and owned.p ~= nil) end
	assert(inside and not a.carry and me:GetAttribute("Hold") == "", `{device}: walking in did not put it down`)
	rig.step(6)
	rig.step(1)
	awaken()
	rig.moveTo(me, roblox.Vector3.new(0, 4, 8))
	rig.step(4)
	assert(Control.context() == "lane" and next(a.wild), "could not get back into the lane")
	press(if device == "gamepad" then K.ButtonB else K.Q)
	rig.step(0.5)
	assert(Control.context() == "hub" and not Lane.active, "could not leave the lane")
	press(if device == "gamepad" then K.ButtonR2 else K.Z)
	rig.moveTo(me, pen:GetAttribute("Train") + roblox.Vector3.new(0, 3, 0))
	rig.step(1)
	assert(Control.context() == "train", "could not train again")
	press(if device == "gamepad" then K.ButtonB else K.Q)
	rig.step(1)
end
assert(rig.motors > 0, "controller never rumbled")
fail("devices")
fs.writeFile(if #process.args > 0 then `build/screens_{MODE}_{W}.json` else "build/screens.json", serde.encode("json", { w = W, h = H + 58, shots = shots }))
print("ok", #shots, "screens")
process.exit(0)
