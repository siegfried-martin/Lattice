class_name Cockpit
extends Control
## The inside of the cockpit (CKP-1): its frame all the way round the screen while the player flies, with the HUD's instruments housed in it
## (Hud.places), the devices fitted in it (Device), the sections and buttons that open something that isn't a device (part), and whichever
## device is open in the middle (CKP-2). Whatever opens has its name on it, and its key while the key would work (CKP-4), and opens out of
## where it is (unfold). One device is open at a time: its key, Esc or a click off it puts it away, and another's key or a click on another's
## face changes to that one. The game goes on under an open device: it takes the mouse, so the ship holds its course.

signal toggled                 # a device opened, or put away

const EDGE := 14.0             # from the edge of the screen to a device,
const GAP := 12.0              # and between two
const BEAM := 58.0             # how deep the frame is across the top,
const SIDE := 72.0             # up each side,
const SILL := 30.0             # and along the bottom, where nothing's fitted
const ROOM := 8.0              # how much of the frame there is round something fitted in it
const CUT := 22.0              # how much is cut off its corners
const KEY := Vector2(124.0, 30.0)   # a button
const TALL := Vector2(52.0, 86.0)   # and one up the side of the frame, which is narrow: a symbol, and under it a short name
const CLEAR := 30.0            # how far in from the frame something marked on the glass keeps
const GLOW := Color(0.95, 0.82, 0.55)   # the light round a button that there's a reason to press just now
const DASH := [Color(0.105, 0.125, 0.16), Color(0.04, 0.05, 0.07)]   # the frame, from its lit edge to the other

static var opens := 0.2        # seconds something takes to open out of its part of the cockpit. A tour makes it longer, to look
static var _opening: Array = []   # what's doing that now

var devices: Array = []
var open: Device = null
var flying := Callable()       # () -> bool: whether the cockpit's in sight. Main's
var hud: Control               # the instruments the frame goes round: Main's HUD, or nothing
var parts := {}                # what opens something that isn't a device, by name: {title, key, side, works, press, catch}

var _frame: Frame
var _window: PanelContainer
var _tabs: HBoxContainer
var _note: Label
var _slot: MarginContainer     # the open device's screen is in here
var _hot := ""                 # the part the mouse is over
var _shut: Button              # the X at the top right of the window


## The frame, and what the instruments are housed in, drawn under everything else on screen: the HUD draws the instruments themselves over it.
class Frame extends Control:
	var lay := {}                       # what's fitted, by name, and where: an instrument's glass, a button, the devices at the `left` and the `right` of the dash
	var dial: Array = []                # the radar's round glass: [its middle, how far out]
	var names := {}                     # a part's [title, key, whether the key would work]
	var buttons := {}                   # the parts that are buttons,
	var symbols := {}                   # and for those up the side, what draws each one's symbol: (on, where, lit)
	var glows := {}                     # which of those are glowing: there's a reason to press one just now
	var hot := ""
	var state: Array = []               # all of that, as it was last drawn
	var glass := PackedVector2Array()   # the inside edge of the frame: the view out is what's in it
	var clear := PackedVector2Array()   # and that, in by Cockpit.CLEAR
	var _halves: Array = []             # the frame itself, in two pieces

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = -1

	## Works out the frame's shape: so deep all round, and deeper at each corner and in the middle of the dash by what's fitted there.
	func shape() -> void:
		var w := size.x
		var h := size.y
		var mid := w * 0.5
		var about := Device.CASE + Cockpit.ROOM
		var raw: Array = []
		var whole := {}   # the points that aren't corners: where the two pieces meet
		if lay.has("character"):
			var e: Vector2 = (lay.character as Rect2).end + Vector2(about, about)
			raw += [Vector2(Cockpit.SIDE, e.y), e, Vector2(e.x, Cockpit.BEAM)]
		else:
			raw.append(Vector2(Cockpit.SIDE, Cockpit.BEAM))
		whole[raw.size()] = true
		raw.append(Vector2(mid, Cockpit.BEAM))
		if lay.has("scope"):
			var r: Rect2 = lay.scope
			var c := Vector2(r.position.x - about, r.end.y + about)
			raw += [Vector2(c.x, Cockpit.BEAM), c, Vector2(w - Cockpit.SIDE, c.y)]
		else:
			raw.append(Vector2(w - Cockpit.SIDE, Cockpit.BEAM))
		if lay.has("right"):
			var c: Vector2 = (lay.right as Rect2).position - Vector2(Cockpit.GAP, Cockpit.GAP)
			raw += [Vector2(w - Cockpit.SIDE, c.y), c, Vector2(c.x, h - Cockpit.SILL)]
		else:
			raw.append(Vector2(w - Cockpit.SIDE, h - Cockpit.SILL))
		if lay.has("ship"):
			var r := (lay.ship as Rect2).grow(about)
			raw += [Vector2(r.end.x, h - Cockpit.SILL), Vector2(r.end.x, r.position.y)]
			whole[raw.size()] = true
			raw.append(Vector2(mid, r.position.y))
			raw += [r.position, Vector2(r.position.x, h - Cockpit.SILL)]
		else:
			whole[raw.size()] = true
			raw.append(Vector2(mid, h - Cockpit.SILL))
		if lay.has("left"):
			var r: Rect2 = lay.left
			var c := Vector2(r.end.x + Cockpit.GAP, r.position.y - Cockpit.GAP)
			raw += [Vector2(c.x, h - Cockpit.SILL), c, Vector2(Cockpit.SIDE, c.y)]
		else:
			raw.append(Vector2(Cockpit.SIDE, h - Cockpit.SILL))
		# Each corner cut off.
		glass = PackedVector2Array()
		var met: Array = []
		for i in raw.size():
			var v: Vector2 = raw[i]
			if whole.has(i):
				met.append(glass.size())
				glass.append(v)
				continue
			for to in [raw[i - 1], raw[(i + 1) % raw.size()]]:
				var p: Vector2 = v + (to - v).normalized() * minf(Cockpit.CUT, (to - v).length() * 0.5)
				if glass.is_empty() or not glass[-1].is_equal_approx(p):
					glass.append(p)
		# The frame is what's outside that: a piece each side of the middle, since a shape with a hole in it can't be filled as one.
		var left := glass.slice(met[1])
		left.append_array(glass.slice(0, met[0] + 1))
		left.append_array(PackedVector2Array([Vector2(mid, 0.0), Vector2.ZERO, Vector2(0.0, h), Vector2(mid, h)]))
		var right := glass.slice(met[0], met[1] + 1)
		right.append_array(PackedVector2Array([Vector2(mid, h), Vector2(w, h), Vector2(w, 0.0), Vector2(mid, 0.0)]))
		_halves = [left, right]
		clear = _grown(glass, -Cockpit.CLEAR)

	## A shape so much bigger all round, or smaller.
	static func _grown(shape: PackedVector2Array, by: float) -> PackedVector2Array:
		for way in [1.0, -1.0]:   # which way is out depends on which way round it goes
			var got := Geometry2D.offset_polygon(shape, by * way, Geometry2D.JOIN_MITER)
			if got.size() == 1 and (_area(got[0]) > _area(shape)) == (by > 0.0):
				return got[0]
		return shape

	static func _area(shape: PackedVector2Array) -> float:
		var twice := 0.0
		for i in shape.size():
			twice += shape[i].cross(shape[(i + 1) % shape.size()])
		return absf(twice) * 0.5

	func _ring(shape: PackedVector2Array, color: Color, width: float) -> void:
		var all := shape.duplicate()
		all.append(shape[0])
		draw_polyline(all, color, width, true)

	func _draw() -> void:
		if glass.size() < 4:
			return
		for half in _halves:
			draw_colored_polygon(half, Cockpit.DASH[0].lerp(Cockpit.DASH[1], 0.45))
		# Its inside edge: a lit lip, the line of its padding behind that, and the dark outside of the hull at the edge of the screen.
		_ring(_grown(glass, 5.0), Cockpit.DASH[0].lightened(0.03), 10.0)
		_ring(_grown(glass, 12.0), Color(0, 0, 0, 0.35), 1.0)
		_ring(glass, Device.RIM, 1.6)
		draw_rect(Rect2(Vector2.ZERO, size), Cockpit.DASH[1], false, 6.0)
		# What the instruments are housed in.
		for name in ["character", "ship", "scope"]:
			if lay.has(name):
				var pane: Rect2 = lay[name]
				Device.case(self, pane.grow(Device.CASE))
				if name != "scope" or dial.is_empty():
					Device.pane_of(self, pane, true)
		if lay.has("scope") and not dial.is_empty():
			draw_circle(dial[0], dial[1], Device.GLASS, true, -1.0, true)
			draw_arc(dial[0], dial[1], 0.0, TAU, 64, Color(Device.CYAN, 0.32), 1.0, true)
			draw_arc(dial[0], (dial[1] as float) + 3.0, 0.0, TAU, 64, Color(Device.RIM, 0.8), 1.5, true)
		for name in ["compass", "speed", "pitch"]:
			if lay.has(name):
				Device.pane_of(self, lay[name], true)
		for name in names:
			if not lay.has(name):
				continue
			var n: Array = names[name]
			var r: Rect2 = lay[name]
			if symbols.has(name):
				_tall(r, n, hot == name, symbols[name], glows.get(name, false))
			elif buttons.has(name):
				_button(r, n, hot == name)
			else:
				Device.mark(self, r.position + Vector2(12.0, 16.0), n[0], n[1], n[2])

	## A button set in the frame: its name on the cap, and a lamp that's lit while it would do something.
	func _button(r: Rect2, n: Array, lit: bool) -> void:
		var well := StyleBoxFlat.new()
		well.bg_color = Color(0, 0, 0, 0.4)
		well.set_corner_radius_all(7)
		draw_style_box(well, r.grow(3.0))
		var cap := StyleBoxFlat.new()
		cap.bg_color = Device.METAL.lightened(0.12 if lit else 0.05)
		cap.border_color = Device.RIM
		cap.set_border_width_all(1)
		cap.border_width_bottom = 3
		cap.set_corner_radius_all(5)
		draw_style_box(cap, r)
		var w := Device.mark(null, Vector2.ZERO, n[0], n[1], n[2])
		var x := r.position.x + (r.size.x - w - 12.0) * 0.5
		draw_circle(Vector2(x + 2.0, r.get_center().y - 1.5), 2.0, Device.LIT if n[2] else Color(Device.RIM, 0.6))
		Device.mark(self, Vector2(x + 12.0, r.get_center().y + 2.5), n[0], n[1], n[2])

	## A button up the side of the frame: its symbol, its name under that, and its key under that while the key would work (CKP-4).
	func _tall(r: Rect2, n: Array, lit: bool, symbol: Callable, glowing := false) -> void:
		var font := ThemeDB.fallback_font
		var well := StyleBoxFlat.new()
		well.bg_color = Color(0, 0, 0, 0.4)
		well.set_corner_radius_all(8)
		if glowing:   # a steady light round it, and nothing that moves: it isn't a warning
			well.shadow_color = Color(GLOW, 0.5)
			well.shadow_size = 12
		draw_style_box(well, r.grow(3.0))
		var cap := StyleBoxFlat.new()
		cap.bg_color = Device.METAL.lightened(0.12 if lit else 0.05).lerp(GLOW, 0.14 if glowing else 0.0)
		cap.border_color = Device.RIM.lerp(GLOW, 0.8) if glowing else Device.RIM
		cap.set_border_width_all(1)
		cap.border_width_bottom = 3
		cap.set_corner_radius_all(6)
		draw_style_box(cap, r)
		draw_circle(Vector2(r.end.x - 8.0, r.position.y + 8.0), 2.0, Device.LIT if n[2] else Color(Device.RIM, 0.6))
		symbol.call(self, Rect2(r.position + Vector2(8.0, 10.0), Vector2(r.size.x - 16.0, r.size.x - 16.0)), n[2])
		draw_string(font, Vector2(r.position.x, r.end.y - 22.0), n[0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 10, Color(Device.CYAN, 0.9 if n[2] else 0.35))
		if n[2] and n[1] != "":
			draw_string(font, Vector2(r.position.x, r.end.y - 9.0), "(%s)" % n[1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 10, Device.TEXT)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the radio plays on in port, where the game's stopped
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = Frame.new()
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.visible = false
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
	# And at the top right, what puts it away, as its key, Esc and a click off it do (CKP-2).
	var shut := Button.new()
	shut.text = "X"
	shut.focus_mode = Control.FOCUS_NONE   # the keys are the ship's
	shut.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	shut.custom_minimum_size = Vector2(30, 0)
	shut.add_theme_font_size_override("font_size", 14)
	for state in ["normal", "hover", "pressed", "focus"]:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(Device.CYAN, 0.12 if state == "hover" else 0.22 if state == "pressed" else 0.0)
		flat.set_corner_radius_all(3)
		shut.add_theme_stylebox_override(state, flat)
	shut.add_theme_color_override("font_color", Device.DIM)
	shut.add_theme_color_override("font_hover_color", Device.TEXT)
	shut.pressed.connect(close)
	across.add_child(shut)
	_shut = shut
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
	d.z_index = -1   # with the frame, under the HUD and whatever opens over it
	devices.append(d)
	add_child(d)
	move_child(_window, -1)   # the window's over every face


## Something else in the cockpit that opens what isn't a device (CKP-3): one of the HUD's sections, by the name the HUD has for it (`side` 0),
## or a button in the frame across the top, left of the compass (-1) or right of it (1), outward of those there already; or one up the
## right side of the frame (2), under those there already, with `symbol` to draw on it: (on: CanvasItem, where: Rect2, lit: bool). `works`
## says whether its key would do anything now, and `press` is what a click on it does when so.
func part(name: String, title: String, key: String, side: int, works: Callable, press: Callable, symbol := Callable()) -> void:
	var c := Control.new()
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.visible = false
	c.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			c.accept_event()
			if works.call():
				press.call())
	c.mouse_entered.connect(func(): _hot = name)
	c.mouse_exited.connect(func():
		if _hot == name:
			_hot = "")
	add_child(c)
	move_child(_window, -1)
	parts[name] = {"title": title, "key": key, "side": side, "works": works, "press": press, "catch": c}
	if side != 0:
		_frame.buttons[name] = true
	if side == 2:
		_frame.symbols[name] = symbol


## A button up the side glows while this is so: there's a reason to press it just now (EVT-7).
func glow(name: String, when: Callable) -> void:
	parts[name].glow = when


## Where a device or a part is on the screen, while the cockpit's in sight; or else nowhere.
func where(what: Variant) -> Rect2:
	if not _frame.visible:
		return Rect2()
	if what is Device and what.stands != "":
		what = what.stands
	if what is Device:
		return Rect2(what.position, what.size)
	var r: Rect2 = _frame.lay.get(what, Rect2())
	return r.grow(Device.CASE) if r.size.x > 0.0 and parts.has(what) and parts[what].side == 0 else r


## Whether there's a frame just now for what's marked on the glass to keep clear of,
func framed() -> bool:
	return _frame.visible and _frame.clear.size() > 2


## whether a point of the screen is on the glass, clear of it,
func on_glass(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, _frame.clear)


## and the point at the edge of the glass that's off that way from the middle.
func toward(dir: Vector2) -> Vector2:
	var from := size * 0.5
	var far := from + dir.normalized() * (size.x + size.y)
	var best := from
	var least := INF
	for i in _frame.clear.size():
		var hit: Variant = Geometry2D.segment_intersects_segment(from, far, _frame.clear[i], _frame.clear[(i + 1) % _frame.clear.size()])
		if hit != null and from.distance_squared_to(hit) < least:
			least = from.distance_squared_to(hit)
			best = hit
	return best


## `what` opens out of `from`, a part of the screen (CKP-2): for a moment it's as small as that and where that is, or the `pane` in it is,
## if only that's the window. It's left where its parent put it: only its scale changes, about a point that takes it there. Returns what's
## doing it, which says when it's `finished`; or null when there's nowhere to open from.
static func unfold(what: Control, from: Rect2, pane: Control = null) -> Tween:
	if from.size.x <= 0.0 or from.size.y <= 0.0 or not what.is_inside_tree() or opens <= 0.0:
		return null
	if what.has_meta("unfold") and (what.get_meta("unfold") as Tween).is_valid():
		(what.get_meta("unfold") as Tween).kill()
	var step := func(e: float):
		var at := Rect2(Vector2.ZERO, what.size) if pane == null else Rect2(pane.position, pane.size)
		if at.size.x <= 0.0 or at.size.y <= 0.0:
			return
		var small := from.size / at.size
		var about := at.position
		for axis in 2:
			if absf(1.0 - small[axis]) > 0.001:
				about[axis] += (from.position[axis] - what.position[axis] - at.position[axis]) / (1.0 - small[axis])
		what.pivot_offset = about
		what.scale = small.lerp(Vector2.ONE, e)
		what.modulate.a = clampf(e * 2.5, 0.0, 1.0)
	step.call(0.0)
	var t := what.create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_method(step, 0.0, 1.0, opens).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		what.scale = Vector2.ONE
		what.pivot_offset = Vector2.ZERO
		what.modulate.a = 1.0)
	what.set_meta("unfold", t)
	_opening.append(t)
	return t


## Whether anything's still opening.
static func opening() -> bool:
	_opening = _opening.filter(func(t: Tween): return t.is_valid() and t.is_running())
	return not _opening.is_empty()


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
		unfold(_window, where(d))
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
	# The wheel is for what's open, wherever the pointer is (CKP-2). A list lets it by once it's at its end, and so does everything that
	# doesn't scroll: it stops here, and is never a click off the window.
	if event is InputEventMouseButton and event.pressed and open != null \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		var by: float = event.factor if event.factor > 0.0 else 1.0
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			open.wheel(-by)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			open.wheel(by)
		get_viewport().set_input_as_handled()
		return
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
	var lay := {}
	var glows := {}
	var dial: Array = []
	if hud != null:
		hud.housed = seen
		if seen:
			lay = hud.places()
			dial = lay.get("dial", [])
			lay.erase("dial")
	# The buttons, outward from each end of the compass.
	var strip: Rect2 = lay.get("compass", Rect2((size.x - 300.0) * 0.5, 0.0, 300.0, 0.0))
	var out := {-1: 18.0, 1: 18.0}
	var names := {}
	var up_side: Array = parts.keys().filter(func(n): return parts[n].side == 2)
	var down := size.y * 0.5 + 40.0 - (up_side.size() * (TALL.y + 12.0) - 12.0) * 0.5   # under the scope, which is deeper than the corner across from it
	for name in parts:
		var p: Dictionary = parts[name]
		if p.side == 2:
			lay[name] = Rect2(Vector2(size.x - SIDE + (SIDE - 10.0 - TALL.x) * 0.5 + 10.0, down).floor(), TALL)
			down += TALL.y + 12.0
		elif p.side != 0:
			lay[name] = Rect2(Vector2(strip.end.x + out[1] if p.side > 0 else strip.position.x - out[-1] - KEY.x, (BEAM - KEY.y) * 0.5 - 1.0).floor(), KEY)
			out[p.side] += KEY.x + 10.0
		names[name] = [p.title, p.key, bool(p.works.call())]
		glows[name] = p.has("glow") and names[name][2] and bool(p.glow.call())
		var r := where(name) if seen else Rect2()   # as it was a frame ago, which is near enough for a click
		(p.catch as Control).visible = r.size.x > 0.0
		(p.catch as Control).position = r.position
		(p.catch as Control).size = r.size
	# The faces along the dash, from each end inward.
	# Then the small ones over those, the same way.
	var tall := {-1: 0.0, 1: 0.0}
	var wide := {-1: -GAP, 1: -GAP}
	for d in devices:
		if d.stands != "":
			d.visible = false   # a part of the frame is its face
		elif not d.over:
			tall[d.end] = maxf(tall[d.end], d.face.y + GAP)
			wide[d.end] += d.face.x + GAP
	for row in [false, true]:
		var across := {-1: EDGE, 1: EDGE}
		for d in devices:
			if d.over != row or d.stands != "":
				continue
			d.visible = seen
			d.size = d.face
			# Those over the rest go from their inner edge outward: the radio's aerial is at the outer one.
			var along: float = across[d.end] if not row else EDGE + maxf(0.0, wide[d.end]) - (across[d.end] - EDGE) - d.face.x
			d.position = Vector2(along if d.end < 0 else size.x - along - d.face.x, size.y - EDGE - d.face.y - (tall[d.end] if row else 0.0)).floor()
			var side := "left" if d.end < 0 else "right"
			lay[side] = Rect2(d.position, d.face).merge(lay[side]) if lay.has(side) else Rect2(d.position, d.face)
			across[d.end] += d.face.x + GAP
	_frame.visible = seen
	var state := [lay, dial, names, _hot, size, glows]
	if seen and state != _frame.state:
		_frame.state = state
		_frame.lay = lay
		_frame.dial = dial
		_frame.names = names
		_frame.glows = glows
		_frame.hot = _hot
		_frame.shape()
		_frame.queue_redraw()
	if open != null and not open.usable():
		close()
	if open != null:
		_place()


## The window is in the middle of the glass, clear of what's fitted in the frame; or of the whole screen where there's no cockpit to see.
func _place() -> void:
	var room := Rect2(Vector2(12.0, 12.0), size - Vector2(24.0, 24.0))
	if _frame.visible:
		var about := Device.CASE + ROOM + 10.0
		room = Rect2(Vector2(SIDE + 10.0, BEAM + 10.0), size - Vector2(2.0 * SIDE + 20.0, BEAM + SILL + 20.0))
		if _frame.lay.has("character"):
			room = room.grow_side(SIDE_LEFT, room.position.x - (_frame.lay.character as Rect2).end.x - about)
		if _frame.lay.has("scope"):
			room = room.grow_side(SIDE_RIGHT, (_frame.lay.scope as Rect2).position.x - about - room.end.x)
		for d in devices:
			if d.stands == "":
				room.end.y = minf(room.end.y, d.position.y - 10.0)
	_window.size = (size * open.window).clamp(open.least, open.most).min(room.size)
	_window.position = (room.position + (room.size - _window.size) * 0.5).floor()
	_note.text = open.note()
