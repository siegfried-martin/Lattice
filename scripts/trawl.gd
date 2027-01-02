class_name Trawl
extends Device
## The trawl (EVT-7, CKP-3): a bucket thrown out behind the ship on a line, which scoops up what it meets on its way back. Opened (F3),
## the ship from above with its nose to the right, and what's drifting by on either side of it: most of it worthless and black, some of it
## gold, which is scrap at the next port (MIL-31). Holding the mouse down behind the ship builds the throw, and letting go makes it, that
## way. The bucket holds only so many pieces, whatever they are. There's more of everything the faster the ship goes, and more gold where
## the dust is (Dust). What it is, is `Run`, which draws nothing; `View` draws it. Its face is a button up the side of the cockpit's frame.

const T := {
	"behind": 820.0,       # how far astern is in sight, in metres as the pieces go by (the ship's drawn bigger than that),
	"ahead": 180.0,        # and how far ahead of its stern
	"ship": Vector2(120.0, 64.0),   # the room the ship's drawn in, from its stern forward
	"charge": 1.8,         # seconds of holding for the longest throw
	"short": 110.0,        # how far the shortest goes,
	"reach": 720.0,        # and the longest
	"out": 950.0,          # how fast the bucket goes out,
	"back": 250.0,         # and comes back
	"mouth": 20.0,         # how near its middle a piece's edge has to come
	"holds": 2,            # pieces in the bucket every ship has
	"junk": Vector2(0.0045, 0.009),    # worthless pieces to a metre flown: out of the dust, and in the thickest of it
	"gold": Vector2(0.0004, 0.0022),   # and gold ones
	"drift": 11.0,         # how fast a piece goes its own way, at most
	"worth": Vector2(25.0, 90.0),      # credits of scrap in a gold piece, the smallest and the biggest
	"size": Vector2(7.0, 19.0),        # how big a piece is, to its edge
}


## What's going by, and the bucket. Everything's in metres from the ship's stern: x ahead (so what's astern is under 0), y to starboard.
class Run extends RefCounted:
	var pieces: Array = []     # {at, vel (its own drift), r, gold, worth, turn (where it's turned to), spin}
	var bucket := {}           # out: {at, to, going (out, or else back), held: the pieces in it}; stowed: {}
	var power := -1.0          # the throw being built, 0 to 1; under 0 when none is
	var holds: int = T.holds
	var half := 280.0          # how far to either side is in sight
	var rng: RandomNumberGenerator

	func _init(with: RandomNumberGenerator) -> void:
		rng = with

	## flow: the ship's speed, in m/s. dust: how thick it is here, 0 to 1. Returns {} or, the bucket home, {gold, junk, worth}.
	func step(delta: float, flow: float, dust: float) -> Dictionary:
		flow = maxf(flow, 0.0)
		for pair in [[T.junk, false], [T.gold, true]]:
			var rate: Vector2 = pair[0]
			if rng.randf() < flow * delta * lerpf(rate.x, rate.y, clampf(dust, 0.0, 1.0)):
				add(pair[1])
		for p in pieces:
			p.at += ((p.vel as Vector2) - Vector2(flow, 0.0)) * delta
			p.turn += (p.spin as float) * delta
		pieces = pieces.filter(func(p): return p.at.x > -T.behind - 40.0 and absf(p.at.y) < half + 60.0)
		if power >= 0.0:
			power = minf(1.0, power + delta / T.charge)
		if bucket.is_empty():
			return {}
		var was: Vector2 = bucket.at
		if bucket.going:
			bucket.at = was.move_toward(bucket.to, T.out * delta)
			bucket.going = not (bucket.at as Vector2).is_equal_approx(bucket.to)
			return {}
		# Coming back it's open, and takes what's in its way while there's room.
		bucket.at = was.move_toward(Vector2.ZERO, T.back * delta)
		for p in pieces.duplicate():
			if bucket.held.size() >= holds:
				break
			if Geometry2D.get_closest_point_to_segment(p.at, was, bucket.at).distance_to(p.at) < T.mouth + (p.r as float):
				pieces.erase(p)
				bucket.held.append(p)
		if (bucket.at as Vector2).length() > 0.5:
			return {}
		var got := {"gold": 0, "junk": 0, "worth": 0.0}
		for p in bucket.held:
			got["gold" if p.gold else "junk"] += 1
			got.worth += p.worth
		bucket = {}
		return got

	## Another piece, coming into sight ahead and to one side; or with `at`, there.
	func add(gold: bool, at := Vector2.INF) -> Dictionary:
		var big := rng.randf()
		var p := {"at": at if at != Vector2.INF else Vector2(T.ahead + 30.0, rng.randf_range(T.ship.y * 0.5 + 18.0, half) * (1.0 if rng.randf() < 0.5 else -1.0)),
			"vel": Vector2.from_angle(rng.randf() * TAU) * rng.randf() * (T.drift as float), "r": lerpf(T.size.x, T.size.y, big if gold else rng.randf()),
			"gold": gold, "worth": lerpf(T.worth.x, T.worth.y, big) if gold else 0.0, "turn": rng.randf() * TAU, "spin": rng.randf_range(-0.7, 0.7), "look": rng.randi()}
		pieces.append(p)
		return p

	## A throw's being built: the mouse is down, astern.
	func hold() -> bool:
		if not bucket.is_empty():
			return false
		power = maxf(power, 0.0)
		return true

	## And made, that way from the stern. Not ahead: the line would foul the ship.
	func cast(toward: Vector2) -> bool:
		var with := power
		power = -1.0
		if with < 0.0 or not bucket.is_empty() or toward.x > -1.0:
			return false
		var way := toward.normalized()
		var far := minf(lerpf(T.short, T.reach, with), (half - 14.0) / maxf(absf(way.y), 0.001))   # no further than is in sight
		bucket = {"at": Vector2.ZERO, "to": way * far, "going": true, "held": []}
		return true

	## The bucket's aboard at once, with whatever was in it: {gold, junk, worth}.
	func stow() -> Dictionary:
		var got := {"gold": 0, "junk": 0, "worth": 0.0}
		for p in bucket.get("held", []):
			got["gold" if p.gold else "junk"] += 1
			got.worth += p.worth
		bucket = {}
		power = -1.0
		return got


## The ship from over it, what's going by, the line and the bucket, and the throw being built.
class View extends Control:
	var trawl: Trawl
	var _aim := Vector2.ZERO       # where the mouse is, in the Run's metres

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		clip_contents = true

	func scale_k() -> float:
		return size.x / (T.behind + T.ahead)

	## A place in the Run's metres, on the glass,
	func at(p: Vector2) -> Vector2:
		return Vector2(T.behind, 0.0) * scale_k() + Vector2(0.0, size.y * 0.5) + p * scale_k()

	## and back.
	func place(px: Vector2) -> Vector2:
		return (px - Vector2(T.behind * scale_k(), size.y * 0.5)) / scale_k()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouse:
			_aim = place(event.position)
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and _aim.x < 0.0:
				trawl.run.hold()
			elif not event.pressed:
				trawl.run.cast(_aim)
			accept_event()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var r := Rect2(Vector2.ZERO, size)
		var k := scale_k()
		var run: Run = trawl.run
		run.half = size.y * 0.5 / k
		draw_rect(r, Color(0.02, 0.055, 0.1, 0.92))
		# How fast it's all going by: faint lines that are longer the faster the ship goes.
		for i in 26:
			var x := fposmod(float(i * 7919 % 1000) / 1000.0 * size.x - trawl.flown * k * (0.7 + float(i % 4) * 0.1), size.x)
			var y := float(i * 104729 % 1000) / 1000.0 * size.y
			draw_rect(Rect2(x, y, 2.0 + trawl.flow * 0.12 * k, 1.0), Color(Device.CYAN, 0.16))
		for p in run.pieces:
			_piece(p, at(p.at), k)
		var stern := at(Vector2.ZERO)
		# The line, and the bucket: a scoop that opens toward the ship it's coming back to.
		if not run.bucket.is_empty():
			var b := at(run.bucket.at)
			var full: bool = run.bucket.held.size() >= run.holds
			var shade := Color(0.75, 0.85, 0.95) if not full else Color(1.0, 0.7, 0.4)
			draw_line(stern, b, Color(shade, 0.7), 1.5, true)
			var back := (stern - b).angle() if b.distance_to(stern) > 1.0 else 0.0
			var wide: float = T.mouth * k * 1.1
			draw_arc(b, wide, back + PI * 0.5, back + PI * 1.5, 14, shade, 2.5, true)
			if run.bucket.going:
				draw_line(b + Vector2.from_angle(back + PI * 0.5) * wide, b + Vector2.from_angle(back - PI * 0.5) * wide, shade, 1.5, true)   # shut, on its way out
			for i in run.bucket.held.size():
				var held: Dictionary = run.bucket.held[i]
				_piece(held, b + Vector2.from_angle(back + PI) * wide * 0.3 + Vector2.from_angle(back + PI * 0.5) * (float(i) - (run.bucket.held.size() - 1) * 0.5) * 9.0, k * 0.6)
		elif run.power >= 0.0 and _aim.x < -1.0:
			# The throw: which way, and how far it would go now.
			var way := _aim.normalized()
			var far := minf(lerpf(T.short, T.reach, run.power), (run.half - 14.0) / maxf(absf(way.y), 0.001))
			draw_dashed_line(stern, at(way * far), Color(Device.CYAN, 0.55), 1.5, 6.0)
			draw_arc(at(way * far), T.mouth * k * 1.1, 0.0, TAU, 20, Color(Device.CYAN, 0.8), 1.5, true)
			draw_line(stern, at(way * minf(T.reach, (run.half - 14.0) / maxf(absf(way.y), 0.001))), Color(Device.CYAN, 0.12), 1.0, true)
		# The ship, over whatever goes under it.
		var box := Rect2(stern + Vector2(0.0, -T.ship.y * 0.5 * k), Vector2(T.ship.x, T.ship.y) * k)
		if trawl.ship_image != null:
			draw_texture_rect(trawl.ship_image, box, false)
		# How much of the throw there is, beside the stern; and what the bucket holds, as places in it.
		var bar := Rect2(stern + Vector2(-16.0, -34.0), Vector2(7.0, 68.0))
		draw_rect(bar, Color(0, 0, 0, 0.6))
		if run.power > 0.0:
			draw_rect(Rect2(bar.position + Vector2(0.0, bar.size.y * (1.0 - run.power)), Vector2(bar.size.x, bar.size.y * run.power)), Device.CYAN.lerp(Color(1.0, 0.85, 0.5), run.power))
		draw_rect(bar, Color(Device.RIM, 0.9), false, 1.0)
		for i in run.holds:
			var slot := Rect2(12.0 + 20.0 * i, size.y - 26.0, 15.0, 15.0)
			var inside: Array = run.bucket.get("held", [])
			draw_rect(slot, Color(0, 0, 0, 0.5))
			if i < inside.size():
				draw_rect(slot.grow(-3.0), Dust.TINT if inside[i].gold else Color(0.3, 0.33, 0.38))
			draw_rect(slot, Color(Device.RIM, 0.9), false, 1.0)
		if trawl.said != "":
			draw_string(font, Vector2(12.0, 22.0), trawl.said, HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 15, trawl.shade)
		draw_rect(r, Color(Device.CYAN, 0.25), false, 1.0)

	## A lump with so many corners, turned as far as it's turned: gold, or nearly black with an edge to see it by.
	func _piece(p: Dictionary, c: Vector2, k: float) -> void:
		var pts := PackedVector2Array()
		var n := 6 + int(p.look) % 3
		for i in n:
			var out := (0.7 + 0.3 * float((int(p.look) >> (i * 3)) % 8) / 7.0) * (p.r as float) * k
			pts.append(c + Vector2.from_angle((p.turn as float) + TAU * i / n) * maxf(out, 2.0))
		draw_colored_polygon(pts, Dust.TINT.darkened(0.12) if p.gold else Color(0.0, 0.0, 0.005))
		pts.append(pts[0])
		draw_polyline(pts, Color(1.0, 0.95, 0.75) if p.gold else Color(0.3, 0.35, 0.43, 0.9), 1.0, true)


signal banked(worth: float)    # the bucket's come aboard with this much scrap in it

var state := Callable()        # () -> {on: whether there's a ship under way in open space, dust: 0 to 1 here, flow: its speed in m/s, holds: pieces its bucket takes, hull}: Main's
var rng := RandomNumberGenerator.new()
var run: Run
var dust := 0.0
var flow := 0.0
var flown := 0.0               # metres, for what goes by on the screen
var said := ""
var shade := Color(0.45, 1.0, 0.6)
var ship_image: Texture2D      # the ship from over it
var _said_t := 0.0
var _view: View
var _stage: SubViewport        # where that's taken
var _model: Node3D
var _of: Variant = null        # the hull it's of
var _eye: Camera3D


func _init() -> void:
	super()
	tabs = ["TRAWL"]
	title = "TRAWL"
	key_name = "F3"
	keys = [KEY_F3]
	stands = "trawl"
	window = Vector2(0.62, 0.6)
	least = Vector2(600.0, 330.0)
	most = Vector2(980.0, 560.0)
	rng.randomize()
	run = Run.new(rng)
	_view = View.new()
	_view.trawl = self
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen = _view
	# The ship, looked down on with its nose to the right, by itself: what it's drawn from.
	_stage = SubViewport.new()
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.size = Vector2i(480, 256)
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_stage)
	for turned in [Vector3(-60, 30, 0), Vector3(-30, -150, 0)]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = turned
		sun.light_energy = 1.5 if turned.x < -45.0 else 0.5
		_stage.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.6, 0.8)
	env.environment.ambient_light_energy = 0.6
	_stage.add_child(env)
	_eye = Camera3D.new()
	_eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	_eye.keep_aspect = Camera3D.KEEP_WIDTH
	_eye.basis = Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0))   # from over it, and ahead is to the right
	_stage.add_child(_eye)
	ship_image = _stage.get_texture()


func usable() -> bool:
	return state.is_valid() and bool(state.call().on)


func opened() -> void:
	run.pieces.clear()
	_picture()


## The bucket comes in with what's in it, and nothing's left going by: it's been put away.
func shut() -> void:
	stow()


## The bucket's aboard at once and what's in it with it: the ship's landing, or going where a line can't follow.
func stow() -> void:
	_home(run.stow())
	run.pieces.clear()


## The ship's gone, and the bucket with it.
func lose() -> void:
	run = Run.new(rng)


## The symbol on its button (Cockpit.part): a bucket on its line.
static func symbol(on: CanvasItem, r: Rect2, lit: bool) -> void:
	var shade := Color(Device.CYAN, 0.9 if lit else 0.35)
	var c := r.get_center() + Vector2(-2.0, 3.0)
	on.draw_line(r.position + Vector2(r.size.x - 2.0, 2.0), c + Vector2(6.0, -6.0), shade, 1.5, true)
	on.draw_arc(c, r.size.x * 0.3, PI * 0.75, PI * 1.75, 12, shade, 2.5, true)
	on.draw_circle(c + Vector2(-1.0, 1.0), 3.0, Color(Dust.TINT, 1.0 if lit else 0.35))


func _process(delta: float) -> void:
	_said_t -= delta
	if _said_t <= 0.0:
		said = ""
	if not open or not usable():
		return
	var now: Dictionary = state.call()
	dust = now.dust
	flow = maxf(now.flow, 0.0)
	flown += flow * delta
	run.holds = now.get("holds", T.holds)
	if not is_same(_of, now.get("hull")):
		_picture()
	_home(run.step(delta, flow, dust))
	_view.queue_redraw()


## What came aboard is said, and the gold in it is scrap.
func _home(got: Dictionary) -> void:
	if got.is_empty() or got.gold + got.junk == 0:
		return
	if got.gold == 0:
		_say("Nothing in it worth keeping", DIM)
		return
	_say("Aboard:  %d credits of scrap" % roundi(got.worth), Color(0.45, 1.0, 0.6))
	banked.emit(got.worth)


func _say(text: String, color: Color) -> void:
	said = text
	shade = color
	_said_t = 5.0


## Takes the ship's picture again: it's another ship, or the first time.
func _picture() -> void:
	var hull: Variant = state.call().get("hull") if state.is_valid() else null
	if hull == null or is_same(hull, _of) and _model != null:
		return
	_of = hull
	if _model != null:
		_model.queue_free()
	_model = ShipMesh.build(hull, ShipMesh.PLAYER_TINT, false, ShipMesh.PLAYER_TINT)
	_stage.add_child(_model)
	var big: Vector3 = hull.size
	# It fills the room it's drawn in one way or the other, and keeps its shape.
	var long := maxf(big.z, big.x * (T.ship.x as float) / (T.ship.y as float))
	_eye.size = long * 1.04
	_eye.position = Vector3(0.0, big.y + 50.0, 0.0)
	_eye.far = big.y * 2.0 + 200.0
	_stage.size = Vector2i(480, roundi(480.0 * (T.ship.y as float) / (T.ship.x as float)))
	_stage.render_target_update_mode = SubViewport.UPDATE_ONCE
