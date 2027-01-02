--!nonstrict
-- Light, sky and snowfall. Each zone has its own mood, and events and night change the hub.
local Lighting = game:GetService("Lighting")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local Art = require(game:GetService("ReplicatedStorage").Shared.Art)
local Kit = require(script.Parent.Parent.UI.Kit)
local State = require(script.Parent.State)
local Sky = {}
local rgb = Color3.fromRGB

local MOODS = {
	day = { sky = "day", clock = 14, ambient = rgb(166, 169, 174), outdoor = rgb(178, 181, 186), bright = 1.25, air = rgb(96, 160, 255), density = 0.1, tint = rgb(255, 255, 255), aurora = 0 },
	night = { sky = "night", clock = 14, ambient = rgb(146, 150, 182), outdoor = rgb(152, 157, 190), bright = 1, air = rgb(90, 50, 190), density = 0.12, tint = rgb(236, 238, 255), aurora = 0.75 },
	dark = { sky = "galaxy", clock = 14, ambient = rgb(44, 42, 62), outdoor = rgb(40, 38, 58), bright = 0.15, air = rgb(30, 14, 60), density = 0.24, tint = rgb(240, 236, 255), aurora = 0.4 },
	frost = { sky = "day", clock = 14, ambient = rgb(160, 168, 200), outdoor = rgb(168, 180, 212), bright = 1.15, air = rgb(150, 200, 255), density = 0.16, tint = rgb(236, 246, 255), aurora = 0.5 },
	ember = { sky = "night", clock = 14, ambient = rgb(186, 128, 116), outdoor = rgb(190, 126, 112), bright = 1.15, air = rgb(130, 30, 20), density = 0.2, tint = rgb(255, 232, 220), aurora = 0 },
	galaxy = { sky = "galaxy", clock = 14, ambient = rgb(162, 150, 194), outdoor = rgb(168, 154, 202), bright = 1.15, air = rgb(104, 34, 196), density = 0.16, tint = rgb(250, 244, 255), aurora = 1 },
}
local forced, ribbons, snow = nil, {}, nil
-- The everyday colours. Scenes may push them, but only for a while: whatever happens in a scene, they always come back.
local PLAIN = { Brightness = 0, Contrast = 0.06, Saturation = 0.1 }
local graded, release = false, 0

function Sky.force(name: string?)
	forced = name
	release = os.clock() + 40
end

-- A stronger look for a big moment. Nothing puts the everyday colours back.
function Sky.grade(look: { [string]: number }?, seconds: number?)
	graded, release = look ~= nil, os.clock() + 40
	Kit.tween(Lighting.Color, seconds or 0.3, look or PLAIN)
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
	return if workspace:GetAttribute("Closed") then "night" else "day"
end

-- Our own painted skies. Roblox's plain one stays until the pictures are uploaded.
local function paint(name: string)
	if Art[`sky_{name}1`] and Art[`sky_{name}_up`] then
		local box = Lighting.Sky
		box.CelestialBodiesShown = false
		for i, side in { "Bk", "Lf", "Ft", "Rt" } do
			box["Skybox" .. side] = Art[`sky_{name}{i}`] or Art[`sky_{name}1`]
		end
		box.SkyboxUp, box.SkyboxDn = Art[`sky_{name}_up`], Art[`sky_{name}_dn`]
	end
end

function Sky.start()
	aurora()
	snowfall()
	local last, shown = "", 0
	task.spawn(function()
		while true do
			if (forced or graded) and os.clock() > release then
				forced = nil
				Sky.grade(nil)
			end
			local name = pick()
			if name ~= last then
				last = name
				local mood = MOODS[name]
				local t = if name == "dark" then 0.25 elseif forced then 0.45 else 0.9
				paint(mood.sky)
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
