--!strict
-- The 40 eggs: every zone has one of each rarity.

export type Feature = { any }
export type Egg = {
	id: string,
	name: string,
	zone: number,
	rarity: number,
	shell: Color3,
	features: { Feature },
}

local c = Color3.fromRGB
local WHITE, INK = c(255, 250, 240), c(44, 36, 46)
local LEAF, GOLD = c(76, 170, 72), c(255, 200, 60)

local function egg(name: string, shell: Color3, features: { Feature }): any
	return { name = name, shell = shell, features = features }
end

-- Each row runs Common to Divine. Feature shapes are drawn by EggModel.
local pages: { { any } } = {
	{
		egg("Daisy Egg", c(255, 244, 214), { { "petals", 0.72, 7, WHITE }, { "cap", GOLD } }),
		egg("Clover Egg", c(142, 214, 112), { { "spots", 9, c(84, 168, 74), 0.5 }, { "leaves", LEAF } }),
		egg("Honeycomb Egg", c(255, 190, 64), { { "bands", { -0.45, 0, 0.45 }, c(196, 118, 36) }, { "spots", 6, c(255, 226, 130), 0.42 } }),
		egg("Sunflower Egg", c(120, 78, 50), { { "petals", 0.3, 12, c(255, 208, 48) }, { "petals", 0.55, 9, c(255, 176, 32) }, { "leaves", LEAF } }),
		egg("Stag Egg", c(188, 132, 86), { { "horns", c(246, 226, 188), true }, { "spots", 8, WHITE, 0.32 }, { "bands", { -0.4 }, LEAF } }),
		egg("Thunder Bloom Egg", c(70, 84, 150), { { "crystals", 6, c(255, 232, 70), 0.9 }, { "petals", 0.05, 10, c(132, 112, 228) } }),
		egg("Moonpetal Egg", c(40, 48, 92), { { "petals", 0.35, 9, c(150, 240, 255), true }, { "ring", c(190, 246, 255), 18 }, { "spots", 8, c(220, 250, 255), 0.24, true } }),
		egg("Evergarden Egg", c(255, 252, 232), { { "wings", c(132, 226, 128) }, { "crown", 7, GOLD }, { "petals", -0.1, 12, c(255, 158, 190) }, { "halo", GOLD } }),
	},
	{
		egg("Terracotta Egg", c(214, 120, 78), { { "bands", { 0.1 }, c(250, 214, 168) } }),
		egg("Cactus Egg", c(82, 172, 104), { { "spikes", 14, c(244, 250, 214), 0.45 }, { "cap", c(255, 104, 150) } }),
		egg("Fossil Egg", c(230, 212, 176), { { "bands", { -0.5, -0.2, 0.1, 0.4 }, c(168, 138, 104) } }),
		egg("Scarab Egg", c(30, 118, 128), { { "wings", c(54, 188, 176) }, { "bands", { 0.5 }, GOLD } }),
		egg("Sandstorm Egg", c(236, 188, 108), { { "ring", c(255, 226, 160), 24 }, { "ring", c(206, 142, 70), -16 }, { "crown", 5, c(148, 92, 52) } }),
		egg("Sun Idol Egg", c(196, 62, 44), { { "crown", 9, GOLD }, { "bands", { -0.35, 0.35 }, GOLD }, { "crystals", 5, c(64, 222, 204), 0.7 } }),
		egg("Mirage Egg", c(120, 236, 220), { { "ring", c(255, 160, 100), 32, true }, { "crystals", 8, c(255, 214, 164), 1 }, { "spots", 8, WHITE, 0.28, true } }),
		egg("Canyon King Egg", c(255, 214, 96), { { "horns", c(120, 48, 40), false }, { "crown", 8, c(255, 246, 200) }, { "wings", c(228, 96, 56) }, { "halo", c(255, 240, 170) } }),
	},
	{
		egg("Snowball Egg", c(244, 250, 255), { { "spots", 8, c(196, 224, 246), 0.5 } }),
		egg("Icicle Egg", c(158, 216, 250), { { "crown", 6, c(230, 248, 255) } }),
		egg("Penguin Egg", c(50, 62, 88), { { "belly", WHITE }, { "beak", c(255, 164, 50) } }),
		egg("Glacier Egg", c(94, 170, 234), { { "crystals", 9, c(206, 242, 255), 0.95 } }),
		egg("Mammoth Egg", c(146, 98, 72), { { "horns", c(255, 246, 222), false }, { "bands", { 0.35, 0.55 }, c(108, 68, 52) } }),
		egg("Aurora Egg", c(38, 58, 112), { { "ring", c(92, 255, 184), 14, true }, { "ring", c(190, 120, 255), -26, true }, { "spots", 7, WHITE, 0.22, true } }),
		egg("Blizzard Heart Egg", c(216, 244, 255), { { "crystals", 12, c(110, 206, 255), 1.15 }, { "ring", WHITE, 0, true }, { "crown", 6, c(120, 214, 255) } }),
		egg("Eternal Winter Egg", c(236, 250, 255), { { "wings", c(170, 226, 255) }, { "horns", c(128, 196, 255), true }, { "halo", c(210, 246, 255) }, { "crystals", 6, c(255, 214, 246), 0.8 } }),
	},
	{
		egg("Charcoal Egg", c(72, 66, 74), { { "spots", 9, c(108, 100, 108), 0.46 } }),
		egg("Ember Egg", c(236, 104, 52), { { "spots", 9, c(255, 202, 84), 0.4, true } }),
		egg("Obsidian Egg", c(46, 38, 60), { { "crystals", 8, c(118, 92, 160), 0.85 } }),
		egg("Magma Egg", c(66, 46, 50), { { "bands", { -0.4, 0, 0.4 }, c(255, 126, 36), true }, { "spikes", 8, c(50, 36, 42), 0.5 } }),
		egg("Drake Egg", c(178, 44, 48), { { "horns", c(60, 44, 50), false }, { "spikes", 12, c(255, 150, 60), 0.5 } }),
		egg("Volcano Egg", c(82, 56, 58), { { "crown", 9, c(255, 116, 32), true }, { "ring", c(255, 176, 60), 10, true }, { "spots", 7, c(255, 96, 40), 0.4, true } }),
		egg("Ashwing Egg", c(54, 48, 60), { { "wings", c(255, 112, 40), true }, { "crown", 7, c(255, 206, 90), true }, { "bands", { -0.3 }, c(255, 112, 40), true } }),
		egg("Sunforge Egg", c(255, 226, 128), { { "ring", c(255, 250, 214), 20, true }, { "ring", c(255, 146, 44), -20, true }, { "crown", 10, c(255, 160, 44), true }, { "halo", c(255, 250, 210) } }),
	},
	{
		egg("Moonrock Egg", c(176, 176, 196), { { "spots", 10, c(134, 134, 158), 0.52 } }),
		egg("Comet Egg", c(72, 122, 214), { { "crown", 6, c(172, 236, 255), true } }),
		egg("Ringworld Egg", c(236, 188, 128), { { "ring", c(214, 142, 98), 22 }, { "bands", { -0.3, 0.3 }, c(250, 218, 170) } }),
		egg("Nebula Egg", c(98, 54, 162), { { "spots", 14, c(255, 128, 218), 0.42, true }, { "ring", c(120, 206, 255), 34 } }),
		egg("Eclipse Egg", INK, { { "halo", c(255, 180, 60) }, { "bands", { 0 }, c(255, 196, 84), true }, { "crystals", 6, c(255, 176, 60), 0.8 } }),
		egg("Quasar Egg", c(36, 34, 96), { { "ring", c(94, 232, 255), 0, true }, { "ring", c(255, 98, 206), 50, true }, { "crown", 6, c(255, 255, 255), true } }),
		egg("Void Egg", c(20, 14, 34), { { "horns", c(168, 82, 255), true }, { "ring", c(190, 100, 255), 28, true }, { "spots", 9, c(210, 150, 255), 0.26, true } }),
		egg("Genesis Egg", c(255, 255, 255), { { "wings", c(255, 236, 160) }, { "ring", c(130, 220, 255), 26, true }, { "ring", c(255, 150, 220), -26, true }, { "crown", 9, GOLD }, { "halo", GOLD } }),
	},
}

local Eggs = {}
Eggs.List = {} :: { Egg }
Eggs.ById = {} :: { [string]: Egg }

for zone, page in pages do
	for rarity, raw in page do
		local id = `z{zone}r{rarity}`
		local entry: Egg = { id = id, name = raw.name, zone = zone, rarity = rarity, shell = raw.shell, features = raw.features }
		table.insert(Eggs.List, entry)
		Eggs.ById[id] = entry
	end
end

-- The wrapped prize in Burrowback's nest. Its contents are rolled when it gets home.
Eggs.Royal = {
	id = "royal", name = "Royal Egg", zone = 0, rarity = 5, shell = c(120, 54, 168),
	features = { { "bands", { -0.4, 0.05 }, GOLD }, { "crown", 7, GOLD }, { "spots", 6, c(255, 236, 160), 0.3, true } },
} :: Egg

function Eggs.get(id: string): Egg
	return Eggs.ById[id] or Eggs.Royal
end

function Eggs.idFor(zone: number, rarity: number): string
	return `z{zone}r{rarity}`
end

return Eggs
