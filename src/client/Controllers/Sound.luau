--!nonstrict
-- Every effect is original (tools/sounds.py) and lives in one uploaded file. SoundMap says where each one starts.
-- Until that file has loaded, the closest sounds that ship with Roblox stand in.
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AudioIds = require(Shared.AudioIds)
local SoundMap = require(Shared.SoundMap)
local State = require(script.Parent.State)
local Sound = {}
local FILES = {
	hit = "snap.mp3", thud = "collide.wav", ping = "electronicpingshort.wav", click = "clickfast.wav",
	swing = "swordslash.wav", win = "victory.wav", bass = "bass.wav", lunge = "swordlunge.wav",
}
local STANDIN = { tick = "click", lock = "ping", ko = "thud", riser = "swing", crack = "hit", hatch = "win", coin = "ping", pop = "click", level = "win", error = "thud", bell = "ping", gate = "thud", roar = "bass", shine = "ping", night = "bass" }
local VOICES = 4
local pool, turn, test = {}, {}, nil

local function voices(name, id, region)
	local list = {}
	for i = 1, VOICES do
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Parent = name, id, SoundService
		if region then
			sound.PlaybackRegionsEnabled = true
			sound.PlaybackRegion = NumberRange.new(region[1], region[2])
		end
		list[i] = sound
	end
	return list
end
for name, file in FILES do
	pool[name], turn[name] = voices(name, "rbxasset://sounds/" .. file), 0
end
local own = {}
if AudioIds.effects then
	for name, region in SoundMap do
		own[name], turn[name] = voices(name, `rbxassetid://{AudioIds.effects}`, region), 0
	end
	test = own.hit[1]
end

function Sound.play(name: string, speed: number?, volume: number?)
	if State.setting("sound") then
		local ours = test ~= nil and test.IsLoaded
		local list = if ours then own[name] else pool[name] or pool[STANDIN[name] or ""]
		if not list then
			return
		end
		turn[name] = (turn[name] or 0) % VOICES + 1
		local sound = list[turn[name]]
		sound.PlaybackSpeed, sound.Volume = speed or 1, volume or 0.4
		sound:Play()
	end
end
-- A glove landing. Power runs from 0 to 1.
function Sound.punch(power: number)
	if power >= 0.95 then
		return Sound.play("ko", 0.96 + math.random() * 0.08, 0.95)
	end
	Sound.play("hit", 1.14 - power * 0.3 + math.random() * 0.08, 0.45 + power * 0.4)
	if power > 0.35 then
		Sound.play("thud", 1 - power * 0.25, 0.3 + power * 0.5)
	end
end
function Sound.chime(steps: number, start: number?)
	task.spawn(function()
		for i = 0, steps - 1 do
			Sound.play("ping", (start or 0.9) * 2 ^ (({ 0, 2, 4, 7, 9, 12, 14, 16 })[i % 8 + 1] / 12), 0.3)
			task.wait(0.06)
		end
	end)
end

return Sound
