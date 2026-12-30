--!strict
-- Eggs by name, plus their rarity glow. An egg's pivot is its middle, and it is 3 studs tall.
local Config = require(script.Parent.Config)
local Eggs = require(script.Parent.Eggs)
local ModelLibrary = require(script.Parent.ModelLibrary)

local EggModel = {}
local GOLD = Color3.fromRGB(255, 205, 64)

function EggModel.build(id: string, golden: boolean?, scale: number?, welded: boolean?): Model
	return ModelLibrary.build("egg_" .. id, { golden = golden, scale = scale, welded = welded })
end

function EggModel.addAura(core: BasePart, id: string, golden: boolean?)
	local egg = Eggs.get(id)
	if egg.rarity < 3 and not golden then
		return
	end
	local color = if golden and egg.rarity < 3 then GOLD else Config.Rarities[egg.rarity].color
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Aura"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.8
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.32), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(0.9, 1.5)
	emitter.Rate = 1 + egg.rarity
	emitter.Speed = NumberRange.new(0.6, 1.6)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = core
	if egg.rarity >= 5 then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 8 + egg.rarity
		light.Brightness = 0.9
		light.Parent = core
	end
end

return EggModel
