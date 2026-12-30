-- Writes every sculpt to build/sculpts.json for tools/voxelize.py.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local rig = require("../tests/rig")
local out = {}
local function flat(id, name, kind, spec)
	local shapes, looks, joints = {}, {}, {}
	for _, s in spec.shapes do
		table.insert(shapes, { t = s.tag or "", g = s.group, k = s.kind, s = { s.size.X, s.size.Y, s.size.Z }, m = { s.cf:GetComponents() } })
	end
	for g, l in spec.looks do
		looks[g] = { c = { l.color.R, l.color.G, l.color.B }, glow = l.glow }
	end
	for tag, at in spec.joints or {} do
		joints[tag] = { at.X, at.Y, at.Z }
	end
	joints._ = { 0, 0, 0 }
	table.insert(out, { id = id, name = name, kind = kind, shapes = shapes, looks = looks, joints = joints })
end
local Creatures = rig.load("tools/sculpts/Creatures.luau")
for _, id in Creatures.Ids do
	flat(id, Creatures.Names[id], if string.find(id, "boss") then "boss" else "animal", Creatures.get(id))
end
local Scenery = rig.load("tools/sculpts/Scenery.luau", { Creatures = Creatures })
for _, id in Scenery.Ids do
	flat(id, id, "prop", Scenery.get(id))
end
-- Eggs are drawn part by part, so read the parts back as shapes.
local EggModel = rig.load("tools/sculpts/EggModel.luau", { Config = rig.require(rig.shared.Config), Eggs = rig.require(rig.shared.Eggs) })
local Eggs = rig.require(rig.shared.Eggs)
for _, egg in Eggs.List do
	local shapes, looks = {}, {}
	for _, p in EggModel.build(egg.id, false):GetChildren() do
		local key = if p.Name == "ShellTop" then "Shell" else p.Name
		local n = 1
		while looks[key] and (looks[key].color ~= p.Color or looks[key].glow ~= (tostring(p.Material) == "Neon")) and n < 9 do
			n += 1
			key = p.Name .. n
		end
		looks[key] = { color = p.Color, glow = string.find(tostring(p.Material), "Neon") ~= nil }
		local mesh = p:FindFirstChildOfClass("SpecialMesh")
		table.insert(shapes, { group = key, kind = if mesh then "ball" elseif string.find(tostring(p.Shape or ""), "Cylinder") then "disc" else "box", size = p.Size, cf = p.CFrame })
	end
	flat("egg_" .. egg.id, egg.name, "egg", { shapes = shapes, looks = looks })
end
fs.writeDir("build")
fs.writeFile("build/sculpts.json", serde.encode("json", out))
print(#out .. " sculpts")
