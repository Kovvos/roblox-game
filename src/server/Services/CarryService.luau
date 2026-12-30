--!strict
-- Eggs on a player's back: adding, showing, dropping, and dropping them off at home.
local Debris = game:GetService("Debris")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local EggModel = require(Shared.EggModel)
local Eggs = require(Shared.Eggs)
local Rules = require(Shared.Rules)
local BaseService = require(script.Parent.BaseService)
local DataService = require(script.Parent.DataService)
local MapBuilder = require(script.Parent.MapBuilder)
local NetServer = require(script.Parent.NetServer)
local Sessions = require(script.Parent.Sessions)

type Session = Sessions.Session
type Carried = Sessions.Carried

local CarryService = {}
-- Stealing and nests plug in here so services never require each other in a circle.
CarryService.onDelivered = {} :: { [string]: (Session, Carried) -> () }
CarryService.onLost = {} :: { [string]: (Session, Carried, string) -> () }

function CarryService.count(session: Session, kind: string): number
	local n = 0
	for _, item in session.carried do
		if item.kind == kind then
			n += 1
		end
	end
	return n
end

function CarryService.find(session: Session, kind: string): Carried?
	for _, item in session.carried do
		if item.kind == kind then
			return item
		end
	end
	return nil
end

function CarryService.applySpeed(session: Session)
	local character = session.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local speed = Rules.walkSpeed(session.data)
		if CarryService.find(session, "stolen") then
			speed *= Config.Carry.StolenSlow
		elseif CarryService.find(session, "royal") then
			speed *= Config.Carry.RoyalSlow
		end
		humanoid.WalkSpeed = speed
	end
end

local function redraw(session: Session)
	CarryService.applySpeed(session)
	local special = CarryService.find(session, "stolen") or CarryService.find(session, "royal")
	session.player:SetAttribute("Carrying", if special then special.kind else nil)
	session.player:SetAttribute("Bag", #session.carried)
	local character = session.player.Character
	local root = Sessions.root(session)
	if not character then
		return
	end
	local old = character:FindFirstChild("EggStack")
	if old then
		old:Destroy()
	end
	if not root or #session.carried == 0 then
		return
	end
	local stack = Instance.new("Folder")
	stack.Name = "EggStack"
	local onBack = 0
	for _, item in session.carried do
		local model: Model?
		local offset = CFrame.identity
		if item.kind ~= "dug" then
			model = EggModel.build(item.id, item.golden, 1.35, true)
			offset = CFrame.new(0, 5.1, 0)
		elseif onBack < 4 then
			model = EggModel.build(item.id, item.golden, 0.55, true)
			offset = CFrame.new(if onBack % 2 == 0 then -0.6 else 0.6, 0.1 + onBack // 2 * 1.35, 1.25)
			onBack += 1
		end
		local shell = model and model.PrimaryPart
		if model and shell then
			EggModel.addAura(model, item.golden)
			model:PivotTo(root.CFrame * offset)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = shell
			weld.Parent = shell
			model.Parent = stack
		end
	end
	stack.Parent = character
end
CarryService.redraw = redraw

function CarryService.add(session: Session, item: Carried): boolean
	if item.kind == "dug" and CarryService.count(session, "dug") >= Rules.capacity(session.data) then
		return false
	end
	table.insert(session.carried, item)
	session.dirty = true
	redraw(session)
	return true
end

function CarryService.remove(session: Session, item: Carried)
	local at = table.find(session.carried, item)
	if at then
		table.remove(session.carried, at)
		session.dirty = true
		redraw(session)
	end
end

-- Stolen and royal eggs are lost when their carrier is caught, dies or leaves.
function CarryService.loseSpecial(session: Session, reason: string)
	for i = #session.carried, 1, -1 do
		local item = session.carried[i]
		if item.kind ~= "dug" then
			CarryService.remove(session, item)
			local handler = CarryService.onLost[item.kind]
			if handler then
				handler(session, item, reason)
			end
		end
	end
end

-- A found egg that did not fit in the bag. Anyone with room can grab it.
function CarryService.dropInWorld(id: string, golden: boolean, position: Vector3)
	local egg = Eggs.get(id)
	local model = EggModel.build(id, golden, 1)
	model:PivotTo(CFrame.new(position + Vector3.new(0, 1.6, 0)))
	EggModel.addAura(model, golden)
	local shell = model.PrimaryPart :: BasePart
	BaseService.billboard(shell, 2.8, {
		{ text = egg.name, color = Color3.fromRGB(255, 246, 228), size = 1 },
		{ text = Config.Rarities[egg.rarity].name, color = Config.Rarities[egg.rarity].color, size = 1 },
	})
	local taken = false
	MapBuilder.prompt(shell, "PickUp", "Pick up", egg.name, 0.3).Triggered:Connect(function(player)
		local session = Sessions.get(player)
		if taken or not session then
			return
		end
		if CarryService.add(session, { kind = "dug", id = id, golden = golden }) then
			taken = true
			NetServer.sendAll("Fx", "pickup", player.UserId, position)
			model:Destroy()
		else
			NetServer.toast(player, "Bag full. Take your eggs home.", "warn")
		end
	end)
	model.Parent = workspace
	Debris:AddItem(model, Config.Carry.DropLife)
end

function CarryService.bankDug(session: Session): number
	local count, best, bestGolden = 0, nil :: string?, false
	for i = #session.carried, 1, -1 do
		local item = session.carried[i]
		if item.kind == "dug" then
			table.remove(session.carried, i)
			local _, isNew = DataService.grantEgg(session, item.id, item.golden)
			count += 1
			if isNew then
				NetServer.toast(session.player, `New in your Index: {Eggs.get(item.id).name}`, "good")
			end
			if not best or Eggs.get(item.id).rarity > Eggs.get(best).rarity then
				best, bestGolden = item.id, item.golden
			end
		end
	end
	if count > 0 then
		DataService.stat(session, "found", count)
		redraw(session)
		BaseService.refresh(session)
		NetServer.sendAll("Fx", "deposit", session.player.UserId, count, best, bestGolden)
	end
	return count
end

-- Called a few times a second for every player.
function CarryService.step(session: Session, position: Vector3)
	if #session.carried == 0 or not session.base or not BaseService.contains(session.base, position) then
		return
	end
	CarryService.bankDug(session)
	for i = #session.carried, 1, -1 do
		local item = session.carried[i]
		CarryService.remove(session, item)
		local handler = CarryService.onDelivered[item.kind]
		if handler then
			handler(session, item)
		end
	end
end

return CarryService
