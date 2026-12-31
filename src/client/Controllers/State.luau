--!nonstrict
-- The client's copy of the server's save. Read-only as far as the game is concerned.
local Net = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Net)
local State = { data = nil, restricted = true, offset = 0 }
local listeners = {}

function State.onChange(listener)
	table.insert(listeners, listener)
	if State.data then
		listener(State.data)
	end
end
function State.setting(key: string): boolean
	return State.data ~= nil and State.data.settings[key] == true
end
-- Server time in whole seconds, so timers agree with the server.
function State.time(): number
	return os.time() + State.offset
end
function State.start()
	Net.listen("State", function(snapshot)
		State.data, State.restricted, State.offset = snapshot.data, snapshot.restricted, snapshot.now - os.time()
		for _, listener in listeners do
			task.spawn(listener, snapshot.data)
		end
	end)
	Net.fire("Ready")
end

return State
