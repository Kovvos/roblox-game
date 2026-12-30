-- Runs the real client, opens every menu, and writes what it built to build/screens.json.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local rig = require("./rig")
local W, H, TOUCH = tonumber(process.args[1]) or 1180, tonumber(process.args[2]) or 820, process.args[3] ~= "pc"

local Players = rig.game:GetService("Players")
rig.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(W, H)
rig.game:GetService("UserInputService").TouchEnabled = TOUCH
rig.game:GetService("UserInputService").MouseEnabled = not TOUCH
rig.run(rig.server.Main)
rig.step(0.5)
local me = rig.join("Kovos", 1)
Players.LocalPlayer = me
rig.step(2)
local S = rig.require(rig.server.Services.Sessions)
local Data = rig.require(rig.server.Services.DataService)
local Bases = rig.require(rig.server.Services.BaseService)
local a = S.get(me)
a.data.cash, a.data.zones, a.data.shovel = 48200, 2, 4
a.data.up = { speed = 4, luck = 3, carry = 2, slots = 14 }
a.data.speed, a.data.mill, a.data.trails, a.data.trail = 5200, 3, 2, 2
local Ids = rig.require(rig.shared.StoreIds)
for i, item in rig.require(rig.shared.Config).Passes do
	Ids.passes[item.key] = i
end
for i, item in rig.require(rig.shared.Config).Products do
	Ids.products[item.key] = 100 + i
end
for i = 1, 24 do
	local egg = Data.grantEgg(a, `z{(i * 7) % 5 + 1}r{(i * 3) % 8 + 1}`, i % 9 == 0)
	if egg and i % 6 ~= 0 then
		egg.a, egg.h = true, nil
		a.data.pets[egg.i] = 1
	end
end
a.data.pet = a.data.eggs[2].u
Bases.refresh(a)

local realNew = rig.new
local function abs(gui)
	gui.AbsoluteSize = roblox.Vector2.new(W, H - 58)
end
local screenGuis = me.PlayerGui
rig.run(rig.client.Main)
rig.step(0.2)
for _, g in screenGuis:GetChildren() do
	abs(g)
end
rig.step(3)

local function rgb(c)
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end
local function part(p)
	local cf = p.CFrame
	local mesh = p:FindFirstChildOfClass("SpecialMesh")
	return { s = { p.Size.X, p.Size.Y, p.Size.Z }, m = { cf:GetComponents() }, c = rgb(p.Color), k = if mesh then "ball" elseif p:IsA("WedgePart") then "wedge" elseif rawget(p, "_props").Shape and tostring(p.Shape):find("Cylinder") then "disc" else "box", n = p.Material == roblox.Enum.Material.Neon, t = p.Transparency }
end
local function parts(root, models)
	local out = {}
	for _, d in root:GetDescendants() do
		if models and d:IsA("Model") and d:GetAttribute("Scale") then
			table.insert(models, { id = d:GetAttribute("Look"), s = d:GetAttribute("Scale"), m = { d:GetPivot():GetComponents() } })
			continue
		elseif models and d.Parent:IsA("Model") and d.Parent:GetAttribute("Scale") then
			continue
		end
		if d:IsA("BasePart") and d.Transparency < 0.98 then
			table.insert(out, part(d))
		end
	end
	return out
end
local function u2(u)
	return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end
local function dump(o)
	local class = o.ClassName
	local n = { class = class, name = o.Name, kids = {} }
	if o:IsA("GuiObject") then
		if not o.Visible then
			return nil
		end
		n.size, n.pos, n.anchor = u2(o.Size), u2(o.Position), { o.AnchorPoint.X, o.AnchorPoint.Y }
		n.bg, n.bgt, n.z, n.order, n.rot = rgb(o.BackgroundColor3), o.BackgroundTransparency, o.ZIndex, o.LayoutOrder, o.Rotation
		n.clip = o.ClipsDescendants
		if class == "TextLabel" or class == "TextButton" then
			n.text, n.ts, n.tc = o.Text, o.TextSize, rgb(o.TextColor3)
			n.font = if tostring(o.Font):find("Luckiest") then "d" else "b"
			n.wrap, n.left = o.TextWrapped == true, tostring(o.TextXAlignment):find("Left") ~= nil
			n.lh = o.LineHeight
		end
		if class == "ViewportFrame" then
			local c = o:FindFirstChildOfClass("Camera")
			n.parts = parts(o)
			n.cam = { c.CFrame:GetComponents() }
			n.dark = rawget(o, "_props").ImageColor3 ~= nil
			return n
		end
	elseif class == "UIStroke" then
		n.w, n.c, n.text = o.Thickness, rgb(o.Color), tostring(o.ApplyStrokeMode):find("Contextual") ~= nil
	elseif class == "UICorner" then
		n.r = o.CornerRadius.Offset
	elseif class == "UIListLayout" then
		n.gap, n.h, n.al = o.Padding.Offset, tostring(o.FillDirection):find("Horizontal") ~= nil, tostring(o.HorizontalAlignment):match("%w+$")
	elseif class == "UIGridLayout" then
		n.cell, n.gapg = u2(o.CellSize), u2(o.CellPadding)
	elseif class == "UIPadding" then
		n.p = { o.PaddingLeft.Offset, o.PaddingTop.Offset }
	elseif class == "UIScale" then
		n.s = o.Scale
	end
	for _, c in o:GetChildren() do
		local k = dump(c)
		if k then
			table.insert(n.kids, k)
		end
	end
	return n
end

for _, e in rig.errors do
	print("STARTUP " .. e)
end
local shots = {}
local function shot(name)
	rig.step(0.4)
	local tree = {}
	for _, g in screenGuis:GetChildren() do
		table.insert(tree, dump(g))
	end
	table.insert(shots, { name = name, tree = tree })
end
local canvas = screenGuis.Game.Canvas
local grid
for _, c in canvas.Left:GetChildren() do
	if c:FindFirstChild("Shop") then
		grid = c
	end
end
local function press(object)
	object.Activated:Fire()
	rig.step(0.3)
end
shot("hud")
local function tab(panel, n)
	press(canvas[panel].Body.Tabs:GetChildren()[n + 1])
end
press(grid.Shop)
shot("shop")
tab("Shop", 2)
shot("upgrades")
tab("Shop", 3)
shot("zones")
press(grid.Eggs)
for _, d in canvas["My Eggs"]:GetDescendants() do
	if d.ClassName == "TextButton" and d.Parent.ClassName == "ScrollingFrame" then
		press(d)
		break
	end
end
shot("eggs")
press(grid.Index)
shot("index")
press(grid.Rebirth)
shot("rebirth")
press(grid.Rewards)
shot("rewards")
tab("Rewards", 2)
shot("achievements")
press(grid.Settings)
shot("settings")
press(grid.Speed)
shot("mills")
tab("Speed", 2)
shot("trails")
tab("Speed", 3)
shot("races")
press(grid.Potions)
shot("potions")
press(grid.Store)
shot("store")
press(grid.Store)
local remotes = rig.game:GetService("ReplicatedStorage").Remotes
remotes.Fx:FireClient(me, "hatched", 1, "z3r8", false, 1, true)
remotes.Fx:FireClient(me, "announce", "Kovos hatched a Divine Winter Wyrm!", 8)
remotes.Toast:FireClient(me, "Bag full. Take your eggs home.", "warn")
rig.step(0.2)
shot("reveal")

-- Fire every effect once so a typo in a rare one can't hide.
for _, e in {
	{ "coins", 5, roblox.Vector3.new(0, 0, 0) }, { "pickup", 1, roblox.Vector3.new(0, 0, 0) }, { "deposit", 1, 3 }, { "upgrade", 1, "Luck 2" }, { "zone", 1, 2 }, { "rebirth", 1, 1 },
	{ "gift", "z1r5" }, { "gift", nil, 500 }, { "shield", 1 }, { "stealAlert", 1, "Clover Lamb" }, { "found", 1, "z2r6", true, roblox.Vector3.new(0, 0, 150) }, { "lairTaken", 1, 2, "z2r5" }, { "dashStart" }, { "dashPoint" }, { "dashDone", 2, 31.5, 1200, 300 }, { "bought", 1, "VIP" }, { "hatched", 1, "z1r1", false }, { "stealSafe" }, { "stealStart", 1, 1 }, { "stealDone", 1, 1 }, { "bonk", 1, 1 },
	{ "caught", 1, roblox.Vector3.new(0, 0, 0) },
} :: { any } do
	remotes.Fx:FireClient(me, e[1], e[2], e[3], e[4], e[5], e[6])
	rig.step(0.3)
end
for layer = 0, 3 do
	remotes.TileFx:FireClient(me, 5, 0.5, 1, layer)
end
rig.step(1)

-- Dig for real through the client's own input code.
local tile = rig.workspace.Map.Tiles:GetChildren()[40]
a.exemptUntil = rig.now + 3
rig.moveTo(me, tile.Position + roblox.Vector3.new(0, 6, 0))
local before = a.data.stats.dug
rig.game:GetService("UserInputService").InputBegan:Fire({ UserInputType = roblox.Enum.UserInputType.MouseButton1, KeyCode = roblox.Enum.KeyCode.A }, false)
rig.step(6)
print("client dug", a.data.stats.dug - before, "blocks in 6s")
rig.step(240)

fs.writeDir("build")
fs.writeFile(process.args[4] or "build/screens.json", serde.encode("json", { w = W, h = H - 58, shots = shots }))
if process.args[5] then
	-- Reset the pit so the map picture is clean, then export the world.
	rig.workspace.CurrentCamera.CFrame = roblox.CFrame.new(a.base.cf.Position)
	rig.step(6)
	local models = {}
	local list = parts(rig.workspace, models)
	print(#list .. " plain parts, " .. #models .. " models")
	fs.writeFile("build/world.json", serde.encode("json", { parts = list, models = models }))
end
for _, e in rig.errors do
	print("ERROR " .. e)
end
process.exit(if #rig.errors == 0 and a.data.stats.dug > before then 0 else 1)
