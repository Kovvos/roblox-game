--!strict
-- Saving through ProfileStore: session locks, autosave, save on leave and on shutdown.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Eggs = require(Shared.Eggs)
local Format = require(Shared.Format)
local Rules = require(Shared.Rules)
local ProfileStore = require(ServerScriptService.Vendor.ProfileStore) :: any
local NetServer = require(script.Parent.NetServer)
local Sessions = require(script.Parent.Sessions)

local TEMPLATE = {
	version = 1,
	cash = 0,
	earned = 0,
	rebirths = 0,
	shovel = 1,
	zones = 1,
	up = {},
	eggs = {},
	index = {},
	stats = { dug = 0, found = 0, stolen = 0, defended = 0, royal = 0, bestRarity = 0 },
	claimed = {},
	daily = { day = 0, count = 0 },
	settings = { sound = true, music = true, reduced = false },
	play = 0,
	seen = 0,
	speed = 0,
	mill = 1,
	trail = 0, -- the trail being worn
	trails = 0, -- how many are unlocked, in order
	boosts = {},
	passes = {},
	pets = {},
	bestDash = 0,
	receipts = {},
}

local DataService = {}
local store = ProfileStore.New("DigForAnEgg_v1", TEMPLATE)
if RunService:IsStudio() then
	store = store.Mock
end

-- Runs once per join. Anything malformed is repaired or dropped, never trusted.
local function migrate(data: Rules.Data)
	data.shovel = math.clamp(data.shovel, 1, #Config.Shovels)
	data.zones = math.clamp(data.zones, 1, #Config.Zones)
	data.mill = math.clamp(data.mill, 1, #Config.Treadmills)
	data.trails = math.clamp(data.trails, 0, #Config.Trails)
	data.trail = math.clamp(data.trail, 0, data.trails)
	data.passes = {} -- asked from Roblox again every session
	local seen, used = {}, {}
	for i = #data.eggs, 1, -1 do
		local egg = data.eggs[i]
		if not Eggs.ById[egg.i] or seen[egg.u] then
			table.remove(data.eggs, i)
		else
			seen[egg.u] = true
			if not egg.a and not egg.h then
				egg.h = os.time()
			end
			if egg.s then
				if used[egg.s] or egg.s > Rules.stands(data) then
					egg.s = nil
				else
					used[egg.s] = true
				end
			end
		end
	end
end

function DataService.load(player: Player): Sessions.Session?
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if not profile then
		player:Kick("Your save is still open somewhere else. Please rejoin in a minute.")
		return nil
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	if player.Parent ~= Players then
		profile:EndSession()
		return nil
	end
	migrate(profile.Data)
	local session = Sessions.create(player, profile)
	profile.OnSessionEnd:Connect(function()
		-- Still registered means we didn't end it ourselves. PlayerRemoving then frees the base.
		if Sessions.get(player) == session then
			player:Kick("Your save was opened on another server. Please rejoin.")
		end
	end)
	return session
end

function DataService.unload(session: Sessions.Session)
	session.data.seen = os.time()
	Sessions.remove(session.player)
	session.profile:EndSession()
end

function DataService.saveSoon(session: Sessions.Session)
	task.spawn(function()
		session.profile:Save()
	end)
end

function DataService.dirty(session: Sessions.Session)
	session.dirty = true
end

function DataService.addCash(session: Sessions.Session, amount: number)
	session.data.cash += amount
	session.data.earned += amount
end

function DataService.spend(session: Sessions.Session, amount: number): boolean
	if session.data.cash < amount then
		return false
	end
	session.data.cash -= amount
	session.dirty = true
	return true
end

function DataService.stat(session: Sessions.Session, key: string, by: number)
	session.data.stats[key] = (session.data.stats[key] or 0) + by
	session.dirty = true
end

function DataService.findEgg(session: Sessions.Session, uid: string): (Rules.OwnedEgg?, number)
	for i, egg in session.data.eggs do
		if egg.u == uid then
			return egg, i
		end
	end
	return nil, 0
end

function DataService.freeStand(session: Sessions.Session): number?
	local used = {}
	for _, egg in session.data.eggs do
		if egg.s then
			used[egg.s] = true
		end
	end
	for stand = 1, Rules.stands(session.data) do
		if not used[stand] then
			return stand
		end
	end
	return nil
end

function DataService.stored(session: Sessions.Session): number
	local count = 0
	for _, egg in session.data.eggs do
		if not egg.s then
			count += 1
		end
	end
	return count
end

-- Adds an egg to a stand if one is free, otherwise storage. Sells it if storage is full.
function DataService.grantEgg(session: Sessions.Session, id: string, golden: boolean): (Rules.OwnedEgg?, boolean)
	local data = session.data
	local isNew = data.index[id] == nil
	data.index[id] = (data.index[id] or 0) + 1
	data.stats.bestRarity = math.max(data.stats.bestRarity or 0, Eggs.get(id).rarity)
	session.dirty = true
	local stand = DataService.freeStand(session)
	if not stand and DataService.stored(session) >= Config.Eggs.StorageCap then
		DataService.addCash(session, Rules.sellValue(id, golden) * Rules.multiplier(data))
		NetServer.toast(session.player, "Storage full. Egg sold.", "warn")
		return nil, isNew
	end
	local egg: Rules.OwnedEgg = { u = string.gsub(HttpService:GenerateGUID(false), "-", ""), i = id, g = golden or nil, s = stand, h = os.time() + math.ceil(Rules.hatchTime(data, id)) }
	table.insert(data.eggs, egg)
	return egg, isNew
end

-- Turns every egg whose timer is up into its animal. Returns the ones that hatched.
function DataService.hatchReady(session: Sessions.Session, everything: boolean?): { Rules.OwnedEgg }
	local out = {}
	local now = os.time()
	for _, egg in session.data.eggs do
		if not egg.a and not session.missing[egg.u] and (everything or now >= (egg.h or 0)) then
			egg.a, egg.h = true, nil
			session.data.pets[egg.i] = (session.data.pets[egg.i] or 0) + 1
			table.insert(out, egg)
		end
	end
	if #out > 0 then
		session.dirty = true
	end
	return out
end

local function snapshot(session: Sessions.Session): any
	local d = session.data
	local missing = {}
	for uid in session.missing do
		missing[uid] = true
	end
	return {
		data = {
			cash = d.cash, earned = d.earned, rebirths = d.rebirths, shovel = d.shovel, zones = d.zones,
			up = d.up, eggs = d.eggs, index = d.index, stats = d.stats, claimed = d.claimed,
			daily = d.daily, settings = d.settings, play = d.play, seen = d.seen,
			speed = d.speed, mill = d.mill, trail = d.trail, trails = d.trails, boosts = d.boosts, passes = d.passes,
			pets = d.pets, pet = d.pet, bestDash = d.bestDash, receipts = {},
		},
		missing = missing,
		carried = #session.carried,
		clock = workspace:GetServerTimeNow(),
		shieldLeft = math.max(0, session.shieldUntil - os.clock()),
		shieldWait = math.max(0, session.shieldReady - os.clock()),
		protectLeft = math.max(0, session.protectedUntil - os.clock()),
		today = Rules.today(os.time()),
	}
end

local function leaderstat(player: Player, name: string, value: string)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
		stats = folder
	end
	local entry = (stats :: Instance):FindFirstChild(name) :: StringValue?
	if not entry then
		local made = Instance.new("StringValue")
		made.Name = name
		made.Parent = stats
		entry = made
	end
	(entry :: StringValue).Value = value
end

function DataService.publish(session: Sessions.Session)
	local d = session.data
	session.player:SetAttribute("Cash", d.cash)
	session.player:SetAttribute("Speed", math.floor(d.speed))
	session.player:SetAttribute("Trail", d.trail)
	local pet = d.pet and DataService.findEgg(session, d.pet)
	session.player:SetAttribute("Pet", if pet and pet.a then pet.i .. (if pet.g then "|gold" else "") else nil)
	leaderstat(session.player, "Cash", Format.cash(d.cash))
	leaderstat(session.player, "Speed", Format.number(d.speed))
	leaderstat(session.player, "Rebirths", Format.number(d.rebirths))
	if session.dirty and session.ready then
		session.dirty = false
		NetServer.send(session.player, "State", snapshot(session))
	end
end

return DataService
