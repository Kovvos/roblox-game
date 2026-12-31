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
	local center, goal, count = Vector3.zero, Vector3.zero, 0
	for name, b in bounds do
		local piece = found[name]
		if not piece then
			return nil
		end
		-- Colours come from a palette picture. Without it the model would be plain white.
		local _, key = ModelLibrary.split(name)
		if TEXTURED[key] and piece.TextureID == "" and not piece:FindFirstChildOfClass("SurfaceAppearance") then
			return nil
		end
		center += piece.Position
		goal += Vector3.new(b[1], b[2], b[3])
		count += 1
	end
	center /= count
	goal /= count
	local bestTurn, bestScore = 0, -math.huge
	for quarter = 0, 3 do
		local turn, score = CFrame.Angles(0, quarter * math.pi / 2, 0), 0
		for name, b in bounds do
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
		local _, key = ModelLibrary.split(name)
		part.Name = name
		part.Size = if bestTurn % 2 == 0 then Vector3.new(b[4], b[5], b[6]) else Vector3.new(b[6], b[5], b[4])
		part.CFrame = CFrame.new(b[1], b[2], b[3]) * CFrame.Angles(0, bestTurn * math.pi / 2, 0)
		part.Anchored = true
		if TEXTURED[key] then
			part.Color = Color3.new(1, 1, 1)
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

function ModelLoader.start()
	local folder = Instance.new("Folder")
	folder.Name = "Models"
	folder.Parent = ReplicatedStorage
	local waiting, loaded = 0, 0
	for id, asset in ModelIds do
		if ModelBounds[id] then
			waiting += 1
			task.spawn(function()
				local ok, result = pcall(function()
					return normalise(id, InsertService:LoadAsset(asset))
				end)
				if ok and result then
					(result :: Model).Parent = folder
					loaded += 1
				else
					warn(`[Models] {id} fell back to boxes: {result}`)
				end
				waiting -= 1
			end)
		end
	end
	local started = os.clock()
	while waiting > 0 and os.clock() - started < 20 do
		task.wait(0.1)
	end
	folder:SetAttribute("Ready", true)
	if loaded > 0 then
		print(`[Models] {loaded} fine-pixel models ready`)
	end
end

return ModelLoader
