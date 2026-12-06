--[[
	ext.ui  |  external-style ui library for roblox
	instance based, no dependencies, single file

	local library = loadstring(readfile("ext_ui.lua"))()
	see example.lua for every element
]]

local cloneref = cloneref or function(x)
	return x
end

local function service(name)
	return cloneref(game:GetService(name))
end

local uis = service("UserInputService")
local tween_service = service("TweenService")
local run = service("RunService")
local players = service("Players")
local coregui = service("CoreGui")
local http = service("HttpService")
local stats_service = service("Stats")

local lp = players.LocalPlayer
local env = (getgenv and getgenv()) or _G

if env.ext_ui then
	pcall(function()
		env.ext_ui:unload()
	end)
end

local rgb, hsv = Color3.fromRGB, Color3.fromHSV
local floor, clamp = math.floor, math.clamp
local kp = ColorSequenceKeypoint.new
local nkp = NumberSequenceKeypoint.new

local FONT, FONT_BOLD = Enum.Font.GothamMedium, Enum.Font.GothamBold
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

--// library table
local library = {
	version = "1.0.0",
	folder = "ext_ui",
	flags = {},
	setters = {},
	ignored = {},
	connections = {},
	themed = {},
	theme_hooks = {},
	stat_listeners = {},
	stats = { fps = 0, ping = 0 },
	kb_enabled = true,
	popup = nil,
	theme = {
		accent = rgb(108, 124, 255),
		window = rgb(14, 14, 18),
		sidebar = rgb(18, 18, 23),
		card = rgb(21, 21, 27),
		element = rgb(30, 30, 38),
		hover = rgb(40, 40, 51),
		border = rgb(38, 38, 48),
		text = rgb(228, 228, 236),
		subtext = rgb(138, 138, 154),
	},
}

env.ext_ui = library

local T = library.theme

--// helpers
local defaults = {
	Frame = { BorderSizePixel = 0 },
	TextLabel = { BorderSizePixel = 0, BackgroundTransparency = 1, Font = FONT, TextSize = 12, TextColor3 = T.text },
	TextButton = {
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Font = FONT,
		TextSize = 12,
		TextColor3 = T.text,
	},
	TextBox = {
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		Font = FONT,
		TextSize = 12,
		ClearTextOnFocus = false,
		Text = "",
		TextColor3 = T.text,
	},
	ImageLabel = { BorderSizePixel = 0, BackgroundTransparency = 1 },
	ScrollingFrame = { BorderSizePixel = 0, BackgroundTransparency = 1 },
}

local function new(class, props, parent)
	local inst = Instance.new(class)
	local base = defaults[class]

	if base then
		for k, v in next, base do
			inst[k] = v
		end
	end

	if props then
		for k, v in next, props do
			inst[k] = v
		end
	end

	if parent then
		inst.Parent = parent
	end

	return inst
end

local function opts(value, key)
	if type(value) == "string" then
		return { [key] = value }
	end

	return value or {}
end

local function themed(inst, prop, key)
	inst[prop] = library.theme[key]
	library.themed[#library.themed + 1] = { inst, prop, key }
	return inst
end

local function corner(inst, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 4) }, inst)
end

local function stroke(inst, key, thickness)
	local s = new("UIStroke", {
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, inst)

	themed(s, "Color", key or "border")

	return s
end

local function pad(inst, l, t, r, b)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, l or 0),
		PaddingTop = UDim.new(0, t or l or 0),
		PaddingRight = UDim.new(0, r or l or 0),
		PaddingBottom = UDim.new(0, b or t or l or 0),
	}, inst)
end

local function list(parent, padding, extra)
	local layout = new("UIListLayout", {
		Padding = UDim.new(0, padding or 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, parent)

	if extra then
		for k, v in next, extra do
			layout[k] = v
		end
	end

	return layout
end

local function tween(inst, props, duration, style, direction)
	local tw = tween_service:Create(
		inst,
		TweenInfo.new(duration or 0.15, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		props
	)
	tw:Play()
	return tw
end

local function connect(signal, callback)
	local connection = signal:Connect(callback)
	library.connections[#library.connections + 1] = connection
	return connection
end

local function safe(fn, ...)
	if type(fn) ~= "function" then
		return
	end

	local ok, err = pcall(fn, ...)

	if not ok then
		warn("[ext_ui] callback error: " .. tostring(err))
	end
end

local function rgb_str(c)
	return string.format("rgb(%d,%d,%d)", floor(c.R * 255 + 0.5), floor(c.G * 255 + 0.5), floor(c.B * 255 + 0.5))
end

local function mouse_over(gui)
	local m = uis:GetMouseLocation()
	local p, s = gui.AbsolutePosition, gui.AbsoluteSize
	return m.X >= p.X and m.X <= p.X + s.X and m.Y >= p.Y and m.Y <= p.Y + s.Y
end

-- calls fn(x, y) with the mouse position inside `frame` (0-1) while dragging
local function drag_region(frame, fn)
	local dragging = false

	local function update()
		local m = uis:GetMouseLocation()
		local p, s = frame.AbsolutePosition, frame.AbsoluteSize
		fn(clamp((m.X - p.X) / math.max(s.X, 1), 0, 1), clamp((m.Y - p.Y) / math.max(s.Y, 1), 0, 1))
	end

	connect(frame.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			update()
		end
	end)

	connect(uis.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end)

	connect(uis.InputChanged, function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			update()
		end
	end)
end

local function make_draggable(handle, target, on_start)
	local dragging, origin, start

	connect(handle.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			origin = uis:GetMouseLocation()
			start = target.Position

			if on_start then
				on_start()
			end
		end
	end)

	connect(uis.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end)

	connect(uis.InputChanged, function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = uis:GetMouseLocation() - origin
			target.Position =
				UDim2.new(start.X.Scale, start.X.Offset + delta.X, start.Y.Scale, start.Y.Offset + delta.Y)
		end
	end)
end

--// root gui + layers
local gui = new("ScreenGui", {
	Name = http:GenerateGUID(false),
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	IgnoreGuiInset = true,
	DisplayOrder = 10000,
})

if not pcall(function()
	gui.Parent = (gethui and gethui()) or coregui
end) then
	gui.Parent = coregui
end

local function layer(name, z)
	return new("Frame", {
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = z,
	}, gui)
end

local window_layer = layer("windows", 1)
local overlay = layer("overlay", 2)
local popup_layer = layer("popups", 3)

library.gui = gui

--// fps / ping
do
	local acc, frames = 0, 0

	connect(run.RenderStepped, function(dt)
		acc = acc + dt
		frames = frames + 1

		if acc >= 0.5 then
			library.stats.fps = floor(frames / acc + 0.5)
			acc, frames = 0, 0

			local ok, ping = pcall(function()
				return stats_service.Network.ServerStatsItem["Data Ping"]:GetValue()
			end)

			library.stats.ping = ok and floor(ping + 0.5) or 0

			for _, fn in ipairs(library.stat_listeners) do
				safe(fn)
			end
		end
	end)
end

--// core
function library:unload()
	for _, c in ipairs(self.connections) do
		pcall(function()
			c:Disconnect()
		end)
	end

	table.clear(self.connections)

	pcall(function()
		gui:Destroy()
	end)

	if env.ext_ui == self then
		env.ext_ui = nil
	end
end

function library:set_theme(key, color)
	self.theme[key] = color

	for _, e in ipairs(self.themed) do
		if e[3] == key then
			pcall(function()
				e[1][e[2]] = color
			end)
		end
	end

	for _, fn in ipairs(self.theme_hooks) do
		safe(fn)
	end
end

function library:close_popup()
	local p = self.popup

	if p then
		self.popup = nil
		safe(p.close)
	end
end

function library:open_popup(opener, frame, close)
	self:close_popup()
	self.popup = { opener = opener, frame = frame, close = close }
end

connect(uis.InputBegan, function(input)
	local p = library.popup

	if p and input.UserInputType == Enum.UserInputType.MouseButton1 then
		if not mouse_over(p.frame) and not mouse_over(p.opener) then
			library:close_popup()
		end
	end
end)

--// notifications
local notif_holder = new("Frame", {
	Name = "notifications",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -16),
	Size = UDim2.new(0, 270, 1, -32),
	BackgroundTransparency = 1,
}, overlay)

list(notif_holder, 8, {
	VerticalAlignment = Enum.VerticalAlignment.Bottom,
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
})

local notif_count = 0

function library:notify(props)
	props = props or {}

	local title = tostring(props.title or "notification")
	local text = tostring(props.text or "")
	local duration = props.time or 4
	local has_text = text ~= ""

	notif_count = notif_count + 1

	local wrapper = new("Frame", {
		Size = UDim2.new(1, 0, 0, has_text and 46 or 32),
		BackgroundTransparency = 1,
		LayoutOrder = notif_count,
	}, notif_holder)

	local card = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.new(0, 300, 0, 0),
	}, wrapper)
	themed(card, "BackgroundColor3", "window")
	corner(card, 5)
	stroke(card, "border")

	local bar = new("Frame", { Size = UDim2.new(0, 3, 1, -12), Position = UDim2.fromOffset(6, 6) }, card)
	themed(bar, "BackgroundColor3", "accent")
	corner(bar, 2)

	new("TextLabel", {
		Text = title,
		Font = FONT_BOLD,
		TextXAlignment = LEFT,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(18, has_text and 6 or 0),
		Size = UDim2.new(1, -26, 0, has_text and 16 or 30),
	}, card)

	if has_text then
		new("TextLabel", {
			Text = text,
			TextSize = 11,
			TextColor3 = T.subtext,
			TextXAlignment = LEFT,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(18, 22),
			Size = UDim2.new(1, -26, 0, 14),
		}, card)
	end

	local progress = new("Frame", {
		Position = UDim2.new(0, 6, 1, -4),
		Size = UDim2.new(1, -12, 0, 2),
		BackgroundTransparency = 0.4,
	}, card)
	themed(progress, "BackgroundColor3", "accent")

	tween(card, { Position = UDim2.new() }, 0.25)
	tween(progress, { Size = UDim2.new(0, 0, 0, 2) }, duration, Enum.EasingStyle.Linear)

	task.delay(duration, function()
		tween(card, { Position = UDim2.new(0, 300, 0, 0) }, 0.2)
		task.wait(0.22)
		wrapper:Destroy()
	end)
end

--// watermark
function library:watermark(props)
	props = opts(props, "name")

	local name = props.name or "external"

	local frame = new("Frame", {
		Position = UDim2.fromOffset(16, 16),
		Size = UDim2.new(0, 0, 0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
	}, overlay)
	themed(frame, "BackgroundColor3", "window")
	corner(frame, 4)
	stroke(frame, "border")
	pad(frame, 10, 0)

	local bar = new("Frame", { Position = UDim2.fromOffset(-10, 0), Size = UDim2.fromOffset(2, 26) }, frame)
	themed(bar, "BackgroundColor3", "accent")

	local label = new("TextLabel", {
		RichText = true,
		TextXAlignment = LEFT,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
	}, frame)

	local function update()
		label.Text = string.format(
			'<font color="%s">%s</font>  |  %d fps  |  %d ms',
			rgb_str(library.theme.accent),
			name,
			library.stats.fps,
			library.stats.ping
		)
	end

	update()
	library.stat_listeners[#library.stat_listeners + 1] = update
	library.theme_hooks[#library.theme_hooks + 1] = update

	make_draggable(frame, frame)

	local obj = { frame = frame }

	function obj:set_visible(v)
		frame.Visible = v
	end

	return obj
end

--// keybind list
local kb = { entries = {} }

kb.frame = new("Frame", {
	Name = "keybinds",
	Position = UDim2.new(0, 16, 0.4, 0),
	Size = UDim2.new(0, 170, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	Visible = false,
}, overlay)
themed(kb.frame, "BackgroundColor3", "window")
corner(kb.frame, 4)
stroke(kb.frame, "border")
list(kb.frame, 0)

do
	local header = new("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, LayoutOrder = 1 }, kb.frame)

	new("TextLabel", {
		Text = "keybinds",
		Font = FONT_BOLD,
		TextXAlignment = LEFT,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -20, 1, 0),
	}, header)

	local line = new("Frame", { Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1) }, header)
	themed(line, "BackgroundColor3", "accent")

	kb.holder = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
	}, kb.frame)
	list(kb.holder, 2)
	pad(kb.holder, 10, 6)

	make_draggable(header, kb.frame)
end

function kb.refresh()
	local any = false

	for _, label in ipairs(kb.entries) do
		if label.Visible then
			any = true
			break
		end
	end

	kb.frame.Visible = library.kb_enabled and any
end

function library:set_keybind_list(v)
	self.kb_enabled = v
	kb.refresh()
end

function library:register_keybind(name)
	local label = new("TextLabel", {
		RichText = true,
		TextXAlignment = LEFT,
		Size = UDim2.new(1, 0, 0, 16),
		Visible = false,
		LayoutOrder = #kb.entries + 1,
	}, kb.holder)

	kb.entries[#kb.entries + 1] = label

	return function(active, key_text, mode)
		label.Text = string.format(
			'<font color="%s">[%s]</font> %s <font color="rgb(138,138,154)">%s</font>',
			rgb_str(library.theme.accent),
			key_text,
			name,
			mode
		)
		label.Visible = active
		kb.refresh()
	end
end

--// keybind element
local key_names = {
	LeftShift = "lshift",
	RightShift = "rshift",
	LeftControl = "lctrl",
	RightControl = "rctrl",
	LeftAlt = "lalt",
	RightAlt = "ralt",
	MouseButton1 = "mouse1",
	MouseButton2 = "mouse2",
	MouseButton3 = "mouse3",
	Return = "enter",
	Backspace = "bksp",
	Space = "space",
	CapsLock = "caps",
	Insert = "ins",
	Delete = "del",
	Escape = "esc",
}

for i, n in ipairs({ "Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" }) do
	key_names[n] = tostring(i - 1)
end

local function key_text(k)
	if not k then
		return "none"
	end

	return (key_names[k.Name] or k.Name):lower()
end

local function same_key(input, key)
	if not key then
		return false
	end

	if input.UserInputType == Enum.UserInputType.Keyboard then
		return input.KeyCode == key
	end

	return input.UserInputType == key
end

local modes = { "toggle", "hold", "always" }

local function build_keybind(parent, props, display)
	local flag = props.flag or (display .. "_keybind")
	local key = props.default or props.key
	local mode = props.mode or "toggle"
	local fixed = props.fixed_mode
	local cb = props.callback
	local active = mode == "always"
	local listening = false
	local entry = props.list ~= false and library:register_keybind(props.display or display) or nil

	local chip = new("TextButton", {
		Size = UDim2.new(0, 0, 0, 16),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		TextColor3 = T.subtext,
		TextSize = 11,
		LayoutOrder = 1,
	}, parent)
	themed(chip, "BackgroundColor3", "element")
	corner(chip, 3)
	stroke(chip, "border")
	pad(chip, 6, 0)

	local function refresh_chip()
		chip.Text = listening and "[...]" or ("[" .. key_text(key) .. "]")
	end

	local function publish()
		library.flags[flag] = { key = key, mode = mode, active = active }

		if entry then
			entry(active, key_text(key), mode)
		end

		safe(cb, active, key)
	end

	connect(uis.InputBegan, function(input, gp)
		if gp or listening or mode == "always" or not same_key(input, key) then
			return
		end

		if mode == "toggle" then
			active = not active
		else
			active = true
		end

		publish()
	end)

	connect(uis.InputEnded, function(input)
		if mode == "hold" and active and same_key(input, key) then
			active = false
			publish()
		end
	end)

	connect(chip.MouseButton1Click, function()
		if listening then
			return
		end

		listening = true
		refresh_chip()

		local conn
		conn = uis.InputBegan:Connect(function(input)
			local picked

			if input.UserInputType == Enum.UserInputType.Keyboard then
				picked = input.KeyCode
			elseif
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.MouseButton2
				or input.UserInputType == Enum.UserInputType.MouseButton3
			then
				picked = input.UserInputType
			end

			if not picked then
				return
			end

			conn:Disconnect()

			if picked == Enum.KeyCode.Escape or picked == Enum.KeyCode.Backspace then
				key = nil
			else
				key = picked
			end

			if mode ~= "always" then
				active = false
			end

			task.defer(function()
				listening = false
				refresh_chip()
			end)

			publish()
		end)
	end)

	connect(chip.MouseButton2Click, function()
		if fixed then
			return
		end

		local index = table.find(modes, mode) or 1
		mode = modes[index % #modes + 1]
		active = mode == "always"

		refresh_chip()
		publish()

		library:notify({ title = display, text = "mode: " .. mode, time = 1.5 })
	end)

	local function set(v)
		if type(v) ~= "table" then
			return
		end

		key = v.key

		if v.mode and table.find(modes, v.mode) then
			mode = v.mode
		end

		active = mode == "always"

		refresh_chip()
		publish()
	end

	library.setters[flag] = set

	refresh_chip()
	publish()

	local obj = { flag = flag }

	function obj:set(v)
		set(v)
	end

	function obj:get()
		return library.flags[flag]
	end

	return obj
end

--// colorpicker element
local function build_colorpicker(parent, props, display)
	local flag = props.flag or (display .. "_color")
	local cb = props.callback
	local default = props.default or props.color or Color3.new(1, 1, 1)
	local h, s, v = default:ToHSV()
	local a = props.alpha or 1
	local rainbow = false

	local W, H = 200, 198

	local swatch = new("TextButton", {
		Size = UDim2.fromOffset(24, 12),
		BackgroundTransparency = 0,
		BackgroundColor3 = default,
		LayoutOrder = 2,
	}, parent)
	corner(swatch, 3)
	stroke(swatch, "border")

	local popup = new("Frame", { Visible = false, Size = UDim2.fromOffset(W, H) }, popup_layer)
	themed(popup, "BackgroundColor3", "card")
	corner(popup, 5)
	stroke(popup, "border")

	local sv = new("TextButton", {
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.fromOffset(W - 16, 120),
		BackgroundTransparency = 0,
		BackgroundColor3 = hsv(h, 1, 1),
	}, popup)
	corner(sv, 3)

	local white = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, sv)
	corner(white, 3)
	new("UIGradient", { Transparency = NumberSequence.new({ nkp(0, 0), nkp(1, 1) }) }, white)

	local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0) }, sv)
	corner(black, 3)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ nkp(0, 1), nkp(1, 0) }) }, black)

	local sv_cursor = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(8, 8),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, sv)
	corner(sv_cursor, 4)
	new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5 }, sv_cursor)

	local hue = new("TextButton", {
		Position = UDim2.fromOffset(8, 134),
		Size = UDim2.fromOffset(W - 16, 10),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, popup)
	corner(hue, 3)
	new("UIGradient", {
		Color = ColorSequence.new({
			kp(0, rgb(255, 0, 0)),
			kp(1 / 6, rgb(255, 255, 0)),
			kp(2 / 6, rgb(0, 255, 0)),
			kp(3 / 6, rgb(0, 255, 255)),
			kp(4 / 6, rgb(0, 0, 255)),
			kp(5 / 6, rgb(255, 0, 255)),
			kp(1, rgb(255, 0, 0)),
		}),
	}, hue)

	local hue_cursor = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(3, 14),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 2,
	}, hue)
	corner(hue_cursor, 1)

	local alpha_bar = new("TextButton", {
		Position = UDim2.fromOffset(8, 150),
		Size = UDim2.fromOffset(W - 16, 10),
		BackgroundTransparency = 0,
		BackgroundColor3 = rgb(58, 58, 66),
	}, popup)
	corner(alpha_bar, 3)

	local alpha_fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = default }, alpha_bar)
	corner(alpha_fill, 3)
	new("UIGradient", { Transparency = NumberSequence.new({ nkp(0, 1), nkp(1, 0) }) }, alpha_fill)

	local alpha_cursor = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(3, 14),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 2,
	}, alpha_bar)
	corner(alpha_cursor, 1)

	local input_box = new("TextBox", {
		Position = UDim2.fromOffset(8, 168),
		Size = UDim2.fromOffset(W - 16 - 68, 22),
		BackgroundTransparency = 0,
		PlaceholderText = "r, g, b",
		PlaceholderColor3 = T.subtext,
		TextXAlignment = LEFT,
	}, popup)
	themed(input_box, "BackgroundColor3", "element")
	corner(input_box, 3)
	stroke(input_box, "border")
	pad(input_box, 6, 0)

	local rainbow_btn = new("TextButton", {
		Text = "rainbow",
		TextSize = 11,
		TextColor3 = T.subtext,
		Position = UDim2.fromOffset(W - 8 - 62, 168),
		Size = UDim2.fromOffset(62, 22),
		BackgroundTransparency = 0,
	}, popup)
	themed(rainbow_btn, "BackgroundColor3", "element")
	corner(rainbow_btn, 3)
	stroke(rainbow_btn, "border")

	local function apply()
		local color = hsv(h, s, v)

		swatch.BackgroundColor3 = color
		sv.BackgroundColor3 = hsv(h, 1, 1)
		sv_cursor.Position = UDim2.fromScale(s, 1 - v)
		hue_cursor.Position = UDim2.fromScale(h, 0.5)
		alpha_fill.BackgroundColor3 = color
		alpha_cursor.Position = UDim2.fromScale(a, 0.5)

		if not input_box:IsFocused() then
			input_box.Text = string.format(
				"%d, %d, %d",
				floor(color.R * 255 + 0.5),
				floor(color.G * 255 + 0.5),
				floor(color.B * 255 + 0.5)
			)
		end

		library.flags[flag] = { color = color, alpha = a, rainbow = rainbow }
		safe(cb, color, a)
	end

	drag_region(sv, function(x, y)
		s, v = x, 1 - y
		apply()
	end)

	drag_region(hue, function(x)
		h = x
		apply()
	end)

	drag_region(alpha_bar, function(x)
		a = x
		apply()
	end)

	connect(input_box.FocusLost, function()
		local txt = input_box.Text
		local r, g, b = txt:match("(%d+)%D+(%d+)%D+(%d+)")

		if r then
			h, s, v = rgb(clamp(tonumber(r), 0, 255), clamp(tonumber(g), 0, 255), clamp(tonumber(b), 0, 255)):ToHSV()
		else
			local hex = (txt:gsub("#", ""))

			if #hex == 6 then
				local ok, color = pcall(Color3.fromHex, hex)

				if ok then
					h, s, v = color:ToHSV()
				end
			end
		end

		apply()
	end)

	connect(rainbow_btn.MouseButton1Click, function()
		rainbow = not rainbow
		rainbow_btn.TextColor3 = rainbow and library.theme.accent or library.theme.subtext

		if rainbow and s < 0.2 then
			s, v = 1, 1
		end

		apply()
	end)

	connect(run.Heartbeat, function()
		if rainbow then
			h = (os.clock() * 0.2) % 1
			apply()
		end
	end)

	local function hide()
		popup.Visible = false
	end

	local function show()
		local p, sz = swatch.AbsolutePosition, swatch.AbsoluteSize
		local vp = gui.AbsoluteSize
		local x = clamp(p.X + sz.X - W, 8, math.max(vp.X - W - 8, 8))
		local y = p.Y + sz.Y + 4

		if y + H > vp.Y - 8 then
			y = p.Y - H - 4
		end

		popup.Position = UDim2.fromOffset(x, y)
		popup.Visible = true
	end

	connect(swatch.MouseButton1Click, function()
		if library.popup and library.popup.opener == swatch then
			library:close_popup()
		else
			library:open_popup(swatch, popup, hide)
			show()
		end
	end)

	local function set(val)
		if type(val) ~= "table" then
			return
		end

		if typeof(val.color) == "Color3" then
			h, s, v = val.color:ToHSV()
		end

		a = val.alpha or a
		rainbow = val.rainbow and true or false
		rainbow_btn.TextColor3 = rainbow and library.theme.accent or library.theme.subtext

		apply()
	end

	library.setters[flag] = set

	apply()

	local obj = { flag = flag }

	function obj:set(val)
		set(val)
	end

	function obj:get()
		return library.flags[flag]
	end

	return obj
end

--// sections + elements
local section_api = {}
section_api.__index = section_api

local function make_row(parent, height)
	return new("Frame", { Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1 }, parent)
end

local function make_right(row)
	local right = new("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
	}, row)

	list(right, 6, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})

	return right
end

local function make_label(parent, text, size)
	return new("TextLabel", {
		Text = text,
		TextColor3 = T.subtext,
		TextXAlignment = LEFT,
		Size = size or UDim2.new(1, 0, 0, 14),
	}, parent)
end

function section_api:label(text)
	local l = new("TextLabel", {
		Text = tostring(text or ""),
		TextColor3 = T.subtext,
		TextXAlignment = LEFT,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, self.content)

	local obj = {}

	function obj:set(t)
		l.Text = tostring(t)
	end

	return obj
end

function section_api:divider()
	local line = new("Frame", { Size = UDim2.new(1, 0, 0, 1) }, self.content)
	themed(line, "BackgroundColor3", "border")
end

function section_api:toggle(props)
	props = opts(props, "name")

	local name = props.name or "toggle"
	local flag = props.flag or name
	local cb = props.callback
	local state = false

	local row = new("TextButton", { Size = UDim2.new(1, 0, 0, 18) }, self.content)

	local box = new("Frame", { Size = UDim2.fromOffset(14, 14), Position = UDim2.new(0, 0, 0.5, -7) }, row)
	themed(box, "BackgroundColor3", "element")
	corner(box, 3)
	local box_stroke = stroke(box, "border")

	local fill = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(0, 0),
	}, box)
	themed(fill, "BackgroundColor3", "accent")
	corner(fill, 2)

	local label = new("TextLabel", {
		Text = name,
		TextColor3 = T.subtext,
		TextXAlignment = LEFT,
		Position = UDim2.fromOffset(22, 0),
		Size = UDim2.new(1, -22, 1, 0),
	}, row)

	local right = make_right(row)

	local function set(v)
		state = v and true or false
		library.flags[flag] = state

		tween(fill, { Size = state and UDim2.fromOffset(8, 8) or UDim2.fromOffset(0, 0) }, 0.12)
		tween(box_stroke, { Color = state and library.theme.accent or library.theme.border }, 0.12)
		tween(label, { TextColor3 = state and library.theme.text or library.theme.subtext }, 0.12)

		safe(cb, state)
	end

	connect(row.MouseEnter, function()
		tween(box, { BackgroundColor3 = library.theme.hover }, 0.1)
	end)

	connect(row.MouseLeave, function()
		tween(box, { BackgroundColor3 = library.theme.element }, 0.1)
	end)

	connect(row.MouseButton1Click, function()
		set(not state)
	end)

	library.setters[flag] = set
	set(props.default)

	local obj = { flag = flag }

	function obj:set(v)
		set(v)
	end

	function obj:get()
		return state
	end

	function obj:keybind(p)
		return build_keybind(right, opts(p, "name"), name)
	end

	function obj:colorpicker(p)
		return build_colorpicker(right, opts(p, "name"), name)
	end

	return obj
end

function section_api:slider(props)
	props = opts(props, "name")

	local name = props.name or "slider"
	local flag = props.flag or name
	local min, max = props.min or 0, props.max or 100
	local interval = props.interval or props.increment or 1
	local suffix = props.suffix or ""
	local cb = props.callback

	local decimals = 0
	local frac = tostring(interval):match("%.(%d+)")

	if frac then
		decimals = #frac
	end

	local fmt = "%." .. decimals .. "f"

	local row = make_row(self.content, 32)

	make_label(row, name, UDim2.new(1, -70, 0, 14))

	local value_label = new("TextLabel", {
		TextXAlignment = RIGHT,
		Position = UDim2.new(1, -70, 0, 0),
		Size = UDim2.fromOffset(70, 14),
	}, row)

	local track = new("TextButton", {
		Position = UDim2.fromOffset(0, 20),
		Size = UDim2.new(1, 0, 0, 6),
		BackgroundTransparency = 0,
	}, row)
	themed(track, "BackgroundColor3", "element")
	corner(track, 3)

	local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0) }, track)
	themed(fill, "BackgroundColor3", "accent")
	corner(fill, 3)

	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(10, 10),
		BackgroundColor3 = rgb(240, 240, 245),
		ZIndex = 2,
	}, fill)
	corner(knob, 5)

	local function set(val, instant)
		val = tonumber(val) or min
		val = min + floor((val - min) / interval + 0.5) * interval
		val = clamp(tonumber(string.format(fmt, val)), min, max)

		local alpha = max > min and (val - min) / (max - min) or 0
		local goal = UDim2.new(alpha, 0, 1, 0)

		if instant then
			fill.Size = goal
		else
			tween(fill, { Size = goal }, 0.1)
		end

		value_label.Text = string.format(fmt, val) .. suffix
		library.flags[flag] = val

		safe(cb, val)
	end

	drag_region(track, function(x)
		set(min + (max - min) * x, true)
	end)

	library.setters[flag] = set
	set(props.default or min, true)

	local obj = { flag = flag }

	function obj:set(v)
		set(v)
	end

	function obj:get()
		return library.flags[flag]
	end

	return obj
end

function section_api:dropdown(props)
	props = opts(props, "name")

	local name = props.name or "dropdown"
	local flag = props.flag or name
	local items = props.items or props.options or {}
	local multi = props.multi or false
	local cb = props.callback
	local max_visible = props.max_visible or 6
	local OPT_H = 22

	local current
	local selected = {}
	local buttons = {}

	local row = make_row(self.content, 44)
	make_label(row, name)

	local box = new("TextButton", {
		Position = UDim2.fromOffset(0, 18),
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 0,
	}, row)
	themed(box, "BackgroundColor3", "element")
	corner(box, 4)
	stroke(box, "border")

	local value_text = new("TextLabel", {
		TextXAlignment = LEFT,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(1, -30, 1, 0),
	}, box)

	local arrow = new("TextLabel", {
		Text = ">",
		Font = FONT_BOLD,
		TextColor3 = T.subtext,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		Rotation = 90,
	}, box)

	local popup = new("Frame", { Visible = false, Size = UDim2.fromOffset(200, 100) }, popup_layer)
	themed(popup, "BackgroundColor3", "card")
	corner(popup, 4)
	stroke(popup, "border")

	local scroll = new("ScrollingFrame", {
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.new(1, -6, 1, -6),
		ScrollBarThickness = 2,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, popup)
	themed(scroll, "ScrollBarImageColor3", "accent")
	list(scroll, 2)

	local pick

	local function refresh()
		for opt, b in pairs(buttons) do
			local on = (multi and table.find(selected, opt) ~= nil) or (not multi and current == opt)
			b.TextColor3 = on and library.theme.accent or library.theme.subtext
			b.BackgroundTransparency = on and 0.5 or 1
		end

		local has_value = (multi and #selected > 0) or (not multi and current ~= nil)

		if multi then
			value_text.Text = #selected > 0 and table.concat(selected, ", ") or "none"
		else
			value_text.Text = current ~= nil and tostring(current) or "none"
		end

		value_text.TextColor3 = has_value and library.theme.text or library.theme.subtext
	end

	local function set(val, silent)
		if multi then
			local want = type(val) == "table" and val or {}
			selected = {}

			for _, opt in ipairs(items) do
				if table.find(want, opt) then
					selected[#selected + 1] = opt
				end
			end

			library.flags[flag] = table.clone(selected)
		else
			current = (val ~= nil and table.find(items, val)) and val or nil
			library.flags[flag] = current
		end

		refresh()

		if not silent then
			safe(cb, library.flags[flag])
		end
	end

	local function build(new_items)
		for _, b in pairs(buttons) do
			b:Destroy()
		end

		table.clear(buttons)
		items = new_items

		for i, opt in ipairs(items) do
			local b = new("TextButton", {
				Text = tostring(opt),
				TextColor3 = T.subtext,
				TextXAlignment = LEFT,
				Size = UDim2.new(1, 0, 0, OPT_H),
				LayoutOrder = i,
				BackgroundColor3 = library.theme.hover,
			}, scroll)
			corner(b, 3)
			pad(b, 8, 0)

			buttons[opt] = b

			b.MouseButton1Click:Connect(function()
				pick(opt)
			end)
		end
	end

	pick = function(opt)
		if multi then
			local nextsel = table.clone(selected)
			local index = table.find(nextsel, opt)

			if index then
				table.remove(nextsel, index)
			else
				nextsel[#nextsel + 1] = opt
			end

			set(nextsel)
		else
			set(opt)
			library:close_popup()
		end
	end

	local function show()
		local p, sz = box.AbsolutePosition, box.AbsoluteSize
		local h = math.min(#items, max_visible) * (OPT_H + 2) + 4
		local vp = gui.AbsoluteSize
		local y = p.Y + sz.Y + 4

		if y + h > vp.Y - 8 then
			y = p.Y - h - 4
		end

		popup.Size = UDim2.fromOffset(sz.X, h)
		popup.Position = UDim2.fromOffset(p.X, y)
		popup.Visible = true

		tween(arrow, { Rotation = -90 }, 0.12)
	end

	local function hide()
		popup.Visible = false
		tween(arrow, { Rotation = 90 }, 0.12)
	end

	connect(box.MouseEnter, function()
		tween(box, { BackgroundColor3 = library.theme.hover }, 0.1)
	end)

	connect(box.MouseLeave, function()
		tween(box, { BackgroundColor3 = library.theme.element }, 0.1)
	end)

	connect(box.MouseButton1Click, function()
		if library.popup and library.popup.opener == box then
			library:close_popup()
		else
			library:open_popup(box, popup, hide)
			show()
		end
	end)

	build(items)
	library.setters[flag] = set
	set(props.default, props.default == nil)

	local obj = { flag = flag }

	function obj:set(v)
		set(v)
	end

	function obj:get()
		return library.flags[flag]
	end

	function obj:refresh(new_items)
		build(new_items or items)
		set(library.flags[flag], true)
	end

	return obj
end

function section_api:button(props)
	props = opts(props, "name")

	local cb = props.callback

	local btn = new("TextButton", {
		Text = props.name or props.text or "button",
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 0,
	}, self.content)
	themed(btn, "BackgroundColor3", "element")
	corner(btn, 4)
	local btn_stroke = stroke(btn, "border")

	connect(btn.MouseEnter, function()
		tween(btn, { BackgroundColor3 = library.theme.hover }, 0.1)
	end)

	connect(btn.MouseLeave, function()
		tween(btn, { BackgroundColor3 = library.theme.element }, 0.1)
	end)

	connect(btn.MouseButton1Click, function()
		btn_stroke.Color = library.theme.accent
		tween(btn_stroke, { Color = library.theme.border }, 0.35)
		safe(cb)
	end)

	local obj = {}

	function obj:set_text(t)
		btn.Text = tostring(t)
	end

	return obj
end

function section_api:textbox(props)
	props = opts(props, "name")

	local name = props.name
	local flag = props.flag or name or "textbox"
	local cb = props.callback

	local row = make_row(self.content, name and 44 or 26)

	if name then
		make_label(row, name)
	end

	local box = new("TextBox", {
		Position = UDim2.fromOffset(0, name and 18 or 0),
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 0,
		PlaceholderText = props.placeholder or "",
		PlaceholderColor3 = T.subtext,
		TextXAlignment = LEFT,
	}, row)
	themed(box, "BackgroundColor3", "element")
	corner(box, 4)
	local box_stroke = stroke(box, "border")
	pad(box, 8, 0)

	connect(box.Focused, function()
		tween(box_stroke, { Color = library.theme.accent }, 0.12)
	end)

	connect(box.FocusLost, function(enter)
		tween(box_stroke, { Color = library.theme.border }, 0.12)
		library.flags[flag] = box.Text
		safe(cb, box.Text, enter)
	end)

	connect(box:GetPropertyChangedSignal("Text"), function()
		library.flags[flag] = box.Text
	end)

	local function set(v)
		v = tostring(v or "")
		box.Text = v
		library.flags[flag] = v
		safe(cb, v, false)
	end

	library.setters[flag] = set
	library.flags[flag] = ""

	if props.default then
		set(props.default)
	end

	local obj = { flag = flag }

	function obj:set(v)
		set(v)
	end

	function obj:get()
		return box.Text
	end

	return obj
end

function section_api:keybind(props)
	props = opts(props, "name")

	local name = props.name or "keybind"
	local row = make_row(self.content, 18)

	make_label(row, name, UDim2.new(1, 0, 1, 0))

	return build_keybind(make_right(row), props, name)
end

function section_api:colorpicker(props)
	props = opts(props, "name")

	local name = props.name or "color"
	local row = make_row(self.content, 18)

	make_label(row, name, UDim2.new(1, 0, 1, 0))

	return build_colorpicker(make_right(row), props, name)
end

--// tabs
local tab_api = {}
tab_api.__index = tab_api

function tab_api:section(props)
	props = opts(props, "name")

	local column = (tostring(props.side or "left"):lower() == "right") and self.right or self.left

	local card = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, column)
	themed(card, "BackgroundColor3", "card")
	corner(card, 5)
	stroke(card, "border")
	list(card, 0)

	local header = new("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, LayoutOrder = 1 }, card)

	local dot = new("Frame", { Position = UDim2.new(0, 10, 0.5, -5), Size = UDim2.fromOffset(3, 10) }, header)
	themed(dot, "BackgroundColor3", "accent")
	corner(dot, 2)

	new("TextLabel", {
		Text = props.name or "section",
		Font = FONT_BOLD,
		TextXAlignment = LEFT,
		Position = UDim2.fromOffset(22, 0),
		Size = UDim2.new(1, -30, 1, 0),
	}, header)

	local line = new("Frame", { Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1) }, header)
	themed(line, "BackgroundColor3", "border")

	local content = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
	}, card)
	list(content, 8)
	pad(content, 10, 10)

	return setmetatable({ content = content, tab = self }, section_api)
end

--// window
local window_api = {}
window_api.__index = window_api

function window_api:toggle(v)
	if v == nil then
		v = not self.visible
	end

	self.visible = v
	library:close_popup()

	if v then
		self.root.Visible = true
		self.scale.Scale = 0.95
		tween(self.scale, { Scale = 1 }, 0.15)
	else
		tween(self.scale, { Scale = 0.95 }, 0.1)

		task.delay(0.1, function()
			if not self.visible then
				self.root.Visible = false
			end
		end)
	end
end

window_api.set_visible = window_api.toggle

function window_api:notify(props)
	library:notify(props)
end

function window_api:category(name)
	self.order = self.order + 1

	local label = new("TextLabel", {
		Text = tostring(name):upper(),
		Font = FONT_BOLD,
		TextSize = 10,
		TextColor3 = rgb(92, 92, 108),
		TextXAlignment = LEFT,
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = self.order,
	}, self.tab_list)
	pad(label, 8, 8, 0, 0)
end

function window_api:tab(props)
	props = opts(props, "name")

	local name = props.name or "tab"
	self.order = self.order + 1

	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 30),
		LayoutOrder = self.order,
	}, self.tab_list)
	themed(btn, "BackgroundColor3", "element")
	corner(btn, 5)

	local indicator = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(3, 0),
	}, btn)
	themed(indicator, "BackgroundColor3", "accent")
	corner(indicator, 2)

	local icon
	if props.icon then
		icon = new("ImageLabel", {
			Image = props.icon,
			ImageColor3 = T.subtext,
			Position = UDim2.new(0, 12, 0.5, -8),
			Size = UDim2.fromOffset(16, 16),
		}, btn)
	end

	local label = new("TextLabel", {
		Text = name,
		TextColor3 = T.subtext,
		TextXAlignment = LEFT,
		Position = UDim2.fromOffset(icon and 36 or 14, 0),
		Size = UDim2.new(1, icon and -40 or -18, 1, 0),
	}, btn)

	local page = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		ScrollBarThickness = 3,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
	}, self.pages)
	themed(page, "ScrollBarImageColor3", "accent")
	pad(page, 12, 12, 12, 16)

	connect(page:GetPropertyChangedSignal("CanvasPosition"), function()
		library:close_popup()
	end)

	local columns = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, page)
	list(columns, 12, { FillDirection = Enum.FillDirection.Horizontal })

	local function column()
		local c = new("Frame", {
			Size = UDim2.new(0.5, -6, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}, columns)
		list(c, 12)
		return c
	end

	local tab = setmetatable({ name = name, window = self, left = column(), right = column(), page = page }, tab_api)

	local function deselect()
		page.Visible = false
		tween(btn, { BackgroundTransparency = 1 }, 0.12)
		tween(indicator, { Size = UDim2.fromOffset(3, 0) }, 0.12)
		tween(label, { TextColor3 = library.theme.subtext }, 0.12)

		if icon then
			tween(icon, { ImageColor3 = library.theme.subtext }, 0.12)
		end
	end

	local function select_tab()
		local prev = self.selected

		if prev == tab then
			return
		end

		library:close_popup()

		if prev then
			prev._deselect()
		end

		self.selected = tab
		self.page_title.Text = name
		page.Visible = true

		tween(btn, { BackgroundTransparency = 0 }, 0.12)
		tween(indicator, { Size = UDim2.fromOffset(3, 14) }, 0.15)
		tween(label, { TextColor3 = library.theme.text }, 0.12)

		if icon then
			tween(icon, { ImageColor3 = library.theme.accent }, 0.12)
		end
	end

	tab._deselect = deselect
	tab.select = select_tab

	connect(btn.MouseEnter, function()
		if self.selected ~= tab then
			tween(label, { TextColor3 = library.theme.text }, 0.1)
		end
	end)

	connect(btn.MouseLeave, function()
		if self.selected ~= tab then
			tween(label, { TextColor3 = library.theme.subtext }, 0.1)
		end
	end)

	connect(btn.MouseButton1Click, select_tab)

	self.tabs[#self.tabs + 1] = tab

	if not self.selected then
		select_tab()
	end

	return tab
end

function window_api:config_tab(props)
	props = opts(props, "name")

	local window = self
	local tab = self:tab({ name = props.name or "settings" })

	local menu = tab:section({ name = "menu", side = "left" })

	menu:keybind({
		name = "menu key",
		flag = "__menu_key",
		default = window.menu_key,
		mode = "always",
		fixed_mode = true,
		list = false,
		callback = function(_, key)
			if key then
				window.menu_key = key
			end
		end,
	})

	menu:toggle({
		name = "watermark",
		flag = "__watermark",
		default = true,
		callback = function(v)
			if library.watermark_obj then
				library.watermark_obj:set_visible(v)
			end
		end,
	})

	menu:toggle({
		name = "keybind list",
		flag = "__keybind_list",
		default = true,
		callback = function(v)
			library:set_keybind_list(v)
		end,
	})

	menu:colorpicker({
		name = "accent",
		flag = "__accent",
		default = library.theme.accent,
		callback = function(color)
			library:set_theme("accent", color)
		end,
	})

	menu:button({
		name = "unload",
		callback = function()
			library:unload()
		end,
	})

	local configs = tab:section({ name = "configs", side = "right" })

	configs:textbox({ flag = "__cfg_name", placeholder = "config name" })

	local saved = configs:dropdown({
		name = "saved configs",
		flag = "__cfg_list",
		items = library:list_configs(),
	})

	library.ignored["__cfg_name"] = true
	library.ignored["__cfg_list"] = true

	local function target()
		local n = library.flags["__cfg_name"]

		if not n or n == "" then
			n = library.flags["__cfg_list"]
		end

		if not n or n == "" then
			library:notify({ title = "config", text = "pick or type a name first" })
			return nil
		end

		return n
	end

	configs:button({
		name = "save",
		callback = function()
			local n = target()

			if n then
				local ok, err = library:save_config(n)
				library:notify({ title = "config", text = ok and ("saved " .. n) or tostring(err) })
				saved:refresh(library:list_configs())
			end
		end,
	})

	configs:button({
		name = "load",
		callback = function()
			local n = target()

			if n then
				local ok, err = library:load_config(n)
				library:notify({ title = "config", text = ok and ("loaded " .. n) or tostring(err) })
			end
		end,
	})

	configs:button({
		name = "delete",
		callback = function()
			local n = target()

			if n then
				local ok, err = library:delete_config(n)
				library:notify({ title = "config", text = ok and ("deleted " .. n) or tostring(err) })
				saved:refresh(library:list_configs())
			end
		end,
	})

	configs:button({
		name = "refresh list",
		callback = function()
			saved:refresh(library:list_configs())
		end,
	})

	return tab
end

function library:window(props)
	props = opts(props, "name")

	local name = props.name or "external"
	local subtitle = props.subtitle or ("v" .. self.version)
	local size = props.size or Vector2.new(680, 460)

	local window = setmetatable({
		name = name,
		tabs = {},
		order = 0,
		visible = true,
		menu_key = props.keybind or props.menu_key or Enum.KeyCode.RightShift,
	}, window_api)

	local root = new("Frame", {
		Name = "window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
	}, window_layer)

	window.root = root
	window.scale = new("UIScale", { Scale = 1 }, root)

	-- unlocks the cursor while the menu is open
	new("TextButton", { Size = UDim2.new(), Modal = true }, root)

	new("ImageLabel", {
		Image = "rbxassetid://5028857084",
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(24, 24, 276, 276),
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 0.45,
		Position = UDim2.fromOffset(-24, -20),
		Size = UDim2.new(1, 48, 1, 48),
		ZIndex = 0,
	}, root)

	local main = new("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 1 }, root)
	themed(main, "BackgroundColor3", "window")
	corner(main, 6)
	stroke(main, "border")

	--// sidebar
	local sidebar = new("Frame", { Size = UDim2.new(0, 168, 1, 0) }, main)
	themed(sidebar, "BackgroundColor3", "sidebar")
	corner(sidebar, 6)

	local patch = new("Frame", { Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0, 8, 1, 0) }, sidebar)
	themed(patch, "BackgroundColor3", "sidebar")

	local divider = new("Frame", { Position = UDim2.new(1, -1, 0, 0), Size = UDim2.new(0, 1, 1, 0), ZIndex = 2 }, sidebar)
	themed(divider, "BackgroundColor3", "border")

	local header = new("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1 }, sidebar)

	local logo = new("Frame", { Position = UDim2.fromOffset(14, 17), Size = UDim2.fromOffset(22, 22) }, header)
	themed(logo, "BackgroundColor3", "accent")
	corner(logo, 5)

	new("TextLabel", {
		Text = tostring(name):sub(1, 1):upper(),
		Font = FONT_BOLD,
		TextSize = 13,
		TextColor3 = rgb(12, 12, 16),
		Size = UDim2.fromScale(1, 1),
	}, logo)

	new("TextLabel", {
		Text = name,
		Font = FONT_BOLD,
		TextSize = 14,
		TextXAlignment = LEFT,
		Position = UDim2.fromOffset(44, 12),
		Size = UDim2.new(1, -60, 0, 16),
	}, header)

	new("TextLabel", {
		Text = subtitle,
		TextSize = 11,
		TextColor3 = T.subtext,
		TextXAlignment = LEFT,
		Position = UDim2.fromOffset(44, 28),
		Size = UDim2.new(1, -60, 0, 14),
	}, header)

	window.tab_list = new("ScrollingFrame", {
		Position = UDim2.fromOffset(8, 60),
		Size = UDim2.new(1, -20, 1, -124),
		ScrollBarThickness = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, sidebar)
	list(window.tab_list, 2)

	local user = new("Frame", { Position = UDim2.new(0, 8, 1, -52), Size = UDim2.new(1, -20, 0, 44) }, sidebar)
	themed(user, "BackgroundColor3", "element")
	corner(user, 5)
	stroke(user, "border")

	local avatar = new("ImageLabel", {
		Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=48&h=48", lp.UserId),
		BackgroundTransparency = 0,
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.fromOffset(28, 28),
	}, user)
	themed(avatar, "BackgroundColor3", "card")
	corner(avatar, 14)

	new("TextLabel", {
		Text = lp.DisplayName,
		Font = FONT_BOLD,
		TextXAlignment = LEFT,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(44, 7),
		Size = UDim2.new(1, -50, 0, 14),
	}, user)

	new("TextLabel", {
		Text = "@" .. lp.Name,
		TextSize = 11,
		TextColor3 = T.subtext,
		TextXAlignment = LEFT,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(44, 22),
		Size = UDim2.new(1, -50, 0, 14),
	}, user)

	--// body
	local body = new("Frame", {
		Position = UDim2.fromOffset(168, 0),
		Size = UDim2.new(1, -168, 1, 0),
		BackgroundTransparency = 1,
	}, main)

	local topbar = new("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1 }, body)

	window.page_title = new("TextLabel", {
		Text = "",
		Font = FONT_BOLD,
		TextSize = 14,
		TextXAlignment = LEFT,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(0.5, 0, 1, 0),
	}, topbar)

	local stat_label = new("TextLabel", {
		TextSize = 11,
		TextColor3 = T.subtext,
		TextXAlignment = RIGHT,
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.new(0.5, -16, 1, 0),
	}, topbar)

	local function update_stats()
		stat_label.Text = string.format("%d fps  |  %d ms", library.stats.fps, library.stats.ping)
	end

	update_stats()
	library.stat_listeners[#library.stat_listeners + 1] = update_stats

	local topline = new("Frame", {
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, body)

	local topgrad = new("UIGradient", {}, topline)

	local function update_gradient()
		topgrad.Color = ColorSequence.new(library.theme.accent, library.theme.border)
	end

	update_gradient()
	library.theme_hooks[#library.theme_hooks + 1] = update_gradient

	window.pages = new("Frame", {
		Position = UDim2.fromOffset(0, 45),
		Size = UDim2.new(1, 0, 1, -45),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
	}, body)

	--// behaviour
	make_draggable(topbar, root, function()
		library:close_popup()
	end)

	make_draggable(header, root, function()
		library:close_popup()
	end)

	connect(uis.InputBegan, function(input, gp)
		if gp then
			return
		end

		local k = window.menu_key

		if
			(input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == k)
			or input.UserInputType == k
		then
			window:toggle()
		end
	end)

	if props.watermark ~= false and not library.watermark_obj then
		library.watermark_obj = library:watermark({ name = name })
	end

	return window
end

--// configs
local has_fs = type(writefile) == "function"
	and type(readfile) == "function"
	and type(isfile) == "function"
	and type(isfolder) == "function"
	and type(makefolder) == "function"
	and type(listfiles) == "function"

local function config_path(name)
	return library.folder .. "/configs/" .. name .. ".json"
end

local function ensure_folders()
	if not has_fs then
		return
	end

	for _, p in ipairs({ library.folder, library.folder .. "/configs" }) do
		if not isfolder(p) then
			pcall(makefolder, p)
		end
	end
end

local function parse_enum(s)
	local kind, item = tostring(s):match("^Enum%.(%w+)%.(%w+)$")

	if kind and item then
		local ok, result = pcall(function()
			return Enum[kind][item]
		end)

		if ok then
			return result
		end
	end
end

function library:serialize()
	local out = {}

	for flag, v in next, self.flags do
		if not self.ignored[flag] then
			local t = typeof(v)

			if t == "boolean" or t == "number" or t == "string" then
				out[flag] = v
			elseif t == "table" then
				if v.color then
					out[flag] = { __type = "color", hex = v.color:ToHex(), alpha = v.alpha, rainbow = v.rainbow }
				elseif v.mode then
					out[flag] = { __type = "key", key = v.key and tostring(v.key) or nil, mode = v.mode }
				else
					out[flag] = v
				end
			end
		end
	end

	return http:JSONEncode(out)
end

function library:apply_config(json)
	local ok, data = pcall(function()
		return http:JSONDecode(json)
	end)

	if not ok or type(data) ~= "table" then
		return false, "invalid config file"
	end

	for flag, v in next, data do
		local setter = self.setters[flag]

		if setter and not self.ignored[flag] then
			pcall(function()
				local val = v

				if type(v) == "table" and v.__type == "color" then
					val = { color = Color3.fromHex(v.hex), alpha = v.alpha, rainbow = v.rainbow }
				elseif type(v) == "table" and v.__type == "key" then
					val = { key = v.key and parse_enum(v.key) or nil, mode = v.mode }
				end

				setter(val)
			end)
		end
	end

	return true
end

function library:save_config(name)
	if not has_fs then
		return false, "no filesystem access"
	end

	ensure_folders()

	local ok, err = pcall(writefile, config_path(name), self:serialize())

	return ok, err
end

function library:load_config(name)
	if not has_fs then
		return false, "no filesystem access"
	end

	local path = config_path(name)

	if not isfile(path) then
		return false, "config not found"
	end

	return self:apply_config(readfile(path))
end

function library:delete_config(name)
	if not has_fs or type(delfile) ~= "function" then
		return false, "no filesystem access"
	end

	local path = config_path(name)

	if not isfile(path) then
		return false, "config not found"
	end

	delfile(path)

	return true
end

function library:list_configs()
	local names = {}

	if has_fs then
		ensure_folders()

		local ok, files = pcall(listfiles, library.folder .. "/configs")

		if ok then
			for _, f in ipairs(files) do
				local n = f:match("([^/\\]+)%.json$")

				if n then
					names[#names + 1] = n
				end
			end
		end
	end

	table.sort(names)

	return names
end

return library
