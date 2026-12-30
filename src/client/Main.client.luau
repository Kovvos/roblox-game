--!strict
-- Builds the interface and starts the client controllers.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Controllers = script.Parent:WaitForChild("Controllers")
local UI = script.Parent:WaitForChild("UI")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local Kit = require(UI.Kit)
local Hud = require(UI.Hud) :: any
local Panels = require(UI.Panels)
local State = require(Controllers.State)
local Dig = require(Controllers.Dig)
local Effects = require(Controllers.Effects)
local World = require(Controllers.World)
local Creatures = require(Controllers.Creatures)
local Music = require(Controllers.Music)
local Speed = require(Controllers.Speed)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)

local gui = Kit.make("ScreenGui", { Name = "Game", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, Parent = playerGui })
local touchGui = Kit.make("ScreenGui", { Name = "Touch", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, DisplayOrder = -1, Parent = playerGui })

-- Layouts are drawn for 1280 x 720 and scaled to fit any screen.
local canvas = Kit.make("Frame", { Name = "Canvas", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Parent = gui })
local scale = Kit.make("UIScale", { Parent = canvas })
local function fit()
	local size = gui.AbsoluteSize
	if size.X < 1 then
		return
	end
	local s = math.clamp(math.min(size.X / 1180, size.Y / 640), 0.5, 1.5)
	scale.Scale = s
	canvas.Size = UDim2.fromOffset(size.X / s, size.Y / s)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

local open = Panels.build(canvas)
Hud.build(canvas, open)
local reveal = Hud.buildReveal(canvas)
Effects.start(reveal)
World.start(open)
Creatures.start()
Speed.start(canvas)
Music.start()

-- VIP players get a tag in chat.
TextChatService.OnIncomingMessage = function(message: TextChatMessage)
	local source = message.TextSource
	local speaker = source and Players:GetPlayerByUserId(source.UserId)
	local look = Instance.new("TextChatMessageProperties")
	if speaker and speaker:GetAttribute("Vip") then
		look.PrefixText = `<font color="#ffce40">[VIP]</font> {message.PrefixText}`
	end
	return look
end

Dig.onSwing = function()
	Effects.swing(player)
end
Dig.onLocked = function(zone: number)
	Hud.toast(`{Config.Zones[zone].name} is locked. Unlock it in the Shop.`, "warn")
end

UserInputService.InputBegan:Connect(function(input, taken)
	if input.KeyCode == Enum.KeyCode.ButtonB then
		Kit.closeAll()
		GuiService.SelectedObject = nil
	elseif input.KeyCode == Enum.KeyCode.ButtonY and not taken then
		open.Shop()
		GuiService:Select(canvas)
	end
end)

State.start()
Dig.start(touchGui)
