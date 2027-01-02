-- The very first thing on screen: our own title card, with every Roblox button out of the way.
-- It stays up until you are standing in the world, then the client fades it out by setting "Done" on it.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
ReplicatedFirst:RemoveDefaultLoadingScreen()
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
end)

local function make(class, props, parent)
	local o = Instance.new(class)
	for key, value in props do
		o[key] = value
	end
	o.Parent = parent
	return o
end
local player = Players.LocalPlayer
local gui = make("ScreenGui", { Name = "Loading", DisplayOrder = 100, IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None, ResetOnSpawn = false }, player:WaitForChild("PlayerGui"))
local card = make("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, gui)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(36, 92, 236), Color3.fromRGB(14, 18, 70)) }, card)
-- Spotlights that sweep behind the title.
local beams = {}
for i = 1, 6 do
	beams[i] = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale((i - 0.5) / 6, -0.15), Size = UDim2.fromScale(0.09, 1.5), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.9, BorderSizePixel = 0 }, card)
end
local function words(text, size, at, color, parent)
	local label = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = size, FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy), Text = text, TextScaled = true, TextColor3 = color, ZIndex = 3 }, parent)
	make("UIStroke", { Thickness = 4, Color = Color3.fromRGB(20, 16, 42) }, label)
	return label
end
-- Plain words first. The painted logo takes over as soon as its picture is here.
local title = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.43), Size = UDim2.fromScale(0.62, 0.62), BackgroundTransparency = 1, ZIndex = 3 }, card)
make("UIAspectRatioConstraint", { AspectRatio = 1024 / 600 }, title)
local pulse = make("UIScale", {}, title)
local top = words("BOX AN", UDim2.fromScale(0.7, 0.3), UDim2.fromScale(0.5, 0.3), Color3.new(1, 1, 1), title)
local bottom = words("ANIMAL!", UDim2.fromScale(1, 0.46), UDim2.fromScale(0.5, 0.66), Color3.fromRGB(255, 196, 40), title)
task.spawn(function()
	local art = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Art"))
	if art.logo then
		local picture = make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = art.logo, ScaleType = Enum.ScaleType.Fit, ImageTransparency = 1, ZIndex = 4 }, title)
		pcall(function()
			ContentProvider:PreloadAsync({ picture })
		end)
		if picture.IsLoaded then
			picture.ImageTransparency = 0
			top:Destroy()
			bottom:Destroy()
			pulse.Scale = 1.25
			TweenService:Create(pulse, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
	end
end)
-- Three ring ropes that fill up one after another.
local ropes = {}
for i, color in { Color3.fromRGB(255, 52, 70), Color3.new(1, 1, 1), Color3.fromRGB(70, 150, 255) } do
	local back = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.83, (i - 1) * 15), Size = UDim2.new(0.34, 0, 0, 7), BackgroundColor3 = Color3.fromRGB(10, 12, 50), BorderSizePixel = 0, ZIndex = 3 }, card)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, back)
	ropes[i] = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 3 }, back)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, ropes[i])
end
words("Getting the ring ready...", UDim2.fromScale(0.4, 0.045), UDim2.fromScale(0.5, 0.79), Color3.new(1, 1, 1), card)

local started = os.clock()
local loop
loop = RunService.RenderStepped:Connect(function()
	local now = os.clock() - started
	for i, beam in beams do
		beam.Rotation = math.sin(now * 0.8 + i * 1.3) * 22
	end
	title.Rotation = math.sin(now * 1.7) * 1.4
	local progress = (1 - math.exp(-now / 4)) * (if game:IsLoaded() then 1 else 0.7)
	for i, rope in ropes do
		rope.Size = UDim2.fromScale(math.clamp(progress * 3 - (i - 1), 0, 1), 1)
	end
end)
local function done()
	if gui:GetAttribute("Done") then
		TweenService:Create(card, TweenInfo.new(0.3), { GroupTransparency = 1 }):Play()
		task.wait(0.35)
		loop:Disconnect()
		gui:Destroy()
	end
end
gui:GetAttributeChangedSignal("Done"):Connect(done)
done()
