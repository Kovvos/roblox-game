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
local Animals = require(Shared.Animals)
local Art = require(Shared.Art)
local StoreIds = require(Shared.StoreIds)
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
local root, toasts

-- How wide a number in the corner is, so what follows sits right behind it.
local function wide(label)
	local guess = 0
	for letter in string.gmatch(label.Text, ".") do
		guess += if string.find(letter, "[,.]") then 8 elseif string.find(letter, "[M%a]") then 23 elseif letter == "1" then 13 else 18
	end
	guess = guess * label.TextSize / 30 + 4
	-- The real width as drawn on this screen, brought back to the size before scaling.
	local real, scale = label.TextBounds.X, label.AbsoluteSize.Y / label.Size.Y.Offset
	return if real > 4 and scale > 0.1 then math.clamp(real / scale + 4, guess * 0.75, guess * 1.1) else guess
end

local function statRow(icon, color, order, parent, size)
	local row = make("Frame", { Name = icon, LayoutOrder = order, Size = UDim2.fromOffset(420, 38), BackgroundTransparency = 1, Parent = parent })
	Kit.icon(icon, { Size = UDim2.fromOffset(38, 38), Parent = row })
	local value = Kit.text("0", size, { Italic = true, Position = UDim2.fromOffset(44, 0), Size = UDim2.fromOffset(120, 37), AutomaticSize = Enum.AutomaticSize.X, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color, Parent = row }, 4)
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

game:GetService("RunService").RenderStepped:Connect(function()
	local hit = math.sin(math.clamp((os.clock() - jab) / 0.24, 0, 1) * math.pi)
	for _, one in punches do
		one.Rotation = hit * 24
	end
end)

function Hud.build(gui, open)
	root = make("Frame", { Name = "Hud", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	Hud.root = root
	local tiles = {}
	local function column(name, side, list)
		local home = make("Frame", { Name = name, AnchorPoint = Vector2.new(side, 0.5), Position = UDim2.new(side, if side == 0 then 20 else -20, 0.46, 0), Size = UDim2.fromOffset(72, 142), BackgroundTransparency = 1, Parent = root }, { Kit.list(14), make("UIScale", {}) })
		for i, item in list do
			local tile = Kit.tile(item[1], item[2], item[3], 62, function()
				open[item[2]]()
			end)
			tile.root.LayoutOrder, tile.root.Parent = i, home
			Hud.press(tile.root, item[4], item[5], open[item[2]])
			tiles[item[2]] = tile
		end
		return home
	end
	local left = column("Left", 0, { { "shop", "Shop", rgb(120, 236, 30), K.DPadLeft, K.B }, { "index", "Index", rgb(20, 190, 255), K.DPadDown, K.N } })
	local right = column("Right", 1, { { "paw", "Animals", rgb(255, 96, 160), K.DPadRight, K.F } })
	-- Everything else is a small round button beside Roblox's own, so nothing takes up room in the game.
	local top = make("ScreenGui", { Name = "Top", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets, ClipToDeviceSafeArea = false, DisplayOrder = 2, Parent = player:WaitForChild("PlayerGui") })
	local strip = make("Frame", { Name = "Strip", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Parent = top })
	local rounds = make("Frame", { Name = "Buttons", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0, 29), Size = UDim2.fromOffset(240, 44), BackgroundTransparency = 1, Parent = strip }, { Kit.list(9, true, Enum.HorizontalAlignment.Left), make("UIScale", {}) })
	for i, item in { { "glove", "Gloves", K.ButtonY, K.G }, { "gift", "Rewards", K.DPadUp, K.H }, { "rebirth", "Rebirth", K.ButtonB, K.R }, { "potion", "Potions", K.ButtonL3, K.P } } do
		local one = Kit.round(item[1], item[2], 44, function()
			open[item[2]]()
		end)
		one.root.LayoutOrder, one.root.Parent = i, rounds
		Hud.press(one.root, item[3], item[4], open[item[2]])
		one.root.Hint.Position, one.root.Hint.Size = UDim2.new(1, -6, 1, -2), UDim2.fromOffset(26, 26)
		tiles[item[2]] = one
	end
	local cog = Kit.round("gear", "Gear", 44, function()
		open.Settings()
	end)
	cog.root.AnchorPoint, cog.root.Position, cog.root.Parent = Vector2.new(1, 0.5), UDim2.new(1, -10, 0, 29), strip
	Hud.press(cog.root, K.ButtonSelect, K.K, open.Settings)
	cog.root.Hint.Position, cog.root.Hint.Size = UDim2.new(0, -18, 0.5, 0), UDim2.fromOffset(30, 30)
	-- It follows the height of Roblox's bar, and leaves with the rest of the screen.
	local function settle()
		local tall = top.AbsoluteSize.Y
		local middle = if tall > 20 and tall < 90 then tall / 2 else 29
		rounds.Position, cog.root.Position = UDim2.new(0, 10, 0, middle), UDim2.new(1, -10, 0, middle)
		rounds.UIScale.Scale = if middle < 24 then 0.78 else 1
	end
	top:GetPropertyChangedSignal("AbsoluteSize"):Connect(settle)
	settle()
	local function follow()
		top.Enabled = gui.Visible and root.Visible and left.Visible
	end
	gui:GetPropertyChangedSignal("Visible"):Connect(follow)
	root:GetPropertyChangedSignal("Visible"):Connect(follow)
	left:GetPropertyChangedSignal("Visible"):Connect(follow)
	follow()
	local function strike()
		if Hud.act.Swing then
			Hud.act.Swing()
		end
	end
	-- The bar: your gloves, then your three best animals. The bumpers, 1 to 4 or a tap switch between them.
	local bar = make("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(264, 60), BackgroundTransparency = 1, Parent = root }, { Kit.list(6, true, Enum.HorizontalAlignment.Center), make("UIScale", {}) })
	local slots, picked = {}, 1
	local title = Kit.text("", 20, { Name = "Picked", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -104), Size = UDim2.fromOffset(500, 26), TextTransparency = 1, Parent = root }, 3)
	title.UIStroke.Transparency = 1
	local said = 0
	local function paint()
		for i, slot in slots do
			local on = i == picked
			slot.root.UIStroke.Color, slot.root.UIStroke.Transparency, slot.root.UIStroke.Thickness = if on then C.White else rgb(0, 0, 0), if on then 0 else 0.45, if on then 3.5 else 2
			slot.root.BackgroundTransparency = if on then 0.25 else 0.5
			Kit.tween(slot.scale, 0.14, { Scale = if on then 1.1 else 1 }, Enum.EasingStyle.Back)
		end
		if Hud.point then
			Hud.point()
		end
	end
	-- quiet: put the gloves back on without a word, because something needs your hands.
	function Hud.pick(i: number, quiet: boolean?)
		local slot = slots[i]
		if not slot or not slot.root.Visible or (quiet and picked == i) then
			return
		end
		local again = picked == i
		picked = i
		paint()
		if not again then
			Net.fire("Hold", slot.uid or "")
		end
		if quiet then
			return
		end
		if again and i > 1 and Hud.act.Show then
			return Hud.act.Show()
		end
		Sound.play("zip", 1.1, 0.35)
		title.Text, title.TextColor3 = slot.name or "", slot.color or C.White
		title.TextTransparency, title.UIStroke.Transparency = 0, 0
		said += 1
		local mine = said
		task.delay(1.1, function()
			if mine == said then
				Kit.fade(title, 0.3, 1)
			end
		end)
	end
	-- Puts one particular animal in your hands, if it is in the bar.
	function Hud.grab(uid: string): boolean
		for i = 2, 4 do
			if slots[i].uid == uid and slots[i].root.Visible then
				if picked ~= i then
					Hud.pick(i)
				end
				return true
			end
		end
		return false
	end
	local function turn(by)
		local i = picked
		repeat
			i = (i - 1 + by) % #slots + 1
		until slots[i].root.Visible
		if i ~= picked then
			Hud.pick(i)
		end
	end
	local fist, hand = Hud.slot("Glove", 1, "TextButton", bar)
	slots[1] = { root = fist, scale = make("UIScale", { Parent = fist }) }
	wearing(hand, function(glove)
		slots[1].name, slots[1].color = glove.name, if glove.main.R + glove.main.G + glove.main.B < 1.3 then glove.trim else glove.main
	end)
	table.insert(punches, hand)
	tapped(fist, function()
		if picked ~= 1 then
			return Hud.pick(1)
		end
		Hud.jab()
		strike()
	end)
	for i = 2, 4 do
		local slot, pet = Hud.slot(({ "Best", "Second", "Third" })[i - 1], i, "TextButton", bar)
		slot.Visible = false
		slots[i] = { root = slot, pet = pet, scale = make("UIScale", { Parent = slot }), fresh = Kit.text("NEW!", 15, { Name = "Fresh", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -7), Size = UDim2.fromOffset(60, 20), Rotation = -6, TextColor3 = C.Gold, Visible = false, ZIndex = 6, Parent = slot }, 3) }
		tapped(slot, function()
			Hud.pick(i)
		end)
	end
	paint()
	State.onChange(function(data)
		local list = {}
		for _, owned in data.animals do
			table.insert(list, { owned = owned, worth = Rules.income(data, owned) })
		end
		table.sort(list, function(a, b)
			if a.owned.u == State.carry or b.owned.u == State.carry then -- the fresh catch always comes right after the gloves
				return a.owned.u == State.carry
			end
			return if a.worth == b.worth then a.owned.u < b.owned.u else a.worth > b.worth
		end)
		for i = 2, 4 do
			local slot, item = slots[i], list[i - 1]
			slot.root.Visible = item ~= nil and not player:GetAttribute("Training")
			local owned = item and item.owned
			local uid = owned and owned.u
			slot.fresh.Visible = uid ~= nil and uid == State.carry
			if uid ~= slot.uid then
				slot.uid = uid
				if picked == i then -- what you held was sold or overtaken
					Hud.pick(1, true)
				end
				for _, old in slot.pet:GetChildren() do
					if not old:IsA("UIScale") then
						old:Destroy()
					end
				end
				if owned then
					slot.name, slot.color = Rules.title(owned), Config.Rarities[Animals.ById[owned.a].rarity].color
					picture(slot.pet, "pet_" .. owned.a, function()
						return ModelLibrary.build(owned.a)
					end)
				end
			end
		end
	end)
	player:GetAttributeChangedSignal("Training"):Connect(function()
		for i = 2, 4 do -- nothing but your gloves at the bag
			slots[i].root.Visible = slots[i].uid ~= nil and not player:GetAttribute("Training")
		end
	end)
	-- On a controller: the bumpers at both ends of the bar, and the trigger on whatever you hold.
	local ends = {}
	for s, code in { [-1] = K.ButtonL1, [1] = K.ButtonR1 } do
		ends[s] = make("Frame", { Name = if s < 0 then "Left" else "Right", LayoutOrder = if s < 0 then 0 else 9, Size = UDim2.fromOffset(44, 60), BackgroundTransparency = 1, Parent = bar })
		Kit.hint(ends[s], "hub", code, { Position = UDim2.fromScale(0.5, 0.5), Size = 42 })
		Input.bind("hub", code, nil, function()
			turn(s)
		end)
	end
	Input.watch(function(mode)
		ends[-1].Visible, ends[1].Visible = mode == "gamepad", mode == "gamepad"
	end)
	for i, code in { K.One, K.Two, K.Three, K.Four } do
		Input.bind("hub", nil, code, function()
			Hud.pick(i)
		end)
	end
	local function use()
		if picked == 1 then
			strike()
		elseif Hud.act.Show then
			Hud.act.Show()
		end
	end
	local trigger = Kit.hint(fist, "hub", K.ButtonR2)
	Input.bind("hub", K.ButtonR2, K.Z, use)
	function Hud.point() -- the trigger's picture sits on whatever you are holding
		trigger.Parent = slots[picked].root
	end
	Kit.hint(fist, "train", K.ButtonR2, { Position = UDim2.fromOffset(4, 4), Size = 34 })

	-- One short line above your glove, only when there is something to explain. The arrows on the ground do the rest.
	local goal = Kit.text("", 21, { Name = "Goal", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -76), Size = UDim2.fromOffset(700, 30), Parent = root }, 3.5)
	local function nextGoal(data)
		local power = player:GetAttribute("Power") or 0
		local punches = data.stats.punches
		if State.carry then
			return "Walk into your pen to put it down!", "Pen"
		elseif workspace:GetAttribute("Closed") then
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
	local crystalRow, crystals = statRow("crystal", rgb(200, 120, 255), 1, stats, 28)
	local cashRow, cash = statRow("cash", rgb(90, 240, 40), 2, stats, 32)
	local powerRow, power = statRow("arm", rgb(255, 176, 30), 3, stats, 36)
	-- Settings sit beside your power, behind a grey cog.
	local gear = make("TextButton", { Name = "Gear", Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(168, 0), Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1, Parent = powerRow })
	Kit.icon("settings", { Size = UDim2.fromScale(1, 1), Parent = gear })
	gear.Activated:Connect(function()
		open.Settings()
	end)
	-- Double money: a switch that is on for good once you own the pass.
	local doubleRow = make("Frame", { Name = "Double", LayoutOrder = 4, Size = UDim2.fromOffset(260, 30), BackgroundTransparency = 1, Parent = stats })
	local function pass(key)
		local data = State.data
		if data and not data.passes[key] then
			if StoreIds.passes[key] then
				Net.fire("Prompt", "pass", key)
			else
				open.Shop()
			end
		end
	end
	local double = Kit.switch(22, function()
		pass("cash2")
	end)
	double.root.Position, double.root.Parent = UDim2.fromOffset(2, 2), doubleRow
	Kit.text("x2 MONEY", 16, { Position = UDim2.fromOffset(50, 0), Size = UDim2.fromOffset(150, 27), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(130, 235, 70), Parent = doubleRow }, 3)

	-- Top right: your luck, and the pass that multiplies it.
	local deal = make("TextButton", { Name = "Luck", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -22, 0, 10), Size = UDim2.fromOffset(172, 44), BackgroundColor3 = C.White, Parent = root }, { Kit.corner(6), Kit.stroke(2.5), Kit.gradient(rgb(178, 96, 255), rgb(106, 38, 214)), make("UIScale", {}) })
	for i, y in { 0, 1 } do
		make("Frame", { AnchorPoint = Vector2.new(0, y), Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = C.White, Parent = deal }, { Kit.corner(3), Kit.rainbow(0) })
	end
	Kit.icon("luck", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, -4, 0.5, 0), Size = UDim2.fromOffset(66, 66), ZIndex = 3, Parent = deal })
	local dealText = Kit.text("x20 LUCK!", 18, { Position = UDim2.fromOffset(38, 2), Size = UDim2.new(1, -42, 1, -8), TextColor3 = rgb(255, 238, 190), Parent = deal }, 3)
	local price = make("Frame", { Name = "Price", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -4, 1, 2), Size = UDim2.fromOffset(62, 24), BackgroundColor3 = C.White, ZIndex = 4, Parent = deal }, { Kit.corner(12), Kit.stroke(2.5), Kit.gradient(rgb(90, 220, 80), rgb(30, 150, 50)) })
	Kit.text(`R$ {Config.Passes[1].price}`, 14, { Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = price }, 2)
	local details = Kit.button("DETAILS", C.Blue, UDim2.fromOffset(92, 30), open.Odds, 17)
	details.root.Name, details.root.AnchorPoint, details.root.Position, details.root.Parent = "Details", Vector2.new(0.5, 0), UDim2.new(0.5, -4, 1, 18), deal
	deal.Activated:Connect(function()
		if State.data and State.data.passes.luck20 then
			open.Odds()
		else
			pass("luck20")
		end
	end)
	Hud.press(details.root, K.ButtonL2, K.L, open.Odds)

	-- Plays for you: takes you to the lane and punches by itself.
	local auto = Kit.tile("spin", "AUTO", rgb(240, 62, 62), 48, function()
		Hud.act.Auto()
	end)
	auto.root.Name, auto.root.AnchorPoint, auto.root.Position, auto.root.Parent = "Auto", Vector2.new(0.5, 1), UDim2.new(0.5, 196, 1, -6), root
	Hud.press(auto.root, K.ButtonX, K.T, function()
		Hud.act.Auto()
	end)
	local income = Kit.text("", 20, { Name = "Income", Italic = true, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 54, 0, 4), Size = UDim2.fromOffset(200, 24), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(150, 255, 110), Parent = cashRow }, 2.5)
	income.AnchorPoint, income.Rotation = Vector2.new(0, 0.5), -5

	-- Running boosts
	local boosts = make("Frame", { Name = "Boosts", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -6), Size = UDim2.fromOffset(260, 58), BackgroundTransparency = 1, Parent = root }, { Kit.list(10, true, Enum.HorizontalAlignment.Right) })
	local chips = {}
	for i, key in { "luck", "power", "cash" } do
		local chip = make("Frame", { Name = key, LayoutOrder = i, Size = UDim2.fromOffset(50, 58), BackgroundTransparency = 1, Visible = false, Parent = boosts })
		Kit.icon(key, { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(7, 4), Parent = chip })
		Kit.text("x2", 15, { Position = UDim2.fromOffset(16, -4), Size = UDim2.new(1, 0, 0, 20), Parent = chip })
		chips[key] = { chip, Kit.text("", 14, { Position = UDim2.fromOffset(-10, 40), Size = UDim2.new(1, 20, 0, 18), Parent = chip }) }
	end

	-- What is going on right now, as a line over your money
	local event = make("Frame", { Name = "Event", LayoutOrder = 0, Size = UDim2.fromOffset(420, 44), BackgroundTransparency = 1, Visible = false, Parent = stats })
	local eventName = Kit.text("", 21, { Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, Parent = event }, 3)
	local eventTime = Kit.text("", 15, { Position = UDim2.fromOffset(0, 23), Size = UDim2.new(1, 0, 0, 19), TextXAlignment = Enum.TextXAlignment.Left, Parent = event }, 2.5)

	-- Phones: everything a little smaller, and clear of the stick and the jump button.
	local function arrange(compact)
		left.Position = if compact then UDim2.new(0, 16, 0.42, 0) else UDim2.new(0, 20, 0.46, 0)
		right.Position = if compact then UDim2.new(1, -16, 0.42, 0) else UDim2.new(1, -20, 0.46, 0)
		left.UIScale.Scale, right.UIScale.Scale = if compact then 0.84 else 1, if compact then 0.84 else 1
		stats.UIScale.Scale = if compact then 0.82 else 1
		bar.UIScale.Scale = if compact then 0.74 else 0.86
		-- With a mouse or a controller, Roblox keeps its player list in this corner.
		deal.Position = UDim2.new(1, -22, 0, if Input.mode == "touch" then 10 else 210)
		deal.UIScale.Scale = if compact then 0.82 else 1
		if Input.mode ~= "touch" then -- below the luck offer, never under it
			right.Position = UDim2.new(1, -20, 0, 420)
		end
		boosts.Position = if compact then UDim2.new(1, -108, 1, -4) else UDim2.new(1, -12, 1, -6)
	end
	Kit.onLayout(arrange)
	Input.watch(function()
		arrange(Kit.compact)
	end)

	toasts = make("Frame", { Name = "Toasts", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -218), Size = UDim2.fromOffset(700, 130), BackgroundTransparency = 1, ZIndex = 20, Parent = gui }, { Kit.list(4) })
	toasts.UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	-- Something new is in reach: the same card as every other pop-up, with a button on it. They take turns.
	local offered, waiting = {}, 0
	local function offer(slot, spec, act)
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
			local card, finish = Hud.card(spec)
			card.Name, card.Active = "Offer" .. slot, true
			card.Parent = root
			local gone = false
			local function leave()
				if not gone then
					gone = true
					finish()
				end
			end
			local take = Kit.button(spec.button, C.Green, UDim2.fromOffset(270, 62), function()
				leave()
				act()
			end, 31)
			take.root.Name, take.root.AnchorPoint, take.root.Position, take.root.ZIndex, take.root.Parent = "Take", Vector2.new(0.5, 0.5), UDim2.new(0.5, 44, 1, 28), 26, card
			take.label.ZIndex = 27
			make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 8, 1, 8), BackgroundTransparency = 1, ZIndex = 26, Parent = take.root }, { Kit.corner(10), Kit.stroke(4, rgb(255, 214, 50)) })
			local x = Kit.button("X", C.Red, UDim2.fromOffset(54, 54), leave, 30)
			x.root.Name, x.root.AnchorPoint, x.root.Position, x.root.ZIndex, x.root.Parent = "Close", Vector2.new(0.5, 0.5), UDim2.new(1, -4, 0, 6), 26, card
			x.label.ZIndex = 27
			Sound.play("shine", 1.1, 0.5)
			local began = os.clock()
			while os.clock() - began < 7 and not gone and card.Parent and not Kit.anyOpen() and left.Visible do
				card:SetAttribute("Row", if root.Parent:FindFirstChild("Banner") then 1 else 0)
				task.wait(0.1)
			end
			leave()
		end)
	end
	local fresh, seen = Kit.badge(tiles.Index.root, 25), nil
	tiles.Index.root.Activated:Connect(function()
		seen = nil
		fresh.Visible = false
	end)
	State.onChange(function(data)
		crystals.Text = Format.number(data.crystals)
		-- New players start with a clean screen. The rest turns up when it's useful.
		local known = data.stats.punches >= 3 or data.rebirths > 0
		crystalRow.Visible = data.crystals > 0
		deal.Visible = known and not player:GetAttribute("Training")
		doubleRow.Visible = known
		double.set(data.passes.cash2 == true)
		price.Visible = not data.passes.luck20
		tiles.Index.root.Visible = known
		tiles.Potions.root.Visible = data.crystals > 0
		tiles.Rebirth.root.Visible = data.rebirths > 0 or data.gloves >= 4 or data.cash >= Rules.rebirthCost(0) * 0.1
local free = data.giftAt <= State.time() or data.daily.day < State.time() // 86400
		tiles.Rewards.alert(if free then "!" else nil)
		tiles.Shop.ready(if free then "FREE!" else nil)
		-- A red number for every animal you have met since you last opened the Index.
		local met = 0
		for _ in data.index do
			met += 1
		end
		seen = seen or met
		fresh.Visible, fresh.Words.Text = met > seen, tostring(met - seen)
		local nextGlove = Config.Gloves[data.gloves + 1]
		local canGlove, canRebirth = nextGlove ~= nil and data.cash >= nextGlove.cost, data.cash >= Rules.rebirthCost(data.rebirths)
		tiles.Gloves.alert(if canGlove then "!" else nil)
		tiles.Rebirth.alert(if canRebirth then "!" else nil)
		if canGlove and offered.glove ~= data.gloves then
			offered.glove = data.gloves
			offer(1, { icon = "glove" .. data.gloves + 1, top = "NEW GLOVES!", middle = string.upper(nextGlove.name), bottom = `+{Format.number(nextGlove.power)} POWER`, color = if nextGlove.main.R + nextGlove.main.G + nextGlove.main.B < 1.3 then nextGlove.trim else nextGlove.main, tag = `x{nextGlove.luck} LUCK!`, button = `GET {Format.cash(nextGlove.cost)}` }, function()
				Net.fire("Buy", "glove")
			end)
		end
		if canRebirth and offered.rebirth ~= data.rebirths then
			offered.rebirth = data.rebirths
			offer(2, { icon = "rebirth", top = "YOU CAN", middle = "REBIRTH", bottom = `+{Config.Rebirth.Income * 100}% CASH`, color = C.Gold, tag = "FOREVER!", button = "SHOW ME" }, open.Rebirth)
		end
	end)
	task.spawn(function()
		while true do
			local shown = player:GetAttribute("Cash") or 0
			cash.Text = Format.cash(shown)
			power.Text = Format.number(player:GetAttribute("Power") or 0)
			income.Position = UDim2.fromOffset(52 + wide(cash), 9)
			local blink = (os.clock() % 1) < 0.5
			income.TextTransparency = if blink then 0 else 0.55
			income.UIStroke.Transparency = income.TextTransparency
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
local mine = Rules.luck(data, State.time(), (if current then current.luck else 1) * shared)
				dealText.Text = if data.passes.luck20 then `x{Format.number(mine)} LUCK!` else "x20 LUCK!"
				gear.Position = UDim2.fromOffset(52 + wide(power), 0)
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
				auto.root.Visible, double.root.Visible, doubleRow.Visible = not training and data.stats.punches >= 3, not training, not training and data.stats.punches >= 3
				deal.Visible = doubleRow.Visible
				left.Visible, right.Visible = not training, not training -- at the bag it is just you and your glove
				Hud.goal = what
				for key, chip in chips do
					local ends = (data.boosts[key] or 0) - State.time()
					if key == "luck" and shared == 2 then
						ends = math.max(ends, workspace:GetAttribute("ServerLuckEnds") - now)
					end
					chip[1].Visible = ends > 0
					chip[2].Text = if ends >= 36000 then `{ends // 3600}h` else Format.short(ends)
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

-- Every pop-up is this one card: a huge picture hanging off the left, a drifting pastel panel, three lines of
-- lettering with a big one at the bottom, and a tilted shout in the corner. It drops in from the top and leaves.
local showing = 0
function Hud.card(spec)
	local card = make("Frame", { Name = "Banner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 34, 0, -230), Size = UDim2.fromOffset(600, 146), BackgroundColor3 = C.White, ZIndex = 21 }, { Kit.corner(22), Kit.stroke(5), Kit.gradient(C.White, C.White, 0), make("UIScale", {}) })
	local size = if Kit.compact then 0.46 else 0.54
	card.UIScale.Scale = size
	local picture = make("Frame", { Name = "Picture", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.015, 0.5), Size = UDim2.fromOffset(212, 212), BackgroundTransparency = 1, ZIndex = 23, Parent = card })
	local glow = make("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.5, 1.5), Image = Art.beams or "", ImageTransparency = 0.35, ZIndex = 23, Parent = picture })
	if Art[spec.icon] or not string.find(spec.icon, "^glove%d") then
		Kit.icon(spec.icon, { Size = UDim2.fromScale(1, 1), ZIndex = 24, Parent = picture })
	else
		Kit.icon("glove", { Size = UDim2.fromScale(1, 1), ZIndex = 24, Parent = picture })
	end
	local color = spec.color or C.Purple
	for i, item in { { "Top", spec.top, 29, 8, C.White }, { "Middle", spec.middle, 27, 45, color }, { "Bottom", spec.bottom, 52, 76, C.White } } do
		local label = Kit.text(item[2] or "", item[3], { Name = item[1], Position = UDim2.fromOffset(112, item[4]), Size = UDim2.new(1, -124, 0, item[3] + 10), TextColor3 = item[5], TextScaled = true, ZIndex = 22, Parent = card }, if i == 3 then 5 else 4)
		make("UITextSizeConstraint", { MaxTextSize = item[3], Parent = label })
		if i == 2 then
			label.UIStroke.Color = color:Lerp(C.Ink, 0.78)
		end
	end
	local tag = Kit.text(spec.tag or "", 27, { Name = "Tag", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 30, 0, 0), Size = UDim2.fromOffset(360, 34), Rotation = 8, ZIndex = 25, Parent = card }, 4)
	Kit.rainbowText(tag)
	local y, alive, began = -230, true, os.clock()
	local link
	link = game:GetService("RunService").RenderStepped:Connect(function(dt)
		if not card.Parent then
			if os.clock() - began > 1 then
				link:Disconnect()
			end
			return
		end
		local now = os.clock()
		local h = (now - began) * 0.11
		card.UIGradient.Color = ColorSequence.new(Color3.fromHSV((0.22 + h) % 1, 0.4, 1), Color3.fromHSV((0.55 + h) % 1, 0.42, 1))
		picture.Rotation = -10 + math.sin(now * 4) * 7
		local bounce = 1 + math.max(0, 0.5 - (now - began) * 1.4) + math.sin(now * 6) * 0.025
		picture.Size = UDim2.fromOffset(212 * bounce, 212 * bounce)
		glow.Rotation = now * 40
		tag.Rotation = 8 + math.sin(now * 5) * 2.5
		local goal = if alive then 40 + (card:GetAttribute("Row") or 0) * 200 * size else -260
		y += (goal - y) * math.min(1, dt * (if alive then 11 else 8))
		card.Position = UDim2.new(0.5, 34, 0, y)
	end)
	return card, function()
		alive = false
		task.delay(0.45, function()
			link:Disconnect()
			card:Destroy()
		end)
	end
end

-- Cards wait for each other, so two pieces of news never cover one another.
local queue = {}
function Hud.push(spec)
	if #queue > 4 then
		table.remove(queue, 2)
	end
	table.insert(queue, spec)
	if showing > 0 then
		return
	end
	showing = 1
	task.spawn(function()
		while #queue > 0 do
			while Hud.quiet() do
				task.wait(0.2)
			end
			local next = table.remove(queue, 1)
			local card, finish = Hud.card(next)
			card.Parent = root.Parent
			Sound.chime(4, 1)
			local began = os.clock()
			while os.clock() - began < (if #queue > 0 then 2 else next.length or 2.8) do
				task.wait(0.1)
			end
			finish()
			task.wait(0.3)
		end
		showing = 0
	end)
end
-- A rare catch.
function Hud.banner(top: string, middle: string, bottom: string, color: Color3?, tag: string?, icon: string?)
	Hud.push({ icon = icon or "luck", top = top, middle = middle, bottom = bottom, color = color, tag = tag, length = 3.4 })
end
-- Server news: "BLIZZARD RUSH started!"
function Hud.announce(icon: string, name: string, rest: string, words: string, color: Color3?)
	Hud.push({ icon = icon, top = words, middle = name, bottom = string.upper(rest), color = color })
end
-- Something good happened to you: upgrades, rewards, money.
function Hud.pop(words: string, small: string?, color: Color3?, icon: string?, tag: string?)
	Hud.push({ icon = icon or "luck", top = tag or "NICE!", middle = small or "", bottom = words, color = color, length = 2.1 })
end

return Hud
