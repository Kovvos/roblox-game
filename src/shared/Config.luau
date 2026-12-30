--!strict
-- Every balance number in the game lives here.

local Config = {}

export type Rarity = {
	name: string,
	color: Color3,
	weight: number,
	income: number,
}

export type Zone = {
	name: string,
	cost: number,
	incomeMult: number,
	hp: number,
	coin: number,
	glints: number,
	top: Color3,
	topAlt: Color3,
	mid: Color3,
	deep: Color3,
	rock: Color3,
}

export type Shovel = {
	name: string,
	cost: number,
	power: number,
	blade: Color3,
	handle: Color3,
	neon: boolean,
}

export type Upgrade = {
	key: string,
	name: string,
	blurb: string,
	base: number,
	growth: number,
	max: number,
	resets: boolean,
}

local rgb = Color3.fromRGB

Config.Rarities = {
	{ name = "Common", color = rgb(196, 203, 212), weight = 55, income = 1 },
	{ name = "Uncommon", color = rgb(98, 208, 96), weight = 26, income = 3 },
	{ name = "Rare", color = rgb(66, 156, 255), weight = 12, income = 9 },
	{ name = "Epic", color = rgb(176, 92, 255), weight = 5, income = 30 },
	{ name = "Legendary", color = rgb(255, 176, 32), weight = 1.6, income = 110 },
	{ name = "Mythical", color = rgb(255, 74, 98), weight = 0.35, income = 450 },
	{ name = "Secret", color = rgb(38, 226, 206), weight = 0.045, income = 2200 },
	{ name = "Divine", color = rgb(255, 240, 150), weight = 0.005, income = 12000 },
} :: { Rarity }

Config.Zones = {
	{
		name = "Sunny Meadow", cost = 0, incomeMult = 1, hp = 3, coin = 2, glints = 8,
		top = rgb(116, 206, 84), topAlt = rgb(104, 193, 74), mid = rgb(174, 119, 74), deep = rgb(138, 90, 58), rock = rgb(110, 84, 70),
	},
	{
		name = "Clay Canyon", cost = 2500, incomeMult = 6, hp = 14, coin = 12, glints = 6,
		top = rgb(242, 160, 92), topAlt = rgb(232, 146, 78), mid = rgb(204, 112, 66), deep = rgb(166, 82, 54), rock = rgb(124, 66, 52),
	},
	{
		name = "Frost Hollow", cost = 75000, incomeMult = 40, hp = 60, coin = 80, glints = 4,
		top = rgb(206, 238, 255), topAlt = rgb(188, 227, 250), mid = rgb(126, 190, 236), deep = rgb(84, 146, 206), rock = rgb(64, 104, 158),
	},
	{
		name = "Ember Rift", cost = 2500000, incomeMult = 280, hp = 260, coin = 550, glints = 3,
		top = rgb(98, 80, 88), topAlt = rgb(86, 70, 78), mid = rgb(216, 88, 48), deep = rgb(255, 142, 50), rock = rgb(60, 44, 52),
	},
	{
		name = "Star Core", cost = 90000000, incomeMult = 2000, hp = 1100, coin = 4000, glints = 2,
		top = rgb(110, 84, 206), topAlt = rgb(98, 72, 190), mid = rgb(74, 52, 156), deep = rgb(238, 128, 224), rock = rgb(44, 34, 92),
	},
} :: { Zone }

Config.Shovels = {
	{ name = "Twig Scoop", cost = 0, power = 1, blade = rgb(168, 124, 82), handle = rgb(122, 84, 56), neon = false },
	{ name = "Garden Spade", cost = 60, power = 2, blade = rgb(150, 164, 176), handle = rgb(222, 88, 74), neon = false },
	{ name = "Copper Digger", cost = 450, power = 4, blade = rgb(226, 132, 78), handle = rgb(84, 74, 82), neon = false },
	{ name = "Iron Trencher", cost = 3200, power = 9, blade = rgb(208, 216, 226), handle = rgb(52, 104, 168), neon = false },
	{ name = "Golden Scoop", cost = 24000, power = 20, blade = rgb(255, 204, 58), handle = rgb(132, 62, 48), neon = false },
	{ name = "Frostbite", cost = 170000, power = 45, blade = rgb(132, 222, 255), handle = rgb(48, 82, 140), neon = false },
	{ name = "Ruby Ripper", cost = 1200000, power = 100, blade = rgb(236, 52, 92), handle = rgb(48, 40, 56), neon = false },
	{ name = "Magma Claw", cost = 10000000, power = 220, blade = rgb(255, 118, 36), handle = rgb(54, 40, 44), neon = true },
	{ name = "Voidbreaker", cost = 80000000, power = 500, blade = rgb(160, 84, 255), handle = rgb(30, 24, 48), neon = true },
	{ name = "Starforged Spade", cost = 650000000, power = 1100, blade = rgb(255, 240, 160), handle = rgb(240, 240, 255), neon = true },
} :: { Shovel }

Config.Upgrades = {
	{ key = "speed", name = "Dig Speed", blurb = "Swing faster", base = 50, growth = 1.9, max = 15, resets = true },
	{ key = "luck", name = "Luck", blurb = "Better odds on Rare and up", base = 100, growth = 2.1, max = 25, resets = true },
	{ key = "carry", name = "Backpack", blurb = "Carry more eggs per trip", base = 75, growth = 2.6, max = 10, resets = true },
	{ key = "boots", name = "Boots", blurb = "Run faster", base = 80, growth = 2.2, max = 10, resets = true },
	{ key = "slots", name = "Egg Stands", blurb = "Show more eggs, earn more cash", base = 150, growth = 2.3, max = 18, resets = false },
	{ key = "shield", name = "Shield Power", blurb = "Base shield lasts longer", base = 200, growth = 2.5, max = 8, resets = false },
} :: { Upgrade }

Config.Tile = {
	Size = 6,
	Count = 48,
	Layers = 3,
	LayerHeight = 2,
	Drop = 8, -- how much lower each zone sits
	LayerHp = { 1, 1.3, 1.6 },
	RefillSeconds = 60,
}

Config.Dig = {
	Reach = 14,
	Interval = 0.5,
	EggChance = 0.13,
	GlintLuck = 2,
	GoldenChance = 0.04,
	GoldenMult = 3,
	RushMult = 2,
	RushEvery = 600,
	RushLength = 60,
}

Config.Carry = { Base = 3, DropLife = 30, StolenSlow = 0.82, RoyalSlow = 0.9 }
Config.Move = { Base = 19, PerLevel = 1.3, Training = 6, TrainingCap = 44 }
Config.Eggs = { BaseStands = 6, StorageCap = 60, SellSeconds = 60 }

Config.Steal = {
	Hold = 2.5,
	Reach = 14,
	Timeout = 90,
	PairCooldown = 300,
	RobbedProtection = 120,
	NewPlayerSeconds = 600,
	BonkReach = 12,
	ShieldBase = 45,
	ShieldPerLevel = 10,
	ShieldCooldown = 75,
	MaxLocks = 3,
}

-- One guardian per zone. "speed" is how fast it runs; players must be faster while carrying its egg.
Config.Lairs = {
	{ name = "Burrowback", speed = 23, reach = 7 },
	{ name = "Sandsting", speed = 29, reach = 8 },
	{ name = "Frostmaw", speed = 36, reach = 9 },
	{ name = "Cinderwyrm", speed = 43, reach = 10 },
	{ name = "Astralisk", speed = 50, reach = 10 },
} :: { { name: string, speed: number, reach: number } }
Config.Nest = { Refill = 100, WakeDelay = 1, CarryLimit = 90, MinRarity = 4 }

-- Training. Speed points turn into running speed on a curve, so every tier still matters.
Config.Treadmills = {
	{ name = "Plank Roller", cost = 0, rate = 2, color = rgb(186, 126, 78), trim = rgb(255, 222, 150) },
	{ name = "Hamster Drum", cost = 220, rate = 7, color = rgb(255, 146, 82), trim = rgb(255, 246, 228) },
	{ name = "Clay Conveyor", cost = 2700, rate = 24, color = rgb(206, 98, 72), trim = rgb(250, 206, 150) },
	{ name = "Minecart Wheel", cost = 61000, rate = 80, color = rgb(104, 116, 138), trim = rgb(255, 200, 80) },
	{ name = "Turbine Track", cost = 1500000, rate = 270, color = rgb(62, 162, 226), trim = rgb(220, 246, 255) },
	{ name = "Magnet Loop", cost = 28000000, rate = 900, color = rgb(214, 60, 92), trim = rgb(214, 224, 240) },
	{ name = "Lava Runner", cost = 380000000, rate = 3000, color = rgb(62, 46, 56), trim = rgb(255, 132, 44) },
	{ name = "Orbit Ring", cost = 5200000000, rate = 10000, color = rgb(76, 56, 160), trim = rgb(150, 238, 255) },
} :: { { name: string, cost: number, rate: number, color: Color3, trim: Color3 } }
Config.Train = { TapBonus = 1.5, TapHold = 0.7 }

-- Trails multiply training and leave a ribbon behind you.
Config.Trails = {
	{ name = "Dust Trail", cost = 500, mult = 1.2, colors = { rgb(214, 184, 140), rgb(255, 244, 220) } },
	{ name = "Leaf Trail", cost = 6000, mult = 1.5, colors = { rgb(82, 190, 92), rgb(196, 240, 110) } },
	{ name = "Bubble Trail", cost = 90000, mult = 2, colors = { rgb(84, 190, 255), rgb(226, 250, 255) } },
	{ name = "Candy Trail", cost = 1800000, mult = 2.6, colors = { rgb(255, 118, 176), rgb(255, 236, 246) } },
	{ name = "Ember Trail", cost = 40000000, mult = 3.4, colors = { rgb(255, 84, 40), rgb(255, 214, 80) } },
	{ name = "Aurora Trail", cost = 700000000, mult = 4.5, colors = { rgb(80, 255, 186), rgb(180, 120, 255) } },
	{ name = "Void Trail", cost = 12000000000, mult = 6, colors = { rgb(58, 26, 104), rgb(214, 120, 255) } },
	{ name = "Prism Trail", cost = 200000000000, mult = 8, colors = { rgb(255, 92, 92), rgb(255, 224, 84), rgb(92, 226, 130), rgb(92, 160, 255), rgb(226, 120, 255) } },
} :: { { name: string, cost: number, mult: number, colors: { Color3 } } }

-- Potions cost minutes of your own income, so they never become free or impossible.
Config.Potions = {
	{ key = "cash", name = "Cash Potion", blurb = "x2 cash from eggs and animals", seconds = 300, minutes = 3, floor = 150, color = rgb(96, 204, 92) },
	{ key = "luck", name = "Lucky Potion", blurb = "x1.5 luck when digging", seconds = 300, minutes = 4, floor = 250, color = rgb(255, 206, 64) },
	{ key = "speed", name = "Swift Potion", blurb = "+6 running speed", seconds = 180, minutes = 3, floor = 200, color = rgb(84, 180, 255) },
	{ key = "train", name = "Training Potion", blurb = "x2 speed from treadmills", seconds = 600, minutes = 5, floor = 250, color = rgb(236, 92, 96) },
	{ key = "dig", name = "Digger Potion", blurb = "x2 shovel power", seconds = 300, minutes = 4, floor = 250, color = rgb(178, 110, 240) },
} :: { { key: string, name: string, blurb: string, seconds: number, minutes: number, floor: number, color: Color3 } }
Config.PotionLuck = 1.5
Config.PotionSpeed = 6

-- Robux items. Everything here can also be reached by playing. Nothing random is sold.
Config.Passes = {
	{ key = "cash2", name = "Double Cash", price = 249, blurb = "x2 cash from every egg and animal", icon = "cash" },
	{ key = "speed2", name = "Double Speed", price = 249, blurb = "x2 speed from every treadmill", icon = "boots" },
	{ key = "hatch2", name = "Quick Hatch", price = 199, blurb = "New eggs hatch in half the time", icon = "eggs" },
	{ key = "bag", name = "Big Backpack", price = 199, blurb = "Carry 5 more eggs per trip", icon = "carry" },
	{ key = "auto", name = "Auto Dig", price = 149, blurb = "Digs for you while you stand by a block", icon = "shop" },
	{ key = "vip", name = "VIP", price = 399, blurb = "+10% cash, VIP tag, one more egg lock", icon = "gift" },
} :: { { key: string, name: string, price: number, blurb: string, icon: string } }
Config.Products = {
	{ key = "hatchAll", name = "Hatch Everything", price = 29, blurb = "Hatches every egg you own right now", icon = "eggs" },
	{ key = "train30", name = "Training Boost", price = 39, blurb = "x2 treadmill speed for 30 minutes", icon = "boots" },
	{ key = "shield", name = "Instant Shield", price = 19, blurb = "Recharges and raises your shield now", icon = "shield" },
} :: { { key: string, name: string, price: number, blurb: string, icon: string } }

-- The Dash: one lap of the ring road.
Config.Dash = {
	Cooldown = 60, Limit = 110, Reach = 20,
	Medals = {
		{ name = "Diamond", time = 26, minutes = 8, floor = 4000, speed = 600, color = rgb(120, 232, 255) },
		{ name = "Gold", time = 38, minutes = 5, floor = 1200, speed = 240, color = rgb(255, 206, 64) },
		{ name = "Silver", time = 54, minutes = 3, floor = 400, speed = 100, color = rgb(206, 216, 230) },
		{ name = "Bronze", time = 110, minutes = 1.5, floor = 120, speed = 40, color = rgb(226, 146, 92) },
	} :: { { name: string, time: number, minutes: number, floor: number, speed: number, color: Color3 } },
}

Config.Hatch = { Seconds = { 10, 20, 45, 120, 300, 900, 1800, 3600 }, UnhatchedIncome = 0.5, PetCoins = 0.05 }
Config.Storm = { Golden = 0.25 }
Config.Offline = { Rate = 0.25, CapHours = 8 }
Config.Rebirth = { Base = 250000, Growth = 12, Income = 0.5, Luck = 0.1 }
Config.IndexBonus = { PerEgg = 0.01, PerPage = 0.1 }

-- Minutes of the player's own income, with a floor so day one still feels good.
Config.Daily = {
	{ minutes = 5, floor = 100 },
	{ minutes = 8, floor = 250 },
	{ minutes = 12, floor = 500 },
	{ minutes = 16, floor = 900 },
	{ minutes = 22, floor = 1500 },
	{ minutes = 30, floor = 2500 },
	{ minutes = 0, floor = 0, eggRarity = 5 },
} :: { { minutes: number, floor: number, eggRarity: number? } }

Config.Achievements = {
	{ id = "dig1", name = "First Blisters", text = "Break 50 blocks", stat = "dug", goal = 50, minutes = 3, floor = 50 },
	{ id = "dig2", name = "Ground Shaker", text = "Break 1,000 blocks", stat = "dug", goal = 1000, minutes = 10, floor = 1000 },
	{ id = "dig3", name = "Bedrock Buddy", text = "Break 10,000 blocks", stat = "dug", goal = 10000, minutes = 30, floor = 20000 },
	{ id = "egg1", name = "Egg Hunter", text = "Bring home 10 eggs", stat = "found", goal = 10, minutes = 3, floor = 100 },
	{ id = "egg2", name = "Egg Hauler", text = "Bring home 150 eggs", stat = "found", goal = 150, minutes = 10, floor = 2500 },
	{ id = "egg3", name = "Egg Tycoon", text = "Bring home 1,500 eggs", stat = "found", goal = 1500, minutes = 30, floor = 50000 },
	{ id = "best1", name = "Going for Gold", text = "Find a Legendary egg", stat = "bestRarity", goal = 5, minutes = 10, floor = 2000 },
	{ id = "best2", name = "Myth Maker", text = "Find a Mythical egg", stat = "bestRarity", goal = 6, minutes = 20, floor = 10000 },
	{ id = "best3", name = "Top Secret", text = "Find a Secret egg", stat = "bestRarity", goal = 7, minutes = 60, floor = 100000 },
	{ id = "steal1", name = "Sticky Fingers", text = "Steal 1 egg", stat = "stolen", goal = 1, minutes = 5, floor = 300 },
	{ id = "steal2", name = "Master Thief", text = "Steal 25 eggs", stat = "stolen", goal = 25, minutes = 25, floor = 15000 },
	{ id = "def1", name = "Not Today", text = "Stop 5 thieves", stat = "defended", goal = 5, minutes = 10, floor = 1500 },
	{ id = "royal1", name = "Royal Getaway", text = "Outrun 3 guardians", stat = "royal", goal = 3, minutes = 15, floor = 5000 },
	{ id = "idx1", name = "Collector", text = "Discover 20 different eggs", stat = "index", goal = 20, minutes = 20, floor = 25000 },
	{ id = "speed1", name = "Warming Up", text = "Reach 500 Speed", stat = "speed", goal = 500, minutes = 4, floor = 300 },
	{ id = "speed2", name = "Blur", text = "Reach 100K Speed", stat = "speed", goal = 100000, minutes = 20, floor = 30000 },
	{ id = "pet1", name = "Zookeeper", text = "Hatch 15 different animals", stat = "pets", goal = 15, minutes = 15, floor = 8000 },
	{ id = "dash1", name = "On the Podium", text = "Win a Gold medal in the Dash", stat = "gold", goal = 1, minutes = 10, floor = 3000 },
	{ id = "reb1", name = "Fresh Start", text = "Rebirth once", stat = "rebirths", goal = 1, minutes = 10, floor = 5000 },
}

Config.MaxPlayers = 8

return Config
