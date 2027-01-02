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

local function heading(words, order, a, b)
	local label = Kit.text(`-- {words} --`, 32, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, if order == 1 then 58 else 42), TextYAlignment = if order == 1 then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center }, 3.5)
	Kit.gradient(a, b).Parent = label
	return label
end

-- A buy button that shows the live price, or SOON until the item exists on Roblox.
local function buyButton(kind, item, size, textSize)
	local ids = if kind == "pass" then StoreIds.passes else StoreIds.products
	local prices = StoreIds.prices[if kind == "pass" then "passes" else "products"] or {}
	local ready = ids[item.key] ~= nil
	local button
	button = Kit.button(if ready then `{ROBUX} {prices[item.key] or item.price}` else "SOON", if ready then C.Green else C.Grey, size, function()
		if ready then
			Net.fire("Prompt", kind, item.key)
		else
			Panels.toast("This isn't on sale yet. Check back soon!", "info")
		end
	end, textSize or 24)
	button.root.Name = "Buy_" .. item.key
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
	local panel = Kit.panel(gui, "Winter Shop", "shop", C.Green, Vector2.new(800, 560), true)
	panel.side = true
	local cheapest = nil
	-- A controller starts on the smallest purchase, so a stray press never lands on the biggest one.
	panel.focus = function()
		return if cheapest and cheapest.Parent.Visible then cheapest else nil
	end
	panel.body.Position, panel.body.Size = UDim2.fromOffset(12, 80), UDim2.new(1, -24, 1, -88)
	local scroll = Kit.scroll({ Name = "Scroll", Size = UDim2.fromScale(1, 1), Parent = panel.body })
	local list = Kit.list(14)
	list.Parent = scroll
	Kit.pad(8, 6).Parent = scroll
	local anchors = {}
	local function section(key, object)
		anchors[key] = object
		object.Parent = scroll
	end

	section("Featured", heading("FEATURED", 1, rgb(255, 250, 120), rgb(255, 190, 30)))
	-- Snowglobe Egg
	local crate = Kit.card(UDim2.new(1, -8, 0, 292), rgb(28, 116, 214), rgb(14, 40, 120), { Name = "Crate", LayoutOrder = 2, Parent = scroll })
	Kit.rays(crate, rgb(150, 220, 255), 9)
	for i = 1, 26 do -- falling snow
		local s = 5 + i % 4 * 3
		make("Frame", { Position = UDim2.fromScale((i * 0.618) % 1, (i * 0.377) % 1), Size = UDim2.fromOffset(s, s), BackgroundColor3 = C.White, BackgroundTransparency = 0.35, Parent = crate }, { Kit.corner(8) })
	end
	Kit.winter(crate, 750, false, 580)
	local tag = Kit.card(UDim2.fromOffset(126, 36), C.White, C.White, { Position = UDim2.fromOffset(14, 34), Rotation = -4, ZIndex = 7, Parent = crate })
	tag.UIGradient:Destroy()
	Kit.rainbow().Parent = tag
	Kit.text("WINTER", 22, { Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = tag })
	Kit.text(Config.Crate.name, 34, { Position = UDim2.fromOffset(150, 30), Size = UDim2.fromOffset(420, 42), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 7, Parent = crate }, 4)
	Kit.text("One random winter animal in each egg", 17, { Position = UDim2.fromOffset(152, 70), Size = UDim2.fromOffset(420, 22), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(196, 234, 255), Parent = crate })
	Kit.icon("crate", { Position = UDim2.fromOffset(12, 96), Size = UDim2.fromOffset(120, 126), Parent = crate })
	for i, item in Config.Crate.list do
		local w = 74 + i * 5
		local rare = Config.Rarities[Animals.ById[item.id].rarity]
		local slot = make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(132 + (i - 1) * 84 + i * i * 2.2, 224), Size = UDim2.fromOffset(w, w + 14), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.45, Parent = crate }, { Kit.corner(5), Kit.stroke(3, if i == 6 then C.Gold else C.Ink) })
		pet(item.id, 1, { Parent = slot })
		Kit.text(`{item.chance}%`, 19, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, 0), Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = rare.color, Parent = slot })
	end
	for i, key in { "crate10", "crate3", "crate1" } do
		local item = find(Config.Products, key)
		local w = ({ 250, 220, 180 })[i]
		local b = buyButton("product", item, UDim2.fromOffset(w, 44), 25)
		b.root.Position = UDim2.fromOffset(({ 38, 300, 532 })[i], 232)
		b.root.Parent = crate
		cheapest = b.root -- the list runs from 10 crates down to 1
		Kit.text(if item.count == 1 then "1 egg" else `{item.count} eggs`, 14, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -3), ZIndex = 3, Parent = b.root })
	end
	local blocked = Kit.text("Eggs aren't sold in your region. Win crystals in the Frost Cavern and trade them for eggs instead!", 19, { Name = "Blocked", LayoutOrder = 2, Size = UDim2.new(1, -40, 0, 50), TextWrapped = true, TextColor3 = rgb(170, 224, 255), Visible = false, Parent = scroll })

	-- Frost Pack
	local pack = Kit.card(UDim2.new(1, -8, 0, 188), rgb(214, 34, 60), rgb(118, 10, 40), { Name = "FrostPack", LayoutOrder = 3, Parent = scroll })
	Kit.text("FROST PACK", 34, { Position = UDim2.fromOffset(18, 8), Size = UDim2.fromOffset(300, 42), TextXAlignment = Enum.TextXAlignment.Left, Parent = pack }, 4)
	Kit.text("ONE PER PLAYER", 16, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 18), Size = UDim2.fromOffset(200, 22), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Gold, Parent = pack })
	local items = { { "z3r2", "BIG FROSTED", "Frost Fox", C.Cyan }, { "cash", "1 HOUR", "of cash", C.Green }, { "power", "1 HOUR", "of power", C.Red }, { "lucky", "x3", "Lucky Punches", C.Purple } }
	for i, item in items do
		local slot = Kit.card(UDim2.fromOffset(112, 122), item[4]:Lerp(C.White, 0.1), item[4]:Lerp(C.Ink, 0.45), { Position = UDim2.fromOffset(18 + (i - 1) * 124, 54), Parent = pack })
		if i == 1 then
			pet("z3r2", 3, { Size = UDim2.new(1, 0, 0, 76), Parent = slot })
		else
			Kit.icon(item[1], { Position = UDim2.fromOffset(22, 6), Size = UDim2.fromOffset(68, 68), Parent = slot })
		end
		Kit.text(item[2], 16, { Position = UDim2.fromOffset(0, 74), Parent = slot })
		Kit.text(item[3], 14, { Position = UDim2.fromOffset(0, 95), Parent = slot })
	end
	local packBuy = buyButton("product", find(Config.Products, "frostpack"), UDim2.fromOffset(212, 66), 34)
	packBuy.root.Position = UDim2.fromOffset(528, 84)
	packBuy.root.Parent = pack

	-- The free gift is here too, whenever it is ready.
	local free = Kit.button("FREE GIFT IS READY!  CLAIM", C.Green, UDim2.new(1, -8, 0, 54), function()
		open.Rewards()
	end, 26, "gift")
	free.root.Name, free.root.LayoutOrder, free.root.Parent = "Free", -1, scroll
	State.onChange(function(data)
		free.root.Visible = data.giftAt <= State.time() or data.daily.day < State.time() // 86400
	end)

	section("Passes", heading("GAME PASSES", 4, rgb(255, 180, 240), rgb(220, 60, 220)))
	local passes = make("Frame", { Name = "Passes", LayoutOrder = 5, Size = UDim2.new(1, -8, 0, 4 * 146), BackgroundTransparency = 1, Parent = scroll }, { Kit.grid(370, 134, 12) })
	local passButtons = {}
	for i, pass in Config.Passes do
		local card = Kit.card(UDim2.fromOffset(370, 134), pass.color:Lerp(C.White, 0.12), pass.color:Lerp(C.Ink, 0.35), { LayoutOrder = i, ClipsDescendants = true, Parent = passes })
		Kit.rays(card, C.White, 7, { Position = UDim2.fromScale(-0.32, 0) })
		Kit.icon(pass.icon, { Position = UDim2.fromOffset(8, 16), Size = UDim2.fromOffset(100, 100), Parent = card })
		Kit.text(pass.name, 27, { Position = UDim2.fromOffset(116, 8), Size = UDim2.fromOffset(246, 34), Parent = card }, 3)
		Kit.text(pass.blurb, 16, { Position = UDim2.fromOffset(116, 40), Size = UDim2.fromOffset(246, 42), TextWrapped = true, Parent = card })
		passButtons[pass.key] = buyButton("pass", pass, UDim2.fromOffset(236, 40), 24)
		passButtons[pass.key].root.Position = UDim2.fromOffset(121, 86)
		passButtons[pass.key].root.Parent = card
	end

	local looks = { Lucky = { "LUCKY PUNCHES", "lucky", rgb(120, 60, 240), rgb(255, 90, 230) }, Power = { "POWER", "power", rgb(255, 80, 70), rgb(140, 10, 50) }, Cash = { "CASH", "cash", rgb(60, 220, 90), rgb(10, 110, 60) } }
	for s, key in { "Lucky", "Power", "Cash" } do
		local look = looks[key]
		section(key, heading(look[1], s * 10, look[3]:Lerp(C.White, 0.6), look[4]:Lerp(C.White, 0.2)))
		if key == "Lucky" then
			local info = make("Frame", { LayoutOrder = s * 10 + 1, Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Name = "LuckyInfo", Parent = scroll })
			Kit.text("Adds 3 more luck reels to a punch", 18, { Size = UDim2.new(1, -160, 1, 0), Parent = info })
			local see = Kit.button("SEE ODDS", C.Blue, UDim2.fromOffset(140, 36), function()
				open.Odds()
			end, 18)
			see.root.Position = UDim2.new(1, -156, 0, 2)
			see.root.Parent = info
		end
		local row = make("Frame", { Name = key, LayoutOrder = s * 10 + 2, Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 1, Parent = scroll }, { Kit.list(12, true, Enum.HorizontalAlignment.Center) })
		local list2 = {}
		for _, product in Config.Products do
			if product.section == key then
				table.insert(list2, product)
			end
		end
		for i, product in list2 do
			local w = 752 / #list2 - 12
			local card = Kit.card(UDim2.fromOffset(w, 190), look[3], look[4], { LayoutOrder = i, Parent = row })
			Kit.rays(card, C.White, 8)
			Kit.icon(if product.key == "server" then "luck" else look[2], { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(72 + i * 6, 72 + i * 6), Parent = card })
			Kit.text(product.name, if #list2 == 4 then 18 else 23, { Position = UDim2.fromOffset(0, 98), Parent = card })
			Kit.text(product.blurb, 14, { Position = UDim2.fromOffset(8, 120), Size = UDim2.new(1, -16, 0, 32), TextWrapped = true, Parent = card })
			local b = buyButton("product", product, UDim2.new(1, -20, 0, 36), 22)
			b.root.Position = UDim2.fromOffset(10, 146)
			b.root.Parent = card
		end
	end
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
		local group = if tab == 1 then crate else scroll:FindFirstChild(tabs[tab])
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
	-- Quick links down the side
	local side = make("Frame", { Name = "Side", Position = UDim2.new(1, 14, 0, 70), Size = UDim2.fromOffset(92, 480), BackgroundTransparency = 1, Parent = panel.root }, { Kit.list(8), make("UIScale", {}) })
	for i, item in { { "Featured", "crate" }, { "Passes", "crown" }, { "Lucky", "lucky" }, { "Power", "power" }, { "Cash", "cash" } } do
		local b = make("TextButton", { Name = item[1], Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(88, 86), LayoutOrder = i, Selectable = false, Parent = side })
		Kit.icon(item[2], { Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(64, 64), Parent = b })
		Kit.text(item[1], 18, { Position = UDim2.fromOffset(-10, 56), Size = UDim2.new(1, 20, 0, 26), Parent = b })
		b.Activated:Connect(function()
			jump(item[1])
		end)
	end
	Kit.hint(panel.root, "panel", Enum.KeyCode.ButtonL1, { Position = UDim2.new(1, 34, 1, -22), Size = 42 })
	Kit.hint(panel.root, "panel", Enum.KeyCode.ButtonR1, { Position = UDim2.new(1, 84, 1, -22), Size = 42 })
	Kit.onLayout(function(compact)
		side.Position = UDim2.new(1, 14, 0, if compact then -12 else 70)
		side.UIListLayout.Padding = UDim.new(0, if compact then -4 else 8)
		side.UIScale.Scale = if compact then 0.84 else 1
	end)
	State.onChange(function(data)
		crate.Visible, blocked.Visible = not State.restricted, State.restricted
		scroll.Lucky.Visible, scroll.LuckyInfo.Visible = not State.restricted, not State.restricted
		anchors.Lucky.Visible = not State.restricted
		pack.Visible = not data.bought.frostpack
		for key, button in passButtons do
			if data.passes[key] then
				button.set("OWNED", C.Grey)
			end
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
	local panel = Kit.panel(gui, "Index", "index", C.Blue, Vector2.new(760, 540))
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
		for n, at in { { 0.84, 0.2, 26 }, { 0.14, 0.4, 16 }, { 0.9, 0.56, 18 }, { 0.2, 0.62, 12 } } do
			table.insert(twinkles, { make("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(at[1], at[2]), Size = UDim2.fromOffset(at[3], at[3]), Image = Art.star4 or "", ZIndex = 3, Parent = back }), at[3], n + i * 0.7 })
		end
		Kit.text(glove.name, 27, { Position = UDim2.fromOffset(4, 10), Size = UDim2.new(1, -8, 0, 34), Parent = card }, 4)
		local grade = Kit.text(rank.name, 22, { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 28), TextColor3 = look[4], Parent = card }, 3.5)
		grade.UIStroke.Color = look[4]:Lerp(C.Ink, 0.8)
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
	local panel = Kit.panel(gui, "Rewards", "gift", C.Purple, Vector2.new(760, 470), true)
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
