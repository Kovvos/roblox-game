--!nonstrict
-- Background music from the licensed tracks in Roblox's audio library, faded to suit the moment.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local State = require(script.Parent.State)
local Music = { ducked = false }
-- All uploaded by APM Music, Roblox's production music partner.
local TRACKS = {
	home = { id = 1843403987, volume = 0.2 }, -- Happy Song
	lane = { id = 1843324953, volume = 0.2 }, -- Night Out
	raid = { id = 1843436418, volume = 0.32 }, -- Running
	event = { id = 1846368080, volume = 0.22 }, -- Stadium Rave
}

local function pick(): string
	local player = Players.LocalPlayer
	if not State.setting("music") then
		return ""
	end
	return if player:GetAttribute("Raiding") then "raid" elseif workspace:GetAttribute("Event") then "event" elseif player:GetAttribute("Boxing") or player:GetAttribute("Training") then "lane" else "home"
end

function Music.start()
	local sounds = {}
	for name, track in TRACKS do
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Looped, sound.Volume, sound.Parent = "Music_" .. name, `rbxassetid://{track.id}`, true, 0, SoundService
		sounds[name] = sound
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
