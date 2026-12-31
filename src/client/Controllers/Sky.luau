--!nonstrict
-- Light, sky and snowfall. Each zone has its own mood, and events and night change the hub.
local Lighting = game:GetService("Lighting")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local Kit = require(script.Parent.Parent.UI.Kit)
local State = require(script.Parent.State)
local Sky = {}
local rgb = Color3.fromRGB

local MOODS = {
	day = { clock = 14, ambient = rgb(128, 128, 148), outdoor = rgb(153, 158, 178), bright = 2.6, air = rgb(194, 224, 255), density = 0.2, tint = rgb(255, 255, 255), aurora = 0 },
	night = { clock = 0, ambient = rgb(112, 112, 160), outdoor = rgb(128, 130, 190), bright = 1.7, air = rgb(40, 50, 140), density = 0.24, tint = rgb(236, 238, 255), aurora = 0.75 },
	frost = { clock = 6.4, ambient = rgb(130, 146, 190), outdoor = rgb(150, 172, 216), bright = 2.2, air = rgb(176, 216, 255), density = 0.3, tint = rgb(236, 246, 255), aurora = 0.5 },
	ember = { clock = 0, ambient = rgb(112, 66, 60), outdoor = rgb(116, 60, 52), bright = 1.2, air = rgb(130, 30, 20), density = 0.36, tint = rgb(255, 232, 220), aurora = 0 },
	galaxy = { clock = 0, ambient = rgb(120, 92, 180), outdoor = rgb(130, 92, 196), bright = 1.5, air = rgb(104, 34, 196), density = 0.3, tint = rgb(246, 232, 255), aurora = 1 },
}
local forced, ribbons, snow = nil, {}, nil

function Sky.force(name: string?)
	forced = name
end

local function aurora()
	local colors = { { rgb(60, 255, 170), rgb(60, 180, 255) }, { rgb(190, 90, 255), rgb(255, 90, 210) }, { rgb(70, 230, 255), rgb(120, 110, 255) } }
	local anchor = Instance.new("Part")
	anchor.Name, anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.Transparency, anchor.Size = "Aurora", true, false, false, 1, Vector3.one
	anchor.Parent = workspace
	for i = 1, 9 do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		local z = 180 - i * 125
		a.Position, b.Position = Vector3.new(-330, 190 + i % 3 * 34, z), Vector3.new(330, 210 + i % 2 * 40, z - 110)
		a.Orientation, b.Orientation = Vector3.new(0, 60, 0), Vector3.new(0, -50, 0)
		a.Parent, b.Parent = anchor, anchor
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a, b
		beam.CurveSize0, beam.CurveSize1 = 160, -160
		beam.Width0, beam.Width1 = 60, 84
		beam.Segments, beam.LightEmission, beam.LightInfluence, beam.FaceCamera = 24, 1, 0, true
		local pair = colors[i % 3 + 1]
		beam.Color = ColorSequence.new(pair[1], pair[2])
		beam.Transparency = NumberSequence.new(1)
		beam.Enabled = false
		beam.Parent = anchor
		ribbons[i] = beam
	end
end

local function snowfall()
	local cloud = Instance.new("Part")
	cloud.Name, cloud.Anchored, cloud.CanCollide, cloud.CanQuery, cloud.CanTouch, cloud.Transparency, cloud.Size = "Snowfall", true, false, false, false, 1, Vector3.new(90, 1, 90)
	snow = Instance.new("ParticleEmitter")
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Rate, snow.Lifetime, snow.Speed = 60, NumberRange.new(5, 7), NumberRange.new(7, 12)
	snow.SpreadAngle = Vector2.new(24, 24)
	snow.Size = NumberSequence.new(0.42)
	snow.Color = ColorSequence.new(rgb(255, 255, 255))
	snow.LightEmission, snow.LightInfluence = 0.4, 0.3
	snow.Rotation, snow.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-60, 60)
	snow.Parent = cloud
	cloud.Parent = workspace
	game:GetService("RunService").Heartbeat:Connect(function()
		local at = workspace.CurrentCamera.CFrame
		cloud.CFrame = CFrame.new(at.Position + at.LookVector * Vector3.new(24, 0, 24) + Vector3.new(0, 34, 0))
	end)
end

local function pick(): string
	if forced then
		return forced
	end
	local event = workspace:GetAttribute("Event")
	local z = workspace.CurrentCamera.CFrame.Position.Z
	if event == "galaxy" then
		return "galaxy"
	elseif event == "blizzard" then
		return "frost"
	elseif z < -10 and math.abs(workspace.CurrentCamera.CFrame.Position.X) < 200 then
		return Config.Zones[math.clamp(math.floor(-z / Config.Lane.ZoneLength) + 1, 1, #Config.Zones)].sky
	end
	-- The hub swings between day and a starry night every four minutes.
	return if workspace:GetServerTimeNow() % 480 < 240 then "day" else "night"
end

function Sky.start()
	aurora()
	snowfall()
	local last, shown = "", 0
	State.onChange(function(data)
		Lighting.GlobalShadows = not data.settings.fast
	end)
	task.spawn(function()
		while true do
			local name = pick()
			if name ~= last then
				last = name
				local mood = MOODS[name]
				local t = 0.9
				Kit.tween(Lighting, t, { ClockTime = mood.clock, Ambient = mood.ambient, OutdoorAmbient = mood.outdoor, Brightness = mood.bright })
				Kit.tween(Lighting.Atmosphere, t, { Color = mood.air, Decay = mood.air, Density = mood.density })
				Kit.tween(Lighting.Color, t, { TintColor = mood.tint })
			end
			shown += (MOODS[name].aurora - shown) * 0.2
			for i, beam in ribbons do
				beam.Enabled = shown > 0.04 and (i % 3 == 1 or not State.setting("fast"))
				local mid = 1 - shown * (0.5 + 0.22 * math.sin(os.clock() * 0.7 + i))
				beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, math.clamp(mid, 0, 1)), NumberSequenceKeypoint.new(1, 1) })
				beam.CurveSize0 = 160 + math.sin(os.clock() * 0.3 + i) * 60
			end
			snow.Rate = (if workspace:GetAttribute("Event") == "blizzard" then 190 elseif name == "ember" then 0 else 60) * (if State.setting("reduced") or State.setting("fast") then 0.3 elseif Kit.compact then 0.6 else 1)
			task.wait(0.1)
		end
	end)
end

return Sky
