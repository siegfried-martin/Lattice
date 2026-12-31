class_name Radio
extends Control
## The ship's radio (SND-6): what's playing, in the corner of the screen while the player flies, and a panel (K) where it's gone back, on
## or disliked with the mouse. The game goes on under it: the panel takes the mouse, so the ship holds its course. Music does the playing.
## In flight the panel's contents are in the middle of the screen with the channel's (Comms), which borrows them (lend).

signal toggled             # opened or closed

const CYAN := Color(0.5, 0.85, 1.0)
const TEXT := Color(0.82, 0.89, 0.97)
const DIM := Color(0.55, 0.66, 0.78)
const KEY := KEY_K
const WIDE := 330.0        # the panel,
const NARROW := 230.0      # and what's in the corner
const EDGE := 16.0
const ROW := 30.0
const ROWS := 5            # disliked tracks in sight at once; the rest scroll

var open := false
var flying := Callable()   # () -> bool: whether the corner's free for it. Main's
var music: Music           # null in a tour, which has none
var back: Button
var on: Button
var dislike: Button
var body: VBoxContainer    # what's in the panel,
var lent := false          # which something else is showing for now (lend)
var _corner: PanelContainer
var _panel: PanelContainer
var _titles: Array = []    # Labels, in the corner and in the panel
var _bys: Array = []
var _time: Label
var _bar: ProgressBar
var _off: VBoxContainer    # what they've disliked, and
var _list: VBoxContainer   # a row for each
var _scroll: ScrollContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # music goes on in port
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner = _box(NARROW, 8, 0.6)
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var small := VBoxContainer.new()
	small.mouse_filter = Control.MOUSE_FILTER_IGNORE
	small.add_theme_constant_override("separation", 0)
	_corner.add_child(small)
	_label(small, 11, DIM, "RADIO")
	_titles.append(_label(small, 14, TEXT))
	_bys.append(_label(small, 11, DIM))

	_panel = _box(WIDE, 14, 0.94)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	body = box
	_label(box, 13, CYAN, "RADIO")
	_titles.append(_label(box, 19, Color.WHITE))
	_bys.append(_label(box, 13, DIM))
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
	_off = VBoxContainer.new()
	_off.add_theme_constant_override("separation", 6)
	box.add_child(_off)
	_off.add_child(HSeparator.new())
	_label(_off, 12, DIM, "DISLIKED")
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_off.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 0)
	_scroll.add_child(_list)
	_show()


func listen_to(m: Music) -> void:
	music = m
	music.changed.connect(_fill)
	_fill()


func toggle() -> void:
	if music == null:
		return
	open = not open
	_show()
	toggled.emit()


func close() -> void:
	if open:
		toggle()


## The panel's contents go into something else's, to be shown there, or come back (null). Its own panel is shut meanwhile.
func lend(to: Control) -> void:
	if to != null:
		close()
	lent = to != null
	body.reparent(to if lent else _panel, false)
	_show()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and music != null and not lent \
			and (event.physical_keycode == KEY or open and event.physical_keycode == KEY_ESCAPE):
		toggle()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_show()
	if open or lent and music != null:
		var at := music.at()
		_bar.value = at.x / maxf(at.y, 0.001)
		_time.text = "%s / %s" % [_clock(at.x), _clock(at.y)] if at.y > 0.0 else ""


func _show() -> void:
	_panel.visible = open and not lent
	_corner.visible = not open and not lent and music != null and music.playing() != "" and (not flying.is_valid() or flying.call())
	for p in [_corner, _panel]:
		p.size = p.get_combined_minimum_size()
		p.position = size - p.size - Vector2(EDGE, EDGE)


## What's playing, and what won't be.
func _fill() -> void:
	var track := music.playing()
	for l in _titles:
		l.text = Music.title(track) if track != "" else "Nothing left to play"
	for l in _bys:
		l.text = Music.by(track)
		l.visible = l.text != ""
	back.disabled = track == ""
	on.disabled = music.tracks.size() < 2
	dislike.disabled = track == ""
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var off := music.off()
	_off.visible = not off.is_empty()
	for t in off:
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, ROW)
		_list.add_child(row)
		_label(row, 13, TEXT, Music.title(t)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_button(row, "Put back").pressed.connect(func(): music.put_back(t))
	_scroll.custom_minimum_size = Vector2(0, ROW * mini(off.size(), ROWS))


static func _clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


## A box for the bottom right corner. _show keeps it there, whatever's in it.
func _box(wide: float, margin: int, solid: float) -> PanelContainer:
	var p := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.1, solid)
	style.border_color = Color(CYAN, 0.35)
	style.set_border_width_all(1)
	style.set_content_margin_all(margin)
	p.add_theme_stylebox_override("panel", style)
	p.custom_minimum_size = Vector2(wide, 0)
	add_child(p)
	return p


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
