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
Config.Move = { Base = 19, PerLevel = 1.3 }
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

Config.Nest = { Every = 210, Life = 150, WakeDelay = 1.6, CarryLimit = 90, CatchReach = 6, SpeedRatio = 0.9, MinSpeed = 17, MinRarity = 4, Zone = 2 }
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
	{ id = "royal1", name = "Royal Getaway", text = "Escape Burrowback 3 times", stat = "royal", goal = 3, minutes = 15, floor = 5000 },
	{ id = "idx1", name = "Collector", text = "Discover 20 different eggs", stat = "index", goal = 20, minutes = 20, floor = 25000 },
	{ id = "reb1", name = "Fresh Start", text = "Rebirth once", stat = "rebirths", goal = 1, minutes = 10, floor = 5000 },
}

Config.MaxPlayers = 8

return Config
