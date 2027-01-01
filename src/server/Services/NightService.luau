--!nonstrict
-- A short night now and then. The punch zone closes for it and a bell rings when it opens again.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local NightService = {}

function NightService.closed(): boolean
	return workspace:GetAttribute("Closed") == true
end
function NightService.power(): number
	return if NightService.closed() then Config.Night.Power else 1
end

function NightService.start()
	task.spawn(function()
		while true do
			workspace:SetAttribute("Closed", nil)
			workspace:SetAttribute("NightAt", workspace:GetServerTimeNow() + Config.Night.Every)
			task.wait(Config.Night.Every)
			workspace:SetAttribute("OpensAt", workspace:GetServerTimeNow() + Config.Night.Length)
			workspace:SetAttribute("Closed", true)
			task.wait(Config.Night.Length)
		end
	end)
end

return NightService
