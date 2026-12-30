--!strict
-- Remote names and the client half of networking. The server half is Services/NetServer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

Net.ToServer = { "Ready", "Dig", "Bonk", "Buy", "Egg", "Bulk", "Rebirth", "Shield", "Claim", "Setting", "Train", "Tap", "Trail", "Potion", "Prompt" }
Net.ToClient = { "State", "Fx", "Toast" }
Net.Unreliable = { "TileFx" }

local function remote(name: string): Instance
	return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
end

function Net.fire(name: string, ...: any)
	(remote(name) :: RemoteEvent):FireServer(...)
end

function Net.listen(name: string, handler: (...any) -> ())
	(remote(name) :: RemoteEvent).OnClientEvent:Connect(handler)
end

return Net
