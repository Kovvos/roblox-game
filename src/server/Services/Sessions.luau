--!strict
-- One record per player in the server. Holds live state that is never trusted to the client.
local Rules = require(game:GetService("ReplicatedStorage").Shared.Rules)

export type Wild = { u: number, a: string, x: number, z: number, seed: number }
export type Session = {
	player: Player,
	data: Rules.Data,
	profile: any,
	plot: any,
	dirty: boolean,
	ready: boolean,
	saving: boolean,
	wild: { [number]: Wild }?,
	punchAt: number,
	training: boolean,
	trainAt: number,
	taps: number,
	raidHits: number,
	lastSpot: Vector3?,
	lastLook: number,
	strikes: number,
	opened: boolean?, -- gifts that arrived are being handed over
	nagged: number?,
	carry: string?, -- the animal just caught, still in this player's hands
	restricted: boolean, -- Roblox doesn't allow this player to buy random items
}
local Sessions = {}
local all: { [Player]: Session } = {}

function Sessions.create(player: Player, profile: any): Session
	local session: Session = { player = player, data = profile.Data, profile = profile, plot = nil, dirty = true, ready = false, saving = false, wild = nil, punchAt = 0, training = false, trainAt = 0, taps = 0, raidHits = 0, lastSpot = nil, lastLook = 0, strikes = 0, restricted = false }
	all[player] = session
	return session
end
function Sessions.get(player: Player): Session?
	return all[player]
end
function Sessions.remove(player: Player)
	all[player] = nil
end
function Sessions.all(): { [Player]: Session }
	return all
end
function Sessions.root(session: Session): BasePart?
	local character = session.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

return Sessions
