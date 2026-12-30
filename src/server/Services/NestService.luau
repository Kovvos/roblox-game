--!strict
-- The Royal Nest event: grab the egg, wake Burrowback, get out of the pit before it catches you.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local EggModel = require(Shared.EggModel)
local Eggs = require(Shared.Eggs)
local Grid = require(Shared.Grid)
local Rules = require(Shared.Rules)
local BaseService = require(script.Parent.BaseService)
local CarryService = require(script.Parent.CarryService)
local DataService = require(script.Parent.DataService)
local MapBuilder = require(script.Parent.MapBuilder)
local NetServer = require(script.Parent.NetServer)
local Sessions = require(script.Parent.Sessions)

type Nest = { center: Vector3, model: Model?, beast: Part, expires: number, carrier: Player?, wakeAt: number, returning: boolean }

local NestService = {}
local random = Random.new()
local nest: Nest? = nil
local nextAt = os.clock() + 60
local N = Config.Nest

local function home(center: Vector3): CFrame
	return CFrame.lookAt(center + Vector3.new(0, 0, 11), center)
end

local function placeEgg(current: Nest)
	local model = EggModel.build("royal", false, 1.7)
	model:PivotTo(CFrame.new(current.center + Vector3.new(0, 3, 0)))
	EggModel.addAura(model, false)
	local shell = model.PrimaryPart :: BasePart
	BaseService.billboard(shell, 4.2, {
		{ text = "Royal Egg", color = Color3.fromRGB(255, 214, 96), size = 1 },
		{ text = "Epic or better inside", color = Color3.fromRGB(255, 246, 228), size = 1 },
	})
	local prompt = MapBuilder.prompt(shell, "RoyalPrompt", "Grab and run", "Royal Egg", 0.8)
	prompt.Triggered:Connect(function(player)
		local session = Sessions.get(player)
		if nest ~= current or current.carrier or not session then
			return
		end
		if session.data.zones < N.Zone then
			NetServer.toast(player, `Unlock {Config.Zones[N.Zone].name} to take Royal Eggs.`, "warn")
			return
		end
		if CarryService.find(session, "stolen") then
			NetServer.toast(player, "Your hands are full.", "warn")
			return
		end
		current.carrier = player
		current.wakeAt = os.clock() + N.WakeDelay
		current.model = nil
		model:Destroy()
		CarryService.add(session, { kind = "royal", id = "royal", golden = false })
		current.beast:SetAttribute("State", "wake")
		NetServer.sendAll("Fx", "royalTaken", player.UserId)
	end)
	model.Parent = workspace
	current.model = model
end

local function close()
	local current = nest
	if current then
		if current.model then
			current.model:Destroy()
		end
		current.beast:Destroy()
		nest = nil
	end
	workspace:SetAttribute("NestCorner", nil)
	nextAt = os.clock() + N.Every
	workspace:SetAttribute("NestAt", workspace:GetServerTimeNow() + N.Every)
end

local function open()
	local corner = random:NextInteger(1, 4)
	local center = Grid.nestCenter(corner)
	local beast = MapBuilder.part(workspace, "Burrowback", Vector3.new(6, 5, 9), home(center), Color3.fromRGB(110, 78, 66), { Transparency = 1, CanCollide = false, CanQuery = false })
	beast:SetAttribute("State", "sleep")
	local current: Nest = { center = center, model = nil, beast = beast, expires = os.clock() + N.Life, carrier = nil, wakeAt = 0, returning = false }
	nest = current
	placeEgg(current)
	workspace:SetAttribute("NestCorner", corner)
	NetServer.sendAll("Fx", "announce", "A Royal Nest has appeared in Clay Canyon!", 5)
end

local function sendHome(current: Nest)
	current.carrier = nil
	current.returning = true
	current.beast:SetAttribute("State", "return")
end

function NestService.start()
	workspace:SetAttribute("NestAt", workspace:GetServerTimeNow() + 60)
	CarryService.onDelivered.royal = function(session)
		local rarity = Rules.rollRarity(random:NextNumber(), Rules.luck(session.data), N.MinRarity)
		local id = Eggs.idFor(session.data.zones, rarity)
		local golden = random:NextNumber() < Config.Dig.GoldenChance
		DataService.grantEgg(session, id, golden)
		DataService.stat(session, "royal", 1)
		DataService.stat(session, "found", 1)
		BaseService.refresh(session)
		NetServer.sendAll("Fx", "found", session.player.UserId, id, golden, session.base.cf.Position + Vector3.new(0, 4, 0))
		NetServer.sendAll("Fx", "announce", `{session.player.DisplayName} opened a Royal Egg: {Config.Rarities[rarity].name} {Eggs.get(id).name}!`, rarity)
		close()
	end
	CarryService.onLost.royal = function(session, _, why)
		local current = nest
		if current then
			sendHome(current)
		end
		if why ~= "" then
			NetServer.toast(session.player, why, "bad")
		end
	end

	local slice = 0
	RunService.Heartbeat:Connect(function(dt: number)
		slice += dt
		if slice < 1 / 15 then
			return
		end
		local step = slice
		slice = 0
		NestService.step(step)
	end)
end

function NestService.step(dt: number)
	local now = os.clock()
	local current = nest
	if not current then
		if now >= nextAt and #Players:GetPlayers() > 0 then
			open()
		end
		return
	end
	local beast = current.beast
	local at = beast.Position
	local function walk(target: Vector3, speed: number)
		local flat = Vector3.new(target.X - at.X, 0, target.Z - at.Z)
		if flat.Magnitude < 0.05 then
			return
		end
		local spot = at + flat.Unit * math.min(speed * dt, flat.Magnitude)
		local zone = math.max(1, Grid.zoneAt(spot))
		local y = at.Y + (Grid.surface(zone) - at.Y) * math.min(1, dt * 8)
		local position = Vector3.new(spot.X, y, spot.Z)
		beast.CFrame = CFrame.lookAt(position, position + flat.Unit)
	end

	if current.returning then
		local bed = home(current.center)
		walk(bed.Position, 40)
		if (beast.Position - bed.Position).Magnitude < 2 then
			beast.CFrame = bed
			beast:SetAttribute("State", "sleep")
			current.returning = false
			if now < current.expires then
				placeEgg(current)
			else
				close()
			end
		end
		return
	end

	local carrier = current.carrier
	if not carrier then
		if now >= current.expires then
			close()
		end
		return
	end
	local session = Sessions.get(carrier)
	local root = session and Sessions.root(session)
	if not session or not root or not CarryService.find(session, "royal") then
		sendHome(current)
		return
	end
	if now < current.wakeAt then
		return
	end
	if now > current.wakeAt + N.CarryLimit then
		CarryService.loseSpecial(session, "You held the Royal Egg too long. Burrowback took it back.")
		return
	end
	-- Burrowback never leaves the pit, so the rim is the finish line.
	if Grid.zoneAt(root.Position) == 0 then
		if beast:GetAttribute("State") ~= "giveup" then
			beast:SetAttribute("State", "giveup")
			NetServer.toast(carrier, "You lost Burrowback! Take the egg home.", "good")
		end
		return
	end
	beast:SetAttribute("State", "chase")
	local pace = Rules.walkSpeed(session.data) * Config.Carry.RoyalSlow * N.SpeedRatio
	walk(root.Position, math.max(N.MinSpeed, pace))
	local gap = root.Position - beast.Position
	if Vector3.new(gap.X, 0, gap.Z).Magnitude < N.CatchReach and math.abs(gap.Y) < 14 then
		session.exemptUntil = now + 2
		NetServer.sendAll("Fx", "caught", carrier.UserId, beast.Position)
		CarryService.loseSpecial(session, "Burrowback took its egg back.")
	end
end

return NestService
