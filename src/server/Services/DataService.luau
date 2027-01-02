--!strict
-- Saving through ProfileStore (session locks, autosave), plus every way a save can change.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Animals = require(Shared.Animals)
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Rules = require(Shared.Rules)
local ProfileStore = require(ServerScriptService.Vendor.ProfileStore) :: any
local NetServer = require(script.Parent.NetServer)
local Sessions = require(script.Parent.Sessions)
type Session = Sessions.Session

local TEMPLATE = {
	version = 1, cash = 0, earned = 0, power = 0, crystals = 0, lucky = 1, glove = 1, gloves = 1, bag = 1, slots = Config.Pen.Start, rebirths = 0, best = 1, play = 0, seen = 0, giftAt = 0, offline = 0,
	animals = {}, index = {}, boosts = {}, passes = {}, settings = { sound = true, music = true, reduced = false, vibration = true, fast = false }, daily = { day = 0, count = 0 },
	flags = 0, codes = {}, bought = {}, receipts = {}, stats = { punches = 0, rarest = 0, raids = 0 },
	week = { id = 0, spent = 0, claimed = {} }, gifted = {}, gifting = {}, inbox = {}, -- Robux spent this week, passes from friends, gifts being paid for, gifts that arrived
}

local DataService = {}
local store = ProfileStore.New("BoxAnAnimal_v1", TEMPLATE)
if RunService:IsStudio() then
	store = store.Mock
end

-- Runs once per join. Anything malformed is repaired or dropped.
local function repair(data: Rules.Data)
	for key, normal in TEMPLATE :: any do -- a number that isn't a sensible number goes back to its starting value
		local value = (data :: any)[key]
		if type(normal) == "number" and (type(value) ~= "number" or value ~= value or value < 0 or value > 1e200) then
			(data :: any)[key] = normal
		end
	end
	data.gloves = math.clamp(data.gloves, 1, #Config.Gloves)
	data.glove = math.clamp(data.glove, 1, data.gloves)
	data.bag = math.clamp(data.bag, 1, Config.Bag.MaxLevel)
	data.slots = math.clamp(data.slots, Config.Pen.Start, Config.Pen.Max)
	data.passes = {} -- asked from Roblox again every session
	local seen, used = {}, {}
	for i = #data.animals, 1, -1 do
		local owned = data.animals[i]
		if not Animals.ById[owned.a] or not Config.Sizes[owned.s] or not Config.Mutations[owned.m] or seen[owned.u] then
			table.remove(data.animals, i)
		else
			seen[owned.u] = true
			if owned.p then
				if used[owned.p] then
					owned.p = nil
				else
					used[owned.p] = true
				end
			end
		end
	end
end

function DataService.load(player: Player): Session?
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
	repair(profile.Data)
	local session = Sessions.create(player, profile)
	session.ready = NetServer.isReady(player)
	session.dirty = true
	profile.OnSessionEnd:Connect(function()
		if Sessions.get(player) == session then
			player:Kick("Your save was opened on another server. Please rejoin.")
		end
	end)
	return session
end

-- Leaves a gift in the save of somebody who isn't on this server. True once it is safely stored.
function DataService.post(userId: number, gift: any): boolean
	local ok, sent = pcall(function()
		return store:MessageAsync(`Player_{userId}`, { gift = gift })
	end)
	return ok and sent == true
end

function DataService.unload(session: Session)
	DataService.settle(session) -- whatever you were holding goes in the pen and earns while you are away
	session.data.seen = os.time()
	Sessions.remove(session.player)
	session.profile:EndSession()
end

function DataService.addCash(session: Session, amount: number)
	session.data.cash += amount
	session.data.earned += amount
end

function DataService.spend(session: Session, amount: number): boolean
	if session.data.cash < amount then
		NetServer.toast(session.player, `You need {Format.cash(amount - session.data.cash)} more`, "bad")
		return false
	end
	session.data.cash -= amount
	session.dirty = true
	return true
end

function DataService.find(session: Session, uid: string): (Rules.Owned?, number)
	for i, owned in session.data.animals do
		if owned.u == uid then
			return owned, i
		end
	end
	return nil, 0
end

function DataService.freeSlot(session: Session): number?
	local used = {}
	for _, owned in session.data.animals do
		if owned.p then
			used[owned.p] = true
		end
	end
	for slot = 1, Rules.slots(session.data) do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

function DataService.full(session: Session, extra: number?): boolean
	return #session.data.animals + (extra or 1) > Config.Inventory
end

-- Adds an animal and puts it in the pen when there's room. Also returns whether it's a new discovery.
function DataService.give(session: Session, id: string, size: number, mutation: number): (Rules.Owned, boolean)
	local data = session.data
	local isNew = data.index[id] == nil
	data.index[id] = math.max(data.index[id] or 0, Rules.oneIn(id, size, mutation))
	local owned: Rules.Owned = { u = string.gsub(HttpService:GenerateGUID(false), "-", ""), a = id, s = size, m = mutation, p = DataService.freeSlot(session) }
	table.insert(data.animals, owned)
	session.dirty = true
	return owned, isNew
end

-- The animal you just caught stays in your hands until you walk it into your pen.
function DataService.carried(session: Session): Rules.Owned?
	local owned = if session.carry then DataService.find(session, session.carry) else nil
	if not owned or owned.p then
		session.carry = nil
		return nil
	end
	return owned
end
-- Puts it in the pen. Gives back the animal, and whether there was room for it.
function DataService.settle(session: Session): (Rules.Owned?, boolean)
	local owned = DataService.carried(session)
	if not owned then
		return nil, false
	end
	owned.p = DataService.freeSlot(session)
	session.carry, session.dirty = nil, true
	return owned, owned.p ~= nil
end

function DataService.refreshPasses(session: Session)
	-- Extra pen spots vanish if a pass is ever refunded.
	for _, owned in session.data.animals do
		if owned.p and owned.p > Rules.slots(session.data) then
			owned.p = nil
		end
	end
	session.dirty = true
end

local function snapshot(session: Session): any
	local d = session.data
	return {
		data = {
			cash = d.cash, earned = d.earned, power = d.power, crystals = d.crystals, lucky = d.lucky, glove = d.glove, gloves = d.gloves, bag = d.bag, slots = d.slots, rebirths = d.rebirths, best = d.best, play = d.play, seen = d.seen, giftAt = d.giftAt,
			animals = d.animals, index = d.index, boosts = d.boosts, passes = d.passes, settings = d.settings, daily = d.daily, codes = d.codes, bought = d.bought, receipts = {}, stats = d.stats, week = d.week,
		},
		now = os.time(),
		restricted = session.restricted,
		carry = if DataService.carried(session) then session.carry else nil,
	}
end

local function leaderstat(player: Player, name: string, value: string)
	local folder = player:FindFirstChild("leaderstats")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
	end
	local entry = folder:FindFirstChild(name) :: StringValue?
	if not entry then
		entry = Instance.new("StringValue");
		(entry :: StringValue).Name = name;
		(entry :: StringValue).Parent = folder
	end
	(entry :: StringValue).Value = value
end

-- Fast-changing numbers go out as attributes, everything else as one snapshot when it changes.
function DataService.publish(session: Session)
	local d, player = session.data, session.player
	player:SetAttribute("Cash", d.cash)
	player:SetAttribute("Power", d.power)
	player:SetAttribute("Income", Rules.totalIncome(d, os.time()))
	player:SetAttribute("Glove", d.glove)
	leaderstat(player, "Cash", Format.cash(d.cash))
	leaderstat(player, "Power", Format.number(d.power))
	leaderstat(player, "Rarest", if d.stats.rarest > 0 then `1 in {Format.number(d.stats.rarest)}` else "-")
	if session.dirty and session.ready then
		session.dirty = false
		NetServer.send(player, "State", snapshot(session))
	end
end

return DataService
