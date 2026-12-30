--!strict
-- Everything you see and hear when something happens. Purely cosmetic.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Creatures = require(Shared.Creatures)
local EggModel = require(Shared.EggModel)
local Eggs = require(Shared.Eggs)
local Format = require(Shared.Format)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)
local Hud = require(script.Parent.Parent.UI.Hud) :: any
local Kit = require(script.Parent.Parent.UI.Kit)
local Sound = require(script.Parent.Sound)
local State = require(script.Parent.State)

local Effects = {}
local player = Players.LocalPlayer
local random = Random.new()
local folder = Instance.new("Folder")
folder.Name = "Effects"
folder.Parent = workspace
local alive = 0
local shakeUntil, shakePower = 0, 0
local swinging: { [Player]: number } = {}

local function rootOf(who: Player?): BasePart?
	local character = who and who.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function chunk(at: Vector3, color: Color3, size: number, speed: number, glow: boolean?)
	if alive >= 70 then
		return
	end
	alive += 1
	local part = Instance.new("Part")
	part.Size = Vector3.one * size
	part.CFrame = CFrame.new(at) * CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0)
	part.Color = color
	part.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = folder
	part.AssemblyLinearVelocity = Vector3.new(random:NextNumber(-1, 1) * speed, random:NextNumber(0.9, 1.6) * speed * 1.6, random:NextNumber(-1, 1) * speed)
	part.AssemblyAngularVelocity = Vector3.new(random:NextNumber(-12, 12), random:NextNumber(-12, 12), 0)
	Kit.tween(part, 0.75, { Size = Vector3.one * 0.08 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.75, function()
		part:Destroy()
		alive -= 1
	end)
end

local function burst(at: Vector3, color: Color3, count: number, glow: boolean?)
	for _ = 1, if State.setting("reduced") then math.ceil(count / 3) else count do
		chunk(at, color, random:NextNumber(0.4, 1), 16, glow)
	end
end

local function floatText(at: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = at
	anchor.Parent = workspace.Terrain
	local gui = Kit.make("BillboardGui", { Size = UDim2.fromOffset(180, 40), AlwaysOnTop = true, MaxDistance = 120, Adornee = anchor, Parent = anchor })
	Kit.text(text, 26, { Size = UDim2.fromScale(1, 1), TextColor3 = color }, 3).Parent = gui
	Kit.tween(gui, 0.8, { StudsOffsetWorldSpace = Vector3.new(0, 3.5, 0) })
	Debris:AddItem(anchor, 0.85)
end

local function pillar(at: Vector3, color: Color3, seconds: number)
	local beam = Kit.make("Part", { Shape = Enum.PartType.Cylinder, Size = Vector3.new(120, 5, 5), CFrame = CFrame.new(at + Vector3.new(0, 58, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = color, Material = Enum.Material.Neon, Transparency = 0.35, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Parent = folder })
	Kit.tween(beam, seconds, { Size = Vector3.new(120, 0.2, 0.2), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(beam, seconds)
end

local function shake(power: number, seconds: number)
	if not State.setting("reduced") then
		shakePower = power
		shakeUntil = os.clock() + seconds
	end
end

function Effects.swing(who: Player)
	swinging[who] = os.clock()
end

-- Swings are drawn on the shoulder joint, so no uploaded animation is needed.
local function drawSwings()
	local now = os.clock()
	for who, started in swinging do
		local character = who.Character
		local t = (now - started) / 0.32
		if t >= 1 or not character then
			swinging[who] = nil
			continue
		end
		local arm = character:FindFirstChild("RightUpperArm")
		local torso = character:FindFirstChild("Torso")
		local joint = (arm and arm:FindFirstChild("RightShoulder")) or (torso and torso:FindFirstChild("Right Shoulder"))
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
			-- Wind up over the head, then chop down.
			local angle = if t < 0.35 then 150 * t / 0.35 else 150 - 130 * ((t - 0.35) / 0.65)
			local axis = if joint.Parent == torso then CFrame.Angles(0, 0, math.rad(angle)) else CFrame.Angles(math.rad(angle), 0, 0);
			(joint :: any).Transform = axis
		end
	end
end

-- The egg hops out of the ground and flies to whoever found it.
local function flyEgg(id: string, golden: boolean, from: Vector3, who: Player?)
	local model = EggModel.build(id, golden, 1.1)
	model.Parent = folder
	task.spawn(function()
		local started = os.clock()
		while true do
			local t = (os.clock() - started) / 0.8
			local body = rootOf(who)
			if t >= 1 or not body then
				break
			end
			local lift = from + Vector3.new(0, 7 * math.sin(math.min(1, t * 1.6) * math.pi / 2), 0)
			local pull = math.clamp((t - 0.55) / 0.45, 0, 1) ^ 2
			model:PivotTo(CFrame.new(lift:Lerp(body.Position, pull)) * CFrame.Angles(0, t * 12, 0))
			RunService.RenderStepped:Wait()
		end
		model:Destroy()
	end)
end

function Effects.start(reveal: (string, boolean, boolean?) -> ())
	local tiles = workspace:WaitForChild("Map"):WaitForChild("Tiles")

	Net.listen("TileFx", function(index: number, left: number, userId: number, layer: number)
		local tile = tiles:FindFirstChild(tostring(index)) :: BasePart?
		local mine = userId == player.UserId
		if not tile then
			return
		end
		if not mine then
			local who = Players:GetPlayerByUserId(userId)
			if who then
				Effects.swing(who)
			end
		end
		local camera = workspace.CurrentCamera
		if camera and (camera.CFrame.Position - tile.Position).Magnitude > 160 then
			return
		end
		local col, row = Grid.cell(index)
		local zone = Config.Zones[Grid.zoneOfCell(col, row)]
		if layer > 0 then
			local color = if layer == 1 then zone.top elseif layer == 2 then zone.mid else zone.deep
			burst(Grid.top(col, row) - Vector3.new(0, (layer - 1) * Config.Tile.LayerHeight, 0), color, if mine then 12 else 6)
			if mine then
				Sound.play("thud", random:NextNumber(1.2, 1.4), 0.5)
				shake(0.18, 0.12)
			end
		else
			burst(tile.Position + Vector3.new(0, tile.Size.Y / 2, 0), tile.Color, 3)
			if mine then
				-- Pitch climbs as the block gets closer to breaking.
				Sound.play("hit", 0.8 + (1 - left) * 0.6, 0.45)
			end
		end
	end)

	Net.listen("Toast", function(text: string, style: string)
		Hud.toast(text, style)
	end)

	local handlers: { [string]: (...any) -> () } = {
		coins = function(amount: number, at: Vector3)
			floatText(at + Vector3.new(0, 3, 0), `+{Format.cash(amount)}`, Color3.fromRGB(150, 246, 120))
		end,
		found = function(userId: number, id: string, golden: boolean, at: Vector3)
			local egg = Eggs.get(id)
			local color = Config.Rarities[egg.rarity].color
			flyEgg(id, golden, at, Players:GetPlayerByUserId(userId))
			if egg.rarity >= 3 then
				burst(at + Vector3.new(0, 2, 0), color, 6 + egg.rarity * 2, true)
			end
			if egg.rarity >= 4 then
				pillar(at, color, 0.8 + egg.rarity * 0.35)
			end
			if userId == player.UserId then
				reveal(id, golden)
				Sound.chime(egg.rarity + (if golden then 2 else 0))
				if egg.rarity >= 5 then
					Sound.play("win", 1, 0.5)
					Sound.play("bass", 0.8, 0.6)
					shake(0.2 + egg.rarity * 0.1, 0.5)
				end
			end
		end,
		announce = function(text: string, rarity: number)
			Hud.announce(text, Config.Rarities[rarity].color)
			Sound.play("ping", 1.5, 0.25)
		end,
		pickup = function(_: number, at: Vector3)
			burst(at + Vector3.new(0, 1.5, 0), Color3.fromRGB(255, 240, 180), 5, true)
		end,
		deposit = function(userId: number, count: number)
			local body = rootOf(Players:GetPlayerByUserId(userId))
			if body then
				burst(body.Position, Color3.fromRGB(120, 230, 130), 8 + count * 2, true)
				if userId == player.UserId then
					floatText(body.Position + Vector3.new(0, 4, 0), `{count} {if count == 1 then "egg" else "eggs"} home!`, Color3.fromRGB(255, 255, 255))
					Sound.chime(3, 1.1)
				end
			end
		end,
		upgrade = function(userId: number, name: string)
			local body = rootOf(Players:GetPlayerByUserId(userId))
			if body then
				burst(body.Position, Kit.Color.Gold, 14, true)
			end
			if userId == player.UserId then
				Hud.toast(`{name} ready`, "good")
				Sound.chime(4, 1)
			end
		end,
		zone = function(userId: number, zone: number)
			if userId == player.UserId then
				Hud.announce(`{Config.Zones[zone].name} unlocked!`, Config.Zones[zone].top)
				Sound.play("win", 1.1, 0.5)
				shake(0.3, 0.4)
			end
		end,
		rebirth = function(userId: number, count: number)
			local who = Players:GetPlayerByUserId(userId)
			local body = rootOf(who)
			if body then
				pillar(body.Position, Kit.Color.Purple, 2.4)
				burst(body.Position, Kit.Color.Gold, 26, true)
			end
			if userId == player.UserId then
				Kit.closeAll()
				Hud.announce(`Rebirth {count}! Cash x{1 + Config.Rebirth.Income * count} forever.`, Kit.Color.Purple)
				Sound.play("win", 0.9, 0.6)
				Sound.chime(8, 0.7)
				shake(0.5, 0.8)
			elseif who then
				Hud.announce(`{who.DisplayName} reached rebirth {count}!`, Kit.Color.Purple)
			end
		end,
		gift = function(id: string?, cash: number?)
			if id then
				reveal(id, false)
				Sound.play("win", 1, 0.5)
			elseif cash then
				Hud.toast(`+{Format.cash(cash)}`, "good")
				Sound.chime(5, 1)
			end
		end,
		shield = function(userId: number)
			if userId == player.UserId then
				Hud.toast("Shield up. Nobody can steal.", "good")
				Sound.play("ping", 0.7, 0.4)
			end
		end,
		stealAlert = function(thiefId: number, name: string)
			local thief = Players:GetPlayerByUserId(thiefId)
			Hud.announce(`{if thief then thief.DisplayName else "Someone"} grabbed your {name}! Go bonk them!`, Kit.Color.Red)
			Sound.play("bass", 1, 0.7)
			Sound.play("ping", 0.6, 0.5)
			shake(0.4, 0.4)
		end,
		stealSafe = function()
			Sound.chime(3, 1)
		end,
		stealStart = function(thiefId: number)
			local body = rootOf(Players:GetPlayerByUserId(thiefId))
			if body then
				burst(body.Position + Vector3.new(0, 4, 0), Kit.Color.Red, 10, true)
				if thiefId == player.UserId then
					Sound.play("swing", 1, 0.4)
				end
			end
		end,
		stealDone = function(thiefId: number)
			local body = rootOf(Players:GetPlayerByUserId(thiefId))
			if body then
				burst(body.Position, Kit.Color.Gold, 18, true)
			end
			if thiefId == player.UserId then
				Sound.play("win", 1.15, 0.5)
			end
		end,
		bonk = function(ownerId: number, thiefId: number)
			local owner = Players:GetPlayerByUserId(ownerId)
			local body, from = rootOf(Players:GetPlayerByUserId(thiefId)), rootOf(owner)
			if owner then
				Effects.swing(owner)
			end
			if body then
				burst(body.Position + Vector3.new(0, 2, 0), Kit.Color.White, 12, true)
				floatText(body.Position + Vector3.new(0, 5, 0), "BONK!", Kit.Color.Gold)
				if thiefId == player.UserId and from then
					local away = (body.Position - from.Position) * Vector3.new(1, 0, 1)
					body.AssemblyLinearVelocity = (if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis) * 45 + Vector3.new(0, 30, 0)
				end
				if thiefId == player.UserId or ownerId == player.UserId then
					Sound.play("thud", 0.7, 0.8)
					shake(0.5, 0.25)
				end
			end
		end,
		lairTaken = function(userId: number, zone: number, id: string)
			local who = Players:GetPlayerByUserId(userId)
			local guard = Config.Lairs[zone].name
			if userId == player.UserId then
				Hud.announce(`{guard} is awake. Run to your base!`, Kit.Color.Red)
				Sound.play("bass", 0.6, 0.8)
				shake(0.5, 0.9)
			elseif who and Eggs.get(id).rarity >= 6 then
				Hud.announce(`{who.DisplayName} grabbed {guard}'s {Eggs.get(id).name}!`, Kit.Color.Gold)
			end
		end,
		hatched = function(userId: number, id: string, golden: boolean, stand: number?, isNew: boolean)
			local egg = Eggs.get(id)
			local color = Config.Rarities[egg.rarity].color
			local owner = Players:GetPlayerByUserId(userId)
			local base = owner and tiles.Parent and (tiles.Parent :: any).Bases:FindFirstChild(`Base{owner:GetAttribute("Base")}`)
			local spot = base and stand and base:FindFirstChild(`Stand{stand}`) :: BasePart?
			if spot then
				burst(spot.Position + Vector3.new(0, 2, 0), egg.shell, 10)
				burst(spot.Position + Vector3.new(0, 2, 0), color, 5 + egg.rarity, true)
				if egg.rarity >= 5 then
					pillar(spot.Position, color, 1.6)
				end
			end
			if userId == player.UserId then
				if (isNew or egg.rarity >= 4) and not Kit.anyOpen() then
					reveal(id, golden, true)
					Sound.chime(egg.rarity + 2, 1.1)
				else
					Hud.toast(`{Creatures.Names[id]} hatched!`, "good")
					Sound.chime(2, 1.2)
				end
				if egg.rarity >= 5 then
					Sound.play("win", 1, 0.5)
					shake(0.2 + egg.rarity * 0.08, 0.5)
				end
			elseif owner and egg.rarity >= 6 then
				Hud.announce(`{owner.DisplayName} hatched a {Config.Rarities[egg.rarity].name} {Creatures.Names[id]}!`, color)
			end
		end,
		dashStart = function()
			Hud.announce("Go! Run through the golden rings.", Kit.Color.Gold)
			Sound.chime(3, 1.3)
		end,
		dashPoint = function()
			Sound.play("ping", 1.5, 0.4)
		end,
		dashDone = function(place: number, seconds: number, cash: number, points: number)
			local medal = Config.Dash.Medals[place]
			Hud.announce(string.format("%s medal! %.1f seconds", medal.name, seconds), medal.color)
			Hud.toast(`+{Format.cash(cash)} and +{Format.number(points)} Speed`, "good")
			Sound.play("win", 1.1, 0.5)
			local body = rootOf(player)
			if body then
				burst(body.Position, medal.color, 22, true)
			end
		end,
		bought = function(userId: number, name: string)
			local who = Players:GetPlayerByUserId(userId)
			local body = rootOf(who)
			if body then
				burst(body.Position, Kit.Color.Green, 20, true)
			end
			if userId == player.UserId then
				Hud.toast(`{name} is yours. Thank you!`, "good")
				Sound.play("win", 1, 0.5)
			end
		end,
		caught = function(userId: number, from: Vector3)
			if userId == player.UserId then
				local body = rootOf(player)
				if body then
					local away = (body.Position - from) * Vector3.new(1, 0, 1)
					body.AssemblyLinearVelocity = (if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis) * 55 + Vector3.new(0, 40, 0)
				end
				Sound.play("thud", 0.5, 0.9)
				shake(0.8, 0.4)
			end
		end,
	}
	Net.listen("Fx", function(kind: string, ...: any)
		local handler = handlers[kind]
		if handler then
			handler(...)
		end
	end)

	RunService.PreSimulation:Connect(drawSwings)
	RunService:BindToRenderStep("DigShake", Enum.RenderPriority.Camera.Value + 1, function()
		local camera = workspace.CurrentCamera
		local left = shakeUntil - os.clock()
		if camera and left > 0 then
			local power = shakePower * math.min(1, left * 5)
			camera.CFrame *= CFrame.new(random:NextNumber(-1, 1) * power, random:NextNumber(-1, 1) * power, 0)
		end
	end)
end

return Effects
