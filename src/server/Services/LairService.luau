--!strict
-- Five guardians, one per zone. Take the egg, wake the beast, outrun it all the way to your base.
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
local Showcase = require(script.Parent.Showcase)

type Lair = {
	zone: number,
	eggSpot: Vector3,
	bed: CFrame,
	beast: Part,
	egg: Part?,
	id: string,
	golden: boolean,
	carrier: Player?,
	wakeAt: number,
	refillAt: number,
	returning: boolean,
}

local LairService = {}
local random = Random.new()
local lairs: { Lair } = {}

local function place(lair: Lair)
	local rarity = Rules.rollRarity(random:NextNumber(), 1.5, Config.Nest.MinRarity)
	lair.id = Eggs.idFor(lair.zone, rarity)
	lair.golden = random:NextNumber() < Config.Dig.GoldenChance
	local egg, info = Eggs.get(lair.id), Config.Rarities[rarity]
	local model = Showcase.place("egg_" .. lair.id, CFrame.new(lair.eggSpot + Vector3.new(0, 0.4, 0)), Vector3.new(7.5, 7, 7.5), lair.golden)
	model.Name = "LairEgg"
	model:SetAttribute("Zone", lair.zone)
	EggModel.addAura(model, lair.id, lair.golden)
	local shell = model
	local guard = Config.Lairs[lair.zone]
	BaseService.billboard(shell, 5.2, {
		{ text = (if lair.golden then "Golden " else "") .. egg.name, color = Color3.fromRGB(255, 246, 228), size = 1 },
		{ text = info.name, color = info.color, size = 1 },
		{ text = `{guard.name} runs at {guard.speed}`, color = Color3.fromRGB(255, 150, 120), size = 1 },
	})
	local prompt = MapBuilder.prompt(shell, "LairPrompt", "Grab and run", egg.name, 0.8)
	prompt.Triggered:Connect(function(player)
		local session = Sessions.get(player)
		if lair.egg ~= model or not session or not Sessions.root(session) then
			return
		end
		if session.data.zones < lair.zone then
			NetServer.toast(player, `Unlock {Config.Zones[lair.zone].name} first.`, "warn")
			return
		elseif CarryService.find(session, "stolen") or CarryService.find(session, "royal") then
			NetServer.toast(player, "Your hands are full.", "warn")
			return
		end
		lair.egg = nil
		model:Destroy()
		lair.carrier = player
		lair.wakeAt = os.clock() + Config.Nest.WakeDelay
		lair.beast:SetAttribute("State", "wake")
		session.dash = nil
		player:SetAttribute("DashPoint", nil)
		CarryService.add(session, { kind = "royal", id = lair.id, golden = lair.golden })
		NetServer.sendAll("Fx", "lairTaken", player.UserId, lair.zone, lair.id)
	end)
	model.Parent = workspace
	lair.egg = model
	if rarity >= 6 then
		NetServer.sendAll("Fx", "announce", `{guard.name} is guarding a {info.name} {egg.name}!`, rarity)
	end
end

local function sendHome(lair: Lair)
	lair.carrier = nil
	lair.returning = true
	lair.beast:SetAttribute("State", "return")
end

local function lairOf(player: Player): Lair?
	for _, lair in lairs do
		if lair.carrier == player then
			return lair
		end
	end
	return nil
end

function LairService.start()
	local folder = Instance.new("Folder")
	folder.Name = "Beasts"
	folder.Parent = workspace
	for zone in Config.Lairs do
		local center = Grid.lairCenter(zone)
		-- The beast sleeps against the corner, with the egg on the open side.
		local out = Vector3.new(math.sign(center.X), 0, math.sign(center.Z)).Unit
		local bed = CFrame.lookAt(center + out * 5, center)
		local beast = MapBuilder.part(folder, `Beast{zone}`, Vector3.new(6, 5, 9), bed, Color3.new(), { Transparency = 1, CanCollide = false, CanQuery = false })
		beast:SetAttribute("State", "sleep")
		beast:SetAttribute("Zone", zone)
		local lair: Lair = {
			zone = zone, eggSpot = center - out * 5, bed = bed, beast = beast, egg = nil, id = "", golden = false,
			carrier = nil, wakeAt = 0, refillAt = 0, returning = false,
		}
		table.insert(lairs, lair)
		place(lair)
	end

	CarryService.onDelivered.royal = function(session, item)
		local lair = lairOf(session.player)
		if lair then
			NetServer.toast(session.player, `You outran {Config.Lairs[lair.zone].name}!`, "good")
		end
		local _, isNew = DataService.grantEgg(session, item.id, item.golden)
		DataService.stat(session, "royal", 1)
		DataService.stat(session, "found", 1)
		BaseService.refresh(session)
		local egg = Eggs.get(item.id)
		NetServer.sendAll("Fx", "found", session.player.UserId, item.id, item.golden, session.base.cf.Position + Vector3.new(0, 4, 0))
		if egg.rarity >= 5 or isNew then
			NetServer.sendAll("Fx", "announce", `{session.player.DisplayName} outran {if lair then Config.Lairs[lair.zone].name else "a guardian"} and won a {egg.name}!`, egg.rarity)
		end
		if lair then
			lair.refillAt = os.clock() + Config.Nest.Refill
			sendHome(lair)
		end
	end
	CarryService.onLost.royal = function(session, _, why)
		local lair = lairOf(session.player)
		if lair then
			lair.refillAt = os.clock() + 6
			sendHome(lair)
		end
		if why ~= "" then
			NetServer.toast(session.player, why, "bad")
		end
	end

	local slice = 0
	RunService.Heartbeat:Connect(function(dt: number)
		slice += dt
		if slice >= 1 / 15 then
			local step = slice
			slice = 0
			for _, lair in lairs do
				LairService.step(lair, step)
			end
		end
	end)
end

function LairService.step(lair: Lair, dt: number)
	local now = os.clock()
	local beast = lair.beast
	local info = Config.Lairs[lair.zone]
	local function walk(target: Vector3, speed: number)
		local at = beast.Position
		local flat = (target - at) * Vector3.new(1, 0, 1)
		if flat.Magnitude < 0.05 then
			return
		end
		local spot = at + flat.Unit * math.min(speed * dt, flat.Magnitude)
		local y = at.Y + (Grid.surface(math.max(1, Grid.zoneAt(spot))) - at.Y) * math.min(1, dt * 8)
		local position = Vector3.new(spot.X, y, spot.Z)
		beast.CFrame = CFrame.lookAt(position, position + flat.Unit)
	end

	if lair.returning then
		walk(lair.bed.Position, 55)
		if (beast.Position - lair.bed.Position).Magnitude < 2.5 then
			beast.CFrame = lair.bed
			beast:SetAttribute("State", "sleep")
			lair.returning = false
		end
		return
	end
	local carrier = lair.carrier
	if not carrier then
		if not lair.egg and now >= lair.refillAt then
			place(lair)
		end
		return
	end
	local session = Sessions.get(carrier)
	local root = session and Sessions.root(session)
	if not session or not root or not CarryService.find(session, "royal") then
		lair.refillAt = now + 6
		sendHome(lair)
		return
	end
	if now < lair.wakeAt then
		return
	elseif now > lair.wakeAt + Config.Nest.CarryLimit then
		CarryService.loseSpecial(session, `You held the egg too long. {info.name} took it back.`)
		return
	end
	beast:SetAttribute("State", "chase")
	walk(root.Position, info.speed)
	local gap = root.Position - beast.Position
	if (gap * Vector3.new(1, 0, 1)).Magnitude < info.reach and math.abs(gap.Y) < 16 then
		session.exemptUntil = now + 2
		NetServer.sendAll("Fx", "caught", carrier.UserId, beast.Position)
		CarryService.loseSpecial(session, `{info.name} caught you. Train more speed and try again.`)
	end
end

return LairService
