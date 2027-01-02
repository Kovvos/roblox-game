--!nonstrict
-- One place for every way to play: touch, controller, or keyboard and mouse.
-- Knows which one is in use, which screen is active, and what each button does there.
local GuiService = game:GetService("GuiService")
local HapticService = game:GetService("HapticService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local Input = { mode = "keyboard", vibrate = function() return true end, contextOf = function() return "hub" end, prompted = function() return false end }
local K = Enum.KeyCode
local binds, watchers, sticks = {}, {}, { [K.Thumbstick1] = Vector2.zero, [K.Thumbstick2] = Vector2.zero }
local current = "hub"

local function modeOf(kind)
	local name = kind.Name
	if string.sub(name, 1, 7) == "Gamepad" then
		return "gamepad"
	elseif name == "Touch" then
		return "touch"
	elseif name == "Keyboard" or string.sub(name, 1, 5) == "Mouse" then
		return "keyboard"
	end
	return nil
end

-- fn runs now and whenever the device or the active screen changes.
function Input.watch(fn)
	table.insert(watchers, fn)
	fn(Input.mode, current)
	return function()
		local at = table.find(watchers, fn)
		if at then
			table.remove(watchers, at)
		end
	end
end
local function changed()
	for _, fn in table.clone(watchers) do
		fn(Input.mode, current)
	end
end
function Input.setMode(mode)
	if mode and mode ~= Input.mode then
		Input.mode = mode
		changed()
	end
end
function Input.context(): string
	return current
end
function Input.update()
	local now = Input.contextOf()
	if now ~= current then
		current = now
		changed()
	end
end

-- Runs fn when the controller button (or any of a list of them) or key is pressed on that screen.
function Input.bind(context: string, pad, key, fn)
	binds[context] = binds[context] or {}
	local list = if type(pad) == "table" then table.clone(pad) else { pad or false }
	table.insert(list, key or false)
	for _, code in list do
		if code then
			assert(not binds[context][code], `{code.Name} is already used on {context}`)
			binds[context][code] = fn
		end
	end
end

function Input.stick(which): Vector2
	local v = sticks[which]
	local size = v.Magnitude
	if size < 0.16 then
		return Vector2.zero
	end
	return v.Unit * math.min(1, (size - 0.16) / 0.8) -- smooth start past the dead zone
end

-- Roblox supplies the picture, so PlayStation players see shapes and Xbox players see letters.
function Input.picture(code): (string?, string)
	local ok, image = pcall(function()
		return UserInputService:GetImageForKeyCode(code)
	end)
	local named, words = pcall(function()
		return UserInputService:GetStringForKeyCode(code)
	end)
	return if ok and image and image ~= "" then image else nil, if named and words ~= "" then (string.gsub(words, "^Button", "")) else (string.gsub(code.Name, "^Button", ""))
end

local buzz = 0
function Input.rumble(power: number, seconds: number)
	if Input.mode ~= "gamepad" or not Input.vibrate() then
		return
	end
	buzz += 1
	local mine = buzz
	pcall(function()
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, math.clamp(power, 0, 1))
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, math.clamp(power * 0.6, 0, 1))
	end)
	task.delay(seconds, function()
		if mine == buzz then
			pcall(function()
				HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0)
				HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, 0)
			end)
		end
	end)
end

-- Stops the character walking around while a stick is driving a menu.
local held = false
function Input.hold(on: boolean)
	if on == held then
		return
	end
	held = on
	pcall(function()
		local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module then
			local controls = require(module):GetControls()
			if on then
				controls:Disable()
			else
				controls:Enable()
			end
		end
	end)
end

function Input.start()
	Input.mode = modeOf(UserInputService:GetLastInputType()) or (if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then "touch" elseif UserInputService.GamepadEnabled then "gamepad" else "keyboard")
	-- Our own code picks what is highlighted, so Select is free to open Settings.
	GuiService.AutoSelectGuiEnabled = false
	UserInputService.LastInputTypeChanged:Connect(function(kind)
		Input.setMode(modeOf(kind))
	end)
	UserInputService.InputChanged:Connect(function(input)
		if sticks[input.KeyCode] then
			sticks[input.KeyCode] = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, taken)
		Input.update()
		local pad = modeOf(input.UserInputType) == "gamepad"
		-- With a menu open Roblox claims every controller press, but B and the bumpers are still ours.
		if taken and not (pad and current == "panel") then
			return
		end
		if input.KeyCode == K.ButtonX and current == "hub" and Input.prompted() then
			return -- standing at an upgrade pad, this button buys the upgrade
		end
		local fn = binds[current] and binds[current][input.KeyCode]
		if fn then
			fn()
		end
	end)
	UserInputService.GamepadDisconnected:Connect(function()
		sticks[K.Thumbstick1], sticks[K.Thumbstick2] = Vector2.zero, Vector2.zero
		Input.setMode(if UserInputService.TouchEnabled then "touch" else "keyboard")
	end)
	task.spawn(function()
		while true do
			Input.update()
			task.wait(0.08)
		end
	end)
	changed()
end

return Input
