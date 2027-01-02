class_name StartMenu
extends Control
## The menu the game opens on (NET-12): which world to play, or something with other players, a world or a tournament, to hold or to join. It says what
## each choice is, and no more.

signal chosen(again: bool)     # again: the saved game, and not a new world

const CYAN := Color(0.5, 0.85, 1.0)
const TEXT := Color(0.72, 0.8, 0.9)
const DIM := Color(0.45, 0.5, 0.58)
const WIDE := 380.0

static var kept := "user://net.json"   # what they go by, and where they last joined

var _box: VBoxContainer
var _said: Label               # how joining is going
var _name: LineEdit
var _at: LineEdit
var _setup: SetupScreen
var _world := false            # it's a world they're holding or joining, and not a tournament
var _going := false            # into the world they've joined


func _ready() -> void:
	Net.changed.connect(_joined)
	Net.dropped.connect(_dropped)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.01, 0.015, 0.03)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	middle.add_child(_box)
	if Net.client():   # back from a fight
		_joined()
	elif Net.why != "":   # or the server's gone
		together(false)
		_said.text = Net.why
		Net.why = ""
	else:
		_first()


func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_said = null
	var title := label(_box, "LATTICE", 52, CYAN)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size.y = 110.0


func _first() -> void:
	_clear()
	choice("New world", "A world nobody's played", true, func(): chosen.emit(false))
	var old := Saves.kept() and Saves.outdated()
	var saved := Saves.kept() and not old
	choice("Saved world", "From your last landing" if saved else "It's from an older version of the game" if old else "There's no saved game", saved, func(): chosen.emit(true))
	choice("Shared world", "With other players. There's no landing and no Lattice in it yet", true, together.bind(true))
	choice("Tournament", "Between players, on two teams", true, together.bind(false))
	choice("Quit", "", true, func(): get_tree().quit())


# --- With other players: a world (NET-1), or a tournament (NET-13) ----------------------------

func together(world: bool) -> void:
	_world = world
	_clear()
	var was: Variant = JSON.parse_string(FileAccess.get_file_as_string(kept)) if FileAccess.file_exists(kept) else null
	var last: Dictionary = was if was is Dictionary else {}
	_name = _field("Your name", str(last.get("name", "")), 20)
	choice("Hold one", "On this computer, for others to join", true, hold)
	_at = _field("Address", str(last.get("at", "")), 80)
	_at.text_submitted.connect(func(_t: String): join())
	choice("Join one", "At that address", true, join)
	_said = label(_box, "", 15, Color(1.0, 0.8, 0.5))
	_said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	choice("Back", "", true, func():
		Net.hang_up()
		_first())


func hold() -> void:
	_keep()
	_wait("Making the world" if _world else "Starting it")
	Net.hold(_name.text, Net.PORT, _world)


func join() -> void:
	if _at.text.strip_edges() == "":
		_said.text = "There's no address"
		return
	_keep()
	_wait("Joining")
	Net.join(_at.text, _name.text)


func _wait(what: String) -> void:
	_said.text = what
	for b in _box.find_children("*", "Button", true, false):
		b.disabled = b.text != "Back"


func _keep() -> void:
	var f := FileAccess.open(kept, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"name": _name.text, "at": _at.text}))


func _joined() -> void:
	if _setup != null or _going or Net.setup.is_empty():
		return
	if Net.setup.phase == "world":   # whichever page they joined from, it's what's there
		if Net.setup.players.has(Net.me):
			_going = true
			Bout.open.call_deferred(get_tree())
		return
	Bout.make_world()
	_setup = SetupScreen.new()
	add_child(_setup)
	_setup.left.connect(func():
		_gone()
		_first())


func _gone() -> void:
	if _setup != null:
		_setup.queue_free()
		_setup = null


func _dropped(why: String) -> void:
	_gone()
	together(_world)
	_said.text = why
	Net.why = ""


func _field(what: String, text: String, most: int) -> LineEdit:
	var row := HBoxContainer.new()
	_box.add_child(row)
	var l := label(row, what, 15, TEXT)
	l.custom_minimum_size.x = 100.0
	var e := LineEdit.new()
	e.text = text
	e.max_length = most
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_theme_font_size_override("font_size", 16)
	row.add_child(e)
	return e


## A button, with what it is under its name.
func choice(name: String, what: String, works: bool, press: Callable) -> Button:
	var b := button(_box, name, 20, press)
	b.custom_minimum_size = Vector2(WIDE, 46.0)
	b.disabled = not works
	if what != "":
		label(_box, what, 13, TEXT if works else DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return b


static func label(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


static func button(parent: Control, text: String, size: int, press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(press)
	parent.add_child(b)
	return b
