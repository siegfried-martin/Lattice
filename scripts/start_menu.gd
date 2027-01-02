class_name StartMenu
extends Control
## The menu the game opens on (NET-12): which world to play. It says what each choice is, and no more.

signal chosen(again: bool)     # again: the saved game, and not a new world

const CYAN := Color(0.5, 0.85, 1.0)
const TEXT := Color(0.72, 0.8, 0.9)
const DIM := Color(0.45, 0.5, 0.58)
const WIDE := 380.0

var _box: VBoxContainer


func _ready() -> void:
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
	var title := label(_box, "LATTICE", 52, CYAN)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size.y = 110.0
	choice("New world", "A world nobody's played", true, func(): chosen.emit(false))
	var old := Saves.kept() and Saves.outdated()
	var saved := Saves.kept() and not old
	choice("Saved world", "From your last landing" if saved else "It's from an older version of the game" if old else "There's no saved game", saved, func(): chosen.emit(true))
	choice("Quit", "", true, func(): get_tree().quit())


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
