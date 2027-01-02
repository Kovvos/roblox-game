--!strict
-- Every client request goes through here: rate limit, argument types, then a loaded session.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Net = require(ReplicatedStorage.Shared.Net)
local Sessions = require(script.Parent.Sessions)

local NetServer = {}
local early: { [Player]: boolean } = {} -- clients that were ready before their save had loaded
local folder = Instance.new("Folder")
folder.Name = "Remotes"
local buckets: { [Player]: { [string]: { tokens: number, at: number } } } = {}

for _, name in Net.ToServer do
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = folder
end
for _, name in Net.ToClient do
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = folder
end
folder.Parent = ReplicatedStorage

-- Bait: our own client never touches these, so whoever fires one is running a cheat.
local BAIT = { "GiveCash", "AddPower", "AdminCommand" }
NetServer.onCheat = function(_player: Player, _why: string) end
for _, name in BAIT do
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = folder
	r.OnServerEvent:Connect(function(player: Player)
		NetServer.onCheat(player, "bait")
	end)
end
-- Counts everything a player sends. A real one sends a handful a second; a spammer is shown the door.
local traffic: { [Player]: { at: number, calls: number, hot: number, bad: number } } = {}
local function counted(player: Player, bad: boolean)
	local now = os.clock()
	local mine = traffic[player] or { at = now, calls = 0, hot = 0, bad = 0 }
	traffic[player] = mine
	if bad then
		mine.bad += 1
		if mine.bad == 40 then
			NetServer.onCheat(player, "broken requests")
		end
		return
	end
	if now - mine.at >= 1 then
		mine.hot = if mine.calls > 150 then mine.hot + 1 else 0
		mine.at, mine.calls = now, 0
		if mine.hot == 4 then
			NetServer.onCheat(player, "flooding")
		end
	end
	mine.calls += 1
end

local function allowed(player: Player, name: string, perSecond: number, burst: number): boolean
	local mine = buckets[player]
	if not mine then
		mine = {}
		buckets[player] = mine
	end
	local now = os.clock()
	local bucket = mine[name] or { tokens = burst, at = now }
	bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.at) * perSecond)
	bucket.at = now
	mine[name] = bucket
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

local function validArgs(types: { string }, args: { [number]: any, n: number }): boolean
	if args.n ~= #types then
		return false
	end
	for i, expected in types do
		local value = args[i]
		if typeof(value) ~= expected then
			return false
		end
		if expected == "number" and (value ~= value or math.abs(value) == math.huge) then
			return false
		end
		if expected == "string" and #value > 40 then
			return false
		end
	end
	return true
end

function NetServer.on(name: string, types: { string }, perSecond: number, burst: number, handler: (Sessions.Session, ...any) -> ())
	local r = folder:FindFirstChild(name) :: RemoteEvent
	r.OnServerEvent:Connect(function(player: Player, ...: any)
		counted(player, false)
		if not allowed(player, name, perSecond, burst) then
			return
		end
		local args = table.pack(...)
		if not validArgs(types, args :: any) then
			counted(player, true)
			return
		end
		local session = Sessions.get(player)
		if session then
			handler(session, ...)
		elseif name == "Ready" then
			early[player] = true
		end
	end)
end

function NetServer.isReady(player: Player): boolean
	return early[player] == true
end

function NetServer.send(player: Player, name: string, ...: any)
	(folder:FindFirstChild(name) :: RemoteEvent):FireClient(player, ...)
end

function NetServer.sendAll(name: string, ...: any)
	(folder:FindFirstChild(name) :: RemoteEvent):FireAllClients(...)
end

function NetServer.toast(player: Player, text: string, style: string?)
	NetServer.send(player, "Toast", text, style or "info")
end

Players.PlayerRemoving:Connect(function(player)
	buckets[player] = nil
	early[player] = nil
	traffic[player] = nil
end)

return NetServer
