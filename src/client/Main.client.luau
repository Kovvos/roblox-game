--!nonstrict
-- Builds the interface and starts the client controllers.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Rules = require(Shared.Rules)
local Controllers, UI = script.Parent:WaitForChild("Controllers"), script.Parent:WaitForChild("UI")
local Kit = require(UI.Kit)
local Hud = require(UI.Hud)
local Panels = require(UI.Panels)
local Carry = require(Controllers.Carry)
local Cinematic = require(Controllers.Cinematic)
local Fx = require(Controllers.Fx)
local Guide = require(Controllers.Guide)
local Prompts = require(Controllers.Prompts)
local Input = require(Controllers.Input)
local Lane = require(Controllers.Lane)
local Music = require(Controllers.Music)
local Night = require(Controllers.Night)
local Raid = require(Controllers.Raid)
local Sky = require(Controllers.Sky)
local Sound = require(Controllers.Sound)
local State = require(Controllers.State)
local Train = require(Controllers.Train)
local World = require(Controllers.World)

local player = Players.LocalPlayer
-- If Roblox won't show our pictures, forget them all, so every icon uses its built-in stand-in instead of a blank.
do
	local Art = require(Shared.Art)
	local sample, good, bad, done = {}, 0, 0, false
	for _, name in { "shop", "cash", "glove1" } do
		if Art[name] then
			table.insert(sample, Art[name])
		end
	end
	if #sample > 0 then
		task.spawn(function()
			pcall(function()
				game:GetService("ContentProvider"):PreloadAsync(sample, function(_, status)
					if status == Enum.AssetFetchStatus.Success then
						good += 1
					elseif status == Enum.AssetFetchStatus.Failure then
						bad += 1
					end
				end)
			end)
			done = true
		end)
		local began = os.clock()
		while not done and good == 0 and os.clock() - began < 1.2 do
			task.wait()
		end
		if bad > 0 and good == 0 then
			warn("[Art] Roblox refused our pictures, so the built-in icons are in use")
			table.clear(Art)
		end
	end
end
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
local gui = Kit.make("ScreenGui", { Name = "Game", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ClipToDeviceSafeArea = false, Parent = player:WaitForChild("PlayerGui") })
-- One canvas, scaled to fit any screen from a small phone to a 4K TV.
local canvas = Kit.make("Frame", { Name = "Canvas", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Parent = gui })
local scale = Kit.make("UIScale", { Parent = canvas })
local function fit()
	local size = gui.AbsoluteSize
	if size.X > 0 then
		local s = Kit.fit(size)
		scale.Scale = s
		canvas.Size = UDim2.fromOffset(size.X / s, size.Y / s)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

-- Everything except cinematics sits on one sheet, so a scene can clear the whole screen at once.
local screen = Kit.make("Frame", { Name = "Screen", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = canvas })
local opened = false -- true once the opening scene has finished
local open = Panels.build(screen)
Panels.toast = Hud.toast
Hud.build(screen, open)
Lane.build(screen)
Train.build(screen)
Raid.build(screen)
Cinematic.build(canvas)
Hud.quiet = function()
	return not opened or Cinematic.playing()
end
-- Our own screens, Roblox's buttons, prompts and the floating names all disappear during a scene.
local function curtain()
	local on = not Hud.quiet()
	screen.Visible = on
	ProximityPromptService.Enabled = on
	pcall(function()
		for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.EmotesMenu, Enum.CoreGuiType.Health } do
			StarterGui:SetCoreGuiEnabled(kind, on)
		end
	end)
	for _, d in workspace:GetDescendants() do
		if d:IsA("BillboardGui") and d.Name ~= "Number" and d.Name ~= "Alert" then
			d.Enabled = on
			d:SetAttribute("Off", not on)
		end
	end
end
Cinematic.changed = curtain
-- A safety net: if nothing is using the camera or holding you, neither stays taken.
task.spawn(function()
	local since = nil
	while true do
		task.wait(0.25)
		local camera = workspace.CurrentCamera
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local stuck = opened and not Lane.active and not Cinematic.playing() and (camera.CameraType == Enum.CameraType.Scriptable or (root and root.Anchored))
		since = if stuck then since or os.clock() else nil
		if since and os.clock() - since > 0.7 then
			since = nil
			camera.CameraType, camera.FieldOfView = Enum.CameraType.Custom, 70
			if root then
				root.Anchored = false
			end
			Hud.show(true)
		end
	end
end)
curtain()
Fx.start()

-- Which screen has the buttons right now. The topmost one wins.
Input.contextOf = function()
	if Cinematic.playing() then
		return "cinema"
	elseif Kit.anyOpen() then
		return "panel"
	elseif Lane.active then
		return "lane"
	elseif player:GetAttribute("Raiding") then
		return "raid"
	elseif player:GetAttribute("Training") then
		return "train"
	end
	return "hub"
end
Input.vibrate = function()
	return State.setting("vibration")
end
Input.bind("panel", Enum.KeyCode.ButtonB, Enum.KeyCode.X, Kit.closeAll)
for _, code in { Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1 } do
	Input.bind("panel", code, nil, function()
		local panel = Kit.current()
		if panel and panel.keys and panel.keys[code] then
			panel.keys[code]()
		end
	end)
end
Input.start()
Kit.startFocus(player.PlayerGui, canvas)
Sky.start()

-- News from the server. "hit" is handled by Train.
local waiting = {}
local function free()
	return opened and not Lane.active and not Cinematic.playing() and not player:GetAttribute("Raiding")
end
local function later(fn) -- don't talk over a cinematic
	if not free() then
		table.insert(waiting, fn)
	else
		fn()
	end
end
-- Plays a scene with the menus out of the way, as soon as nothing else is going on.
local function show(name, ...)
	local args = table.pack(...)
	later(function()
		task.spawn(function()
			Kit.closeAll()
			Hud.show(false)
			Cinematic[name](table.unpack(args, 1, args.n))
			Hud.show(true)
		end)
	end)
end
local news = {
	banner = function(title, words, color)
		Hud.announce("luck", title, "started!", words, color)
	end,
	caught = function(name, id, size, mutation, oneIn, userId)
		local tier = Config.Catches[math.max(1, Rules.catch(oneIn))]
		Hud.banner(`{if userId == player.UserId then "YOU" else string.upper(name)} CAUGHT`, string.upper(Rules.title({ a = id, s = size, m = mutation })), `1 in {Format.number(oneIn)}`, Config.Rarities[require(Shared.Animals).ById[id].rarity].color, tier.name)
	end,
	zone = function(zone)
		show("zone", zone)
	end,
	glove = function(tier)
		show("glove", tier)
	end,
	bag = function(level)
		local tier = Rules.bagTier(level)
		local new = tier > Rules.bagTier(level - 1)
		if new then
			local map = workspace:FindFirstChild("Map")
			local plot = map and map:FindFirstChild("Plot" .. tostring(player:GetAttribute("Plot")))
			if plot then
				return show("bag", plot, Config.Bags[tier], Config.Bags[tier].name)
			end
		end
		Hud.pop(if new then `{Config.Bags[tier].name}!` else `BAG LEVEL {level}`, if new then "BRAND NEW BAG" else "BIGGER BAG, MORE POWER", Config.Bags[tier].glow, "power", "UPGRADED!")
		Sound.play("level", 1, 0.7)
		local bag = World.knock(player:GetAttribute("Plot") or 0, 6)
		if bag then
			local at = bag:GetPivot().Position - Vector3.new(0, 9, 0)
			Fx.flash(at, Config.Bags[tier].glow, 20, 0.3)
			Fx.ring(CFrame.new(at.X, 0.5, at.Z), Config.Bags[tier].glow, 18, 0.7, nil, 2)
			Fx.burst(at, { Config.Bags[tier].glow, Kit.Color.White }, 18, 24, 0.9)
		end
	end,
	upgrade = function(words)
		Hud.pop(words, "ROOM FOR MORE ANIMALS", Kit.Color.Gold, "paw", "UPGRADED!")
		Sound.chime(5, 1)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			Fx.ring(root.Position - Vector3.new(0, 2.6, 0), Kit.Color.Gold, 14, 0.6)
			Fx.burst(root.Position, { Kit.Color.Gold, Kit.Color.White }, 16, 22, 0.8)
		end
	end,
	sold = function(amount, count)
		Hud.toast(`Sold {count} for {Format.cash(amount)}`, "good")
		Sound.play("coin", 1, 0.7)
	end,
	reward = function(title, words)
		if free() and not player:GetAttribute("Training") then
			return show("gift", title, words)
		end
		Hud.pop(title, words, Kit.Color.Pink, "gift", "REWARD!")
		Sound.chime(6, 1)
	end,
	-- You carried your catch into the pen and put it down.
	placed = function(id, size, mutation, fits)
		local title = Rules.title({ a = id, s = size, m = mutation })
		if not fits then
			return Hud.toast("Your pen is full. Open Animals to swap it in.", "info")
		end
		Hud.pick(1, true)
		Sound.play("boxed", 1.1, 0.6)
		Hud.toast(`{title} moved into your pen!`, "good")
		task.delay(0.35, function()
			World.arrive(os.clock() - 2)
			local new = World.newest
			if new and free() then
				show("arrival", new.at, new.tall, new.glow, string.upper(title), "HAS MOVED INTO YOUR PEN!")
			end
		end)
	end,
	-- You walked into your pen: the money it was holding flies out to you.
	offline = function(amount, at)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local here = if root then root.Position else at
		Sound.play("coin", 1, 0.8)
		Sound.chime(6, 1)
		Fx.ring(CFrame.new(here - Vector3.new(0, 2.7, 0)), Kit.Color.Green, 16, 0.6, nil, 2)
		Fx.number(here + Vector3.new(0, 5, 0), `+{Format.cash(amount)}`, Kit.Color.Green, 46, 1.9)
		for i = 0, 2 do
			task.delay(i * 0.12, Fx.bricks, here + Vector3.new(0, 2, 0), { Color3.fromRGB(70, 220, 80), Color3.fromRGB(40, 170, 60), Kit.Color.Gold }, 12, 26, 0.9)
		end
	end,
	rebirth = function(count)
		show("rebirth", count)
	end,
	crate = function(list)
		show("hatch", list)
	end,
	raidWon = function(crystals, drop)
		Raid.knockout()
		Hud.pop("KNOCKOUT!", `+{crystals} crystals{if drop then " and a baby Frostmaw!" else ""}`, Kit.Color.Cyan, "crystal", "YOU WON!")
	end,
	raidLost = function()
		Hud.toast("Frostmaw got away this time", "bad")
	end,
}
Net.listen("Fx", function(kind, ...)
	if news[kind] then
		news[kind](...)
	end
end)
Net.listen("Toast", Hud.toast)
task.spawn(function()
	while true do
		task.wait(0.3)
		if #waiting > 0 and free() then
			table.remove(waiting, 1)()
		end
	end
end)

-- VIP players get a tag in chat.
TextChatService.OnIncomingMessage = function(message)
	local source = message.TextSource
	local speaker = source and Players:GetPlayerByUserId(source.UserId)
	local props = Instance.new("TextChatMessageProperties")
	if speaker and speaker:GetAttribute("Vip") then
		props.PrefixText = `<font color="#ffce40">[VIP]</font> {message.PrefixText}`
	end
	return props
end

Hud.act.Train, Hud.act.Box, Hud.act.Swing, Hud.act.Auto = Train.go, Lane.go, Train.swing, Lane.auto
Hud.act.Show = Carry.show
-- The opening plays the moment the map is here. There is no loading card any more, only black until the first frame.
task.spawn(function()
	workspace:WaitForChild("Map"):WaitForChild("Stations")
	local function lift()
		local cover = player.PlayerGui:FindFirstChild("Loading")
		if cover then
			cover:SetAttribute("Done", true)
		end
	end
	Cinematic.welcome(lift)
	lift()
	opened = true
	curtain()
end)
State.start()
Music.start()
World.start(open, Panels.made)
Lane.start()
Train.start()
Carry.start()
Raid.start()
Night.start()
Guide.start()
Prompts.start()
