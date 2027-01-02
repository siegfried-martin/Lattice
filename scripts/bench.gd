class_name Bench
extends Device
## The bench (MIL-40, CKP-3): where the ship's weapons are worked on under way. On the dash, how worn each is; opened (F2), a weapon is
## picked and put right by hand, one of two ways: zeroing it on a target, or tuning it on a scope. How well that's done says how it's
## left, above as new if it's done well, and never worse than it was found. Every ship has a basic bench, and a better one is a part
## (Fittings.INSIDE). What's on the screen is drawn by `View`; what each way is, is `Zeroing` and `Tuning`, which draw nothing.

const T := {
	"basic": 5.0,          # how far above as new the bench every ship has can leave a weapon; a better one says its own (Items.ACTS)
	"full": 1.0,           # a miss this small or smaller is full marks, in each way's own measure,
	"none": 6.0,           # and this big or bigger is none
}
const ZEROING := 0
const TUNING := 1
const GOOD := Color(0.45, 1.0, 0.6)
const BAD := Color(1.0, 0.55, 0.4)


## Zeroing: the gun throws off the mark by so many clicks across and up. A group of three is fired and seen, and two wheels bring the next
## one in. The mount has play in it: a wheel turned back takes up slack before it moves anything, and each wheel moves the other a little.
## Only so many groups can be fired. What counts is where it throws when it's set, not where the last group happened to fall.
class Zeroing extends RefCounted:
	const GROUPS := 4
	const SHOTS := 3

	var off: Vector2               # where it throws with the wheels at nought, in clicks: across, up
	var dial := Vector2i.ZERO      # the wheels
	var taken := Vector2.ZERO      # how far each has really moved the mount: it lags a wheel going up by the slack
	var slack := Vector2.ZERO
	var cross := Vector2.ZERO      # what a click of the other wheel adds to each
	var scatter := 0.5
	var groups: Array = []         # each an Array of Vector2, where its rounds fell
	var left := GROUPS
	var rng: RandomNumberGenerator

	## worn: from 0, a weapon as good as it gets, to 1, one as bad.
	func _init(with: RandomNumberGenerator, worn: float) -> void:
		rng = with
		for axis in 2:
			off[axis] = rng.randf_range(4.0, 9.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			slack[axis] = float(rng.randi_range(0, 1 + roundi(worn)))
			cross[axis] = rng.randf_range(-0.2, 0.2) * (0.5 + worn)
		scatter = 0.4 + 0.4 * worn

	## Where it throws now.
	func centre() -> Vector2:
		return off + Vector2(taken.x + cross.x * taken.y, taken.y + cross.y * taken.x)

	func turn(axis: int, by: int) -> void:
		dial[axis] = clampi(dial[axis] + by, -20, 20)
		taken[axis] = clampf(taken[axis], dial[axis] - slack[axis], dial[axis])

	func fire() -> Array:
		if left <= 0:
			return []
		left -= 1
		var at := centre()
		var group: Array = []
		for i in SHOTS:
			group.append(at + Vector2(rng.randfn(0.0, scatter), rng.randfn(0.0, scatter)))
		groups.append(group)
		return group

	func miss() -> float:
		return centre().length() / 0.75


## Tuning: the weapon's signal against a steady one, as a figure on a scope. One knob is its pitch: off, the figure tumbles. The other is
## its phase: off, the figure is still but flat. In tune it's a still ring. The weapon's pitch wanders while it's worked on, so it has to
## be caught. What counts is how it is when it's locked, or when the time runs out.
class Tuning extends RefCounted:
	const TIME := 30.0
	const TUMBLE := 6.0            # radians a second the figure turns, for the whole of the pitch knob off

	var knobs := Vector2(0.5, 0.5)     # pitch and phase, each 0 to 1
	var want := 0.5                    # where the pitch knob should be, which wanders
	var turned := 0.0                  # how far the figure has tumbled
	var left := TIME
	var going := false
	var _drift := 0.0
	var _most := 0.012
	var rng: RandomNumberGenerator

	func _init(with: RandomNumberGenerator, worn: float) -> void:
		rng = with
		want = rng.randf_range(0.2, 0.8)
		if absf(want - 0.5) < 0.08:
			want += 0.16
		turned = rng.randf_range(0.0, TAU)
		_most = 0.008 + 0.01 * worn
		_drift = _most * (1.0 if rng.randf() < 0.5 else -1.0)

	func step(delta: float) -> void:
		if not going:
			return
		left = maxf(0.0, left - delta)
		_drift = clampf(_drift + rng.randfn(0.0, _most * 1.5) * sqrt(delta), -_most, _most)
		want += _drift * delta
		if want < 0.15 or want > 0.85:
			want = clampf(want, 0.15, 0.85)
			_drift = -_drift
		turned = fposmod(turned + (knobs.x - want) * TUMBLE * delta, TAU)
		if left <= 0.0:
			going = false

	## How far the two signals are out of step: 0 for a ring, a quarter turn either way for a line.
	func skew() -> float:
		return wrapf(turned + (knobs.y - 0.5) * TAU, -PI * 0.5, PI * 0.5)

	## The figure, as points within a unit square.
	func figure(n := 96) -> PackedVector2Array:
		var out := PackedVector2Array()
		var by := skew()
		for i in n + 1:
			var a := TAU * i / n
			out.append(Vector2(sin(a), sin(a + PI * 0.5 + by)))
		return out

	func miss() -> float:
		return Vector2((knobs.x - want) / 0.02, skew() / 0.15).length()


## How well a go went, from 0 to 1, by how far off it was left.
static func marks(miss: float) -> float:
	return clampf((T.none - miss) / (T.none - T.full), 0.0, 1.0)


## And how that leaves the weapon: from the worst it can be to the best this bench can do.
static func left_at(score: float, most: float) -> float:
	return lerpf(-Condition.T.most, most, score)


## What the games are drawn on.
class View extends Control:
	var bench: Bench

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.0, 0.02, 0.04, 0.85))
		draw_rect(r, Color(Device.CYAN, 0.25), false, 1.0)
		var mid := size * 0.5
		var half := minf(size.x, size.y) * 0.5 - 14.0
		if bench.game is Zeroing:
			var z := bench.game as Zeroing
			var click := half / 11.0
			for k in range(-10, 11):
				var faint := Color(Device.CYAN, 0.16 if k % 5 == 0 else 0.06)
				draw_line(mid + Vector2(k * click, -half), mid + Vector2(k * click, half), faint)
				draw_line(mid + Vector2(-half, k * click), mid + Vector2(half, k * click), faint)
			for ring in [0.75, 2.5, 5.0]:
				draw_arc(mid, ring * click, 0.0, TAU, 48, Color(Device.CYAN, 0.55), 1.0, true)
			draw_line(mid - Vector2(8, 0), mid + Vector2(8, 0), Device.CYAN)
			draw_line(mid - Vector2(0, 8), mid + Vector2(0, 8), Device.CYAN)
			for i in z.groups.size():
				var last: bool = i == z.groups.size() - 1
				for hit in z.groups[i]:
					var at: Vector2 = mid + Vector2((hit as Vector2).x, -(hit as Vector2).y) * click
					if r.grow(-4.0).has_point(at):
						draw_circle(at, 4.0 if last else 2.5, Color(1.0, 0.85, 0.4) if last else Color(1.0, 0.85, 0.4, 0.3))
			if bench.done:   # where it really throws, now that it's set
				var c := z.centre()
				var at := mid + Vector2(c.x, -c.y) * click
				draw_arc(at, 7.0, 0.0, TAU, 24, bench.shade, 2.0, true)
		elif bench.game is Tuning:
			var t := bench.game as Tuning
			draw_arc(mid, half * 0.8, 0.0, TAU, 64, Color(Device.CYAN, 0.14), 1.0, true)
			draw_line(mid - Vector2(half, 0), mid + Vector2(half, 0), Color(Device.CYAN, 0.08))
			draw_line(mid - Vector2(0, half), mid + Vector2(0, half), Color(Device.CYAN, 0.08))
			var pts := t.figure()
			for i in pts.size():
				pts[i] = mid + pts[i] * half * 0.8
			draw_polyline(pts, bench.shade if bench.done else Color(0.55, 1.0, 0.7), 2.0, true)
			var bar := Rect2(r.position + Vector2(8.0, size.y - 10.0), Vector2((size.x - 16.0) * t.left / Tuning.TIME, 3.0))
			draw_rect(bar, Color(Device.CYAN, 0.7))
		if bench.said != "":
			draw_string(font, Vector2(12.0, 22.0), bench.said, HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 15, bench.shade)


var wear: Condition           # the ship's: Main's
var hull := Callable()        # () -> the hull it's in
var live := Callable()        # () -> whether there's a ship under way to work on
var names := Callable()       # () -> {mount: where it is, in words}
var rng := RandomNumberGenerator.new()
var mount := ""               # the weapon on the bench
var game: RefCounted          # the go that's under way, or was: a Zeroing or a Tuning
var done := false             # whether that one's over
var said := ""                # how it came out,
var shade := GOOD             # and in what colour
var _list: VBoxContainer
var _view: View
var _zero: HBoxContainer
var _tune: VBoxContainer
var _dials: Array = []        # the two wheels' readings
var _fire: Button
var _set: Button
var _knobs: Array = []        # the two knobs
var _go: Button


func _init() -> void:
	super()
	tabs = ["ZEROING", "TUNING"]
	title = "BENCH"
	key_name = "F2"
	keys = [KEY_F2]
	end = 1
	over = true
	face = Vector2(130.0, 50.0)
	window = Vector2(0.62, 0.74)
	least = Vector2(600.0, 380.0)
	most = Vector2(980.0, 660.0)
	rng.randomize()
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	screen = box
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(210, 0)
	box.add_child(left)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	box.add_child(right)
	_view = View.new()
	_view.bench = self
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(_view)
	# Zeroing: a wheel across, a wheel up, and the gun.
	_zero = HBoxContainer.new()
	_zero.add_theme_constant_override("separation", 6)
	right.add_child(_zero)
	for axis in 2:
		_label(_zero, 12, DIM, ["ACROSS", "UP"][axis])
		_button(_zero, ["<", "v"][axis]).pressed.connect(turn.bind(axis, -1))
		var reads := _label(_zero, 15, TEXT, "0")
		reads.custom_minimum_size = Vector2(34, 0)
		reads.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dials.append(reads)
		_button(_zero, [">", "^"][axis]).pressed.connect(turn.bind(axis, 1))
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(10, 0)
		_zero.add_child(gap)
	_fire = _button(_zero, "Fire")
	_fire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fire.pressed.connect(fire)
	_set = _button(_zero, "Set")
	_set.pressed.connect(finish)
	# Tuning: two knobs, and the lock.
	_tune = VBoxContainer.new()
	_tune.add_theme_constant_override("separation", 4)
	right.add_child(_tune)
	for k in 2:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_tune.add_child(row)
		_label(row, 12, DIM, ["PITCH", "PHASE"][k]).custom_minimum_size = Vector2(56, 0)
		var knob := HSlider.new()
		knob.min_value = 0.0
		knob.max_value = 1.0
		knob.step = 0.0
		knob.value = 0.5
		knob.focus_mode = Control.FOCUS_NONE   # the keys are the ship's
		knob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		knob.value_changed.connect(knob_to.bind(k))
		row.add_child(knob)
		_knobs.append(knob)
	_go = _button(_tune, "Begin")
	_go.pressed.connect(go)


func usable() -> bool:
	return wear != null and wear.on and not wear.points.is_empty() and live.is_valid() and bool(live.call())


## The most this ship's bench can leave a weapon at.
func best() -> float:
	return (hull.call() as Dictionary).get("bench", {}).get("most", T.basic) if hull.is_valid() else T.basic


func note() -> String:
	return "Up to %+d%%" % roundi(best())


func opened() -> void:
	if not wear.points.has(mount):
		# The worst of them first.
		mount = ""
		for m in wear.points:
			if mount == "" or wear.points[m] < wear.points[mount]:
				mount = m
	begin()


func shut() -> void:
	game = null


## A weapon on the bench, and a new go at it, the way that's picked.
func pick(m: String) -> void:
	mount = m
	begin()


func begin() -> void:
	done = false
	said = ""
	var worn := clampf(0.5 - wear.of(mount) / (2.0 * Condition.T.most), 0.0, 1.0)
	game = Zeroing.new(rng, worn) if tab == ZEROING else Tuning.new(rng, worn)
	for k in _knobs.size():
		(_knobs[k] as HSlider).set_value_no_signal(0.5)
	_fill()


func turn(axis: int, by: int) -> void:
	if game is Zeroing and not done:
		(game as Zeroing).turn(axis, by)
		_fill()


func fire() -> void:
	if done:
		begin()
	elif game is Zeroing:
		(game as Zeroing).fire()
		_fill()


func knob_to(value: float, k: int) -> void:
	if game is Tuning and not done:
		(game as Tuning).knobs[k] = value


## Begin, then lock; and after that, another go.
func go() -> void:
	if done:
		begin()
	elif game is Tuning and not (game as Tuning).going:
		(game as Tuning).going = true
		_fill()
	else:
		finish()


## It's set as it is: the weapon's left as well as that was done, if that's better than it was.
func finish() -> void:
	if done or game == null:
		return
	done = true
	var miss: float = (game as Zeroing).miss() if game is Zeroing else (game as Tuning).miss()
	if game is Tuning:
		(game as Tuning).going = false
	var to := left_at(marks(miss), best())
	var was := wear.of(mount)
	if wear.set_to(mount, to):
		said = "%s:  %s, from %s" % [_name(mount), Condition.words(to), Condition.words(was)]
		shade = GOOD
	else:
		said = "%s:  no better than it was, %s" % [_name(mount), Condition.words(was)]
		shade = BAD
	_fill()


func _name(m: String) -> String:
	var part: String = wear._parts.get(m, "")
	return part[0].to_upper() + part.substr(1) if part != "" else m


func _process(delta: float) -> void:
	if visible:
		queue_redraw()
	if not open:
		return
	if game is Tuning and not done:
		var t := game as Tuning
		var was := t.going
		t.step(delta)
		if was and not t.going:
			finish()   # time's up: it's left as it is
	_view.queue_redraw()


## The bench on the dash: a mark for each weapon, left of the middle for one that's worn and right of it for one that's better than new.
func _draw() -> void:
	var on := usable()
	var pane := glass()
	housing(pane, on)
	mark(self, Vector2(pane.position.x + 8.0, pane.position.y + 13.0), title, key_name, on, wear != null and wear.on and not wear.points.is_empty())
	if wear == null or not wear.on or wear.points.is_empty():
		return
	var line := Rect2(pane.position.x + 8.0, pane.end.y - 9.0, pane.size.x - 16.0, 1.0)
	draw_rect(line, Color(CYAN, 0.25))
	draw_rect(Rect2(line.position.x + line.size.x * 0.5, line.position.y - 4.0, 1.0, 9.0), Color(CYAN, 0.5))
	for m in wear.points:
		var p: float = wear.points[m]
		var x := line.position.x + line.size.x * (0.5 + p / (2.0 * Condition.T.most))
		draw_rect(Rect2(x - 1.0, line.position.y - 5.0, 2.0, 11.0), GOOD if p > 0.5 else BAD if p < -0.5 else TEXT)


func _fill() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var where: Dictionary = names.call() if names.is_valid() else {}
	for m in wear.points:
		var b := _button(_list, "%s\n%s   %s" % [where.get(m, m), _name(m), Condition.words(wear.points[m])])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.set_pressed_no_signal(m == mount)
		b.clip_text = true
		b.custom_minimum_size = Vector2(0, 44)
		var p: float = wear.points[m]
		for what in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(what, GOOD if p > 0.5 else BAD if p < -0.5 else TEXT)
		b.pressed.connect(pick.bind(m))
	_zero.visible = game is Zeroing
	_tune.visible = game is Tuning
	if game is Zeroing:
		var z := game as Zeroing
		for axis in 2:
			(_dials[axis] as Label).text = "%+d" % z.dial[axis] if z.dial[axis] != 0 else "0"
		_fire.text = "Again" if done else "Fire  (%d left)" % z.left
		_fire.disabled = not done and z.left <= 0
		_set.disabled = done or z.groups.is_empty()
	elif game is Tuning:
		var t := game as Tuning
		_go.text = "Again" if done else "Lock" if t.going else "Begin"
		for k in _knobs:
			(k as HSlider).editable = t.going and not done
	_view.queue_redraw()


func _label(parent: Control, size_: int, color: Color, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", color)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l


func _button(parent: Control, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE   # the keys are the ship's
	b.add_theme_font_size_override("font_size", 13)
	parent.add_child(b)
	return b
