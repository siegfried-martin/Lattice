class_name Comms
extends Control
## The channel and the radio in the middle of the screen (DLG-5, SND-6), while the player flies: Y or K. Everything said lately, with the
## names in it to click: a ship's is looked for and told about, a place's opens the map there. The game goes on under it and shows
## through it; the panel takes the mouse, so the ship holds its course. Board has what's said and Radio what's playing: this shows them,
## and like the board it only reads the world (DLG-1).

signal toggled                                # opened or closed
signal ship_picked(id: int, name: String)     # somebody in earshot, by who they are: Main looks for their ship
signal place_picked(at: Vector3)              # somewhere, in the world: Main opens the map on it

const KEYS := [KEY_Y, KEY_K]
const PANEL := Color(0.02, 0.05, 0.1, 0.5)    # the ship shows through
const CYAN := Color(0.5, 0.85, 1.0)
const WIDE := Vector3(0.64, 620.0, 1060.0)    # the panel: a share of the screen, and no less or more than these
const HIGH := Vector3(0.62, 320.0, 640.0)
const SIDE := 290.0                           # the column on the right: who someone is, and the radio
const LOOK := 0.5                             # real seconds between looks at whoever was clicked
const SIZE := 14                              # the words

var open := false
var board: Board
var radio: Radio
var flying := Callable()    # () -> bool: whether there's a channel to show. Main's
var away := Callable()      # (metres) -> String: a distance as the HUD writes it. Main's
var who := -1               # whose name was last clicked

var _panel: PanelContainer
var _head: Label
var _log: RichTextLabel
var _left: ProgressBar      # how long they'll wait for an answer
var _asks: RichTextLabel
var _side: VBoxContainer
var _card: VBoxContainer
var _name: Label
var _about: RichTextLabel
var _slot: VBoxContainer    # the radio's, while this is open
var _next := 0              # the first post that isn't in the log yet (Board.said)
var _asked: Array = []
var _look := 0.0
var _font: FontFile         # the words' font (_words)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # it shuts itself when they put in, and the game stops
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Color(CYAN, 0.35)
	style.set_border_width_all(1)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.visible = false
	add_child(_panel)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	_panel.add_child(cols)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	cols.add_child(left)
	_head = _label(left, 13, CYAN)
	_log = _words(left)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_left = ProgressBar.new()
	_left.show_percentage = false
	_left.custom_minimum_size = Vector2(0, 2)
	_left.max_value = 1.0
	_left.step = 0.0
	for part in [["background", Color(0, 0, 0, 0.0)], ["fill", Color(Board.YOU, 0.7)]]:
		var flat := StyleBoxFlat.new()
		flat.bg_color = part[1]
		_left.add_theme_stylebox_override(part[0], flat)
	left.add_child(_left)
	_asks = _words(left)
	_asks.fit_content = true
	_asks.scroll_active = false

	_side = VBoxContainer.new()
	_side.custom_minimum_size = Vector2(SIDE, 0)
	_side.add_theme_constant_override("separation", 8)
	cols.add_child(_side)
	_card = VBoxContainer.new()
	_card.add_theme_constant_override("separation", 4)
	_side.add_child(_card)
	_name = _label(_card, 19, Color.WHITE)
	_about = _words(_card)
	_about.fit_content = true
	_about.scroll_active = false
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(gap)
	_slot = VBoxContainer.new()
	_side.add_child(_slot)
	for w in [_log, _asks, _about]:
		w.meta_clicked.connect(_picked)


func toggle() -> void:
	if not open and not _can():
		return
	open = not open
	_panel.visible = open
	board.up = open
	if radio != null and radio.music != null:
		radio.lend(_slot if open else null)
	if open:
		_next = -1
		_asked = [null]
		_look = 0.0
		_show()
	toggled.emit()


func close() -> void:
	if open:
		toggle()


func _can() -> bool:
	return board != null and (not flying.is_valid() or flying.call())


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	if not event.echo and (event.physical_keycode in KEYS and _can() or open and event.physical_keycode == KEY_ESCAPE):
		toggle()
		get_viewport().set_input_as_handled()
	elif open and event.physical_keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:   # back through what's been said, as the wheel goes
		scroll(-1.0 if event.physical_keycode == KEY_PAGEUP else 1.0)
		get_viewport().set_input_as_handled()


## Back or on through the log, by so many times what's in sight. At its end it follows what's said next.
func scroll(pages: float) -> void:
	var bar := _log.get_v_scroll_bar()
	bar.value += pages * bar.page * 0.8


func _process(delta: float) -> void:
	if not open:
		return
	if not _can():
		close()
		return
	_look -= delta
	_show()


func _show() -> void:
	_panel.size = Vector2(clampf(size.x * WIDE.x, WIDE.y, WIDE.z), clampf(size.y * HIGH.x, HIGH.y, HIGH.z)).min(size - Vector2(24.0, 24.0))
	_panel.position = ((size - _panel.size) * 0.5).floor()
	_head.text = "ON THE CHANNEL: %d" % board.crowd if board.crowd > 0 else "NOBODY ON THE CHANNEL"
	if board.said != _next:
		_more()
	var asks := board.asking()
	if asks != _asked:
		_asked = asks
		var out := ""
		for i in asks.size():
			out += "%s[url=reply:%d][color=#%s]%d[/color]   %s[/url]" % ["" if i == 0 else "\n", i, Board.YOU.to_html(false), i + 1, Board.plain(asks[i])]
		_asks.text = out
		_asks.visible = not asks.is_empty()
	_left.value = board.waiting()
	_left.modulate.a = 0.0 if asks.is_empty() else 1.0
	if _look <= 0.0:
		_look = LOOK
		_tell()
	_side.visible = _card.visible or _slot.get_child_count() > 0


## The posts that aren't in the log yet go on the end of it; all of them, if it's just been opened or it's another game.
func _more() -> void:
	if _next < 0 or board.said < _next:
		_log.clear()
		_next = 0
	for p in board.feed:
		if p.n < _next:
			continue
		var name := Board.plain(p.who)
		if p.link != "":
			name = "[url=%s:%d]%s[/url]" % [p.link, p.n, name]
		_log.append_text("%s[color=#%s]%s[/color]   [color=#%s][font_size=11]day %d[/font_size][/color]\n[color=#%s]%s[/color]" % [
			"" if _log.get_parsed_text() == "" else "\n\n", (p.color as Color).to_html(false), name, Board.DIM.to_html(false), p.day,
			(Board.KIND_COLOR[p.kind] as Color).to_html(false), p.rich])
	_next = board.said


## Something clicked: an answer, somebody, or somewhere. "kind:number", and for a name in a post which post, for the words.
func _picked(meta: Variant) -> void:
	var parts := str(meta).split(":")
	var id := int(parts[1])
	var words := ""
	if parts.size() > 2:
		for p in board.feed:
			if p.n == int(parts[2]):
				words = p.text
	match parts[0]:
		"reply":
			board.reply(id)
		"ship":
			who = id
			_tell()
			if not board.member(id).is_empty():
				ship_picked.emit(id, Galaxy.sim.character(id).name)
		"planet":
			board.pin(id, words)
			place_picked.emit(Galaxy.bodies[id].world)
		"sector":
			if words != "":
				board._pin_sector(id, words)
			place_picked.emit(Galaxy.sector_center(Jobs.coord(id)))
		"site":
			place_picked.emit(Galaxy.net.sites[id].pos)


## Who the last one clicked is, as far as anyone on the channel would know: what they are and whose, and while they're in earshot
## what they're flying, where to, with what, and where they are.
func _tell() -> void:
	var c: Dictionary = Galaxy.sim.character(who) if who >= 0 else {}
	_card.visible = not c.is_empty()
	if c.is_empty():
		return
	var facts := BoardFacts.of_ship(who)
	_name.text = c.name
	_name.add_theme_color_override("font_color", board._face(facts, {"id": who}).color if c.alive else Board.DIM)
	if not c.alive:
		_about.text = "Lost"
		return
	var lines: Array = [Board.plain(Fleets.role(c))]
	if not c.pirate:
		lines.append("Of %s" % _to(facts, "speaker.faction") if facts.has("speaker.faction") else "Of no faction")
	var m := board.member(who)
	if m.is_empty():
		lines.append("Out of earshot")
	else:
		var ship: String = "A %s" % (Hulls.SHIPS[m.cls].name as String).to_lower() if m.cls >= 0 else ""
		if c.ships > 1:
			ship = "%s of %d ships" % ["One" if ship == "" else ship + ", one", c.ships]
		if ship != "":
			lines.append(ship)
		if c.good != "":
			lines.append("Carrying %s" % String(c.good).replace("_", " "))
		if m.port >= 0:
			lines.append("In port at [url=planet:%d]%s[/url]" % [m.port, Board.plain(Galaxy.bodies[m.port].name)])
		else:
			if facts.has("speaker.bound"):
				lines.append("Bound for %s" % _to(facts, "speaker.bound"))
			var far: String = away.call(m.far * Galaxy.WIDTH) if away.is_valid() else ""
			lines.append("%s%s" % ["In a fight" if m.battle >= 0 else "Under way", "" if far == "" else ", %s off" % far])
		if facts.get("speaker.foe", false) or facts.get("speaker.friend", false):
			lines.append("[color=#%s]%s[/color]" % [(Color(1.0, 0.45, 0.35) if facts.get("speaker.foe", false) else Board.YOU).to_html(false),
				"HOSTILE" if facts.get("speaker.foe", false) else "FRIENDLY"])
	var out := "\n".join(lines)
	if out != _about.text:
		_about.text = out


## A fact's words, as a link if it's something to point at.
func _to(facts: Dictionary, name: String) -> String:
	var to := board.link(name, facts)
	return Board.plain(facts[name]) if to == "" else "[url=%s]%s[/url]" % [to, Board.plain(facts[name])]


func _label(parent: Control, size_: int, color: Color, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 4)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
	return l


## Words with names in them to click.
func _words(parent: Control) -> RichTextLabel:
	var w := RichTextLabel.new()
	w.bbcode_enabled = true
	w.focus_mode = Control.FOCUS_NONE   # the keys are the ship's
	w.add_theme_font_size_override("normal_font_size", SIZE)
	w.add_theme_color_override("default_color", Board.TEXT)
	w.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	w.add_theme_constant_override("outline_size", 4)
	w.add_theme_constant_override("line_separation", 3)
	# What can be clicked is underlined, and plainly: the font's own line is a third of a pixel thick, and half of them go missing.
	if _font == null:
		_font = ThemeDB.fallback_font.duplicate()
		_font.set_cache_underline_thickness(0, SIZE, 1.4)
	w.add_theme_font_override("normal_font", _font)
	w.add_theme_constant_override("underline_alpha", 100)
	parent.add_child(w)
	return w
