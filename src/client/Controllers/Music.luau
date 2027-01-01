--!nonstrict
-- Our own tracks (tools/sounds.py), faded to suit the moment.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local State = require(script.Parent.State)
local AudioIds = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").AudioIds)
local Music = { ducked = false }
-- spare: a licensed APM track from Roblox's library, for when ours hasn't been uploaded.
local TRACKS = {
	home = { file = "music_hub", volume = 0.34, spare = 1843403987 }, -- Snowy Meadow
	lane = { file = "music_punch", volume = 0.36, spare = 1843324953 }, -- Step In The Ring
	raid = { file = "music_boss", volume = 0.42, spare = 1843436418 }, -- Frostmaw
	event = { file = "music_punch", volume = 0.36, spare = 1846368080 },
}

local function pick(): string
	local player = Players.LocalPlayer
	if not State.setting("music") then
		return ""
	end
	return if player:GetAttribute("Raiding") then "raid" elseif workspace:GetAttribute("Event") then "event" elseif player:GetAttribute("Boxing") then "lane" else "home"
end

function Music.start()
	local sounds = {}
	for name, track in TRACKS do
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Looped, sound.Volume, sound.Parent = "Music_" .. name, `rbxassetid://{AudioIds[track.file] or track.spare}`, true, 0, SoundService
		sounds[name] = sound
		if AudioIds[track.file] then
			task.delay(10, function() -- Roblox won't play ours, so use the spare
				if not sound.IsLoaded then
					sound.SoundId = `rbxassetid://{track.spare}`
					if pick() == name then
						sound:Play()
					end
				end
			end)
		end
	end
	task.spawn(function()
		local current, ducked = "", false
		while true do
			local want = pick()
			if want ~= current or ducked ~= Music.ducked then
				ducked = Music.ducked
				local old, new = sounds[current], sounds[want]
				if old and old ~= new then
					TweenService:Create(old, TweenInfo.new(0.8), { Volume = 0 }):Play()
					task.delay(0.9, function()
						if sounds[current] ~= old then
							old:Pause()
						end
					end)
				end
				current = want
				if new then
					if not new.IsPlaying then
						new:Resume()
						if not new.IsPlaying then
							new:Play()
						end
					end
					TweenService:Create(new, TweenInfo.new(if ducked then 0.25 else 0.9), { Volume = TRACKS[want].volume * (if ducked then 0.25 else 1) }):Play()
				end
			end
			task.wait(0.25)
		end
	end)
end

return Music
