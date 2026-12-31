--!nonstrict
-- What's always on screen: menu tiles, money, boosts, banners and toasts.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Rules = require(Shared.Rules)
local State = require(script.Parent.Parent.Controllers.State)
local Sound = require(script.Parent.Parent.Controllers.Sound)
local Input = require(script.Parent.Parent.Controllers.Input)
local Kit = require(script.Parent.Kit)
local Hud = { act = {}, goalAct = nil } -- Main fills in act.Train and act.Box
local make, C, rgb = Kit.make, Kit.Color, Color3.fromRGB
local player = Players.LocalPlayer
local K = Enum.KeyCode
local root, toasts, banner

local function statRow(icon, color, order, parent)
	local row = make("Frame", { Name = icon, LayoutOrder = order, Size = UDim2.fromOffset(420, 46), BackgroundTransparency = 1, Parent = parent })
	Kit.icon(icon, { Size = UDim2.fromOffset(46, 46), Parent = row })
	local value = Kit.text("0", 34, { Italic = true, Position = UDim2.fromOffset(52, 1), Size = UDim2.fromOffset(170, 42), AutomaticSize = Enum.AutomaticSize.X, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color, Parent = row }, 4)
	return row, value
end

-- Ties a button to its controller button and key, and shows the icon on it.
function Hud.press(button, pad, key, fn)
	Kit.hint(button, "hub", pad)
	Input.bind("hub", pad, key, fn)
end

function Hud.build(gui, open)
	root = make("Frame", { Name = "Hud", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	Hud.root = root
	local left = make("Frame", { Name = "Left", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.44, 0), Size = UDim2.fromOffset(174, 200), BackgroundTransparency = 1, Parent = root }, { Kit.grid(80, 80, 12) })
	left.UIGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local tiles = {}
	for i, item in { { "shop", "Shop", rgb(120, 236, 30), K.ButtonY, K.B }, { "index", "Index", rgb(40, 200, 255), K.DPadLeft, K.N }, { "glove", "Gloves", rgb(255, 60, 60), K.DPadRight, K.G }, { "rebirth", "Rebirth", rgb(255, 190, 30), K.DPadDown, K.R } } do
		local tile = Kit.tile(item[1], item[2], item[3], 80, function()
			open[item[2]]()
		end)
		tile.root.LayoutOrder, tile.root.Parent = i, left
		Hud.press(tile.root, item[4], item[5], open[item[2]])
		tiles[item[2]] = tile
	end
	local right = make("Frame", { Name = "Right", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.4, 0), Size = UDim2.fromOffset(80, 270), BackgroundTransparency = 1, Parent = root }, { Kit.list(14) })
	for i, item in { { "paw", "Animals", rgb(255, 96, 160), K.ButtonR1, K.F }, { "gift", "Rewards", rgb(190, 80, 255), K.DPadUp, K.H }, { "potion", "Potions", rgb(150, 90, 255), K.ButtonL1, K.P } } do
		local tile = Kit.tile(item[1], item[2], item[3], 80, function()
			open[item[2]]()
		end)
		tile.root.LayoutOrder, tile.root.Parent = i, right
		Hud.press(tile.root, item[4], item[5], open[item[2]])
		tiles[item[2]] = tile
	end
	local gear = Kit.button("", C.Slate, UDim2.fromOffset(48, 48), function()
		open.Settings()
	end)
	gear.root.Name, gear.root.AnchorPoint, gear.root.Position, gear.root.Parent = "Gear", Vector2.new(1, 0), UDim2.new(1, -14, 0, 10), root
	Kit.icon("settings", { Position = UDim2.fromScale(0.12, 0.12), Size = UDim2.fromScale(0.76, 0.76), Parent = gear.root })

	Hud.press(gear.root, K.ButtonSelect, K.K, open.Settings)

	-- Luck pill
	local luck = Kit.card(UDim2.fromOffset(190, 46), rgb(150, 70, 255), rgb(84, 20, 190), { Name = "Luck", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -76, 0, 12), Parent = root })
	Kit.icon("luck", { Position = UDim2.fromOffset(-16, -8), Size = UDim2.fromOffset(60, 60), Rotation = -12, ZIndex = 2, Parent = luck })
	local luckText = Kit.text("x1 LUCK", 21, { Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -46, 1, 0), Parent = luck })
	local details = Kit.button("ODDS", C.Blue, UDim2.fromOffset(84, 28), function()
		open.Odds()
	end, 15)
	details.root.Name, details.root.Position, details.root.Parent = "Odds", UDim2.new(1, -90, 1, 5), luck

	Hud.press(details.root, K.ButtonR3, K.L, open.Odds)

	-- The two things you do in this game, always one tap away.
	local actions = make("Frame", { Name = "Actions", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(440, 84), BackgroundTransparency = 1, Parent = root }, { Kit.list(16, true, Enum.HorizontalAlignment.Center) })
	local function action(name, words, color, icon, order, pad, key)
		local function go()
			Hud.act[name]()
		end
		local button = Kit.button(words, color, UDim2.fromOffset(200, 80), go, 34, icon)
		button.root.Name, button.root.LayoutOrder, button.root.Parent = name, order, actions
		local glow = make("Frame", { Name = "Glow", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = button.root }, { Kit.corner(8) })
		Hud.press(button.root, pad, key, go)
		return make("UIStroke", { Name = "Pulse", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = C.White, Thickness = 6, Transparency = 1, Parent = glow })
	end
	local pulses = { Train = action("Train", "TRAIN", C.Orange, "power", 1, K.ButtonL2, K.C), Box = action("Box", "BOX!", C.Red, "glove", 2, K.ButtonR2, K.Z) }

	-- One goal at a time. Tapping it does it, or opens the right menu.
	local goal = Kit.button("", rgb(40, 120, 240), UDim2.fromOffset(470, 50), function()
		if Hud.goalAct then
			Hud.goalAct()
		end
	end, 20)
	goal.root.Name, goal.root.AnchorPoint, goal.root.Position, goal.root.Parent = "Goal", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 10), root
	local function nextGoal(data)
		local power, money = player:GetAttribute("Power") or 0, player:GetAttribute("Cash") or 0
		local punches = data.stats.punches
		local glove, zone = Config.Gloves[data.gloves + 1], Config.Zones[Rules.zones(power) + 1]
		if punches < 1 then
			return "Tap BOX! to catch your first animal", "Box"
		elseif power < 40 then
			return `Tap TRAIN to get stronger: {Format.number(power)} / 40 power`, "Train"
		elseif punches < 3 then
			return `Catch more animals: {punches} / 3`, "Box"
		elseif money >= Rules.rebirthCost(data.rebirths) then
			return "You can REBIRTH! Tap here", "Rebirth"
		elseif glove and money >= glove.cost then
			return `New gloves ready: {glove.name}. Tap here`, "Gloves"
		elseif zone then
			return `Train to unlock {zone.name}: {Format.number(power)} / {Format.number(zone.need)}`, "Train"
		end
		return "Catch the rarest animals of all", "Box"
	end

	-- Money
	local stats = make("Frame", { Name = "Stats", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -10), Size = UDim2.fromOffset(420, 150), BackgroundTransparency = 1, Parent = root }, { Kit.list(4, false, Enum.HorizontalAlignment.Left), make("UIScale", {}) })
	local crystalRow, crystals = statRow("crystal", rgb(200, 120, 255), 1, stats)
	local cashRow, cash = statRow("cash", rgb(90, 255, 40), 2, stats)
	local _, power = statRow("power", rgb(255, 176, 30), 3, stats)
	local income = Kit.text("", 20, { Name = "Income", Italic = true, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 54, 0, 4), Size = UDim2.fromOffset(200, 24), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(150, 255, 110), Parent = cashRow }, 2.5)
	income.AnchorPoint, income.Position = Vector2.new(0, 0.5), UDim2.fromOffset(196, 26)

	-- Running boosts
	local boosts = make("Frame", { Name = "Boosts", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -190), Size = UDim2.fromOffset(260, 58), BackgroundTransparency = 1, Parent = root }, { Kit.list(10, true, Enum.HorizontalAlignment.Right) })
	local chips = {}
	for i, key in { "luck", "power", "cash" } do
		local chip = make("Frame", { Name = key, LayoutOrder = i, Size = UDim2.fromOffset(50, 58), BackgroundTransparency = 1, Visible = false, Parent = boosts })
		Kit.icon(key, { Size = UDim2.fromOffset(42, 42), Position = UDim2.fromOffset(4, 0), Parent = chip })
		Kit.text("x2", 15, { Position = UDim2.fromOffset(16, -4), Size = UDim2.new(1, 0, 0, 20), Parent = chip })
		chips[key] = { chip, Kit.text("", 14, { Position = UDim2.fromOffset(-10, 40), Size = UDim2.new(1, 20, 0, 18), Parent = chip }) }
	end

	-- Next event
	local event = make("Frame", { Name = "Event", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64), Size = UDim2.fromOffset(460, 60), BackgroundTransparency = 1, Parent = root })
	local eventName = Kit.text("", 24, { Size = UDim2.new(1, 0, 0, 30), Parent = event }, 3)
	local eventTime = Kit.text("", 17, { Position = UDim2.fromOffset(0, 29), Size = UDim2.new(1, 0, 0, 22), Parent = event }, 2.5)

	-- Phones: smaller side column that stays clear of the jump button.
	Kit.onLayout(function(compact)
		right.Position = if compact then UDim2.new(1, -14, 0, 70) else UDim2.new(1, -14, 0.4, 0)
		right.AnchorPoint = Vector2.new(1, if compact then 0 else 0.5)
		right.Size = UDim2.fromOffset(80, if compact then 226 else 270)
		right.UIListLayout.Padding = UDim.new(0, if compact then 8 else 14)
		for _, name in { "Animals", "Rewards", "Potions" } do
			tiles[name].root.Size = if compact then UDim2.fromOffset(68, 68) else UDim2.fromOffset(80, 80)
		end
		left.Position = if compact then UDim2.new(0, 14, 0, 114) else UDim2.new(0, 14, 0.44, 0)
		stats.UIScale.Scale = if compact then 0.82 else 1
		boosts.Position = if compact then UDim2.new(1, -100, 0, 158) else UDim2.new(1, -14, 1, -190)
	end)

	toasts = make("Frame", { Name = "Toasts", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -112), Size = UDim2.fromOffset(700, 130), BackgroundTransparency = 1, ZIndex = 20, Parent = gui }, { Kit.list(4) })
	toasts.UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	banner = make("Frame", { Name = "Banner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -190), Size = UDim2.fromOffset(620, 136), BackgroundColor3 = C.White, ZIndex = 21, Parent = gui }, { Kit.corner(12), Kit.stroke(5), Kit.gradient(rgb(120, 220, 255), rgb(230, 130, 255), 0) })
	Kit.studs(banner, 30, 0.85)
	Kit.icon("luck", { Name = "Clover", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(140, 140), Rotation = -14, ZIndex = 22, Parent = banner })
	for i, item in { { "Top", 25, 8 }, { "Middle", 24, 42 }, { "Bottom", 38, 78 } } do
		Kit.text("", item[2], { Name = item[1], Position = UDim2.fromOffset(60, item[3]), Size = UDim2.new(1, -80, 0, item[2] + 10), ZIndex = 22, Parent = banner }, if i == 3 then 4 else 3)
	end
	Kit.text("", 24, { Name = "Tag", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 24, 0, 2), Size = UDim2.fromOffset(330, 30), Rotation = 7, ZIndex = 23, Parent = banner }, 3)

	State.onChange(function(data)
		crystals.Text = Format.number(data.crystals)
		-- New players start with a clean screen. The rest turns up when it's useful.
		local known = data.stats.punches >= 3 or data.rebirths > 0
		crystalRow.Visible = data.crystals > 0
		luck.Visible = known
		tiles.Index.root.Visible = known
		tiles.Potions.root.Visible = data.crystals > 0
		tiles.Rebirth.root.Visible = data.rebirths > 0 or data.gloves >= 4 or data.cash >= Rules.rebirthCost(0) * 0.1
		tiles.Rewards.badge(if data.giftAt <= State.time() or data.daily.day < State.time() // 86400 then "!" else nil)
		local nextGlove = Config.Gloves[data.gloves + 1]
		tiles.Gloves.badge(if nextGlove and data.cash >= nextGlove.cost then "!" else nil)
		tiles.Rebirth.badge(if data.cash >= Rules.rebirthCost(data.rebirths) then "!" else nil)
	end)
	task.spawn(function()
		while true do
			local shown = player:GetAttribute("Cash") or 0
			cash.Text = Format.cash(shown)
			power.Text = Format.number(player:GetAttribute("Power") or 0)
			income.Text = `+{Format.cash(player:GetAttribute("Income") or 0)}/s`
			local data, now = State.data, workspace:GetServerTimeNow()
			if data then
				local current = nil
				for _, item in Config.Events.List do
					if item.key == workspace:GetAttribute("Event") then
						current = item
					end
				end
				local shared = if (workspace:GetAttribute("ServerLuckEnds") or 0) > now then 2 else 1
				luckText.Text = `x{Format.commas(Rules.luck(data, State.time(), (if current then current.luck else 1) * shared))} LUCK`
				if current then
					eventName.Text, eventName.TextColor3 = current.name, current.color
					eventTime.Text = `{current.text}  {Format.time((workspace:GetAttribute("EventEnds") or now) - now)}`
				elseif workspace:GetAttribute("RaidOpen") then
					eventName.Text, eventName.TextColor3 = "FROST CAVERN OPEN", C.Cyan
					eventTime.Text = `Walk into the portal  {Format.time((workspace:GetAttribute("RaidEnds") or now) - now)}`
				else
					eventName.Text, eventTime.Text = "", ""
				end
				local training = player:GetAttribute("Training") == true
				local words, what = nextGoal(data)
				goal.set(words)
				goal.root.Visible, actions.Visible = not training, not training and not player:GetAttribute("Raiding")
				event.Position = UDim2.new(0.5, 0, 0, if training then 6 else 64)
				Hud.goalAct = Hud.act[what] or open[what]
				for name, pulse in pulses do
					Kit.tween(pulse, 0.24, { Transparency = if name == what and os.clock() % 1 < 0.5 then 0.1 else 1 })
				end
				for key, chip in chips do
					local ends = (data.boosts[key] or 0) - State.time()
					if key == "luck" and shared == 2 then
						ends = math.max(ends, workspace:GetAttribute("ServerLuckEnds") - now)
					end
					chip[1].Visible = ends > 0
					chip[2].Text = Format.time(ends)
				end
			end
			task.wait(0.25)
		end
	end)
end

function Hud.show(on: boolean)
	root.Visible = on
end

local TONES = { good = rgb(130, 255, 90), bad = rgb(255, 84, 76), info = rgb(255, 255, 255) }
function Hud.toast(words: string, tone: string?)
	local label = Kit.text(words, 23, { TextColor3 = TONES[tone or "info"] or C.White, ZIndex = 20, Parent = toasts }, 3)
	local scale = make("UIScale", { Scale = 0.6, Parent = label })
	Kit.tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	if tone == "bad" then
		Sound.play("thud", 0.7, 0.3)
	end
	local all = toasts:GetChildren()
	if #all > 5 then
		for _, child in all do
			if child:IsA("TextLabel") then
				child:Destroy()
				break
			end
		end
	end
	task.delay(2.6, function()
		Kit.fade(label, 0.3, 1)
		task.wait(0.3)
		label:Destroy()
	end)
end

local serial = 0
-- The big card that drops from the top for rare catches and server events.
function Hud.banner(top: string, middle: string, bottom: string, color: Color3?, tag: string?)
	serial += 1
	local mine = serial
	banner.Top.Text, banner.Middle.Text, banner.Bottom.Text, banner.Tag.Text = top, middle, bottom, tag or ""
	banner.Middle.TextColor3, banner.Tag.TextColor3 = color or C.White, color or C.White
	Kit.tween(banner, 0.45, { Position = UDim2.new(0.5, 30, 0, 58) }, Enum.EasingStyle.Back)
	Sound.chime(4, 1)
	task.spawn(function()
		local started = os.clock()
		while os.clock() - started < 6 and serial == mine do
			local h = (os.clock() - started) * 0.12
			banner.UIGradient.Color = ColorSequence.new(Color3.fromHSV((0.5 + h) % 1, 0.45, 1), Color3.fromHSV((0.8 + h) % 1, 0.45, 1))
			banner.Clover.Rotation = -14 + math.sin(os.clock() * 4) * 6
			task.wait(0.03)
		end
		if serial == mine then
			Kit.tween(banner, 0.35, { Position = UDim2.new(0.5, 30, 0, -190) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		end
	end)
end

-- Large words that pop in the middle: upgrades, new zones, rebirths.
function Hud.pop(words: string, small: string?, color: Color3?)
	local holder = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(900, 120), BackgroundTransparency = 1, ZIndex = 25, Parent = root.Parent })
	local scale = make("UIScale", { Scale = 0.2, Parent = holder })
	local big = Kit.text(words, 56, { Size = UDim2.new(1, 0, 0, 66), TextColor3 = color or C.Gold, Rotation = -2, ZIndex = 25, Parent = holder }, 6)
	local sub = Kit.text(small or "", 27, { Position = UDim2.fromOffset(0, 68), ZIndex = 25, Parent = holder }, 3.5)
	Kit.tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(1.9, function()
		Kit.fade(big, 0.3, 1)
		Kit.fade(sub, 0.3, 1)
		Kit.tween(scale, 0.3, { Scale = 1.25 })
		task.wait(0.3)
		holder:Destroy()
	end)
end

return Hud
