--!nonstrict
-- Glowing chevrons on the grass that run from your feet to wherever the current goal is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Hud = require(script.Parent.Parent.UI.Hud)
local Fx = require(script.Parent.Fx)
local Input = require(script.Parent.Input)
local Guide = {}
local player = Players.LocalPlayer
local COUNT, GAP = 7, 6

function Guide.start()
	local marks = {}
	for i = 1, COUNT do
		local pair = {}
		for k, s in { -1, 1 } do
			pair[k] = { part = Fx.part(Vector3.new(0.7, 0.12, 2.6), Vector3.zero, Color3.fromRGB(255, 214, 50), { Transparency = 1 }), at = CFrame.new(s * 0.75, 0, 0.4) * CFrame.Angles(0, s * 0.72, 0) }
		end
		marks[i] = pair
	end
	RunService.RenderStepped:Connect(function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local goal, color = nil, Color3.fromRGB(255, 214, 50)
		if root and Input.contextOf() == "hub" and not Hud.quiet() then
			if Hud.goal == "Box" and root.Position.Z > 20 then
				goal, color = Vector3.new(math.clamp(root.Position.X, -30, 30), 0, 9), Color3.fromRGB(255, 84, 70)
			elseif Hud.goal == "Pen" then
				local pens = ReplicatedStorage:FindFirstChild("Pens")
				local pen = pens and pens:FindFirstChild(tostring(player:GetAttribute("Plot")))
				goal, color = pen and pen:GetAttribute("Origin").Position, Color3.fromRGB(110, 255, 90)
			elseif Hud.goal == "Train" then
				local pens = ReplicatedStorage:FindFirstChild("Pens")
				local pen = pens and pens:FindFirstChild(tostring(player:GetAttribute("Plot")))
				goal = pen and pen:GetAttribute("Train")
			end
		end
		local from = root and Vector3.new(root.Position.X, 0, root.Position.Z)
		local flat = goal and Vector3.new(goal.X, 0, goal.Z)
		local far = if goal then (flat - from).Magnitude else 0
		for i, pair in marks do
			local d = 4 + (i - 1) * GAP + (os.clock() * 9) % GAP
			local seen = far > 9 and d < far - 5
			if seen then
				local face = CFrame.lookAt(from:Lerp(flat, d / far) + Vector3.new(0, 0.35, 0), flat + Vector3.new(0, 0.35, 0))
				local fade = math.clamp(math.min(d / 8, (COUNT * GAP + 4 - d) / 12), 0, 1)
				for _, one in pair do
					one.part.CFrame, one.part.Color, one.part.Transparency = face * one.at, color, 1 - fade * 0.85
				end
			elseif pair[1].part.Transparency < 1 then
				pair[1].part.Transparency, pair[2].part.Transparency = 1, 1
			end
		end
	end)
end

return Guide
