--!strict
-- Stealing and defending. The egg stays in the owner's save until the thief gets it home.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Creatures = require(Shared.Creatures)
local Eggs = require(Shared.Eggs)
local Rules = require(Shared.Rules)
local BaseService = require(script.Parent.BaseService)
local CarryService = require(script.Parent.CarryService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.NetServer)
local Sessions = require(script.Parent.Sessions)

type Session = Sessions.Session
type Carried = Sessions.Carried
local StealService = {}

function StealService.nameOf(egg: Rules.OwnedEgg): string
	return if egg.a then Creatures.Names[egg.i] else Eggs.get(egg.i).name
end

local function reason(thief: Session, owner: Session, uid: string, held: number): string?
	local now = os.clock()
	local egg = DataService.findEgg(owner, uid)
	if not egg or not egg.s or owner.missing[uid] then
		return "That egg is gone."
	elseif egg.l then
		return "That egg is locked."
	elseif held < Config.Steal.Hold - 0.4 then
		return "Hold a little longer."
	elseif owner.shieldUntil > now then
		return "The shield is up. Come back later."
	elseif owner.protectedUntil > now then
		return "This base is protected right now."
	elseif thief.protectedUntil > now and thief.data.play < Config.Steal.NewPlayerSeconds then
		return "You can steal once your new player protection ends."
	elseif (thief.pairCooldown[owner.player.UserId] or 0) > now then
		return "You robbed this base already. Try another one."
	elseif CarryService.find(thief, "stolen") or CarryService.find(thief, "royal") then
		return "Your hands are full."
	end
	return nil
end

local function finish(thief: Session, item: Carried, ownerSession: Session?)
	if not ownerSession or not item.uid then
		return
	end
	local egg, at = DataService.findEgg(ownerSession, item.uid)
	ownerSession.missing[item.uid] = nil
	if not egg then
		return
	end
	table.remove(ownerSession.data.eggs, at)
	local won = DataService.grantEgg(thief, egg.i, egg.g == true)
	if won and egg.a then
		won.a, won.h = true, nil
		thief.data.pets[won.i] = (thief.data.pets[won.i] or 0) + 1
	end
	DataService.stat(thief, "stolen", 1)
	local now = os.clock()
	thief.pairCooldown[ownerSession.player.UserId] = now + Config.Steal.PairCooldown
	ownerSession.protectedUntil = math.max(ownerSession.protectedUntil, now + Config.Steal.RobbedProtection)
	ownerSession.dirty = true
	BaseService.refresh(ownerSession)
	BaseService.refresh(thief)
	DataService.saveSoon(ownerSession)
	DataService.saveSoon(thief)
	local name = StealService.nameOf(egg)
	NetServer.toast(thief.player, `You stole {ownerSession.player.DisplayName}'s {name}!`, "good")
	NetServer.toast(ownerSession.player, `{thief.player.DisplayName} got away with your {name}. Your base is now protected for 2 minutes.`, "bad")
	NetServer.sendAll("Fx", "stealDone", thief.player.UserId, ownerSession.player.UserId)
end

local function giveBack(thief: Session, item: Carried, why: string)
	local ownerPlayer = item.owner
	local owner = if ownerPlayer then Sessions.get(ownerPlayer) else nil
	thief.pairCooldown[if ownerPlayer then ownerPlayer.UserId else 0] = os.clock() + Config.Steal.PairCooldown / 5
	NetServer.toast(thief.player, `The egg went back home. {why}`, "bad")
	if owner and item.uid then
		owner.missing[item.uid] = nil
		owner.dirty = true
		BaseService.refresh(owner)
		NetServer.toast(owner.player, `Your {if item.hatched then Creatures.Names[item.id] else Eggs.get(item.id).name} is safe on its stand again.`, "good")
		NetServer.send(owner.player, "Fx", "stealSafe")
	end
end

function StealService.start()
	CarryService.onDelivered.stolen = function(thief: Session, item: Carried)
		local ownerPlayer: Player? = item.owner
		finish(thief, item, if ownerPlayer then Sessions.get(ownerPlayer) else nil)
	end
	CarryService.onLost.stolen = giveBack

	BaseService.onStealPrompt = function(player, ownerPlayer, uid, held)
		local thief, owner = Sessions.get(player), Sessions.get(ownerPlayer)
		if not thief or not owner or thief == owner then
			return
		end
		local root = Sessions.root(thief)
		local model = owner.base and owner.base.shown[uid]
		if not root or not model or (root.Position - model:GetPivot().Position).Magnitude > Config.Steal.Reach then
			return
		end
		local problem = reason(thief, owner, uid, held)
		if problem then
			NetServer.toast(player, problem, "warn")
			return
		end
		local egg = DataService.findEgg(owner, uid) :: Rules.OwnedEgg
		owner.missing[uid] = player
		owner.dirty = true
		-- Robbing someone ends your own protection, so nobody steals from behind a wall.
		thief.protectedUntil = 0
		CarryService.add(thief, { kind = "stolen", id = egg.i, golden = egg.g == true, uid = uid, hatched = egg.a == true, owner = ownerPlayer, expires = os.clock() + Config.Steal.Timeout })
		BaseService.refresh(owner)
		thief.dash = nil
		local name = StealService.nameOf(egg)
		NetServer.toast(player, `Run home with the {name}!`, "good")
		NetServer.send(ownerPlayer, "Fx", "stealAlert", player.UserId, name)
		NetServer.sendAll("Fx", "stealStart", player.UserId, ownerPlayer.UserId)
	end

	BaseService.onShieldPrompt = function(player, base)
		local session = Sessions.get(player)
		if session and session.base == base then
			StealService.raiseShield(session)
		end
	end
	NetServer.on("Shield", {}, 1, 2, StealService.raiseShield)

	-- The owner taps a thief with the shovel to get the egg back.
	NetServer.on("Bonk", {}, 3, 3, function(session)
		local root = Sessions.root(session)
		if not root then
			return
		end
		for uid, thiefPlayer in session.missing do
			local thief = Sessions.get(thiefPlayer)
			local thiefRoot = thief and Sessions.root(thief)
			if thief and thiefRoot and (thiefRoot.Position - root.Position).Magnitude <= Config.Steal.BonkReach then
				DataService.stat(session, "defended", 1)
				CarryService.loseSpecial(thief, `{session.player.DisplayName} bonked you.`)
				thief.exemptUntil = os.clock() + 2
				NetServer.sendAll("Fx", "bonk", session.player.UserId, thiefPlayer.UserId)
				return
			end
		end
	end)
end

function StealService.raiseShield(session: Session)
	local now = os.clock()
	if session.shieldUntil > now then
		return
	end
	if session.shieldReady > now then
		NetServer.toast(session.player, `Shield recharges in {math.ceil(session.shieldReady - now)}s.`, "warn")
		return
	end
	if not session.base then
		return
	end
	session.shieldUntil = now + Rules.shieldTime(session.data)
	session.shieldReady = session.shieldUntil + Config.Steal.ShieldCooldown
	session.dirty = true
	BaseService.setShield(session.base, true)
	NetServer.sendAll("Fx", "shield", session.player.UserId)
end

function StealService.step(session: Session)
	local now = os.clock()
	if session.shieldUntil > 0 and session.shieldUntil <= now then
		session.shieldUntil = 0
		session.dirty = true
		if session.base then
			BaseService.setShield(session.base, false)
		end
	end
	local item = CarryService.find(session, "stolen")
	if item and item.expires and now > item.expires then
		CarryService.loseSpecial(session, "You took too long.")
	end
end

-- Leaving is never a way out: a thief who quits returns the egg, an owner who quits loses it.
function StealService.leaving(session: Session)
	CarryService.loseSpecial(session, "")
	for uid, thiefPlayer in table.clone(session.missing) do
		local thief = Sessions.get(thiefPlayer)
		local item = thief and CarryService.find(thief, "stolen")
		if thief and item and item.uid == uid then
			CarryService.remove(thief, item)
			finish(thief, item, session)
		end
	end
end

return StealService
