--!strict
-- One record per player in the server. Holds live state that is never trusted to the client.
local Shared = game:GetService("ReplicatedStorage").Shared
local Rules = require(Shared.Rules)

export type Carried = {
	kind: string, -- "dug", "royal" or "stolen"
	hatched: boolean?,
	id: string,
	golden: boolean,
	uid: string?,
	owner: Player?,
	expires: number?,
}

export type Session = {
	player: Player,
	data: Rules.Data,
	profile: any,
	base: any,
	carried: { Carried },
	dirty: boolean,
	ready: boolean,
	joined: number,
	shieldUntil: number,
	shieldReady: number,
	protectedUntil: number,
	pairCooldown: { [number]: number },
	missing: { [string]: Player }, -- eggs of ours that a thief is carrying
	lastPosition: Vector3?,
	moveDebt: number,
	exemptUntil: number,
	suspicion: number,
	training: boolean,
	tapUntil: number,
	dash: { nextPoint: number, started: number }?,
	dashReady: number,
}

local Sessions = {}
local all: { [Player]: Session } = {}

function Sessions.create(player: Player, profile: any): Session
	local session: Session = {
		player = player,
		data = profile.Data,
		profile = profile,
		base = nil,
		carried = {},
		dirty = true,
		ready = false,
		joined = os.clock(),
		shieldUntil = 0,
		shieldReady = 0,
		protectedUntil = 0,
		pairCooldown = {},
		missing = {},
		lastPosition = nil,
		moveDebt = 0,
		exemptUntil = os.clock() + 5,
		suspicion = 0,
		training = false,
		tapUntil = 0,
		dash = nil,
		dashReady = 0,
	}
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
