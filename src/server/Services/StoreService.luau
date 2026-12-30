--!strict
-- Robux purchases. Passes are checked with Roblox; products are only granted from a receipt.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local StoreIds = require(Shared.StoreIds) :: { passes: { [string]: number }, products: { [string]: number } }
local BaseService = require(script.Parent.BaseService)
local CarryService = require(script.Parent.CarryService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.NetServer)
local Sessions = require(script.Parent.Sessions)
local StealService = require(script.Parent.StealService)

type Session = Sessions.Session
local StoreService = {}

local function applyPass(session: Session, key: string, bought: boolean)
	session.data.passes[key] = true
	session.dirty = true
	CarryService.applySpeed(session)
	if session.base then
		BaseService.updateSign(session)
	end
	if key == "vip" then
		session.player:SetAttribute("Vip", true)
	end
	if bought then
		for _, pass in Config.Passes do
			if pass.key == key then
				NetServer.sendAll("Fx", "bought", session.player.UserId, pass.name)
			end
		end
	end
end

local GRANTS: { [string]: (Session) -> () } = {
	hatchAll = function(session)
		StoreService.hatch(session, true)
	end,
	train30 = function(session)
		session.data.boosts.train = math.max(os.time(), session.data.boosts.train or 0) + 1800
	end,
	shield = function(session)
		session.shieldReady, session.shieldUntil = 0, 0
		StealService.raiseShield(session)
	end,
}

-- Hatches what is ready and tells everyone about it.
function StoreService.hatch(session: Session, everything: boolean?)
	local ready = DataService.hatchReady(session, everything)
	if #ready == 0 then
		return
	end
	table.sort(ready, function(a: any, b: any): boolean
		return a.i < b.i
	end)
	BaseService.refresh(session)
	for _, egg in ready do
		NetServer.sendAll("Fx", "hatched", session.player.UserId, egg.i, egg.g == true, egg.s, session.data.pets[egg.i] == 1)
	end
end

function StoreService.checkPasses(session: Session)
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
end

-- Grants once, remembers the receipt, and only tells Roblox it's done when that is saved.
function StoreService.receipt(info: { PlayerId: number, PurchaseId: string, ProductId: number }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local session = player and Sessions.get(player)
	local key: string? = nil
	for name, id in StoreIds.products do
		if id == info.ProductId then
			key = name
		end
	end
	if not session or not key or not GRANTS[key] then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = session.profile
	local receipts = session.data.receipts
	if not table.find(receipts, info.PurchaseId) then
		table.insert(receipts, info.PurchaseId)
		if #receipts > 60 then
			table.remove(receipts, 1)
		end
		GRANTS[key :: string](session)
		session.dirty = true
		for _, product in Config.Products do
			if product.key == key then
				NetServer.toast(session.player, `{product.name} is yours. Thank you!`, "good")
			end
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
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, id: number, bought: boolean)
		local session = Sessions.get(player)
		if not bought or not session then
			return
		end
		for key, passId in StoreIds.passes do
			if passId == id and not session.data.passes[key] then
				applyPass(session, key, true)
			end
		end
	end)
	NetServer.on("Prompt", { "string" }, 1, 2, function(session, key)
		if StoreIds.passes[key] and not session.data.passes[key] then
			MarketplaceService:PromptGamePassPurchase(session.player, StoreIds.passes[key])
		elseif StoreIds.products[key] then
			MarketplaceService:PromptProductPurchase(session.player, StoreIds.products[key])
		end
	end)
end

return StoreService
