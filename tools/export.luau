-- Writes the sculpts named on the command line (or every animal not yet voxelized) to build/sculpts.json.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local rig = require("../tests/rig")
local Creatures = rig.load("tools/sculpts/Creatures.luau")
local have = fs.readFile("src/shared/Voxels.luau")
local out = {}
for _, id in Creatures.Ids do
	if not (process.args[1] == "all" or table.find(process.args, id) or (process.args[1] ~= "all" and #process.args == 0 and not string.find(have, "\t" .. id .. " = "))) then
		continue
	end
	local spec = Creatures.get(id)
	local shapes, looks, joints = {}, {}, { _ = { 0, 0, 0 } }
	for _, s in spec.shapes do
		table.insert(shapes, { t = s.tag or "", g = s.group, k = s.kind, s = { s.size.X, s.size.Y, s.size.Z }, m = { s.cf:GetComponents() } })
	end
	for g, l in spec.looks do
		looks[g] = { c = { l.color.R, l.color.G, l.color.B }, glow = l.glow }
	end
	for tag, at in spec.joints or {} do
		joints[tag] = { at.X, at.Y, at.Z }
	end
	table.insert(out, { id = id, name = Creatures.Names[id], kind = if string.find(id, "boss") then "boss" else "animal", shapes = shapes, looks = looks, joints = joints, move = spec.kind, coat = spec.coat })
end
fs.writeDir("build")
fs.writeFile("build/sculpts.json", serde.encode("json", out))
print(#out .. " sculpts")
