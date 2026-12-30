--!strict
-- The dig pit. The client only says which tile it swings at; everything else is decided here.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Eggs = require(Shared.Eggs)
local Grid = require(Shared.Grid)
local Rules = require(Shared.Rules)
local CarryService = require(script.Parent.CarryService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.NetServer)
local Sessions = require(script.Parent.Sessions)

type Tile = { index: number, zone: number, part: Part, left: number, hp: number, refill: number, glint: boolean }

local DigService = {}
local T = Config.Tile
local random = Random.new()
local tiles: { [number]: Tile } = {}
local byZone: { { Tile } } = {}
local broken: { [number]: Tile } = {}
local glints: { number } = {}
local swings: { [Player]: { tokens: number, at: number } } = {}

local function layerHp(tile: Tile): number
	return Config.Zones[tile.zone].hp * T.LayerHp[math.clamp(T.Layers - tile.left + 1, 1, T.Layers)]
end

local function draw(tile: Tile)
	local zone = Config.Zones[tile.zone]
	local col, row = Grid.cell(tile.index)
	local top = Grid.top(col, row)
	local depth = T.Layers * T.LayerHeight
	local part = tile.part
	local empty = tile.left == 0
	local height = math.max(T.LayerHeight, tile.left * T.LayerHeight)
	part.Size = Vector3.new(T.Size, height, T.Size)
	part.CFrame = CFrame.new(top.X, top.Y - depth + height / 2, top.Z)
	part.Transparency = if empty then 1 else 0
	part.CanCollide = not empty
	part.CanQuery = not empty
	part.CastShadow = not empty
	if tile.left == T.Layers then
		part.Color = if (col + row) % 2 == 0 then zone.top else zone.topAlt
	else
		local shade = if tile.left == 2 then zone.mid else zone.deep
		part.Color = if (col + row) % 2 == 0 then shade else shade:Lerp(Color3.new(0, 0, 0), 0.06)
	end
	part:SetAttribute("Left", tile.left)
end

local function setGlint(tile: Tile, on: boolean)
	if tile.glint == on then
		return
	end
	tile.glint = on
	glints[tile.zone] += if on then 1 else -1
	local old = tile.part:FindFirstChild("Glint")
	if old then
		old:Destroy()
	end
	if on then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "Glint"
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 226, 96), Color3.fromRGB(255, 255, 255))
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.9), NumberSequenceKeypoint.new(1, 0) })
		emitter.Lifetime = NumberRange.new(0.8, 1.4)
		emitter.Rate = 9
		emitter.Speed = NumberRange.new(2, 5)
		emitter.SpreadAngle = Vector2.new(25, 25)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Parent = tile.part
	end
end

function DigService.build(map: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "Tiles"
	for zone = 1, #Config.Zones do
		byZone[zone] = {}
		glints[zone] = 0
	end
	for row = 0, T.Count - 1 do
		for col = 0, T.Count - 1 do
			if Grid.diggable(col, row) then
				local part = Instance.new("Part")
				part.Name = tostring(Grid.index(col, row))
				part.Anchored = true
				part.CanTouch = false
				part.Material = Enum.Material.SmoothPlastic
				part.TopSurface = Enum.SurfaceType.Smooth
				part.BottomSurface = Enum.SurfaceType.Smooth
				local zone = Grid.zoneOfCell(col, row)
				local tile: Tile = { index = Grid.index(col, row), zone = zone, part = part, left = T.Layers, hp = 0, refill = 0, glint = false }
				tile.hp = layerHp(tile)
				draw(tile)
				part.Parent = folder
				tiles[tile.index] = tile
				table.insert(byZone[zone], tile)
			end
		end
	end
	folder.Parent = map
end

local function mayDig(session: Sessions.Session, tile: Tile): boolean
	if tile.left == 0 or tile.zone > session.data.zones then
		return false
	end
	local root = Sessions.root(session)
	if not root then
		return false
	end
	local offset = root.Position - tile.part.Position
	if Vector3.new(offset.X, 0, offset.Z).Magnitude > Config.Dig.Reach or math.abs(offset.Y) > Config.Dig.Reach then
		return false
	end
	-- Swing speed is enforced here, with a little slack for network jitter.
	local now = os.clock()
	local interval = Rules.interval(Rules.level(session.data, "speed"))
	local bucket = swings[session.player] or { tokens = 2, at = now }
	bucket.tokens = math.min(2.5, bucket.tokens + (now - bucket.at) / interval)
	bucket.at = now
	swings[session.player] = bucket
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

local function findEgg(session: Sessions.Session, tile: Tile, position: Vector3)
	local data = session.data
	local firstEver = data.stats.found == 0 and #session.carried == 0
	local rush = workspace:GetAttribute("Rush") == true
	local chance = Config.Dig.EggChance * (if rush then Config.Dig.RushMult else 1)
	if not tile.glint and not firstEver and random:NextNumber() >= chance then
		return
	end
	local luck = Rules.luck(data) * (if tile.glint then Config.Dig.GlintLuck else 1)
	local rarity = Rules.rollRarity(random:NextNumber(), luck)
	local golden = random:NextNumber() < (if workspace:GetAttribute("Storm") then Config.Storm.Golden else Config.Dig.GoldenChance)
	local id = Eggs.idFor(tile.zone, rarity)
	setGlint(tile, false)
	if not CarryService.add(session, { kind = "dug", id = id, golden = golden }) then
		CarryService.dropInWorld(id, golden, position)
		NetServer.toast(session.player, "Bag full. Take your eggs home.", "warn")
	end
	NetServer.sendAll("Fx", "found", session.player.UserId, id, golden, position)
	if rarity >= 5 then
		local rarityInfo = Config.Rarities[rarity]
		NetServer.sendAll("Fx", "announce", `{session.player.DisplayName} dug up a {rarityInfo.name} {Eggs.get(id).name}!`, rarity)
	end
end

function DigService.swing(session: Sessions.Session, index: number)
	local tile = if Grid.valid(index) then tiles[index] else nil
	if not tile or not mayDig(session, tile) then
		return
	end
	tile.hp -= Rules.power(session.data)
	local userId = session.player.UserId
	if tile.hp > 0 then
		NetServer.sendAll("TileFx", index, tile.hp / layerHp(tile), userId, 0)
		return
	end
	local layer = T.Layers - tile.left + 1
	local col, row = Grid.cell(index)
	local position = Grid.top(col, row) - Vector3.new(0, layer * T.LayerHeight, 0)
	tile.left -= 1
	if tile.left > 0 then
		tile.hp = layerHp(tile)
	end
	tile.refill = os.clock() + T.RefillSeconds
	broken[index] = tile
	draw(tile)
	local coins = Config.Zones[tile.zone].coin * T.LayerHp[layer] * Rules.multiplier(session.data) * Rules.petBonus(session.data)
	DataService.addCash(session, coins)
	DataService.stat(session, "dug", 1)
	NetServer.sendAll("TileFx", index, 0, userId, layer)
	NetServer.send(session.player, "Fx", "coins", coins, position)
	findEgg(session, tile, position)
end

local function occupied(tile: Tile): boolean
	for _, session in Sessions.all() do
		local root = Sessions.root(session)
		if root then
			local offset = root.Position - tile.part.Position
			local reach = T.Size / 2 + 2
			if math.abs(offset.X) < reach and math.abs(offset.Z) < reach and math.abs(offset.Y) < 12 then
				return true
			end
		end
	end
	return false
end

-- Once a second: refill old holes and keep each zone stocked with sparkling tiles.
function DigService.step()
	local now = os.clock()
	for index, tile in broken do
		if now >= tile.refill and not occupied(tile) then
			tile.left = T.Layers
			tile.hp = layerHp(tile)
			broken[index] = nil
			draw(tile)
		end
	end
	for zone, list in byZone do
		if glints[zone] < Config.Zones[zone].glints then
			local tile = list[random:NextInteger(1, #list)]
			if tile.left == T.Layers then
				setGlint(tile, true)
			end
		end
	end
end

function DigService.forget(player: Player)
	swings[player] = nil
end

return DigService
