class_name Comms
extends Device
## The channel's monitor (DLG-5, CKP-3): on the dash, the last few things said and what the player could answer; opened in the middle of the
## screen (Y), everything said lately, with the names in it to click. A click says what's known of whoever or wherever it is, beside the
## log, and from there a place can be seen on the map. Board has what's said: this shows it, and like the board it only reads the world (DLG-1).

signal ship_picked(id: int, name: String)     # somebody in earshot, by who they are: Main looks for their ship
signal place_picked(at: Vector3)              # somewhere, in the world: Main opens the map on it
signal hail_asked(id: int)                    # somebody whose ship is in sight, to be hailed (DLG-8)

const SIDE := 310.0                           # the column on the right: what's known of what was clicked
const LOOK := 0.5                             # real seconds between looks at it
const SIZE := 14                              # the words
const SMALL := 13                             # and on the dash
const HOSTILE := Color(1.0, 0.45, 0.35)

var board: Board
var live := Callable()      # () -> bool: whether there's a channel to show. Main's
var away := Callable()      # (metres) -> String: a distance as the HUD writes it. Main's
var about := {}             # what was last clicked: {kind: "ship", "planet", "sector" or "site", id}

var _log: RichTextLabel
var _left: ProgressBar      # how long they'll wait for an answer
var _asks: RichTextLabel
var _rule: ColorRect        # between the log and
var _card: VBoxContainer    # what's known of what was clicked
var _name: Label
var _about: RichTextLabel
var _to_map: Button         # under what's said of a place that's on the map: the map, with it in view
var _hail: Button           # under what's said of somebody who could be hailed now (DLG-8)
var can_hail := Callable()  # main's: whether this character's ship is one that L would hail
var _next := 0              # the first post that isn't in the log yet (Board.said)
var _asked: Array = []
var _look := 0.0
var _font: FontFile         # the words' font (_words)


func _init() -> void:
	super()
	tabs = ["GLOBAL CHAT"]   # the human's: more are to come beside it, news and the like
	title = "CHAT"
	key_name = "Y"
	keys = [KEY_Y]
	end = -1
	face = Vector2(400.0, 236.0)
	window = Vector2(0.74, 0.76)
	least = Vector2(700.0, 420.0)
	most = Vector2(1320.0, 800.0)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	screen = cols
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	cols.add_child(left)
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
	_rule = ColorRect.new()
	_rule.color = Color(CYAN, 0.16)
	_rule.custom_minimum_size = Vector2(1, 0)
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_child(_rule)
	_card = VBoxContainer.new()
	_card.custom_minimum_size = Vector2(SIDE, 0)
	_card.add_theme_constant_override("separation", 6)
	cols.add_child(_card)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 20)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.add_child(_name)
	_about = _words(_card)
	_about.fit_content = true
	_about.scroll_active = false
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(gap)
	_to_map = _card_button("SHOW ON MAP")
	_to_map.pressed.connect(func():
		if on_map():
			place_picked.emit(_where(about)))
	_hail = _card_button("HAIL (L)")
	_hail.pressed.connect(func():
		if hailable():
			hail_asked.emit(about.id))
	for w in [_log, _asks, _about]:
		w.meta_clicked.connect(_picked)


func usable() -> bool:
	return board != null and (not live.is_valid() or live.call())


func note() -> String:
	return "%d ON THE CHANNEL" % board.crowd if board.crowd > 0 else "NOBODY ON THE CHANNEL"


func opened() -> void:
	_next = -1
	_asked = [null]
	_look = 0.0
	_show()


## Back through what's been said, as the wheel goes.
func key(code: int) -> bool:
	if code not in [KEY_PAGEUP, KEY_PAGEDOWN]:
		return false
	scroll(-1.0 if code == KEY_PAGEUP else 1.0)
	return true


## The wheel goes through what's been said wherever the pointer is, as far a notch as it does over the log itself: the log moves a
## sixteenth of what's in sight as the wheel goes down and again as it comes up, and this hears only of the first.
func wheel(notches: float) -> void:
	var bar := _log.get_v_scroll_bar()
	bar.value += notches * bar.page / 8.0


## Back or on through the log, by so many times what's in sight. At its end it follows what's said next.
func scroll(pages: float) -> void:
	var bar := _log.get_v_scroll_bar()
	bar.value += pages * bar.page * 0.8


func _process(delta: float) -> void:
	if visible:
		queue_redraw()
	if open:
		_look -= delta
		_show()


# --- On the dash ----------------------------------------------------------------------------

## The monitor: from the bottom up, what the player could answer and then the posts, the newest lowest. What was said a while ago dims.
func _draw() -> void:
	var on := usable()
	var pane := glass()
	housing(pane, on)
	var font := ThemeDB.fallback_font
	var x := pane.position.x + 10.0
	var w := pane.size.x - 20.0
	mark(self, Vector2(x, pane.position.y + 16.0), title, key_name, on, on)
	if not on:
		return
	draw_string(font, Vector2(x, pane.position.y + 16.0), "%d" % board.crowd, HORIZONTAL_ALIGNMENT_RIGHT, w, 11, DIM)
	draw_line(Vector2(pane.position.x + 1.0, pane.position.y + 23.0), Vector2(pane.end.x - 1.0, pane.position.y + 23.0), Color(CYAN, 0.18), 1.0)
	var top := pane.position.y + 28.0
	var y := pane.end.y - 8.0
	var asks := board.asking()
	var talking := board.talking()
	for i in range(asks.size() - 1, -1, -1):
		y -= font.get_multiline_string_size(asks[i], HORIZONTAL_ALIGNMENT_LEFT, w - 22.0, SMALL).y + 3.0
		draw_string(font, Vector2(x, y + font.get_ascent(SMALL)), "%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL, Board.YOU)
		draw_multiline_string(font, Vector2(x + 22.0, y + font.get_ascent(SMALL)), asks[i], HORIZONTAL_ALIGNMENT_LEFT, w - 22.0, SMALL, -1, Color.WHITE)
	if not asks.is_empty():
		y -= 6.0
		draw_rect(Rect2(x, y + 1.0, w * board.waiting(), 2.0), Color(Board.YOU, 0.7))   # how long they'll wait for an answer
		y -= 4.0
	for i in range(board.feed.size() - 1, maxi(-1, board.feed.size() - 1 - int(Board.T.shown)), -1):
		var p: Dictionary = board.feed[i]
		var a := 1.0 if talking else lerpf(1.0, 0.5, clampf((p.age - Board.T.stays) / Board.T.fade, 0.0, 1.0))
		var high := font.get_multiline_string_size(p.text, HORIZONTAL_ALIGNMENT_LEFT, w, SMALL).y
		if y - high - 17.0 < top:
			break
		y -= high
		draw_multiline_string(font, Vector2(x, y + font.get_ascent(SMALL)), p.text, HORIZONTAL_ALIGNMENT_LEFT, w, SMALL, -1, Color(Board.KIND_COLOR[p.kind], a))
		y -= 16.0
		draw_string(font, Vector2(x, y + font.get_ascent(11)), p.who, HORIZONTAL_ALIGNMENT_LEFT, w, 11, Color(p.color, a))
		y -= 7.0


# --- In the middle --------------------------------------------------------------------------

func _show() -> void:
	if board.said != _next:
		_more()
	var asks := board.asking()
	if asks != _asked:
		_asked = asks
		var out := ""
		for i in asks.size():
			out += "%s[url=reply:%d][color=#%s]%d[/color]   %s[/url]" % ["" if i == 0 else "\n", i, Board.YOU.to_html(false), i + 1, plain(asks[i])]
		_asks.text = out
		_asks.visible = not asks.is_empty()
	_left.value = board.waiting()
	_left.modulate.a = 0.0 if asks.is_empty() else 1.0
	if _look <= 0.0:
		_look = LOOK
		_tell()


## The posts that aren't in the log yet go on the end of it; all of them, if it's just been opened or it's another game.
func _more() -> void:
	if _next < 0 or board.said < _next:
		_log.clear()
		_next = 0
	for p in board.feed:
		if p.n < _next:
			continue
		var name := plain(p.who)
		if p.link != "":
			name = "[url=%s:%d]%s[/url]" % [p.link, p.n, name]
		_log.append_text("%s[color=#%s]%s[/color]   [color=#%s][font_size=11]day %d[/font_size][/color]\n[color=#%s]%s[/color]" % [
			"" if _log.get_parsed_text() == "" else "\n\n", (p.color as Color).to_html(false), name, Board.DIM.to_html(false), p.day,
			(Board.KIND_COLOR[p.kind] as Color).to_html(false), p.rich])
	_next = board.said


## Something clicked: an answer, somebody, somewhere, or the way to the map. "kind:number", and for a name in a post which post, for the
## words. Whoever or wherever it is, is told about beside the log; a place someone named is marked for the map as well.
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
			return
		"ship":
			if not board.member(id).is_empty():
				ship_picked.emit(id, Galaxy.mine.character(id).get("name", ""))
		"planet":
			if words != "":
				board.pin(id, words)
		"sector":
			if words != "":
				board._pin_sector(id, words)
	about = {"kind": parts[0], "id": id}
	_tell()


## A button under what's said of whatever was clicked.
func _card_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE   # the keys are the ship's
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", 12)
	for state in ["normal", "hover", "pressed"]:
		var cap := StyleBoxFlat.new()
		cap.bg_color = Color(CYAN, {"normal": 0.06, "hover": 0.16, "pressed": 0.28}[state])
		cap.border_color = Color(CYAN, 0.55 if state == "normal" else 0.95)
		cap.set_border_width_all(1)
		cap.set_corner_radius_all(3)
		cap.content_margin_left = 14
		cap.content_margin_right = 14
		cap.content_margin_top = 7
		cap.content_margin_bottom = 7
		b.add_theme_stylebox_override(state, cap)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, CYAN.lightened(0.0 if state == "font_color" else 0.4))
	_card.add_child(b)
	return b


## Whether what's being told about is somebody whose ship would answer a hail now (DLG-8).
func hailable() -> bool:
	return about.get("kind", "") == "ship" and can_hail.is_valid() and can_hail.call(about.id)


## Whether what's being told about is a place, and one that's on the map (WLD-29).
func on_map() -> bool:
	return about.get("kind", "") in ["planet", "sector", "site"] and Galaxy.knows(_where(about))


## Where a place is, in the world.
func _where(place: Dictionary) -> Vector3:
	match place.kind:
		"planet":
			return Galaxy.bodies[place.id].world
		"sector":
			return Galaxy.sector_center(Jobs.coord(place.id))
	return Galaxy.net.sites[place.id].pos


## What was last clicked, as far as anyone on the channel would know.
func _tell() -> void:
	var lines: Array = []
	var title := ""
	var color := Color.WHITE
	match about.get("kind", ""):
		"ship":
			var c: Dictionary = Galaxy.mine.character(about.id)
			if not c.is_empty():
				title = c.name
				var facts := BoardFacts.of_ship(about.id)
				color = board._face(facts, {"id": about.id}).color if c.alive else Board.DIM
				lines = _of_ship(c, facts) if c.alive else ["Lost"]
		"planet":
			var b: Dictionary = Galaxy.bodies[about.id]
			title = b.name
			color = Galaxy.faction_color(Galaxy.owners[about.id])
			var governor: int = Galaxy.mine.planet(about.id).get("governor", -1)
			for f in Galaxy.planet_facts(about.id):
				var said: String = plain(f[1])
				if f[0] == "Governor" and governor >= 0:
					said = "[url=ship:%d]%s[/url]" % [governor, said]
				lines.append("%s   %s" % [_dim(f[0]), said])
			lines.append("%s   [url=sector:%d]%s[/url]" % [_dim("Sector"), Galaxy.sectors[b.sector].index, Galaxy.sector_name(b.sector)])
			lines.append(_off(b.world))
		"sector":
			var c: Vector2i = Jobs.coord(about.id)
			title = "Sector %s" % Galaxy.sector_name(c)
			var at: Vector3 = Galaxy.sector_center(c)
			if not Galaxy.seen.has(c):
				lines.append("You've never been near it")
				lines.append(_off(at))
				color = Board.DIM
			else:
				lines = _of_sector(c, at)
		"site":
			var s: Dictionary = Galaxy.net.sites[about.id]
			title = s.name if s.rest else "%s gate" % s.name
			lines.append("A stop on the Lattice" if s.rest else "A gate on the Lattice")
			if int(s.holder) >= 0:
				lines.append("%s   [url=planet:%d]%s[/url]" % [_dim("Held by"), s.holder, plain(Galaxy.bodies[s.holder].name)])
			lines.append(_off(s.pos))
	_card.visible = title != ""
	_rule.visible = _card.visible
	_name.text = title
	_name.add_theme_color_override("font_color", color)
	_to_map.visible = on_map()
	_hail.visible = hailable()
	var out := "\n".join(lines.filter(func(l): return l != ""))
	if out != _about.text:
		_about.text = out


## A sector they've discovered: whose it is, who lives there, and its planets.
func _of_sector(c: Vector2i, at: Vector3) -> Array:
	var lines: Array = []
	var holder: int = Galaxy.mine.area(Vector2(at.x, at.z) / Galaxy.WIDTH).get("holder", -1)
	lines.append("Nobody's space" if holder == -1 else "Held by %s" % plain(Galaxy.faction_name(holder)))
	var mostly: int = Galaxy.people(c).culture
	var mixed := Galaxy.people_words(c)
	if mostly >= 0:
		lines.append("%s space" % Galaxy.culture_name(mostly))
	elif mixed != "":
		lines.append("Border space")
	if mixed != "":
		lines.append(_dim(mixed))
	for b in Galaxy.sectors[c].bodies:
		if b.kind == "planet":
			lines.append("[url=planet:%d]%s[/url]" % [b.id, plain(b.name)])
	lines.append(_off(at))
	return lines


## Somebody: what they are and whose, and while they're in earshot what they're flying, where to, with what, and where they are.
func _of_ship(c: Dictionary, facts: Dictionary) -> Array:
	var lines: Array = [plain(Fleets.role(c))]
	if not c.pirate:
		lines.append("Of %s" % _to(facts, "speaker.faction") if facts.has("speaker.faction") else "Of no faction")
	var m := board.member(about.id)
	if m.is_empty():
		lines.append("Out of earshot")
		return lines
	var ship: String = "A %s" % (Hulls.SHIPS[m.cls].name as String).to_lower() if m.cls >= 0 else ""
	if c.ships > 1:
		ship = "%s of %d ships" % ["One" if ship == "" else ship + ", one", c.ships]
	if ship != "":
		lines.append(ship)
	if c.good != "":
		lines.append("Carrying %s" % String(c.good).replace("_", " "))
	if m.port >= 0:
		lines.append("In port at [url=planet:%d]%s[/url]" % [m.port, plain(Galaxy.bodies[m.port].name)])
	else:
		if facts.has("speaker.bound"):
			lines.append("Bound for %s" % _to(facts, "speaker.bound"))
		var far: String = away.call(m.far * Galaxy.WIDTH) if away.is_valid() else ""
		lines.append("%s%s" % ["In a fight" if m.battle >= 0 else "Under way", "" if far == "" else ", %s off" % far])
	if facts.get("speaker.foe", false) or facts.get("speaker.friend", false):
		lines.append("[color=#%s]%s[/color]" % [(HOSTILE if facts.get("speaker.foe", false) else Board.YOU).to_html(false),
			"HOSTILE" if facts.get("speaker.foe", false) else "FRIENDLY"])
	return lines


## How far off somewhere is, or "" where nothing says how far that is.
func _off(at: Vector3) -> String:
	if not away.is_valid() or not board._ctx.has("at"):
		return ""
	return "%s off" % away.call(((board._ctx.at as Vector3) - at).length())


func _dim(text: String) -> String:
	return "[color=#%s]%s[/color]" % [Board.DIM.to_html(false), plain(text)]


## A fact's words, as a link if it's something to point at.
func _to(facts: Dictionary, name: String) -> String:
	var to := board.link(name, facts)
	return plain(facts[name]) if to == "" else "[url=%s]%s[/url]" % [to, plain(facts[name])]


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
