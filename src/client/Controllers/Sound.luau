--!nonstrict
-- Short effects from the sounds that ship with Roblox, pitched and layered to suit each moment.
local SoundService = game:GetService("SoundService")
local State = require(script.Parent.State)
local Sound = {}
local FILES = {
	hit = "rbxasset://sounds/snap.mp3", thud = "rbxasset://sounds/collide.wav", ping = "rbxasset://sounds/electronicpingshort.wav", click = "rbxasset://sounds/clickfast.wav",
	swing = "rbxasset://sounds/swordslash.wav", win = "rbxasset://sounds/victory.wav", bass = "rbxasset://sounds/bass.wav", lunge = "rbxasset://sounds/swordlunge.wav",
}
local pool, turn = {}, {}
for name, id in FILES do
	pool[name], turn[name] = {}, 0
	for i = 1, 4 do
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Parent = name, id, SoundService
		pool[name][i] = sound
	end
end

function Sound.play(name: string, speed: number?, volume: number?)
	if State.setting("sound") then
		turn[name] = turn[name] % 4 + 1
		local sound = pool[name][turn[name]]
		sound.PlaybackSpeed, sound.Volume = speed or 1, volume or 0.4
		sound:Play()
	end
end
-- A glove landing. Power runs from 0 to 1.
function Sound.punch(power: number)
	Sound.play("hit", 0.62 - power * 0.18, 0.5 + power * 0.3)
	Sound.play("thud", 0.8 - power * 0.25, 0.55 + power * 0.35)
	if power > 0.5 then
		Sound.play("bass", 0.7, power * 0.6)
	end
end
function Sound.chime(steps: number, start: number?)
	task.spawn(function()
		for i = 0, steps - 1 do
			Sound.play("ping", (start or 0.9) * 2 ^ (({ 0, 4, 7, 12, 16, 19, 24, 28 })[i % 8 + 1] / 12), 0.35)
			task.wait(0.07)
		end
	end)
end

return Sound
