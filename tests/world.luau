-- Builds the real map with the real server code and writes every part to build/world.json for previews.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local rig = require("./rig")
local MESHLESS = require("./bricks").meshless
rig.run(rig.server.Main)
rig.step(1)
for _, e in rig.errors do
	print("ERROR " .. e)
end
local out, models, count = {}, {}, 0
local function rgb(c)
	return { c.R, c.G, c.B }
end
local function walk(o)
	if o.ClassName == "Terrain" then
		return
	end
	if o:IsA("Model") and o:GetAttribute("Look") and not MESHLESS(rig, o:GetAttribute("Look")) then
		table.insert(models, { id = o:GetAttribute("Look"), s = o:GetAttribute("Scale"), m = { o:GetPivot():GetComponents() } })
		return
	end
	if o:IsA("BasePart") and o.Transparency < 0.98 then
		count += 1
		local mesh = o:FindFirstChildOfClass("SpecialMesh")
		local shape = tostring(rawget(o, "_props").Shape or "")
		table.insert(out, { s = { o.Size.X, o.Size.Y, o.Size.Z }, m = { o.CFrame:GetComponents() }, c = rgb(o.Color), k = if mesh or shape:find("Ball") then "ball" elseif shape:find("Cylinder") then "disc" else "box", n = tostring(o.Material):find("Neon") ~= nil, t = o.Transparency, v = o.MaterialVariant == "Studs" })
	end
	for _, c in o:GetChildren() do
		walk(c)
	end
end
walk(rig.workspace)
fs.writeDir("build")
fs.writeFile("build/world.json", serde.encode("json", { parts = out, models = models }))
print(count .. " parts, " .. #models .. " models")
process.exit(if #rig.errors == 0 then 0 else 1)
