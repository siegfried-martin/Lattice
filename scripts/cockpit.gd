class_name Cockpit
extends Control
## The inside of the cockpit (CKP-1): its frame round the edges of the screen while the player flies, the devices fitted in it (Device), and
## whichever of them is open in the middle (CKP-2). One is open at a time: its key, Esc or a click off it puts it away, and another's key or a
## click on another's face changes to that one. The game goes on under an open device: it takes the mouse, so the ship holds its course.

signal toggled                 # a device opened, or put away

const EDGE := 14.0             # from the edge of the screen to a device,
const GAP := 12.0              # and between two
const SILL := 34.0             # how high the dash stands across the middle,
const POD := 0.46              # and at an end: this much of the devices there
const SLOPE := 150.0           # how far it takes to come down from one
const RAIL := 9.0              # the frame up the sides and across the top
const DASH := [Color(0.105, 0.125, 0.16), Color(0.04, 0.05, 0.07)]   # the dash and the frame, from their lit edge to the other

var devices: Array = []
var open: Device = null
var flying := Callable()       # () -> bool: whether the cockpit's in sight. Main's

var _frame: Frame
var _window: PanelContainer
var _tabs: HBoxContainer
var _note: Label
var _slot: MarginContainer     # the open device's screen is in here


## The dash and the frame, drawn under everything else on screen: the HUD's own instruments are over it.
class Frame extends Control:
	var pods := {-1: Vector2.ZERO, 1: Vector2.ZERO}   # at each end of the dash, how far in the devices come and how tall they are

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = -1

	## How high the dash stands at x: the sill, and at an end as much more as its devices need.
	func high(x: float) -> float:
		var h := Cockpit.SILL
		for e in pods:
			var pod: Vector2 = pods[e]
			if pod.x > 0.0:
				var from_end := x if e < 0 else size.x - x
				h = maxf(h, lerpf(Cockpit.SILL + pod.y * Cockpit.POD, Cockpit.SILL, smoothstep(pod.x + 8.0, pod.x + Cockpit.SLOPE, from_end)))
		return h

	func _draw() -> void:
		var top := PackedVector2Array()
		var steps := int(ceilf(size.x / 14.0))
		for i in steps + 1:
			var x := size.x * i / steps
			top.append(Vector2(x, size.y - high(x)))
		for i in steps:
			draw_polygon(PackedVector2Array([top[i], top[i + 1], Vector2(top[i + 1].x, size.y), Vector2(top[i].x, size.y)]),
				PackedColorArray([Cockpit.DASH[0], Cockpit.DASH[0], Cockpit.DASH[1], Cockpit.DASH[1]]))
		# The frame up each side, wider toward the dash, and across the top.
		for e in [-1.0, 1.0]:
			var x := 0.0 if e < 0.0 else size.x
			var foot: float = size.y - high(x) + 2.0
			var rail := PackedVector2Array([Vector2(x, 0.0), Vector2(x - e * Cockpit.RAIL, 0.0), Vector2(x - e * Cockpit.RAIL * 2.0, foot), Vector2(x, foot)])
			draw_polygon(rail, PackedColorArray([Cockpit.DASH[1], Cockpit.DASH[0], Cockpit.DASH[0], Cockpit.DASH[1]]))
			draw_line(rail[1], rail[2], Color(Device.RIM, 0.7), 1.2, true)
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0.0), Vector2(size.x - Cockpit.RAIL, Cockpit.RAIL * 0.7), Vector2(Cockpit.RAIL, Cockpit.RAIL * 0.7)]),
			PackedColorArray([Cockpit.DASH[1], Cockpit.DASH[1], Cockpit.DASH[0], Cockpit.DASH[0]]))
		draw_line(Vector2(Cockpit.RAIL, Cockpit.RAIL * 0.7), Vector2(size.x - Cockpit.RAIL, Cockpit.RAIL * 0.7), Color(Device.RIM, 0.7), 1.2, true)
		# The dash's lit edge, and the line of its padding under that.
		draw_polyline(top, Device.RIM, 1.6, true)
		var seam := PackedVector2Array()
		for p in top:
			seam.append(p + Vector2(0.0, 7.0))
		draw_polyline(seam, Color(0, 0, 0, 0.35), 1.0, true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the radio plays on in port, where the game's stopped
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = Frame.new()
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.resized.connect(_frame.queue_redraw)
	add_child(_frame)
	move_child(_frame, 0)

	# The window: a casing, and glass in it that the ship shows through a little.
	_window = PanelContainer.new()
	var casing := StyleBoxFlat.new()
	casing.draw_center = false
	casing.border_color = Device.METAL
	casing.set_border_width_all(10)
	casing.set_corner_radius_all(12)
	casing.shadow_color = Color(0, 0, 0, 0.55)
	casing.shadow_size = 14
	casing.set_content_margin_all(10)
	_window.add_theme_stylebox_override("panel", casing)
	_window.visible = false
	add_child(_window)
	var pane := PanelContainer.new()
	var glass := StyleBoxFlat.new()
	glass.bg_color = Color(0.015, 0.04, 0.075, 0.9)
	glass.border_color = Color(Device.CYAN, 0.3)
	glass.set_border_width_all(1)
	glass.set_corner_radius_all(3)
	glass.set_content_margin_all(0)
	pane.add_theme_stylebox_override("panel", glass)
	_window.add_child(pane)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	pane.add_child(rows)
	var head := MarginContainer.new()
	for side in ["left", "right"]:
		head.add_theme_constant_override("margin_" + side, 14)
	rows.add_child(head)
	var across := HBoxContainer.new()
	across.add_theme_constant_override("separation", 4)
	head.add_child(across)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 4)
	across.add_child(_tabs)
	_note = Label.new()
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.add_theme_font_size_override("font_size", 12)
	_note.add_theme_color_override("font_color", Device.DIM)
	across.add_child(_note)
	var rule := ColorRect.new()
	rule.color = Color(Device.CYAN, 0.22)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(rule)
	_slot = MarginContainer.new()
	_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		_slot.add_theme_constant_override("margin_" + side, 16)
	rows.add_child(_slot)


## Fits a device: at its end of the dash, inward of what's there already.
func fit(d: Device) -> void:
	d.cockpit = self
	devices.append(d)
	add_child(d)
	move_child(_window, -1)   # the window's over every face


## Opens a device in the middle, in place of whichever was; or with null puts that one away.
func show_device(d: Device) -> void:
	if d == open or d != null and not d.usable():
		return
	if open != null:
		_slot.remove_child(open.screen)
		open.shut()
	open = d
	_window.visible = d != null
	if d != null:
		_slot.add_child(d.screen)
		for b in _tabs.get_children():
			_tabs.remove_child(b)
			b.queue_free()
		for i in d.tabs.size():
			_tabs.add_child(_tab(d, i))
		d.opened()
		_place()
	toggled.emit()


func close() -> void:
	show_device(null)


## One of the names across the top of a window. The one that's showing is lit, with a line under it.
func _tab(d: Device, i: int) -> Button:
	var b := Button.new()
	b.text = d.tabs[i]
	b.focus_mode = Control.FOCUS_NONE   # the keys are the ship's
	b.toggle_mode = true
	b.button_pressed = i == d.tab
	b.add_theme_font_size_override("font_size", 14)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var under := StyleBoxFlat.new()
		under.bg_color = Color(Device.CYAN, 0.07 if "pressed" in state else 0.0)
		under.border_color = Color(Device.CYAN, 0.9 if "pressed" in state else 0.0)
		under.border_width_bottom = 2
		under.content_margin_left = 12
		under.content_margin_right = 12
		under.content_margin_top = 10
		under.content_margin_bottom = 9
		b.add_theme_stylebox_override(state, under)
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, Device.CYAN)
	b.add_theme_color_override("font_color", Device.DIM)
	b.add_theme_color_override("font_hover_color", Device.TEXT)
	b.pressed.connect(func():
		d.tab = i
		for k in _tabs.get_child_count():
			(_tabs.get_child(k) as Button).button_pressed = k == i
		d.opened())
	return b


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var code: int = event.physical_keycode
	if not event.echo:
		for d in devices:
			if code in d.keys and (d == open or d.usable()):
				show_device(null if d == open else d)
				get_viewport().set_input_as_handled()
				return
		if open != null and code == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
			return
	if open != null and open.key(code):
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var seen: bool = not flying.is_valid() or flying.call()
	# The faces along the dash, from each end inward.
	var taken := {-1: EDGE, 1: EDGE}
	var pods := {-1: Vector2.ZERO, 1: Vector2.ZERO}
	for d in devices:
		d.visible = seen
		d.size = d.face
		d.position = Vector2(taken[d.end] if d.end < 0 else size.x - taken[d.end] - d.face.x, size.y - EDGE - d.face.y).floor()
		pods[d.end] = Vector2(taken[d.end] + d.face.x, maxf(pods[d.end].y, d.face.y))
		taken[d.end] += d.face.x + GAP
	_frame.visible = seen
	if pods != _frame.pods:
		_frame.pods = pods
		_frame.queue_redraw()
	if open != null and not open.usable():
		close()
	if open != null:
		_place()


## The window is in the middle of what's clear of the dash's devices, or of the whole screen where there's no cockpit to see.
func _place() -> void:
	var room := Rect2(Vector2(12.0, 12.0), size - Vector2(24.0, 24.0))
	if _frame.visible:
		for d in devices:
			room.end.y = minf(room.end.y, d.position.y - 10.0)
	_window.size = (size * open.window).clamp(open.least, open.most).min(room.size)
	_window.position = (room.position + (room.size - _window.size) * 0.5).floor()
	_note.text = open.note()
