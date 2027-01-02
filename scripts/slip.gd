class_name Slip
extends Node3D
## Slipstreams (EVT-8). Now and then, out in empty space, wild Lattice energy breaks through ahead of the player: one to three small
## portals near the way they're going, each a little to one side of it, so that each takes a little steering and none takes them off
## their course. A ship that flies through one is carried faster for a while, and faster for each one more. Nothing's done to get them:
## they're met as the ship flies, as things found under way are (Events). This node (child of the space world) keeps what's open and
## what's carrying the ship, and shows the portals: the Lattice's own gates' swirl, in a round shape that won't keep still.
## Tuning in `T`; its seconds are the game's clock's (it runs at Galaxy.GAME_SPEED).

const T := {
	"first": 40.0,                   # seconds under way in empty space before the first lot,
	"every": Vector2(60.0, 120.0),   # and from one lot being gone to the next
	"lot": [0.5, 0.33, 0.17],        # how many lots have one portal, two, three
	"clear": 1200.0,                 # none this near a planet, a moon or a station
	"lead": Vector2(900.0, 12.0),    # how far ahead the first opens: metres at the least, and seconds at the ship's speed
	"gap": Vector2(600.0, 7.0),      # and from each to the next, the same way
	"off": Vector2(70.0, 150.0),     # how far to one side of the ship's way a portal's middle is: further than it's wide, so none is flown through by flying straight on,
	"rise": 40.0,                    # and over or under it, at the most
	"wide": 60.0,                    # from a portal's middle to its edge: the ship has to pass this near
	"lasts": 120.0,                  # seconds a portal stays,
	"behind": 400.0,                 # or until it's this far behind the ship
	"gain": 0.3,                     # of its speed that each portal flown through adds,
	"most": 3,                       # up to so many,
	"holds": 22.0,                   # for this long after the last of them,
	"eases": 0.25,                   # coming and going by this much a second
}
const TINT := GateBuilder.ON_TINT   # the Lattice's own, as on the gates onto it

# The swirl is the gates' (portal.gdshader), brighter: a gate's fills the view, and this is seen from a long way off. Its edge is a
# circle that's never quite one.
const LOOK := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fade = 1.0;
uniform float look = 0.0;
uniform vec3 tint : source_color = vec3(0.55, 0.9, 0.6);
void vertex() {
	// Facing whoever's looking, as big as it's been made.
	mat4 about = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	about = about * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * about;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	// How far out its edge is that way, just now: 0.8 of the way to the quad's, give or take.
	float edge = 0.8 + 0.065 * sin(a * 3.0 + TIME * 0.8 + look) + 0.045 * sin(a * 5.0 - TIME * 1.2 + look * 1.7) + 0.025 * sin(a * 8.0 + TIME * 1.9 - look * 0.6);
	float q = r / edge;
	float sw = sin(a * 4.0 + log(r + 0.01) * 6.0 - TIME * 1.5) * 0.5 + 0.5;
	float inside = 1.0 - smoothstep(0.82, 1.0, q);
	float rim = smoothstep(0.6, 0.95, q) * inside;   // a little brighter toward the edge, and gone at it: no line round it
	float haze = exp(-max(q - 0.9, 0.0) * 9.0) * 0.05 * (1.0 - inside);
	// The arms of the swirl stand out from what's between them, which is nearly nothing: it's seen through, as a gate's is.
	ALBEDO = tint * ((0.05 + pow(sw, 1.7) * 0.62 * (0.2 + r) + smoothstep(0.55, 0.0, r) * 0.3) * inside + rim * 0.1 + haze) * fade;
}
"""

var clock := 0.0               # seconds this has run
# The portals there are: [{at (in the world), way (the ship's, when it opened), t (when it's there from), look, for (whose lot it's in)}].
# Whoever flies through one is carried by it, whoever it opened for (NET-7).
var open: Array = []
var lots := 0                  # how many lots have opened
# Who's flying -> {level: how many portals are carrying their ship, held: for how much longer, mult: what that makes of its speed just now,
# wait: seconds to the next lot ahead of them}. One who's no longer flying isn't carried any more.
var riders := {}
var whose := 0                 # which of them this game's own ship is: what's below is theirs
var level: int:
	get: return rider(whose).level
	set(now): rider(whose).level = now
var held: float:
	get: return rider(whose).held
	set(now): rider(whose).held = now
var mult: float:
	get: return rider(whose).mult
	set(now): rider(whose).mult = now
var rng := RandomNumberGenerator.new()

var _wait: float:
	get: return rider(whose).wait
	set(now): rider(whose).wait = now
var _marks: Array = []         # the portals shown
var _look: Shader


func _init() -> void:
	rng.randomize()


func rider(id: int) -> Dictionary:
	return riders.get_or_add(id, {"level": 0, "held": 0.0, "mult": 1.0, "wait": T.first})


## Whether a place in the world is this far from every planet, moon and station.
static func clear_at(p: Vector3, by: float = T.clear) -> bool:
	if Galaxy.clearance(p) < by:
		return false
	for st in Galaxy.stations:
		if p.distance_to(st.world) - (st.radius as float) < by:
			return false
	return true


## Whether a portal can open there for a ship coming from `from`: only in empty space, and not behind a planet or a moon.
static func open_to(from: Vector3, at: Vector3) -> bool:
	if not clear_at(at):
		return false
	for b in Galaxy.bodies:
		if b != null and Geometry3D.get_closest_point_to_segment(b.world, from, at).distance_to(b.world) < (b.radius as float):
			return false
	return true


## A lot of portals, ahead of a ship at a place in the world going at vel: each further on than the last, and each off to one side of
## its way. n: how many, for a tour or a test; by chance if left out. whom: whose lot it is. Returns how many opened: fewer, or none, with
## something in the way.
func start(ship: Vector3, vel: Vector3, n := 0, whom := whose) -> int:
	if vel.length() < 1.0:
		return 0
	if n <= 0:
		var roll := rng.randf()
		n = 1 if roll < T.lot[0] else 2 if roll < T.lot[0] + T.lot[1] else 3
	var way := vel.normalized()
	var side := way.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	var up := side.cross(way).normalized()
	var first := maxf(T.lead.x, vel.length() * (T.lead.y as float))
	var gap := maxf(T.gap.x, vel.length() * (T.gap.y as float))
	var turn := 1.0 if rng.randf() < 0.5 else -1.0
	var opened := 0
	var from := ship
	for j in n:
		var across := rng.randf_range(T.off.x, T.off.y) * turn
		var over := up * rng.randf_range(-T.rise, T.rise)
		turn = turn if rng.randf() < 0.3 else -turn   # to one side and then, more often than not, the other
		var mid := ship + way * (first + gap * j)
		var at := mid + side * across + over
		if not open_to(from, at):
			at = mid - side * across + over
			if not open_to(from, at):
				break   # there's something in the way from here on
		from = at
		open.append({"at": at, "way": way, "t": clock + 0.4 * j, "look": rng.randf() * 100.0, "for": whom})
		opened += 1
	if opened > 0:
		lots += 1
	return opened


## ship: where this game's own ship is, in the world, and vel which way it's going. Returns {passed: how many portals are carrying the
## ship now} when it's through another. Draws nothing.
func step(delta: float, ship: Vector3, vel: Vector3) -> Dictionary:
	return step_all(delta, [{"id": whose, "pos": ship, "vel": vel}]).get(whose, {})


## flyers: who's flying here, as the space world has them (NET-7). Each has lots opened ahead of them on a wait of their own, and is
## carried by the portals they fly through themselves. Returns who -> {passed}, for those through another. Draws nothing.
func step_all(delta: float, flyers: Array) -> Dictionary:
	var out := {}
	clock += delta
	var at := {}
	for f in flyers:
		at[f.id] = f.pos
	var had := {}
	var left: Array = []
	for p in open:
		had[p.for] = true
		var through := -1
		if clock >= (p.t as float):
			for f in flyers:
				if ((p.at as Vector3) - (f.pos as Vector3)).length() < T.wide:
					through = f.id
					break
		if through != -1:
			var r := rider(through)
			r.level = mini(r.level + 1, T.most)
			r.held = T.holds
			out[through] = {"passed": r.level}
		# It stays for as long as it lasts, or until whoever it opened for has left it behind.
		elif clock - (p.t as float) < T.lasts and (not at.has(p.for) or ((p.at as Vector3) - (at[p.for] as Vector3)).dot(p.way) > -(T.behind as float)):
			left.append(p)
	open = left
	for f in flyers:
		if open.any(func(p): return p.for == f.id):
			continue
		var r := rider(f.id)
		if had.has(f.id):
			r.wait = rng.randf_range(T.every.x, T.every.y)
		elif (f.vel as Vector3).length() > 5.0:
			r.wait -= delta
			if r.wait <= 0.0 and start(f.pos, f.vel, 0, f.id) == 0:
				r.wait = 10.0   # not here: further on, perhaps
	for id in riders.keys():
		if not at.has(id):
			riders.erase(id)
			continue
		var r: Dictionary = riders[id]
		r.held = maxf(0.0, r.held - delta)
		if r.held <= 0.0:
			r.level = 0
		r.mult = move_toward(r.mult, 1.0 + T.gain * r.level, T.eases * delta)
	return out


## Nothing's carrying the ship any more: it's landed, or gone where a stream can't follow.
func calm() -> void:
	level = 0
	held = 0.0
	mult = 1.0


## A new world, or a new start in this one.
func clear() -> void:
	riders = {}
	open = []


func _ready() -> void:
	_look = Shader.new()
	_look.code = LOOK


## flyers: who's flying here, as the space world has them. Returns what `step_all` does.
func update(delta: float, flyers: Array, on: bool) -> Dictionary:
	var out := step_all(delta, flyers) if on else {}
	var shown: Array = open.filter(func(p): return clock >= (p.t as float)) if on else []
	while _marks.size() < shown.size():
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		var look := ShaderMaterial.new()
		look.shader = _look
		look.set_shader_parameter("tint", TINT)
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
		var p: Dictionary = shown[i]
		var age: float = clock - (p.t as float)
		var look: ShaderMaterial = (node.mesh as QuadMesh).material
		node.position = p.at   # the space world's own places are the world's: it's the space world that's moved
		node.scale = Vector3.ONE * (T.wide as float) * 2.5 * (0.2 + 0.8 * smoothstep(0.0, 1.2, age))   # its edge is 0.8 of the way out
		look.set_shader_parameter("look", p.look)
		look.set_shader_parameter("fade", smoothstep(0.0, 0.8, age) * (1.0 - smoothstep(T.lasts - 8.0, T.lasts, age)))
	return out
