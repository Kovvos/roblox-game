--!nonstrict
-- Who owns which plot, and what stands in it. Clients draw the animals from the "Pen" attributes.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Rules = require(Shared.Rules)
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
	local slots, level = plot.slots.face.Gui, plot.level.face.Gui
	if not d then
		plot.owner.Text, plot.income.Text = "EMPTY PEN", ""
		for _, gui in { slots, level } do
			gui.Title.Text, gui.Level.Text, gui.Cost.Text = "", "", ""
		end
		return
	end
	plot.owner.Text = string.upper(session.player.DisplayName) .. "'S PEN"
	plot.owner.TextColor3 = if d.passes.vip then Color3.fromRGB(255, 206, 50) else Color3.new(1, 1, 1)
	plot.income.Text = `{Format.cash(Rules.totalIncome(d, os.time()))}/s`
	slots.Title.Text = "PEN SPOTS"
	slots.Level.Text = if d.slots < Config.Pen.Max then `{Rules.slots(d)} > {Rules.slots(d) + 1}` else tostring(Rules.slots(d))
	slots.Cost.Text = if d.slots < Config.Pen.Max then Format.cash(Rules.slotCost(d.slots)) else "MAX"
	level.Title.Text = "PUNCHING BAG"
	level.Level.Text = if d.bag < Config.Bag.MaxLevel then `Level {d.bag} > {d.bag + 1}` else `Level {d.bag}`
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
	plot.pen:SetAttribute("Bag", session.data.bag)
	sign(plot, session)
end

function PlotService.assign(session): boolean
	for _, plot in plots do
		if not plot.session then
			plot.session = session
			session.plot = plot
			plot.pen:SetAttribute("Owner", session.player.UserId)
			session.player:SetAttribute("Plot", plot.index)
			PlotService.refresh(session)
			return true
		end
	end
	return false
end

function PlotService.release(session)
	local plot = session.plot
	if plot then
		plot.session, session.plot = nil, nil
		plot.pen:SetAttribute("Owner", nil)
		plot.pen:SetAttribute("Pen", "[]")
		sign(plot, nil)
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
