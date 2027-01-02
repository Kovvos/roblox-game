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
		State.data, State.restricted, State.offset, State.carry = snapshot.data, snapshot.restricted, snapshot.now - os.time(), snapshot.carry
		for _, listener in listeners do
			task.spawn(listener, snapshot.data)
		end
	end)
	-- Keep asking until the save arrives. Loading it can take the server a while.
	task.spawn(function()
		while not State.data do
			Net.fire("Ready")
			task.wait(1.5)
		end
	end)
end

return State
