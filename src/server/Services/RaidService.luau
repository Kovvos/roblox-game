--!nonstrict
-- The Frost Cavern. Every few minutes the portal opens and everyone inside boxes Frostmaw together.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.NetServer)
local PlotService = require(script.Parent.PlotService)
local Sessions = require(script.Parent.Sessions)
local RaidService = {}
local R = Config.Raid
local open, hp, maxHp = false, 0, 1
local random = Random.new()
local inside = {}

local function publish()
	workspace:SetAttribute("BossHealth", math.max(0, hp))
	workspace:SetAttribute("BossMax", maxHp)
end

local function send(session, home: boolean)
	local character = session.player.Character
	if character and Sessions.root(session) then
		local spot = if home then CFrame.new(Config.Hub.Portal + Vector3.new(random:NextNumber(-28, -20), 5, 26)) else CFrame.lookAt(R.Center + Vector3.new(random:NextNumber(-14, 14), 5, 46), R.Center + Vector3.new(0, 5, 0))
		character:PivotTo(spot)
		session.lastSpot = nil
	end
	if not home then
		inside[session] = true
		session.raidHits = 0
		maxHp += R.HitsEach
		hp += R.HitsEach
		publish()
	else
		inside[session] = nil
	end
	session.player:SetAttribute("Raiding", if home then nil else true)
end

-- Planks, chains and a lock over the cavern mouth. They only come off while it is open.
local function door(shut: boolean)
	local folder = workspace:FindFirstChild("Map") and workspace.Map.Hub:FindFirstChild("PortalDoor", true)
	for _, p in if folder then folder:GetChildren() else {} do
		p.Transparency, p.CanCollide = if shut then 0 else 1, shut
	end
end

local function finish(won: boolean)
	open = false
	door(true)
	workspace:SetAttribute("RaidOpen", nil)
	local total = 0
	for session in inside do
		total += session.raidHits
	end
	for session in inside do
		if Sessions.get(session.player) == session and won and session.raidHits > 0 then
			local share = session.raidHits / math.max(1, total)
			local crystals = math.ceil(R.Crystals * (0.6 + 0.8 * share))
			session.data.crystals += crystals
			session.data.stats.raids += 1
			local drop = random:NextNumber() < 0.08 and not DataService.full(session)
			if drop then
				DataService.give(session, "boss3", 1, 1)
				PlotService.refresh(session)
			end
			session.dirty = true
			NetServer.send(session.player, "Fx", "raidWon", crystals, drop)
		else
			NetServer.send(session.player, "Fx", "raidLost")
		end
	end
	task.wait(5)
	for session in inside do
		if Sessions.get(session.player) == session then
			send(session, true)
		end
	end
	inside = {}
end

function RaidService.leave(session)
	inside[session] = nil
	session.player:SetAttribute("Raiding", nil)
end
function RaidService.inside(session): boolean
	return inside[session] == true
end

function RaidService.open()
	maxHp, hp, open = R.HitsBase, R.HitsBase, true
	door(false)
	publish()
	workspace:SetAttribute("RaidOpen", true)
	workspace:SetAttribute("RaidEnds", workspace:GetServerTimeNow() + R.Open)
	NetServer.sendAll("Fx", "banner", "THE FROST CAVERN IS OPEN!", "Box Frostmaw together for crystals", Color3.fromRGB(120, 226, 255))
	local ends = os.clock() + R.Open
	while os.clock() < ends and hp > 0 do
		task.wait(0.2)
	end
	finish(hp <= 0)
end

function RaidService.start(map)
	local sign = map.Hub:FindFirstChild("PortalSign", true).Gui.Status
	local exit = map.Cavern.Exit
	task.spawn(function()
		while true do
			workspace:SetAttribute("NextRaid", workspace:GetServerTimeNow() + R.Every)
			task.wait(R.Every)
			RaidService.open()
		end
	end)
	-- Walking into the portal or the exit ring is enough. No buttons.
	task.spawn(function()
		while true do
			task.wait(0.3)
			local left = if open then workspace:GetAttribute("RaidEnds") else workspace:GetAttribute("NextRaid")
			left = math.max(0, math.ceil((left or 0) - workspace:GetServerTimeNow()))
			sign.Text = if open then `OPEN {left}s` else string.format("OPENS %d:%02d", left // 60, left % 60)
			for _, session in Sessions.all() do
				local root = Sessions.root(session)
				if not root then
					continue
				end
				local at = root.Position
				if open and hp > 0 and not inside[session] and (at - Config.Hub.Portal).Magnitude < 13 then
					send(session, false)
				elseif inside[session] and (Vector3.new(at.X, 0, at.Z) - Vector3.new(exit.Position.X, 0, exit.Position.Z)).Magnitude < 6 then
					send(session, true)
				end
			end
		end
	end)
	NetServer.on("RaidHit", {}, R.HitsPerSecond, 3, function(session)
		local root = Sessions.root(session)
		if open and hp > 0 and inside[session] and root and (root.Position - R.Center).Magnitude < 42 then
			hp -= 1
			session.raidHits += 1
			publish()
		end
	end)
end

return RaidService
