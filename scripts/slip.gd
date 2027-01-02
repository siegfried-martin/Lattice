class_name Slip
extends Node3D
## Slipstreams (EVT-8). Scattered through open space are knots, which only the visor shows (F2, Main), and each only some of the time:
## it comes and goes to a beat of its own. There's one shot: the knot that's there under the crosshair when the button's pressed opens
## rips in space ahead of the ship, along the way it's going but not in a line, so each has to be steered for. A ship that flies through
## one is carried faster for a while, and faster for each one more. A knot opens one to three of them, which is its own and is seen on
## it, and the ones that open more are there for less of the time; a better visor (Fittings.INSIDE's `visor`) opens more from any.
## Where the knots are depends only on the world's number (`knots()`). This node (child of the space world) keeps what's open and shows
## the rips; `Visor` is what the visor draws on the glass. Tuning in `T`.

const T := {
	"cell": 1600.0,                  # a square of space this wide has
	"knots": Vector2i(1, 3),         # so many knots,
	"deep": 220.0,                   # this far over or under the plane at the most
	"gives": [0.5, 0.33, 0.17],      # how many of them open one rip, two, three
	"there": [3.6, 2.4, 1.4],        # seconds such a knot is there each time it comes,
	"per": Vector2(7.0, 13.0),       # seconds from one coming to the next,
	"fades": 0.5,                    # and how long it takes to come, and to go
	"faint": 0.15,                   # how much of it has to be there to be hit
	"see": 4200.0,                   # how far off the visor shows a knot
	"clear": 1200.0,                 # how far from a planet, a moon or a station the visor works; no knot is nearer one than this, and no rip opens nearer
	"hit": 45.0,                     # how near a knot's middle the shot has to pass, in metres,
	"aim": 0.014,                    # or, for one far off, in radians
	"charge": 40.0,                  # seconds from one shot to the next
	"lead": Vector2(700.0, 10.0),    # how far ahead the first rip opens: metres at the least, and seconds at the ship's top speed
	"gap": Vector2(600.0, 8.0),      # and from each to the next, the same way
	"off": Vector2(130.0, 280.0),    # how far to one side of the ship's way a rip is,
	"rise": 60.0,                    # and over or under it, at the most
	"rip": 110.0,                    # how near a rip's middle the ship has to pass
	"lasts": 120.0,                  # seconds a rip stays
	"gain": 0.3,                     # of its speed that each rip flown through adds,
	"most": 5,                       # up to so many (and a shot opens no more than that),
	"holds": 22.0,                   # for this long after the last of them,
	"eases": 0.25,                   # coming and going by this much a second
	"again": 120.0,                  # seconds until a knot that's been hit is there again
}
const TINT := Color(0.55, 0.8, 1.0)

const LOOK := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fade = 1.0;
uniform float look = 0.0;
uniform vec3 tint : source_color = vec3(0.55, 0.8, 1.0);
float rnd(float n) {
	return fract(sin(n * 127.1 + look * 311.7) * 43758.5453);
}
// A line that turns sharply every so often: between one turn and the next it's straight.
float zig(float x, float k) {
	float i = floor(x);
	return mix(rnd(i + k * 57.0), rnd(i + 1.0 + k * 57.0), fract(x)) - 0.5;
}
void vertex() {
	// Facing whoever's looking, as big as it's been made.
	mat4 about = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	about = about * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * about;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	// A rip: cracks going out from its middle every which way, each its own length, none of them straight. Thin however far off.
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float px = length(fwidth(p));
	float bright = 0.0;
	float haze = 0.0;
	for (int i = 0; i < 11; i++) {
		float k = float(i);
		float way = rnd(k) * 6.2832;
		float far = mix(0.28, 1.0, rnd(k + 20.0) * rnd(k + 33.0)) * (0.93 + 0.07 * sin(TIME * (0.6 + rnd(k + 40.0) * 1.7) + k));
		vec2 u = vec2(cos(way), sin(way));
		float along = dot(p, u);
		if (along <= 0.0 || along >= far) {
			continue;
		}
		float across = dot(p, vec2(-u.y, u.x)) - zig(along * 11.0 + k * 3.0, k) * 0.13 * smoothstep(0.0, 0.12, along);
		float left = 1.0 - along / far;
		float thick = max(0.011 * left, px * 0.75);
		bright = max(bright, (1.0 - smoothstep(thick * 0.4, thick, abs(across))) * (0.35 + 0.65 * left));
		haze += exp(-across * across / 0.0035) * left * left * 0.09;
	}
	float d = length(p);
	float core = exp(-d * d * 260.0);
	float flick = 0.9 + 0.1 * sin(TIME * 9.0 + look * 40.0);
	ALBEDO = mix(tint, vec3(1.0), clamp(bright * 0.7 + core, 0.0, 1.0));
	ALPHA = clamp(bright * flick + haze + core, 0.0, 1.0) * fade;
}
"""

static var _knots := {}        # each square's knots, once they've been asked for
static var _of := -1           # and the world they're of

var clock := 0.0               # seconds this has run: which knots are there goes by it
var spent := {}                # the knots that have been hit, and when each is there again: {[cell, i]: clock}
var rips: Array = []           # what's open: [{at (in the world), t (when it opened), used (flown through), look}]
var shot := {}                 # the last shot, for the glass: {t, at, hit}
var shots := 0                 # how many there have been
var wait := 0.0                # seconds until another
var more := 0                  # how many more rips a shot opens than its knot gives: the visor's (Main)
var level := 0                 # how many rips are carrying the ship,
var held := 0.0                # for how much longer,
var mult := 1.0                # and what that makes of its speed just now
var near: Array = []           # the knots in sight that haven't been hit: [{cell, i, at, gives, show}], as of the last step

var _marks: Array = []         # the rips shown
var _look: Shader


## The knots of one square of space: [{at, gives (how many rips it opens), per (seconds from one coming to the next), phase}].
static func knots(cell: Vector2i) -> Array:
	if _of != Galaxy.this_seed:
		_knots = {}
		_of = Galaxy.this_seed
	if _knots.has(cell):
		return _knots[cell]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Galaxy.this_seed, cell.x, cell.y, "slip"])
	var out: Array = []
	for i in rng.randi_range(T.knots.x, T.knots.y):
		var at := Vector3((cell.x + rng.randf()) * T.cell, rng.randf_range(-T.deep, T.deep), (cell.y + rng.randf()) * T.cell)
		var roll := rng.randf()
		var per := rng.randf_range(T.per.x, T.per.y)
		var k := {"at": at, "gives": 1 if roll < T.gives[0] else 2 if roll < T.gives[0] + T.gives[1] else 3, "per": per, "phase": rng.randf() * per}
		if clear_at(at):
			out.append(k)
	_knots[cell] = out
	return out


## Whether a place in the world is this far from every planet, moon and station.
static func clear_at(p: Vector3, by: float = T.clear) -> bool:
	if Galaxy.clearance(p) < by:
		return false
	for st in Galaxy.stations:
		if p.distance_to(st.world) - (st.radius as float) < by:
			return false
	return true


## Whether a rip can open there for a ship coming from `from`: only in empty space, as the visor works only there, and not behind a
## planet or a moon.
static func open_to(from: Vector3, at: Vector3) -> bool:
	if not clear_at(at):
		return false
	for b in Galaxy.bodies:
		if b != null and Geometry3D.get_closest_point_to_segment(b.world, from, at).distance_to(b.world) < (b.radius as float):
			return false
	return true


static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / T.cell), floori(p.z / T.cell))


## How much of a knot is there at a time, 0 to 1: it comes, stays a while, and goes, and then there's nothing of it until it comes again.
static func there(k: Dictionary, t: float) -> float:
	var u := fposmod(t + (k.phase as float), k.per)
	var long: float = T.there[(k.gives as int) - 1]
	return 0.0 if u >= long else clampf(minf(u, long - u) / T.fades, 0.0, 1.0)


## The knots within sight of a place that haven't been hit, there just now or not: [{cell, i, at, gives, show}].
func about(p: Vector3) -> Array:
	var out: Array = []
	var here := cell_of(p)
	var span := ceili(T.see / T.cell)
	for dz in range(-span, span + 1):
		for dx in range(-span, span + 1):
			var cell := here + Vector2i(dx, dz)
			var ks := knots(cell)
			for i in ks.size():
				var k: Dictionary = ks[i]
				if not spent.has([cell, i]) and (k.at as Vector3).distance_to(p) <= T.see:
					out.append({"cell": cell, "i": i, "at": k.at, "gives": k.gives, "show": there(k, clock)})
	return out


## Whether there's a shot to take,
func loaded() -> bool:
	return wait <= 0.0


## and taking it: from a place in the world, that way. It's there at once. course: {at: where the ship is in the world, way: which
## way it's going, speed: its top speed}. Returns {} with no shot to take, and otherwise {hit, opened: how many rips}. A hit with no
## empty space ahead for even one rip opens none, and the shot's kept.
func fire(from: Vector3, way: Vector3, course: Dictionary) -> Dictionary:
	if not loaded():
		return {}
	way = way.normalized()
	var best := {}
	var nearest := INF
	for k in near:
		var to: Vector3 = (k.at as Vector3) - from
		var along := to.dot(way)
		if (k.show as float) < T.faint or along <= 0.0:
			continue
		var by := (to - way * along).length() / maxf(T.hit, along * (T.aim as float))
		if by < 1.0 and by < nearest:
			nearest = by
			best = k
	shots += 1
	var opened := 0 if best.is_empty() else _open(best, course)
	if not best.is_empty() and opened == 0:
		return {"hit": true, "opened": 0}
	wait = T.charge
	shot = {"t": clock, "at": best.at if not best.is_empty() else from + way * (T.see as float), "hit": not best.is_empty()}
	if best.is_empty():
		return {"hit": false, "opened": 0}
	spent[[best.cell, best.i]] = clock + T.again
	near.erase(best)
	return {"hit": true, "opened": opened}


## A knot's rips, ahead of the ship: each further on than the last, and each off to one side of its way, so none is reached by
## flying straight on. Where they are goes by the knot and by how many shots there have been, and nothing else.
func _open(k: Dictionary, course: Dictionary) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Galaxy.this_seed, k.cell.x, k.cell.y, k.i, shots])
	var way: Vector3 = (course.way as Vector3).normalized()
	var side := way.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	var up := side.cross(way).normalized()
	var speed: float = course.get("speed", 0.0)
	var first := maxf(T.lead.x, speed * (T.lead.y as float))
	var gap := maxf(T.gap.x, speed * (T.gap.y as float))
	var turn := 1.0 if rng.randf() < 0.5 else -1.0
	var opened := 0
	var from: Vector3 = course.at
	for j in mini((k.gives as int) + more, T.most):
		var across := rng.randf_range(T.off.x, T.off.y) * turn
		var over := up * rng.randf_range(-T.rise, T.rise)
		turn = turn if rng.randf() < 0.3 else -turn   # to one side and then, more often than not, the other
		var mid: Vector3 = (course.at as Vector3) + way * (first + gap * j)
		var at := mid + side * across + over
		if not open_to(from, at):
			at = mid - side * across + over
			if not open_to(from, at):
				break   # there's something in the way from here on
		from = at
		rips.append({"at": at, "t": clock + 0.25 * j, "used": false, "look": rng.randf() * 100.0})
		opened += 1
	return opened


## ship: where the player's ship is, in the world. Returns {passed: how many rips are carrying the ship now} when it's through another.
func step(delta: float, ship: Vector3) -> Dictionary:
	var out := {}
	clock += delta
	wait = maxf(0.0, wait - delta)
	for key in spent.keys():
		if clock >= spent[key]:
			spent.erase(key)
	near = about(ship)
	for r in rips:
		if clock - (r.t as float) > 0.3 and ship.distance_to(r.at) < T.rip:
			r.used = true
			level = mini(level + 1, T.most)
			held = T.holds
			out.passed = level
	rips = rips.filter(func(r): return not r.used and clock - (r.t as float) < T.lasts)
	held = maxf(0.0, held - delta)
	if held <= 0.0:
		level = 0
	mult = move_toward(mult, 1.0 + T.gain * level, T.eases * delta)
	return out


## Nothing's carrying the ship any more: it's landed, or gone where a stream can't follow.
func calm() -> void:
	level = 0
	held = 0.0
	mult = 1.0


## A new world, or a new start in this one.
func clear() -> void:
	calm()
	spent = {}
	rips = []
	shot = {}
	wait = 0.0
	near = []


func _ready() -> void:
	_look = Shader.new()
	_look.code = LOOK


## ship: the player's ship, in the space world's own coordinates; origin: where those start in the world. Returns what `step` does.
func update(delta: float, ship: Vector3, origin: Vector3, on: bool) -> Dictionary:
	var out := step(delta, ship + origin) if on else {}
	var shown: Array = rips.filter(func(r): return clock >= (r.t as float)) if on else []
	while _marks.size() < shown.size():
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		var look := ShaderMaterial.new()
		look.shader = _look
		quad.material = look
		var node := MeshInstance3D.new()
		node.mesh = quad
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_marks.append(node)
	for i in _marks.size():
		var node: MeshInstance3D = _marks[i]
		node.visible = i < shown.size()
		if not node.visible:
			continue
		var r: Dictionary = shown[i]
		var age: float = clock - (r.t as float)
		var look: ShaderMaterial = (node.mesh as QuadMesh).material
		node.position = r.at   # the space world's own places are the world's: it's the space world that's moved
		node.scale = Vector3.ONE * (T.rip as float) * 2.6 * (0.25 + 0.75 * smoothstep(0.0, 0.5, age))
		look.set_shader_parameter("look", r.look)
		look.set_shader_parameter("fade", smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(T.lasts - 8.0, T.lasts, age)))
	return out


## The symbol on the visor's button (Cockpit.part): a rip, its cracks going out from the middle.
static func symbol(on: CanvasItem, r: Rect2, lit_up: bool) -> void:
	var shade := Color(Device.CYAN, 0.9 if lit_up else 0.35)
	var c := r.get_center()
	var reach := minf(r.size.x, r.size.y) * 0.5
	for i in 7:
		var way: float = TAU * (float(i) + ([0.1, -0.15, 0.2, 0.0, -0.2, 0.15, -0.05][i] as float)) / 7.0 - 0.4
		var far: float = reach * [1.0, 0.55, 0.8, 0.45, 0.95, 0.6, 0.75][i]
		var bend := c + Vector2.from_angle(way + 0.28 * (1.0 if i % 2 == 0 else -1.0)) * far * 0.5
		on.draw_polyline(PackedVector2Array([c, bend, c + Vector2.from_angle(way) * far]), Color(shade, shade.a * (0.6 + 0.4 * far / reach)), 1.2, true)
	on.draw_circle(c, 1.8, shade)


## What the visor shows on the glass: the knots that are there just now, each with a line through it for every rip it would open,
## the one under the crosshair marked, and the shot.
class Visor extends Control:
	var slip: Slip
	var eye: Camera3D
	var origin := Callable()   # () -> where the scene's coordinates start in the world

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		z_index = -2   # under the cockpit's frame: it's the glass that's tinted
		visible = false

	func _process(_delta: float) -> void:
		if visible:
			queue_redraw()

	## Where a place in the world is on the glass, and how many pixels a metre there is; or nothing, behind the eye.
	func _on_glass(world: Vector3, from: Vector3) -> Array:
		var here := world - from
		if eye.is_position_behind(here):
			return []
		var far := maxf(eye.global_position.distance_to(here), 1.0)
		return [eye.unproject_position(here), size.y * 0.5 / tan(deg_to_rad(eye.fov) * 0.5) / far]

	func _draw() -> void:
		if slip == null or eye == null or not origin.is_valid():
			return
		var from: Vector3 = origin.call()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.2, 0.32, 0.3))
		var mid := size * 0.5
		var wide := (T.aim as float) * size.y * 0.5 / tan(deg_to_rad(eye.fov) * 0.5)   # how near the crosshair a far one has to be, on the glass
		var aimed := Vector2.INF
		var room := 0.0
		for k in slip.near:
			var show: float = k.show
			if show <= 0.0:
				continue
			var got := _on_glass(k.at, from)
			if got.is_empty():
				continue
			var p: Vector2 = got[0]
			var big := clampf(maxf((T.hit as float) * (got[1] as float), wide), 6.0, 70.0)
			var n := mini((k.gives as int) + slip.more, T.most)
			draw_circle(p, big * 0.55, Color(TINT, 0.07 * show))
			for j in n:
				var arm := Vector2.from_angle(slip.clock * 0.35 + float(k.i) * 1.7 + PI * j / n) * (big * 0.8 + 3.0)
				draw_line(p - arm, p + arm, Color(TINT.lerp(Color.WHITE, 0.35), 0.8 * show), 1.0, true)
			draw_circle(p, 1.6, Color(1.0, 1.0, 1.0, show))
			if show >= T.faint and p.distance_to(mid) < big and p.distance_to(mid) < aimed.distance_to(mid):
				aimed = p
				room = big
		# The one under the crosshair: its corners.
		if aimed != Vector2.INF:
			for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var corner: Vector2 = aimed + c * (room + 5.0)
				draw_polyline(PackedVector2Array([corner - Vector2(c.x * 7.0, 0.0), corner, corner - Vector2(0.0, c.y * 7.0)]), Color(1.0, 1.0, 1.0, 0.8), 1.0, true)
		# The shot: there at once, and gone in a moment.
		var since: float = slip.clock - (slip.shot.get("t", -10.0) as float)
		if since < 0.3:
			var left := 1.0 - since / 0.3
			var to := _on_glass(slip.shot.at, from)
			var end: Vector2 = to[0] if not to.is_empty() else mid
			draw_line(Vector2(mid.x, size.y), end, Color(1.0, 1.0, 1.0, 0.7 * left), 1.5, true)
			if slip.shot.hit:
				for i in 9:
					var way := float(i) * 2.399 + 0.5
					var far := (14.0 + 26.0 * fposmod(float(i) * 0.618, 1.0)) * (0.4 + 0.6 * since / 0.3)
					draw_polyline(PackedVector2Array([end, end + Vector2.from_angle(way + 0.3) * far * 0.5, end + Vector2.from_angle(way) * far]), Color(1.0, 1.0, 1.0, left), 1.2, true)
