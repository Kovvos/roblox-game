--!strict
-- Speed: treadmill training at your base, and the Dash, a timed lap of the ring road.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Rules = require(Shared.Rules)
local BaseService = require(script.Parent.BaseService)
local CarryService = require(script.Parent.CarryService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.NetServer)
local Sessions = require(script.Parent.Sessions)

type Session = Sessions.Session
local TrainService = {}

local LANE = Grid.half(1) + 11
-- One lap, starting and ending under the Dash arch.
TrainService.Points = {
	Vector3.new(LANE, 3, -LANE), Vector3.new(LANE, 3, 0), Vector3.new(LANE, 3, LANE), Vector3.new(0, 3, LANE),
	Vector3.new(-LANE, 3, LANE), Vector3.new(-LANE, 3, 0), Vector3.new(-LANE, 3, -LANE), Vector3.new(0, 3, -LANE),
} :: { Vector3 }

local function stop(session: Session)
	if not session.training then
		return
	end
	session.training = false
	session.player:SetAttribute("Training", nil)
	local root = Sessions.root(session)
	if root then
		root.Anchored = false
		root.CFrame *= CFrame.new(0, 0.5, 7)
	end
	session.exemptUntil = os.clock() + 1.5
	session.lastPosition = nil
end
TrainService.stop = stop

function TrainService.begin(session: Session)
	local root = Sessions.root(session)
	if session.training or not session.base or not root then
		return
	end
	local belt = BaseService.beltCFrame(session.base)
	if (root.Position - belt.Position).Magnitude > 16 or #session.carried > 0 then
		return
	end
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	local stand = if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 then humanoid.HipHeight + root.Size.Y / 2 else 3
	session.training = true
	session.dash = nil
	session.exemptUntil = os.clock() + 2
	root.CFrame = belt * CFrame.new(0, stand, 0)
	root.Anchored = true
	session.player:SetAttribute("Training", true)
end

local function startDash(session: Session)
	local now = os.clock()
	if session.dash or session.training then
		return
	elseif session.dashReady > now then
		NetServer.toast(session.player, `Catch your breath. Next lap in {math.ceil(session.dashReady - now)}s.`, "warn")
		return
	elseif CarryService.find(session, "stolen") or CarryService.find(session, "royal") then
		NetServer.toast(session.player, "Take that egg home first.", "warn")
		return
	end
	session.dash = { nextPoint = 1, started = now }
	session.player:SetAttribute("DashPoint", 1)
	NetServer.send(session.player, "Fx", "dashStart")
end

local function endDash(session: Session)
	session.dash = nil
	session.dashReady = os.clock() + Config.Dash.Cooldown
	session.player:SetAttribute("DashPoint", nil)
end

local function stepDash(session: Session, position: Vector3)
	local dash = session.dash
	if not dash then
		return
	end
	local elapsed = os.clock() - dash.started
	if elapsed > Config.Dash.Limit then
		endDash(session)
		NetServer.toast(session.player, "Out of time. Train on your treadmill and try again.", "bad")
		return
	end
	local flat = (position - TrainService.Points[dash.nextPoint]) * Vector3.new(1, 0, 1)
	if flat.Magnitude > Config.Dash.Reach then
		return
	end
	if dash.nextPoint < #TrainService.Points then
		dash.nextPoint += 1
		session.player:SetAttribute("DashPoint", dash.nextPoint)
		NetServer.send(session.player, "Fx", "dashPoint")
		return
	end
	endDash(session)
	local data = session.data
	local place = Rules.medal(elapsed)
	if not place then
		return
	end
	local medal = Config.Dash.Medals[place]
	local cash = Rules.reward(data, medal.minutes, medal.floor)
	local points = math.floor(math.max(medal.speed, Rules.trainRate(data) * medal.minutes * 20))
	DataService.addCash(session, cash)
	data.speed += points
	if data.bestDash == 0 or elapsed < data.bestDash then
		data.bestDash = elapsed
	end
	if place <= 2 then
		DataService.stat(session, "gold", 1)
	end
	session.dirty = true
	CarryService.applySpeed(session)
	NetServer.send(session.player, "Fx", "dashDone", place, elapsed, cash, points)
	if place == 1 then
		NetServer.sendAll("Fx", "announce", `{session.player.DisplayName} ran a Diamond lap in {string.format("%.1f", elapsed)}s!`, 7)
	end
end

function TrainService.start(map: Folder)
	NetServer.on("Train", { "boolean" }, 3, 4, function(session, on)
		if on then
			TrainService.begin(session)
		else
			stop(session)
		end
	end)
	-- Tapping along keeps the bonus alive. Holding it costs the server nothing extra.
	NetServer.on("Tap", {}, 6, 6, function(session)
		if session.training then
			session.tapUntil = os.clock() + Config.Train.TapHold
		end
	end)
	BaseService.onTrainPrompt = function(player, base)
		local session = Sessions.get(player)
		if session and session.base == base then
			TrainService.begin(session)
		end
	end
	local dash = map:WaitForChild("Dash"):WaitForChild("Pad"):WaitForChild("DashPrompt") :: ProximityPrompt
	dash.Triggered:Connect(function(player)
		local session = Sessions.get(player)
		if session then
			startDash(session)
		end
	end)
end

function TrainService.step(session: Session, position: Vector3?, dt: number)
	if session.training then
		if not position then
			session.training = false
			session.player:SetAttribute("Training", nil)
			return
		end
		local before = Rules.walkSpeed(session.data)
		local bonus = if session.tapUntil > os.clock() then Config.Train.TapBonus else 1
		session.data.speed += Rules.trainRate(session.data) * bonus * math.min(dt, 1)
		if math.floor(before) ~= math.floor(Rules.walkSpeed(session.data)) then
			CarryService.applySpeed(session)
		end
	elseif position then
		stepDash(session, position)
	end
end

return TrainService
