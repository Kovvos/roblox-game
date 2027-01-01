--!nonstrict
-- What's always on screen: menu tiles, money, boosts, banners and toasts.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Rules = require(Shared.Rules)
local Gloves = require(Shared.Gloves)
local Art = require(Shared.Art)
local State = require(script.Parent.Parent.Controllers.State)
local Sound = require(script.Parent.Parent.Controllers.Sound)
local Input = require(script.Parent.Parent.Controllers.Input)
local Kit = require(script.Parent.Kit)
-- Main fills in act (what the glove does) and quiet (true while a scene is playing).
local Hud = { act = {}, goal = nil, quiet = function()
	return false
end }
-- Messages that arrive during a scene wait until it is over.
local function held(fn, ...)
	if not Hud.quiet() then
		return false
	end
	local args = table.pack(...)
	task.spawn(function()
		while Hud.quiet() do
			task.wait(0.2)
		end
		task.wait(0.2)
		fn(table.unpack(args, 1, args.n))
	end)
	return true
end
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

-- Your glove, resting on a tilted ring of light. Every punch button in the game is one of these.
local gloves, jab = {}, -10
function Hud.jab()
	jab = os.clock()
end
function Hud.glove(props, strike)
	props.Text, props.AutoButtonColor, props.BackgroundTransparency = "", false, 1
	local button = make("TextButton", props)
	local halo = make("ImageLabel", { Name = "Halo", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.7), Position = UDim2.fromScale(0.5, 0.78), Size = UDim2.fromScale(1.16, 0.62), Image = Art.halo or "", Parent = button })
	local hand = make("Frame", { Name = "Hand", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.83, 0.83), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1, ZIndex = 3, Parent = button }, { make("UIScale", {}) })
	local label = Kit.text("", 17, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.fromOffset(260, 22), ZIndex = 4, Parent = button }, 3)
	local worn
	local function wear(data)
		if data.glove == worn then
			return
		end
		worn = data.glove
		local info, art = Config.Gloves[worn], Art["glove" .. worn]
		for _, old in hand:GetChildren() do
			if not old:IsA("UIScale") then
				old:Destroy()
			end
		end
		if art then
			make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = art, ScaleType = Enum.ScaleType.Fit, ZIndex = 3, Parent = hand })
		else
			Kit.viewport(Gloves.build(worn), { ZIndex = 3, Parent = hand }, 212, 12)
		end
		label.Text, label.TextColor3 = string.upper(info.name), info.trim:Lerp(C.White, 0.35)
		halo.ImageColor3 = info.trim:Lerp(C.White, 0.25)
		hand.UIScale.Scale = 0.3
		Kit.tween(hand.UIScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	State.onChange(wear)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			Hud.jab()
			strike()
		end
	end)
	table.insert(gloves, { hand = hand, halo = halo })
	return button
end
game:GetService("RunService").RenderStepped:Connect(function()
	local now = os.clock()
	local hit = math.sin(math.clamp((now - jab) / 0.26, 0, 1) * math.pi)
	for _, one in gloves do
		one.hand.Position = UDim2.fromScale(0.5, 0.4 + math.sin(now * 2.2) * 0.022 - hit * 0.2)
		one.hand.Rotation = -14 + math.sin(now * 1.5) * 4 + hit * 26
		one.halo.Size = UDim2.fromScale(1.16 + hit * 0.32, 0.62 + hit * 0.17)
	end
end)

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
	local function strike()
		if Hud.act.Swing then
			Hud.act.Swing()
		end
	end
	local fist = Hud.glove({ Name = "Glove", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(190, 176), Parent = root }, strike)
	Hud.press(fist, K.ButtonR2, K.Z, strike)
	Kit.hint(fist, "train", K.ButtonR2, { Position = UDim2.fromScale(0.06, 0.2), Size = 48 })

	-- One short line above your glove, only when there is something to explain. The arrows on the ground do the rest.
	local goal = Kit.text("", 21, { Name = "Goal", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -184), Size = UDim2.fromOffset(700, 30), Parent = root }, 3.5)
	local function nextGoal(data)
		local power = player:GetAttribute("Power") or 0
		local punches = data.stats.punches
		if workspace:GetAttribute("Closed") then
			return `Night: x2 training! Opens in {math.max(0, math.ceil((workspace:GetAttribute("OpensAt") or 0) - workspace:GetServerTimeNow()))}s`, "Train"
		elseif punches < 1 then
			return "Follow the arrows into the PUNCH ZONE!", "Box"
		elseif power < 40 then
			return `Step up to your punching bag: {Format.number(power)} / 40 power`, "Train"
		elseif punches < 3 then
			return `Catch more animals: {punches} / 3`, "Box"
		elseif Config.Zones[Rules.zones(power) + 1] then
			return "", "Train"
		end
		return "", "Box"
	end

	-- Money
	local stats = make("Frame", { Name = "Stats", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -10), Size = UDim2.fromOffset(420, 150), BackgroundTransparency = 1, Parent = root }, { Kit.list(4, false, Enum.HorizontalAlignment.Left), make("UIScale", {}) })
	stats.UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	local crystalRow, crystals = statRow("crystal", rgb(200, 120, 255), 1, stats)
	local cashRow, cash = statRow("cash", rgb(90, 255, 40), 2, stats)
	local powerRow, power = statRow("power", rgb(255, 176, 30), 3, stats)
	-- Luck and settings sit beside your power.
	local luck = make("TextButton", { Name = "Luck", Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(196, 2), Size = UDim2.fromOffset(150, 42), BackgroundTransparency = 1, Parent = powerRow })
	Kit.icon("luck", { Size = UDim2.fromOffset(40, 40), Parent = luck })
	local luckText = Kit.text("x1", 26, { Italic = true, Position = UDim2.fromOffset(44, 0), Size = UDim2.new(1, -44, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(120, 255, 90), Parent = luck }, 3.5)
	luck.Activated:Connect(function()
		open.Odds()
	end)
	Hud.press(luck, K.ButtonR3, K.L, open.Odds)
	local gear = make("TextButton", { Name = "Gear", Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(346, 1), Size = UDim2.fromOffset(44, 44), BackgroundTransparency = 1, Parent = powerRow })
	Kit.icon("settings", { Size = UDim2.fromScale(1, 1), Parent = gear })
	gear.Activated:Connect(function()
		open.Settings()
	end)
	Hud.press(gear, K.ButtonSelect, K.K, open.Settings)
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

	-- What is going on right now, as a line over your money
	local event = make("Frame", { Name = "Event", LayoutOrder = 0, Size = UDim2.fromOffset(420, 44), BackgroundTransparency = 1, Visible = false, Parent = stats })
	local eventName = Kit.text("", 21, { Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, Parent = event }, 3)
	local eventTime = Kit.text("", 15, { Position = UDim2.fromOffset(0, 23), Size = UDim2.new(1, 0, 0, 19), TextXAlignment = Enum.TextXAlignment.Left, Parent = event }, 2.5)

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
		fist.Size = if compact then UDim2.fromOffset(148, 137) else UDim2.fromOffset(190, 176)
		goal.Position = UDim2.new(0.5, 0, 1, if compact then -146 else -184)
		boosts.Position = if compact then UDim2.new(1, -100, 0, 158) else UDim2.new(1, -14, 1, -190)
	end)

	toasts = make("Frame", { Name = "Toasts", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -218), Size = UDim2.fromOffset(700, 130), BackgroundTransparency = 1, ZIndex = 20, Parent = gui }, { Kit.list(4) })
	toasts.UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	banner = make("Frame", { Name = "Banner", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 20, 1, 260), Size = UDim2.fromOffset(620, 136), BackgroundColor3 = C.White, ZIndex = 21, Parent = gui }, { Kit.corner(12), Kit.stroke(5), Kit.gradient(rgb(120, 220, 255), rgb(230, 130, 255), 0), make("UIScale", { Scale = 0.72 }) })
	Kit.studs(banner, 30, 0.85)
	Kit.icon("luck", { Name = "Clover", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(140, 140), Rotation = -14, ZIndex = 22, Parent = banner })
	for i, item in { { "Top", 25, 8 }, { "Middle", 24, 42 }, { "Bottom", 38, 78 } } do
		Kit.text("", item[2], { Name = item[1], Position = UDim2.fromOffset(60, item[3]), Size = UDim2.new(1, -80, 0, item[2] + 10), ZIndex = 22, Parent = banner }, if i == 3 then 4 else 3)
	end
	Kit.text("", 24, { Name = "Tag", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 24, 0, 2), Size = UDim2.fromOffset(330, 30), Rotation = 7, ZIndex = 23, Parent = banner }, 3)

	-- Good news slides out beside the menu once, shows what you can get, and tucks itself away again.
	local offered = {}
	local function offer(slot, draw, title, words, color, act)
		task.spawn(function()
			while Hud.quiet() or not left.Visible do
				task.wait(0.3)
			end
			local old = root:FindFirstChild("Offer" .. slot)
			if old then
				old:Destroy()
			end
			local y = if Kit.compact then 0.27 else 0.44
			local rest, away = UDim2.new(0, 214, y, if slot == 1 then 46 else -50), UDim2.new(0, -420, y, if slot == 1 then 46 else -50)
			local card = make("TextButton", { Name = "Offer" .. slot, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0, 0.5), Position = away, Size = UDim2.fromOffset(math.max(270, 124 + #title * 14), 76), BackgroundColor3 = C.White, ZIndex = 10, Parent = root }, { Kit.corner(14), Kit.stroke(4), Kit.gradient(color:Lerp(C.White, 0.3), color:Lerp(rgb(20, 10, 60), 0.5), 0) })
			local _, spin = Kit.rays(card, C.White, 6, { ZIndex = 10 })
			spin.Position = UDim2.fromOffset(44, 38)
			local picture = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(44, 32), Size = UDim2.fromOffset(104, 104), BackgroundTransparency = 1, ZIndex = 12, Parent = card })
			draw(picture)
			Kit.text(title, 20, { Position = UDim2.fromOffset(98, 12), Size = UDim2.new(1, -106, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = card }, 3.5)
			Kit.text(words, 16, { Position = UDim2.fromOffset(98, 41), Size = UDim2.new(1, -106, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(255, 240, 130), ZIndex = 12, Parent = card }, 2.5)
			local gone = false
			local function leave()
				if not gone then
					gone = true
					Kit.tween(card, 0.35, { Position = away }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
					task.delay(0.4, card.Destroy, card)
				end
			end
			card.Activated:Connect(function()
				leave()
				act()
			end)
			Kit.tween(card, 0.5, { Position = rest }, Enum.EasingStyle.Back)
			Sound.play("shine", 1.1, 0.5)
			local began = os.clock()
			while os.clock() - began < 6 and not gone and card.Parent do
				local now = os.clock() - began
				spin.Rotation = now * 24
				picture.Rotation = math.sin(now * 4) * 8
				picture.Position = UDim2.fromOffset(44, 32 - math.abs(math.sin(now * 3.2)) * 7)
				task.wait()
			end
			leave()
		end)
	end
	State.onChange(function(data)
		crystals.Text = Format.number(data.crystals)
		-- New players start with a clean screen. The rest turns up when it's useful.
		local known = data.stats.punches >= 3 or data.rebirths > 0
		crystalRow.Visible = data.crystals > 0
		luck.Visible = known
		tiles.Index.root.Visible = known
		tiles.Potions.root.Visible = data.crystals > 0
		tiles.Rebirth.root.Visible = data.rebirths > 0 or data.gloves >= 4 or data.cash >= Rules.rebirthCost(0) * 0.1
		tiles.Rewards.ready(if data.giftAt <= State.time() or data.daily.day < State.time() // 86400 then "FREE" else nil)
		local nextGlove = Config.Gloves[data.gloves + 1]
		local canGlove, canRebirth = nextGlove ~= nil and data.cash >= nextGlove.cost, data.cash >= Rules.rebirthCost(data.rebirths)
		tiles.Gloves.ready(if canGlove then "NEW" else nil)
		tiles.Rebirth.ready(if canRebirth then "READY" else nil)
		if canGlove and offered.glove ~= data.gloves then
			offered.glove = data.gloves
			offer(1, function(parent)
				local art = Art["glove" .. data.gloves + 1]
				if art then
					make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = art, ScaleType = Enum.ScaleType.Fit, ZIndex = 12, Parent = parent })
				else
					Kit.viewport(Gloves.build(data.gloves + 1), { ZIndex = 12, Parent = parent }, 212, 12)
				end
			end, string.upper(nextGlove.name), "You can afford these!", nextGlove.trim, open.Gloves)
		end
		if canRebirth and offered.rebirth ~= data.rebirths then
			offered.rebirth = data.rebirths
			offer(2, function(parent)
				Kit.icon("rebirth", { Size = UDim2.fromScale(1, 1), ZIndex = 12, Parent = parent })
			end, "REBIRTH", `+{Config.Rebirth.Income * 100}% cash forever`, rgb(255, 200, 40), open.Rebirth)
		end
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
				luckText.Text = `x{Format.commas(Rules.luck(data, State.time(), (if current then current.luck else 1) * shared))}`
				if current then
					eventName.Text, eventName.TextColor3 = current.name, current.color
					eventTime.Text = `{current.text}  {Format.time((workspace:GetAttribute("EventEnds") or now) - now)}`
				elseif workspace:GetAttribute("RaidOpen") then
					eventName.Text, eventName.TextColor3 = "FROST CAVERN OPEN", C.Cyan
					eventTime.Text = `Walk into the portal  {Format.time((workspace:GetAttribute("RaidEnds") or now) - now)}`
				else
					eventName.Text, eventTime.Text = "", ""
				end
				event.Visible = eventName.Text ~= ""
				local training = player:GetAttribute("Training") == true
				local words, what = nextGoal(data)
				goal.Text = words
				goal.Visible, fist.Visible = not training, not player:GetAttribute("Raiding")
				left.Visible, right.Visible = not training, not training -- at the bag it is just you and your glove
				Hud.goal = what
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
	if held(Hud.toast, words, tone) then
		return
	end
	local label = Kit.text(words, 23, { TextColor3 = TONES[tone or "info"] or C.White, ZIndex = 20, Parent = toasts }, 3)
	local scale = make("UIScale", { Scale = 0.6, Parent = label })
	Kit.tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	if tone == "bad" then
		Sound.play("error", 1, 0.35)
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
-- The card that slides up over your glove for rare catches and server events.
function Hud.banner(top: string, middle: string, bottom: string, color: Color3?, tag: string?)
	if held(Hud.banner, top, middle, bottom, color, tag) then
		return
	end
	serial += 1
	local mine = serial
	banner.Top.Text, banner.Middle.Text, banner.Bottom.Text, banner.Tag.Text = top, middle, bottom, tag or ""
	banner.Middle.TextColor3, banner.Tag.TextColor3 = color or C.White, color or C.White
	Kit.tween(banner, 0.45, { Position = UDim2.new(0.5, 20, 1, -190) }, Enum.EasingStyle.Back)
	Sound.chime(4, 1)
	task.spawn(function()
		local started = os.clock()
		while os.clock() - started < 4.5 and serial == mine do
			local h = (os.clock() - started) * 0.12
			banner.UIGradient.Color = ColorSequence.new(Color3.fromHSV((0.5 + h) % 1, 0.45, 1), Color3.fromHSV((0.8 + h) % 1, 0.45, 1))
			banner.Clover.Rotation = -14 + math.sin(os.clock() * 4) * 6
			task.wait(0.03)
		end
		if serial == mine then
			Kit.tween(banner, 0.35, { Position = UDim2.new(0.5, 20, 1, 260) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		end
	end)
end

-- Large words that pop in the middle: upgrades, new zones, rebirths.
function Hud.pop(words: string, small: string?, color: Color3?)
	if held(Hud.pop, words, small, color) then
		return
	end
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
