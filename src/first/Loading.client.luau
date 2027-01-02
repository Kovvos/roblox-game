-- Plain black until the opening scene has its first frame, then it lifts. No title, no bars, no words.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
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
local gui = make("ScreenGui", { Name = "Loading", DisplayOrder = 100, IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None, ResetOnSpawn = false }, Players.LocalPlayer:WaitForChild("PlayerGui"))
local cover = make("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, gui)
-- Three small dots in the corner, and only if it takes a while, so a slow phone never looks frozen.
local dots = {}
for i = 1, 3 do
	dots[i] = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -90 + i * 18, 1, -40), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }, cover)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, dots[i])
end
local started = os.clock()
local loop
loop = RunService.RenderStepped:Connect(function()
	local now = os.clock() - started
	for i, dot in dots do
		dot.BackgroundTransparency = if now < 2 then 1 else 0.6 - 0.4 * math.sin(now * 5 - i * 0.9)
	end
end)
local function done()
	if gui:GetAttribute("Done") then
		TweenService:Create(cover, TweenInfo.new(0.3), { GroupTransparency = 1 }):Play()
		task.wait(0.35)
		loop:Disconnect()
		gui:Destroy()
	end
end
gui:GetAttributeChangedSignal("Done"):Connect(done)
done()
