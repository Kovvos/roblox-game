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
local MANY = { hit = 10, thud = 8, swing = 8, ko = 4, coin = 6, ping = 10 } -- heard many times a second
local GAP = 0.13 -- each effect is followed by a little silence, which lets its tail ring out
local pool, turn, test = {}, {}, nil

local function voices(name, id, region)
	local list = {}
	for i = 1, MANY[name] or VOICES do
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Parent = name, id, SoundService
		if region then
			sound.PlaybackRegionsEnabled = true
			sound.PlaybackRegion = NumberRange.new(region[1], region[2] + GAP)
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
		-- The punching sounds are files of their own, so nothing else can interrupt them.
		local solo = AudioIds["fx_" .. name]
		own[name], turn[name] = if solo then voices(name, `rbxassetid://{solo}`) else voices(name, `rbxassetid://{AudioIds.effects}`, region), 0
	end
	test = own.click[1]
end

function Sound.play(name: string, speed: number?, volume: number?)
	if State.setting("sound") then
		local list = own[name]
		if not list or not list[1].IsLoaded then
			list = pool[name] or pool[STANDIN[name] or ""]
		end
		if not list then
			return
		end
		-- The next voice that is not busy. Only when every one is does the oldest give way.
		turn[name] = turn[name] or 0
		local sound
		for i = 1, #list do
			local k = (turn[name] + i - 1) % #list + 1
			if not list[k].IsPlaying then
				sound, turn[name] = list[k], k
				break
			end
		end
		if not sound then
			turn[name] = turn[name] % #list + 1
			sound = list[turn[name]]
		end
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
