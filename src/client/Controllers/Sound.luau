--!strict
-- Short effects from the sounds that ship with Roblox, pitched to suit each moment.
local SoundService = game:GetService("SoundService")
local State = require(script.Parent.State)

local Sound = {}
local FILES: { [string]: string } = {
	hit = "rbxasset://sounds/snap.mp3",
	thud = "rbxasset://sounds/collide.wav",
	ping = "rbxasset://sounds/electronicpingshort.wav",
	click = "rbxasset://sounds/clickfast.wav",
	swing = "rbxasset://sounds/swordslash.wav",
	win = "rbxasset://sounds/victory.wav",
	bass = "rbxasset://sounds/bass.wav",
}
local pool: { [string]: { Sound } } = {}
local turn: { [string]: number } = {}

for name, id in FILES do
	pool[name] = {}
	turn[name] = 0
	for i = 1, 4 do
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = id
		sound.Parent = SoundService
		pool[name][i] = sound
	end
end

function Sound.play(name: string, speed: number?, volume: number?)
	if not State.setting("sound") or not pool[name] then
		return
	end
	turn[name] = turn[name] % 4 + 1
	local sound = pool[name][turn[name]]
	sound.PlaybackSpeed = speed or 1
	sound.Volume = volume or 0.4
	sound:Play()
end

-- A rising run of notes. Rarer eggs get longer runs.
function Sound.chime(steps: number, start: number?)
	task.spawn(function()
		for i = 0, steps - 1 do
			Sound.play("ping", (start or 0.9) * 2 ^ (({ 0, 4, 7, 12, 16, 19, 24, 28 })[i % 8 + 1] / 12), 0.35)
			task.wait(0.075)
		end
	end)
end

return Sound
