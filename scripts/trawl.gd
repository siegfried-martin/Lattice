class_name Trawl
extends Device
## The trawl (EVT-7, CKP-3): a collector towed on a line through the dust (Dust), which is scrap at the next port (MIL-31). On the dash,
## how thick the dust is here and what's in the collector; opened (F3), the ship from the side with the line out behind it. More line
## gathers faster and strains more, and so does more speed. Clumps come, and a big one on a long line parts it: what was in the
## collector is lost. Bringing the collector all the way in banks it. What it is, is `Run`, which draws nothing; `View` draws it.

const T := {
	"reel": 0.3,           # of the whole line a second, out or in
	"rate": 4.0,           # credits of scrap a second, in the thickest dust at top speed with the line all out
	"near": 0.3,           # what a collector hard against the ship gathers, against one at the line's end
	"ripe": 60.0,          # seconds out for what's gathered to come in at its best rate,
	"best": 2.0,           # which is this many times the first
	"full": 400.0,         # credits in the collector at which its weight tells on the line
	"clumps": 0.11,        # a second, in the thickest dust at top speed
	"warn": 3.5,           # seconds a clump is seen coming
	"clump": 60.0,         # credits in the biggest, caught on a full line
	"rig": 8.0,            # seconds to rig another line when one's parted
}


## A trawl under way.
class Run extends RefCounted:
	var line := 0.0            # how much of it is out, from 0 to 1
	var held := 0.0            # credits of scrap in the collector
	var out_for := 0.0         # seconds since it went out
	var strain := 0.0          # 1 is where the line parts
	var clumps: Array = []     # coming: {at (1 just seen, 0 at the collector), size (0 to 1)}
	var rig := 0.0             # seconds until there's a line again
	var gathers := 1.0         # a better collector's share (Items.ACTS)
	var rng: RandomNumberGenerator

	func _init(with: RandomNumberGenerator) -> void:
		rng = with

	## What the line bears, with this much more on it.
	func load_with(extra: float, speed: float) -> float:
		return line * ((0.4 + 0.6 * speed) * (0.6 + 0.4 * minf(held / T.full, 1.5)) + extra)

	## dust: how thick, 0 to 1. speed: the ship's, as a share of its top. pull: -1 to bring the line in, 1 to let it out.
	## Returns what happened: {banked: credits}, {parted: credits lost}, {caught: credits}, or {}.
	func step(delta: float, dust: float, speed: float, pull: float) -> Dictionary:
		var out := {}
		speed = clampf(speed, 0.0, 1.0)
		if rig > 0.0:
			rig = maxf(0.0, rig - delta)
			pull = 0.0
		out = move(pull * T.reel * delta)
		if line <= 0.0:
			return out
		out_for += delta
		held += dust * speed * (T.near + line) / (T.near + 1.0) * T.rate * gathers * lerpf(1.0, T.best, minf(out_for / T.ripe, 1.0)) * delta
		if rng.randf() < dust * speed * T.clumps * delta:
			clumps.append({"at": 1.0, "size": rng.randf_range(0.25, 1.0)})
		strain = load_with(0.0, speed)
		for c in clumps.duplicate():
			c.at -= delta / T.warn
			if c.at > 0.0:
				continue
			clumps.erase(c)
			if load_with(c.size, speed) > 1.0:
				return part()
			var got: float = (c.size as float) * T.clump * line * gathers
			held += got
			out.caught = got
		if strain > 1.0:
			return part()
		return out

	## So much more of the line out, or less. All the way in, what's in the collector is aboard: {banked: credits}.
	func move(by: float) -> Dictionary:
		var out := {}
		if rig > 0.0:
			return out
		var was := line
		line = clampf(line + by, 0.0, 1.0)
		if line <= 0.0:
			if was > 0.0 and held > 0.0:
				out.banked = held
			held = 0.0
			out_for = 0.0
			clumps.clear()
			strain = 0.0
		return out

	## The line's gone, and the collector with it.
	func part() -> Dictionary:
		var lost := held
		held = 0.0
		line = 0.0
		out_for = 0.0
		strain = 0.0
		clumps.clear()
		rig = T.rig
		return {"parted": lost}


## The ship from the side, the line and the collector, what's coming, and how the line's bearing it.
class View extends Control:
	var trawl: Trawl

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.0, 0.02, 0.04, 0.85))
		draw_rect(r, Color(Device.CYAN, 0.25), false, 1.0)
		var run: Run = trawl.run
		var mid := size.y * 0.52
		var ship := Vector2(size.x * 0.8, mid)
		var far := size.x * 0.12
		var tow := Vector2(lerpf(ship.x - 34.0, far, run.line), mid + 26.0 * run.line)
		# The dust, going by: thicker and faster as it is.
		var n := int(90.0 * trawl.dust)
		for i in n:
			var x := fposmod(float(i * 7919 % 1000) / 1000.0 * size.x - trawl.flown * (0.6 + float(i % 5) * 0.2), size.x)
			var y := float(i * 104729 % 1000) / 1000.0 * (size.y - 50.0) + 8.0
			draw_rect(Rect2(x, y, 2.0 + 4.0 * trawl.speed, 1.0), Color(Dust.TINT, 0.25 + 0.3 * trawl.dust))
		# The ship, its nose to the right.
		draw_colored_polygon(PackedVector2Array([ship + Vector2(40, 0), ship + Vector2(10, -11), ship + Vector2(-30, -11), ship + Vector2(-38, -4), ship + Vector2(-38, 6), ship + Vector2(12, 9)]),
			Color(0.55, 0.7, 0.85))
		draw_rect(Rect2(ship + Vector2(-44, -3), Vector2(6, 7)), Color(0.6, 0.9, 1.0, 0.5 + 0.5 * trawl.speed))
		if run.rig > 0.0:
			draw_string(font, ship + Vector2(-150, 44), "Rigging a new line  %d s" % ceili(run.rig), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Device.DIM)
		else:
			var bears := clampf(run.strain, 0.0, 1.0)
			var shade := Color(0.45, 1.0, 0.6).lerp(Color(1.0, 0.8, 0.3), smoothstep(0.45, 0.75, bears)).lerp(Color(1.0, 0.35, 0.3), smoothstep(0.75, 1.0, bears))
			draw_line(ship + Vector2(-38, 2), tow, shade, 1.5, true)
			# The collector: a scoop that opens forward, fuller as it fills.
			var full := clampf(run.held / T.full, 0.0, 1.0)
			draw_arc(tow, 11.0, PI * 0.5, PI * 1.5, 12, shade, 2.0, true)
			if full > 0.0:
				draw_circle(tow + Vector2(-3, 0), 2.0 + 6.0 * full, Color(Dust.TINT, 0.8))
			# What's coming for it, from ahead.
			for c in run.clumps:
				var at := Vector2(lerpf(tow.x, size.x + 20.0, c.at), tow.y + sin(float(c.size) * 40.0) * 6.0)
				var too_big: bool = run.load_with(c.size, trawl.speed) > 1.0
				draw_circle(at, 4.0 + 10.0 * (c.size as float), Color(1.0, 0.45, 0.35, 0.85) if too_big else Color(Dust.TINT, 0.85))
		# The line's strain, and where it parts.
		var bar := Rect2(12.0, size.y - 22.0, size.x * 0.4, 8.0)
		draw_rect(bar, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(run.strain, 0.0, 1.0), bar.size.y)), Color(0.45, 1.0, 0.6).lerp(Color(1.0, 0.35, 0.3), smoothstep(0.5, 1.0, run.strain)))
		draw_string(font, bar.position + Vector2(0, -5), "STRAIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Device.DIM)
		draw_string(font, Vector2(size.x * 0.5, size.y - 13.0), "IN THE COLLECTOR   %d credits of scrap" % roundi(run.held), HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			Device.TEXT if run.held >= 1.0 else Device.DIM)
		if trawl.said != "":
			draw_string(font, Vector2(12.0, 22.0), trawl.said, HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 15, trawl.shade)


signal banked(worth: float)    # the collector's come aboard with this much in it
signal parted(lost: float)     # the line's gone, and this much with it

var state := Callable()        # () -> {on: whether there's a ship under way in open space, dust: 0 to 1 here, speed: of its top, 0 to 1, gathers}: Main's
var rng := RandomNumberGenerator.new()
var run: Run
var pull := 0.0                # what the player's doing with the line
var dust := 0.0
var speed := 0.0
var flown := 0.0               # for the dust going by on the screen
var said := ""
var shade := Color(0.45, 1.0, 0.6)
var _said_t := 0.0
var _view: View
var _out: Button
var _in: Button


func _init() -> void:
	super()
	tabs = ["TRAWL"]
	title = "TRAWL"
	key_name = "F3"
	keys = [KEY_F3]
	end = 1
	over = true
	face = Vector2(130.0, 50.0)
	window = Vector2(0.62, 0.6)
	least = Vector2(600.0, 330.0)
	most = Vector2(980.0, 560.0)
	rng.randomize()
	run = Run.new(rng)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	screen = box
	_view = View.new()
	_view.trawl = self
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_view)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	_in = _button(row, "Bring in")
	_out = _button(row, "Let out")
	for pair in [[_in, -1.0], [_out, 1.0]]:
		var b: Button = pair[0]
		var way: float = pair[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_down.connect(func(): pull = way)
		b.button_up.connect(func(): pull = 0.0 if pull == way else pull)


func usable() -> bool:
	return state.is_valid() and bool(state.call().on)


func note() -> String:
	return "Dust here:  %s" % ("none" if dust <= 0.0 else "thin" if dust < 0.3 else "some" if dust < 0.65 else "thick")


func shut() -> void:
	pull = 0.0


## The wheel lets it out and brings it in too, a little a notch.
func wheel(notches: float) -> void:
	_turn(run.move(notches * 0.08))


## The collector comes in at once and what's in it is aboard: the ship's landing, or going where a line can't follow.
func stow() -> void:
	pull = 0.0
	if run.line > 0.0 and run.held >= 1.0:
		banked.emit(run.held)
	run = Run.new(rng)


## The ship's gone, and the line with it.
func lose() -> void:
	pull = 0.0
	run = Run.new(rng)


func _process(delta: float) -> void:
	if visible:
		queue_redraw()
	_said_t -= delta
	if _said_t <= 0.0:
		said = ""
	if not usable():
		return
	var now: Dictionary = state.call()
	dust = now.dust
	speed = now.speed
	run.gathers = now.get("gathers", 1.0)
	flown += delta * (40.0 + 260.0 * speed)
	_turn(run.step(delta, dust, speed, pull if open else 0.0))
	_in.disabled = run.line <= 0.0 or run.rig > 0.0
	_out.disabled = run.line >= 1.0 or run.rig > 0.0
	if open:
		_view.queue_redraw()


func _turn(what: Dictionary) -> void:
	if what.has("banked"):
		_say("Aboard:  %d credits of scrap" % roundi(what.banked), Color(0.45, 1.0, 0.6))
		banked.emit(what.banked)
	elif what.has("parted"):
		_say("The line parted" + ("" if what.parted < 1.0 else ":  %d credits of scrap lost" % roundi(what.parted)), Color(1.0, 0.55, 0.4))
		pull = 0.0
		parted.emit(what.parted)


func _say(text: String, color: Color) -> void:
	said = text
	shade = color
	_said_t = 6.0


## The trawl on the dash: a needle for how thick the dust is here, and with the line out, how it's bearing and what's in the collector.
func _draw() -> void:
	var on := usable()
	var pane := glass()
	housing(pane, on and run.line > 0.0)
	mark(self, Vector2(pane.position.x + 8.0, pane.position.y + 13.0), title, key_name, on, on)
	if not on:
		return
	var font := ThemeDB.fallback_font
	var foot := Vector2(pane.position.x + 17.0, pane.end.y - 3.0)
	draw_arc(foot, 9.0, PI, TAU, 12, Color(CYAN, 0.35), 1.0, true)
	var swing := PI * (1.0 - clampf(dust, 0.0, 1.0))
	draw_line(foot, foot + Vector2(cos(swing), -sin(swing)) * 8.5, Dust.TINT if dust > 0.0 else DIM, 1.5, true)
	if run.rig > 0.0:
		draw_string(font, Vector2(pane.position.x + 34.0, pane.end.y - 4.0), "no line", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	elif run.line > 0.0:
		draw_string(font, Vector2(pane.position.x + 34.0, pane.end.y - 4.0), "%d" % roundi(run.held), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TEXT)
		var bar := Rect2(pane.end.x - 34.0, pane.end.y - 10.0, 28.0, 4.0)
		draw_rect(bar, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(run.strain, 0.0, 1.0), bar.size.y)), Color(0.45, 1.0, 0.6).lerp(Color(1.0, 0.35, 0.3), smoothstep(0.5, 1.0, run.strain)))


func _button(parent: Control, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE   # the keys are the ship's
	b.add_theme_font_size_override("font_size", 13)
	parent.add_child(b)
	return b
