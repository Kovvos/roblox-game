--!strict
-- Digging input for mouse, touch and gamepad. Picks a tile and tells the server; nothing more.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)
local Rules = require(Shared.Rules)
local Kit = require(script.Parent.Parent.UI.Kit)
local State = require(script.Parent.State)

local Dig = {}
Dig.onSwing = nil :: (() -> ())?
Dig.onLocked = nil :: ((number) -> ())?
local player = Players.LocalPlayer
local holding = false
local pointer: Vector2? = nil
local lastSwing = 0
local lastWarn = 0

local function root(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function usable(tiles: Instance, index: number, from: Vector3): BasePart?
	local tile = tiles:FindFirstChild(tostring(index)) :: BasePart?
	if not tile or (tile:GetAttribute("Left") or 0) == 0 then
		return nil
	end
	local offset = tile.Position - from
	if Vector3.new(offset.X, 0, offset.Z).Magnitude > Config.Dig.Reach - 1 or math.abs(offset.Y) > Config.Dig.Reach - 1 then
		return nil
	end
	return tile
end

-- The tile under the pointer if it is in reach, otherwise the best one in front of the player.
local function target(tiles: Folder): BasePart?
	local body = root()
	if not body then
		return nil
	end
	local camera = workspace.CurrentCamera
	if pointer and camera then
		local ray = camera:ViewportPointToRay(pointer.X, pointer.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { tiles }
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 400, params)
		if hit then
			local tile = usable(tiles, tonumber(hit.Instance.Name) or -1, body.Position)
			if tile then
				return tile
			end
		end
	end
	local aim = body.Position + body.CFrame.LookVector * 4.5
	local col, row = Grid.cellAt(aim)
	local best, bestScore = nil :: BasePart?, math.huge
	for dc = -2, 2 do
		for dr = -2, 2 do
			if Grid.diggable(col + dc, row + dr) then
				local tile = usable(tiles, Grid.index(col + dc, row + dr), body.Position)
				if tile then
					local flat = Vector3.new(tile.Position.X - aim.X, 0, tile.Position.Z - aim.Z).Magnitude
					if flat < bestScore then
						best, bestScore = tile, flat
					end
				end
			end
		end
	end
	return best
end

-- If someone is running off with our egg and is close, a swing hits them instead.
local function thiefNearby(): boolean
	local snapshot, body = State.now, root()
	if not snapshot or not body or next(snapshot.missing) == nil then
		return false
	end
	for _, other in Players:GetPlayers() do
		local character = other ~= player and other:GetAttribute("Carrying") == "stolen" and other.Character
		local theirs = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if theirs and (theirs.Position - body.Position).Magnitude <= Config.Steal.BonkReach then
			return true
		end
	end
	return false
end

local function touchButton(gui: ScreenGui)
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1024, 768)
	local small = math.min(view.X, view.Y) <= 500
	local size = if small then 88 else 130
	-- Sits just left of Roblox's own jump button.
	local button = Kit.button("DIG", Kit.Color.Orange, UDim2.fromOffset(size, size), function() end, if small then 28 else 38)
	button.root.Name = "DigButton"
	button.root.AnchorPoint = Vector2.new(1, 1)
	button.root.Position = if small then UDim2.new(1, -112, 1, -18) else UDim2.new(1, -190, 1, -84)
	button.root.Parent = gui
	button.root.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			pointer = nil
			holding = true
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
					holding = false
				end
			end)
		end
	end)
end

function Dig.start(touchGui: ScreenGui)
	local tiles = workspace:WaitForChild("Map"):WaitForChild("Tiles") :: Folder
	local outline = Instance.new("SelectionBox")
	outline.Color3 = Color3.fromRGB(255, 255, 255)
	outline.LineThickness = 0.09
	outline.SurfaceTransparency = 0.85
	outline.SurfaceColor3 = Color3.fromRGB(255, 255, 255)
	outline.Parent = workspace

	if UserInputService.TouchEnabled then
		touchButton(touchGui)
	end
	UserInputService.InputBegan:Connect(function(input, taken)
		if taken then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			holding = true
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 or input.KeyCode == Enum.KeyCode.F then
			pointer = nil
			holding = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 or input.KeyCode == Enum.KeyCode.F then
			holding = false
		end
	end)
	-- A quick tap on a block also digs it, so touch players can aim.
	UserInputService.TouchTapInWorld:Connect(function(position, taken)
		if not taken then
			pointer = position + GuiService:GetGuiInset()
			holding = true
			task.delay(0.12, function()
				holding = false
				pointer = nil
			end)
		end
	end)

	RunService.Heartbeat:Connect(function()
		local data = State.data()
		if not data then
			return
		end
		if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then
			pointer = UserInputService:GetMouseLocation()
		end
		local tile = target(tiles)
		local zone = 0
		if tile then
			local col, row = Grid.cell(tonumber(tile.Name) or 0)
			zone = Grid.zoneOfCell(col, row)
		end
		local locked = zone > data.zones
		outline.Adornee = tile
		outline.Color3 = if locked then Kit.Color.Red else Kit.Color.White
		local now = os.clock()
		-- The Auto Dig pass swings by itself while you stand in the pit.
		local auto = data.passes.auto == true and tile ~= nil and not locked and player:GetAttribute("Carrying") == nil and ((player:GetAttribute("Bag") or 0) :: number) < Rules.capacity(data)
		if not (holding or auto) or now - lastSwing < Rules.interval(Rules.level(data, "speed")) then
			return
		end
		if thiefNearby() then
			lastSwing = now
			Net.fire("Bonk")
			if Dig.onSwing then
				Dig.onSwing()
			end
		elseif tile and locked then
			if now - lastWarn > 2 and Dig.onLocked then
				lastWarn = now
				Dig.onLocked(zone)
			end
		elseif tile then
			lastSwing = now
			Net.fire("Dig", tonumber(tile.Name))
			if Dig.onSwing then
				Dig.onSwing()
			end
		end
	end)
end

return Dig
