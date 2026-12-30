--!strict
-- Every menu. Each one redraws from State, so what you see is always what the server has.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Eggs = require(Shared.Eggs)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Rules = require(Shared.Rules)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.Controllers.State)

local Panels = {}
local make, C = Kit.make, Kit.Color
local LEFT = Enum.TextXAlignment.Left

local function affordable(d: Rules.Data): number
	local count = if d.cash >= Rules.rebirthCost(d.rebirths) then 1 else 0
	for _, info in Config.Upgrades do
		count += if d.cash >= Rules.upgradeCost(info, Rules.level(d, info.key)) then 1 else 0
	end
	local shovel, zone = Config.Shovels[d.shovel + 1], Config.Zones[d.zones + 1]
	count += if shovel and d.cash >= shovel.cost then 1 else 0
	return count + if zone and d.cash >= zone.cost then 1 else 0
end

-- Redraws when the panel opens and whenever the save changes while it is open.
local function live(panel: Kit.Panel, draw: (State.Snapshot) -> ())
	panel.onOpen = function()
		if State.now then
			draw(State.now)
		end
	end
	State.onChange(function(snapshot)
		if panel.isOpen() then
			draw(snapshot)
		end
	end)
	-- Cash changes every second, so only redraw when it makes something newly affordable.
	task.spawn(function()
		local last = -1
		while true do
			task.wait(0.5)
			local now = State.now
			if now and panel.isOpen() then
				local count = affordable(now.data)
				if last ~= -1 and count ~= last then
					draw(now)
				end
				last = count
			else
				last = -1
			end
		end
	end)
end

local function content(body: Frame, top: number): Frame
	return make("Frame", { Name = "Content", Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 1, -top), BackgroundTransparency = 1, Parent = body })
end

-- Keeps the scroll position when a list is rebuilt.
local function keepScroll(parent: Frame): Vector2
	local old = parent:FindFirstChildOfClass("ScrollingFrame")
	return if old then old.CanvasPosition else Vector2.zero
end

local function listIn(parent: Frame, at: Vector2): ScrollingFrame
	local scroll = Kit.scroll({ Size = UDim2.fromScale(1, 1), Parent = parent })
	make("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = scroll })
	Kit.pad(6, 6).Parent = scroll
	task.defer(function()
		scroll.CanvasPosition = at
	end)
	return scroll
end

local function shop(gui: Instance): Kit.Panel
	local panel = Kit.panel(gui, "Shop", C.Orange, Vector2.new(780, 520))
	local tab = 1
	local area = content(panel.body, 60)

	local function row(parent: Instance, order: number, icon: ViewportFrame, title: string, sub: string, change: string): Frame
		local card = Kit.card(UDim2.new(1, -14, 0, 84), C.White, { LayoutOrder = order, Parent = parent })
		icon.Size = UDim2.fromOffset(74, 74)
		icon.Position = UDim2.fromOffset(8, 5)
		icon.Parent = card
		Kit.text(title, 25, { Position = UDim2.fromOffset(94, 8), Size = UDim2.new(1, -290, 0, 28), TextXAlignment = LEFT }).Parent = card
		Kit.text(sub, 17, { Position = UDim2.fromOffset(94, 34), Size = UDim2.new(1, -290, 0, 20), TextXAlignment = LEFT, TextColor3 = Color3.fromRGB(122, 104, 110) }).Parent = card
		Kit.text(change, 19, { Position = UDim2.fromOffset(94, 54), Size = UDim2.new(1, -290, 0, 22), TextXAlignment = LEFT, TextColor3 = Color3.fromRGB(44, 140, 62) }).Parent = card
		return card
	end
	local function buyButton(card: Frame, text: string, enabled: boolean, onClick: () -> ())
		local button = Kit.button(text, C.Green, UDim2.fromOffset(168, 56), onClick, 22)
		button.root.Position = UDim2.new(1, -180, 0, 13)
		button.set(text, C.Green, enabled)
		button.root.Parent = card
	end

	local function draw(snapshot: State.Snapshot)
		local d = snapshot.data
		local at = keepScroll(area)
		Kit.clear(area)
		local list = listIn(area, at)
		if tab == 1 then
			for tier, info in Config.Shovels do
				local owned, isNext = tier <= d.shovel, tier == d.shovel + 1
				local sub = if tier == d.shovel then "In your hand" elseif owned then "Replaced" else `{info.power} power per hit`
				local change = if isNext then `Power {Config.Shovels[d.shovel].power} to {info.power}` else ""
				local card = row(list, if isNext then 0 elseif tier == d.shovel then 1 elseif owned then 40 - tier else tier + 1, Icons.shovel(tier), info.name, sub, change)
				if owned then
					buyButton(card, if tier == d.shovel then "Equipped" else "Owned", false, function() end)
				elseif isNext then
					buyButton(card, Format.cash(info.cost), d.cash >= info.cost, function()
						Net.fire("Buy", "shovel")
					end)
				else
					buyButton(card, `Needs {Config.Shovels[tier - 1].name}`, false, function() end)
				end
			end
		elseif tab == 2 then
			for i, info in Config.Upgrades do
				local level = Rules.level(d, info.key)
				local full = level >= info.max
				local cost = Rules.upgradeCost(info, level)
				local change = if full then Rules.upgradeText(info.key, level) else `{Rules.upgradeText(info.key, level)} to {Rules.upgradeText(info.key, level + 1)}`
				local card = row(list, i, Icons.get(info.key), `{info.name}  {level}/{info.max}`, info.blurb, change)
				buyButton(card, if full then "Maxed" else Format.cash(cost), not full and d.cash >= cost, function()
					Net.fire("Buy", info.key)
				end)
			end
		else
			for i, info in Config.Zones do
				local card = row(list, i, Icons.egg(Eggs.idFor(i, 5)), info.name, `Eggs earn x{Format.number(info.incomeMult)}`, `{Format.number(info.hp)} toughness`)
				if i <= d.zones then
					buyButton(card, "Unlocked", false, function() end)
				elseif i == d.zones + 1 then
					buyButton(card, Format.cash(info.cost), d.cash >= info.cost, function()
						Net.fire("Buy", "zone")
					end)
				else
					buyButton(card, "Locked", false, function() end)
				end
			end
		end
	end
	local pick = Kit.tabs(panel.body, { "Shovels", "Upgrades", "Zones" }, C.Orange, function(n)
		tab = n
		area:ClearAllChildren()
		if State.now then
			draw(State.now)
		end
	end)
	live(panel, draw)
	pick(1)
	return panel
end

local function eggs(gui: Instance): Kit.Panel
	local panel = Kit.panel(gui, "My Eggs", C.Green, Vector2.new(820, 530))
	local gridArea = make("Frame", { Size = UDim2.new(1, -270, 1, -62), BackgroundTransparency = 1, Parent = panel.body })
	local side = Kit.card(UDim2.new(0, 250, 1, 0), C.White, { Position = UDim2.new(1, -250, 0, 0), Parent = panel.body })
	local selected: string? = nil
	local confirming = false

	local best = Kit.button("Place best", C.Blue, UDim2.fromOffset(180, 50), function()
		Net.fire("Bulk", "best")
	end)
	best.root.Position = UDim2.new(0, 6, 1, -50)
	best.root.Parent = panel.body
	local sell = Kit.button("Sell stored", C.Red, UDim2.fromOffset(310, 50), function() end)
	sell.root.Position = UDim2.new(0, 200, 1, -50)
	sell.root.Parent = panel.body

	local draw: (State.Snapshot) -> ()
	local function storedValue(d: Rules.Data, missing: { [string]: boolean }): (number, number)
		local total, count = 0, 0
		for _, egg in d.eggs do
			if not egg.s and not egg.l and not missing[egg.u] then
				total += Rules.sellValue(egg.i, egg.g)
				count += 1
			end
		end
		return total * Rules.multiplier(d), count
	end
	sell.root.Activated:Connect(function()
		local now = State.now
		if not now then
			return
		end
		local total, count = storedValue(now.data, now.missing)
		if count == 0 then
			return
		end
		if confirming then
			confirming = false
			Net.fire("Bulk", "sellStored")
		else
			confirming = true
			sell.set(`Tap again: {count} for {Format.cash(total)}`, C.Red, true)
			task.delay(3, function()
				if confirming and State.now then
					confirming = false
					draw(State.now)
				end
			end)
		end
	end)

	local function drawSide(d: Rules.Data, missing: { [string]: boolean })
		Kit.clear(side)
		local egg: Rules.OwnedEgg? = nil
		for _, item in d.eggs do
			if item.u == selected then
				egg = item
			end
		end
		if not egg then
			Kit.text(if #d.eggs == 0 then "No eggs yet. Dig in the pit, then carry them home." else "Pick an egg to manage it.", 21, { Size = UDim2.new(1, -30, 1, 0), Position = UDim2.fromOffset(15, 0), TextWrapped = true }).Parent = side
			return
		end
		local info = Eggs.get(egg.i)
		local rarity = Config.Rarities[info.rarity]
		Icons.egg(egg.i, egg.g, { Size = UDim2.fromOffset(150, 150), Position = UDim2.new(0.5, -75, 0, 4) }).Parent = side
		Kit.text((if egg.g then "Golden " else "") .. info.name, 21, { Position = UDim2.fromOffset(8, 154), Size = UDim2.new(1, -16, 0, 44), TextWrapped = true }).Parent = side
		Kit.text(rarity.name, 22, { Position = UDim2.fromOffset(0, 198), TextColor3 = rarity.color }, 3).Parent = side
		Kit.text(`{Format.cash(Rules.eggIncome(egg.i, egg.g) * Rules.multiplier(d))}/s`, 21, { Position = UDim2.fromOffset(0, 224), TextColor3 = Color3.fromRGB(44, 140, 62) }).Parent = side
		if missing[egg.u] then
			Kit.text("Being stolen! Catch the thief.", 21, { Position = UDim2.fromOffset(12, 270), Size = UDim2.new(1, -24, 0, 60), TextWrapped = true, TextColor3 = C.Red }).Parent = side
			return
		end
		local uid = egg.u
		for i, item in {
			{ if egg.s then "Store" else "Put on stand", C.Blue, if egg.s then "store" else "place" },
			{ if egg.l then "Unlock" else "Lock", C.Purple, "lock" },
			{ `Sell {Format.cash(Rules.sellValue(egg.i, egg.g) * Rules.multiplier(d))}`, C.Red, "sell" },
		} do
			local button = Kit.button(item[1] :: string, item[2] :: Color3, UDim2.new(1, -28, 0, 46), function()
				Net.fire("Egg", item[3], uid)
			end, 20)
			button.root.Position = UDim2.fromOffset(14, 260 + (i - 1) * 54)
			button.root.Parent = side
		end
	end

	draw = function(snapshot: State.Snapshot)
		local d = snapshot.data
		local at = keepScroll(gridArea)
		Kit.clear(gridArea)
		local scroll = Kit.scroll({ Size = UDim2.fromScale(1, 1), Parent = gridArea })
		make("UIGridLayout", { CellSize = UDim2.fromOffset(112, 128), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
		Kit.pad(6, 6).Parent = scroll
		task.defer(function()
			scroll.CanvasPosition = at
		end)
		local sorted = table.clone(d.eggs)
		table.sort(sorted, function(a: Rules.OwnedEgg, b: Rules.OwnedEgg): boolean
			local x, y = Rules.eggIncome(a.i, a.g), Rules.eggIncome(b.i, b.g)
			return if x == y then a.u < b.u else x > y
		end)
		for i, egg in sorted do
			local rarity = Config.Rarities[Eggs.get(egg.i).rarity]
			local card = make("TextButton", { Text = "", AutoButtonColor = false, LayoutOrder = i, BackgroundColor3 = rarity.color:Lerp(C.White, 0.55), Parent = scroll }, {
				Kit.corner(),
				Kit.stroke(if egg.u == selected then 5 else 3, if egg.u == selected then C.Orange else nil),
			})
			Icons.egg(egg.i, egg.g, { Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(14, 2) }).Parent = card
			Kit.text(rarity.name, 14, { Position = UDim2.fromOffset(0, 84) }).Parent = card
			local status = if snapshot.missing[egg.u] then "Stolen!" elseif egg.l then "Locked" elseif egg.s then "On stand" else "Stored"
			Kit.text(status, 15, { Position = UDim2.fromOffset(0, 103), TextColor3 = if egg.s then Color3.fromRGB(30, 116, 48) else Color3.fromRGB(122, 90, 60) }).Parent = card
			card.Activated:Connect(function()
				selected = egg.u
				if State.now then
					draw(State.now)
				end
			end)
		end
		if not confirming then
			local total, count = storedValue(d, snapshot.missing)
			sell.set(if count == 0 then "Nothing stored to sell" else `Sell {count} stored: {Format.cash(total)}`, C.Red, count > 0)
		end
		panel.title.Text = `My Eggs  {#d.eggs}`
		drawSide(d, snapshot.missing)
	end
	live(panel, draw)
	return panel
end

local function index(gui: Instance): Kit.Panel
	local panel = Kit.panel(gui, "Egg Index", C.Blue, Vector2.new(820, 530))
	local zone = 1
	local area = content(panel.body, 60)
	local function draw(snapshot: State.Snapshot)
		local d = snapshot.data
		Kit.clear(area)
		local found, pages = Rules.indexCount(d)
		local bonus = math.floor((Config.IndexBonus.PerEgg * found + Config.IndexBonus.PerPage * pages) * 100 + 0.5)
		Kit.text(`{found}/{#Eggs.List} found. Cash bonus +{bonus}%. Finish a page for +10%.`, 19, { Size = UDim2.new(1, 0, 0, 24) }).Parent = area
		local grid = make("Frame", { Position = UDim2.fromOffset(4, 34), Size = UDim2.new(1, -8, 1, -34), BackgroundTransparency = 1, Parent = area }, {
			make("UIGridLayout", { CellSize = UDim2.fromOffset(182, 158), CellPadding = UDim2.fromOffset(14, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local luck = Rules.luck(d)
		for rarity, info in Config.Rarities do
			local id = Eggs.idFor(zone, rarity)
			local count = d.index[id]
			local card = Kit.card(UDim2.new(), if count then info.color:Lerp(C.White, 0.6) else C.Sand, { LayoutOrder = rarity, Parent = grid })
			Icons.egg(id, false, { Size = UDim2.fromOffset(92, 92), Position = UDim2.new(0.5, -46, 0, 2) }, count == nil).Parent = card
			Kit.text(if count then Eggs.get(id).name else "Not found", 16, { Position = UDim2.fromOffset(0, 94) }).Parent = card
			Kit.text(info.name, 18, { Position = UDim2.fromOffset(0, 112), TextColor3 = info.color }, 2.5).Parent = card
			Kit.text(`1 in {Format.number(math.max(1, math.floor(1 / Rules.chance(luck, rarity) + 0.5)))}{if count then `  x{count}` else ""}`, 15, { Position = UDim2.fromOffset(0, 135) }).Parent = card
		end
	end
	local names = {}
	for i, info in Config.Zones do
		names[i] = string.split(info.name, " ")[1]
	end
	local pick = Kit.tabs(panel.body, names, C.Blue, function(n)
		zone = n
		if State.now then
			draw(State.now)
		end
	end)
	live(panel, draw)
	pick(1)
	return panel
end

local function rebirth(gui: Instance): Kit.Panel
	local panel = Kit.panel(gui, "Rebirth", C.Purple, Vector2.new(700, 480))
	local area = content(panel.body, 0)
	local button = Kit.button("Rebirth", C.Purple, UDim2.fromOffset(320, 62), function()
		Net.fire("Rebirth")
	end, 27)
	button.root.AnchorPoint = Vector2.new(0.5, 1)
	button.root.Position = UDim2.new(0.5, 0, 1, 0)
	button.root.Parent = panel.body
	live(panel, function(snapshot)
		local d = snapshot.data
		local cost = Rules.rebirthCost(d.rebirths)
		Kit.clear(area)
		Kit.text(`You have {d.rebirths} {if d.rebirths == 1 then "rebirth" else "rebirths"}`, 24, {}).Parent = area
		for i, side in {
			{ "You gain", C.Green, `Cash x{1 + Config.Rebirth.Income * (d.rebirths + 1)} (now x{1 + Config.Rebirth.Income * d.rebirths})\n+10% luck, forever` },
			{ "You keep", C.Blue, "All your eggs\nEgg stands and shield\nZones, Index, rewards" },
			{ "You lose", C.Red, "Cash\nYour shovel\nSpeed, luck, bag, boots" },
		} do
			local card = Kit.card(UDim2.new(1 / 3, -12, 0, 216), C.White, { Position = UDim2.new((i - 1) / 3, 6, 0, 44), Parent = area })
			Kit.text(side[1] :: string, 26, { Position = UDim2.fromOffset(0, 14), TextColor3 = side[2] }, 3).Parent = card
			Kit.text(side[3] :: string, 20, { Position = UDim2.fromOffset(10, 52), Size = UDim2.new(1, -20, 1, -62), TextWrapped = true, LineHeight = 1.25 }).Parent = card
		end
		local ready = d.cash >= cost
		button.set(if ready then `Rebirth for {Format.cash(cost)}` else `Costs {Format.cash(cost)}`, C.Purple, ready)
	end)
	return panel
end

local function rewards(gui: Instance): Kit.Panel
	local panel = Kit.panel(gui, "Rewards", Color3.fromRGB(240, 170, 40), Vector2.new(800, 530))
	local tab = 1
	local area = content(panel.body, 60)
	local function draw(snapshot: State.Snapshot)
		local d = snapshot.data
		local at = keepScroll(area)
		Kit.clear(area)
		if tab == 1 then
			local claimed = d.daily.day >= snapshot.today
			local nextDay = d.daily.count % #Config.Daily + 1
			local done = if claimed and nextDay == 1 and d.daily.count > 0 then #Config.Daily else nextDay - 1
			for i, reward in Config.Daily do
				local isNow = i == nextDay and not claimed
				local color = if i <= done then Color3.fromRGB(196, 232, 184) elseif isNow then C.Gold else C.White
				local card = Kit.card(UDim2.new(1 / 7, -10, 0, 210), color, { Position = UDim2.new((i - 1) / 7, 5, 0, 20), Parent = area })
				Kit.text(`Day {i}`, 20, { Position = UDim2.fromOffset(0, 10) }).Parent = card
				if reward.eggRarity then
					Icons.egg(Eggs.idFor(d.zones, reward.eggRarity), false, { Size = UDim2.fromOffset(88, 88), Position = UDim2.new(0.5, -44, 0, 42) }).Parent = card
					Kit.text(Config.Rarities[reward.eggRarity].name, 17, { Position = UDim2.fromOffset(0, 142) }).Parent = card
				else
					Icons.get("cash", { Size = UDim2.fromOffset(80, 80), Position = UDim2.new(0.5, -40, 0, 46) }).Parent = card
					Kit.text(Format.cash(Rules.reward(d, reward.minutes, reward.floor)), 20, { Position = UDim2.fromOffset(0, 142) }).Parent = card
				end
				Kit.text(if i <= done then "Claimed" elseif isNow then "Today" else "", 16, { Position = UDim2.fromOffset(0, 174) }).Parent = card
			end
			Kit.text("Missing a day never resets your progress.", 18, { Position = UDim2.fromOffset(0, 244) }).Parent = area
			local button = Kit.button("", C.Green, UDim2.fromOffset(300, 60), function()
				Net.fire("Claim", "daily")
			end, 25)
			button.root.Position = UDim2.new(0.5, -150, 0, 282)
			button.set(if claimed then "Come back tomorrow" else `Claim day {nextDay}`, C.Green, not claimed)
			button.root.Parent = area
			return
		end
		local list = listIn(area, at)
		for i, info in Config.Achievements do
			local have = Rules.achievementProgress(d, info.stat)
			local claimed = d.claimed[info.id] == true
			local ready = have >= info.goal and not claimed
			local card = Kit.card(UDim2.new(1, -14, 0, 76), if claimed then Color3.fromRGB(222, 236, 214) else C.White, { LayoutOrder = if ready then i - 100 elseif claimed then i + 100 else i, Parent = list })
			Kit.text(info.name, 23, { Position = UDim2.fromOffset(16, 7), Size = UDim2.new(1, -230, 0, 26), TextXAlignment = LEFT }).Parent = card
			-- Rarity goals read as words, not "4/5".
			local progress = if info.stat == "bestRarity" then "" else `  {Format.number(math.min(have, info.goal))}/{Format.number(info.goal)}`
			Kit.text(info.text .. progress, 17, { Position = UDim2.fromOffset(16, 32), Size = UDim2.new(1, -230, 0, 20), TextXAlignment = LEFT, TextColor3 = Color3.fromRGB(122, 104, 110) }).Parent = card
			local bar, set = Kit.bar(UDim2.new(1, -230, 0, 10), C.Green)
			bar.Position = UDim2.fromOffset(16, 58)
			bar.Parent = card
			set(have / info.goal)
			local button = Kit.button("", C.Green, UDim2.fromOffset(170, 50), function()
				if ready then
					Net.fire("Claim", info.id)
				end
			end, 20)
			button.root.Position = UDim2.new(1, -182, 0, 12)
			button.set(if claimed then "Claimed" else Format.cash(Rules.reward(d, info.minutes, info.floor)), C.Green, ready)
			button.root.Parent = card
		end
	end
	local pick = Kit.tabs(panel.body, { "Daily gifts", "Achievements" }, C.Orange, function(n)
		tab = n
		if State.now then
			draw(State.now)
		end
	end)
	live(panel, draw)
	pick(1)
	return panel
end

local function settings(gui: Instance): Kit.Panel
	local panel = Kit.panel(gui, "Settings", C.Teal, Vector2.new(560, 300))
	local toggles: { { key: string, button: Kit.Button } } = {}
	for i, item in { { "sound", "Sound effects", "Dings, digs and thuds" }, { "reduced", "Reduced motion", "No flashes, shake or bouncing" } } do
		local key = item[1]
		local card = Kit.card(UDim2.new(1, -8, 0, 84), C.White, { Position = UDim2.fromOffset(4, (i - 1) * 98 + 4), Parent = panel.body })
		Kit.text(item[2], 25, { Position = UDim2.fromOffset(18, 14), Size = UDim2.new(1, -170, 0, 30), TextXAlignment = LEFT }).Parent = card
		Kit.text(item[3], 17, { Position = UDim2.fromOffset(18, 44), Size = UDim2.new(1, -170, 0, 22), TextXAlignment = LEFT, TextColor3 = Color3.fromRGB(122, 104, 110) }).Parent = card
		local button = Kit.button("On", C.Green, UDim2.fromOffset(120, 54), function()
			Net.fire("Setting", key, not State.setting(key))
		end)
		button.root.Position = UDim2.new(1, -134, 0, 14)
		button.root.Parent = card
		table.insert(toggles, { key = key, button = button })
	end
	live(panel, function(snapshot)
		for _, toggle in toggles do
			local on = snapshot.data.settings[toggle.key]
			toggle.button.set(if on then "On" else "Off", if on then C.Green else C.Red, true)
		end
	end)
	return panel
end

function Panels.build(gui: Instance): { [string]: () -> () }
	local all: { [string]: Kit.Panel } = {
		Shop = shop(gui), Eggs = eggs(gui), Index = index(gui), Rebirth = rebirth(gui), Rewards = rewards(gui), Settings = settings(gui),
	}
	local open = {}
	for name, panel in all do
		open[name] = function()
			if panel.isOpen() then
				panel.close()
			else
				panel.open()
			end
		end
	end
	return open
end

return Panels
