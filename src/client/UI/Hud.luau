--!strict
-- The always-on screen: cash, menu buttons, goal bar, bag, shield, timers, messages.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Creatures = require(Shared.Creatures)
local Eggs = require(Shared.Eggs)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Rules = require(Shared.Rules)
local StoreIds = require(Shared.StoreIds) :: any
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Sound = require(script.Parent.Parent.Controllers.Sound)
local State = require(script.Parent.Parent.Controllers.State)

local Hud = {}
local make, C = Kit.make, Kit.Color
local player = Players.LocalPlayer

local function pill(parent: Instance, order: number, icon: string?, width: number): (Frame, TextLabel)
	local frame = Kit.card(UDim2.fromOffset(width, 40), C.Cream, { LayoutOrder = order, Parent = parent })
	if icon then
		Icons.get(icon, { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(5, 3) }).Parent = frame
	end
	local label = Kit.text("", 18, { Size = UDim2.new(1, if icon then -48 else -16, 1, 0), Position = UDim2.fromOffset(if icon then 42 else 8, 0), TextTruncate = Enum.TextTruncate.AtEnd })
	label.Parent = frame
	return frame, label
end

-- What should this player do next? One clear goal at a time.
local function goal(snapshot: State.Snapshot): (string, number)
	local d = snapshot.data
	local carrying = player:GetAttribute("Carrying")
	if carrying then
		return "Run to your base!", 1
	elseif d.stats.found == 0 and snapshot.carried == 0 then
		return "Dig a sparkling block in the pit", 0
	elseif d.stats.found == 0 then
		return "Carry your egg to your base", 0.5
	elseif snapshot.carried >= Rules.capacity(d) then
		return "Bag full. Take your eggs home", 1
	elseif d.shovel == 1 then
		return "Buy the Garden Spade in the Shop", d.cash / Config.Shovels[2].cost
	elseif d.speed < 60 then
		return "Train on your treadmill to get faster", d.speed / 60
	elseif d.stats.royal == 0 then
		local need = Config.Lairs[1].speed
		if Rules.walkSpeed(d) < need then
			return `Reach running speed {math.ceil(need)} to outrun Burrowback`, Rules.walkSpeed(d) / need
		end
		return "Steal Burrowback's egg from the pit corner", 1
	end
	local zone = Config.Zones[d.zones + 1]
	if zone then
		return `Unlock {zone.name}: {Format.cash(zone.cost)}`, d.cash / zone.cost
	end
	local cost = Rules.rebirthCost(d.rebirths)
	return `Rebirth: {Format.cash(cost)}`, d.cash / cost
end

function Hud.build(gui: Instance, open: { [string]: () -> () })
	-- Left: cash above the menu buttons.
	local left = make("Frame", { Name = "Left", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.46, 0), Size = UDim2.fromOffset(260, 400), BackgroundTransparency = 1, Parent = gui }, { Kit.list(10) })
	local cashRow = make("Frame", { Size = UDim2.fromOffset(260, 52), BackgroundTransparency = 1, LayoutOrder = 1, Parent = left })
	Icons.get("cash", { Size = UDim2.fromOffset(56, 56), Position = UDim2.fromOffset(-2, -4) }).Parent = cashRow
	local cash = Kit.text("$0", 40, { Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(60, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(150, 246, 120) }, 4)
	cash.Parent = cashRow
	local rate = Kit.text("+$0/s", 20, { Size = UDim2.fromOffset(240, 24), LayoutOrder = 2, TextXAlignment = Enum.TextXAlignment.Left }, 3)
	rate.Parent = left
	local speedRow = make("Frame", { Size = UDim2.fromOffset(260, 36), BackgroundTransparency = 1, LayoutOrder = 3, Parent = left })
	Icons.get("boots", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(4, -2) }).Parent = speedRow
	local speed = Kit.text("0", 28, { Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(60, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(120, 220, 255) }, 4)
	speed.Parent = speedRow

	local grid = make("Frame", { Size = UDim2.fromOffset(250, 250), BackgroundTransparency = 1, LayoutOrder = 4, Parent = left }, {
		make("UIGridLayout", { CellSize = UDim2.fromOffset(74, 74), CellPadding = UDim2.fromOffset(11, 11), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local badges: { [string]: Frame } = {}
	for i, item in {
		{ "Shop", "shop", C.Orange }, { "Eggs", "eggs", C.Green }, { "Index", "index", C.Blue },
		{ "Speed", "boots", Color3.fromRGB(255, 112, 168) }, { "Potions", "potion", Color3.fromRGB(120, 92, 226) }, { "Rebirth", "rebirth", C.Purple },
		{ "Rewards", "gift", C.Gold }, { "Settings", "settings", C.Teal }, { "Store", "gem", Color3.fromRGB(40, 176, 120) },
	} do
		local name = item[1] :: string
		-- The Robux store only appears once its passes exist on Roblox.
		if name == "Store" and next(StoreIds.passes) == nil and next(StoreIds.products) == nil then
			continue
		end
		local button = Kit.button(name, item[3] :: Color3, UDim2.fromOffset(74, 74), function()
			open[name]()
		end, 15)
		button.root.Name = name
		button.root.LayoutOrder = i
		button.label.Size = UDim2.new(1, -4, 0, 20)
		button.label.Position = UDim2.new(0, 2, 1, -21)
		Icons.get(item[2] :: string, { Size = UDim2.fromOffset(48, 48), Position = UDim2.new(0.5, -24, 0, 1) }).Parent = button.face
		button.root.Parent = grid
		local badge = make("Frame", { Name = "Badge", Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, -17, 0, -8), BackgroundColor3 = C.Red, Visible = false, ZIndex = 3, Parent = button.root }, { Kit.corner(13), Kit.stroke(3) })
		Kit.text("!", 18, { Size = UDim2.fromScale(1, 1), TextColor3 = C.White, ZIndex = 3 }).Parent = badge
		badges[name] = badge
	end

	-- Top centre: the current goal.
	local top = make("Frame", { Name = "Goal", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(430, 44), BackgroundTransparency = 1, Parent = gui })
	local bar, setBar = Kit.bar(UDim2.fromScale(1, 1), C.Orange)
	bar.Parent = top
	local goalText = Kit.text("", 21, { Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), ZIndex = 3, TextTruncate = Enum.TextTruncate.AtEnd }, 2.5)
	goalText.Parent = top

	-- Right: shield and event timers.
	local right = make("Frame", { Name = "Right", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.42, 0), Size = UDim2.fromOffset(200, 190), BackgroundTransparency = 1, Parent = gui }, { Kit.list(12, false, Enum.HorizontalAlignment.Right) })
	local shield = Kit.button("Shield", C.Blue, UDim2.fromOffset(170, 56), function()
		Net.fire("Shield")
	end, 20)
	shield.root.LayoutOrder = 1
	shield.label.Size = UDim2.new(1, -52, 1, 0)
	shield.label.Position = UDim2.fromOffset(46, 0)
	Icons.get("shield", { Size = UDim2.fromOffset(42, 42), Position = UDim2.fromOffset(6, 4) }).Parent = shield.face
	shield.root.Parent = right
	local rushPill, rushText = pill(right, 2, "luck", 200)
	local boostPill, boostText = pill(right, 3, "potion", 200)

	-- Bottom centre: the bag.
	local bag = Kit.card(UDim2.fromOffset(200, 50), C.Cream, { Name = "Bag", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Parent = gui })
	Icons.get("carry", { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(8, 3) }).Parent = bag
	local bagText = Kit.text("Bag 0/3", 24, { Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(54, 0) })
	bagText.Parent = bag

	-- Messages stack under the goal bar.
	local toasts = make("Frame", { Name = "Toasts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 122), Size = UDim2.fromOffset(560, 160), BackgroundTransparency = 1, ZIndex = 20, Parent = gui }, { Kit.list(8, false, Enum.HorizontalAlignment.Center) })
	local toastOrder = 0
	function Hud.toast(text: string, style: string)
		toastOrder += 1
		local color = if style == "good" then C.Green elseif style == "bad" then C.Red elseif style == "warn" then C.Orange else C.Blue
		local card = Kit.card(UDim2.fromOffset(math.clamp(#text * 11 + 40, 180, 560), if #text > 48 then 58 else 40), color, { LayoutOrder = toastOrder, ZIndex = 20, Parent = toasts })
		local label = Kit.text(text, 18, { Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), TextColor3 = C.White, TextWrapped = true, ZIndex = 21 })
		label.Parent = card
		local scale = make("UIScale", { Scale = if State.setting("reduced") then 1 else 0.6, Parent = card })
		Kit.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
		if style == "warn" or style == "bad" then
			Sound.play("ping", 0.55, 0.3)
		end
		local live: { Frame } = {}
		for _, child in toasts:GetChildren() do
			if child:IsA("Frame") then
				table.insert(live, child)
			end
		end
		if #live > 3 then
			table.sort(live, function(a: Frame, b: Frame): boolean
				return a.LayoutOrder < b.LayoutOrder
			end)
			live[1]:Destroy()
		end
		task.delay(3.5, function()
			card:Destroy()
		end)
	end

	-- One big line for server-wide news.
	local news = Kit.text("", 30, { Name = "News", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 68), Size = UDim2.fromOffset(820, 40), Visible = false, ZIndex = 20 }, 4)
	news.Parent = gui
	local newsId = 0
	function Hud.announce(text: string, color: Color3)
		newsId += 1
		local mine = newsId
		news.Text = text
		news.TextColor3 = color:Lerp(C.White, 0.25)
		news.Visible = true
		task.delay(5, function()
			if newsId == mine then
				news.Visible = false
			end
		end)
	end

	-- Cash counts up instead of jumping.
	local shown = 0
	local function showCash()
		local target = (player:GetAttribute("Cash") or 0) :: number
		local from = shown
		shown = target
		if State.setting("reduced") or target < from then
			cash.Text = Format.cash(math.floor(target))
			return
		end
		task.spawn(function()
			for i = 1, 6 do
				if shown ~= target then
					return
				end
				cash.Text = Format.cash(math.floor(from + (target - from) * i / 6))
				task.wait(0.035)
			end
		end)
	end
	player:GetAttributeChangedSignal("Cash"):Connect(showCash)

	local shieldEnds, shieldReady = 0, 0
	State.onChange(function(snapshot)
		local d = snapshot.data
		rate.Text = `+{Format.cash(Rules.income(d))}/s`
		bagText.Text = `Bag {snapshot.carried}/{Rules.capacity(d)}`
		bag.BackgroundColor3 = if snapshot.carried >= Rules.capacity(d) then C.Gold else C.Cream
		shieldEnds = os.clock() + snapshot.shieldLeft
		shieldReady = os.clock() + snapshot.shieldWait
	end)

	task.spawn(function()
		while true do
			local snapshot = State.now
			if snapshot then
				local d = snapshot.data
				d.cash = (player:GetAttribute("Cash") or d.cash) :: number
				local text, amount = goal(snapshot)
				goalText.Text = text
				setBar(amount)
				local now, serverNow = os.clock(), workspace:GetServerTimeNow()
				if shieldEnds > now then
					shield.set(`On {Format.time(shieldEnds - now)}`, C.Green, true)
				elseif shieldReady > now then
					shield.set(Format.time(shieldReady - now), C.Blue, false)
				else
					shield.set("Shield", C.Blue, true)
				end
				speed.Text = `{Format.number((player:GetAttribute("Speed") or 0) :: number)}  ({math.floor(Rules.walkSpeed(d))})`
				local best = 0
				for _, ends in d.boosts do
					best = math.max(best, ends - os.time())
				end
				boostPill.Visible = best > 0
				boostText.Text = `Boost {Format.time(best)}`
				local storm = workspace:GetAttribute("Storm") == true
				local rush = storm or workspace:GetAttribute("Rush") == true
				rushText.Text = `{if storm then "Gold Storm" elseif rush then "Egg Rush" elseif workspace:GetAttribute("NextStorm") then "Storm in" else "Rush in"} {Format.time(((workspace:GetAttribute("RushAt") or serverNow) :: number) - serverNow)}`
				rushPill.BackgroundColor3 = if rush then C.Gold else C.Cream

				local nextShovel = Config.Shovels[d.shovel + 1]
				badges.Shop.Visible = nextShovel ~= nil and d.cash >= nextShovel.cost
				badges.Rebirth.Visible = d.cash >= Rules.rebirthCost(d.rebirths)
				local gift = d.daily.day < snapshot.today
				for _, a in Config.Achievements do
					gift = gift or (not d.claimed[a.id] and Rules.achievementProgress(d, a.stat) >= a.goal)
				end
				badges.Rewards.Visible = gift
			end
			task.wait(0.25)
		end
	end)
end

-- The find card: small and quick for common eggs, a full moment for rare ones.
function Hud.buildReveal(gui: Instance): (string, boolean, boolean?) -> ()
	local flash = make("Frame", { Name = "Flash", Size = UDim2.fromScale(3, 3), Position = UDim2.fromScale(-1, -1), BackgroundTransparency = 1, ZIndex = 10, Parent = gui })
	local card = make("Frame", { Name = "Reveal", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(340, 330), BackgroundTransparency = 1, Visible = false, ZIndex = 11, Parent = gui })
	local scale = make("UIScale", { Parent = card })
	local id = 0
	return function(eggId: string, golden: boolean, animal: boolean?)
		id += 1
		local mine = id
		local egg = Eggs.get(eggId)
		local rarity = Config.Rarities[egg.rarity]
		local big = egg.rarity >= 3 or golden or animal == true
		Kit.clear(card)
		card.Position = UDim2.fromScale(0.5, if big then 0.46 else 0.7)
		if egg.rarity >= 3 then
			for i = 1, 10 do
				make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 122), Size = UDim2.fromOffset(18, 330), Rotation = i * 18, BackgroundColor3 = rarity.color, BackgroundTransparency = 0.55, ZIndex = 11, Parent = card }, {
					make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }),
				})
			end
		end
		local look = { Size = UDim2.fromOffset(240, 230), Position = UDim2.fromOffset(50, 2), ZIndex = 12 };
		(if animal then Icons.animal(eggId, golden, look) else Icons.egg(eggId, golden, look)).Parent = card
		Kit.text((if golden then "Golden " else "") .. (if animal then Creatures.Names[eggId] else egg.name), 32, { Position = UDim2.fromOffset(-80, 232), Size = UDim2.new(1, 160, 0, 36), ZIndex = 13 }, 4).Parent = card
		Kit.text(rarity.name, 28, { Position = UDim2.fromOffset(0, 268), TextColor3 = rarity.color, ZIndex = 13 }, 4).Parent = card
		Kit.text(`{Format.cash(Rules.eggIncome(eggId, golden, animal == true))}/s`, 22, { Position = UDim2.fromOffset(0, 300), TextColor3 = Color3.fromRGB(150, 246, 120), ZIndex = 13 }, 3).Parent = card
		card.Visible = true
		local full = if big then 1 + math.max(0, egg.rarity - 4) * 0.08 else 0.55
		if State.setting("reduced") then
			scale.Scale = full
		else
			scale.Scale = full * 0.2
			Kit.tween(scale, 0.35, { Scale = full }, Enum.EasingStyle.Back)
			if egg.rarity >= 5 then
				flash.BackgroundColor3 = rarity.color
				flash.BackgroundTransparency = 0.25
				Kit.tween(flash, 0.9, { BackgroundTransparency = 1 })
			end
		end
		task.delay(if egg.rarity >= 5 then 3.4 elseif big then 2.1 else 1.1, function()
			if id == mine then
				card.Visible = false
			end
		end)
	end
end

return Hud
