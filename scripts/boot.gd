extends Control
## Before the game: the menu it opens on (start_menu.gd), then gets the world ready, showing how far along it is if that takes a while, and
## opens main.tscn.

static var _asked := false     # the saved game has been tried: a new start comes through here again

var _worlds := Worlds.new()
var _bar: ProgressBar
var _middle: Control
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # what's in it is laid out over the whole window
	if Worlds.serving():
		add_child(WorldServer.new() if "--world" in OS.get_cmdline_user_args() else FightServer.new())   # the whole game, or a tournament
		return
	if not Worlds.playing():
		_open()
		return
	# An ordinary window filling the screen, so it can be closed: Escape lets go of the mouse. It's set here and not in the
	# project, where it would win over --windowed: a test stays small even if it never gets this far.
	get_window().mode = Window.MODE_MAXIMIZED
	if Worlds.asks():
		var menu := StartMenu.new()
		add_child(menu)
		menu.chosen.connect(func(again: bool):
			menu.queue_free()
			Worlds.said = true
			Galaxy.make(Worlds.pick(again))
			_ready_world(again))
		return
	_ready_world(Worlds.resuming())


## resuming: into the saved game, if it still works.
func _ready_world(resuming: bool) -> void:
	if Galaxy.start.is_empty():
		_no_world()
		return
	if resuming and not _asked:
		_asked = true
		Galaxy.resumed = Saves.load_last()
		if not Galaxy.resumed.is_empty():
			_open()
			return
		Galaxy.notice = "There's no saved game that still works, so this is a new one"
		print("Galaxy: ", Galaxy.notice)
	_show()
	_worlds.start(Galaxy.sim, Galaxy.this_seed, Worlds.THIS)


## There's no world to play in: the simulation's library isn't there, or is older or newer than the scripts (ARC-4). Said here,
## because the game would open all the same, onto stars with no ship.
func _no_world() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var label := Label.new()
	label.text = "The game can't start: its simulation library (in bin/) %s.\nBuild it with \"make gdext\" and start the game again." % (
			"doesn't match this version of the game" if Galaxy.sim != null else "hasn't been built")
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	add_child(label)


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
