-- Joining the way a real phone does: the client is up long before the save has loaded, and Roblox may refuse our pictures.
-- lune run tests/join.luau [refused]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local rig = require("./rig")
local refused = process.args[1] == "refused"
local Players = rig.game:GetService("Players")
rig.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(1180, 760)
rig.lastInput = roblox.Enum.UserInputType.Touch
local Art = rig.require(rig.shared.Art)
if refused then
	for _, name in { "shop", "cash", "glove1", "paw", "halo" } do
		Art[name] = "rbxassetid://1"
	end
	rig.refuse = true
end
rig.loadDelay = 7
rig.run(rig.server.Main)
rig.step(0.5)
local me = rig.join("Slowpoke", 1)
Players.LocalPlayer = me
rig.run(rig.client.Main)
rig.step(0.2)
for _, g in me.PlayerGui:GetChildren() do
	g.AbsoluteSize = roblox.Vector2.new(1180, 760)
end
rig.step(20)
local function check(what, ok)
	if not ok then
		print("FAILED: " .. what)
		for _, e in rig.errors do
			print("  " .. tostring(e))
		end
		process.exit(1)
	end
end
local screen = me.PlayerGui.Game.Canvas.Screen
local State = rig.require(rig.client.Controllers.State)
local Lane = rig.require(rig.client.Controllers.Lane)
check("the save reached the client", State.data ~= nil)
check("the menus came up", screen.Visible and screen.Hud.Visible)
check("your glove is on screen", screen.Hud.Bar.Glove.Visible and #screen.Hud.Bar.Glove.Item:GetChildren() > 1)
check("there is a goal", State.data and rig.require(rig.client.UI.Hud).goal ~= nil)
check("icons fall back when pictures are refused", not refused or next(Art) == nil)
rig.moveTo(me, roblox.Vector3.new(0, 4, 8))
rig.step(1.5)
check("the punch zone starts", Lane.active)
check("no errors", #rig.errors == 0)
print("ok: a slow join works" .. (if refused then ", even without pictures" else ""))
process.exit(0)
