--!nonstrict
-- Watches for cheating. Money, power and catches are already decided by the server, so what is left is movement,
-- spam and shoving other players about. Anything a bad connection could cause is only ever put right, never punished.
local PhysicsService = game:GetService("PhysicsService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local NetServer = require(script.Parent.NetServer)
local Sessions = require(script.Parent.Sessions)
local GuardService = {}
local GROUP = "Boxers"
local FAST = 64 -- studs a second; you run at 32
local HIGH = 72

-- Players pass through each other, so nobody can be flung or blocked from a ring.
function GuardService.character(character)
	local function set(part)
		if part:IsA("BasePart") then
			part.CollisionGroup = GROUP
		end
	end
	for _, part in character:GetDescendants() do
		set(part)
	end
	character.DescendantAdded:Connect(set)
end

-- The places the game itself moves you to.
local function expected(session, at: Vector3): boolean
	local function near(spot: Vector3, reach: number)
		return (Vector3.new(at.X - spot.X, 0, at.Z - spot.Z)).Magnitude < reach
	end
	local plot = session.plot
	return near(plot.cf.Position, 95) or near(plot.train, 20) or near(Vector3.new(0, 0, 8), 24) or near(Config.Hub.Portal, 39) or near(Config.Raid.Center, Config.Raid.Radius + 6)
end

-- Called after the server itself moves somebody.
function GuardService.moved(session)
	session.lastSpot = nil
end

local function look(session)
	local root = Sessions.root(session)
	if not root or not session.plot or session.wild then
		session.lastSpot = nil
		return
	end
	local at, now = root.Position, os.clock()
	local raiding = session.player:GetAttribute("Raiding") == true
	-- Out of the world: over the walls, or off in the distance.
	local centre = Config.Raid.Center
	local outside
	if raiding then
		outside = (Vector3.new(at.X - centre.X, 0, at.Z - centre.Z)).Magnitude > Config.Raid.Radius + 20 or at.Y > HIGH
	else
		outside = at.Y > HIGH or math.abs(at.X) > Config.Hub.HalfWidth + 20 or at.Z > Config.Hub.Length + 20 or at.Z < -60
	end
	local fine = true
	if outside or at ~= at then
		session.strikes += 1
		fine = false
	elseif session.lastSpot then
		local gone = Vector3.new(at.X - session.lastSpot.X, 0, at.Z - session.lastSpot.Z).Magnitude
		if gone > FAST * (now - session.lastLook) + 12 and not expected(session, at) then
			session.strikes += 1
			fine = false
		end
	end
	if fine then
		session.strikes = math.max(0, session.strikes - 0.12)
		session.lastSpot, session.lastLook = at, now
	elseif session.strikes >= 3 then
		-- Back to the last honest spot, or home.
		session.strikes = 1
		local back = if outside or not session.lastSpot then (if raiding then CFrame.new(centre + Vector3.new(0, 5, 46)) else session.plot.spawn) else CFrame.new(session.lastSpot + Vector3.new(0, 1, 0))
		root.AssemblyLinearVelocity = Vector3.zero
		session.player.Character:PivotTo(back)
		session.lastSpot = nil
	elseif not outside then
		session.lastLook = now - 0.5 -- still counting from the last good spot
	end
end

function GuardService.start()
	PhysicsService:RegisterCollisionGroup(GROUP)
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	NetServer.onCheat = function(player, why)
		local session = Sessions.get(player)
		if session then
			session.data.flags += 1
		end
		warn(`[Guard] {player.Name} ({player.UserId}): {why}`)
		player:Kick("Something you are running doesn't work with this game. Turn it off and rejoin.")
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, session in Sessions.all() do
				look(session)
			end
		end
	end)
end

return GuardService
