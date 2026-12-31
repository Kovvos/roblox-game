--!nonstrict
-- Robux purchases. Passes are checked with Roblox; products are only granted from a receipt.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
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

function StoreService.join(session)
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
	session.dirty = true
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
		local got = GRANTS[key](session)
		if not got then -- no room for crate animals yet; Roblox asks again later
			NetServer.toast(player, "Sell some animals to make room, then rejoin to get your crates.", "bad")
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		table.insert(receipts, info.PurchaseId)
		if #receipts > 60 then
			table.remove(receipts, 1)
		end
		session.dirty = true
		if not string.find(key, "crate") then
			NetServer.send(player, "Fx", "reward", "THANK YOU!", got)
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
				end
			end
		end
	end)
	NetServer.on("Prompt", { "string", "string" }, 1, 2, function(session, kind, key)
		if kind == "pass" and StoreIds.passes[key] and not session.data.passes[key] then
			MarketplaceService:PromptGamePassPurchase(session.player, StoreIds.passes[key])
		elseif kind == "product" and StoreIds.products[key] then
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
			MarketplaceService:PromptProductPurchase(session.player, StoreIds.products[key])
		end
	end)
end

return StoreService
