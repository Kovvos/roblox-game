--!strict
-- Every price, odd, timer and reward. Start here to rebalance.
local rgb = Color3.fromRGB
local Config = {}

Config.GameName = "BOX AN ANIMAL"
Config.MaxPlayers = 4 -- the workflow sets this as the server size too

-- The boxing lane runs from z = 0 toward -Z. The hub sits on the +Z side.
Config.Lane = { HalfWidth = 55, ZoneLength = 150, WallHeight = 52 }
Config.Hub = { HalfWidth = 184, Length = 252, Portal = Vector3.new(97, 0, 19) }
Config.PenSize = { Width = 88, Depth = 84 }

Config.Zones = {
	{ name = "SNOWY MEADOW", need = 0, floor = rgb(14, 180, 14), floor2 = rgb(8, 160, 10), wall = rgb(118, 68, 42), wall2 = rgb(96, 54, 33), top = rgb(40, 236, 24), top2 = rgb(22, 204, 14), sky = "day", far = { floor = rgb(74, 224, 160), floor2 = rgb(54, 200, 140), wall = rgb(66, 84, 44), wall2 = rgb(52, 68, 34), top = rgb(70, 240, 170), top2 = rgb(44, 210, 142) } },
	{ name = "CLAY CANYON", need = 1500, floor = rgb(250, 190, 70), floor2 = rgb(240, 168, 48), wall = rgb(164, 66, 26), wall2 = rgb(140, 52, 18), top = rgb(255, 144, 58), top2 = rgb(244, 118, 40), sky = "day", far = { floor = rgb(255, 214, 110), floor2 = rgb(246, 196, 88), wall = rgb(176, 96, 40), wall2 = rgb(152, 80, 30), top = rgb(255, 196, 70), top2 = rgb(246, 172, 46) } },
	{ name = "FROST HOLLOW", need = 150e3, floor = rgb(224, 242, 255), floor2 = rgb(202, 228, 250), wall = rgb(60, 136, 226), wall2 = rgb(44, 116, 212), top = rgb(246, 252, 255), top2 = rgb(222, 240, 255), sky = "frost", far = { floor = rgb(150, 226, 255), floor2 = rgb(126, 208, 250), wall = rgb(44, 98, 196), wall2 = rgb(34, 82, 176), top = rgb(150, 234, 255), top2 = rgb(112, 212, 250) } },
	{ name = "CANDY CANE LANE", need = 12e6, floor = rgb(255, 146, 198), floor2 = rgb(255, 236, 244), wall = rgb(206, 44, 66), wall2 = rgb(244, 236, 240), top = rgb(255, 250, 252), top2 = rgb(255, 208, 226), sky = "frost", far = { floor = rgb(255, 190, 222), floor2 = rgb(255, 128, 186), wall = rgb(150, 40, 110), wall2 = rgb(126, 30, 92), top = rgb(255, 130, 200), top2 = rgb(255, 176, 222) } },
	{ name = "EMBER RIFT", need = 1.5e9, floor = rgb(62, 38, 34), floor2 = rgb(50, 30, 28), wall = rgb(128, 60, 46), wall2 = rgb(108, 48, 38), top = rgb(255, 118, 30), top2 = rgb(226, 74, 20), sky = "ember", far = { floor = rgb(84, 34, 30), floor2 = rgb(68, 26, 24), wall = rgb(92, 34, 30), wall2 = rgb(74, 26, 24), top = rgb(255, 70, 40), top2 = rgb(214, 44, 26) } },
	{ name = "COSMIC PEAK", need = 200e9, floor = rgb(136, 84, 232), floor2 = rgb(114, 64, 210), wall = rgb(92, 54, 172), wall2 = rgb(76, 42, 150), top = rgb(196, 122, 255), top2 = rgb(158, 90, 240), sky = "galaxy", far = { floor = rgb(90, 70, 236), floor2 = rgb(72, 54, 210), wall = rgb(54, 40, 150), wall2 = rgb(42, 30, 126), top = rgb(120, 140, 255), top2 = rgb(90, 108, 240) } },
}
Config.FullPower = 20e12 -- power that reaches the far wall

Config.Rarities = {
	{ name = "Common", color = rgb(255, 255, 255), odds = 2, scale = 1.5 },
	{ name = "Uncommon", color = rgb(96, 240, 96), odds = 4, scale = 1.9 },
	{ name = "Rare", color = rgb(64, 176, 255), odds = 8, scale = 2.5 },
	{ name = "Epic", color = rgb(190, 84, 255), odds = 16, scale = 3.3 },
	{ name = "Legendary", color = rgb(255, 176, 32), odds = 36, scale = 4.4 },
	{ name = "Mythic", color = rgb(255, 70, 100), odds = 80, scale = 5.6 },
	{ name = "Divine", color = rgb(90, 246, 255), odds = 300, scale = 7 },
	{ name = "Secret", color = rgb(255, 120, 246), odds = 1200, scale = 8.6 },
}

-- base: "1 in N" at x1 luck.
Config.Sizes = {
	{ name = "", base = 1, mult = 1, scale = 1, color = rgb(255, 255, 255) },
	{ name = "Big", base = 12, mult = 2, scale = 1.25, color = rgb(120, 255, 70) },
	{ name = "Large", base = 60, mult = 4, scale = 1.5, color = rgb(70, 170, 255) },
	{ name = "Huge", base = 600, mult = 10, scale = 1.9, color = rgb(186, 84, 255) },
	{ name = "Colossal", base = 12e3, mult = 40, scale = 2.3, color = rgb(255, 80, 90) },
	{ name = "Titanic", base = 600e3, mult = 200, scale = 2.8, color = rgb(255, 210, 50) },
}
Config.Mutations = {
	{ name = "", base = 1, mult = 1, color = rgb(255, 255, 255), glow = rgb(255, 255, 255) },
	{ name = "Golden", base = 25, mult = 1.5, color = rgb(255, 190, 40), glow = rgb(255, 244, 160) },
	{ name = "Frosted", base = 100, mult = 2, color = rgb(150, 220, 255), glow = rgb(240, 253, 255) },
	{ name = "Candy", base = 500, mult = 3, color = rgb(255, 104, 150), glow = rgb(255, 255, 255) },
	{ name = "Neon", base = 3e3, mult = 5, color = rgb(24, 30, 44), glow = rgb(70, 255, 160) },
	{ name = "Galaxy", base = 40e3, mult = 10, color = rgb(74, 24, 190), glow = rgb(255, 120, 255) },
	{ name = "Rainbow", base = 600e3, mult = 25, color = rgb(255, 80, 80), glow = rgb(255, 255, 255) },
}
Config.LuckCurve = { size = 0.6, mutation = 0.5, cap = 0.4 }

-- Each slot reel. Three always spin, and a Lucky Punch adds three more.
Config.Reels = {
	{ value = 2, weight = 40 }, { value = 3, weight = 30 }, { value = 4, weight = 15 }, { value = 5, weight = 9 }, { value = 6, weight = 5.7 }, { value = 20, weight = 0.3 },
}

Config.Catches = {
	{ at = 25, name = "NICE CATCH!", color = rgb(120, 255, 90) },
	{ at = 250, name = "GREAT CATCH!", color = rgb(80, 180, 255) },
	{ at = 2e3, name = "LUCKY CATCH!", color = rgb(255, 255, 255) },
	{ at = 15e3, name = "SUPER CATCH!", color = rgb(255, 80, 80) },
	{ at = 60e3, name = "INSANE CATCH!", color = rgb(80, 250, 255) },
	{ at = 250e3, name = "LEGENDARY CATCH!!", color = rgb(196, 90, 255) },
	{ at = 3e6, name = "GODLY CATCH!!!", color = rgb(255, 214, 60) },
	{ at = 30e6, name = "IMPOSSIBLE CATCH!!!", color = rgb(255, 90, 220) },
}
Config.Announce = 15e3 -- rarer than this is shown to the whole server

Config.Gloves = {
	{ name = "Training Mitts", cost = 0, power = 1, luck = 1, main = rgb(226, 40, 44), trim = rgb(255, 255, 255) },
	{ name = "Snowball Gloves", cost = 500, power = 4, luck = 1.05, main = rgb(236, 246, 255), trim = rgb(90, 176, 255) },
	{ name = "Honey Hooks", cost = 6e3, power = 15, luck = 1.1, main = rgb(255, 178, 36), trim = rgb(74, 46, 30) },
	{ name = "Candy Crushers", cost = 60e3, power = 60, luck = 1.2, main = rgb(255, 92, 140), trim = rgb(255, 255, 255) },
	{ name = "Icicle Jabs", cost = 600e3, power = 250, luck = 1.3, main = rgb(84, 196, 255), trim = rgb(232, 252, 255), glow = true },
	{ name = "Mistletoe Maulers", cost = 7e6, power = 1200, luck = 1.4, main = rgb(28, 146, 70), trim = rgb(238, 40, 56) },
	{ name = "Golden Belters", cost = 90e6, power = 6e3, luck = 1.6, main = rgb(255, 206, 50), trim = rgb(255, 250, 214), glow = true },
	{ name = "Magma Fists", cost = 1.2e9, power = 35e3, luck = 1.8, main = rgb(60, 32, 32), trim = rgb(255, 104, 24), glow = true },
	{ name = "Thunder Knuckles", cost = 18e9, power = 200e3, luck = 2, main = rgb(48, 48, 92), trim = rgb(255, 240, 70), glow = true },
	{ name = "Aurora Uppercuts", cost = 300e9, power = 1.5e6, luck = 2.3, main = rgb(26, 56, 92), trim = rgb(80, 255, 190), glow = true },
	{ name = "Galaxy Gauntlets", cost = 5e12, power = 12e6, luck = 2.6, main = rgb(62, 20, 150), trim = rgb(255, 110, 250), glow = true },
	{ name = "Champion's Glory", cost = 100e12, power = 100e6, luck = 3, main = rgb(255, 255, 255), trim = rgb(255, 190, 30), glow = true },
} :: { { name: string, cost: number, power: number, luck: number, main: Color3, trim: Color3, glow: boolean? } }

Config.Bag = { MaxLevel = 40, Cost = 100, Growth = 2.35, Gain = 0.25 }
-- How the punching bag looks. Each one is bigger and flashier than the last, and it grows a little every level.
Config.Bags = {
	{ level = 1, name = "CANVAS BAG", main = rgb(228, 36, 48), band = rgb(248, 252, 255), glow = rgb(255, 214, 90) },
	{ level = 4, name = "STUDDED BAG", main = rgb(40, 96, 220), band = rgb(255, 196, 40), glow = rgb(255, 220, 110) },
	{ level = 8, name = "SPIKED BAG", main = rgb(74, 80, 102), band = rgb(255, 70, 60), glow = rgb(255, 90, 80) },
	{ level = 13, name = "FROST BAG", main = rgb(120, 206, 255), band = rgb(240, 252, 255), glow = rgb(110, 240, 255) },
	{ level = 19, name = "LAVA BAG", main = rgb(92, 50, 46), band = rgb(255, 120, 24), glow = rgb(255, 130, 20) },
	{ level = 26, name = "THUNDER BAG", main = rgb(72, 54, 170), band = rgb(255, 232, 60), glow = rgb(255, 240, 80) },
	{ level = 34, name = "GALAXY BAG", main = rgb(96, 34, 190), band = rgb(255, 130, 250), glow = rgb(255, 110, 245) },
}
-- After a long day the punch zone shuts for a short night. Training counts double while it is closed.
Config.Night = { Every = 420, Length = 35, Power = 2 }
Config.Pen = { Start = 4, Max = 16, PassBonus = 4, Cost = 300, Growth = 6.5 }
Config.Inventory = 80
Config.Train = { AutoEvery = 0.5, TapsPerSecond = 5, Radius = 14 }
Config.Box = { Cooldown = 2.9, Wild = 7 }
Config.Rebirth = { Cost = 5e6, Growth = 30, Income = 0.5, Luck = 0.1 }
Config.Offline = { MaxHours = 8, Rate = 0.35 }

Config.Events = {
	Every = 420, Length = 75,
	List = {
		{ key = "blizzard", name = "BLIZZARD RUSH", text = "Every catch is at least Frosted!", mutation = 3, luck = 1, power = 1, color = rgb(130, 220, 255) },
		{ key = "lucky", name = "LUCKY LIGHTS", text = "x3 luck on every punch!", mutation = 1, luck = 3, power = 1, color = rgb(120, 255, 90) },
		{ key = "training", name = "TRAINING FRENZY", text = "x3 power from every hit!", mutation = 1, luck = 1, power = 3, color = rgb(255, 214, 60) },
		{ key = "galaxy", name = "GALAXY RUSH", text = "Every catch is at least Galaxy!", mutation = 6, luck = 1, power = 1, color = rgb(200, 100, 255), rare = true },
	},
}
Config.Raid = { Every = 360, Open = 100, HitsBase = 110, HitsEach = 90, HitsPerSecond = 7, Center = Vector3.new(800, 0, 120), Radius = 84, Crystals = 14 }

-- Bought with crystals from the Frost Cavern.
Config.Potions = {
	{ key = "luck", name = "Luck Potion", blurb = "x2 luck for 10 minutes", cost = 6, seconds = 600, icon = "luck", color = rgb(96, 230, 90) },
	{ key = "power", name = "Power Potion", blurb = "x2 power for 10 minutes", cost = 4, seconds = 600, icon = "power", color = rgb(255, 84, 84) },
	{ key = "cash", name = "Cash Potion", blurb = "x2 cash for 10 minutes", cost = 4, seconds = 600, icon = "cash", color = rgb(255, 206, 60) },
	{ key = "punch", name = "Lucky Punch", blurb = "Adds 3 extra reels to one punch", cost = 8, icon = "lucky", color = rgb(190, 90, 255) },
	{ key = "crate", name = "Snowglobe Egg", blurb = "One limited winter animal", cost = 20, icon = "crate", color = rgb(90, 190, 255) },
}

Config.Crate = {
	name = "SNOWGLOBE EGG",
	list = { { id = "z7r1", chance = 40 }, { id = "z7r2", chance = 25 }, { id = "z7r3", chance = 18 }, { id = "z7r4", chance = 11 }, { id = "z7r5", chance = 5 }, { id = "z7r6", chance = 1 } },
}

-- tools/store.py reads the two lists below to create the items on Roblox.
Config.Passes = {
	{ key = "luck20", name = "Mega Luck", price = 499, blurb = "x20 luck on every punch, forever", icon = "luck", color = rgb(80, 220, 255) },
	{ key = "luck5", name = "Lucky", price = 199, blurb = "x5 luck on every punch, forever", icon = "luck", color = rgb(150, 90, 255) },
	{ key = "cash2", name = "x2 Cash", price = 299, blurb = "Your animals earn double", icon = "cash", color = rgb(255, 206, 40) },
	{ key = "power2", name = "x2 Power", price = 199, blurb = "Every training hit counts twice", icon = "power", color = rgb(255, 84, 84) },
	{ key = "triple", name = "Triple Punch", price = 399, blurb = "Catch 3 animals with one punch", icon = "triple", color = rgb(255, 130, 40) },
	{ key = "auto", name = "Auto Box", price = 149, blurb = "Aims and punches for you", icon = "auto", color = rgb(60, 200, 120) },
	{ key = "pen", name = "Bigger Pen", price = 149, blurb = "4 more spots in your pen", icon = "paw", color = rgb(255, 120, 170) },
	{ key = "vip", name = "VIP Boxer", price = 249, blurb = "+25% cash, gold name and chat tag", icon = "crown", color = rgb(255, 190, 30) },
} :: { { key: string, name: string, price: number, blurb: string, icon: string, color: Color3 } }
Config.Products = {
	{ key = "frostpack", name = "Frost Pack", price = 29, blurb = "Big Frosted Frost Fox, cash, power and 3 Lucky Punches", section = "Starter" },
	{ key = "crate1", name = "1 Snowglobe Egg", price = 99, blurb = "One limited winter animal", section = "Crate", count = 1 },
	{ key = "crate3", name = "3 Snowglobe Eggs", price = 249, blurb = "Three limited winter animals", section = "Crate", count = 3 },
	{ key = "crate10", name = "10 Snowglobe Eggs", price = 799, blurb = "Ten limited winter animals", section = "Crate", count = 10 },
	{ key = "lucky3", name = "3 Lucky Punches", price = 49, blurb = "3 extra reels, three times", section = "Lucky", count = 3 },
	{ key = "lucky10", name = "10 Lucky Punches", price = 129, blurb = "3 extra reels, ten times", section = "Lucky", count = 10 },
	{ key = "lucky50", name = "50 Lucky Punches", price = 499, blurb = "3 extra reels, fifty times", section = "Lucky", count = 50 },
	{ key = "power1", name = "Power Boost", price = 49, blurb = "1 hour of training right now", section = "Power", count = 1 },
	{ key = "power2", name = "Power Surge", price = 129, blurb = "4 hours of training right now", section = "Power", count = 4 },
	{ key = "power3", name = "Power Overload", price = 399, blurb = "16 hours of training right now", section = "Power", count = 16 },
	{ key = "cash1", name = "Cash Stack", price = 49, blurb = "1 hour of income right now", section = "Cash", count = 1 },
	{ key = "cash2", name = "Cash Sack", price = 129, blurb = "4 hours of income right now", section = "Cash", count = 4 },
	{ key = "cash3", name = "Cash Vault", price = 399, blurb = "16 hours of income right now", section = "Cash", count = 16 },
	{ key = "server", name = "Server Luck", price = 99, blurb = "x2 luck for the whole server, 15 minutes", section = "Lucky", count = 1 },
	-- Roblox can only sell a pass to the player who pays, so gifts of a pass are products of their own.
	{ key = "gift_luck20", name = "Gift Mega Luck", price = 499, blurb = "Give Mega Luck to another player", section = "Gift" },
	{ key = "gift_luck5", name = "Gift Lucky", price = 199, blurb = "Give Lucky to another player", section = "Gift" },
	{ key = "gift_cash2", name = "Gift x2 Cash", price = 299, blurb = "Give x2 Cash to another player", section = "Gift" },
	{ key = "gift_power2", name = "Gift x2 Power", price = 199, blurb = "Give x2 Power to another player", section = "Gift" },
	{ key = "gift_triple", name = "Gift Triple Punch", price = 399, blurb = "Give Triple Punch to another player", section = "Gift" },
	{ key = "gift_auto", name = "Gift Auto Box", price = 149, blurb = "Give Auto Box to another player", section = "Gift" },
	{ key = "gift_pen", name = "Gift Bigger Pen", price = 149, blurb = "Give Bigger Pen to another player", section = "Gift" },
	{ key = "gift_vip", name = "Gift VIP Boxer", price = 249, blurb = "Give VIP Boxer to another player", section = "Gift" },
} :: { { key: string, name: string, price: number, blurb: string, section: string, count: number? } }

Config.Gift = { Every = 600 }
-- Robux spent in a week, from Monday to Sunday, earns these on top. `plain` is for players who may not be given random items for money.
Config.Supporter = {
	{ need = 150, reward = { lucky = 5 }, plain = { power = 60 }, icon = "raingloves", count = 5 },
	{ need = 600, reward = { crate = 2 }, plain = { crystals = 60 }, icon = "snowegg", count = 2 },
	{ need = 1500, reward = { crate = 5, crystals = 50 }, plain = { crystals = 200 }, icon = "snowegg", count = 5 },
} :: { { need: number, reward: { [string]: number }, plain: { [string]: number }, icon: string, count: number } }
Config.Daily = { { cash = 10 }, { power = 10 }, { lucky = 1 }, { cash = 30 }, { crystals = 8 }, { lucky = 3 }, { crate = 1 } } :: { { [string]: number } } -- cash and power are minutes
Config.IndexLuck = 0.02 -- luck gained per animal discovered

return Config
