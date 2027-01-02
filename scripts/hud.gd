extends Control
## Screen overlay. Main fills in the fields each frame; everything is drawn in _draw. The instruments at the edges of the screen are in the
## cockpit's frame (Cockpit, CKP-1), which asks where they are (places) and draws what they're housed in.

const CYAN := Color(0.5, 0.85, 1.0)
const DIM := Color(0.5, 0.65, 0.8, 0.7)
const PANEL := Color(0.02, 0.05, 0.1, 0.6)
const WARN := Color(1.0, 0.35, 0.25)
const WARN_AMBER := Color(1.0, 0.6, 0.2)
const ASTERN := Color(0.8, 0.6, 1.0)

var show_flight := true      # pitch gauge
var left_lines: Array = []   # [text, color, size]
var right_lines: Array = []
var center_msg := ""
var news := ""               # how a job has gone, over that
var offer := ""              # what a key would do here and now, over the status bars
var housed := false          # the cockpit's frame is in sight, round the instruments: it has their glass and their names, so they've no panels of their own
var reticle := Vector2(-1, -1)
var heading := Vector2(-1, -1)
var crosshair := false       # at the turret, or looking around: fixed centre crosshair
var markers: Array = []      # {pos, text, color, arrow, bar (optional 0..1)}
var pitch_frac := 0.0        # ship pitch / max pitch
var speed_frac := -1.0       # speed / top speed; hidden when negative
var set_frac := -1.0         # the speed the ship is holding, which a turn takes some of; no outline when negative
var astern := false
var bars: Array = []         # {label, frac, color, text}
var warning := ""            # blinking alert, e.g. an incoming missile
var ask: Dictionary = {}     # someone on the channel is waiting on the player (Board.wants): {who, color, text, asks, left}
var radar: Dictionary = {}   # {range: text, nose: the way the ship's heading (up, unless the gunner's looking another way), blips: [{p: Vector2 in -1..1 (up = heading), color, target,
                             # kind ("planet", "dock", "large", "small", "missile"), r (a planet's, on the same scale), nose (a large ship's way)}]}
var target: Dictionary = {}  # {name, cls, stance, color, dist, speed, closing, hp}
var hover: Dictionary = {}   # the ship under the reticle: {at (the reticle), pos, half, color, name, text}
var target_box: Dictionary = {}  # {pos, half, color}: box round the target in the view

var compass: Dictionary = {}  # {dir: which way the ship is heading, in degrees round from north, goal: which way the job goes, or NAN, hailed: and a ship they've answered}

var nav: Dictionary = {}      # {sector, route: {ahead, more, passed, frac}, on_link, lanes}

var _labels: Array = []       # Rect2s of the marker labels drawn so far

const RADAR_R := 100.0
const NAV_W := 330.0
const ROUTE_ROW := 30.0
const ROUTE_STOPS := 5        # stops ahead shown on the route line
const TARGET_W := 250.0
const COMPASS_W := 300.0
const EDGE := 25.0            # from the edge of the screen to an instrument's glass: what the cockpit houses it in is between
const HEAD := 18.0            # the row at the top of a section's glass where the cockpit writes its name
const CHARACTER_W := 440.0    # the most the top left is across
const SHIP_W := 480.0         # the ship's bars,
const SHIP_ROWS := 4          # and room for so many whether or not there are
const COMPASS_SPAN := 150.0   # degrees across it


func _draw() -> void:
	var font := ThemeDB.fallback_font
	_character(font)
	if not right_lines.is_empty():
		_panel(font, Vector2(size.x - 16, 16), right_lines, true)

	_labels.clear()
	for m in markers:
		_marker(font, m)
	if not target_box.is_empty():
		_box(target_box.pos, target_box.half, target_box.color)
	if not radar.is_empty():
		_radar(font)
	if not target.is_empty():
		_target_panel(font)
	if not compass.is_empty():
		_compass(font)
	if not nav.is_empty():
		_nav(font)
		if not (nav.lanes as Dictionary).is_empty():
			_lanes(font, nav.lanes)
	if heading.x >= 0.0:
		draw_circle(heading, 3.0, Color(1, 1, 1, 0.6))
	if reticle.x >= 0.0:
		draw_arc(reticle, 16.0, 0.0, TAU, 40, CYAN, 1.5)
		for a in 4:
			var d := Vector2.RIGHT.rotated(a * PI * 0.5)
			draw_line(reticle + d * 10.0, reticle + d * 22.0, CYAN, 1.5)
	if not hover.is_empty():
		_hover(font)
	if crosshair:
		var c := size * 0.5
		for a in 4:
			var d := Vector2.RIGHT.rotated(a * PI * 0.5)
			draw_line(c + d * 6.0, c + d * 18.0, CYAN, 2.0)
		draw_circle(c, 1.5, CYAN)
	if show_flight:
		_pitch_gauge(font)
	if speed_frac >= 0.0:
		_speed_meter(font)
	_bars(font)

	var down := 0.0   # what's said over the view goes under whoever's asking, when someone is
	if not ask.is_empty():
		down = maxf(0.0, _asked(font) + 10.0 - (size.y * 0.2 - 26.0))
	if warning != "" and fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.4:
		draw_string(font, Vector2(0, size.y * 0.2 + down), warning, HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, WARN)
	if news != "":
		var wide := font.get_string_size(news, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 36.0
		draw_rect(Rect2((size.x - wide) * 0.5, size.y * 0.235 - 23.0 + down, wide, 34.0), Color(0.02, 0.05, 0.1, 0.8))
		draw_string(font, Vector2(0, size.y * 0.235 + down), news, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color.WHITE)
	if center_msg != "":
		draw_string(font, Vector2(0, size.y * 0.3 + down), center_msg, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color(1.0, 0.75, 0.4))
	if offer != "":
		draw_string(font, Vector2(0, _ship_rect().position.y - 34.0), offer, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color.WHITE)


## Where the instruments are that the cockpit's frame goes round (CKP-1), by name: the glass of each. Those that aren't showing aren't here.
## `dial` is the radar's own round glass, as [its middle, how far out it goes].
func places() -> Dictionary:
	var font := ThemeDB.fallback_font
	var out := {"ship": _ship_rect()}
	if not left_lines.is_empty():
		out.character = _character_rect(font)
	if not nav.is_empty():
		out.scope = _nav_rect()
	elif not radar.is_empty():
		var c := _radar_center()
		out.scope = Rect2(c - Vector2.ONE * (RADAR_R + 6.0), Vector2(2.0, 2.0) * (RADAR_R + 6.0) + Vector2(0.0, 26.0))
		out.dial = [c, RADAR_R + 6.0]
	if not compass.is_empty():
		out.compass = _compass_rect()
	if speed_frac >= 0.0:
		out.speed = _speed_rect().grow(6.0)
	if show_flight:
		out.pitch = _pitch_rect()
	return out


## The top left: where the player is, in what, and what's come up. Its glass is no narrower than it need ever be, so it doesn't twitch.
func _character_rect(font: Font) -> Rect2:
	var w := 0.0
	var h := 14.0 + (HEAD if housed else 0.0)
	for l in left_lines:
		var fs: int = l[2] if l.size() > 2 else 16
		w = maxf(w, font.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		h += fs + 8 + _more(font, l[0], fs)
	return Rect2(Vector2(EDGE, EDGE), Vector2(clampf(ceilf((w + 24.0) / 20.0) * 20.0, 300.0, CHARACTER_W), h))


## How much taller a line of the top left is for going over to another row, or more.
func _more(font: Font, text: String, fs: int) -> float:
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, CHARACTER_W - 24.0, fs).y - font.get_height(fs)


func _character(font: Font) -> void:
	if left_lines.is_empty():
		return
	var r := _character_rect(font)
	if not housed:
		draw_rect(r, PANEL)
		draw_rect(r, Color(CYAN, 0.35), false, 1.0)
	var y := r.position.y + 8.0 + (HEAD if housed else 0.0)
	for l in left_lines:
		var fs: int = l[2] if l.size() > 2 else 16
		y += fs + 4
		draw_multiline_string(font, Vector2(r.position.x + 12.0, y), l[0], HORIZONTAL_ALIGNMENT_LEFT, CHARACTER_W - 24.0, fs, -1, l[1])
		y += 4 + _more(font, l[0], fs)


func _marker(font: Font, m: Dictionary) -> void:
	var p: Vector2 = m.pos
	var c: Color = m.color
	if m.arrow:
		var dir := (p - size * 0.5).normalized()
		var k := 1.7 if m.get("goal", false) else 1.0
		draw_colored_polygon(PackedVector2Array([p, p - dir * 14 * k + dir.orthogonal() * 7 * k, p - dir * 14 * k - dir.orthogonal() * 7 * k]), c)
		if m.text != "":
			draw_string(font, _free_spot(p - dir * 22 * k + Vector2(-80, 4), 160.0), m.text, HORIZONTAL_ALIGNMENT_CENTER, 160, 16 if k > 1.0 else 12, c)
		if m.has("bar"):
			_health(p - dir * 30, m.bar, c)
		return
	if m.get("goal", false):   # where the job goes stands out from everything else
		for r in [15.0, 10.0]:
			draw_polyline(_kite(p, r), Color(0, 0, 0, 0.55), 5.0)
		draw_polyline(_kite(p, 15.0), c, 2.5)
		draw_colored_polygon(_kite(p, 8.0).slice(0, 4), c)
		var w := font.get_string_size(m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var at := _free_spot(p + Vector2(24, 6), w)
		draw_rect(Rect2(at + Vector2(-5, -17), Vector2(w + 10, 23)), Color(0.02, 0.05, 0.1, 0.75))
		draw_string(font, at, m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, c)
		return
	match m.get("sign", ""):
		"planet":
			draw_arc(p, 6.0, 0.0, TAU, 24, c, 1.5)
			draw_line(p + Vector2(-10, 3), p + Vector2(10, -3), c, 1.5)
		"moon":
			draw_arc(p, 3.0, 0.0, TAU, 16, c, 1.2)
		"gate":
			draw_rect(Rect2(p - Vector2(8, 5), Vector2(16, 10)), c, false, 1.5)
		"station":
			draw_line(p + Vector2(-6, 0), p + Vector2(6, 0), c, 1.5)
			draw_line(p + Vector2(0, -6), p + Vector2(0, 6), c, 1.5)
			draw_arc(p, 3.0, 0.0, TAU, 12, c, 1.5)
		_:
			draw_polyline(_kite(p, 7.0), c, 1.5)
	if m.text == "":
		return
	draw_string(font, _free_spot(p + Vector2(11, 4), font.get_string_size(m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x), m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, c)
	if m.has("bar"):
		_health(p, m.bar, c)


static func _kite(p: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)])


func _health(p: Vector2, share: float, c: Color) -> void:
	var r := Rect2(p + Vector2(-20, 11), Vector2(40, 4))
	draw_rect(r, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(share, 0.0, 1.0), r.size.y)), c)


## The name of the ship under the reticle, beside it, and a faint box round the ship.
func _hover(font: Font) -> void:
	if target_box.is_empty() or target_box.pos != hover.pos:
		_box(hover.pos, hover.half, Color(hover.color, 0.5))
	var p: Vector2 = (hover.at as Vector2) + Vector2(maxf(34.0, (hover.half as float) + 16.0), -34.0)
	var w := maxf(font.get_string_size(hover.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, font.get_string_size(hover.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	draw_rect(Rect2(p - Vector2(8.0, 19.0), Vector2(w + 16.0, 43.0)), PANEL)
	draw_string(font, p, hover.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, hover.color)
	draw_string(font, p + Vector2(0.0, 17.0), hover.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)


## Moves a label (baseline at p, w wide) down until it's clear of those already drawn.
func _free_spot(p: Vector2, w: float) -> Vector2:
	var r := Rect2(p - Vector2(0, 11), Vector2(w, 14))
	for k in 6:
		if not _labels.any(func(o): return o.intersects(r)):
			break
		r.position.y += 14.0
	_labels.append(r)
	return r.position + Vector2(0, 11)


func _panel(font: Font, anchor: Vector2, lines: Array, right_align: bool) -> void:
	var w := 0.0
	for l in lines:
		w = maxf(w, font.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[2] if l.size() > 2 else 16).x)
	w += 24.0
	var h := 14.0
	for l in lines:
		h += (l[2] if l.size() > 2 else 16) + 8
	var origin := anchor - Vector2(w, 0) if right_align else anchor
	draw_rect(Rect2(origin, Vector2(w, h)), PANEL)
	draw_rect(Rect2(origin, Vector2(w, h)), Color(CYAN, 0.35), false, 1.0)
	var y := origin.y + 8
	for l in lines:
		var fs: int = l[2] if l.size() > 2 else 16
		y += fs + 4
		draw_string(font, Vector2(origin.x + 12, y), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, l[1])
		y += 4


## Someone's waiting on the player for an answer: who, what they said, and what can be said back, over the view where a warning
## would be, since the channel's monitor is down in a corner. It's no warning: it's steady, and in the channel's own colours.
## Gives back how far down the view it comes.
func _asked(font: Font) -> float:
	var wide := minf(size.x - 2.0 * (CHARACTER_W + 60.0), 760.0)
	if not target.is_empty():   # clear of its panel: whoever's hailed is the target
		wide = minf(wide, 2.0 * (_target_left() - 12.0 - 18.0 - size.x * 0.5))
	var said: String = ask.text
	var high := font.get_multiline_string_size(said, HORIZONTAL_ALIGNMENT_CENTER, wide, 19).y + 18.0
	var rows: Array = []
	for i in (ask.asks as Array).size():
		rows.append("%d   %s" % [i + 1, ask.asks[i]])
	var answers := "        ".join(rows)
	if font.get_string_size(answers, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > wide:
		answers = "\n".join(rows)
	var under := font.get_multiline_string_size(answers, HORIZONTAL_ALIGNMENT_CENTER, wide, 15).y
	var box := Rect2((size.x - wide) * 0.5 - 18.0, size.y * 0.1, wide + 36.0, high + under + 30.0)
	draw_rect(box, Color(0.02, 0.05, 0.1, 0.78))
	draw_rect(box, Color(CYAN, 0.35), false, 1.0)
	draw_rect(Rect2(box.position.x, box.end.y - 2.0, box.size.x * clampf(ask.left, 0.0, 1.0), 2.0), Color(0.55, 1.0, 0.65, 0.7))   # how long they'll wait
	var x := box.position.x + 18.0
	var y := box.position.y + 10.0
	draw_string(font, Vector2(x, y + font.get_ascent(12)), ask.who, HORIZONTAL_ALIGNMENT_CENTER, wide, 12, ask.color)
	draw_multiline_string(font, Vector2(x, y + 18.0 + font.get_ascent(19)), said, HORIZONTAL_ALIGNMENT_CENTER, wide, 19, -1, Color(0.86, 0.92, 1.0))
	draw_multiline_string(font, Vector2(x, y + high + 8.0 + font.get_ascent(15)), answers, HORIZONTAL_ALIGNMENT_CENTER, wide, 15, -1, Color(0.55, 1.0, 0.65))
	return box.end.y


## Where the speed and the pitch are: one over the other up the left of the frame, between the character's section and the channel's.
func _left_mid() -> Vector2:
	return Vector2(35.0, size.y * 0.5 - 42.0)


## Vertical gauge of ship pitch; the ends turn amber as the climb/dive limit gets close.
func _pitch_rect() -> Rect2:
	return Rect2(Vector2(_left_mid().x - 15.0, _left_mid().y + 42.0), Vector2(30.0, 168.0))   # under the speed


func _pitch_gauge(font: Font) -> void:
	var x := _pitch_rect().end.x - 9.0
	var cy := _pitch_rect().get_center().y
	var h := _pitch_rect().size.y * 0.5 - 12.0
	draw_line(Vector2(x, cy - h), Vector2(x, cy + h), DIM, 2.0)
	for k in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var y: float = cy - k * h
		draw_line(Vector2(x - 5, y), Vector2(x + 5, y), DIM, 1.0)
	var near_limit := absf(pitch_frac) > 0.8
	var c := Color(1.0, 0.65, 0.3) if near_limit else CYAN
	var py := cy - clampf(pitch_frac, -1.0, 1.0) * h
	draw_colored_polygon(PackedVector2Array([Vector2(x - 7, py), Vector2(x - 15, py - 5), Vector2(x - 15, py + 5)]), c)
	draw_string(font, Vector2(0.0, _pitch_rect().position.y - 10.0), "PITCH", HORIZONTAL_ALIGNMENT_CENTER, _left_mid().x * 2.0, 11, DIM)


## Speed as a share of top speed, filling from the bottom. What a turn is costing just now is hatched in
## amber above it, up to the speed the ship goes back to.
func _speed_rect() -> Rect2:
	return Rect2(Vector2(_left_mid().x - 7.0, _left_mid().y - 196.0), Vector2(14.0, 160.0))   # over the pitch


func _speed_meter(font: Font) -> void:
	var r := _speed_rect()
	draw_rect(r, Color(0, 0, 0, 0.45))
	var f := clampf(speed_frac, 0.0, 1.0)
	var fill := Rect2(Vector2(r.position.x, r.end.y - r.size.y * f), Vector2(r.size.x, r.size.y * f))
	draw_rect(fill, ASTERN if astern else CYAN.lerp(Color(1.0, 0.85, 0.5), f))
	var held := clampf(set_frac, 0.0, 1.0)
	if held - f > 0.01:
		var lost := Rect2(Vector2(r.position.x, r.end.y - r.size.y * held), Vector2(r.size.x, r.size.y * (held - f)))
		draw_rect(lost, Color(WARN_AMBER, 0.25))
		draw_rect(lost, WARN_AMBER, false, 1.5)
	draw_rect(r, DIM, false, 1.0)
	draw_string(font, Vector2(0.0, r.position.y - 16.0), "SPEED", HORIZONTAL_ALIGNMENT_CENTER, _left_mid().x * 2.0, 11, DIM)
	draw_string(font, Vector2(0.0, r.end.y + 24.0), "%s%d%%" % ["-" if astern and f > 0.005 else "", roundi(maxf(f, speed_frac) * 100.0)], HORIZONTAL_ALIGNMENT_CENTER, _left_mid().x * 2.0, 12, CYAN)   # over its top speed, in a slipstream (EVT-8)


## The ship's section, in the middle of the dash: it's as tall with one bar as with four, so the dash keeps its shape.
func _ship_rect() -> Rect2:
	var h := HEAD + 10.0 + 20.0 * maxi(SHIP_ROWS, bars.size())
	return Rect2(Vector2((size.x - SHIP_W) * 0.5, size.y - EDGE - h), Vector2(SHIP_W, h))


## The ship's bars, one under another from the top of its section.
func _bars(font: Font) -> void:
	var at := _ship_rect()
	var w := 220.0
	var y := at.position.y + HEAD + 8.0
	for b in bars:
		var r := Rect2(Vector2(at.position.x + 134.0, y), Vector2(w, 8.0))
		draw_rect(r, Color(0, 0, 0, 0.5))
		draw_rect(Rect2(r.position, Vector2(w * clampf(b.frac, 0.0, 1.0), r.size.y)), b.color)
		draw_rect(r, Color(b.color, 0.5), false, 1.0)
		draw_string(font, Vector2(at.position.x + 10.0, y + 8), b.label, HORIZONTAL_ALIGNMENT_RIGHT, 114, 12, b.color)
		draw_string(font, Vector2(r.end.x + 10, y + 8), b.get("text", ""), HORIZONTAL_ALIGNMENT_LEFT, at.end.x - r.end.x - 16.0, 12, b.color)
		y += 20.0


## Corner brackets round a point.
func _box(c: Vector2, h: float, col: Color) -> void:
	var k := minf(h * 0.45, 12.0)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := c + Vector2(sx, sy) * h
			draw_line(corner, corner - Vector2(sx * k, 0), col, 2.0)
			draw_line(corner, corner - Vector2(0, sy * k), col, 2.0)


func _compass_rect() -> Rect2:
	return Rect2(Vector2((size.x - COMPASS_W) * 0.5, 11.0), Vector2(COMPASS_W, 36.0))


## A strip of the way round the horizon, the ship's own heading in the middle, and where the job goes, at the end nearer to it
## if that's off the strip. It's in the middle of the frame across the top, in both worlds.
func _compass(font: Font) -> void:
	var mid := _compass_rect().position + Vector2(COMPASS_W * 0.5, 16.0)
	if not housed:
		draw_rect(_compass_rect(), PANEL)
	var per := COMPASS_W / COMPASS_SPAN
	for a in range(0, 360, 15):
		var x := wrapf(a - (compass.dir as float), -180.0, 180.0) * per
		if absf(x) > COMPASS_W * 0.5 - 10.0:
			continue
		var fade := 1.0 - 0.6 * absf(x) / (COMPASS_W * 0.5)
		if a % 45 == 0:
			var name: String = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][a / 45]
			draw_string(font, mid + Vector2(x - 20.0, 5.0), name, HORIZONTAL_ALIGNMENT_CENTER, 40.0, 16 if a % 90 == 0 else 12, Color(1.0, 1.0, 1.0, fade))
		else:
			draw_line(mid + Vector2(x, -4.0), mid + Vector2(x, 3.0), Color(DIM, fade * 0.8), 1.0)
	draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -9), mid + Vector2(-5, -16), mid + Vector2(5, -16)]), CYAN)
	draw_string(font, mid + Vector2(-30.0, 17.0), "%03d" % (roundi(compass.dir) % 360), HORIZONTAL_ALIGNMENT_CENTER, 60.0, 11, CYAN)
	if not is_nan(compass.goal):
		var x := clampf(wrapf((compass.goal as float) - (compass.dir as float), -180.0, 180.0) * per, -COMPASS_W * 0.5 + 6.0, COMPASS_W * 0.5 - 6.0)
		draw_colored_polygon(_kite(mid + Vector2(x, 13.0), 5.0).slice(0, 4), Color(1.0, 0.85, 0.4))
	if not is_nan(compass.hailed):
		var x := clampf(wrapf((compass.hailed as float) - (compass.dir as float), -180.0, 180.0) * per, -COMPASS_W * 0.5 + 6.0, COMPASS_W * 0.5 - 6.0)
		draw_arc(mid + Vector2(x, 13.0), 4.0, 0.0, TAU, 16, Color(1.0, 0.6, 0.25), 2.0)


func _radar_center() -> Vector2:
	return Vector2(size.x - EDGE - RADAR_R - 6.0, EDGE + RADAR_R + 6.0)


## Top-down view of sensor range; the ship sits in the middle, heading up. From the gunner's seat up is where the turret faces, and the ship's mark
## turns to where it's heading.
func _radar(font: Font) -> void:
	var c := _radar_center()
	if not housed:
		draw_circle(c, RADAR_R + 6.0, PANEL)
		draw_arc(c, RADAR_R + 6.0, 0.0, TAU, 64, Color(CYAN, 0.35), 1.0)
	draw_arc(c, RADAR_R * 0.5, 0.0, TAU, 48, Color(DIM, 0.3), 1.0)
	draw_line(c + Vector2(0, -RADAR_R), c + Vector2(0, RADAR_R), Color(DIM, 0.2), 1.0)
	draw_line(c + Vector2(-RADAR_R, 0), c + Vector2(RADAR_R, 0), Color(DIM, 0.2), 1.0)
	for b in radar.blips:
		var p: Vector2 = b.p
		if b.kind == "planet":
			_radar_planet(c, p, maxf(b.r, 0.05), b.color)
			continue
		if p.length() > 1.0:
			p = p.normalized()
		var bp := c + p * RADAR_R
		var col: Color = b.color
		match b.kind:
			"dock":
				draw_rect(Rect2(bp - Vector2(2, 2), Vector2(4, 4)), Color(col, 0.7), false, 1.0)
			"large":   # a bar, along the way it's facing
				var nose: Vector2 = b.nose.normalized() * 3.5 if b.nose.length() > 0.05 else Vector2(0.0, 3.5)
				draw_line(bp - nose, bp + nose, col, 2.5, true)
			"small":
				draw_circle(bp, 1.5, col, true, -1.0, true)
			"missile":
				var on := 2.0 if fmod(Time.get_ticks_msec() / 1000.0, 0.4) < 0.2 else 1.0
				draw_circle(bp, on, col)
		if b.get("ring", false):   # something found under way (EVT-1)
			draw_arc(bp, 5.0 + 1.5 * sin(Time.get_ticks_msec() / 260.0), 0.0, TAU, 20, Color(col, 0.8), 1.0, true)
		if b.target:
			_box(bp, 6.0, col)
	var turned: float = (radar.get("nose", Vector2.UP) as Vector2).angle() + PI * 0.5
	draw_colored_polygon(PackedVector2Array([Vector2(0, -7), Vector2(5, 5), Vector2(-5, 5)].map(func(v: Vector2): return c + v.rotated(turned))), CYAN)
	draw_string(font, c + Vector2(-RADAR_R, RADAR_R + 24.0), "RADAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	draw_string(font, c + Vector2(-RADAR_R, RADAR_R + 24.0), radar.range, HORIZONTAL_ALIGNMENT_RIGHT, RADAR_R * 2.0, 11, DIM)


## A planet or a moon, as big as it is, as much of it as is in range.
func _radar_planet(c: Vector2, p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 33:
		var at := p + Vector2.RIGHT.rotated(k * TAU / 32.0) * r
		pts.append(c + at.limit_length(1.0) * RADAR_R)
	if not Geometry2D.triangulate_polygon(pts.slice(0, 32)).is_empty():
		draw_colored_polygon(pts.slice(0, 32), Color(col, 0.13))
	draw_polyline(pts, Color(col, 0.45), 1.0, true)


func _target_left() -> float:
	return _radar_center().x - RADAR_R - 44.0 - TARGET_W


## Target info, beside the radar: on the glass, under the frame across the top.
func _target_panel(font: Font) -> void:
	var col: Color = target.color
	var x := _target_left()
	var top := 68.0 if housed else 18.0
	var about: Array = target.get("about", [])
	var ship := target.has("hp")   # or else it's a place, whose lines are [what, the answer]
	var r := Rect2(Vector2(x, top), Vector2(TARGET_W, (150.0 if ship else 96.0) + (about.size() * 16.0 + 8.0 if about.size() > 0 else 0.0)))
	draw_rect(r, PANEL)
	draw_rect(r, Color(col, 0.45), false, 1.0)
	var lx := x + 12.0
	draw_string(font, Vector2(lx, top + 18.0), "TARGET", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	draw_string(font, Vector2(lx, top + 18.0), target.stance, HORIZONTAL_ALIGNMENT_RIGHT, TARGET_W - 24.0, 11, col)
	draw_string(font, Vector2(lx, top + 42.0), target.name, HORIZONTAL_ALIGNMENT_LEFT, TARGET_W - 24.0, 17, Color.WHITE)
	draw_string(font, Vector2(lx, top + 62.0), target.cls, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
	var rows := [["RANGE", target.dist]]
	if ship:
		rows += [["SPEED", target.speed], ["CLOSING", target.closing]]
	var y := top + 84.0
	for row in rows:
		draw_string(font, Vector2(lx, y), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)
		draw_string(font, Vector2(lx, y), row[1], HORIZONTAL_ALIGNMENT_RIGHT, TARGET_W - 24.0, 13, Color(0.85, 0.9, 1.0))
		y += 17.0
	if not ship:
		y += 6.0
		for line in about:
			draw_string(font, Vector2(lx, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)
			draw_string(font, Vector2(lx + 74.0, y), line[1], HORIZONTAL_ALIGNMENT_RIGHT, TARGET_W - 98.0, 13, Color(0.8, 0.88, 0.96))
			y += 16.0
		return
	var bar := Rect2(Vector2(lx + 50.0, y - 3.0), Vector2(TARGET_W - 74.0, 6.0))
	draw_string(font, Vector2(lx, y + 3.0), "HULL", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)
	draw_rect(bar, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(target.hp, 0.0, 1.0), bar.size.y)), col)
	y += 24.0
	for line in about:
		draw_string(font, Vector2(lx, y), line, HORIZONTAL_ALIGNMENT_LEFT, TARGET_W - 24.0, 13, Color(0.8, 0.88, 0.96))
		y += 16.0


static func _event_color(kind: String) -> Color:
	match kind:
		"off", "end":
			return GateBuilder.OFF_TINT
		"jct", "jct_end":
			return GateBuilder.JCT_TINT
	return Color(0.85, 0.85, 0.8)


## Lattice navigation, top right: the road you're on as a subway line, the next stops at the
## top and the ship between the last stop passed and the next one.
func _nav_rect() -> Rect2:
	var route: Dictionary = nav.route
	var rows: int = (route.ahead as Array).size() + 1 + (1 if route.more > 0 else 0)
	return Rect2(size.x - EDGE - NAV_W, EDGE, NAV_W, maxf(238.0, 44.0 + rows * ROUTE_ROW + 26.0 + (20.0 if nav.on_link != "" else 0.0)))   # no shorter than the radar, which is there off the road


func _nav(font: Font) -> void:
	var route: Dictionary = nav.route
	var ahead: Array = route.ahead
	var rows := ahead.size() + 1 + (1 if route.more > 0 else 0)
	var x := _nav_rect().position.x
	var y := EDGE
	if not housed:
		draw_rect(_nav_rect(), PANEL)
		draw_rect(_nav_rect(), Color(CYAN, 0.35), false, 1.0)
	draw_string(font, Vector2(x + 12, y + 20), "NAVIGATION", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 0.9, 1.0))
	draw_string(font, Vector2(x + 12, y + 20), "SECTOR  %s" % nav.sector, HORIZONTAL_ALIGNMENT_RIGHT, NAV_W - 24, 15, Color.WHITE)
	var lx := x + 26.0
	var top := y + 48.0
	# Rows from the top: "+N more", the stops ahead (farthest first), then the last stop passed.
	var row_y := func(i: int) -> float:
		return top + i * ROUTE_ROW + ROUTE_ROW * 0.5
	var r0 := 1 if route.more > 0 else 0
	var you_row := r0 + ahead.size()   # the passed stop's row
	var line_top: float = row_y.call(0)
	var line_bot: float = row_y.call(you_row) if not route.passed.is_empty() else row_y.call(you_row) - ROUTE_ROW * 0.5
	draw_line(Vector2(lx, line_top), Vector2(lx, line_bot), Color(CYAN, 0.8), 3.0)
	if route.more > 0:
		for k in 3:
			draw_circle(Vector2(lx, row_y.call(0) - 6.0 + k * 6.0), 1.5, CYAN)
		draw_string(font, Vector2(lx + 18, row_y.call(0) + 5), "+%d more" % route.more, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)
	for i in ahead.size():
		var e: Dictionary = ahead[ahead.size() - 1 - i]
		_stop(font, Vector2(lx, row_y.call(r0 + i)), e, false, x)
	if not route.passed.is_empty():
		_stop(font, Vector2(lx, row_y.call(you_row)), route.passed, true, x)
	if ahead.is_empty():
		draw_string(font, Vector2(lx + 18, row_y.call(r0) + 5), "end of the line", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, DIM)
	# The ship, between the last stop passed and the next.
	var from_y: float = row_y.call(you_row) if not route.passed.is_empty() else row_y.call(you_row) + ROUTE_ROW * 0.4
	var to_y: float = row_y.call(you_row - 1) if not ahead.is_empty() else from_y - ROUTE_ROW
	var sy := lerpf(from_y, to_y, clampf(route.frac, 0.1, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(lx, sy - 8), Vector2(lx + 6, sy + 5), Vector2(lx - 6, sy + 5)]), Color.WHITE)
	var ly := top + rows * ROUTE_ROW + 18.0
	if nav.on_link != "":
		draw_string(font, Vector2(x + 12, ly), nav.on_link, HORIZONTAL_ALIGNMENT_LEFT, NAV_W - 24, 13, GateBuilder.ON_TINT)


## One stop on the route line: a glyph for its kind, its name, and the distance to it.
func _stop(font: Font, p: Vector2, e: Dictionary, passed: bool, panel_x: float) -> void:
	var col := _event_color(e.kind)
	if passed:
		col = Color(col, 0.45)
	match e.kind:
		"end":
			draw_line(p + Vector2(-8, 0), p + Vector2(8, 0), col, 4.0)
		"jct_end":
			draw_line(p, p + Vector2(-9, -8), col, 3.0)
			draw_line(p, p + Vector2(9, -8), col, 3.0)
			_diamond(p, col)
		"jct":
			draw_line(p, p + Vector2(11, -7), col, 3.0)
			_diamond(p, col)
		_:
			# A branch off to the right, the side you leave from.
			draw_line(p, p + Vector2(10, -7), col, 3.0)
			draw_circle(p, 5.0, col)
	var name: String = e.text
	var x := p.x + 18.0
	match e.kind:
		"off":
			name = "Exit  " + name.trim_prefix("EXIT ")
		"jct":
			# A highway's number on a plate, so it doesn't read as one more exit.
			var to := name.trim_prefix("JUNCTION  ")
			var s := RoadNet.short_sign(to)
			x = _plate(font, Vector2(x, p.y), s[0], col)
			name = "%s > %s" % [s[1], to.get_slice(" > ", 1)]
		"jct_end":
			# Both gates lead to the same road, one each way.
			x = _plate(font, Vector2(x, p.y), RoadNet.short_sign(e.left)[0], col)
			name = "< %s  |  %s >" % [RoadNet.short_sign(e.left)[1], RoadNet.short_sign(e.right)[1]]
		"end":
			name = name.replace("END  -  EXIT", "END  -")
	var dist := absf(e.dist)
	var dtxt := ("%.1f km" % (dist / 1000.0) if dist >= 1000.0 else "%d m" % int(dist)) + (" back" if passed else "")
	draw_string(font, Vector2(x, p.y + 5), name, HORIZONTAL_ALIGNMENT_LEFT, NAV_W - 112 - (x - p.x), 13, col)
	draw_string(font, Vector2(panel_x + 12, p.y + 5), dtxt, HORIZONTAL_ALIGNMENT_RIGHT, NAV_W - 24, 13,
		Color(0.85, 0.9, 1.0, 0.45 if passed else 1.0))


func _diamond(p: Vector2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(7, 0), p + Vector2(0, 7), p + Vector2(-7, 0)]), Color(col, 1.0))


## A highway's name on a plate, centred on p's height. Returns where the text after it goes.
func _plate(font: Font, p: Vector2, text: String, col: Color) -> float:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_rect(Rect2(p + Vector2(0, -9), Vector2(w + 10.0, 18.0)), Color(col.darkened(0.55), 0.9 * col.a))
	draw_rect(Rect2(p + Vector2(0, -9), Vector2(w + 10.0, 18.0)), col, false, 1.0)
	draw_string(font, p + Vector2(5, 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, col.a))
	return p.x + w + 17.0


## Lane guidance for the next fork, top centre, under the frame: one box per lane, the ship's lane outlined.
func _lanes(font: Font, g: Dictionary) -> void:
	var col := _event_color(g.kind)
	var bw := 46.0
	var bh := 50.0
	var lanes: Array = g.lanes
	var total := bw * lanes.size() + 6.0 * (lanes.size() - 1)
	var x0 := size.x * 0.5 - total * 0.5
	var y0 := 74.0 if housed else 18.0
	var text: String = g.text
	if g.kind == "jct_end":
		text = "JUNCTION   <  %s        %s  >" % [g.left, g.right]
	var pw := maxf(total, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 24.0
	draw_rect(Rect2(size.x * 0.5 - pw * 0.5, y0 - 8, pw, bh + 50), PANEL)
	for i in lanes.size():
		var r := Rect2(x0 + i * (bw + 6.0), y0, bw, bh)
		var what: String = lanes[i]
		var lit := what != ""
		var c := col if lit else Color(DIM, 0.8)
		draw_rect(r, Color(c, 0.15))
		var mid := r.get_center()
		var base := Vector2(mid.x, r.end.y - 8)
		var tip := Vector2(mid.x, r.position.y + 10)
		match what:
			"ramp", "right":
				tip = Vector2(r.end.x - 10, r.position.y + 14)
			"left":
				tip = Vector2(r.position.x + 10, r.position.y + 14)
		if what == "end":
			draw_line(Vector2(r.position.x + 8, r.position.y + 12), Vector2(r.end.x - 8, r.position.y + 12), c, 3.0)
			draw_line(base, Vector2(mid.x, r.position.y + 18), c, 3.0)
		else:
			var knee := Vector2(mid.x, mid.y + 2)
			draw_polyline(PackedVector2Array([base, knee, tip]), c, 3.0)
			var dir := (tip - knee).normalized()
			draw_colored_polygon(PackedVector2Array([tip + dir * 4.0, tip - dir * 7.0 + dir.orthogonal() * 6.0, tip - dir * 7.0 - dir.orthogonal() * 6.0]), c)
		if i == g.current:
			draw_rect(r.grow(2.0), CYAN, false, 2.0)
	var ty := y0 + bh + 20.0
	draw_string(font, Vector2(0, ty), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, col)
	draw_string(font, Vector2(0, ty + 17), g.dist, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Color(0.85, 0.9, 1.0))
