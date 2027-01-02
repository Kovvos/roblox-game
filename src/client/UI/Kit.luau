--!nonstrict
-- The one UI kit: chunky black outlines, bright gradients, studded slate panels and winter trim.
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Art = require(Shared.Art)
local GuiService = game:GetService("GuiService")
local Input = require(script.Parent.Parent.Controllers.Input)
local Sound = require(script.Parent.Parent.Controllers.Sound)
local State = require(script.Parent.Parent.Controllers.State)

local Kit = {}
local rgb = Color3.fromRGB
Kit.Color = {
	Ink = rgb(14, 12, 22), Slate = rgb(48, 47, 60), SlateDark = rgb(34, 33, 45), White = rgb(255, 255, 255),
	Green = rgb(96, 236, 20), GreenDark = rgb(40, 176, 0), Red = rgb(240, 28, 38), Blue = rgb(44, 168, 255), Purple = rgb(176, 70, 255), Gold = rgb(255, 204, 32), Orange = rgb(255, 138, 24), Pink = rgb(255, 90, 170), Cyan = rgb(60, 232, 255), Grey = rgb(116, 116, 132),
}
local C = Kit.Color
local HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local ITALIC = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
Kit.Round = Font.new("rbxasset://fonts/families/FredokaOne.json")
local EMOJI = {
	snowegg = "🥚", down = "⬇️", shop = "🛍️", index = "📖", paw = "🐾", gift = "🎁", power = "💪", cash = "💵", luck = "🍀", glove = "🥊", lucky = "🌟", crate = "🔮", crystal = "💎", auto = "🔁", triple = "🥊", crown = "👑", rebirth = "🏆",
	settings = "⚙️", potion = "🧪", lock = "🔒", timer = "⏱️", snow = "❄️", star = "⭐", target = "🎯", pack = "🎅",
}

function Kit.make(class, props, children)
	local object = Instance.new(class)
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
	end
	for key, value in props do
		if key ~= "Parent" then
			object[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = object
	end
	object.Parent = props.Parent
	return object
end
local make = Kit.make

function Kit.corner(radius)
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 6) })
end
function Kit.stroke(thickness, color, onText)
	return make("UIStroke", { Thickness = thickness or 3, Color = color or C.Ink, LineJoinMode = Enum.LineJoinMode.Round, ApplyStrokeMode = if onText then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border })
end
function Kit.gradient(a, b, rotation)
	return make("UIGradient", { Color = ColorSequence.new(a, b), Rotation = rotation or 90 })
end
function Kit.rainbow(rotation)
	local keys = {}
	for i = 0, 6 do
		keys[i + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((0.92 - i * 0.14) % 1, 0.75, 1))
	end
	return make("UIGradient", { Color = ColorSequence.new(keys), Rotation = rotation or 0 })
end
function Kit.pad(x, y)
	local h, v = UDim.new(0, x), UDim.new(0, y or x)
	return make("UIPadding", { PaddingLeft = h, PaddingRight = h, PaddingTop = v, PaddingBottom = v })
end
function Kit.list(gap, horizontal, align)
	return make("UIListLayout", {
		Padding = UDim.new(0, gap), FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or (if horizontal then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center), VerticalAlignment = if horizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
	})
end
function Kit.grid(w, h, gap)
	return make("UIGridLayout", { CellSize = UDim2.fromOffset(w, h), CellPadding = UDim2.fromOffset(gap, gap), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center })
end

-- Chunky outlined text with light falling on it from above, so letters look solid instead of printed on.
-- Coloured words get an outline in a deep shade of their own colour.
function Kit.text(words, size, props, outline)
	local label = make("TextLabel", { BackgroundTransparency = 1, FontFace = HEAVY, Text = words, TextSize = size, TextColor3 = C.White, Size = UDim2.new(1, 0, 0, size + 6) })
	local stroke = Kit.stroke(outline or math.max(2, size / 11), nil, true)
	stroke.Parent = label
	for key, value in props or {} do
		if key == "Italic" then
			label.FontFace = ITALIC
		else
			label[key] = value
		end
	end
	local _, rich = label.TextColor3:ToHSV()
	if rich > 0.3 then
		stroke.Color = label.TextColor3:Lerp(C.Ink, 0.84)
	end
	if size >= 17 then
		make("UIGradient", { Name = "Light", Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.White), ColorSequenceKeypoint.new(0.45, C.White), ColorSequenceKeypoint.new(1, if rich > 0.3 then rgb(186, 176, 196) else rgb(196, 208, 236)) }), Parent = label })
	end
	return label
end

-- The round, bouncy lettering for big moments: catches, upgrades, pop-ups and messages.
-- Glossy rainbow letters.
function Kit.rainbowText(label)
	label.TextColor3 = C.White
	local old = label:FindFirstChild("Light")
	if old then
		old:Destroy()
	end
	local stops = {}
	for i = 0, 6 do
		stops[i + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 * 0.9, 0.62, 1))
	end
	make("UIGradient", { Name = "Rainbow", Color = ColorSequence.new(stops), Rotation = 12, Parent = label })
end
function Kit.fun(words, size, props, outline)
	local label = Kit.text(words, size, props, outline or math.max(3, size / 9))
	label.FontFace = Kit.Round
	return label
end

function Kit.icon(name, props)
	local art = Art[name]
	local object
	if art then
		object = make("ImageLabel", { BackgroundTransparency = 1, Image = art, ScaleType = Enum.ScaleType.Fit, Name = "Icon_" .. name })
	else
		object = make("TextLabel", { BackgroundTransparency = 1, Text = EMOJI[name] or "⭐", TextScaled = true, FontFace = HEAVY, Name = "Icon_" .. name })
	end
	for key, value in props or {} do
		object[key] = value
	end
	return object
end

-- Screen size. Phones get a shorter canvas with bigger controls instead of a shrunken tablet screen.
Kit.compact, Kit.size, Kit.k = false, Vector2.new(1180, 700), 1
local layouts = {}
function Kit.onLayout(fn)
	table.insert(layouts, fn)
	fn(Kit.compact, Kit.size)
end
-- Returns the scale for a screen, and tells every layout about the new canvas.
function Kit.fit(screen: Vector2): number
	Kit.compact = screen.Y < 500
	local s = if Kit.compact then math.min(screen.Y / 440, screen.X / 900) else math.min(screen.X / 1180, screen.Y / 700)
	s = math.clamp(s, 0.4, 3.2)
	Kit.size = screen / s
	Kit.k = math.clamp(Kit.size.Y / 700, 0.62, 1) -- for words that sit at fixed heights in cinematics
	for _, fn in layouts do
		fn(Kit.compact, Kit.size)
	end
	return s
end

-- Shows the controller icon for a button while a controller is in use. Nothing shows on touch or PC.
-- context is the screen it works on, or "any".
function Kit.hint(parent, context, pad, props)
	local size = props and props.Size or 34
	local holder = make("Frame", { Name = "Hint", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = 9, Visible = false, Parent = parent })
	for name, value in props or {} do
		if name ~= "Size" then
			holder[name] = value
		end
	end
	local picture = make("ImageLabel", { Name = "Pad", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 9, Parent = holder })
	local cap = make("Frame", { Name = "Key", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, size * 0.8, 0, size * 0.8), BackgroundColor3 = C.White, ZIndex = 9, Parent = holder }, { Kit.corner(6), Kit.stroke(2.5), Kit.gradient(C.White, rgb(206, 212, 228)) })
	local words = make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, FontFace = HEAVY, TextSize = size * 0.42, TextColor3 = C.Ink, ZIndex = 10, Text = "", Parent = cap })
	local stop = Input.watch(function(mode, now)
		local here = context == "any" or context == now
		local text = nil
		picture.Visible = false
		if mode == "gamepad" and pad then
			local image, name = Input.picture(pad)
			picture.Visible, picture.Image = image ~= nil, image or ""
			text = if image then nil else name
		end
		cap.Visible, words.Text = text ~= nil, text or ""
		cap.Size = UDim2.fromOffset(math.max(size * 0.8, #(text or "") * size * 0.3 + size * 0.36), size * 0.8)
		holder.Visible = here and (picture.Visible or cap.Visible)
	end)
	holder.Destroying:Connect(stop)
	return holder
end

-- Faint studs over any surface.
function Kit.studs(parent, tile, transparency)
	if Art.studui then
		make("ImageLabel", { Name = "Studs", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = Art.studui, ImageTransparency = transparency or 0.86, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(tile or 26, tile or 26), Parent = parent }, { Kit.corner(5) })
	end
end

function Kit.tween(object, seconds, goal, style, direction)
	local tween = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	tween:Play()
	return tween
end

-- Fades text together with its outline.
function Kit.fade(label, seconds, to)
	Kit.tween(label, seconds, { TextTransparency = to })
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		Kit.tween(stroke, seconds, { Transparency = to })
	end
end

-- Bright bevelled button. Returns { root, label, set }.
function Kit.button(words, color, size, onClick, textSize, icon)
	local root = make("TextButton", { Name = "Button", Text = "", AutoButtonColor = false, Selectable = true, BackgroundColor3 = C.White, Size = size }, { Kit.corner(4), Kit.stroke(2.5) })
	local fill = Kit.gradient(color:Lerp(C.White, 0.16), color:Lerp(C.Ink, 0.16))
	fill.Parent = root
	Kit.studs(root, 22, 0.88)
	make("Frame", { Name = "Rim", Size = UDim2.new(1, -4, 1, -4), Position = UDim2.fromOffset(2, 2), BackgroundTransparency = 1, Parent = root }, { Kit.corner(3), Kit.stroke(1.5, color:Lerp(C.White, 0.45)) })
	local scale = make("UIScale", { Parent = root })
	local label = Kit.text(words, textSize or 20, { Name = "Label", Size = UDim2.new(1, if icon then -(textSize or 20) - 20 else -10, 1, 0), Position = UDim2.fromOffset(if icon then (textSize or 20) + 14 else 5, 0), TextWrapped = true }, 2.5)
	label.Parent = root
	if icon then
		Kit.icon(icon, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset((textSize or 20) + 8, (textSize or 20) + 8), Parent = root })
	end
	root.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			Kit.tween(scale, 0.07, { Scale = 0.92 })
		end
	end)
	root.InputEnded:Connect(function()
		Kit.tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	root.Activated:Connect(function()
		Sound.play("click", 1.1, 0.5)
		onClick()
	end)
	return {
		root = root, label = label,
		set = function(text, tint)
			label.Text = text
			local c = tint or color
			fill.Color = ColorSequence.new(c:Lerp(C.White, 0.16), c:Lerp(C.Ink, 0.16))
		end,
	}
end

Kit.lit = {}
Kit.turning = {} -- gradients that go round and round
game:GetService("RunService").RenderStepped:Connect(function()
	local now = os.clock()
	for _, gradient in Kit.turning do
		gradient.Rotation = now * 80 % 360
	end
	for i, one in Kit.lit do
		if one.on then
			local t = (now + i * 0.23) % 1.6
			local hop = if t < 0.5 then math.sin(t / 0.5 * math.pi) else 0
			one.picture.Position = one.home - UDim2.fromScale(0, hop * 0.14)
			one.picture.Rotation = if t < 0.9 then math.sin(t * 24) * 9 * (1 - t / 0.9) else 0
			one.stroke.Transparency = 0.25 + math.sin(now * 5) * 0.25
			one.streak.Position = UDim2.fromScale(-0.5 + t * 1.5, 0.5)
			one.ribbon.Rotation = math.sin(now * 3) * 2
		end
	end
end)

-- A sliding on/off switch.
function Kit.switch(size, onClick)
	local root = make("TextButton", { Name = "Switch", Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(size * 1.9, size), BackgroundColor3 = C.White }, { Kit.corner(size), Kit.stroke(3.5) })
	local fill = Kit.gradient(rgb(255, 92, 84), rgb(206, 26, 34))
	fill.Parent = root
	local word = Kit.text("OFF", size * 0.38, { Size = UDim2.fromOffset(size * 0.86, size), Position = UDim2.fromOffset(size * 0.96, 0), Parent = root }, 1.5)
	local dot = make("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, size * 0.5, 0.5, 0), Size = UDim2.fromOffset(size * 0.88, size * 0.88), BackgroundColor3 = C.White, Parent = root }, { Kit.corner(size), Kit.stroke(2.5) })
	root.Activated:Connect(function()
		Sound.play("click", 1.1, 0.5)
		onClick()
	end)
	local was
	return { root = root, set = function(on)
		if on == was then
			return
		end
		was = on
		word.Text = if on then "ON" else "OFF"
		word.Position = UDim2.fromOffset(if on then size * 0.08 else size * 0.96, 0)
		fill.Color = ColorSequence.new(if on then rgb(130, 255, 90) else rgb(255, 92, 84), if on then rgb(34, 176, 40) else rgb(206, 26, 34))
		Kit.tween(dot, 0.15, { Position = UDim2.new(0, if on then size * 1.4 else size * 0.5, 0.5, 0) })
	end }
end

-- A dark round button, the same shape as Roblox's own at the top of the screen. `alert` puts a red "!" on it.
function Kit.round(icon, name, size, onClick)
	local root = make("TextButton", { Name = name, Text = "", AutoButtonColor = true, Size = UDim2.fromOffset(size, size), BackgroundColor3 = rgb(18, 18, 24), BackgroundTransparency = 0.08 }, { Kit.corner(size) })
	Kit.icon(icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.76, 0.76), Parent = root })
	local badge = Kit.badge(root, size * 0.44)
	root.Activated:Connect(function()
		Sound.play("click", 1.1, 0.5)
		onClick()
	end)
	return { root = root, alert = function(words)
		badge.Visible = words ~= nil
		badge.Words.Text = words or ""
	end }
end
function Kit.badge(parent, size)
	local badge = make("Frame", { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -size * 0.14, 0, size * 0.14), Size = UDim2.fromOffset(size, size), BackgroundColor3 = rgb(240, 16, 30), Visible = false, ZIndex = 7, Parent = parent }, { Kit.corner(size), Kit.stroke(2) })
	Kit.text("", size * 0.68, { Name = "Words", Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = badge }, 1.5)
	return badge
end

-- Square icon button with its name along the bottom, like Shop and Index.
function Kit.tile(icon, words, color, size, onClick)
	local button = Kit.button("", color, UDim2.fromOffset(size * 1.14, size), onClick, 14)
	local root = button.root
	root.Name = words
	-- Flat, bright and rounded, a little wider than tall, with a thick black edge.
	for _, name in { "Studs", "Rim" } do
		local extra = root:FindFirstChild(name)
		if extra then
			extra:Destroy()
		end
	end
	root:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, size * 0.14)
	root:FindFirstChildOfClass("UIStroke").Thickness = size * 0.055
	root.UIGradient.Color = ColorSequence.new(color:Lerp(C.White, 0.08), color:Lerp(C.Ink, 0.06))
	if words == "Shop" then -- a rainbow that keeps turning behind the cart
		local band = {}
		for i, c in { rgb(255, 120, 60), rgb(255, 222, 50), rgb(90, 235, 90), rgb(50, 200, 255), rgb(120, 90, 255), rgb(240, 90, 230) } do
			band[i] = ColorSequenceKeypoint.new((i - 1) / 5, c)
		end
		root.UIGradient.Color = ColorSequence.new(band)
		table.insert(Kit.turning, root.UIGradient)
	end
	Kit.icon(icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.43), Size = UDim2.fromOffset(size * 0.92, size * 0.92), Rotation = -3, Parent = root })
	Kit.text(words, size * 0.25, { Name = "Words", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, size * 0.07), Size = UDim2.new(1.5, 0, 0, size * 0.3), ZIndex = 3 }, size * 0.045).Parent = root
	-- Something is waiting here: the tile lights up gold, its picture bounces, a shine runs across, and a ribbon says why.
	local picture = button.root:FindFirstChild("Icon_" .. icon)
	local glow = make("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 8, 1, 8), BackgroundTransparency = 1, Visible = false, Parent = button.root }, { Kit.corner(9), Kit.stroke(5, rgb(255, 214, 50)) })
	local clip = make("Frame", { Name = "Shine", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, Visible = false, ZIndex = 2, Parent = button.root })
	local streak = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-0.5, 0.5), Size = UDim2.new(0, size * 0.22, 2, 0), Rotation = 22, BackgroundColor3 = C.White, BackgroundTransparency = 0.45, ZIndex = 2, Parent = clip })
	local ribbon = make("Frame", { Name = "Ribbon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.82, 0, 0, size * 0.06), Size = UDim2.fromOffset(size * 0.76, size * 0.27), Rotation = 0, BackgroundColor3 = C.White, Visible = false, ZIndex = 5, Parent = button.root }, { Kit.corner(3), Kit.stroke(1.5, rgb(10, 92, 30)), Kit.gradient(rgb(50, 214, 74), rgb(24, 170, 52)) })
	local word = Kit.text("", size * 0.19, { Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = ribbon }, 2)
	local lit = { on = false, picture = picture, home = picture.Position, stroke = glow:FindFirstChildOfClass("UIStroke"), streak = streak, ribbon = ribbon }
	table.insert(Kit.lit, lit)
	button.ready = function(value)
		lit.on = value ~= nil
		clip.Visible, ribbon.Visible = lit.on, lit.on
		word.Text = value or ""
		if not lit.on then
			picture.Position, picture.Rotation = lit.home, -3
		end
	end
	return button
end

function Kit.card(size, a, b, props)
	local frame = make("Frame", { Size = size, BackgroundColor3 = C.White, ClipsDescendants = false }, { Kit.corner(6), Kit.stroke(3), Kit.gradient(a, b or a, 90) })
	Kit.studs(frame, 30, 0.9)
	for key, value in props or {} do
		frame[key] = value
	end
	return frame
end

-- A shop card: strong colour, faint studs, a thin light edge.
function Kit.plate(size, a, b, props, rotation)
	local frame = make("Frame", { Size = size, BackgroundColor3 = C.White, ClipsDescendants = true }, { Kit.corner(4), Kit.stroke(2, a:Lerp(C.White, 0.5)), Kit.gradient(a, b, rotation or 90) })
	Kit.studs(frame, 18, 0.92)
	for key, value in props or {} do
		frame[key] = value
	end
	return frame
end

-- Life for the fancy cards: pictures behind them, rainbow edges that travel, streaks of light, and sparkles.
-- One loop moves them all, and it only works on what is on screen.
local alive = {}
local function living(object, step)
	table.insert(alive, { object = object, step = step, at = #alive })
	return object
end
local function showing(object)
	while object and not object:IsA("LayerCollector") do
		if object:IsA("GuiObject") and not object.Visible then
			return false
		end
		object = object.Parent
	end
	return object ~= nil
end
game:GetService("RunService").RenderStepped:Connect(function()
	local now = os.clock()
	for i = #alive, 1, -1 do
		local one = alive[i]
		if not one.object.Parent then
			table.remove(alive, i)
		else
			-- Whether it can be seen is checked a few times a second, not every frame.
			if not one.look or now > one.look then
				one.look, one.on = now + 0.2, showing(one.object)
			end
			if one.on then
				one.step(now, one.at)
			end
		end
	end
end)
function Kit.backdrop(parent, art, clear)
	return make("ImageLabel", { Name = "Backdrop", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = Art[art] or "", ImageTransparency = clear or 0, ScaleType = Enum.ScaleType.Stretch, Parent = parent }, { Kit.corner(4) })
end
-- A sheet of hologram foil whose colours slide as you look at it.
function Kit.foil(parent, clear)
	local sheet = make("ImageLabel", { Name = "Foil", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = Art.holo or "", ImageTransparency = clear or 0.5, ScaleType = Enum.ScaleType.Stretch, Parent = parent }, { Kit.corner(4) })
	local wash = make("UIGradient", { Rotation = 30, Parent = sheet })
	return living(sheet, function(now, k)
		local h = now * 0.12 + k * 0.1
		wash.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHSV(h % 1, 0.45, 1)), ColorSequenceKeypoint.new(0.5, Color3.fromHSV((h + 0.33) % 1, 0.45, 1)), ColorSequenceKeypoint.new(1, Color3.fromHSV((h + 0.66) % 1, 0.45, 1)) })
	end)
end
-- A rainbow running round the edge of a card.
function Kit.rim(frame, thickness)
	local edge = frame:FindFirstChildOfClass("UIStroke")
	edge.Color, edge.Thickness = C.White, thickness or 3.5
	local colors = Kit.rainbow(0)
	colors.Parent = edge
	living(frame, function(now)
		colors.Rotation = (now * 110) % 360
	end)
	return frame
end
function Kit.sweep(parent, every)
	local clip = make("Frame", { Name = "Sweep", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = parent.ZIndex + 1, Parent = parent })
	local streak = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-0.3, 0.5), Size = UDim2.new(0, 34, 3, 0), Rotation = 24, BackgroundColor3 = C.White, BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = parent.ZIndex + 1, Parent = clip }, { make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }) })
	living(clip, function(now, k)
		streak.Position = UDim2.fromScale(-0.3 + ((now + k * 0.37) % (every or 2.6)) * 1.7, 0.5)
	end)
end
function Kit.sparkle(parent, spots)
	for n, s in spots do
		local one = make("ImageLabel", { Name = "Twinkle", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(s[1], s[2]), Size = UDim2.fromOffset(s[3], s[3]), Image = Art.twinkle or "", ZIndex = 4, Parent = parent })
		living(one, function(now, k)
			local t = math.max(0, math.sin(now * 2.2 + k * 1.9 + n))
			one.Size, one.Rotation = UDim2.fromOffset(s[3] * t, s[3] * t), now * 30
		end)
	end
end
-- Letters whose rainbow never stands still.
function Kit.prismText(label)
	Kit.rainbowText(label)
	local gradient = label:FindFirstChildOfClass("UIGradient")
	living(label, function(now)
		local keys = {}
		for i = 0, 5 do
			keys[i + 1] = ColorSequenceKeypoint.new(i / 5, Color3.fromHSV((i / 6 - now * 0.25) % 1, 0.62, 1))
		end
		gradient.Color = ColorSequence.new(keys)
	end)
	return label
end

-- Sun rays behind an item.
function Kit.rays(parent, color, count, props)
	local holder = make("Frame", { Name = "Rays", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Parent = parent })
	local spin = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, Parent = holder })
	for i = 1, count or 8 do
		make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(20, 900), Rotation = i * 180 / (count or 8), BackgroundColor3 = color, BackgroundTransparency = 0.72, Parent = spin }, {
			make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.1), NumberSequenceKeypoint.new(1, 1) }) }),
		})
	end
	for key, value in props or {} do
		holder[key] = value
	end
	return holder, spin
end

function Kit.bar(size, color)
	local frame = make("Frame", { Size = size, BackgroundColor3 = C.Ink }, { Kit.corner(12), Kit.stroke(3) })
	local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.White, Parent = frame }, { Kit.corner(12), Kit.gradient(color:Lerp(C.White, 0.25), color:Lerp(C.Ink, 0.15)) })
	return frame, function(amount)
		Kit.tween(fill, 0.2, { Size = UDim2.fromScale(math.clamp(amount, 0, 1), 1) })
	end
end

function Kit.scroll(props)
	local frame = make("ScrollingFrame", { BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8, ScrollBarImageColor3 = rgb(210, 210, 224), ScrollingDirection = Enum.ScrollingDirection.Y, Selectable = false })
	for key, value in props do
		frame[key] = value
	end
	return frame
end

function Kit.viewport(model, props, yaw, pitch)
	local view = make("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = rgb(186, 182, 200), LightColor = rgb(255, 250, 236), LightDirection = Vector3.new(-0.6, -1, 0.7) })
	for key, value in props or {} do
		view[key] = value
	end
	local camera = make("Camera", { FieldOfView = 30, Parent = view })
	view.CurrentCamera = camera
	model.Parent = view
	local cf, size = model:GetBoundingBox()
	local reach = math.max(size.X, size.Y, size.Z) * 0.6 / math.tan(math.rad(15))
	camera.CFrame = CFrame.new(cf.Position) * CFrame.Angles(0, math.rad(yaw or 210), 0) * CFrame.Angles(math.rad(-(pitch or 12)), 0, 0) * CFrame.new(0, 0, reach)
	return view
end

function Kit.clear(parent)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local current = nil
-- Only one panel is ever open. Opening another closes the last.
function Kit.panel(gui, title, icon, color, size)
	local shade = make("TextButton", { Name = title .. "Shade", Text = "", AutoButtonColor = false, Selectable = false, BackgroundColor3 = C.Ink, BackgroundTransparency = 1, Size = UDim2.new(1, 400, 1, 400), Position = UDim2.fromOffset(-200, -200), Visible = false, ZIndex = 4, Parent = gui })
	local root = make("Frame", { Name = title, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 10), Size = UDim2.fromOffset(size.X, size.Y), BackgroundColor3 = C.White, Visible = false, Active = true, ZIndex = 5, Parent = gui }, { Kit.stroke(3.5), Kit.gradient(rgb(54, 52, 70), rgb(32, 31, 42)) })
	Kit.studs(root, 30, 0.95)
	local scale = make("UIScale", { Parent = root })
	-- The bar on top is wider than the window under it, with the picture breaking out of its corner.
	local header = make("Frame", { Name = "Header", Position = UDim2.fromOffset(-13, -6), Size = UDim2.new(1, 26, 0, 72), BackgroundColor3 = C.White, ZIndex = 3, Parent = root }, { Kit.stroke(3.5), Kit.gradient(color, color:Lerp(rgb(255, 255, 150), 0.42), 0) })
	header.UIGradient.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, color:Lerp(C.Ink, 0.06)), ColorSequenceKeypoint.new(0.55, color:Lerp(rgb(255, 255, 190), 0.5)), ColorSequenceKeypoint.new(1, color:Lerp(C.Ink, 0.04)) })
	local glass = make("Frame", { Name = "Glass", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3, Parent = header })
	Kit.studs(glass, 20, 0.9)
	for i, x in { 0.38, 0.5, 0.56 } do
		make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.5), Size = UDim2.fromOffset(({ 46, 20, 9 })[i], 190), Rotation = 40, BackgroundColor3 = C.White, BackgroundTransparency = 0.66, BorderSizePixel = 0, ZIndex = 3, Parent = glass })
	end
	make("Frame", { Name = "Lip", Position = UDim2.new(0, 0, 1, -7), Size = UDim2.new(1, 0, 0, 7), BackgroundColor3 = color:Lerp(C.Ink, 0.3), BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 3, Parent = header })
	make("Frame", { Name = "Shine", Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = C.White, BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 3, Parent = header })
	Kit.icon(icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(52, 31), Size = UDim2.fromOffset(84, 84), Rotation = -7, ZIndex = 4, Parent = header })
	Kit.sweep(header, 4)
	local label = Kit.text(title, 40, { Size = UDim2.new(1, -190, 1, -4), Position = UDim2.fromOffset(100, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = header }, 5)
	local body = make("Frame", { Name = "Body", Size = UDim2.new(1, -24, 1, -84), Position = UDim2.fromOffset(12, 76), BackgroundTransparency = 1, Parent = root })
	local panel = { root = root, body = body, title = label, visible = false, fit = 1 }
	-- Lists get shorter on small screens. Anything that can't scroll is scaled to fit instead.
	function panel.layout()
		local canvas = Kit.size
		local room = Vector2.new(canvas.X - (if panel.side then 190 else 50), canvas.Y - 34)
		local tall = size.Y
		if body:FindFirstChild("Scroll") and not panel.fixed then
			tall = math.clamp(room.Y, 300, size.Y)
		end
		root.Size = UDim2.fromOffset(size.X, tall)
		root.Position = UDim2.new(0.5, if panel.side then -48 else 0, 0.5, 8)
		panel.fit = math.min(1, room.X / size.X, room.Y / tall)
		scale.Scale = panel.fit
	end
	Kit.onLayout(function()
		panel.layout()
	end)
	function panel.open()
		if current and current ~= panel then
			current.close()
		end
		current, panel.visible = panel, true
		panel.layout()
		if panel.onOpen then
			panel.onOpen()
		end
		root.Visible, shade.Visible = true, true
		scale.Scale = 0.75 * panel.fit
		Kit.tween(scale, 0.24, { Scale = panel.fit }, Enum.EasingStyle.Back)
		Input.update()
		Kit.tween(shade, 0.2, { BackgroundTransparency = 0.45 })
		local blur = game:GetService("Lighting"):FindFirstChild("Blur")
		if blur then
			Kit.tween(blur, 0.2, { Size = 14 })
		end
	end
	function panel.close()
		if current == panel then
			current = nil
			local blur = game:GetService("Lighting"):FindFirstChild("Blur")
			if blur then
				Kit.tween(blur, 0.15, { Size = 0 })
			end
		end
		panel.visible, shade.Visible = false, false
		Kit.tween(scale, 0.12, { Scale = 0.8 * panel.fit })
		Input.update()
		task.delay(0.12, function()
			root.Visible = panel.visible
		end)
	end
	local function shut()
		panel.close()
	end
	shade.Activated:Connect(shut)
	local close = Kit.button("X", rgb(240, 20, 30), UDim2.fromOffset(56, 54), shut, 30)
	close.root.Name = "Close"
	close.root.Position = UDim2.new(1, -50, 0, 2)
	close.root.UICorner.CornerRadius = UDim.new(0, 2)
	Kit.hint(close.root, "panel", Enum.KeyCode.ButtonB)
	close.root.ZIndex = 12
	close.root.Parent = root
	return panel
end
function Kit.current()
	return current
end

-- Controller focus: a thick gold frame with the A icon, kept on something useful at all times.
local badge = nil
local function first(panel)
	local best, score = nil, math.huge
	local tries = { panel.focus and panel.focus() or false }
	if tries[1] then
		return tries[1]
	end
	for _, d in panel.body:GetDescendants() do
		if d:IsA("GuiButton") and d.Selectable and d.Visible and d.AbsoluteSize.X > 0 then
			local at = d.AbsolutePosition
			if at.Y * 3 + at.X < score then
				best, score = d, at.Y * 3 + at.X
			end
		end
	end
	return best or panel.body:FindFirstChildWhichIsA("TextButton", true) or panel.root:FindFirstChild("Close")
end
function Kit.startFocus(gui, canvas)
	local frame = make("Frame", { Name = "Focus", Size = UDim2.new(1, 10, 1, 10), Position = UDim2.fromOffset(-5, -5), BackgroundTransparency = 1 }, { Kit.corner(10), Kit.stroke(5, C.Gold) })
	gui.SelectionImageObject = frame
	local legend = make("Frame", { Name = "Legend", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(620, 40), BackgroundTransparency = 1, Visible = false, ZIndex = 13, Parent = canvas }, { Kit.list(8, true, Enum.HorizontalAlignment.Center) })
	for i, item in { { Enum.KeyCode.ButtonA, "SELECT" }, { Enum.KeyCode.ButtonB, "CLOSE" }, { Enum.KeyCode.Thumbstick2, "SCROLL" } } do
		local cell = make("Frame", { Name = item[2], LayoutOrder = i, Size = UDim2.fromOffset(142, 38), BackgroundTransparency = 1, ZIndex = 13, Parent = legend })
		Kit.hint(cell, "panel", item[1], { Position = UDim2.fromOffset(20, 19), Size = 36 })
		Kit.text(item[2], 18, { Position = UDim2.fromOffset(44, 0), Size = UDim2.new(1, -44, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13, Parent = cell })
	end
	local function mark()
		if badge then
			badge:Destroy()
			badge = nil
		end
		local at = GuiService.SelectedObject
		if at and Input.mode == "gamepad" and not at:FindFirstChild("Hint") then
			badge = Kit.hint(at, "any", Enum.KeyCode.ButtonA, { Position = UDim2.new(1, -4, 1, -4), Size = 38 })
		end
	end
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(mark)
	task.spawn(function()
		while true do
			local pad = Input.mode == "gamepad"
			local at = GuiService.SelectedObject
			if pad and current then
				-- A page laid over the window takes the highlight until it is gone.
				local over = current.root:FindFirstChild("Picker")
				if over and over.Visible then
					if not at or not at:IsDescendantOf(over) then
						local people = over:FindFirstChild("People")
						GuiService.SelectedObject = (people and people:FindFirstChildWhichIsA("TextButton")) or over:FindFirstChildWhichIsA("TextButton")
					end
				elseif not at or not at:IsDescendantOf(current.root) or (over and at:IsDescendantOf(over)) then
					GuiService.SelectedObject = first(current)
				end
				local list = current.body:FindFirstChild("Scroll")
				local push = Input.stick(Enum.KeyCode.Thumbstick2)
				if list and push.Y ~= 0 then
					list.CanvasPosition -= Vector2.new(0, push.Y * math.abs(push.Y) * 44)
				end
			elseif at then
				GuiService.SelectedObject = nil
			end
			Input.hold(pad and current ~= nil)
			legend.Visible = pad and current ~= nil and not Kit.compact
			task.wait(if pad and current then 0.02 else 0.12)
		end
	end)
end

function Kit.anyOpen(): boolean
	return current ~= nil
end
function Kit.closeAll(): boolean
	if current then
		current.close()
		return true
	end
	return false
end

return Kit
