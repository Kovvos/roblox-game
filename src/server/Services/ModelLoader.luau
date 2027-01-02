--!strict
-- Loads the uploaded meshes once per server and lines them up with our own measurements.
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local ModelBounds = require(Shared.ModelBounds) :: { [string]: { [string]: { number } } }
local ModelIds = require(Shared.ModelIds) :: { [string]: number }
local ModelLibrary = require(Shared.ModelLibrary)

local ModelLoader = {}
local TEXTURED = { solid = true, accent = true, face = true }

-- The importer may scale or turn a file. We know where every piece belongs, so find the turn
-- that matches best, then place each piece exactly.
local function normalise(id: string, loaded: Instance): Model?
	local bare = false -- its palette picture didn't come through, so plain colours are used
	local bounds = ModelBounds[id]
	local found: { [string]: MeshPart } = {}
	for _, d in loaded:GetDescendants() do
		if d:IsA("MeshPart") then
			local name = if bounds[d.Name] then d.Name elseif d.Parent and bounds[d.Parent.Name] then d.Parent.Name else ""
			if name ~= "" and not found[name] then
				found[name] = d
			end
		end
	end
	local center, goal, count, missing = Vector3.zero, Vector3.zero, 0, 0
	for name, b in bounds do
		local piece = found[name]
		if not piece then
			missing += 1
			continue
		end
		-- Colours come from a palette picture. Without it the model would be plain white.
		local _, key = ModelLibrary.split(name)
		if TEXTURED[key] and piece.TextureID == "" and not piece:FindFirstChildOfClass("SurfaceAppearance") then
			bare = true
		end
		center += piece.Position
		goal += Vector3.new(b[1], b[2], b[3])
		count += 1
	end
	if count == 0 or missing > count then -- a stray missing eyelid is fine, half an animal is not
		return nil
	end
	center /= count
	goal /= count
	local bestTurn, bestScore = 0, -math.huge
	for quarter = 0, 3 do
		local turn, score = CFrame.Angles(0, quarter * math.pi / 2, 0), 0
		for name, b in bounds do
			if not found[name] then
				continue
			end
			score += (turn * (found[name].Position - center)):Dot(Vector3.new(b[1], b[2], b[3]) - goal)
		end
		if score > bestScore + 1e-3 then
			bestTurn, bestScore = quarter, score
		end
	end
	local model = Instance.new("Model")
	model.Name = id
	for name, b in bounds do
		local part = found[name]
		if not part then
			continue
		end
		local _, key = ModelLibrary.split(name)
		part.Name = name
		part.Size = if bestTurn % 2 == 0 then Vector3.new(b[4], b[5], b[6]) else Vector3.new(b[6], b[5], b[4])
		part.CFrame = CFrame.new(b[1], b[2], b[3]) * CFrame.Angles(0, bestTurn * math.pi / 2, 0)
		part.Anchored = true
		if TEXTURED[key] then
			part.Color = if bare then ModelLibrary.look(id, if key == "solid" then "body" elseif key == "accent" then "belly" else "pupil") else Color3.new(1, 1, 1)
			part.Material = Enum.Material.SmoothPlastic
		else
			part.Color = ModelLibrary.look(id, key)
			part.Material = if key == "ink" then Enum.Material.SmoothPlastic else Enum.Material.Neon
			part.CastShadow = false
		end
		part.Parent = model
	end
	return model
end

-- The map is made of these, so they come first. The animals follow while players are already joining.
local function first(id: string): boolean
	return id == "z1r3" or id == "z3r3" or not (string.match(id, "^z%dr%d$") or string.match(id, "^boss%d$") or string.match(id, "^egg_"))
end

function ModelLoader.start()
	ModelLibrary.server = true
	local folder = Instance.new("Folder")
	folder.Name = "Models"
	folder.Parent = ReplicatedStorage
	local queue, scenery = {}, 0
	for id, asset in ModelIds do
		if ModelBounds[id] then
			if first(id) then
				scenery += 1
				table.insert(queue, 1, { id = id, asset = asset, tries = 0, first = true })
			else
				table.insert(queue, { id = id, asset = asset, tries = 0, first = false })
			end
		end
	end
	local waiting, loaded, refused, all = #queue, 0, 0, #queue
	-- A few at a time, and anything Roblox refuses is tried again. One that never arrives stays as simple shapes.
	for _ = 1, 24 do
		task.spawn(function()
			while #queue > 0 do
				local job = table.remove(queue, 1)
				local ok, result = pcall(function()
					return normalise(job.id, InsertService:LoadAsset(job.asset))
				end)
				if ok and result then
					(result :: Model).Parent = folder
					loaded += 1
					waiting -= 1
					scenery -= if job.first then 1 else 0
				elseif job.tries < 6 then
					job.tries += 1
					refused += 1
					task.delay(0.8 * job.tries, function()
						table.insert(queue, if job.first then 1 else #queue + 1, job)
					end)
					task.wait(0.4)
				else
					warn(`[Models] {job.id} could not be loaded: {result}`)
					waiting -= 1
					scenery -= if job.first then 1 else 0
				end
				while #queue == 0 and waiting > 0 do
					task.wait(0.25)
				end
			end
		end)
	end
	local started = os.clock()
	-- If nothing at all loads (an offline copy of the game), there is no point in waiting.
	local function hopeless()
		return loaded == 0 and refused >= math.min(all, 20)
	end
	task.spawn(function()
		while waiting > 0 and os.clock() - started < 25 and not hopeless() do
			task.wait(0.1)
		end
		folder:SetAttribute("Ready", true)
		if loaded > 0 then
			print(`[Models] {loaded} fine-pixel models ready after {math.floor(os.clock() - started)}s`)
		end
	end)
	while scenery > 0 and os.clock() - started < 10 and not hopeless() do
		task.wait()
	end
end

return ModelLoader
