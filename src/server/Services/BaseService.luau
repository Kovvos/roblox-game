--!strict
-- Eight player bases: building them, assigning them, and showing each owner's eggs.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Creatures = require(Shared.Creatures)
local EggModel = require(Shared.EggModel)
local Eggs = require(Shared.Eggs)
local Format = require(Shared.Format)
local Rules = require(Shared.Rules)
local MapBuilder = require(script.Parent.MapBuilder)
local Sessions = require(script.Parent.Sessions)
local Showcase = require(script.Parent.Showcase)

export type Base = {
	id: number,
	cf: CFrame,
	model: Model,
	owner: Player?,
	name: TextLabel,
	info: TextLabel,
	stands: { BasePart },
	shown: { [string]: Part },
	shield: Folder,
	mill: Model?,
	millTier: number,
}

local BaseService = {}
BaseService.onStealPrompt = nil :: ((Player, Player, string, number) -> ())?
BaseService.onShieldPrompt = nil :: ((Player, Base) -> ())?
BaseService.onTrainPrompt = nil :: ((Player, Base) -> ())?

local rgb = Color3.fromRGB
local INK, CREAM = rgb(48, 38, 44), rgb(255, 246, 228)
local COLORS = { rgb(255, 104, 96), rgb(255, 164, 62), rgb(250, 212, 70), rgb(112, 206, 96), rgb(72, 206, 196), rgb(84, 156, 246), rgb(158, 112, 246), rgb(248, 120, 190) }
local WIDTH, DEPTH = 64, 52
local bases: { Base } = {}

local function billboard(parent: BasePart, height: number, lines: { { text: string, color: Color3, size: number } })
	local gui = Instance.new("BillboardGui")
	gui.Name = "Tag"
	gui.Size = UDim2.fromScale(7, 0.95 * #lines)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 55
	gui.LightInfluence = 0
	gui.Parent = parent
	for i, line in lines do
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1 / #lines)
		label.Position = UDim2.fromScale(0, (i - 1) / #lines)
		label.Name = if line.size == 2 then "Timer" else "Line"
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.Text = line.text
		label.TextColor3 = line.color
		label.TextScaled = true
		label.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Color = INK
		stroke.Thickness = 2
		stroke.Parent = label
	end
end
BaseService.billboard = billboard

local function buildBase(id: number, cf: CFrame, parent: Instance): Base
	local color = COLORS[id]
	local model = Instance.new("Model")
	model.Name = `Base{id}`
	local part = MapBuilder.part

	part(model, "Floor", Vector3.new(WIDTH, 1, DEPTH), cf * CFrame.new(0, 0, 0), color:Lerp(CREAM, 0.68))
	part(model, "Walk", Vector3.new(12, 1.1, 20), cf * CFrame.new(0, 0, -16), rgb(246, 220, 164))
	-- Path from the gate to the ring road.
	part(model, "Lane", Vector3.new(12, 0.3, 16), cf * CFrame.new(0, 0.05, -34), rgb(246, 220, 164), { CanCollide = false })

	local function fence(x: number, z: number, length: number, along: boolean)
		local size = if along then Vector3.new(length, 0.7, 0.7) else Vector3.new(0.7, 0.7, length)
		for _, y in { 1.6, 3.2 } do
			part(model, "Rail", size, cf * CFrame.new(x, y, z), CREAM)
		end
		local count = math.floor(length / 8)
		for i = 0, count do
			local offset = -length / 2 + length * i / count
			local at = if along then CFrame.new(x + offset, 2.4, z) else CFrame.new(x, 2.4, z + offset)
			part(model, "Post", Vector3.new(1.3, 4.4, 1.3), cf * at, color)
			part(model, "PostCap", Vector3.new(1.7, 0.5, 1.7), cf * at * CFrame.new(0, 2.4, 0), CREAM)
		end
	end
	fence(0, DEPTH / 2 - 0.6, WIDTH - 1, true)
	fence(-WIDTH / 2 + 0.6, 0, DEPTH - 1, false)
	fence(WIDTH / 2 - 0.6, 0, DEPTH - 1, false)
	fence(-20, -DEPTH / 2 + 0.6, 24, true)
	fence(20, -DEPTH / 2 + 0.6, 24, true)

	for side = -1, 1, 2 do
		part(model, "GatePost", Vector3.new(2.2, 14, 2.2), cf * CFrame.new(side * 8.4, 7, -DEPTH / 2 + 0.6), color:Lerp(INK, 0.2))
	end
	local sign = part(model, "Sign", Vector3.new(24, 5.4, 1.4), cf * CFrame.new(0, 15.6, -DEPTH / 2 + 0.6), color)
	part(model, "SignTrim", Vector3.new(25.2, 6.6, 0.9), cf * CFrame.new(0, 15.6, -DEPTH / 2 + 1), INK)
	local info = part(model, "SignInfo", Vector3.new(16, 2.4, 1.2), cf * CFrame.new(0, 11.6, -DEPTH / 2 + 0.5), INK)

	local stands: { BasePart } = {}
	for row = 0, 2 do
		part(model, "Riser", Vector3.new(58, 1 + row * 1.8, 6.6), cf * CFrame.new(0, (1 + row * 1.8) / 2, 4 + row * 7.2), color:Lerp(CREAM, 0.45 - row * 0.1))
		for col = 0, 7 do
			local n = row * 8 + col + 1
			local stand = part(model, `Stand{n}`, Vector3.new(4.2, 0.7, 4.2), cf * CFrame.new(-24.5 + col * 7, 1.35 + row * 1.8, 4 + row * 7.2), INK)
			stands[n] = stand
		end
	end

	-- Deposit ring just inside the gate, shield lever beside it.
	local pad = part(model, "DropPad", Vector3.new(13, 0.4, 9), cf * CFrame.new(0, 0.72, -12), rgb(120, 226, 128), { Material = Enum.Material.Neon, CanCollide = false })
	pad.Transparency = 0.15
	MapBuilder.sign(pad, "DROP EGGS", CREAM, Enum.NormalId.Top)
	part(model, "LeverBase", Vector3.new(4, 3, 4), cf * CFrame.new(17, 1.8, -14), INK)
	local lever = part(model, "Lever", Vector3.new(0.9, 4, 0.9), cf * CFrame.new(17, 5, -14) * CFrame.Angles(0, 0, -0.5), rgb(84, 190, 255), { Material = Enum.Material.Neon })
	local leverPrompt = MapBuilder.prompt(lever, "ShieldPrompt", "Raise shield", "Base Shield")

	local shield = Instance.new("Folder")
	shield.Name = "Shield"
	shield.Parent = model
	for _, wall in {
		{ Vector3.new(WIDTH, 18, 0.6), CFrame.new(0, 9, -DEPTH / 2) }, { Vector3.new(WIDTH, 18, 0.6), CFrame.new(0, 9, DEPTH / 2) },
		{ Vector3.new(0.6, 18, DEPTH), CFrame.new(-WIDTH / 2, 9, 0) }, { Vector3.new(0.6, 18, DEPTH), CFrame.new(WIDTH / 2, 9, 0) },
		{ Vector3.new(WIDTH, 0.6, DEPTH), CFrame.new(0, 18, 0) },
	} do
		part(shield, "Wall", wall[1] :: any, cf * (wall[2] :: any), rgb(110, 206, 255), { Material = Enum.Material.ForceField, Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
	end
	model.Parent = parent

	local base: Base = {
		id = id, cf = cf, model = model, owner = nil,
		name = MapBuilder.sign(sign, "FREE BASE"), info = MapBuilder.sign(info, "", rgb(140, 240, 130)),
		stands = stands, shown = {}, shield = shield, mill = nil, millTier = 0,
	}
	leverPrompt.Triggered:Connect(function(player)
		if BaseService.onShieldPrompt then
			BaseService.onShieldPrompt(player, base)
		end
	end)
	return base
end

function BaseService.build(map: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "Bases"
	folder.Parent = map
	for side = 0, 3 do
		for half = 0, 1 do
			local cf = CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(if half == 0 then -48 else 48, 0, 208)
			table.insert(bases, buildBase(#bases + 1, cf, folder))
		end
	end
	for _, base in bases do
		BaseService.refreshStands(base, 0)
		BaseService.drawMill(base, 1)
	end
end

function BaseService.contains(base: Base, position: Vector3): boolean
	local at = base.cf:PointToObjectSpace(position)
	return math.abs(at.X) < WIDTH / 2 and math.abs(at.Z) < DEPTH / 2 and at.Y > -4 and at.Y < 24
end

-- The spot on the belt where the runner's feet go, facing the pit.
function BaseService.beltCFrame(base: Base): CFrame
	return base.cf * CFrame.new(-20, 1.9, -12)
end

function BaseService.drawMill(base: Base, tier: number)
	if base.millTier == tier then
		return
	end
	if base.mill then
		base.mill:Destroy()
	end
	base.millTier = tier
	local model = MapBuilder.treadmill(tier)
	model:PivotTo(base.cf * CFrame.new(-20, 0.5, -12))
	local prompt = MapBuilder.prompt(model.PrimaryPart :: BasePart, "TrainPrompt", "Train", Config.Treadmills[tier].name)
	prompt.Triggered:Connect(function(player)
		if BaseService.onTrainPrompt then
			BaseService.onTrainPrompt(player, base)
		end
	end)
	model.Parent = base.model
	base.mill = model
end

function BaseService.spawnCFrame(base: Base): CFrame
	return base.cf * CFrame.new(0, 4.5, -5)
end

function BaseService.assign(session: Sessions.Session): boolean
	for _, base in bases do
		if not base.owner then
			base.owner = session.player
			session.base = base
			session.player:SetAttribute("Base", base.id)
			base.model:SetAttribute("Owner", session.player.UserId)
			BaseService.refresh(session)
			return true
		end
	end
	return false
end

function BaseService.release(session: Sessions.Session)
	local base = session.base :: Base?
	if not base then
		return
	end
	base.owner = nil
	base.model:SetAttribute("Owner", nil)
	for uid, model in base.shown do
		model:Destroy()
		base.shown[uid] = nil
	end
	base.name.Text = "FREE BASE"
	base.info.Text = ""
	BaseService.setShield(base, false)
	BaseService.refreshStands(base, 0)
	BaseService.drawMill(base, 1)
end

function BaseService.refreshStands(base: Base, open: number)
	for n, stand in base.stands do
		stand.Transparency = if n <= open then 0 else 0.75
		stand.Color = if n <= open then rgb(255, 214, 96) else INK
	end
end

function BaseService.setShield(base: Base, on: boolean)
	for _, wall in base.shield:GetChildren() do
		(wall :: BasePart).Transparency = if on then 0 else 1
	end
	base.model:SetAttribute("Shield", on)
end

function BaseService.updateSign(session: Sessions.Session)
	local base = session.base :: Base
	base.name.Text = string.upper(`{session.player.DisplayName}'s Base`)
	base.info.Text = `{Format.cash(Rules.income(session.data))}/s`
end

-- Makes the stands match the save. Only touches eggs that changed.
function BaseService.refresh(session: Sessions.Session)
	local base = session.base :: Base?
	if not base then
		return
	end
	local want: { [string]: Rules.OwnedEgg } = {}
	for _, egg in session.data.eggs do
		if egg.s and not session.missing[egg.u] then
			want[egg.u] = egg
		end
	end
	for uid, model in base.shown do
		local egg = want[uid]
		if not egg or model:GetAttribute("Stand") ~= egg.s or model:GetAttribute("Locked") ~= (egg.l == true) or model:GetAttribute("Hatched") ~= (egg.a == true) then
			model:Destroy()
			base.shown[uid] = nil
		end
	end
	for uid, owned in want do
		local stand = base.stands[owned.s :: number]
		if not base.shown[uid] and stand then
			local egg = Eggs.get(owned.i)
			local name = if owned.a then Creatures.Names[owned.i] else egg.name
			local rest = stand.CFrame * CFrame.new(0, 0.35, 0)
			local model = Showcase.place(if owned.a then owned.i else "egg_" .. owned.i, rest, if owned.a then Vector3.new(6.2, 5.6, 6.8) else Vector3.new(4.4, 4.2, 4.4), owned.g)
			EggModel.addAura(model, owned.i, owned.g)
			model:SetAttribute("Stand", owned.s)
			model:SetAttribute("Locked", owned.l == true)
			model:SetAttribute("Hatched", owned.a == true)
			model:SetAttribute("HatchAt", owned.h)
			local shell = model
			local lines = {
				{ text = (if owned.g then "Golden " else "") .. name, color = CREAM, size = 1 },
				{ text = Config.Rarities[egg.rarity].name .. (if owned.l then "  [Locked]" else ""), color = Config.Rarities[egg.rarity].color, size = 1 },
				{ text = `{Format.cash(Rules.ownedIncome(owned) * Rules.multiplier(session.data))}/s`, color = rgb(140, 240, 130), size = 1 },
			}
			if not owned.a then
				table.insert(lines, { text = "", color = rgb(255, 214, 96), size = 2 })
			end
			billboard(shell, 4.2, lines)
			if not owned.l then
				local prompt = MapBuilder.prompt(shell, "StealPrompt", "Steal", name, Config.Steal.Hold)
				prompt.MaxActivationDistance = 9
				prompt:SetAttribute("OwnerId", session.player.UserId)
				local started: { [Player]: number } = {}
				prompt.PromptButtonHoldBegan:Connect(function(player)
					started[player] = os.clock()
				end)
				prompt.Triggered:Connect(function(player)
					local held = os.clock() - (started[player] or os.clock())
					started[player] = nil
					if BaseService.onStealPrompt then
						BaseService.onStealPrompt(player, session.player, uid, held)
					end
				end)
			end
			model.Parent = base.model
			base.shown[uid] = model
		end
	end
	BaseService.refreshStands(base, Rules.stands(session.data))
	BaseService.drawMill(base, session.data.mill)
	BaseService.updateSign(session)
end

return BaseService
