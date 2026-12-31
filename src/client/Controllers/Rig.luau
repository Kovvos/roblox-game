--!nonstrict
-- Moves a pixel model's legs, wings, head and tail without any uploaded animations.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelLibrary = require(Shared.ModelLibrary)

export type Rig = {
	model: Model,
	parts: { BasePart },
	offsets: { CFrame },
	tags: { string },
	joints: { [string]: CFrame },
	goals: { CFrame },
}

local Rig = {}

function Rig.new(look: string, options: ModelLibrary.Options): Rig
	local model = ModelLibrary.build(look, options)
	local scale = model:GetAttribute("Scale") :: number
	local rig: Rig = { model = model, parts = {}, offsets = {}, tags = {}, joints = {}, goals = {} }
	for tag, at in ModelLibrary.joints(look) do
		rig.joints[tag] = CFrame.new(at[1] * scale, at[2] * scale, at[3] * scale)
	end
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(rig.parts, part)
			table.insert(rig.offsets, part.CFrame)
			table.insert(rig.tags, (ModelLibrary.split(part.Name)))
		end
	end
	return rig
end

-- mode: "idle", "run", "sleep" or "still". speed scales the steps.
function Rig.pose(rig: Rig, at: CFrame, mode: string, now: number, speed: number?)
	local t = now * (speed or 1)
	local turns: { [string]: CFrame } = {}
	if mode ~= "still" then
		local run = mode == "run"
		local step = if run then math.sin(t * 12) * 0.75 else 0
		local flap = if run then math.sin(t * 11) * 0.6 elseif mode == "sleep" then -0.35 else math.sin(t * 2.4) * 0.22
		turns.FL, turns.BR = CFrame.Angles(step, 0, 0), CFrame.Angles(step, 0, 0)
		turns.FR, turns.BL = CFrame.Angles(-step, 0, 0), CFrame.Angles(-step, 0, 0)
		turns.WL, turns.WR = CFrame.Angles(0, 0, -flap), CFrame.Angles(0, 0, flap)
		turns.H = if run then CFrame.Angles(math.sin(t * 12) * 0.1, 0, 0) elseif mode == "sleep" then CFrame.Angles(-0.25 + math.sin(t * 1.5) * 0.04, 0, 0) else CFrame.Angles(math.sin(t * 1.7) * 0.07, math.sin(t * 0.7) * 0.24, 0)
		turns.T = CFrame.Angles(0, math.sin(t * (if run then 10 else 3)) * (if mode == "sleep" then 0.05 else 0.28), 0)
	end
	-- Flames jump between two positions a few times a second, like pixel art.
	turns.A = CFrame.Angles(0, if math.floor(now * 7) % 2 == 0 then 0.05 else -0.05, 0) * CFrame.new(0, if math.floor(now * 5) % 2 == 0 then 0.1 else 0, 0)
	local whole: { [string]: CFrame } = {}
	for tag, turn in turns do
		local joint = rig.joints[tag] or CFrame.identity
		whole[tag] = at * joint * turn * joint:Inverse()
	end
	for i, offset in rig.offsets do
		rig.goals[i] = (whole[rig.tags[i]] or at) * offset
	end
	workspace:BulkMoveTo(rig.parts, rig.goals, Enum.BulkMoveMode.FireCFrameChanged)
end

return Rig
