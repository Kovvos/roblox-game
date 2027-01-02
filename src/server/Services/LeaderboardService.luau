--!nonstrict
-- Global top eight boards, backed by OrderedDataStores.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Format = require(game:GetService("ReplicatedStorage").Shared.Format)
local Sessions = require(script.Parent.Sessions)
local LeaderboardService = {}
local names = {}

-- Data stores hold whole numbers, so cash is saved on a log scale to fit any amount.
local BOARDS = {
	{ key = "Earned", read = function(d) return math.floor(math.log10(1 + d.earned) * 1e9) end, show = function(n) return Format.cash(10 ^ (n / 1e9)) end },
	{ key = "Rarest", read = function(d) return math.floor(d.stats.rarest) end, show = function(n) return `1 in {Format.number(n)}` end },
}

local function nameOf(userId: number): string
	if not names[userId] then
		local ok, name = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		if not ok then
			return "Player"
		end
		names[userId] = name
	end
	return names[userId]
end

function LeaderboardService.start(map)
	task.spawn(function()
		task.wait(5)
		while true do
			for _, board in BOARDS do
				local list = {}
				for player, session in Sessions.all() do
					if session.data.flags < 3 then -- caught cheating again and again: no place on the board
						table.insert(list, { id = player.UserId, value = board.read(session.data) })
					end
				end
				table.sort(list, function(a, b)
					return a.value > b.value
				end)
				if not RunService:IsStudio() then
					local ok, result = pcall(function()
						local store = DataStoreService:GetOrderedDataStore(`BoxTop_{board.key}_v1`)
						for _, entry in list do
							if entry.value > 0 and entry.id > 0 then
								store:SetAsync(tostring(entry.id), entry.value)
							end
						end
						local top = {}
						for _, item in store:GetSortedAsync(false, 8):GetCurrentPage() do
							table.insert(top, { id = tonumber(item.key) or 0, value = item.value })
						end
						return top
					end)
					list = if ok then result else list
				end
				local gui = map.Leaderboards:FindFirstChild(board.key, true).Board
				for row = 1, 8 do
					local entry = list[row]
					gui[`Row{row}`].Text = if entry and entry.value > 0 then `{row}. {nameOf(entry.id)}   {board.show(entry.value)}` elseif row == 1 then "1. Could be you!" else ""
				end
			end
			task.wait(90)
		end
	end)
end

return LeaderboardService
