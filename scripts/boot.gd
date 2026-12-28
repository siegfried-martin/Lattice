extends Control
## Before the game: gets the world ready, showing how far along it is if that takes a while, and opens main.tscn.

static var _asked := false     # the saved game has been tried: a new start comes through here again

var _worlds := Worlds.new()
var _bar: ProgressBar
var _middle: Control
var _t := 0.0


func _ready() -> void:
	if not Worlds.playing():
		_open()
		return
	# An ordinary window filling the screen, so it can be closed: Escape lets go of the mouse. It's set here and not in the
	# project, where it would win over --windowed: a test stays small even if it never gets this far.
	get_window().mode = Window.MODE_MAXIMIZED
	if Worlds.resuming() and not _asked:
		_asked = true
		Galaxy.resumed = Saves.load_last()
		if not Galaxy.resumed.is_empty():
			_open()
			return
		Galaxy.notice = "There's no saved game that still works, so this is a new one"
		print("Galaxy: ", Galaxy.notice)
	_show()
	_worlds.start(Galaxy.sim, Galaxy.this_seed, Worlds.THIS)


func _show() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.01, 0.015, 0.03)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	middle.add_child(box)
	var label := Label.new()
	label.text = "Making a new world"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color(0.5, 0.85, 1.0))
	box.add_child(label)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(420, 10)
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.0
	box.add_child(_bar)
	middle.modulate.a = 0.0
	_middle = middle


func _process(delta: float) -> void:
	if _bar == null:
		return
	# Not shown for a world that was ready, which is here in a moment.
	_t += delta / Engine.time_scale
	_middle.modulate.a = clampf(_t * 2.0 - 2.0, 0.0, 1.0)
	_bar.value = _worlds.done
	if not _worlds.working():
		_bar = null
		_worlds.stop()
		Galaxy.begin()
		_open()


func _open() -> void:
	if Worlds.playing():
		Galaxy.prepare_next()
	get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")


func _exit_tree() -> void:
	_worlds.stop()
