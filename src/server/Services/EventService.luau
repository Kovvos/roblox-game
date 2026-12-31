--!nonstrict
-- Server-wide events. The current one is published as attributes on workspace.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local NetServer = require(script.Parent.NetServer)
local EventService = {}
local current = nil
local serverLuckUntil = 0
local random = Random.new()

function EventService.now()
	return current
end
function EventService.luck(): number
	return (if current then current.luck else 1) * (if os.clock() < serverLuckUntil then 2 else 1)
end
function EventService.power(): number
	return if current then current.power else 1
end
function EventService.minMutation(): number
	return if current then current.mutation else 1
end

function EventService.serverLuck(name: string)
	serverLuckUntil = math.max(serverLuckUntil, os.clock()) + 900
	workspace:SetAttribute("ServerLuckEnds", workspace:GetServerTimeNow() + serverLuckUntil - os.clock())
	NetServer.sendAll("Fx", "banner", `{name} gave everyone x2 LUCK!`, "15 minutes for the whole server", Color3.fromRGB(120, 255, 90))
end

function EventService.run(event)
	current = event
	workspace:SetAttribute("Event", event.key)
	workspace:SetAttribute("EventEnds", workspace:GetServerTimeNow() + Config.Events.Length)
	NetServer.sendAll("Fx", "banner", event.name, event.text, event.color)
	task.wait(Config.Events.Length)
	current = nil
	workspace:SetAttribute("Event", nil)
end

function EventService.start()
	task.spawn(function()
		local last = nil
		while true do
			workspace:SetAttribute("NextEvent", workspace:GetServerTimeNow() + Config.Events.Every)
			task.wait(Config.Events.Every)
			local pool = {}
			for _, event in Config.Events.List do
				if event ~= last and (not event.rare or random:NextNumber() < 0.25) then
					table.insert(pool, event)
				end
			end
			last = pool[random:NextInteger(1, #pool)]
			EventService.run(last)
		end
	end)
end

return EventService
