class_name Slip
extends Node3D
## Slipstreams (EVT-8). Here and there in open space is a loose field of knots, each going slowly round its middle, which only the visor
## shows (F2, Main). One shot, a bolt, sets off the knot it hits; a knot that's gone off arcs for a moment to any other near enough, and
## so on down the field, as far as they happen to be standing just then. Each knot that went off is a ripple where it was, which anyone
## can see: the ship that flies through one is carried faster for a while, and faster for each one more. Where the fields are depends only
## on the world's number (`field()`). This node (child of the space world) keeps what's lit and shows the ripples; `Visor` is what the
## visor draws on the glass. Tuning in `T`.

const T := {
	"cell": 3200.0,                  # a square of space this wide has one field, or none
	"chance": 0.75,                  # how often it has one
	"knots": Vector2i(6, 11),        # in a field
	"wide": Vector2(130.0, 600.0),   # how far from its field's middle a knot goes round,
	"round": Vector2(70.0, 150.0),   # and how many seconds once round takes
	"see": 5200.0,                   # how far off the visor shows a knot
	"clear": 1200.0,                 # how far from a planet, a moon or a station the visor works; no field is nearer one than this either
	"bolt": 3200.0,                  # m/s
	"hit": 45.0,                     # how near a knot's middle the bolt has to pass
	"reach": 270.0,                  # how far a knot that's gone off arcs to another,
	"link": 0.35,                    # how long after it went off it starts to,
	"hot": 2.6,                      # and for how many seconds it does
	"charge": 40.0,                  # seconds from one shot to the next
	"ripple": 110.0,                 # how near a ripple's middle the ship has to pass
	"lasts": 150.0,                  # seconds a ripple stays
	"gain": 0.3,                     # of its speed that each ripple flown through adds,
	"most": 4,                       # up to so many,
	"holds": 22.0,                   # for this long after the last of them,
	"eases": 0.25,                   # coming and going by this much a second
	"again": 180.0,                  # seconds until a field that's been set off has its knots again
}
const TINT := Color(0.55, 0.8, 1.0)

const LOOK := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fade = 1.0;
uniform vec3 tint : source_color = vec3(0.55, 0.8, 1.0);
void vertex() {
	// Facing whoever's looking, as big as it's been made.
	mat4 about = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	about = about * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * about;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	// Rings going outward from its middle, fainter toward its edge: one over another only adds.
	float d = length(UV - vec2(0.5)) * 2.0;
	float wave = sin(d * 30.0 - TIME * 4.0);
	float within = (1.0 - smoothstep(0.35, 1.0, d)) * smoothstep(0.0, 0.1, d);
	ALBEDO = tint;
	ALPHA = (pow(max(wave, 0.0), 4.0) * 0.5 + 0.06) * within * fade;
}
"""

static var _fields := {}       # each square's field, once it's been asked for
static var _of := -1           # and the world they're of

var clock := 0.0               # seconds this has run: where the knots are goes by it
var lit := {}                  # what's gone off: {[cell, i]: {at (where it was then, in the world), t (when), from (where the arc came from), used (flown through)}}
var back := {}                 # when each field that's been set off has its knots again: {cell: clock}
var bolt := {}                 # the shot, on its way: {at, vel, left (seconds)}
var wait := 0.0                # seconds until another
var level := 0                 # how many ripples are carrying the ship,
var held := 0.0                # for how much longer,
var mult := 1.0                # and what that makes of its speed just now
var near: Array = []           # the knots in sight that haven't gone off: [{cell, i, at}], as of the last step

var _rings: Array = []         # the ripples shown
var _look: Shader


## The field of one square of space: {at: its middle, knots: [{a, b (across its round, two ways), per (seconds once round), phase}]}, or {}.
static func field(cell: Vector2i) -> Dictionary:
	if _of != Galaxy.this_seed:
		_fields = {}
		_of = Galaxy.this_seed
	if _fields.has(cell):
		return _fields[cell]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Galaxy.this_seed, cell.x, cell.y, "slip"])
	var out := {}
	var mid := Vector3((cell.x + rng.randf_range(0.25, 0.75)) * T.cell, rng.randf_range(-90.0, 90.0), (cell.y + rng.randf_range(0.25, 0.75)) * T.cell)
	if rng.randf() < T.chance and clear_at(mid, T.clear + T.wide.y):
		out = {"at": mid, "knots": []}
		for i in rng.randi_range(T.knots.x, T.knots.y):
			var way := rng.randf() * TAU
			var far := rng.randf_range(T.wide.x, T.wide.y)
			out.knots.append({"a": Vector3(cos(way), rng.randf_range(-0.12, 0.12), sin(way)) * far,
				"b": Vector3(-sin(way), rng.randf_range(-0.12, 0.12), cos(way)) * far * rng.randf_range(0.45, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0),
				"per": rng.randf_range(T.round.x, T.round.y), "phase": rng.randf() * TAU})
	_fields[cell] = out
	return out


## Whether a place in the world is this far from every planet, moon and station.
static func clear_at(p: Vector3, by: float = T.clear) -> bool:
	if Galaxy.clearance(p) < by:
		return false
	for st in Galaxy.stations:
		if p.distance_to(st.world) - (st.radius as float) < by:
			return false
	return true


static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / T.cell), floori(p.z / T.cell))


## Where a knot of a field is at a time.
static func knot_at(f: Dictionary, i: int, t: float) -> Vector3:
	var k: Dictionary = f.knots[i]
	var w: float = TAU * t / (k.per as float) + (k.phase as float)
	return (f.at as Vector3) + (k.a as Vector3) * cos(w) + (k.b as Vector3) * sin(w)


## The knots within sight of a place that haven't gone off: [{cell, i, at}].
func about(p: Vector3) -> Array:
	var out: Array = []
	var here := cell_of(p)
	var span := ceili(T.see / T.cell)
	for dz in range(-span, span + 1):
		for dx in range(-span, span + 1):
			var cell := here + Vector2i(dx, dz)
			var f := field(cell)
			if f.is_empty() or (f.at as Vector3).distance_to(p) > T.see + T.wide.y:
				continue
			for i in f.knots.size():
				if lit.has([cell, i]):
					continue
				var at := knot_at(f, i, clock)
				if at.distance_to(p) <= T.see:
					out.append({"cell": cell, "i": i, "at": at})
	return out


## Whether there's a shot to take,
func loaded() -> bool:
	return wait <= 0.0 and bolt.is_empty()


## and taking it: from a place in the world, that way.
func fire(from: Vector3, way: Vector3) -> bool:
	if not loaded():
		return false
	bolt = {"at": from, "vel": way.normalized() * (T.bolt as float), "left": T.see / T.bolt + 0.3}
	wait = T.charge
	return true


## Whether a field's still going off: something's arcing, or the bolt's on its way.
func live() -> bool:
	if not bolt.is_empty():
		return true
	for key in lit:
		if clock - (lit[key].t as float) < T.link + T.hot:
			return true
	return false


## The ripples there are: [{at, t, used}].
func ripples() -> Array:
	return lit.values().filter(func(r): return not r.used)


## ship: where the player's ship is, in the world. Returns what happened: {hit} or {missed} for the bolt, {lit: how many more went off},
## {passed: how many ripples are carrying the ship now}.
func step(delta: float, ship: Vector3) -> Dictionary:
	var out := {}
	clock += delta
	wait = maxf(0.0, wait - delta)
	near = about(ship)
	if not bolt.is_empty():
		var was: Vector3 = bolt.at
		bolt.at = was + (bolt.vel as Vector3) * delta
		bolt.left -= delta
		for k in near:
			if Geometry3D.get_closest_point_to_segment(k.at, was, bolt.at).distance_to(k.at) < T.hit:
				_set_off(k, k.at)
				bolt = {}
				out.hit = true
				break
		if not bolt.is_empty() and bolt.left <= 0.0:
			bolt = {}
			out.missed = true
	# Whatever's arcing sets off what's come within its reach.
	var more := 0
	for key in lit.keys():
		var from: Dictionary = lit[key]
		var since: float = clock - (from.t as float)
		if since < T.link or since > T.link + T.hot:
			continue
		for k in near:
			if not lit.has([k.cell, k.i]) and (k.at as Vector3).distance_to(from.at) < T.reach:
				_set_off(k, from.at)
				more += 1
	if more > 0:
		out.lit = more
		near = near.filter(func(k): return not lit.has([k.cell, k.i]))
	# The ripples: flown through, and fading.
	for key in lit.keys():
		var r: Dictionary = lit[key]
		if not r.used and clock - (r.t as float) > T.link and ship.distance_to(r.at) < T.ripple:
			r.used = true
			level = mini(level + 1, T.most)
			held = T.holds
			out.passed = level
		if clock - (r.t as float) > T.lasts:
			r.used = true
	for cell in back.keys():
		if clock >= back[cell]:
			back.erase(cell)
			for key in lit.keys():
				if key[0] == cell:
					lit.erase(key)
	held = maxf(0.0, held - delta)
	if held <= 0.0:
		level = 0
	mult = move_toward(mult, 1.0 + T.gain * level, T.eases * delta)
	return out


func _set_off(k: Dictionary, from: Vector3) -> void:
	lit[[k.cell, k.i]] = {"at": k.at, "t": clock, "from": from, "used": false}
	back[k.cell] = clock + T.again


## Nothing's carrying the ship any more: it's landed, or gone where a stream can't follow.
func calm() -> void:
	level = 0
	held = 0.0
	mult = 1.0
	bolt = {}


## A new world, or a new start in this one.
func clear() -> void:
	calm()
	lit = {}
	back = {}
	wait = 0.0
	near = []


func _ready() -> void:
	_look = Shader.new()
	_look.code = LOOK


## ship: the player's ship, in the space world's own coordinates; origin: where those start in the world. Returns what `step` does.
func update(delta: float, ship: Vector3, origin: Vector3, on: bool) -> Dictionary:
	var out := step(delta, ship + origin) if on else {}
	var shown := ripples() if on else []
	while _rings.size() < shown.size():
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		var look := ShaderMaterial.new()
		look.shader = _look
		quad.material = look
		var node := MeshInstance3D.new()
		node.mesh = quad
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_rings.append(node)
	for i in _rings.size():
		var node: MeshInstance3D = _rings[i]
		node.visible = i < shown.size()
		if not node.visible:
			continue
		var r: Dictionary = shown[i]
		var age: float = clock - (r.t as float)
		node.position = r.at   # the space world's own places are the world's: it's the space world that's moved
		node.scale = Vector3.ONE * (T.ripple as float) * 2.0 * smoothstep(0.0, 1.2, age)
		((node.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("fade", smoothstep(0.0, 1.0, age) * (1.0 - smoothstep(T.lasts - 8.0, T.lasts, age)))
	return out


## The symbol on the visor's button (Cockpit.part): ripples, going out.
static func symbol(on: CanvasItem, r: Rect2, lit_up: bool) -> void:
	var shade := Color(Device.CYAN, 0.9 if lit_up else 0.35)
	var c := r.get_center()
	on.draw_circle(c, 2.5, shade)
	for k in 3:
		on.draw_arc(c, 6.0 + 5.0 * k, 0.0, TAU, 24, Color(shade, shade.a * (1.0 - 0.28 * k)), 1.5, true)


## What the visor shows on the glass: the knots, which way the one under the reticle would arc now, the bolt, and a field going off.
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
		var aimed := {}
		var spots := {}
		for k in slip.near:
			var got := _on_glass(k.at, from)
			if got.is_empty():
				continue
			var p: Vector2 = got[0]
			var big := clampf((T.hit as float) * (got[1] as float), 3.5, 60.0)
			spots[[k.cell, k.i]] = p
			var beat := 0.75 + 0.25 * sin(slip.clock * 3.0 + float(k.i))
			draw_circle(p, big, Color(TINT, 0.16 * beat))
			draw_arc(p, big, 0.0, TAU, 28, Color(TINT, 0.85 * beat), 1.5, true)
			draw_circle(p, maxf(1.5, big * 0.18), Color(1.0, 1.0, 1.0, 0.9))
			if p.distance_to(mid) < big + 14.0 and (aimed.is_empty() or p.distance_to(mid) < (spots[[aimed.cell, aimed.i]] as Vector2).distance_to(mid)):
				aimed = k
		# The one under the reticle: what it would arc to first, were it set off now.
		if not aimed.is_empty():
			for k in slip.near:
				if not is_same(k, aimed) and spots.has([k.cell, k.i]) and (k.at as Vector3).distance_to(aimed.at) < T.reach:
					draw_dashed_line(spots[[aimed.cell, aimed.i]], spots[[k.cell, k.i]], Color(TINT, 0.6), 1.0, 5.0)
		# What's gone off, and the arcs that did it.
		for key in slip.lit:
			var r: Dictionary = slip.lit[key]
			var since: float = slip.clock - (r.t as float)
			if since > T.link + T.hot + 1.0:
				continue
			var got := _on_glass(r.at, from)
			if got.is_empty():
				continue
			var glow := 1.0 - smoothstep(T.link + T.hot, T.link + T.hot + 1.0, since)
			var big := clampf((T.hit as float) * (got[1] as float), 3.5, 60.0) * (1.0 + 0.6 * smoothstep(0.0, 0.5, since))
			draw_circle(got[0], big, Color(1.0, 1.0, 1.0, 0.35 * glow))
			draw_arc(got[0], big, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, glow), 2.0, true)
			var source := _on_glass(r.from, from)
			if not source.is_empty() and since < 0.8 and not (r.from as Vector3).is_equal_approx(r.at):
				draw_line(source[0], got[0], Color(1.0, 1.0, 1.0, 1.0 - since / 0.8), 2.0, true)
		if not slip.bolt.is_empty():
			var head := _on_glass(slip.bolt.at, from)
			var tail := _on_glass((slip.bolt.at as Vector3) - (slip.bolt.vel as Vector3) * 0.05, from)
			if not head.is_empty() and not tail.is_empty():
				draw_line(tail[0], head[0], Color(1.0, 1.0, 1.0), 2.5, true)
