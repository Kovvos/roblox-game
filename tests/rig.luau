-- A small offline stand-in for the Roblox engine, so the real game code can run in CI.
-- Instances are Luau tables. Property names and defaults are checked against Lune's class data.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local rig = { now = 1000, warnings = {}, errors = {}, parts = 0 }
local queue = {}

-- Virtual time -------------------------------------------------------------
local function resume(thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		table.insert(rig.errors, tostring(err) .. "\n" .. debug.traceback(thread))
	end
end
local function push(at, thread, ...)
	table.insert(queue, { at = at, thread = thread, args = table.pack(...), n = #queue })
end
local task = {}
function task.spawn(f, ...)
	local thread = if type(f) == "thread" then f else coroutine.create(f)
	resume(thread, ...)
	return thread
end
function task.delay(t, f, ...)
	push(rig.now + math.max(t, 1 / 60), coroutine.create(f), ...)
end
function task.defer(f, ...)
	push(rig.now, coroutine.create(f), ...)
end
function task.wait(t)
	local started = rig.now
	push(rig.now + math.max(t or 0, 1 / 60), coroutine.running())
	coroutine.yield()
	return rig.now - started
end
function task.cancel() end

-- Signals ------------------------------------------------------------------
local Signal = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ list = {} }, Signal)
end
function Signal:Connect(f)
	local c = { f = f, Connected = true }
	function c.Disconnect()
		c.Connected = false
		local at = table.find(self.list, c)
		if at then
			table.remove(self.list, at)
		end
	end
	table.insert(self.list, c)
	return c
end
function Signal:Once(f)
	local c
	c = self:Connect(function(...)
		c.Disconnect()
		f(...)
	end)
	return c
end
function Signal:Wait()
	local thread = coroutine.running()
	self:Once(function(...)
		push(rig.now, thread, ...)
	end)
	return coroutine.yield()
end
function Signal:Fire(...)
	for _, c in table.clone(self.list) do
		task.spawn(c.f, ...)
	end
end

local EVENTS = {}
for _, name in { "Triggered", "PromptButtonHoldBegan", "InputBegan", "InputEnded", "Activated", "Changed", "Touched", "PlayerAdded", "PlayerRemoving", "CharacterAdded", "Died", "OnServerEvent", "OnClientEvent", "Heartbeat", "RenderStepped", "PreSimulation", "TouchTapInWorld", "DescendantAdded", "PromptShown", "PromptHidden", "PromptTriggered", "JumpRequest", "ChildAdded", "Destroying", "MouseButton1Down", "LastInputTypeChanged", "GamepadDisconnected", "InputChanged", "ChildRemoved", "PromptGamePassPurchaseFinished", "PromptProductPurchaseFinished" } do
	EVENTS[name] = true
end
local COMPUTED = { SelectedObject = true, SelectionImageObject = true, TouchControlsEnabled = true, AutoSelectGuiEnabled = true, GamepadEnabled = true, EvaluateStateMachine = true, LocalTransparencyModifier = true, FontFace = true, WorldPosition = true, OnIncomingMessage = true, ProcessReceipt = true, IsPlaying = true, PivotOffset = true, HipHeight = true, RigType = true, Health = true, Font = true, AbsoluteSize = true, AbsolutePosition = true, ViewportSize = true, Character = true, LocalPlayer = true, UserId = true, DisplayName = true, TouchEnabled = true, MouseEnabled = true, CharacterAutoLoads = true, WorldPosition = true, UserInputState = true, AssemblyLinearVelocity = true, AssemblyAngularVelocity = true, Transform = true, CurrentCamera = true, CanvasPosition = true, Adornee = true, TextFits = true }

-- Instances ----------------------------------------------------------------
local protos, known = {}, {}
local function proto(class)
	if not protos[class] then
		protos[class] = roblox.Instance.new(class)
		known[class] = {}
	end
	return protos[class]
end
local function default(class, key)
	local p = proto(class)
	local cached = known[class][key]
	if cached == nil then
		local ok, value = pcall(function()
			return (p :: any)[key]
		end)
		if ok then
			cached = { true, value }
		elseif string.find(tostring(value), "missing default") or COMPUTED[key] then
			cached = { true, nil }
		else
			cached = { false }
		end
		known[class][key] = cached
	end
	return cached[1], cached[2]
end

local Object = {}
local meta = {}
local M = {}
rig.methods = M
local V3, CF = roblox.Vector3, roblox.CFrame

function rig.isInstance(x)
	return type(x) == "table" and getmetatable(x) == meta
end
local function attrSignal(self, name)
	local s = rawget(self, "_attr")
	if not s[name] then
		s[name] = Signal.new()
	end
	return s[name]
end

meta.__index = function(self, key)
	local method = M[key]
	if method then
		return method
	end
	if key == "Parent" then
		return rawget(self, "_parent")
	end
	local props = rawget(self, "_props")
	local value = props[key]
	if value ~= nil then
		return value
	end
	if EVENTS[key] and not (key == "Changed" and false) then
		local signals = rawget(self, "_signals")
		signals[key] = signals[key] or Signal.new()
		return signals[key]
	end
	if key == "Position" and self:IsA("BasePart") then
		return self.CFrame.Position
	end
	if key == "ClassName" then
		return rawget(self, "_class")
	end
	if key == "Name" then
		return rawget(self, "_class")
	end
	if key == "CFrame" then
		return CF.new()
	end
	if key == "PivotOffset" then
		return CF.new()
	end
	if key == "TextBounds" then
		return roblox.Vector2.new(0, 0)
	end
	if key == "AbsoluteSize" or key == "AbsolutePosition" or key == "CanvasPosition" then
		return roblox.Vector2.new(0, 0)
	end
	if key == "AssemblyLinearVelocity" then
		return V3.zero
	end
	local child = self:FindFirstChild(key)
	if child then
		return child
	end
	local ok, def = default(rawget(self, "_class"), key)
	if not ok then
		error(`{key} is not a valid member of {rawget(self, "_class")} "{self:GetFullName()}"`, 2)
	end
	return def
end
meta.__newindex = function(self, key, value)
	if key == "Parent" then
		if rawget(self, "_dead") and value ~= nil then
			error("The Parent property of a destroyed instance is locked", 2)
		end
		local old = rawget(self, "_parent")
		if old == value then
			return
		end
		if old then
			local list = rawget(old, "_children")
			table.remove(list, table.find(list, self))
		end
		rawset(self, "_parent", value)
		if value then
			table.insert(rawget(value, "_children"), self)
		end
		return
	end
	local ok, def = default(rawget(self, "_class"), key)
	if not ok and not COMPUTED[key] and key ~= "Name" then
		error(`{key} is not a valid member of {rawget(self, "_class")}`, 2)
	end
	if def ~= nil and value ~= nil and not rig.isInstance(value) and typeof(def) ~= typeof(value) then
		error(`{rawget(self, "_class")}.{key} expects {typeof(def)}, got {typeof(value)}`, 2)
	end
	if key == "Position" and self:IsA("BasePart") then
		rawget(self, "_props").CFrame = CF.new(value)
		return
	end
	if value == nil then
		rawget(self, "_props")[key] = nil
	else
		rawget(self, "_props")[key] = value
	end
	local changed = rawget(self, "_changed")[key]
	if changed then
		changed:Fire()
	end
end
meta.__tostring = function(self)
	return self.Name
end

function Object.new(class, parent)
	proto(class)
	local self = setmetatable({ _class = class, _props = {}, _children = {}, _signals = {}, _attr = {}, _attrs = {}, _changed = {} }, meta)
	if parent then
		self.Parent = parent
	end
	return self
end
rig.new = Object.new

function M:IsA(class)
	return proto(rawget(self, "_class")):IsA(class)
end
function M:GetChildren()
	return table.clone(rawget(self, "_children"))
end
function M:GetDescendants()
	local out = {}
	local function walk(x)
		for _, c in rawget(x, "_children") do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function M:FindFirstChild(name, deep)
	if deep then
		for _, d in self:GetDescendants() do
			if d.Name == name then
				return d
			end
		end
		return nil
	end
	for _, c in rawget(self, "_children") do
		if (rawget(c, "_props").Name or rawget(c, "_class")) == name then
			return c
		end
	end
	return nil
end
function M:FindFirstChildOfClass(class)
	for _, c in rawget(self, "_children") do
		if rawget(c, "_class") == class then
			return c
		end
	end
	return nil
end
function M:FindFirstAncestorOfClass(class)
	local p = self.Parent
	while p and rawget(p, "_class") ~= class do
		p = p.Parent
	end
	return p
end
function M:WaitForChild(name, timeout)
	for _ = 1, 600 do
		local c = self:FindFirstChild(name)
		if c then
			return c
		end
		task.wait(0.05)
	end
	error("Infinite yield on " .. name)
end
function M:GetFullName()
	local p = rawget(self, "_parent")
	local name = rawget(self, "_props").Name or rawget(self, "_class")
	return if p then p:GetFullName() .. "." .. name else name
end
function M:ClearAllChildren()
	for _, c in self:GetChildren() do
		c:Destroy()
	end
end
function M:Destroy()
	if rawget(self, "_signals").Destroying then
		rawget(self, "_signals").Destroying:Fire()
	end
	self:ClearAllChildren()
	self.Parent = nil
	rawset(self, "_dead", true)
end
function M:SetAttribute(name, value)
	local attrs = rawget(self, "_attrs")
	if attrs[name] ~= value then
		attrs[name] = value
		if rawget(self, "_attr")[name] then
			rawget(self, "_attr")[name]:Fire()
		end
	end
end
function M:GetAttribute(name)
	return rawget(self, "_attrs")[name]
end
function M:GetAttributeChangedSignal(name)
	return attrSignal(self, name)
end
function M:GetPropertyChangedSignal(name)
	local c = rawget(self, "_changed")
	c[name] = c[name] or Signal.new()
	return c[name]
end
local function partsOf(model)
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end
function M:GetPivot()
	if self:IsA("BasePart") then
		return self.CFrame * self.PivotOffset
	end
	return if self.PrimaryPart then self.PrimaryPart.CFrame * self.PrimaryPart.PivotOffset else (self:GetBoundingBox())
end
function M:PivotTo(cf)
	local from = self:GetPivot():Inverse()
	for _, p in partsOf(self) do
		p.CFrame = cf * (from * p.CFrame)
	end
end
function M:GetBoundingBox()
	local lo, hi = V3.new(1e9, 1e9, 1e9), V3.new(-1e9, -1e9, -1e9)
	for _, p in partsOf(self) do
		local s = p.Size / 2
		for x = -1, 1, 2 do
			for y = -1, 1, 2 do
				for z = -1, 1, 2 do
					local w = p.CFrame * V3.new(s.X * x, s.Y * y, s.Z * z)
					lo = V3.new(math.min(lo.X, w.X), math.min(lo.Y, w.Y), math.min(lo.Z, w.Z))
					hi = V3.new(math.max(hi.X, w.X), math.max(hi.Y, w.Y), math.max(hi.Z, w.Z))
				end
			end
		end
	end
	return CF.new((lo + hi) / 2), hi - lo
end
function M:Play() end
function M:BulkMoveTo(parts, frames)
	assert(#parts == #frames, "BulkMoveTo needs matching lists")
	for i, part in parts do
		rawget(part, "_props").CFrame = frames[i]
	end
end
function M:AddTag(object, tag)
	rig.tags[tag] = rig.tags[tag] or {}
	table.insert(rig.tags[tag], object)
end
function M:GetTagged(tag)
	local out = {}
	for _, object in rig.tags[tag] or {} do
		if not rawget(object, "_dead") then
			table.insert(out, object)
		end
	end
	return out
end
function M:IsDescendantOf(other)
	local p = self.Parent
	while p and p ~= other do
		p = p.Parent
	end
	return p ~= nil
end
rig.tags = {}
function M:Pause() end
function M:Resume() end
function M:Stop() end
rig.owned, rig.prompted, rig.assets = {}, {}, {}
function M:UserOwnsGamePassAsync(_, id)
	return rig.owned[id] == true
end
function M:InputHoldBegin() -- a prompt with no hold time goes off at once
	self.Triggered:Fire(rig.game:GetService("Players").LocalPlayer)
end
function M:InputHoldEnd() end
function M:RegisterCollisionGroup() end
function M:CollisionGroupSetCollidable() end
function M:PromptGamePassPurchase(_, id)
	table.insert(rig.prompted, id)
end
function M:PromptProductPurchase(_, id)
	table.insert(rig.prompted, id)
end
function M:LoadAsset(id)
	task.wait(0.1)
	return assert(rig.assets[id], "asset not found")
end
function M:Clone()
	local copy = Object.new(rawget(self, "_class"))
	for k, v in rawget(self, "_props") do
		rawget(copy, "_props")[k] = v
	end
	for k, v in rawget(self, "_attrs") do
		rawget(copy, "_attrs")[k] = v
	end
	for _, child in rawget(self, "_children") do
		local c = child:Clone()
		c.Parent = copy
		if self:IsA("Model") and rawget(self, "_props").PrimaryPart == child then
			copy.PrimaryPart = c
		end
	end
	return copy
end
function M:Emit() end
function M:ScaleTo(k)
	local old = rawget(self, "_scale") or 1
	rawset(self, "_scale", k)
	local pivot = self:GetPivot()
	for _, p in partsOf(self) do
		local rel = pivot:Inverse() * p.CFrame
		p.CFrame = pivot * (CF.new(rel.Position * (k / old)) * rel.Rotation)
		p.Size = p.Size * (k / old)
		if self.PrimaryPart == p then
			local o = p.PivotOffset
			p.PivotOffset = CF.new(o.Position * (k / old)) * o.Rotation
		end
	end
end
rig.pictures = {}
function M:GetImageForKeyCode(code)
	return rig.pictures[code.Name] or ""
end
function M:GetStringForKeyCode(code)
	return code.Name
end
function M:GetLastInputType()
	return rig.lastInput or roblox.Enum.UserInputType.None
end
rig.motors = 0
function M:SetMotor(_, _, power)
	rig.motors = math.max(rig.motors, power)
end
function M:FindFirstChildWhichIsA(class, deep)
	for _, d in if deep then self:GetDescendants() else self:GetChildren() do
		if d:IsA(class) then
			return d
		end
	end
	return nil
end
function M:IsKeyDown()
	return false
end
function M:GetPolicyInfoForPlayerAsync()
	return { ArePaidRandomItemsRestricted = false }
end
function M:JSONEncode(x)
	return serde.encode("json", x)
end
function M:JSONDecode(x)
	return serde.decode("json", x)
end
function M:WorldToViewportPoint(p)
	local rel = self.CFrame:Inverse() * p
	local size = self.ViewportSize
	local f = size.Y / 2 / math.tan(math.rad(self.FieldOfView / 2))
	local z = -rel.Z
	return V3.new(size.X / 2 + rel.X * f / math.max(z, 0.01), size.Y / 2 - rel.Y * f / math.max(z, 0.01), z), z > 0
end

-- Services -----------------------------------------------------------------
local game = Object.new("DataModel")
rig.game = game
local services = {}
function M:PreloadAsync(list, fn) -- rig.refuse makes Roblox turn every picture down
	for _, item in list do
		if fn then
			fn(item, if rig.refuse then roblox.Enum.AssetFetchStatus.Failure else roblox.Enum.AssetFetchStatus.Success)
		end
	end
end
function M:GetService(name)
	if not services[name] then
		local s = Object.new(name, game)
		s.Name = name
		services[name] = s
	end
	return services[name]
end
local workspace = game:GetService("Workspace")
rig.workspace = workspace
Object.new("Terrain", workspace)
local camera = Object.new("Camera", workspace)
camera.ViewportSize = roblox.Vector2.new(1180, 820)
workspace.CurrentCamera = camera
function M:GetServerTimeNow()
	return rig.now + 1.7e9
end
function M:Raycast()
	return nil
end
function M:ViewportPointToRay()
	return { Origin = V3.zero, Direction = V3.new(0, -1, 0) }
end
local Players = game:GetService("Players")
function M:GetPlayers()
	return Players:GetChildren()
end
function M:GetPlayerByUserId(id)
	for _, p in Players:GetChildren() do
		if p.UserId == id then
			return p
		end
	end
	return nil
end
function M:GetNameFromUserIdAsync(id)
	return "User" .. id
end
local guid = 0
function M:GenerateGUID()
	guid += 1
	return string.format("aaaa-%08d", guid)
end
function M:IsStudio()
	return true
end
function M:AddItem(item, t)
	task.delay(t or 10, function()
		item:Destroy()
	end)
end
function M:BindToRenderStep(_, _, f)
	services.RunService.RenderStepped:Connect(f)
end
function M:SetCoreGuiEnabled() end
function M:Select() end
function M:GetMouseLocation()
	return roblox.Vector2.new(0, 0)
end
function M:GetGuiInset()
	return roblox.Vector2.new(0, 58)
end
function M:Create(object, _, goal)
	return {
		Play = function()
			for k, v in goal do
				(object :: any)[k] = v
			end
		end,
	}
end
function M:Kick(why)
	table.insert(rig.errors, `KICKED {self.Name}: {why}`)
end

-- Copies a remote argument the way Roblox would, and rejects what it can't send.
local function wire(x)
	if type(x) == "function" then
		error("function sent through a remote")
	elseif type(x) == "table" and not rig.isInstance(x) then
		local out, strings, numbers = {}, 0, 0
		for k, v in x do
			if type(k) == "string" then
				strings += 1
			elseif type(k) == "number" then
				numbers += 1
			else
				error("bad key type sent through a remote")
			end
			out[k] = wire(v)
		end
		assert(strings == 0 or numbers == 0, "mixed table sent through a remote")
		assert(numbers == #x, "sparse array sent through a remote")
		return out
	end
	return x
end
local function wireAll(...)
	local args = table.pack(...)
	for i = 1, args.n do
		args[i] = wire(args[i])
	end
	return table.unpack(args, 1, args.n)
end
rig.log = {}
local function toClient(self, player, ...)
	table.insert(rig.log, { to = player and player.Name or "all", name = self.Name, args = table.pack(...) })
	if not player or player == Players.LocalPlayer then
		self.OnClientEvent:Fire(wireAll(...))
	end
end
function M:FireServer(...)
	self.OnServerEvent:Fire(Players.LocalPlayer, wireAll(...))
end
function M:FireClient(player, ...)
	toClient(self, player, ...)
end
function M:FireAllClients(...)
	toClient(self, nil, ...)
end
-- Lets a test act as any client.
function rig.fireAs(player, name, ...)
	services.ReplicatedStorage.Remotes:FindFirstChild(name).OnServerEvent:Fire(player, ...)
end

-- Saves live in memory here. The real ProfileStore needs Roblox's servers.
rig.saves, rig.mail = {}, {}
local function copy(x)
	return if type(x) == "table" then serde.decode("json", serde.encode("json", x)) else x
end
local fakeStore = {
	New = function(_, template)
		local store = {}
		store.Mock = store
		function store:StartSessionAsync(key)
			task.wait(rig.loadDelay or 0.2)
			local data = copy(rig.saves[key]) or copy(template)
			for k, v in copy(template) do
				if data[k] == nil then
					data[k] = v
				end
			end
			local profile = { Data = data, OnSessionEnd = Signal.new(), OnAfterSave = Signal.new(), LastSavedData = {}, live = true }
			function profile:IsActive()
				return profile.live
			end
			function profile:AddUserId() end
			function profile:Reconcile() end
			function profile:MessageHandler(fn)
				profile.handler = fn
				for _, message in rig.mail[key] or {} do
					fn(message, function() end)
				end
				rig.mail[key] = nil
			end
			function profile:Save()
				rig.saves[key] = copy(profile.Data)
				profile.LastSavedData = copy(profile.Data)
			end
			function profile:EndSession()
				profile:Save()
				profile.live = false
				profile.OnSessionEnd:Fire()
			end
			return profile
		end
		function store:MessageAsync(key, message)
			rig.mail[key] = rig.mail[key] or {}
			table.insert(rig.mail[key], message)
			return true
		end
		return store
	end,
}

-- Script loading -----------------------------------------------------------
local loaded, sources = {}, {}
local env = {}
local realTypeof = typeof
for _, name in { "Font", "Vector2", "Vector3", "CFrame", "Color3", "UDim", "UDim2", "Enum", "NumberRange", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint" } do
	env[name] = (roblox :: any)[name]
end
env.game, env.workspace, env.task = game, workspace, task
env.Instance = { new = Object.new }
env.typeof = function(x)
	return if rig.isInstance(x) then "Instance" else realTypeof(x)
end
env.warn = function(...)
	table.insert(rig.warnings, table.concat({ ... } :: any, " "))
end
env.os = { clock = function() return rig.now end, time = function() return math.floor(rig.now + 1.7e9) end }
env.Random = {
	new = function(seed)
		local state = seed or 12345
		local function unit()
			state = (state * 1103515245 + 12345) % 2147483648
			return state / 2147483648
		end
		return {
			NextNumber = function(_, a, b) return (a or 0) + unit() * ((b or 1) - (a or 0)) end,
			NextInteger = function(_, a, b) return a + math.floor(unit() * (b - a + 1)) end,
		}
	end,
}
env.TweenInfo = { new = function() return {} end }
env.RaycastParams = { new = function() return {} end }

local function run(script)
	local path = script:GetAttribute("Path")
	local scope: any = table.clone(env)
	scope.script = script
	scope.require = function(target)
		if target.Name == "ProfileStore" then
			return fakeStore
		end
		if loaded[target] == nil then
			loaded[target] = run(target)
		end
		return loaded[target]
	end
	local chunk = luau.load(sources[path], { debugName = path, environment = scope, injectGlobals = true })
	return chunk()
end
rig.require = function(target)
	loaded[target] = loaded[target] or run(target)
	return loaded[target]
end
-- Loads a tool file that isn't part of the game, with stand-ins for its requires.
function rig.load(path, siblings)
	local scope: any = table.clone(env)
	scope.script = { Parent = siblings or {} }
	scope.require = function(x)
		return x
	end
	return luau.load(fs.readFile(path), { debugName = path, environment = scope, injectGlobals = true })()
end
rig.run = function(script)
	task.spawn(run, script)
end

local function mount(node, parent)
	local object = if parent == game then game:GetService(node.className) else Object.new(node.className, parent)
	object.Name = node.name
	for _, path in node.filePaths or {} do
		if string.find(path, "%.luau$") then
			object:SetAttribute("Path", path)
			sources[path] = fs.readFile(path) -- read now: file access can't yield inside game threads
		end
	end
	for _, child in node.children or {} do
		mount(child, object)
	end
end
for _, child in serde.decode("json", fs.readFile("sourcemap.json")).children do
	mount(child, game)
end

-- Driving ------------------------------------------------------------------
function rig.step(seconds)
	local stop = rig.now + seconds
	local RunService = game:GetService("RunService")
	while rig.now < stop do
		rig.now += 1 / 30
		local due = {}
		for i = #queue, 1, -1 do
			if queue[i].at <= rig.now then
				table.insert(due, table.remove(queue, i))
			end
		end
		table.sort(due, function(a, b)
			return if a.at == b.at then a.n < b.n else a.at < b.at
		end)
		for _, item in due do
			resume(item.thread, table.unpack(item.args, 1, item.args.n))
		end
		RunService.Heartbeat:Fire(1 / 30)
		RunService.PreSimulation:Fire(1 / 30)
		RunService.RenderStepped:Fire(1 / 30)
	end
end

function M:LoadCharacterAsync()
	if self.Character then
		self.Character:Destroy()
	end
	local c = Object.new("Model")
	c.Name = self.Name
	local root = Object.new("Part", c)
	root.Name, root.Size, root.CFrame = "HumanoidRootPart", V3.new(2, 2, 1), CF.new(0, 4, 156)
	local hand = Object.new("Part", c)
	hand.Name, hand.Size, hand.CFrame = "RightHand", V3.new(1, 0.3, 1), CF.new(1.5, 3, 156)
	local humanoid = Object.new("Humanoid")
	humanoid.MoveDirection = roblox.Vector3.zero
	humanoid.Health = 100
	humanoid.HipHeight = 2
	humanoid.RigType = roblox.Enum.HumanoidRigType.R15
	humanoid.Parent = c
	c.PrimaryPart = root
	c.Parent = workspace
	self.Character = c
	self.CharacterAdded:Fire(c)
end

function rig.join(name, id)
	local p = Object.new("Player")
	p.Name, p.DisplayName, p.UserId = name, name, id
	Object.new("PlayerGui", p).Name = "PlayerGui"
	p.Parent = Players
	Players.PlayerAdded:Fire(p)
	return p
end
function rig.leave(p)
	Players.PlayerRemoving:Fire(p)
	p.Parent = nil
	if p.Character then
		p.Character:Destroy()
	end
end
function rig.moveTo(p, position)
	p.Character.HumanoidRootPart.CFrame = CF.new(position)
end

function rig.defer(fn) -- runs something as a game thread
	env.task.spawn(fn)
end
rig.server = services.ServerScriptService.Server
rig.shared = services.ReplicatedStorage.Shared
rig.client = services.StarterPlayer.StarterPlayerScripts.Client
return rig
