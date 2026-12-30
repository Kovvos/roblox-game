--!strict
-- Global top ten boards, backed by OrderedDataStores.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Format = require(Shared.Format)
local Sessions = require(script.Parent.Sessions)

local LeaderboardService = {}
local names: { [number]: string } = {}

local BOARDS = {
	{ key = "Earned", money = true, read = function(s: Sessions.Session) return s.data.earned end },
	{ key = "Found", money = false, read = function(s: Sessions.Session) return s.data.stats.found end },
	{ key = "Rebirths", money = false, read = function(s: Sessions.Session) return s.data.rebirths end },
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

local function draw(face: Instance, entries: { { userId: number, value: number } }, money: boolean)
	local gui = face:FindFirstChild("Board")
	if not gui then
		return
	end
	for row = 1, 10 do
		local label = gui:FindFirstChild(`Row{row}`) :: TextLabel?
		local entry = entries[row]
		if label then
			label.Text = if entry then `{row}. {nameOf(entry.userId)}  {if money then Format.cash(entry.value) else Format.number(entry.value)}` else `{row}.`
		end
	end
end

local function liveEntries(board: any): { { userId: number, value: number } }
	local out: { { userId: number, value: number } } = {}
	for player, session in Sessions.all() do
		table.insert(out, { userId = player.UserId, value = math.floor(board.read(session)) })
	end
	table.sort(out, function(a: { userId: number, value: number }, b: { userId: number, value: number }): boolean
		return a.value > b.value
	end)
	return out
end

function LeaderboardService.start(map: Folder)
	local folder = map:WaitForChild("Leaderboards")
	task.spawn(function()
		while true do
			for _, board in BOARDS do
				local entries = liveEntries(board)
				if not RunService:IsStudio() then
					local ok, result = pcall(function()
						local store = DataStoreService:GetOrderedDataStore(`Top_{board.key}_v1`)
						for _, entry in entries do
							if entry.value > 0 then
								store:SetAsync(tostring(entry.userId), entry.value)
							end
						end
						local list = {}
						for _, item in store:GetSortedAsync(false, 10):GetCurrentPage() do
							table.insert(list, { userId = tonumber(item.key) or 0, value = item.value })
						end
						return list
					end)
					if ok then
						entries = result
					end
				end
				local face = folder:FindFirstChild(board.key)
				if face then
					draw(face, entries, board.money)
				end
			end
			task.wait(90)
		end
	end)
end

return LeaderboardService
