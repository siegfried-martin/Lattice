class_name Outfitter
extends Control
## The outfitter (MIL-37), over the shipyard's page: one of the player's ships, its mounts, and what can go on each. Changes are made on a
## plan, and seen on the ship, and nothing's paid for until they settle on it. What fits where and what it costs is Fittings'; what's in
## stock, and the money, are the simulation's.
##
## Left, the ship's mounts, and over them what's inside it and has no place on the hull (MIL-39); in the middle the ship, with its mounts marked;
## right, what can go on the one that's picked. What's inside works as a mount does here, and has one thing in it at a time. A ship builder
## (MIL-38) is this page with the hull's own sections on it as well.

signal settled(what: String)    # paid for, and on the ship

const CYAN := Color(0.5, 0.85, 1.0)
const AMBER := Color(1.0, 0.75, 0.4)
const TEXT := Color(0.82, 0.89, 0.97)
const DIM := Color(0.55, 0.66, 0.78)
const GREEN := Color(0.55, 0.9, 0.6)
const RED := Color(1.0, 0.5, 0.42)
const OFF := Color(0.42, 0.47, 0.54)
const SIZES := {"half": "Half mount", "pair": "Pair of half mounts", "full": "Full mount", "square": "Square mount", "engine": "Engine mount",
	"autopilot": "A program to fly the ship while you don't. It runs one at a time.", "gunner": "A program to fire the turret while you don't. It runs one at a time.",
	"trawl": "A bucket thrown out astern on a line, for what's drifting by: the gold in it is scrap at the next port. Every ship has a basic one.",
	"visor": "Shows the knots in open space, and has the one shot that opens slipstreams ahead from one of them. Every ship has a basic one."}
const NEAR := 26.0               # px: a click this near a mount's mark is on it

var slot := 0                    # which of their ships
var cls := 0
var was := {}                    # the loadout it has,
var plan := {}                   # and the one it's to have
var mount := ""                  # the one that's picked
var everything := false          # testing: every part's in stock
var back := 0.5                  # the share of its price a yard gives for a part

var _places := {}
var _title: Label
var _sub: Label
var _list: VBoxContainer
var _parts: VBoxContainer
var _weight: Label
var _bar: ProgressBar
var _cost: Label
var _guns: Label
var _note: Label
var _undo: Button
var _settle: Button
var _stand: SubViewportContainer
var _turning: Node3D
var _camera: Camera3D
var _marks: Control
var _shown := ""
var _idle := 0.0                 # s since they last turned it
var _dragged := 0.0
var _round := 0.0                # how far it's turned, and tipped
var _over := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.1, 0.98)
	style.border_color = Color(CYAN, 0.5)
	style.set_border_width_all(1)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(1480, 800)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	_sub = _label(box, 13, CYAN)
	_title = _label(box, 28, Color.WHITE)
	_guns = _label(box, 14, TEXT)
	box.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(row)
	_list = _scrolled(row, 350)
	_build_stand(row)
	_parts = _scrolled(row, 430)
	box.add_child(HSeparator.new())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	box.add_child(foot)
	_weight = _label(foot, 15, TEXT)
	_weight.custom_minimum_size = Vector2(130, 0)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(200, 10)
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_bar)
	_cost = _label(foot, 17, AMBER)
	_cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_undo = _button(foot, "Undo", 16, func(): _start(was))
	_settle = _button(foot, "Fit it", 16, settle)
	_button(foot, "Back to the yard  (Esc)", 16, close)
	_note = _label(box, 14, AMBER)
	_note.custom_minimum_size = Vector2(0, 20)


func _label(parent: Control, size: int, color: Color, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, size: int, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(pressed)
	parent.add_child(b)
	return b


func _scrolled(parent: Control, wide: int) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(wide, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	scroll.add_child(box)
	return box


func _build_stand(parent: Control) -> void:
	_stand = SubViewportContainer.new()
	_stand.stretch = true
	_stand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stand.gui_input.connect(_on_stand)
	parent.add_child(_stand)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.handle_input_locally = false
	_stand.add_child(view)
	_turning = Node3D.new()
	view.add_child(_turning)
	for at in [Vector3(-40, 35, 0), Vector3(-15, -140, 0), Vector3(60, 0, 0)]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = at
		sun.light_energy = 1.4 if at.y > 0.0 else 0.5
		view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.6, 0.8)
	env.environment.ambient_light_energy = 0.6
	view.add_child(env)
	_camera = Camera3D.new()
	_camera.fov = 32.0
	view.add_child(_camera)
	_marks = Control.new()
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	_stand.add_child(_marks)


## who: LatticeSim.player(). which: the ship, among their fleet.
func open(who: Dictionary, which: int, all_parts: bool) -> void:
	slot = which
	everything = all_parts
	back = who.back
	var ship: Dictionary = who.fleet[which]
	cls = ship["class"]
	was = Fittings.read(cls, ship.parts)
	_places = Fittings.places(cls)
	mount = ""
	_sub.text = "OUTFITTER"
	_title.text = Hulls.SHIPS[cls].name
	_round = deg_to_rad(205.0)
	_over = 0.0
	_turn(0.0, 0.0)
	_note.text = ""
	visible = true
	_start(was)
	for name in _places:
		if mount == "" or plan[mount] == null and plan[name] != null:
			pick(name)


func close() -> void:
	visible = false


func _start(from: Dictionary) -> void:
	plan = from.duplicate()
	_fill()


func pick(name: String) -> void:
	mount = name
	_fill()


## Puts a part there on the plan, or with {} takes off what's there. Says why not, if it can't.
func put(on: Dictionary) -> void:
	var why := "" if on.is_empty() else why_not(on)
	_note.text = why
	if why == "":
		plan[mount] = null if on.is_empty() else on
		_fill()


func why_not(on: Dictionary) -> String:
	var why := Fittings.why_not(cls, plan, mount, on)
	return why if why != "" else "" if _has(on.part) else "Not in stock here"


## Whether there's one to be had: for sale, or come off this ship already, or what it has there.
func _has(part: String) -> bool:
	if everything or plan[mount] != null and plan[mount].part == part:
		return true
	var count := func(l: Dictionary) -> int: return l.values().filter(func(o): return o != null and o.part == part).size()
	return count.call(was) > count.call(plan) or Galaxy.sim.sells_part(Fittings.culture(part), Fittings.PARTS.keys().find(part))


func cost() -> float:
	return Fittings.cost(was, plan, back)


func settle() -> void:
	var text := Fittings.write(cls, plan)
	if text == Fittings.write(cls, was):
		return
	var pay := cost()
	var why: String = Galaxy.sim.why_not_refit(slot, pay)
	if why != "" or not Galaxy.sim.refit(slot, text, pay, Fittings.worth(cls, plan, back)):
		_note.text = why if why != "" else "That can't be done here"
		return
	was = plan.duplicate()
	_note.text = "Done, for %s credits" % _num(pay) if pay >= 1.0 else "Done, and %s credits back" % _num(-pay) if pay <= -1.0 else "Done"
	settled.emit(_note.text)
	_fill()


static func _num(x: float) -> String:
	var s := str(roundi(absf(x)))
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, ",")
	return s


# --- The page -----------------------------------------------------------------------------

func _fill() -> void:
	var text := Fittings.write(cls, plan)
	var hull := Hulls.of(cls, text)
	_guns.text = Hulls.weapons_text(hull) if Hulls.weapons_text(hull) != "" else "unarmed"
	_guns.text = _guns.text[0].to_upper() + _guns.text.substr(1)
	var looks := "%d %s" % [cls, Fittings.outside(text)]
	if _shown != looks:
		_shown = looks
		_put_on_stand(hull)
	_clear(_list)
	_label(_list, 13, CYAN, "INSIDE")   # first, where a big ship's mounts can't push it out of sight
	for name in Fittings.INSIDE:
		_mount_row(name)
	_list.add_child(HSeparator.new())
	_label(_list, 13, CYAN, "MOUNTS")
	for name in _places:
		if not Fittings.INSIDE.has(name):
			_mount_row(name)
	if hull.arms.ram:
		_label(_list, 13, DIM, "Bow:  pneumatic ram, built in, weight %d" % Items.of("pneumatic ram").weight)
	_clear(_parts)
	if mount != "":
		_choices()
	var sum := Fittings.total(cls, plan)
	var most := Fittings.room(cls)
	_weight.text = "Weight  %d of %d" % [sum, most]
	_bar.max_value = most
	_bar.value = sum
	var pay := cost()
	var changed := text != Fittings.write(cls, was)
	var why: String = Galaxy.sim.why_not_refit(slot, pay)
	_cost.text = "" if not changed else "%s credits" % _num(pay) if pay >= 1.0 else "%s credits back" % _num(pay) if pay <= -1.0 else "Nothing to pay"
	if changed and why != "":
		_cost.text += "   %s" % why
	_cost.add_theme_color_override("font_color", RED if why != "" else GREEN if pay < 1.0 else AMBER)
	_undo.disabled = not changed
	_settle.disabled = not changed or why != ""
	_marks.queue_redraw()


func _clear(box: Control) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _mount_row(name: String) -> void:
	var on: Variant = plan[name]
	var b := _button(_list, "", 14, pick.bind(name))
	b.toggle_mode = true
	b.set_pressed_no_signal(name == mount)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = "%s\n%s" % [_places[name], Fittings.BASIC.get(name, "-") if on == null else Fittings.words(on)]
	b.clip_text = true
	b.custom_minimum_size = Vector2(0, 46)
	var color := OFF if on == null and not Fittings.BASIC.has(name) else TEXT
	if not Fittings.same(on, was[name]):
		color = AMBER
	for what in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(what, color)


## What can go on the mount that's picked: every part that fits it, always in the same order, with what's on it lit where it stands. What
## this yard hasn't got comes after, so that it's known to be had somewhere.
func _choices() -> void:
	var on: Variant = plan[mount]
	_label(_parts, 17, Color.WHITE, _places[mount])
	_wrapped(SIZES[Fittings.socket(cls, mount).takes], DIM, 13)
	_parts.add_child(HSeparator.new())
	var least: String = Fittings.BASIC.get(mount, "Nothing")   # a trawl is never nothing: the basic one's there under any other
	var none := _button(_parts, least if on == null else "%s  (take %s)" % [least, "this one out" if Fittings.BASIC.has(mount) else "it off"], 15, put.bind({}))
	_light(none, on == null)
	var here := []
	var away := []
	for part in Fittings.choices(cls, mount):
		(here if on != null and on.part == part or _has(part) else away).append(part)
	_label(_parts, 13, CYAN, "IN STOCK HERE" if not here.is_empty() else "NOTHING IN STOCK HERE FITS")
	for part in here:
		_choice(part, on)
	if not away.is_empty():
		_parts.add_child(HSeparator.new())
		_label(_parts, 13, DIM, "SOLD AT OTHER YARDS")
		for part in away:
			_choice(part, on)


func _choice(part: String, on: Variant) -> void:
	var fitted: bool = on != null and on.part == part
	# What the ship was built with comes back as it was, with as many rounds.
	var built: Variant = Fittings.stock(cls)[mount]
	var one: Dictionary = on if fitted else was[mount] if was[mount] != null and was[mount].part == part else built if built != null and built.part == part else Fittings.one(part)
	var sold := fitted or _has(part)
	var why := "" if fitted else Fittings.why_not(cls, plan, mount, one)
	var can := sold and why == ""
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_parts.add_child(row)
	var b := _button(row, Fittings.words(one), 15, put.bind(one))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not can
	_light(b, fitted)
	var w := _label(row, 13, TEXT if can else OFF, "" if Fittings.INSIDE.has(mount) else "weight %d" % Fittings.weight(one))
	w.custom_minimum_size = Vector2(70, 0)
	var p := _label(row, 14, CYAN if fitted else AMBER if can else OFF, "fitted" if fitted else _num(Fittings.price(one)))
	p.custom_minimum_size = Vector2(66, 0)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if why != "":
		_wrapped(why, RED if sold else DIM)
	if fitted and one.rounds >= 0 and Fittings.of(part).most > 1:
		var rounds := HBoxContainer.new()
		rounds.add_theme_constant_override("separation", 8)
		_parts.add_child(rounds)
		for step in [-1, 1]:
			var more := {"part": part, "rounds": (one.rounds as int) + (step as int)}
			var r := _button(rounds, "One round more" if step > 0 else "One less", 14, put.bind(more))
			r.disabled = more.rounds < 1 or step > 0 and (more.rounds > maxi(Fittings.of(part).most, _built_rounds(part)) or why_not(more) != "")
	_about(part)


## A choice, lit if it's the one on the mount.
func _light(b: Button, lit: bool) -> void:
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.toggle_mode = true
	b.set_pressed_no_signal(lit)
	b.button_mask = 0 if lit else MOUSE_BUTTON_MASK_LEFT   # it's on already
	if lit:
		for what in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(what, CYAN)


func _built_rounds(part: String) -> int:
	var built: Variant = Fittings.stock(cls)[mount]
	return built.rounds if built != null and built.part == part else 0


func _about(part: String) -> void:
	var whose := Fittings.culture(part)
	_wrapped("%s%s" % ["" if whose == 0 else "%s.  " % Hulls.CULTURES[whose], Fittings.about(part)], DIM)


func _wrapped(text: String, color: Color, size := 12) -> void:
	var l := _label(_parts, size, color, text)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(410, 0)


# --- The ship -----------------------------------------------------------------------------

func _put_on_stand(h: Dictionary) -> void:
	for c in _turning.get_children():
		_turning.remove_child(c)
		c.queue_free()
	var model := ShipMesh.build(h, ShipMesh.PLAYER_TINT, false, ShipMesh.PLAYER_TINT)
	ShipMesh.set_engine_glow(model, 0.4)
	_turning.add_child(model)
	var far := (h.size as Vector3).length() * 1.42
	_camera.far = far * 4.0
	_camera.look_at_from_position(Vector3(0.0, 0.42, 0.9) * far, Vector3.ZERO)


## Round about its own upright, and then over about the screen's, so what's nearest goes the way the mouse does whichever way it faces.
func _turn(round_by: float, over_by: float) -> void:
	_round += round_by
	_over = clampf(_over + over_by, -1.9, 1.9)
	_turning.basis = Basis(Vector3.RIGHT, _over) * Basis(Vector3.UP, _round)


func _process(delta: float) -> void:
	if not visible:
		return
	_idle += delta
	if _idle > 4.0:
		_turn(delta * 0.2, 0.0)
	_marks.queue_redraw()


## Where a mount is on the stand, and whether it faces the one looking.
func _mark(name: String) -> Array:
	var at: Transform3D = Fittings.socket(cls, name).at
	var p := _turning.transform * at.origin
	var up := (_turning.basis * (at.basis.z if name == Fittings.ENGINE else at.basis.y)).normalized()
	return [_camera.unproject_position(p), up.dot((_camera.position - p).normalized()) > -0.15]


func _draw_marks() -> void:
	for name in _places:
		if Fittings.INSIDE.has(name):
			continue
		var m := _mark(name)
		var on: Variant = plan[name]
		var color := Color.WHITE if name == mount else AMBER if not Fittings.same(on, was[name]) else CYAN if on != null else DIM
		color.a = 1.0 if name == mount else 0.75 if m[1] else 0.22
		var r := 13.0 if name == mount else 8.0
		_marks.draw_arc(m[0], r, 0.0, TAU, 28, color, 2.0, true)
		if on != null:
			_marks.draw_circle(m[0], 2.5, color)


func _on_stand(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_idle = 0.0
		_dragged += event.relative.length()
		_turn(event.relative.x * 0.008, event.relative.y * 0.008)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragged = 0.0
			return
		_idle = 0.0
		if _dragged > 5.0:
			return
		var best := ""
		var near := NEAR
		for name in _places:
			if Fittings.INSIDE.has(name):
				continue
			var m := _mark(name)
			var d: float = (m[0] as Vector2).distance_to(event.position) + (0.0 if m[1] else 10.0)
			if d < near:
				near = d
				best = name
		if best != "":
			pick(best)
