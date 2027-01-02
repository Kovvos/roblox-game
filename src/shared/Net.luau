--!strict
-- Remote names and the client half of networking. The server half is Services/NetServer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = {}

Net.ToServer = { "Ready", "Lane", "Punch", "Train", "Tap", "Buy", "Glove", "Hold", "Pet", "Bulk", "Rebirth", "Claim", "Code", "Setting", "Potion", "Prompt", "Gift", "Supporter", "RaidHit" }
Net.ToClient = { "State", "Fx", "Toast", "Wild", "Caught" }

local function remote(name: string): RemoteEvent
	return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name) :: RemoteEvent
end
function Net.fire(name: string, ...: any)
	remote(name):FireServer(...)
end
function Net.listen(name: string, handler: (...any) -> ())
	remote(name).OnClientEvent:Connect(handler)
end

return Net
