--!nonstrict
-- Robux purchases. Passes are checked with Roblox; products are only granted from a receipt.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Rules = require(Shared.Rules)
local StoreIds = require(Shared.StoreIds)
local DataService = require(script.Parent.DataService)
local EventService = require(script.Parent.EventService)
local Grants = require(script.Parent.Grants)
local NetServer = require(script.Parent.NetServer)
local PlotService = require(script.Parent.PlotService)
local Sessions = require(script.Parent.Sessions)
local StoreService = {}

-- Paid items whose result is random. Hidden and refused where Roblox says they aren't allowed.
local function isRandom(key: string): boolean
	return string.sub(key, 1, 5) == "crate" or string.sub(key, 1, 5) == "lucky"
end

local function applyPass(session, key: string, bought: boolean)
	session.data.passes[key] = true
	DataService.refreshPasses(session)
	PlotService.refresh(session)
	if key == "vip" then
		session.player:SetAttribute("Vip", true)
	end
	if bought then
		for _, pass in Config.Passes do
			if pass.key == key then
				NetServer.send(session.player, "Fx", "upgrade", string.upper(pass.name))
			end
		end
	end
end

local GRANTS = {
	frostpack = function(session)
		session.data.bought.frostpack = true
		DataService.give(session, "z3r2", 2, 3)
		PlotService.refresh(session)
		return Grants.give(session, { cash = 60, power = 60, lucky = 3 })
	end,
	server = function(session)
		EventService.serverLuck(session.player.DisplayName)
		return "x2 luck for everyone!"
	end,
}
for _, pass in Config.Passes do -- a pass from a friend is kept in the save, since Roblox doesn't know about it
	GRANTS["gift_" .. pass.key] = function(session)
		session.data.gifted[pass.key] = true
		applyPass(session, pass.key, false)
		return string.upper(pass.name) .. " FOREVER"
	end
end
for _, product in Config.Products do
	local n = product.count
	if product.section == "Crate" then
		GRANTS[product.key] = function(session)
			return Grants.give(session, { crate = n })
		end
	elseif product.section == "Lucky" and product.key ~= "server" then
		GRANTS[product.key] = function(session)
			return Grants.give(session, { lucky = n })
		end
	elseif product.section == "Power" then
		GRANTS[product.key] = function(session)
			return Grants.give(session, { power = n * 60 })
		end
	elseif product.section == "Cash" then
		GRANTS[product.key] = function(session)
			return Grants.give(session, { cash = n * 60 })
		end
	end
end

-- Supporter goal -----------------------------------------------------------
local function supporterReward(session, tier)
	return Grants.give(session, if session.restricted then tier.plain else tier.reward)
end
-- A new week starts at zero. Anything earned last week and never collected is handed over first.
local function week(session)
	local mine, id = session.data.week, Rules.week(os.time())
	if mine.id ~= id then
		for i, tier in Config.Supporter do
			if mine.spent >= tier.need and not mine.claimed[tostring(i)] then
				if not supporterReward(session, tier) then
					Grants.give(session, tier.plain)
				end
				NetServer.toast(session.player, "You got last week's supporter reward!", "good")
			end
		end
		mine.id, mine.spent, mine.claimed = id, 0, {}
		session.dirty = true
	end
	return mine
end
local function spent(session, robux: number)
	if robux > 0 then
		local mine = week(session)
		mine.spent += robux
		session.dirty = true
	end
end

-- Gifts --------------------------------------------------------------------
-- Opens whatever friends have sent. A gift that doesn't fit yet stays here and is tried again.
local function unwrap(session)
	local inbox, known = session.data.inbox, session.data.receipts
	for i = #inbox, 1, -1 do
		local gift = inbox[i]
		local old = table.find(known, "g" .. gift.id) ~= nil
		local got = old or not GRANTS[gift.key] or GRANTS[gift.key](session)
		if got then
			table.remove(inbox, i)
			session.dirty = true
			if not old and GRANTS[gift.key] then
				table.insert(known, "g" .. gift.id)
				if #known > 60 then
					table.remove(known, 1)
				end
				NetServer.send(session.player, "Fx", "reward", `GIFT FROM {string.upper(gift.from)}!`, got)
			end
		elseif os.clock() > (session.nagged or 0) then
			session.nagged = os.clock() + 60
			NetServer.toast(session.player, `{gift.from} sent you eggs! Sell some animals to make room.`, "info")
		end
	end
end
-- Puts a paid gift in the other player's save. False means try again later.
local function deliver(from, to: number, key: string, id: string): boolean
	local gift = { id = id, key = key, from = from.player.DisplayName }
	local friend = Players:GetPlayerByUserId(to)
	local session = friend and Sessions.get(friend)
	if not session then
		return DataService.post(to, gift)
	end
	table.insert(session.data.inbox, gift)
	unwrap(session)
	task.spawn(function()
		session.profile:Save()
	end)
	return true
end

function StoreService.join(session)
	for key in session.data.gifted do
		applyPass(session, key, false)
	end
	session.profile:MessageHandler(function(message, processed)
		local gift = type(message) == "table" and message.gift
		if gift and type(gift.key) == "string" and type(gift.id) == "string" then
			table.insert(session.data.inbox, gift)
			if session.opened then
				unwrap(session)
			end
		end
		processed()
	end)
	for _, pass in Config.Passes do
		local id = StoreIds.passes[pass.key]
		if id then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(session.player.UserId, id)
			end)
			if ok and owns then
				applyPass(session, pass.key, false)
			end
		end
	end
	local ok, policy = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(session.player)
	end)
	session.restricted = not ok or policy.ArePaidRandomItemsRestricted == true
	week(session)
	session.dirty = true
	-- Anything that arrived while this player was away is opened once they are in.
	task.delay(12, function()
		session.opened = true
		while session.profile:IsActive() do
			unwrap(session)
			week(session)
			task.wait(20)
		end
	end)
end

-- Grants once, remembers the receipt, and only tells Roblox it's done when that is saved.
function StoreService.receipt(info): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local session = player and Sessions.get(player)
	local key = nil
	for name, id in StoreIds.products do
		if id == info.ProductId then
			key = name
		end
	end
	if not session or not key or not GRANTS[key] then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile, receipts = session.profile, session.data.receipts
	if not table.find(receipts, info.PurchaseId) then
		local sending, got = session.data.gifting[key], nil
		if sending then
			if not deliver(session, sending.to, key, info.PurchaseId) then
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end
			session.data.gifting[key] = nil
			got = `{sending.name} will love it!`
		else
			got = GRANTS[key](session)
		end
		spent(session, if got then info.CurrencySpent or 0 else 0)
		if not got then -- no room for crate animals yet; Roblox asks again later
			NetServer.toast(player, "Sell some animals to make room, then rejoin to get your eggs.", "bad")
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		table.insert(receipts, info.PurchaseId)
		if #receipts > 60 then
			table.remove(receipts, 1)
		end
		session.dirty = true
		if sending or not string.find(key, "crate") then
			NetServer.send(player, "Fx", "reward", if sending then "GIFT SENT!" else "THANK YOU!", got)
		end
	end
	local function saved(): boolean
		local last = profile.LastSavedData
		return last ~= nil and last.receipts ~= nil and table.find(last.receipts, info.PurchaseId) ~= nil
	end
	while profile:IsActive() and not saved() do
		local before = profile.LastSavedData
		profile:Save()
		if profile.LastSavedData == before then
			profile.OnAfterSave:Wait()
		end
		if not saved() then
			task.wait(10)
		end
	end
	return if saved() then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

function StoreService.start()
	MarketplaceService.ProcessReceipt = StoreService.receipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
		local session = Sessions.get(player)
		if bought and session then
			for key, passId in StoreIds.passes do
				if passId == id and not session.data.passes[key] then
					applyPass(session, key, true)
					-- The message comes from the player's own device, so Roblox is asked as well. A pass that was never paid for is taken back.
					task.spawn(function()
						for _ = 1, 20 do
							local ok, owns = pcall(function()
								return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
							end)
							if ok and owns then
								return spent(session, StoreIds.prices.passes[key] or 0)
							end
							task.wait(12)
							if not session.profile:IsActive() then
								return
							end
						end
						if not session.data.gifted[key] then
							session.data.passes[key] = nil
							DataService.refreshPasses(session)
							PlotService.refresh(session)
						end
					end)
				end
			end
		end
	end)
	-- Closing the window without paying forgets who the gift was for.
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, id, bought)
		local player = Players:GetPlayerByUserId(userId)
		local session = player and Sessions.get(player)
		if session and not bought then
			for key, productId in StoreIds.products do
				if productId == id then
					session.data.gifting[key] = nil
				end
			end
		end
	end)
	NetServer.on("Gift", { "string", "string", "number" }, 1, 2, function(session, kind, name, to)
		local friend = Players:GetPlayerByUserId(to)
		local other = friend and Sessions.get(friend)
		local key = if kind == "pass" then "gift_" .. name else name
		if not other or other == session then
			return NetServer.toast(session.player, "That player just left", "bad")
		elseif not StoreIds.products[key] or not GRANTS[key] or key == "server" then
			return NetServer.toast(session.player, "That can't be sent as a gift", "bad")
		elseif isRandom(key) and (session.restricted or other.restricted) then
			return NetServer.toast(session.player, "Eggs and lucky punches can't be sent to this player", "bad")
		elseif (kind == "pass" and other.data.passes[name]) or (key == "frostpack" and other.data.bought.frostpack) then
			return NetServer.toast(session.player, `{friend.DisplayName} already has that one`, "bad")
		end
		session.data.gifting[key] = { to = to, name = friend.DisplayName }
		MarketplaceService:PromptProductPurchase(session.player, StoreIds.products[key])
	end)
	NetServer.on("Supporter", { "number" }, 2, 3, function(session, index)
		local mine, tier = week(session), Config.Supporter[index]
		if not tier or mine.spent < tier.need or mine.claimed[tostring(index)] then
			return
		end
		local got = supporterReward(session, tier)
		if not got then
			return NetServer.toast(session.player, "Sell some animals first to make room", "bad")
		end
		mine.claimed[tostring(index)] = true
		session.dirty = true
		NetServer.send(session.player, "Fx", "reward", "THANK YOU!", got)
	end)
	NetServer.on("Prompt", { "string", "string" }, 1, 2, function(session, kind, key)
		if kind == "pass" and StoreIds.passes[key] and not session.data.passes[key] then
			MarketplaceService:PromptGamePassPurchase(session.player, StoreIds.passes[key])
		elseif kind == "product" and StoreIds.products[key] and string.sub(key, 1, 5) ~= "gift_" then
			if isRandom(key) and session.restricted then
				return
			elseif key == "frostpack" and session.data.bought.frostpack then
				return
			end
			for _, product in Config.Products do
				if product.key == key and product.section == "Crate" and DataService.full(session, product.count) then
					return NetServer.toast(session.player, "Sell some animals first to make room", "bad")
				end
			end
			session.data.gifting[key] = nil -- this one is for yourself
			MarketplaceService:PromptProductPurchase(session.player, StoreIds.products[key])
		end
	end)
end

return StoreService
