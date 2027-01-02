--!nonstrict
-- Who owns which plot, and what stands in it. Clients draw the animals from the "Pen" attributes.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Rules = require(Shared.Rules)
local MapBuilder = require(script.Parent.MapBuilder)

local MapBuilder = require(script.Parent.MapBuilder)
local PlotService = {}
local plots = {}

function PlotService.start(list)
	plots = list
	local folder = Instance.new("Folder")
	folder.Name = "Pens"
	folder.Parent = ReplicatedStorage
	for _, plot in plots do
		local pen = Instance.new("Configuration")
		pen.Name = tostring(plot.index)
		pen:SetAttribute("Origin", plot.cf)
		pen:SetAttribute("Train", plot.train)
		pen:SetAttribute("Pen", "[]")
		pen.Parent = folder
		plot.pen = pen
	end
end

local function sign(plot, session)
	local d = session and session.data
	local slots, level = plot.slots.gui, plot.level.gui
	if not d then
		return
	end
	plot.owner.Text = string.upper(session.player.DisplayName) .. "'S PEN"
	plot.owner.TextColor3 = if d.passes.vip then Color3.fromRGB(255, 206, 50) else Color3.new(1, 1, 1)
	plot.income.Text = `{Format.cash(Rules.totalIncome(d, os.time()))}/s`
	local stand = plot.folder:FindFirstChild("BagStand")
	local gain = stand and stand:FindFirstChild("Gain", true)
	if gain then
		gain:FindFirstChildOfClass("TextLabel").Text = `+{Format.number(Rules.hit(d, os.time(), 1))} power/hit`
	end
	slots.Level.Text = if d.slots < Config.Pen.Max then `Spots {Rules.slots(d)} > {Rules.slots(d) + 1}` else `Spots {Rules.slots(d)}`
	slots.Cost.Text = if d.slots < Config.Pen.Max then Format.cash(Rules.slotCost(d.slots)) else "MAX"
	level.Level.Text = if d.bag < Config.Bag.MaxLevel then `Level {d.bag} > Level {d.bag + 1}` else `Level {d.bag}`
	level.Cost.Text = if d.bag < Config.Bag.MaxLevel then Format.cash(Rules.bagCost(d.bag)) else "MAX"
end

function PlotService.refresh(session)
	local plot = session.plot
	if not plot then
		return
	end
	local list = {}
	for _, owned in session.data.animals do
		if owned.p then
			table.insert(list, { string.sub(owned.u, -12), owned.a, owned.s, owned.m, Rules.income(session.data, owned) * Rules.cashMult(session.data, os.time()) })
		end
	end
	plot.pen:SetAttribute("Pen", HttpService:JSONEncode(list))
	if plot.bagLevel ~= session.data.bag then
		plot.bagLevel = session.data.bag
		MapBuilder.bag(plot, plot.bagLevel)
	end
	plot.pen:SetAttribute("Bag", session.data.bag)
	sign(plot, session)
end

function PlotService.assign(session): boolean
	for _, plot in plots do
		if not plot.session then
			plot.session = session
			session.plot = plot
			plot.vacant.Parent = nil
			plot.folder.Parent = plot.map -- empty pens stay out of sight
			plot.pen:SetAttribute("Owner", session.player.UserId)
			session.player:SetAttribute("Plot", plot.index)
			PlotService.refresh(session)
			return true
		end
	end
	return false
end

-- The sign over the pen: what was earned while its owner was away. Nothing there, no sign.
function PlotService.offline(plot, amount: number)
	if plot then
		plot.offline.gui.Enabled = amount > 0
		plot.offline.amount.Text = `+{Format.cash(amount)}`
	end
end

function PlotService.release(session)
	local plot = session.plot
	if plot then
		PlotService.offline(plot, 0)
		plot.session, session.plot = nil, nil
		plot.pen:SetAttribute("Owner", nil)
		plot.pen:SetAttribute("Pen", "[]")
		plot.folder.Parent = nil
		plot.vacant.Parent = plot.map
	end
end

function PlotService.prompts(buy)
	for _, plot in plots do
		for key, item in { slots = plot.slots, bag = plot.level } do
			item.prompt.Triggered:Connect(function(player)
				if plot.session and plot.session.player == player then
					buy(plot.session, key)
				end
			end)
		end
	end
end

return PlotService
