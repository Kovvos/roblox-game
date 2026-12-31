--!strict
-- All 55 animals. The id is the zone and rarity: z3r7 is the seventh rarity of Frost Hollow's set.
local Animals = {}
export type Animal = { id: string, name: string, zone: number, rarity: number, base: number, odds: number }

-- Model sets don't follow zone order: candy animals (set 6) live in zone 4.
local SET_ZONE = { 1, 2, 3, 5, 6, 4 }
local NAMES = {
	{ "Daisy Bunny", "Clover Lamb", "Honey Bear", "Sunflower Lion", "Golden Stag", "Thunder Unicorn", "Moon Fox", "Evergarden Dragon" },
	{ "Clay Armadillo", "Cactus Hedgehog", "Bone Brute", "Jewel Scarab", "Sand Cobra", "Sun Sphinx", "Mirage Djinn", "Canyon Thunderbird" },
	{ "Snow Seal", "Frost Fox", "Royal Penguin", "Ice Bear", "Woolly Mammoth", "Aurora Wolf", "Yeti Titan", "Winter Wyrm" },
	{ "Coal Pup", "Ember Salamander", "Obsidian Panther", "Magma Turtle", "Fire Drake", "Volcano Golem", "Ashwing Phoenix", "Sunforge Griffin" },
	{ "Moonrock Cub", "Comet Cat", "Ringworld Whale", "Nebula Jelly", "Eclipse Raven", "Quasar Serpent", "Void Hydra", "Genesis Dragon" },
	{ "Gumdrop Bunny", "Peppermint Cat", "Cookie Bear", "Jingle Reindeer", "Snowcone Owl", "Nutcracker Ram", "Gingerbread Golem", "Sugarplum Dragon" },
}
local ODDS = { 2, 4, 8, 16, 36, 80, 300, 1200 }

Animals.List = {} :: { Animal }
Animals.ById = {} :: { [string]: Animal }
Animals.ByZone = { {}, {}, {}, {}, {}, {}, {} } :: { { Animal } }

local function add(a: Animal)
	table.insert(Animals.List, a)
	table.insert(Animals.ByZone[a.zone], a)
	Animals.ById[a.id] = a
end
for set, names in NAMES do
	local zone = SET_ZONE[set]
	for rarity, name in names do
		add({ id = `z{set}r{rarity}`, name = name, zone = zone, rarity = rarity, base = math.floor(4 * 14 ^ (zone - 1) * 2.1 ^ (rarity - 1)), odds = ODDS[rarity] })
	end
end
-- Zone 7 means "not found in the lane": the Snowglobe Crate and the Frost Cavern boss.
-- Their income follows the owner's best zone, so they stay useful.
for i, name in { "Ornament Crab", "Mitten Seal", "Tinsel Fox", "Sleigh Bear", "Chimney Phoenix", "Polaris Serpent" } do
	add({ id = `z7r{i}`, name = name, zone = 7, rarity = i + 2, base = ({ 3, 5, 9, 18, 45, 200 })[i], odds = ({ 3, 4, 6, 9, 20, 100 })[i] })
end
add({ id = "boss3", name = "Frostmaw", zone = 7, rarity = 8, base = 300, odds = 40 })
table.sort(Animals.List, function(a: Animal, b: Animal): boolean
	return if a.zone == b.zone then a.rarity < b.rarity else a.zone < b.zone
end)

return Animals
