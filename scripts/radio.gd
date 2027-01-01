class_name Radio
extends Device
## The ship's radio (SND-6, CKP-3): on the dash, what's playing; opened in the middle of the screen (K), that and where it's gone back, on or
## disliked with the mouse, what played before it, and what's been disliked. It opens in port and over the map too, where there's no
## cockpit to see. Music does the playing.

const ROW := 28.0
const GRILLE := 74.0       # the speaker's share of the face

var music: Music           # null in a tour, which has none
var back: Button
var on: Button
var dislike: Button
var _title: Label
var _by: Label
var _time: Label
var _bar: ProgressBar
var _before: VBoxContainer # what played before this, a row for each,
var _off: VBoxContainer    # what they've disliked, and
var _list: VBoxContainer   # a row for each


func _init() -> void:
	super()
	tabs = ["RADIO"]
	keys = [KEY_K]
	end = 1
	face = Vector2(300.0, 112.0)
	window = Vector2(0.44, 0.66)
	least = Vector2(560.0, 420.0)
	most = Vector2(760.0, 640.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	screen = box
	_title = _label(box, 22, Color.WHITE)
	_by = _label(box, 14, DIM)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 4)
	_bar.max_value = 1.0
	_bar.step = 0.0
	for part in [["background", Color(0, 0, 0, 0.6)], ["fill", CYAN]]:
		var flat := StyleBoxFlat.new()
		flat.bg_color = part[1]
		_bar.add_theme_stylebox_override(part[0], flat)
	box.add_child(_bar)
	_time = _label(box, 12, DIM)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	back = _button(row, "Previous")
	back.pressed.connect(func(): music.prev())
	on = _button(row, "Next")
	on.pressed.connect(func(): music.next())
	dislike = _button(row, "Dislike")
	dislike.pressed.connect(func(): music.dislike())
	for b in [back, on, dislike]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(HSeparator.new())
	var lists := HBoxContainer.new()
	lists.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lists.add_theme_constant_override("separation", 20)
	box.add_child(lists)
	_before = _rows(lists, "PLAYED")
	_list = _rows(lists, "DISLIKED")
	_off = _list.get_parent().get_parent() as VBoxContainer


func listen_to(m: Music) -> void:
	music = m
	music.changed.connect(_fill)
	_fill()


func usable() -> bool:
	return music != null


func opened() -> void:
	_fill()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()
	if open and music != null:
		var at := music.at()
		_bar.value = at.x / maxf(at.y, 0.001)
		_time.text = "%s / %s" % [_clock(at.x), _clock(at.y)] if at.y > 0.0 else ""


## The radio on the dash: its speaker, and a pane that says what's playing and how far through it is.
func _draw() -> void:
	var track: String = music.playing() if music != null else ""
	var pane := glass([GRILLE, 0.0, 0.0, 0.0])
	housing(pane, track != "")
	var font := ThemeDB.fallback_font
	draw_line(Vector2(size.x - 26.0, 2.0), Vector2(size.x + 4.0, -58.0), RIM, 2.0, true)   # the aerial
	draw_circle(Vector2(size.x + 4.0, -58.0), 2.6, RIM)
	for row in 9:
		for col in 7:
			draw_circle(Vector2(CASE + 8.0 + col * 9.2, CASE + 9.0 + row * (size.y - 2.0 * CASE - 18.0) / 8.0), 1.9, Color(0, 0, 0, 0.75))
	var x := pane.position.x + 10.0
	var w := pane.size.x - 20.0
	draw_string(font, Vector2(x, pane.position.y + 16.0), "RADIO", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(CYAN, 0.9 if music != null else 0.35))
	if music == null:
		return
	draw_string(font, Vector2(x, pane.position.y + 40.0), Music.title(track) if track != "" else "Nothing left to play", HORIZONTAL_ALIGNMENT_LEFT, w, 14, TEXT)
	draw_string(font, Vector2(x, pane.position.y + 57.0), Music.by(track), HORIZONTAL_ALIGNMENT_LEFT, w, 11, DIM)
	var at := music.at()
	if at.y > 0.0:
		var line := Rect2(x, pane.end.y - 13.0, w, 2.0)
		draw_rect(line, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(line.position, Vector2(w * clampf(at.x / at.y, 0.0, 1.0), 2.0)), CYAN)


## What's playing, what played before it, and what won't be.
func _fill() -> void:
	var track := music.playing()
	_title.text = Music.title(track) if track != "" else "Nothing left to play"
	_by.text = Music.by(track)
	_by.visible = _by.text != ""
	back.disabled = track == ""
	on.disabled = music.tracks.size() < 2
	dislike.disabled = track == ""
	for list in [_before, _list]:
		for c in list.get_children():
			list.remove_child(c)
			c.queue_free()
	for i in range(music.played.size() - 1, -1, -1):   # the latest first
		var t: String = music.played[i]
		var row := _row(_before, Music.title(t))
		var by := _label(row, 12, DIM, Music.by(t))
		by.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING   # or it has no width of its own
		by.size_flags_horizontal = Control.SIZE_SHRINK_END
		by.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var off := music.off()
	_off.visible = not off.is_empty()
	for t in off:
		_button(_row(_list, Music.title(t)), "Put back").pressed.connect(func(): music.put_back(t))


static func _clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


## A list under its name, which scrolls: the rows go in what's returned.
func _rows(parent: Control, name_: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	parent.add_child(col)
	_label(col, 12, DIM, name_)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	scroll.add_child(list)
	return list


## A row of a list, with a track's name in it.
func _row(list: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, ROW)
	row.add_theme_constant_override("separation", 10)
	list.add_child(row)
	_label(row, 13, TEXT, text).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row


func _label(parent: Control, size_: int, color: Color, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", color)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l


func _button(parent: Control, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE   # the keys are the ship's
	b.add_theme_font_size_override("font_size", 13)
	parent.add_child(b)
	return b
