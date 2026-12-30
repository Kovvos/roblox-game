--!strict
-- Background music from the licensed tracks in Roblox's audio library, faded to suit the moment.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Grid = require(Shared.Grid)
local State = require(script.Parent.State)

local Music = {}
-- All uploaded by APM Music, Roblox's production music partner.
local TRACKS: { [string]: { id: number, volume: number } } = {
	home = { id = 1843403987, volume = 0.22 }, -- Happy Song
	pit = { id = 1843324953, volume = 0.2 }, -- Night Out
	chase = { id = 1843436418, volume = 0.34 }, -- Running
	event = { id = 1846368080, volume = 0.24 }, -- Stadium Rave
}

local function pick(): string
	local player = Players.LocalPlayer
	if player:GetAttribute("Carrying") or player:GetAttribute("DashPoint") then
		return "chase"
	elseif workspace:GetAttribute("Rush") or workspace:GetAttribute("Storm") then
		return "event"
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root and Grid.zoneAt(root.Position) > 0 then "pit" else "home"
end

function Music.start()
	local sounds: { [string]: Sound } = {}
	for name, track in TRACKS do
		local sound = Instance.new("Sound")
		sound.Name = "Music_" .. name
		sound.SoundId = `rbxassetid://{track.id}`
		sound.Looped = true
		sound.Volume = 0
		sound.Parent = SoundService
		sounds[name] = sound
	end
	task.spawn(function()
		local current = ""
		local since = 0
		while true do
			local want = if State.setting("music") then pick() else ""
			-- Home and pit music wait a moment, so hopping over the rim doesn't flip the song.
			since = if want ~= current then since + 0.5 else 0
			if want ~= current and (want == "chase" or want == "" or since > 1.5) then
				local old, new = sounds[current], sounds[want]
				if old then
					TweenService:Create(old, TweenInfo.new(0.9), { Volume = 0 }):Play()
					task.delay(1, function()
						if current ~= old.Name:sub(7) then
							old:Pause()
						end
					end)
				end
				current = want
				if new then
					new:Resume()
					if not new.IsPlaying then
						new:Play()
					end
					TweenService:Create(new, TweenInfo.new(0.9), { Volume = TRACKS[want].volume }):Play()
				end
			end
			task.wait(0.5)
		end
	end)
end

return Music
