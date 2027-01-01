--!nonstrict
-- What's always on screen: menu tiles, money, boosts, banners and toasts.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Rules = require(Shared.Rules)
local Net = require(Shared.Net)
local Gloves = require(Shared.Gloves)
local ModelLibrary = require(Shared.ModelLibrary)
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

local punches, jab = {}, -10
function Hud.jab()
	jab = os.clock()
end
local function picture(parent, name, model)
	if Art[name] then
		return make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = Art[name], ScaleType = Enum.ScaleType.Fit, ZIndex = 3, Parent = parent })
	end
	return Kit.viewport(model(), { ZIndex = 3, Parent = parent }, 212, 12)
end
local function tapped(button, fn)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			fn()
		end
	end)
end
-- Shows the glove you are wearing inside `hand`, and swaps it when you change.
local function wearing(hand, after)
	local worn
	State.onChange(function(data)
		if data.glove == worn then
			return
		end
		worn = data.glove
		for _, old in hand:GetChildren() do
			if not old:IsA("UIScale") then
				old:Destroy()
			end
		end
		picture(hand, "glove" .. worn, function()
			return (Gloves.build(worn))
		end)
		hand.UIScale.Scale = 0.3
		Kit.tween(hand.UIScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
		if after then
			after(Config.Gloves[worn])
		end
	end)
end

-- A small see-through square in the bar at the bottom.
function Hud.slot(name, number, class, parent)
	local slot = make(class, { Name = name, LayoutOrder = number, Size = UDim2.fromOffset(60, 60), BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 0.5, Parent = parent }, { Kit.corner(7), make("UIStroke", { Thickness = 2, Color = rgb(0, 0, 0), Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) })
	if class == "TextButton" then
		slot.Text, slot.AutoButtonColor = "", false
	end
	local hand = make("Frame", { Name = "Item", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.82, 0.82), BackgroundTransparency = 1, ZIndex = 3, Parent = slot }, { make("UIScale", {}) })
	Kit.text(tostring(number), 13, { Name = "Number", Position = UDim2.fromOffset(6, 2), Size = UDim2.fromOffset(16, 16), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = slot }, 1.5)
	return slot, hand
end

-- The big round red button you punch with in the zone.
function Hud.punchButton(props, strike)
	props.Text, props.AutoButtonColor, props.BackgroundTransparency = "", false, 1
	local button = make("TextButton", props)
	local face = make("Frame", { Name = "Face", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = button }, { make("UIScale", {}) })
	if Art.punch then
		make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = Art.punch, ScaleType = Enum.ScaleType.Fit, Parent = face })
	else
		make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Red, Parent = face }, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Kit.stroke(6, rgb(90, 8, 16)) })
	end
	local hand = make("Frame", { Name = "Hand", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 3, Parent = face }, { make("UIScale", {}) })
	Kit.text("PUNCH", 26, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.77), Size = UDim2.fromScale(0.9, 0.16), ZIndex = 4, Parent = face }, 3.5)
	wearing(hand)
	tapped(button, function()
		Hud.jab()
		strike()
	end)
	table.insert(punches, { hand = hand, scale = face.UIScale, big = true })
	return button
end
game:GetService("RunService").RenderStepped:Connect(function()
	local hit = math.sin(math.clamp((os.clock() - jab) / 0.24, 0, 1) * math.pi)
	for _, one in punches do
		one.hand.Rotation = hit * 24
		one.scale.Scale = 1 + hit * (if one.big then -0.1 else 0.12)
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
	-- The bar: your glove, then the best animal you own.
	local bar = make("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(126, 60), BackgroundTransparency = 1, Parent = root }, { Kit.list(6, true, Enum.HorizontalAlignment.Center), make("UIScale", {}) })
	local fist, hand = Hud.slot("Glove", 1, "TextButton", bar)
	wearing(hand)
	table.insert(punches, { hand = hand, scale = make("UIScale", { Parent = fist }) })
	tapped(fist, function()
		Hud.jab()
		strike()
	end)
	local second, pet = Hud.slot("Best", 2, "Frame", bar)
	local shownPet
	State.onChange(function(data)
		local best, most = nil, -1
		for _, owned in data.animals do
			local worth = Rules.income(data, owned)
			if worth > most then
				best, most = owned.a, worth
			end
		end
		second.Visible = best ~= nil
		if best ~= shownPet then
			shownPet = best
			for _, old in pet:GetChildren() do
				if not old:IsA("UIScale") then
					old:Destroy()
				end
			end
			if best then
				picture(pet, "pet_" .. best, function()
					return ModelLibrary.build(best)
				end)
			end
		end
	end)
	Hud.press(fist, K.ButtonR2, K.Z, strike)
	Kit.hint(fist, "train", K.ButtonR2, { Position = UDim2.fromOffset(4, 4), Size = 34 })

	-- One short line above your glove, only when there is something to explain. The arrows on the ground do the rest.
	local goal = Kit.text("", 21, { Name = "Goal", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -76), Size = UDim2.fromOffset(700, 30), Parent = root }, 3.5)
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
		bar.UIScale.Scale = if compact then 0.9 else 1
		boosts.Position = if compact then UDim2.new(1, -100, 0, 158) else UDim2.new(1, -14, 1, -190)
	end)

	toasts = make("Frame", { Name = "Toasts", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -218), Size = UDim2.fromOffset(700, 130), BackgroundTransparency = 1, ZIndex = 20, Parent = gui }, { Kit.list(4) })
	toasts.UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	banner = make("Frame", { Name = "Banner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 30, 0, -190), Size = UDim2.fromOffset(620, 136), BackgroundColor3 = C.White, ZIndex = 21, Parent = gui }, { Kit.corner(20), Kit.stroke(5), Kit.gradient(rgb(120, 220, 255), rgb(230, 130, 255), 0), make("UIScale", { Scale = 0.86 }) })
	Kit.studs(banner, 30, 0.85)
	Kit.icon("luck", { Name = "Clover", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.02, 0.5), Size = UDim2.fromOffset(176, 176), Rotation = -14, ZIndex = 22, Parent = banner })
	Kit.onLayout(function(compact)
		banner.UIScale.Scale = if compact then 0.66 else 0.86
	end)
	for i, item in { { "Top", 25, 8 }, { "Middle", 24, 42 }, { "Bottom", 38, 78 } } do
		Kit.text("", item[2], { Name = item[1], Position = UDim2.fromOffset(60, item[3]), Size = UDim2.new(1, -80, 0, item[2] + 10), ZIndex = 22, Parent = banner }, if i == 3 then 4 else 3)
	end
	Kit.text("", 24, { Name = "Tag", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 24, 0, 2), Size = UDim2.fromOffset(330, 30), Rotation = 7, ZIndex = 23, Parent = banner }, 3)

	-- Something new is in reach: a pack pop-up shows it once, with what it does and a button to get it.
	local offered, waiting = {}, 0
	local function offer(slot, title, color, draw, pills, stats2, words, act)
		waiting += 1
		local turn = waiting
		task.spawn(function()
			local function busy()
				return Hud.quiet() or not left.Visible or not root.Visible or Kit.anyOpen() or root:FindFirstChild("Offer1") or root:FindFirstChild("Offer2")
			end
			task.wait(0.4 * turn)
			while busy() do
				task.wait(0.3)
			end
			waiting -= 1
			local card = make("Frame", { Name = "Offer" .. slot, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -24), Size = UDim2.fromOffset(470, 318), BackgroundColor3 = C.Slate, Active = true, ZIndex = 30, Parent = root }, { Kit.stroke(5) })
			Kit.studs(card, 34, 0.93)
			local scale = make("UIScale", { Scale = 0.2, Parent = card })
			-- Title bar, wider than the body it sits on
			local head = make("Frame", { Name = "Head", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -38), Size = UDim2.new(1, 44, 0, 72), BackgroundColor3 = C.White, ZIndex = 31, Parent = card }, { Kit.stroke(4), Kit.gradient(color:Lerp(C.White, 0.28), color:Lerp(C.Ink, 0.12)) })
			Kit.studs(head, 26, 0.85)
			make("Frame", { Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 3), BackgroundTransparency = 1, ZIndex = 31, Parent = head }, { Kit.stroke(2.5, color:Lerp(C.White, 0.6)) })
			Kit.icon(if slot == 1 then "glove" else "rebirth", { Position = UDim2.fromOffset(-8, -16), Size = UDim2.fromOffset(100, 100), Rotation = -10, ZIndex = 33, Parent = head })
			Kit.text(title, 40, { Position = UDim2.fromOffset(98, 0), Size = UDim2.new(1, -170, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = head }, 5.5)
			local gone = false
			local function leave()
				if not gone then
					gone = true
					Kit.tween(scale, 0.2, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
					task.delay(0.22, card.Destroy, card)
				end
			end
			local x = Kit.button("X", C.Red, UDim2.fromOffset(54, 54), leave, 30)
			x.root.Name, x.root.AnchorPoint, x.root.Position, x.root.ZIndex, x.root.Parent = "Close", Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, 0), 33, head
			x.label.ZIndex = 34
			-- Pills
			local row = make("Frame", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, ZIndex = 31, Parent = card }, { Kit.list(12, true, Enum.HorizontalAlignment.Center) })
			for i, pill in ipairs(pills) do
				local chip = make("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(46 + #pill[1] * 12, 32), BackgroundColor3 = pill[2], ZIndex = 31, Parent = row }, { Kit.corner(16), Kit.stroke(3) })
				Kit.text(pill[1], 18, { Size = UDim2.fromScale(1, 1), ZIndex = 32, Parent = chip }, 3)
			end
			-- What you get
			local function slab(at, wide, tint)
				local frame = make("Frame", { Position = UDim2.fromOffset(at, 92), Size = UDim2.fromOffset(wide, 136), BackgroundColor3 = C.White, ClipsDescendants = false, ZIndex = 31, Parent = card }, { Kit.corner(8), Kit.stroke(3.5, tint:Lerp(C.White, 0.65)), Kit.gradient(tint:Lerp(C.White, 0.12), tint:Lerp(C.Ink, 0.3)) })
				Kit.studs(frame, 24, 0.88)
				return frame
			end
			local prize = slab(20, 178, rgb(150, 70, 255))
			local _, spin = Kit.rays(prize, C.White, 7, { ZIndex = 31 })
			local picture = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -8), Size = UDim2.fromOffset(150, 150), BackgroundTransparency = 1, ZIndex = 32, Parent = prize })
			draw(picture)
			Kit.text(pills.name or "", 17, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.new(1, 20, 0, 24), ZIndex = 33, Parent = prize }, 3)
			for i, item in stats2 do
				local one = slab(210 + (i - 1) * 124, 114, item[4])
				Kit.icon(item[1], { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(74, 74), ZIndex = 32, Parent = one })
				Kit.text(item[2], 27, { Position = UDim2.fromOffset(-10, 74), Size = UDim2.new(1, 20, 0, 32), ZIndex = 32, Parent = one }, 4)
				Kit.text(item[3], 13, { Position = UDim2.fromOffset(-10, 104), Size = UDim2.new(1, 20, 0, 20), ZIndex = 32, Parent = one }, 2.5)
			end
			local take = Kit.button(words, C.Green, UDim2.fromOffset(306, 62), function()
				leave()
				act()
			end, 30)
			take.root.Name, take.root.AnchorPoint, take.root.Position, take.root.ZIndex, take.root.Parent = "Take", Vector2.new(0.5, 0.5), UDim2.new(0.5, -24, 1, -42), 32, card
			take.label.ZIndex = 34
			make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 8, 1, 8), BackgroundTransparency = 1, ZIndex = 32, Parent = take.root }, { Kit.corner(10), Kit.stroke(4.5, rgb(255, 204, 40)) })
			-- Starburst
			local burst = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -44, 1, -40), Size = UDim2.fromOffset(70, 70), BackgroundTransparency = 1, Rotation = 10, ZIndex = 33, Parent = card })
			for layer, look in { { rgb(255, 210, 60), 82 }, { rgb(240, 36, 48), 70 } } do
				for k = 0, 3 do
					make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(look[2], look[2]), Rotation = k * 22.5, BackgroundColor3 = look[1], ZIndex = 32 + layer, Parent = burst })
				end
			end
			Kit.text("NEW!", 25, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(100, 34), ZIndex = 36, Parent = burst }, 4)
			Kit.tween(scale, 0.32, { Scale = if Kit.compact then 0.86 else 1 }, Enum.EasingStyle.Back)
			Sound.play("shine", 1.1, 0.5)
			local began = os.clock()
			while os.clock() - began < 9 and not gone and card.Parent and not Kit.anyOpen() and left.Visible do
				local now = os.clock() - began
				spin.Rotation = now * 20
				picture.Rotation = math.sin(now * 3) * 7
				burst.Rotation = 10 + math.sin(now * 4) * 6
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
			offer(1, "NEW GLOVES!", rgb(255, 140, 30), function(parent)
				local art = Art["glove" .. data.gloves + 1]
				if art then
					make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = art, ScaleType = Enum.ScaleType.Fit, ZIndex = 32, Parent = parent })
				else
					Kit.viewport(Gloves.build(data.gloves + 1), { ZIndex = 32, Parent = parent }, 212, 12)
				end
			end, { { "JUST UNLOCKED", C.Red }, { "YOURS FOREVER", C.SlateDark }, name = string.upper(nextGlove.name) }, {
				{ "power", `+{Format.number(nextGlove.power)}`, "POWER A HIT", rgb(255, 130, 30) },
				{ "luck", `x{nextGlove.luck}`, "LUCK", rgb(40, 180, 70) },
			}, `GET FOR {Format.cash(nextGlove.cost)}`, function()
				Net.fire("Buy", "glove")
			end)
		end
		if canRebirth and offered.rebirth ~= data.rebirths then
			offered.rebirth = data.rebirths
			offer(2, "REBIRTH!", rgb(255, 196, 30), function(parent)
				Kit.icon("rebirth", { Size = UDim2.fromScale(1, 1), ZIndex = 32, Parent = parent })
			end, { { "READY NOW", C.Red }, { `REBIRTH {data.rebirths + 1}`, C.SlateDark }, name = "START STRONGER" }, {
				{ "cash", `+{Config.Rebirth.Income * 100}%`, "CASH FOREVER", rgb(40, 180, 70) },
				{ "luck", `+{Config.Rebirth.Luck * 100}%`, "LUCK FOREVER", rgb(60, 130, 255) },
			}, "SHOW ME", open.Rebirth)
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
				goal.Visible, bar.Visible = not training and not root:FindFirstChild("Offer1") and not root:FindFirstChild("Offer2"), not player:GetAttribute("Raiding")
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
	local label = Kit.fun(words, 25, { TextColor3 = TONES[tone or "info"] or C.White, ZIndex = 20, Parent = toasts }, 3)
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
-- The pastel card that drops in for a rare catch and leaves again.
function Hud.banner(top: string, middle: string, bottom: string, color: Color3?, tag: string?)
	if held(Hud.banner, top, middle, bottom, color, tag) then
		return
	end
	serial += 1
	local mine = serial
	banner.Top.Text, banner.Middle.Text, banner.Bottom.Text, banner.Tag.Text = top, middle, bottom, tag or ""
	banner.Middle.TextColor3, banner.Tag.TextColor3 = color or C.White, color or C.White
	Kit.tween(banner, 0.45, { Position = UDim2.new(0.5, 30, 0, 36) }, Enum.EasingStyle.Back)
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
			Kit.tween(banner, 0.35, { Position = UDim2.new(0.5, 30, 0, -190) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		end
	end)
end

-- Server news: no box, just big words in colour with a round badge beside them. "BLIZZARD RUSH started!"
function Hud.announce(icon: string, name: string, rest: string, words: string, color: Color3?)
	if held(Hud.announce, icon, name, rest, words, color) then
		return
	end
	local old = root.Parent:FindFirstChild("News")
	if old then
		old:Destroy()
	end
	local tint = color or C.Gold
	local holder = make("Frame", { Name = "News", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.25), Size = UDim2.fromOffset(820, 100), BackgroundTransparency = 1, ZIndex = 25, Parent = root.Parent })
	local scale = make("UIScale", { Scale = 0.3, Parent = holder })
	local line = make("Frame", { Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, ZIndex = 25, Parent = holder }, { Kit.list(10, true, Enum.HorizontalAlignment.Center) })
	local badge = make("Frame", { LayoutOrder = 1, Size = UDim2.fromOffset(50, 50), BackgroundColor3 = tint:Lerp(C.Ink, 0.55), ZIndex = 25, Parent = line }, { Kit.corner(25), Kit.stroke(4, tint) })
	Kit.icon(icon, { Position = UDim2.fromScale(0.12, 0.12), Size = UDim2.fromScale(0.76, 0.76), ZIndex = 26, Parent = badge })
	Kit.text(name, 36, { LayoutOrder = 2, Size = UDim2.fromOffset(10, 50), AutomaticSize = Enum.AutomaticSize.X, TextColor3 = tint, ZIndex = 25, Parent = line }, 5)
	Kit.text(rest, 36, { LayoutOrder = 3, Size = UDim2.fromOffset(10, 50), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 25, Parent = line }, 5)
	Kit.text(words, 27, { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 36), ZIndex = 25, Parent = holder }, 4)
	Kit.tween(scale, 0.35, { Scale = if Kit.compact then 0.78 else 1 }, Enum.EasingStyle.Back)
	Sound.chime(4, 1)
	task.delay(3.6, function()
		Kit.tween(scale, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.wait(0.3)
		holder:Destroy()
	end)
end

-- Large words that pop in the middle: upgrades, new zones, rebirths.
function Hud.pop(words: string, small: string?, color: Color3?)
	if held(Hud.pop, words, small, color) then
		return
	end
	local holder = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(900, 120), BackgroundTransparency = 1, ZIndex = 25, Parent = root.Parent })
	local scale = make("UIScale", { Scale = 0.2, Parent = holder })
	local big = Kit.fun(words, 62, { Size = UDim2.new(1, 0, 0, 66), TextColor3 = color or C.Gold, Rotation = -2, ZIndex = 25, Parent = holder }, 6)
	local sub = Kit.fun(small or "", 29, { Position = UDim2.fromOffset(0, 68), ZIndex = 25, Parent = holder }, 3.5)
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
