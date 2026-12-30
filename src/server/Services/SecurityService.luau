--!strict
-- Movement checks. Averages speed over time so a lag spike never punishes an honest player.
local Shared = game:GetService("ReplicatedStorage").Shared
local Rules = require(Shared.Rules)
local CarryService = require(script.Parent.CarryService)
local Sessions = require(script.Parent.Sessions)

local SecurityService = {}
local SLACK = 45 -- studs of unexplained movement before we act

function SecurityService.exempt(session: Sessions.Session, seconds: number)
	session.exemptUntil = os.clock() + seconds
	session.lastPosition = nil
	session.moveDebt = 0
end

-- Returns false when the player was corrected this step.
function SecurityService.step(session: Sessions.Session, root: BasePart, dt: number): boolean
	local position = root.Position
	local last = session.lastPosition
	if os.clock() < session.exemptUntil or not last then
		session.lastPosition = position
		return true
	end
	local moved = Vector3.new(position.X - last.X, 0, position.Z - last.Z).Magnitude
	local fair = Rules.walkSpeed(session.data) * 1.2 * dt
	session.moveDebt = math.max(0, session.moveDebt + moved - fair)
	session.suspicion = math.max(0, session.suspicion - dt / 60)
	if session.moveDebt <= SLACK and position.Y < 70 then
		session.lastPosition = position
		return true
	end
	session.moveDebt = 0
	session.suspicion += 1
	CarryService.loseSpecial(session, "You moved too fast.")
	root.CFrame = CFrame.new(last)
	root.AssemblyLinearVelocity = Vector3.zero
	warn(`[Security] corrected {session.player.Name}, suspicion {string.format("%.1f", session.suspicion)}`)
	if session.suspicion >= 8 then
		session.player:Kick("Your movement looked wrong too many times. Please rejoin.")
	end
	return false
end

return SecurityService
