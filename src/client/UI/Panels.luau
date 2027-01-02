--!nonstrict
-- Every menu. Each function builds one panel and keeps it up to date.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Animals = require(Shared.Animals)
local Art = require(Shared.Art)
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Gloves = require(Shared.Gloves)
local ModelLibrary = require(Shared.ModelLibrary)
local Net = require(Shared.Net)
local Rules = require(Shared.Rules)
local StoreIds = require(Shared.StoreIds)
local State = require(script.Parent.Parent.Controllers.State)
local Input = require(script.Parent.Parent.Controllers.Input)
local Kit = require(script.Parent.Kit)
local Panels = { toast = function(_, _) end }
local make, C, rgb = Kit.make, Kit.Color, Color3.fromRGB
local ROBUX = utf8.char(0xE002)

-- Animal pictures are built a few per frame, so opening a big menu never freezes a phone.
local queue, working = {}, false
local function pet(id, mutation, props, hidden)
	local holder = make("Frame", { Name = "Pet", BackgroundTransparency = 1, Size = props.Size or UDim2.fromScale(1, 1), Parent = props.Parent })
	local art = Art["pet_" .. id]
	if art and (mutation or 1) == 1 then
		make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = art, ImageColor3 = if hidden then Color3.new(0, 0, 0) else Color3.new(1, 1, 1), ImageTransparency = if hidden then 0.25 else 0, ScaleType = Enum.ScaleType.Fit, Parent = holder })
		return holder
	end
	table.insert(queue, function()
		if holder:IsDescendantOf(game) then
			local view = Kit.viewport(ModelLibrary.build(id, { mutation = mutation }), { Parent = holder }, 212, 12)
			if hidden then
				view.ImageColor3 = Color3.new(0, 0, 0)
			end
		end
	end)
	if not working then
		working = true
		task.spawn(function()
			while #queue > 0 do
				for _ = 1, math.min(#queue, if Kit.compact then 2 else 6) do
					table.remove(queue, 1)()
				end
				task.wait()
			end
			working = false
		end)
	end
	return holder
end

-- A section title: a star either side, and lines that fade away to the edges.
local function heading(words, order, color)
	local home = make("Frame", { LayoutOrder = order, Size = UDim2.new(1, -8, 0, 40), BackgroundTransparency = 1 })
	local label = Kit.text(words, 31, { Size = UDim2.fromScale(1, 1), TextColor3 = color:Lerp(C.White, 0.2), Parent = home }, 4)
	local half = #words * 11.5 + 30
	_ = label
	for _, s in { -1, 1 } do
		Kit.icon("star", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, s * half, 0.5, 0), Size = UDim2.fromOffset(34, 34), Parent = home })
		for i = 0, 1 do
			make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, s * (half + 30 + i * 14), 0.5, 0), Size = UDim2.fromOffset(11 - i * 4, 11 - i * 4), Rotation = 45, BackgroundColor3 = color, BorderSizePixel = 0, Parent = home })
		end
		local line = make("Frame", { AnchorPoint = Vector2.new(if s < 0 then 1 else 0, 0.5), Position = UDim2.new(0.5, s * (half + 54), 0.5, 0), Size = UDim2.new(0.5, -half - 56, 0, 3), BackgroundColor3 = color, BorderSizePixel = 0, Parent = home })
		make("UIGradient", { Rotation = if s < 0 then 180 else 0, Transparency = NumberSequence.new(0, 1), Parent = line })
	end
	return home
end

-- While this is set, everything bought in the shop goes to that player instead.
local friend = nil :: { id: number, name: string }?

-- A buy button that shows the live price, or SOON until the item exists on Roblox.
local function buyButton(kind, item, size, textSize)
	local ids = if kind == "pass" then StoreIds.passes else StoreIds.products
	local prices = StoreIds.prices[if kind == "pass" then "passes" else "products"] or {}
	local ready = ids[item.key] ~= nil
	local button
	button = Kit.button(if ready then `{ROBUX} {prices[item.key] or item.price}` else "SOON", if ready then C.Green else C.Grey, size, function()
		if friend then
			if item.key == "server" then
				Panels.toast("That one is already for everybody!", "info")
			elseif StoreIds.products[if kind == "pass" then "gift_" .. item.key else item.key] then
				Net.fire("Gift", kind, item.key, friend.id)
			else
				Panels.toast("This can't be sent as a gift yet", "info")
			end
		elseif ready then
			Net.fire("Prompt", kind, item.key)
		else
			Panels.toast("This isn't on sale yet. Check back soon!", "info")
		end
	end, textSize or 24)
	button.root.Name = "Buy_" .. item.key
	if ready then
		Kit.sweep(button.root, 3.4)
	end
	return button
end

local function find(list, key)
	for _, item in list do
		if item.key == key then
			return item
		end
	end
	error("No item called " .. key)
end

local function oddsTable(parent, title, rows, order)
	local card = Kit.card(UDim2.new(1, -8, 0, 46 + #rows * 30), C.SlateDark, C.SlateDark, { LayoutOrder = order, Parent = parent })
	Kit.text(title, 22, { Position = UDim2.fromOffset(0, 8), Parent = card })
	for i, row in rows do
		local y = 12 + i * 30
		Kit.text(row[1], 19, { Position = UDim2.fromOffset(18, y), Size = UDim2.new(0.6, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = row[3], Parent = card })
		Kit.text(row[2], 19, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, y), Size = UDim2.new(0.4, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Right, Parent = card })
	end
end

local function shop(gui, open)
	local panel = Kit.panel(gui, "Shop", "shop", rgb(96, 226, 10), Vector2.new(820, 570))
	panel.side = true
	local cheapest = nil
	-- A controller starts on the smallest purchase, so a stray press never lands on the biggest one.
	panel.focus = function()
		return if cheapest and cheapest.Parent.Visible then cheapest else nil
	end
	panel.body.Position, panel.body.Size = UDim2.fromOffset(14, 68), UDim2.new(1, -24, 1, -72)
	local scroll = Kit.scroll({ Name = "Scroll", Size = UDim2.fromScale(1, 1), Parent = panel.body })
	local list = Kit.list(10)
	list.Parent = scroll
	Kit.pad(8, 6).Parent = scroll
	local anchors = {}
	local function section(key, object)
		anchors[key] = object
		object.Parent = scroll
	end
	local WIDE, CREAM = 780, rgb(255, 244, 214)
	-- Words with one part in another colour.
	local function line(parent, words, size, x, y, w, color, props)
		local label = Kit.text(words, size, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, size + 8), TextColor3 = color or C.White, Parent = parent }, math.max(2.5, size / 8))
		for key, value in props or {} do
			label[key] = value
		end
		return label
	end
	-- A tilted flag in the corner of a card.
	local function flag(parent, words, x, y, w, a, b, tilt)
		local home = make("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 32), Rotation = tilt or -4, BackgroundColor3 = C.White, ZIndex = 6, Parent = parent }, { Kit.corner(4), Kit.stroke(2.5), if a then Kit.gradient(a, b or a) else Kit.rainbow(0) })
		Kit.text(words, 20, { Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = home }, 3)
		return home
	end
	local function buy(kind, item, parent, x, y, w, h, size)
		local b = buyButton(kind, item, UDim2.fromOffset(w, h), size)
		b.root.Position, b.root.ZIndex, b.root.Parent = UDim2.fromOffset(x, y), 5, parent
		b.label.ZIndex = 6
		return b
	end
	local passButtons = {}
	local function passBuy(key, ...)
		local b = buy("pass", find(Config.Passes, key), ...)
		passButtons[key] = passButtons[key] or {}
		table.insert(passButtons[key], b)
		return b
	end

	-- This week's supporter goal: what you have put in so far, and three rewards along the way.
	local goal = Kit.plate(UDim2.fromOffset(WIDE, 96), rgb(255, 186, 50), rgb(226, 118, 14), { Name = "Supporter", LayoutOrder = 0, Parent = scroll })
	Kit.icon("star", { Position = UDim2.fromOffset(6, 12), Size = UDim2.fromOffset(72, 72), Rotation = -8, Parent = goal })
	line(goal, "WEEKLY SUPPORTER REWARDS", 20, 82, 9, 346, CREAM, { TextXAlignment = Enum.TextXAlignment.Left })
	local ends = make("Frame", { Position = UDim2.fromOffset(428, 10), Size = UDim2.fromOffset(134, 28), BackgroundColor3 = rgb(52, 32, 20), Parent = goal }, { Kit.corner(14) })
	local endsText = Kit.text("", 16, { Size = UDim2.fromScale(1, 1), Parent = ends }, 2)
	local trough = make("Frame", { Name = "Bar", Position = UDim2.fromOffset(82, 48), Size = UDim2.fromOffset(480, 36), BackgroundColor3 = rgb(28, 18, 34), Parent = goal }, { Kit.corner(8), Kit.stroke(2.5) })
	local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.White, Parent = trough }, { Kit.corner(8), Kit.gradient(rgb(160, 255, 90), rgb(46, 190, 40)) })
	local fillText = Kit.text("", 21, { Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = trough }, 3)
	local steps = {}
	for i, tier in Config.Supporter do
		local slot = Kit.plate(UDim2.fromOffset(60, 56), rgb(190, 150, 255), rgb(96, 60, 200), { Name = "Step" .. i, Position = UDim2.fromOffset(574 + (i - 1) * 68, 8), Parent = goal })
		local picture = Kit.icon(tier.icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(48, 48), Parent = slot })
		Kit.text("x" .. tier.count, 17, { Position = UDim2.new(0, -2, 1, -22), Size = UDim2.fromOffset(32, 20), ZIndex = 4, Parent = slot }, 2.5)
		local state = Kit.badge(goal, 24)
		state.Position = UDim2.fromOffset(630 + (i - 1) * 68, 12)
		state.Words.Text = "!"
		local need = line(goal, `{ROBUX}{Format.number(tier.need)}`, 15, 564 + (i - 1) * 68, 67, 80)
		local tap = make("TextButton", { Name = "Claim" .. i, Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 24), ZIndex = 8, Parent = slot })
		tap.Activated:Connect(function()
			local mine = State.data and State.data.week
			if mine and mine.spent >= tier.need and not mine.claimed[tostring(i)] then
				Net.fire("Supporter", i)
			else
				local got = if State.restricted then tier.plain else tier.reward
				local list = {}
				for _, item in { { "lucky", "Lucky Punches" }, { "crate", "Snowglobe Eggs" }, { "crystals", "crystals" }, { "power", "minutes of training" } } do
					if got[item[1]] then
						table.insert(list, `{got[item[1]]} {item[2]}`)
					end
				end
				Panels.toast(`{table.concat(list, " + ")} once you reach {Format.number(tier.need)} Robux this week`, "info")
			end
		end)
		steps[i] = { slot = slot, picture = picture, badge = state, need = need, tap = tap }
	end
	local function progress()
		local data = State.data
		if not data then
			return
		end
		local id, finish = Rules.week(State.time())
		local mine = if data.week and data.week.id == id then data.week else { spent = 0, claimed = {} }
		local goalNow = Config.Supporter[#Config.Supporter].need
		for _, tier in Config.Supporter do
			if mine.spent < tier.need then
				goalNow = tier.need
				break
			end
		end
		endsText.Text = `ENDS IN {Format.days(finish - State.time())}`
		fillText.Text = `{ROBUX} {Format.number(mine.spent)} / {Format.number(goalNow)} SPENT`
		fill.Size = UDim2.fromScale(math.clamp(mine.spent / goalNow, 0, 1), 1)
		fill.Visible = mine.spent > 0
		for i, step in steps do
			local reached, done = mine.spent >= Config.Supporter[i].need, mine.claimed[tostring(i)] == true
			step.badge.Visible = reached and not done
			step.need.Text = if done then "GOT IT" elseif reached then "CLAIM" else `{ROBUX}{Format.number(Config.Supporter[i].need)}`
			step.need.TextColor3 = if reached and not done then rgb(190, 255, 110) else C.White
			step.slot.UIStroke.Color = if reached and not done then rgb(160, 255, 90) else C.Ink
			if step.picture:IsA("ImageLabel") then
				step.picture.ImageColor3 = if reached then C.White else rgb(150, 140, 176)
			end
		end
	end
	State.onChange(progress)
	task.spawn(function()
		while true do
			task.wait(20)
			progress()
		end
	end)

	section("Featured", heading("FEATURED", 1, C.Gold))
	local mega = Kit.plate(UDim2.fromOffset(WIDE, 142), rgb(240, 84, 206), rgb(156, 30, 168), { Name = "Mega", LayoutOrder = 2, Parent = scroll })
	Kit.backdrop(mega, "prism")
	Kit.foil(mega, 0.82)
	Kit.rim(mega, 4)
	Kit.sweep(mega)
	Kit.sparkle(mega, { { 0.25, 0.2, 40 }, { 0.03, 0.82, 34 }, { 0.7, 0.86, 26 }, { 0.68, 0.16, 32 } })
	Kit.icon("rainluck", { Position = UDim2.fromOffset(24, -2), Size = UDim2.fromOffset(150, 150), ZIndex = 3, Parent = mega })
	flag(mega, "FOREVER!", 8, 8, 116, nil, nil, -3)
	flag(mega, "x20", 138, 96, 62, rgb(250, 60, 70), rgb(200, 20, 40), 6)
	line(mega, "MEGA LUCKY", 44, 200, 10, 360, CREAM)
	line(mega, "x20 LUCK on every punch!", 24, 206, 62, 350, rgb(255, 226, 70))
	line(mega, "Forever!", 23, 206, 96, 350, rgb(140, 255, 90))
	passBuy("luck20", mega, 566, 44, 202, 74, 42)
	local odds = Kit.button("ODDS", rgb(255, 110, 214), UDim2.fromOffset(70, 26), function()
		open.Odds()
	end, 15)
	odds.root.Position, odds.root.ZIndex, odds.root.Parent = UDim2.fromOffset(698, 8), 5, mega

	-- Snowglobe Egg
	local crate = Kit.plate(UDim2.fromOffset(WIDE, 292), rgb(70, 50, 220), rgb(30, 14, 110), { Name = "Crate", LayoutOrder = 3, Parent = scroll })
	Kit.backdrop(crate, "party")
	Kit.rim(crate, 4)
	Kit.sparkle(crate, { { 0.06, 0.4, 44 }, { 0.26, 0.5, 36 }, { 0.2, 0.9, 30 }, { 0.96, 0.1, 34 } })
	for i = 1, 24 do -- falling snow
		local s = 4 + i % 4 * 3
		make("Frame", { Position = UDim2.fromScale((i * 0.618) % 1, (i * 0.377) % 1), Size = UDim2.fromOffset(s, s), BackgroundColor3 = C.White, BackgroundTransparency = 0.45, Parent = crate }, { Kit.corner(8) })
	end
	for i, words in { "WINTER", "EXCLUSIVE" } do
		Kit.prismText(line(crate, words, 32, 10, i * 31 - 23, 224))
	end
	-- The egg stands in the spotlights: light behind it, a bright pool under it, and its own colours to match.
	make("ImageLabel", { Name = "Halo", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(122, 176), Size = UDim2.fromOffset(330, 330), Image = Art.glow or "", ImageColor3 = rgb(255, 170, 255), ImageTransparency = 0.15, ZIndex = 2, Parent = crate })
	make("ImageLabel", { Name = "Pool", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(122, 270), Size = UDim2.fromOffset(250, 54), Image = Art.glow or "", ImageColor3 = rgb(150, 240, 255), ScaleType = Enum.ScaleType.Stretch, ZIndex = 2, Parent = crate })
	Kit.icon("snowegg", { Position = UDim2.fromOffset(28, 76), Size = UDim2.fromOffset(188, 204), ZIndex = 3, Parent = crate })
	line(crate, Config.Crate.name, 36, 240, 8, 530, rgb(190, 236, 255))
	line(crate, "One winter animal you can't catch anywhere else!", 19, 240, 50, 530)
	for i, item in Config.Crate.list do
		local w = 62 + i * 6
		local rare = Config.Rarities[Animals.ById[item.id].rarity]
		local x = 240 + (i - 1) * 76 + (i * i - i) * 1.5
		local slot = Kit.plate(UDim2.fromOffset(w, w + 12), rare.color:Lerp(rgb(30, 20, 70), 0.55), rare.color:Lerp(rgb(20, 12, 50), 0.82), { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(x, 222), ZIndex = 3, Parent = crate })
		slot.UIStroke.Color, slot.UIStroke.Thickness = rare.color, if i >= 5 then 3 else 2
		Kit.rays(slot, rare.color, 6)
		if i == 6 then
			Kit.foil(slot, 0.35)
			Kit.rim(slot, 4)
			Kit.sparkle(slot, { { 0.15, 0.15, 26 }, { 0.86, 0.3, 30 } })
		end
		pet(item.id, 1, { Parent = slot })
		line(crate, `{item.chance}%`, 18 + i, x - 10, 222 - w - 12 - 27 - i, w + 20, if i == 6 then C.Gold else C.White, { ZIndex = 4 })
	end
	for i, key in { "crate10", "crate3", "crate1" } do
		local item = find(Config.Products, key)
		local b = buy("product", item, crate, ({ 244, 438, 616 })[i], 236, ({ 184, 168, 152 })[i], 46, 26)
		cheapest = b.root -- the list runs from 10 eggs down to 1
		flag(crate, if item.count == 1 then "x1" else `x{item.count}`, ({ 234, 428, 606 })[i], 224, 50, rgb(255, 196, 40), rgb(255, 130, 20), -6)
	end
	local blocked = Kit.text("Eggs aren't sold in your region. Win crystals in the Frost Cavern and trade them for eggs instead!", 19, { Name = "Blocked", LayoutOrder = 3, Size = UDim2.new(1, -40, 0, 50), TextWrapped = true, TextColor3 = rgb(170, 224, 255), Visible = false, Parent = scroll })

	-- Frost Pack
	local pack = Kit.plate(UDim2.fromOffset(WIDE, 306), rgb(58, 62, 92), rgb(34, 36, 58), { Name = "FrostPack", LayoutOrder = 4, Parent = scroll })
	pack.UIStroke.Color = rgb(90, 190, 255)
	local bar = Kit.plate(UDim2.fromOffset(WIDE, 54), rgb(70, 196, 255), rgb(20, 110, 226), { Parent = pack })
	_ = bar
	line(pack, "FROST PACK", 36, 20, 5, 300, CREAM, { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	local once = make("Frame", { Position = UDim2.fromOffset(588, 10), Size = UDim2.fromOffset(178, 34), BackgroundColor3 = C.White, ZIndex = 4, Parent = pack }, { Kit.corner(17), Kit.stroke(2.5), Kit.gradient(rgb(255, 84, 84), rgb(214, 26, 44)) })
	Kit.text("ONE TIME ONLY", 18, { Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = once }, 2.5)
	for i, item in { { "z3r2", "BIG FROSTED", "FROST FOX", rgb(150, 70, 255) }, { "cash", "1 HOUR", "OF CASH", rgb(50, 196, 76) }, { "arm", "1 HOUR", "OF POWER", rgb(255, 130, 34) }, { "raingloves", "x3", "LUCKY PUNCHES", rgb(255, 196, 30) } } do
		local slot = Kit.plate(UDim2.fromOffset(180, 160), item[4]:Lerp(C.White, 0.12), item[4]:Lerp(C.Ink, 0.22), { Position = UDim2.fromOffset(14 + (i - 1) * 191, 66), Parent = pack })
		Kit.rays(slot, C.White, 7)
		if i == 1 then
			pet("z3r2", 3, { Size = UDim2.new(1, 0, 0, 104), Parent = slot })
		else
			Kit.icon(item[1], { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(98, 98), Parent = slot })
		end
		line(slot, item[2], if i == 1 then 22 else 28, 0, if i == 1 then 104 else 99, 180)
		line(slot, item[3], 17, 0, 131, 180)
	end
	Kit.sweep(pack, 3)
	local packBuy = buy("product", find(Config.Products, "frostpack"), pack, 250, 236, 280, 60, 38)
	packBuy.root.UIStroke.Color, packBuy.root.UIStroke.Thickness = rgb(255, 214, 50), 4

	section("Passes", heading("PASSES", 5, rgb(140, 246, 60)))
	local rowA = make("Frame", { Name = "Passes", LayoutOrder = 6, Size = UDim2.fromOffset(WIDE, 248), BackgroundTransparency = 1, Parent = scroll })
	local big = Kit.plate(UDim2.fromOffset(512, 192), C.White, C.White, { Parent = rowA })
	big.UIGradient:Destroy()
	Kit.backdrop(big, "prism")
	Kit.foil(big, 0.8)
	Kit.rim(big, 4)
	Kit.sweep(big)
	Kit.sparkle(big, { { 0.34, 0.12, 40 }, { 0.05, 0.86, 34 }, { 0.95, 0.2, 36 }, { 0.38, 0.8, 30 } })
	Kit.icon("rainluck", { Position = UDim2.fromOffset(12, 16), Size = UDim2.fromOffset(160, 160), Parent = big })
	line(big, "MEGA LUCKY", 26, 180, 6, 320, CREAM)
	line(big, "x20 LUCK", 52, 180, 34, 320, rgb(255, 222, 60))
	line(big, "on every punch. Forever!", 21, 180, 94, 320)
	passBuy("luck20", big, 216, 130, 250, 52, 34)
	local small = Kit.plate(UDim2.fromOffset(258, 192), rgb(160, 96, 255), rgb(74, 24, 186), { Position = UDim2.fromOffset(522, 0), Parent = rowA })
	Kit.foil(small, 0.72)
	Kit.rays(small, C.White, 8)
	Kit.sparkle(small, { { 0.14, 0.3, 30 }, { 0.86, 0.5, 34 } })
	line(small, "LUCKY", 24, 0, 4, 258, CREAM)
	Kit.icon("luck", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 26), Size = UDim2.fromOffset(84, 84), Parent = small })
	line(small, "x5 LUCK", 32, 0, 98, 258)
	passBuy("luck5", small, 22, 140, 214, 42, 28)
	local sum = Kit.plate(UDim2.fromOffset(WIDE, 46), rgb(66, 74, 104), rgb(42, 46, 72), { Position = UDim2.fromOffset(0, 201), Parent = rowA })
	Kit.icon("luck", { Position = UDim2.fromOffset(10, 2), Size = UDim2.fromOffset(42, 42), Parent = sum })
	Kit.icon("rainluck", { Position = UDim2.fromOffset(728, 2), Size = UDim2.fromOffset(42, 42), Parent = sum })
	line(sum, "LUCKY x5  +  MEGA LUCKY x20  =", 24, 40, 7, 490)
	Kit.prismText(line(sum, "x100 LUCK", 26, 532, 6, 180))

	local grid = make("Frame", { Name = "PassGrid", LayoutOrder = 7, Size = UDim2.fromOffset(WIDE, 3 * 190 + 20), BackgroundTransparency = 1, Parent = scroll }, { Kit.grid(385, 190, 10) })
	for i, item in {
		{ "auto", "autobox", "Auto Box", "Punches for you,", "all by itself!", rgb(40, 168, 92) },
		{ "triple", "triple", "Triple Punch", "One swing,", "3 animals a punch!", rgb(250, 168, 40) },
		{ "cash2", "cash", "x2 Money", "Every animal", "earns double!", rgb(40, 190, 70) },
		{ "power2", "arm", "x2 Power", "Every hit at the bag", "counts twice!", rgb(236, 64, 60) },
		{ "pen", "paw", "Bigger Pen", "Room for", "4 more animals!", rgb(244, 96, 170) },
		{ "vip", "crown", "VIP Boxer", "+25% cash and a", "gold name in chat!", rgb(132, 70, 240) },
	} do
		local card = Kit.plate(UDim2.fromOffset(385, 190), item[6]:Lerp(C.White, 0.2), item[6]:Lerp(C.Ink, 0.2), { Name = item[1], LayoutOrder = i, Parent = grid })
		Kit.foil(card, 0.84)
		Kit.rays(card, C.White, 9, { Position = UDim2.fromScale(-0.32, 0) })
		Kit.sparkle(card, { { 0.07, 0.3, 28 }, { 0.3, 0.66, 32 }, { 0.93, 0.14, 26 } })
		line(card, item[3], 30, 0, 4, 385, CREAM)
		Kit.icon(item[2], { Position = UDim2.fromOffset(16, 34), Size = UDim2.fromOffset(108, 108), Parent = card })
		line(card, item[4], 21, 132, 58, 246)
		line(card, item[5], 21, 132, 90, 246, item[6]:Lerp(rgb(255, 255, 120), 0.75))
		passBuy(item[1], card, 30, 142, 325, 40, 27)
	end

	local looks = { Lucky = { "LUCKY PUNCHES", "raingloves", rgb(186, 84, 255), rgb(90, 24, 200) }, Power = { "POWER", "arm", rgb(255, 96, 70), rgb(176, 20, 50) }, Cash = { "MONEY", "cash", rgb(80, 220, 96), rgb(18, 130, 66) } }
	for s, key in { "Lucky", "Power", "Cash" } do
		local look = looks[key]
		section(key, heading(look[1], s * 10, look[3]:Lerp(C.White, 0.25)))
		if key == "Lucky" then
			local info = make("Frame", { LayoutOrder = s * 10 + 1, Size = UDim2.fromOffset(WIDE, 34), BackgroundTransparency = 1, Name = "LuckyInfo", Parent = scroll })
			line(info, "Adds 3 more luck reels to a punch", 20, 0, 2, 600)
			local see = Kit.button("SEE ODDS", C.Blue, UDim2.fromOffset(130, 32), function()
				open.Odds()
			end, 18)
			see.root.Position, see.root.Parent = UDim2.fromOffset(630, 0), info
		end
		local list2 = {}
		for _, product in Config.Products do
			if product.section == key then
				table.insert(list2, product)
			end
		end
		local row = make("Frame", { Name = key, LayoutOrder = s * 10 + 2, Size = UDim2.fromOffset(WIDE, 210), BackgroundTransparency = 1, Parent = scroll }, { Kit.list(10, true, Enum.HorizontalAlignment.Left) })
		for i, product in list2 do
			local w = (WIDE - (#list2 - 1) * 10) / #list2
			local card = Kit.plate(UDim2.fromOffset(w, 208), look[3], look[4], { LayoutOrder = i, Parent = row })
			if i == #list2 then -- the biggest one of each kind gets the full treatment
				Kit.backdrop(card, "prism", 0.25)
				Kit.rim(card, 3.5)
			else
				Kit.foil(card, 0.8)
			end
			Kit.rays(card, C.White, 8)
			Kit.sparkle(card, { { 0.16, 0.2, 28 }, { 0.84, 0.38, 32 } })
			Kit.icon(if product.key == "server" then "luck" else look[2], { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(if #list2 == 4 then 92 else 84 + i * 4, if #list2 == 4 then 92 else 84 + i * 4), Parent = card })
			line(card, product.name, if #list2 == 4 then 18 else 24, 0, 100, w, CREAM)
			line(card, product.blurb, 14, 8, 126, w - 16, nil, { TextWrapped = true, Size = UDim2.fromOffset(w - 16, 34) })
			buy("product", product, card, 10, 164, w - 20, 36, 24)
		end
	end
	-- The free gift waits at the very bottom, and a tab under the window points to it.
	local free = Kit.plate(UDim2.fromOffset(WIDE, 90), rgb(120, 236, 50), rgb(40, 160, 30), { Name = "Free", LayoutOrder = 90, Parent = scroll })
	Kit.icon("gift", { Position = UDim2.fromOffset(20, 4), Size = UDim2.fromOffset(82, 82), Parent = free })
	line(free, "FREE GIFT!", 34, 120, 8, 400, CREAM, { TextXAlignment = Enum.TextXAlignment.Left })
	line(free, "Cash, power and a crystal", 19, 120, 52, 400, nil, { TextXAlignment = Enum.TextXAlignment.Left })
	local claim = Kit.button("CLAIM", C.Gold, UDim2.fromOffset(190, 56), function()
		open.Rewards()
	end, 30)
	claim.root.Position, claim.root.Parent = UDim2.fromOffset(572, 17), free
	local pointer = Kit.button("FREE", C.Green, UDim2.fromOffset(132, 40), function()
		Kit.tween(scroll, 0.4, { CanvasPosition = Vector2.new(0, 1e4) })
	end, 23)
	pointer.label.Position = UDim2.fromOffset(-8, 0)
	Kit.icon("down", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -28, 0.5, 0), Size = UDim2.fromOffset(24, 24), ZIndex = 13, Parent = pointer.root })
	pointer.root.Name, pointer.root.AnchorPoint, pointer.root.Position, pointer.root.ZIndex, pointer.root.Selectable, pointer.root.Parent = "FreeTab", Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 1, 6), 12, false, panel.root
	pointer.root.UICorner.CornerRadius, pointer.root.Rim.UICorner.CornerRadius, pointer.label.ZIndex = UDim.new(0, 20), UDim.new(0, 18), 13
	State.onChange(function(data)
		free.Visible = data.giftAt <= State.time() or data.daily.day < State.time() // 86400
		pointer.root.Visible = free.Visible
	end)
	local tabs, tab = { "Featured", "Passes", "Lucky", "Power", "Cash" }, 1
	local function jump(name)
		tab = table.find(tabs, name)
		local y = anchors[name].AbsolutePosition.Y - scroll.AbsolutePosition.Y + scroll.CanvasPosition.Y
		Kit.tween(scroll, 0.3, { CanvasPosition = Vector2.new(0, math.max(0, y)) })
	end
	local function turn(by)
		repeat
			tab = (tab - 1 + by) % #tabs + 1
		until anchors[tabs[tab]].Visible
		jump(tabs[tab])
		-- Move the highlight along too, or it would pull the list straight back.
		local group = if tab == 1 then mega else scroll:FindFirstChild(tabs[tab])
		local button = group and group:FindFirstChildWhichIsA("TextButton", true)
		if Input.mode == "gamepad" and button then
			game:GetService("GuiService").SelectedObject = button
		end
	end
	panel.keys = { [Enum.KeyCode.ButtonL1] = function()
		turn(-1)
	end, [Enum.KeyCode.ButtonR1] = function()
		turn(1)
	end }
	-- Quick links down the side. The one you are looking at is lit, the rest are dimmed.
	local side = make("Frame", { Name = "Side", Position = UDim2.new(1, 20, 0, 6), Size = UDim2.fromOffset(92, 440), BackgroundTransparency = 1, Parent = panel.root }, { Kit.list(12), make("UIScale", {}) })
	local links = {}
	for i, item in { { "Featured", "star", "Featured", C.Gold }, { "Passes", "triple", "Passes", rgb(150, 255, 70) }, { "Lucky", "raingloves", "Lucky", rgb(226, 130, 255) }, { "Power", "arm", "Power", rgb(255, 150, 60) }, { "Cash", "cash", "Money", rgb(90, 255, 90) } } do
		local b = make("TextButton", { Name = item[1], Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(92, 74), LayoutOrder = i, Selectable = false, Parent = side })
		local picture = Kit.icon(item[2], { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(54, 54), Parent = b })
		local words = Kit.text(item[3], 18, { Position = UDim2.fromOffset(-10, 48), Size = UDim2.new(1, 20, 0, 24), Parent = b }, 3)
		links[item[1]] = { picture = picture, words = words, color = item[4] }
		b.Activated:Connect(function()
			jump(item[1])
		end)
	end
	local function light()
		local here, edge = "Featured", scroll.AbsolutePosition.Y + 120
		for _, name in tabs do
			if anchors[name].Visible and anchors[name].AbsolutePosition.Y > 0 and anchors[name].AbsolutePosition.Y < edge then
				here = name
			end
		end
		for name, link in links do
			local on = name == here
			link.words.TextColor3 = if on then link.color else rgb(128, 128, 140)
			if link.picture:IsA("ImageLabel") then
				link.picture.ImageColor3 = if on then C.White else rgb(104, 104, 116)
			end
		end
	end
	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(light)
	light()
	Kit.hint(panel.root, "panel", Enum.KeyCode.ButtonL1, { Position = UDim2.new(1, 34, 1, -22), Size = 42 })
	Kit.hint(panel.root, "panel", Enum.KeyCode.ButtonR1, { Position = UDim2.new(1, 84, 1, -22), Size = 42 })
	Kit.onLayout(function(compact)
		side.Position = UDim2.new(1, 20, 0, if compact then -4 else 6)
		side.UIListLayout.Padding = UDim.new(0, if compact then 2 else 12)
		side.UIScale.Scale = if compact then 0.84 else 1
	end)
	State.onChange(function(data)
		crate.Visible, blocked.Visible = not State.restricted, State.restricted
		scroll.Lucky.Visible, scroll.LuckyInfo.Visible = not State.restricted, not State.restricted
		anchors.Lucky.Visible = not State.restricted
	end)

	-- Gifting: the button by the X opens a list of everyone here. Once somebody is picked, the whole shop buys for them.
	local function owned()
		local data = State.data
		if not data then
			return
		end
		pack.Visible = friend ~= nil or not data.bought.frostpack
		for key, buttons in passButtons do
			local item = find(Config.Passes, key)
			local price = (StoreIds.prices.passes or {})[key] or item.price
			for _, button in buttons do
				if friend then
					local there = StoreIds.products["gift_" .. key]
					button.set(if there then `{ROBUX} {(StoreIds.prices.products or {})["gift_" .. key] or item.price}` else "SOON", if there then rgb(255, 96, 190) else C.Grey)
				elseif data.passes[key] then
					button.set("OWNED", C.Grey)
				else
					button.set(if StoreIds.passes[key] then `{ROBUX} {price}` else "SOON", if StoreIds.passes[key] then C.Green else C.Grey)
				end
			end
		end
	end
	State.onChange(owned)
	local picker = make("Frame", { Name = "Picker", Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 1, -66), BackgroundColor3 = rgb(36, 30, 56), Active = true, Visible = false, ZIndex = 14, Parent = panel.root }, { Kit.corner(4) })
	Kit.text("WHO IS THE GIFT FOR?", 32, { Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 40), TextColor3 = rgb(255, 170, 226), ZIndex = 15, Parent = picker }, 4)
	local people = Kit.scroll({ Name = "People", Position = UDim2.fromOffset(20, 68), Size = UDim2.new(1, -40, 1, -140), ZIndex = 15, Parent = picker })
	Kit.grid(184, 190, 12).Parent = people
	local nobody = Kit.text("Nobody else is here yet. Invite a friend to send them a gift!", 23, { Position = UDim2.new(0.5, -280, 0.5, -50), Size = UDim2.fromOffset(560, 70), TextWrapped = true, ZIndex = 16, Parent = picker }, 3)
	local gift, label
	local function choose(who)
		friend = who
		picker.Visible = false
		label.Text = if who then "STOP" else "GIFT!"
		gift.set(label.Text, if who then rgb(255, 96, 190) else C.Blue)
		panel.title.Text = if who then `For {who.name}` else "Shop"
		owned()
	end
	local back = Kit.button("BACK", C.Red, UDim2.fromOffset(170, 48), function()
		picker.Visible = false
	end, 25)
	back.root.Name, back.root.AnchorPoint, back.root.Position, back.root.ZIndex, back.label.ZIndex, back.root.Parent = "Back", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -14), 16, 17, picker
	local Players = game:GetService("Players")
	local function list2()
		Kit.clear(people)
		local count = 0
		for _, who in Players:GetPlayers() do
			if who == Players.LocalPlayer then
				continue
			end
			count += 1
			local card = Kit.button("", rgb(120, 70, 230), UDim2.fromOffset(184, 190), function()
				choose({ id = who.UserId, name = who.DisplayName })
			end)
			card.root.Name, card.root.ZIndex, card.root.Parent = "Friend", 15, people
			make("ImageLabel", { BackgroundColor3 = rgb(40, 24, 90), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(124, 124), Image = `rbxthumb://type=AvatarHeadShot&id={who.UserId}&w=150&h=150`, ZIndex = 16, Parent = card.root }, { Kit.corner(62), Kit.stroke(3) })
			Kit.text(who.DisplayName, 22, { Position = UDim2.fromOffset(6, 142), Size = UDim2.new(1, -12, 0, 36), TextScaled = true, ZIndex = 16, Parent = card.root }, 3)
			make("UITextSizeConstraint", { MaxTextSize = 22, Parent = card.root:FindFirstChildWhichIsA("TextLabel") })
		end
		nobody.Visible = count == 0
	end
	gift = Kit.button("GIFT!", C.Blue, UDim2.fromOffset(136, 50), function()
		if friend then
			choose(nil)
		elseif picker.Visible then
			picker.Visible = false
		else
			list2()
			picker.Visible = true
		end
	end, 26)
	label = gift.label
	gift.root.Name, gift.root.AnchorPoint, gift.root.Position, gift.root.ZIndex, gift.root.Parent = "Gift", Vector2.new(1, 0), UDim2.new(1, -60, 0, 4), 12, panel.root
	label.Position, label.Size, label.ZIndex = UDim2.fromOffset(42, 0), UDim2.new(1, -46, 1, 0), 13
	Kit.icon("present", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 12, 0.5, -2), Size = UDim2.fromOffset(66, 66), Rotation = -6, ZIndex = 13, Parent = gift.root })
	local close = panel.close
	panel.close = function()
		picker.Visible = false
		if friend then
			choose(nil) -- the next visit starts with buying for yourself
		end
		close()
	end
	Players.PlayerRemoving:Connect(function(who)
		if friend and friend.id == who.UserId then
			Panels.toast(`{friend.name} left the game`, "info")
			choose(nil)
		end
		if picker.Visible then
			task.defer(list2)
		end
	end)
	return panel
end

local function odds(gui)
	local panel = Kit.panel(gui, "Odds", "luck", C.Purple, Vector2.new(620, 540))
	local scroll = Kit.scroll({ Name = "Scroll", Size = UDim2.fromScale(1, 1), Parent = panel.body })
	Kit.list(12).Parent = scroll
	Kit.pad(4, 4).Parent = scroll
	panel.onOpen = function()
		Kit.clear(scroll)
		local data = State.data
		if not data then
			return
		end
		local base = Rules.luck(data, State.time(), 1)
		Kit.text(`Your luck before the reels: x{Format.commas(base)}`, 21, { LayoutOrder = 1, Parent = scroll })
		Kit.text("Every reel multiplies it. A normal punch spins 3 reels, a Lucky Punch spins 6.", 16, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 40), TextWrapped = true, Parent = scroll })
		local total, mean, rows = 0, 0, {}
		for _, reel in Config.Reels do
			total += reel.weight
		end
		for _, reel in Config.Reels do
			mean += reel.weight / total * math.log(reel.value)
			table.insert(rows, { `x{reel.value}`, Format.percent(reel.weight / total), C.White })
		end
		oddsTable(scroll, "EACH REEL", rows, 3)
		for n, count in { 3, 6 } do
			local luck = base * math.exp(mean * count)
			for t, tier in { { "SIZE", Config.Sizes, Config.LuckCurve.size }, { "MUTATION", Config.Mutations, Config.LuckCurve.mutation } } do
				rows = {}
				for i, p in Rules.chances(tier[2], luck, tier[3]) do
					table.insert(rows, { if i == 1 then "Normal" else tier[2][i].name, Format.percent(p), if i == 5 and t == 2 then tier[2][i].glow else tier[2][i].color })
				end
				oddsTable(scroll, `{tier[1]} - {if count == 3 then "typical punch" else "typical Lucky Punch"} (x{Format.number(luck)})`, rows, 3 + n * 2 + t)
			end
		end
	end
	return panel
end

local function index(gui)
	local panel = Kit.panel(gui, "Index", "index", C.Blue, Vector2.new(900, 560))
	local count = Kit.text("", 22, { Size = UDim2.new(1, 0, 0, 28), Parent = panel.body })
	local scroll = Kit.scroll({ Name = "Scroll", Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 1, -34), Parent = panel.body })
	Kit.list(10).Parent = scroll
	Kit.pad(6, 4).Parent = scroll
	local drawn = ""
	panel.onOpen = function()
		local data = State.data
		if not data then
			return
		end
		local mark = ""
		for _, animal in Animals.List do
			mark ..= `{data.index[animal.id] or 0},`
		end
		if mark == drawn then
			return
		end
		drawn = mark
		Kit.clear(scroll)
		count.Text = `{Rules.discovered(data)}/{#Animals.List} found   +{math.floor(Rules.discovered(data) * Config.IndexLuck * 100 + 0.5)}% luck`
		for zone = 1, 7 do
			local set = Animals.ByZone[zone]
			local look = Config.Zones[zone]
			Kit.text(if look then look.name else "LIMITED", 24, { LayoutOrder = zone * 2, Size = UDim2.new(1, 0, 0, 32), TextColor3 = if look then look.top else C.Gold, Parent = scroll }, 3)
			local grid = make("Frame", { LayoutOrder = zone * 2 + 1, Size = UDim2.new(1, 0, 0, math.ceil(#set / 5) * 148), BackgroundTransparency = 1, Parent = scroll }, { Kit.grid(134, 140, 8) })
			for i, animal in set do
				local found = data.index[animal.id]
				local rare = Config.Rarities[animal.rarity]
				local card = Kit.card(UDim2.new(), if found then rare.color:Lerp(C.Ink, 0.45) else rgb(66, 66, 80), if found then rare.color:Lerp(C.Ink, 0.8) else rgb(40, 40, 52), { LayoutOrder = i, Parent = grid })
				pet(animal.id, 1, { Size = UDim2.new(1, 0, 0, 92), Parent = card }, not found)
				Kit.text(if found then animal.name else "???", 14, { Position = UDim2.fromOffset(2, 90), Size = UDim2.new(1, -4, 0, 20), Parent = card })
				Kit.text(if found then `1 in {Format.number(found)}` else rare.name, 15, { Position = UDim2.fromOffset(0, 111), TextColor3 = rare.color, Parent = card })
			end
		end
	end
	return panel
end

local function animals(gui)
	local panel = Kit.panel(gui, "Animals", "paw", C.Pink, Vector2.new(780, 540))
	local info = Kit.text("", 20, { Size = UDim2.new(0.4, 0, 0, 44), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(6, 0), Parent = panel.body })
	local best = Kit.button("PLACE BEST", C.Green, UDim2.fromOffset(190, 44), function()
		Net.fire("Bulk", "best")
	end, 21)
	best.root.Name, best.root.Position, best.root.Parent = "Best", UDim2.new(1, -412, 0, 0), panel.body
	local armed = 0
	local sell
	local function sellSpares()
		if os.clock() - armed < 3 then
			armed = 0
			Net.fire("Bulk", "sell")
		else
			armed = os.clock()
			sell.set("SURE?")
			task.delay(3, function()
				sell.set("SELL SPARES")
			end)
		end
	end
	sell = Kit.button("SELL SPARES", C.Red, UDim2.fromOffset(204, 44), sellSpares, 21)
	sell.root.Name, sell.root.Position, sell.root.Parent = "SellAll", UDim2.new(1, -210, 0, 0), panel.body
	Kit.hint(best.root, "panel", Enum.KeyCode.ButtonY)
	Kit.hint(sell.root, "panel", Enum.KeyCode.ButtonX)
	panel.keys = { [Enum.KeyCode.ButtonY] = function()
		Net.fire("Bulk", "best")
	end, [Enum.KeyCode.ButtonX] = function()
		sellSpares()
	end }
	local scroll = Kit.scroll({ Name = "Scroll", Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 1, -54), Parent = panel.body })
	local grid = Kit.grid(178, 244, 10)
	grid.Parent = scroll
	Kit.pad(6, 6).Parent = scroll
	local empty = Kit.text("No animals yet. Step up to the orange line and box one!", 22, { Position = UDim2.fromScale(0, 0.45), Visible = false, Parent = panel.body })
	local cards = {}
	local function draw(data)
		if not panel.visible then
			return
		end
		local mult = Rules.cashMult(data, State.time())
		local placed, seen = 0, {}
		for _, owned in data.animals do
			seen[owned.u] = true
			placed += if owned.p then 1 else 0
			local card = cards[owned.u]
			if not card then
				local animal = Animals.ById[owned.a]
				local rare = Config.Rarities[animal.rarity]
				local mutation = Config.Mutations[owned.m]
				local frame = Kit.card(UDim2.new(), rare.color:Lerp(C.Ink, 0.4), rare.color:Lerp(C.Ink, 0.78), { Name = "Animal", Parent = scroll })
				pet(owned.a, owned.m, { Size = UDim2.new(1, 0, 0, 98), Parent = frame })
				Kit.text(string.upper(`{Config.Sizes[owned.s].name} {mutation.name}`), 14, { Position = UDim2.fromOffset(0, 92), TextColor3 = if owned.m > 1 then mutation.glow else Config.Sizes[owned.s].color, Parent = frame })
				Kit.text(animal.name, 16, { Position = UDim2.fromOffset(2, 111), Size = UDim2.new(1, -4, 0, 22), Parent = frame })
				local cash = Kit.text("", 17, { Position = UDim2.fromOffset(0, 132), TextColor3 = rgb(120, 255, 90), Parent = frame })
				local place = Kit.button("PLACE", C.Green, UDim2.fromOffset(166, 36), function()
					Net.fire("Pet", "place", owned.u)
				end, 17)
				place.root.Position, place.root.Parent = UDim2.fromOffset(6, 162), frame
				local lock = Kit.button("", C.Blue, UDim2.fromOffset(80, 36), function()
					Net.fire("Pet", "lock", owned.u)
				end, 14)
				local lockIcon = Kit.icon("lock", { Position = UDim2.fromScale(0.3, 0.08), Size = UDim2.fromScale(0.4, 0.84), Parent = lock.root })
				lock.root.Position, lock.root.Parent = UDim2.fromOffset(6, 202), frame
				local gone = Kit.button("SELL", C.Red, UDim2.fromOffset(80, 36), function()
					Net.fire("Pet", "sell", owned.u)
				end, 16)
				gone.root.Position, gone.root.Parent = UDim2.fromOffset(92, 202), frame
				card = { frame = frame, cash = cash, place = place, lock = lock, icon = lockIcon }
				cards[owned.u] = card
			end
			local income = Rules.income(data, owned) * mult
			card.cash.Text = `{Format.cash(income)}/s`
			card.place.set(if owned.p then "IN PEN" else "PLACE", if owned.p then C.Orange else C.Green)
			card.lock.set("", if owned.l then C.Gold else C.Grey)
			card.frame.LayoutOrder = (if owned.p then -500 else 0) - math.floor(math.log10(income + 1) * 20)
		end
		for uid, card in cards do
			if not seen[uid] then
				card.frame:Destroy()
				cards[uid] = nil
			end
		end
		info.Text = `Pen {placed}/{Rules.slots(data)}   Bag {#data.animals}/{Config.Inventory}`
		empty.Visible = #data.animals == 0
	end
	State.onChange(draw)
	panel.onOpen = function()
		panel.visible = true
		if State.data then
			draw(State.data)
		end
	end
	return panel
end

local GLOVE_RANK = { 1, 2, 2, 3, 3, 4, 5, 5, 6, 6, 7, 8 }
-- Card colours per rarity: three stops of the sweep, and the colour of the word.
local CARD = {
	{ rgb(120, 130, 158), rgb(190, 198, 218), rgb(128, 138, 166), rgb(232, 236, 246) },
	{ rgb(18, 150, 60), rgb(120, 244, 90), rgb(30, 176, 86), rgb(150, 255, 110) },
	{ rgb(30, 80, 226), rgb(70, 200, 255), rgb(44, 110, 255), rgb(120, 220, 255) },
	{ rgb(120, 30, 240), rgb(244, 84, 250), rgb(110, 40, 255), rgb(178, 76, 255) },
	{ rgb(255, 140, 10), rgb(255, 236, 50), rgb(255, 156, 20), rgb(255, 170, 30) },
	{ rgb(210, 10, 60), rgb(255, 110, 70), rgb(224, 16, 96), rgb(255, 90, 90) },
	{ rgb(0, 130, 220), rgb(90, 255, 236), rgb(70, 90, 255), rgb(110, 246, 255) },
	{ rgb(255, 60, 150), rgb(255, 232, 120), rgb(110, 90, 255), rgb(255, 130, 236) },
}
local function gloves(gui)
	local panel = Kit.panel(gui, "Glove Shop", "glove", rgb(90, 190, 255), Vector2.new(970, 590))
	panel.fixed = true
	local scroll = Kit.scroll({ Name = "Scroll", Size = UDim2.fromScale(1, 1), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollingDirection = Enum.ScrollingDirection.X, Parent = panel.body })
	Kit.list(14, true).Parent = scroll
	Kit.pad(8, 4).Parent = scroll
	local buttons, cards, hands, twinkles = {}, {}, {}, {}
	for i, glove in Config.Gloves do
		local rank = Config.Rarities[GLOVE_RANK[i]]
		local look = CARD[GLOVE_RANK[i]]
		-- A card in the colours of its rarity: a two-tone sweep, sunbeams, a soft light behind the glove, and sparkles.
		local card = make("Frame", { Name = "Glove" .. i, LayoutOrder = i, Size = UDim2.fromOffset(292, 470), BackgroundColor3 = C.White, Parent = scroll }, { Kit.corner(5), Kit.stroke(3.5), make("UIGradient", { Rotation = 62, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, look[1]), ColorSequenceKeypoint.new(0.5, look[2]), ColorSequenceKeypoint.new(1, look[3]) }) }) })
		cards[i] = card
		local back = make("Frame", { Name = "Back", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, Parent = card })
		if Art.burst then
			make("ImageLabel", { Name = "Burst", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 220), Size = UDim2.fromOffset(620, 930), Image = Art.burst, ImageTransparency = 0.15, Parent = back })
			make("ImageLabel", { Name = "Glow", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 222), Size = UDim2.fromOffset(330, 330), Image = Art.glow, ImageColor3 = look[2]:Lerp(C.White, 0.6), ImageTransparency = 0.25, Parent = back })
		else
			Kit.rays(back, C.White, 10)
		end
		local rank6 = GLOVE_RANK[i]
		if rank6 >= 6 then
			Kit.foil(back, if rank6 >= 7 then 0.45 else 0.66)
			Kit.rim(card, 5)
			Kit.sweep(back, 3)
		elseif rank6 >= 4 then
			Kit.foil(back, 0.78)
		end
		for n, at in { { 0.84, 0.2, 26 }, { 0.14, 0.4, 16 }, { 0.9, 0.56, 18 }, { 0.2, 0.62, 12 } } do
			table.insert(twinkles, { make("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(at[1], at[2]), Size = UDim2.fromOffset(at[3], at[3]), Image = Art.star4 or "", ZIndex = 3, Parent = back }), at[3], n + i * 0.7 })
		end
		Kit.text(glove.name, 27, { Position = UDim2.fromOffset(4, 10), Size = UDim2.new(1, -8, 0, 34), Parent = card }, 4)
		local grade = Kit.text(rank.name, 22, { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 28), TextColor3 = look[4], Parent = card }, 3.5)
		grade.UIStroke.Color = look[4]:Lerp(C.Ink, 0.8)
		if rank6 >= 7 then
			Kit.prismText(grade)
		end
		local hand = make("Frame", { Name = "Hand", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 222), Size = UDim2.fromOffset(276, 276), BackgroundTransparency = 1, ZIndex = 2, Parent = card })
		if Art["glove" .. i] then
			make("ImageLabel", { Name = "Art", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = Art["glove" .. i], ScaleType = Enum.ScaleType.Fit, ZIndex = 2, Parent = hand })
		else
			local model = (Gloves.build(i))
			model:PivotTo(CFrame.Angles(math.rad(100), 0, 0) * CFrame.Angles(0, 0, 0.35))
			Kit.viewport(model, { Size = UDim2.fromScale(1, 1), ZIndex = 2 }, 12, 4).Parent = hand
		end
		hands[i] = hand
		-- The oval is as wide as its number, and the number shrinks rather than ever poking out.
		local amount = `+{Format.number(glove.power)}`
		local wide = 0
		for letter in string.gmatch(amount, ".") do
			wide += if string.find(letter, "[,.]") then 9 elseif string.find(letter, "%a") then 25 else 18
		end
		local chip = make("Frame", { Name = "Chip", Position = UDim2.fromOffset(10, 74), Size = UDim2.fromOffset(44 + wide + 20, 42), BackgroundColor3 = rgb(12, 10, 20), BackgroundTransparency = 0.25, ZIndex = 3, Parent = card }, { Kit.corner(21) })
		Kit.icon("power", { Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(34, 34), ZIndex = 3, Parent = chip })
		make("UITextSizeConstraint", { MaxTextSize = 24, Parent = Kit.text(amount, 24, { Name = "Amount", TextScaled = true, Position = UDim2.fromOffset(44, 6), Size = UDim2.new(1, -60, 1, -12), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(190, 255, 70), ZIndex = 3, Parent = chip }, 3.5) })
		-- Five clovers for luck: grey, then gold, then teal.
		local tray = make("Frame", { Name = "Clovers", Position = UDim2.fromOffset(14, 352), Size = UDim2.new(1, -28, 0, 48), BackgroundColor3 = look[1]:Lerp(C.Ink, 0.45), BackgroundTransparency = 0.25, ZIndex = 2, Parent = card }, { Kit.corner(4), Kit.stroke(2), Kit.list(7, true, Enum.HorizontalAlignment.Center) })
		for n = 1, 5 do
			local level = (if i - 1 >= n then 1 else 0) + (if i - 6 >= n then 1 else 0)
			local color = ({ rgb(190, 190, 204), rgb(255, 190, 50), rgb(70, 232, 226) })[level + 1]
			if Art.clover then
				make("ImageLabel", { LayoutOrder = n, BackgroundTransparency = 1, Size = UDim2.fromOffset(36, 36), Image = Art.clover, ImageColor3 = color, ZIndex = 3, Parent = tray })
			else
				Kit.icon("luck", { LayoutOrder = n, Size = UDim2.fromOffset(36, 36), ZIndex = 3, Parent = tray })
			end
		end
		buttons[i] = Kit.button("", C.Green, UDim2.new(1, -24, 0, 54), function()
			local data = State.data
			if data and i <= data.gloves then
				Net.fire("Glove", i)
			elseif data and i == data.gloves + 1 then
				Net.fire("Buy", "glove")
			else
				Panels.toast("Buy the glove before this one first", "bad")
			end
		end, 30)
		buttons[i].root.Size, buttons[i].root.Position, buttons[i].root.ZIndex, buttons[i].root.Parent = UDim2.new(1, -28, 0, 52), UDim2.fromOffset(14, 408), 3, card
	end
	-- The gloves bob and the sparkles blink while the shop is open.
	game:GetService("RunService").RenderStepped:Connect(function()
		if panel.root.Visible then
			local now = os.clock()
			for i, hand in hands do
				hand.Position = UDim2.new(0.5, 0, 0, 222 + math.sin(now * 2 + i) * 5)
				hand.Rotation = math.sin(now * 1.4 + i * 1.3) * 3
			end
			for _, one in twinkles do
				local s = one[2] * math.max(0, math.sin(now * 2.2 + one[3] * 1.9))
				one[1].Size = UDim2.fromOffset(s, s)
			end
		end
	end)
	-- Opens on the glove you can buy next.
	panel.focus = function()
		return buttons[math.min(#buttons, (State.data and State.data.gloves or 1) + 1)].root
	end
	panel.onOpen = function()
		scroll.CanvasPosition = Vector2.new(math.max(0, ((State.data and State.data.gloves or 1) - 2) * 306 * scroll.AbsoluteSize.X / 946), 0)
	end
	State.onChange(function(data)
		for i, button in buttons do
			cards[i].UIStroke.Color = if i == data.glove then C.White else C.Ink
			if i == data.glove then
				button.set("EQUIPPED", C.Grey)
			elseif i <= data.gloves then
				button.set("EQUIP", C.Blue)
			else
				button.set(Format.cash(Config.Gloves[i].cost), if i == data.gloves + 1 then C.Green else C.Red)
			end
		end
	end)
	return panel
end

local function potions(gui)
	local panel = Kit.panel(gui, "Potions", "potion", C.Purple, Vector2.new(760, 380))
	local have = Kit.text("", 24, { Size = UDim2.new(1, 0, 0, 32), TextColor3 = rgb(190, 130, 255), Parent = panel.body })
	local row = make("Frame", { Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 240), BackgroundTransparency = 1, Parent = panel.body }, { Kit.list(10, true, Enum.HorizontalAlignment.Center) })
	local timers = {}
	for i, potion in Config.Potions do
		local card = Kit.card(UDim2.fromOffset(136, 232), potion.color:Lerp(C.White, 0.15), potion.color:Lerp(C.Ink, 0.55), { LayoutOrder = i, Parent = row })
		Kit.rays(card, C.White, 6)
		Kit.icon(potion.icon, { Position = UDim2.fromOffset(26, 8), Size = UDim2.fromOffset(84, 84), Parent = card })
		Kit.text(potion.name, 14, { Position = UDim2.fromOffset(0, 96), Parent = card })
		Kit.text(potion.blurb, 14, { Position = UDim2.fromOffset(6, 118), Size = UDim2.new(1, -12, 0, 50), TextWrapped = true, Parent = card })
		timers[potion.key] = Kit.text("", 14, { Position = UDim2.fromOffset(0, 166), TextColor3 = rgb(140, 255, 110), Parent = card })
		local b = Kit.button(tostring(potion.cost), C.Purple, UDim2.new(1, -16, 0, 40), function()
			Net.fire("Potion", potion.key)
		end, 22, "crystal")
		b.root.Name, b.root.Position, b.root.Parent = "Buy_" .. potion.key, UDim2.fromOffset(8, 186), card
	end
	State.onChange(function(data)
		have.Text = `{Format.number(data.crystals)} crystals - win more in the Frost Cavern`
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if State.data and panel.visible then
				for key, label in timers do
					local left = (State.data.boosts[key] or 0) - State.time()
					label.Text = if left > 0 then Format.time(left) else ""
				end
			end
		end
	end)
	return panel
end

local function rebirth(gui)
	local panel = Kit.panel(gui, "Rebirth", "rebirth", C.Gold, Vector2.new(560, 400))
	Kit.icon("rebirth", { Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(170, 170), Parent = panel.body })
	local gain = Kit.text("", 25, { Position = UDim2.fromOffset(196, 14), Size = UDim2.new(1, -200, 0, 90), TextWrapped = true, TextColor3 = rgb(120, 255, 90), Parent = panel.body }, 3)
	Kit.text("Resets your cash, power and punching bag. You keep every animal, glove and pen spot.", 18, { Position = UDim2.fromOffset(196, 108), Size = UDim2.new(1, -204, 0, 76), TextWrapped = true, Parent = panel.body })
	local bar, fill = Kit.bar(UDim2.new(1, -20, 0, 34), C.Gold)
	bar.Position, bar.Parent = UDim2.fromOffset(10, 200), panel.body
	local progress = Kit.text("", 19, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = bar })
	local button = Kit.button("REBIRTH", C.Orange, UDim2.fromOffset(300, 58), function()
		Net.fire("Rebirth")
	end, 30)
	button.root.AnchorPoint, button.root.Position, button.root.Parent = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 250), panel.body
	local function draw()
		local data = State.data
		if data then
			local cost, cash = Rules.rebirthCost(data.rebirths), game:GetService("Players").LocalPlayer:GetAttribute("Cash") or data.cash
			gain.Text = `+{Config.Rebirth.Income * 100}% cash forever\n+{Config.Rebirth.Luck * 100}% luck forever`
			progress.Text = `{Format.cash(cash)} / {Format.cash(cost)}`
			fill(cash / cost)
			button.set("REBIRTH", if cash >= cost then C.Orange else C.Grey)
		end
	end
	panel.onOpen = draw
	task.spawn(function()
		while true do
			task.wait(0.5)
			if panel.visible then
				draw()
			end
		end
	end)
	return panel
end

local function describe(reward): (string, string)
	if reward.crate then
		return "crate", `{reward.crate} Egg`
	elseif reward.crystals then
		return "crystal", `{reward.crystals} Crystals`
	elseif reward.lucky then
		return "lucky", `{reward.lucky} Lucky`
	elseif reward.power then
		return "power", `{reward.power}m Power`
	end
	return "cash", `{reward.cash}m Cash`
end

local function rewards(gui)
	local panel = Kit.panel(gui, "Rewards", "gift", C.Purple, Vector2.new(760, 470))
	local gift = Kit.card(UDim2.new(1, 0, 0, 104), rgb(200, 70, 255), rgb(96, 20, 170), { Parent = panel.body })
	Kit.icon("gift", { Position = UDim2.fromOffset(14, 8), Size = UDim2.fromOffset(88, 88), Parent = gift })
	Kit.text("FREE GIFT", 30, { Position = UDim2.fromOffset(116, 14), Size = UDim2.fromOffset(320, 38), TextXAlignment = Enum.TextXAlignment.Left, Parent = gift }, 3)
	Kit.text("Cash, power and a crystal every 10 minutes", 17, { Position = UDim2.fromOffset(116, 56), Size = UDim2.fromOffset(420, 24), TextXAlignment = Enum.TextXAlignment.Left, Parent = gift })
	local claim = Kit.button("CLAIM", C.Green, UDim2.fromOffset(170, 60), function()
		Net.fire("Claim", "gift")
	end, 26)
	claim.root.Name, claim.root.Position, claim.root.Parent = "ClaimGift", UDim2.new(1, -186, 0, 22), gift
	Kit.text("DAILY REWARDS", 24, { Position = UDim2.fromOffset(0, 114), Parent = panel.body })
	local row = make("Frame", { Position = UDim2.fromOffset(0, 148), Size = UDim2.new(1, 0, 0, 150), BackgroundTransparency = 1, Parent = panel.body }, { Kit.list(8, true, Enum.HorizontalAlignment.Center) })
	local days = {}
	for i, reward in Config.Daily do
		local icon, words = describe(reward)
		local card = Kit.card(UDim2.fromOffset(96, 146), if i == 7 then C.Gold else C.Blue, if i == 7 then C.Orange else rgb(20, 70, 170), { LayoutOrder = i, Parent = row })
		Kit.text(`DAY {i}`, 17, { Position = UDim2.fromOffset(0, 4), Parent = card })
		Kit.icon(icon, { Position = UDim2.fromOffset(18, 30), Size = UDim2.fromOffset(60, 60), Parent = card })
		Kit.text(words, 13, { Position = UDim2.fromOffset(0, 92), Parent = card })
		days[i] = Kit.button("", C.Grey, UDim2.new(1, -12, 0, 30), function()
			Net.fire("Claim", "daily")
		end, 14)
		days[i].root.Name, days[i].root.Position, days[i].root.Parent = "Day" .. i, UDim2.fromOffset(6, 112), card
	end
	local box = make("TextBox", { Name = "Code", Position = UDim2.fromOffset(120, 316), Size = UDim2.fromOffset(300, 48), BackgroundColor3 = C.SlateDark, Text = "", PlaceholderText = "Type a code", FontFace = Kit.Round, TextSize = 22, TextColor3 = C.White, ClearTextOnFocus = false, Parent = panel.body }, { Kit.corner(6), Kit.stroke(3) })
	local redeem = Kit.button("REDEEM", C.Blue, UDim2.fromOffset(170, 48), function()
		if box.Text ~= "" then
			Net.fire("Code", string.sub(box.Text, 1, 30))
			box.Text = ""
		end
	end, 22)
	redeem.root.Position, redeem.root.Parent = UDim2.fromOffset(434, 316), panel.body
	local function draw()
		local data = State.data
		if not data then
			return
		end
		local left = data.giftAt - State.time()
		claim.set(if left > 0 then Format.time(left) else "CLAIM", if left > 0 then C.Grey else C.Green)
		local today = State.time() // 86400
		local claimed = data.daily.day >= today
		local nextDay = if data.daily.day >= today - 1 then data.daily.count % #Config.Daily + 1 else 1
		for i, day in days do
			local done = if claimed then i <= data.daily.count else (data.daily.day == today - 1 and nextDay > 1 and i < nextDay)
			day.set(if done then "DONE" elseif i == nextDay and not claimed then "CLAIM" elseif i == nextDay then "NEXT" else "...", if i == nextDay and not claimed then C.Green else C.Grey)
		end
	end
	panel.onOpen = draw
	State.onChange(draw)
	task.spawn(function()
		while true do
			task.wait(1)
			if panel.visible then
				draw()
			end
		end
	end)
	return panel
end

local function settings(gui)
	local panel = Kit.panel(gui, "Settings", "settings", C.Grey, Vector2.new(480, 420))
	Kit.list(9).Parent = panel.body
	for i, item in { { "sound", "Sound effects" }, { "music", "Music" }, { "reduced", "Less shake and flashing" }, { "vibration", "Controller vibration" }, { "fast", "Performance mode" } } do
		local row = Kit.card(UDim2.new(1, 0, 0, 56), C.SlateDark, C.SlateDark, { LayoutOrder = i, Parent = panel.body })
		Kit.text(item[2], 21, { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -140, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		local toggle = Kit.button("ON", C.Green, UDim2.fromOffset(96, 44), function()
			Net.fire("Setting", item[1], not State.setting(item[1]))
		end, 21)
		toggle.root.Position, toggle.root.Parent = UDim2.new(1, -108, 0, 6), row
		State.onChange(function(data)
			toggle.set(if data.settings[item[1]] then "ON" else "OFF", if data.settings[item[1]] then C.Green else C.Red)
		end)
	end
	return panel
end

function Panels.build(gui)
	local open = {}
	local made = { Odds = odds(gui), Shop = shop(gui, open), Index = index(gui), Animals = animals(gui), Gloves = gloves(gui), Potions = potions(gui), Rebirth = rebirth(gui), Rewards = rewards(gui), Settings = settings(gui) }
	made.Sell = made.Animals
	for name, panel in made do
		open[name] = function()
			if panel.visible then
				panel.close()
			else
				panel.open()
			end
		end
	end
	Panels.made = made
	return open
end

return Panels
