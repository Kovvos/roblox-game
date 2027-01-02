--!nonstrict
-- The floating "Upgrade" label at the pads: a hand you can tap, the thing's name, and what it does.
-- Also turns prices red while you can't pay, and puts a red mark over the sign when you can.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Art = require(Shared.Art)
local Config = require(Shared.Config)
local Rules = require(Shared.Rules)
local Kit = require(script.Parent.Parent.UI.Kit)
local Input = require(script.Parent.Input)
local State = require(script.Parent.State)
local Prompts = {}
local make, C = Kit.make, Kit.Color
local player = Players.LocalPlayer
local RED, WHITE = Color3.fromRGB(255, 62, 62), Color3.fromRGB(255, 255, 255)

function Prompts.start()
	local open = {}
	local home = make("ScreenGui", { Name = "Prompts", ResetOnSpawn = false, Parent = player:WaitForChild("PlayerGui") })
	local function hide(prompt)
		if open[prompt] then
			open[prompt]:Destroy()
			open[prompt] = nil
		end
	end
	ProximityPromptService.PromptShown:Connect(function(prompt, kind)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end
		hide(prompt)
		local gui = make("BillboardGui", { Name = "Prompt", Adornee = prompt.Parent, AlwaysOnTop = true, Active = true, LightInfluence = 0, Size = UDim2.fromOffset(250, 64), StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0), Parent = home })
		local button = make("TextButton", { Name = "Tap", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui }, { make("UIScale", { Scale = 0.6 }) })
		local image = Art.hand or ""
		if kind == Enum.ProximityPromptInputType.Gamepad then
			image = Input.picture(prompt.GamepadKeyCode) or image
		end
		make("ImageLabel", { Name = "Hand", BackgroundTransparency = 1, Size = UDim2.fromOffset(60, 60), Position = UDim2.fromOffset(0, 2), Image = image, ScaleType = Enum.ScaleType.Fit, Parent = button })
		Kit.text(prompt.ObjectText, 17, { Position = UDim2.fromOffset(70, 6), Size = UDim2.fromOffset(180, 20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(196, 200, 212), Parent = button }, 2)
		Kit.text(prompt.ActionText, 25, { Position = UDim2.fromOffset(70, 27), Size = UDim2.fromOffset(180, 30), TextXAlignment = Enum.TextXAlignment.Left, Parent = button }, 3)
		Kit.tween(button.UIScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
		button.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				button.UIScale.Scale = 0.86
				Kit.tween(button.UIScale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
				prompt:InputHoldBegin()
				prompt:InputHoldEnd()
			end
		end)
		open[prompt] = gui
	end)
	ProximityPromptService.PromptHidden:Connect(hide)
	Input.prompted = function()
		return next(open) ~= nil
	end
	task.spawn(function()
		while true do
			task.wait(0.4)
			local data, map = State.data, workspace:FindFirstChild("Map")
			local plot = map and map:FindFirstChild("Plot" .. tostring(player:GetAttribute("Plot")), true)
			if data and plot then
				for name, cost in { PenPad = if data.slots < Config.Pen.Max then Rules.slotCost(data.slots) else false, BagPad = if data.bag < Config.Bag.MaxLevel then Rules.bagCost(data.bag) else false } do
					local sign, alert = plot:FindFirstChild(name .. "Sign", true), plot:FindFirstChild(name .. "Alert", true)
					if sign and alert then
						local can = cost and data.cash >= cost
						sign.Gui.Cost.TextColor3 = if cost and not can then RED else WHITE
						alert.Alert.Enabled = can == true and not Kit.anyOpen()
					end
				end
			end
		end
	end)
end

return Prompts
