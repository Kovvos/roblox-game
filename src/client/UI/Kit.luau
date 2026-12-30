--!strict
-- The one UI kit. Every screen uses these parts, colours and sizes.
local TweenService = game:GetService("TweenService")
local Sound = require(script.Parent.Parent.Controllers.Sound)
local State = require(script.Parent.Parent.Controllers.State)

local Kit = {}
local rgb = Color3.fromRGB

Kit.Color = {
	Ink = rgb(44, 34, 46),
	Cream = rgb(255, 247, 230),
	Sand = rgb(242, 222, 186),
	Tan = rgb(214, 184, 140),
	Orange = rgb(255, 134, 58),
	Gold = rgb(255, 206, 64),
	Green = rgb(96, 200, 84),
	Red = rgb(238, 84, 80),
	Blue = rgb(66, 156, 236),
	Purple = rgb(158, 96, 232),
	Teal = rgb(44, 178, 168),
	Grey = rgb(158, 150, 156),
	White = rgb(255, 255, 255),
}
Kit.Display = Enum.Font.LuckiestGuy
Kit.Body = Enum.Font.FredokaOne

function Kit.make(class: string, props: { [string]: any }, children: { Instance }?): any
	local object = Instance.new(class :: any) :: any
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
	end
	local parent = props.Parent
	for key, value in props do
		if key ~= "Parent" then
			object[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = object
	end
	object.Parent = parent
	return object
end
local make = Kit.make

function Kit.corner(radius: number?): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 14) })
end

function Kit.stroke(thickness: number?, color: Color3?, onText: boolean?): UIStroke
	return make("UIStroke", {
		Thickness = thickness or 4,
		Color = color or Kit.Color.Ink,
		LineJoinMode = Enum.LineJoinMode.Round,
		ApplyStrokeMode = if onText then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border,
	})
end

function Kit.pad(x: number, y: number?): UIPadding
	local h, v = UDim.new(0, x), UDim.new(0, y or x)
	return make("UIPadding", { PaddingLeft = h, PaddingRight = h, PaddingTop = v, PaddingBottom = v })
end

function Kit.list(gap: number, horizontal: boolean?, align: Enum.HorizontalAlignment?): UIListLayout
	return make("UIListLayout", {
		Padding = UDim.new(0, gap),
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		VerticalAlignment = if horizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
	})
end

-- Body text. Pass outline for the chunky display style.
function Kit.text(text: string, size: number, props: { [string]: any }?, outline: number?): TextLabel
	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		Font = if outline then Kit.Display else Kit.Body,
		Text = text,
		TextSize = size,
		TextColor3 = if outline then Kit.Color.White else Kit.Color.Ink,
		Size = UDim2.new(1, 0, 0, size + 4),
	})
	if outline then
		Kit.stroke(outline, nil, true).Parent = label
	end
	for key, value in props or {} do
		label[key] = value
	end
	return label
end

function Kit.tween(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local tween = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	tween:Play()
	return tween
end

export type Button = {
	root: TextButton,
	face: Frame,
	label: TextLabel,
	set: (text: string, color: Color3?, enabled: boolean?) -> (),
}

-- A raised button that drops onto its lip when pressed.
function Kit.button(text: string, color: Color3, size: UDim2, onClick: () -> (), textSize: number?): Button
	local root = make("TextButton", { Name = "Button", Text = "", AutoButtonColor = false, BackgroundColor3 = Kit.Color.Ink, Size = size }, { Kit.corner(), Kit.stroke() })
	local face = make("Frame", { Name = "Face", Size = UDim2.new(1, 0, 1, -6), BackgroundColor3 = color, Parent = root }, { Kit.corner() })
	make("Frame", { Name = "Shine", Size = UDim2.new(1, -16, 0, 5), Position = UDim2.fromOffset(8, 5), BackgroundColor3 = Kit.Color.White, BackgroundTransparency = 0.62, Parent = face }, { Kit.corner(3) })
	local label = Kit.text(text, textSize or 22, { Name = "Label", Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(6, 1), TextWrapped = true }, 2.5)
	label.Parent = face
	local enabled = true

	local function press(down: boolean)
		Kit.tween(face, 0.08, { Position = UDim2.fromOffset(0, if down then 5 else 0) })
	end
	root.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			press(true)
		end
	end)
	root.InputEnded:Connect(function()
		press(false)
	end)
	root.Activated:Connect(function()
		press(true)
		task.delay(0.08, press, false)
		Sound.play("click", if enabled then 1.1 else 0.7, 0.5)
		onClick()
	end)
	return {
		root = root,
		face = face,
		label = label,
		set = function(newText: string, newColor: Color3?, isEnabled: boolean?)
			label.Text = newText
			enabled = isEnabled ~= false
			face.BackgroundColor3 = if enabled then newColor or color else Kit.Color.Grey
		end,
	}
end

function Kit.card(size: UDim2, color: Color3?, props: { [string]: any }?): Frame
	local frame = make("Frame", { Size = size, BackgroundColor3 = color or Kit.Color.White }, { Kit.corner(), Kit.stroke(3) })
	for key, value in props or {} do
		frame[key] = value
	end
	return frame
end

function Kit.bar(size: UDim2, color: Color3): (Frame, (number) -> ())
	local frame = make("Frame", { Size = size, BackgroundColor3 = Kit.Color.Ink, ClipsDescendants = true }, { Kit.corner(10), Kit.stroke(3) })
	local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, Parent = frame }, { Kit.corner(10) })
	return frame, function(amount: number)
		Kit.tween(fill, 0.25, { Size = UDim2.fromScale(math.clamp(amount, 0, 1), 1) })
	end
end

function Kit.scroll(props: { [string]: any }): ScrollingFrame
	local frame = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Kit.Color.Ink,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	for key, value in props do
		frame[key] = value
	end
	return frame
end

-- Shows any model as a crisp little 3D picture.
function Kit.viewport(model: Model, props: { [string]: any }?, yaw: number?, pitch: number?): ViewportFrame
	local view = make("ViewportFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Ambient = rgb(176, 172, 188),
		LightColor = rgb(255, 250, 236),
		LightDirection = Vector3.new(-0.6, -1, 0.7),
	})
	for key, value in props or {} do
		(view :: any)[key] = value
	end
	local camera = make("Camera", { FieldOfView = 30, Parent = view })
	view.CurrentCamera = camera
	model.Parent = view
	local cf, size = model:GetBoundingBox()
	local reach = math.max(size.X, size.Y, size.Z) * 0.62 / math.tan(math.rad(15))
	camera.CFrame = CFrame.new(cf.Position) * CFrame.Angles(0, math.rad(yaw or 200), 0) * CFrame.Angles(math.rad(-(pitch or 12)), 0, 0) * CFrame.new(0, 0, reach)
	return view
end

function Kit.clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

export type Panel = { root: Frame, body: Frame, title: TextLabel, open: () -> (), close: () -> (), isOpen: () -> boolean, onOpen: (() -> ())? }

local current: Panel? = nil

-- Only one panel is ever open. Opening another closes the last.
function Kit.panel(gui: Instance, title: string, color: Color3, size: Vector2): Panel
	local root = make("Frame", {
		Name = title, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = Kit.Color.Cream, Visible = false, Active = true, ZIndex = 5, Parent = gui,
	}, { Kit.corner(20), Kit.stroke(5) })
	local scale = make("UIScale", { Scale = 1, Parent = root })
	local header = make("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = color, Parent = root }, { Kit.corner(20) })
	make("Frame", { Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -20), BackgroundColor3 = color, Parent = header })
	make("Frame", { Size = UDim2.new(1, 0, 0, 5), Position = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Kit.Color.Ink, Parent = header })
	local label = Kit.text(title, 38, { Size = UDim2.new(1, -100, 1, 0), Position = UDim2.fromOffset(24, 2), TextXAlignment = Enum.TextXAlignment.Left }, 4)
	label.Parent = header
	local body = make("Frame", { Name = "Body", Size = UDim2.new(1, -36, 1, -98), Position = UDim2.fromOffset(18, 82), BackgroundTransparency = 1, Parent = root })
	local open = false
	local panel: any = {}
	local fields: any = {
		root = root,
		body = body,
		title = label,
		isOpen = function()
			return open
		end,
		open = function()
			local last = current :: any
			if last and last ~= panel then
				last.close()
			end
			current = panel
			open = true
			local onOpen = panel.onOpen :: (() -> ())?
			if onOpen then
				onOpen()
			end
			root.Visible = true
			if State.setting("reduced") then
				scale.Scale = 1
			else
				scale.Scale = 0.8
				Kit.tween(scale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end,
		close = function()
			open = false
			if current == panel then
				current = nil
			end
			if State.setting("reduced") then
				root.Visible = false
				return
			end
			Kit.tween(scale, 0.14, { Scale = 0.85 })
			task.delay(0.14, function()
				if not open then
					root.Visible = false
				end
			end)
		end,
	}
	for key, value in fields do
		panel[key] = value
	end
	local close = Kit.button("X", Kit.Color.Red, UDim2.fromOffset(48, 46), function()
		panel.close()
	end, 24)
	close.root.Position = UDim2.new(1, -60, 0, 8)
	close.root.Parent = header
	return panel :: Panel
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

-- A row of tabs. Calls onPick with the tab's number.
function Kit.tabs(parent: Instance, names: { string }, color: Color3, onPick: (number) -> ()): (number) -> ()
	local row = make("Frame", { Name = "Tabs", Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, Parent = parent }, { Kit.list(12, true) })
	local buttons: { Button } = {}
	local function pick(n: number)
		for i, button in buttons do
			button.face.BackgroundColor3 = if i == n then color else Kit.Color.Tan
		end
		onPick(n)
	end
	for i, name in names do
		local button = Kit.button(name, Kit.Color.Tan, UDim2.new(1 / #names, -12 * (#names - 1) / #names, 1, 0), function()
			pick(i)
		end, 19)
		button.root.LayoutOrder = i
		button.root.Parent = row
		buttons[i] = button
	end
	return pick
end

return Kit
