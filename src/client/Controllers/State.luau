--!strict
-- The client's copy of the server's save. Read-only as far as the game is concerned.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared.Net)
local Rules = require(Shared.Rules)

export type Snapshot = {
	data: Rules.Data,
	missing: { [string]: boolean },
	carried: number,
	clock: number,
	shieldLeft: number,
	shieldWait: number,
	protectLeft: number,
	today: number,
}

local State = {}
State.now = nil :: Snapshot?
local listeners: { (Snapshot) -> () } = {}

function State.onChange(listener: (Snapshot) -> ())
	table.insert(listeners, listener)
	if State.now then
		listener(State.now)
	end
end

function State.data(): Rules.Data?
	return if State.now then State.now.data else nil
end

function State.setting(key: string): boolean
	local data = State.data()
	return data ~= nil and data.settings[key] == true
end

function State.start()
	Net.listen("State", function(snapshot: Snapshot)
		State.now = snapshot
		for _, listener in listeners do
			listener(snapshot)
		end
	end)
	Net.fire("Ready")
end

return State
