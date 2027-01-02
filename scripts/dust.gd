class_name Dust
extends Node3D
## Dust in open space (EVT-7): now and then, out in empty space, there's a field of it on the player's way, as things found under way
## are (Events): one at a time, put ahead of them, and gone once it's left behind. In one there's more drifting by for the trawl, black
## and gold both (Trawl), and the trawl's button glows (Main). This node (child of the space world) keeps the field there is and shows
## what's seen of it out of the window: a few motes round the camera, more toward its middle. It's nowhere on the map. Tuning in `T`.

const T := {
	"first": 90.0,                     # seconds of the game's clock under way in open space before the first field (it runs at Galaxy.GAME_SPEED),
	"every": 360.0,                    # and about this long from one being left behind to the next,
	"empty": 2.0,                      # which goes this many times as fast in a sector with nothing in it
	"ahead": Vector2(2200.0, 3600.0),  # how far ahead of the player a field's near edge is when it's put there
	"aside": 0.55,                     # how far off their course its middle is at the most, of its own width: flying on goes through it
	"wide": Vector2(1200.0, 2200.0),   # from its middle to its edge
	"thick": Vector2(0.6, 1.0),        # how thick it is at its middle; it thins to nothing at its edge
	"clear": 5000.0,                   # none this near a planet, a moon or a station, from its edge,
	"rocks": 1500.0,                   # or this near a cluster of asteroids
	"left": 5000.0,                    # it's gone once the player's this far beyond its edge
	"glow": 0.05,                      # how thick it has to be where the player is for the trawl's button to glow
	"motes": 500,                      # round the camera, in a box
	"span": 260.0,                     # this wide: one in twenty or so is in sight at once
	"mote": 0.4,                       # how big one is, in metres
}
const TINT := Color(0.95, 0.82, 0.55)

# Each mote has a home in a box that repeats, so it stays where it is in the world as the camera goes by. The shader puts it there, and
# turns it to face the camera: nothing's done for each of them here.
const LOOK := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 eye;          // the camera, in the world
uniform vec3 eye_here;     // and in the scene
uniform float span = 260.0;
uniform float amount = 0.0;
uniform float size = 0.4;
uniform vec3 tint : source_color = vec3(0.95, 0.82, 0.55);
varying float fade;
void vertex() {
	vec3 off = mod(INSTANCE_CUSTOM.xyz * span - eye, vec3(span)) - vec3(span * 0.5);
	float far = length(off);
	fade = amount * (1.0 - smoothstep(span * 0.3, span * 0.5, far)) * smoothstep(3.0, 14.0, far) * (0.5 + 0.5 * INSTANCE_CUSTOM.a);
	vec4 at = VIEW_MATRIX * vec4(eye_here + off, 1.0);
	at.xy += VERTEX.xy * size * (0.6 + 0.8 * INSTANCE_CUSTOM.a);
	POSITION = PROJECTION_MATRIX * at;
}
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = tint;
	ALPHA = fade * (1.0 - smoothstep(0.2, 1.0, d));
}
"""

var field := {}                # the one there is: {at (its middle, in the world), r, thick}
var here := 0.0                # how thick it is where the player is, 0 to 1
var rng := RandomNumberGenerator.new()
var _wait: float = T.first
var _motes: MultiMesh
var _look: ShaderMaterial
var _seen := 0.0               # how thick it's drawn now: it comes and goes slowly


func _init() -> void:
	rng.randomize()


## Whether a field this wide could be at a place in the world: well clear of every planet, moon, station and cluster of asteroids.
static func open_at(p: Vector3, r: float) -> bool:
	if Galaxy.clearance(p) < T.clear + r:
		return false
	for st in Galaxy.stations:
		if p.distance_to(st.world) - (st.radius as float) < T.clear + r:
			return false
	for cl in Galaxy.clusters:
		if p.distance_to(cl.center) < (cl.extent as float) + T.rocks + r:
			return false
	return true


## How thick the dust is at a place in the world, from 0 to 1.
func at(p: Vector3) -> float:
	if field.is_empty():
		return 0.0
	return (field.thick as float) * (1.0 - smoothstep(0.3, 1.0, p.distance_to(field.at) / (field.r as float)))


## A field, ahead of someone going that way. False if it can't be there. For tours and tests as well.
## far: where in the range of places it's put, 0 the nearest and 1 the farthest, for a test; by chance if left out.
func start(player: Vector3, dir: Vector3, far := -1.0) -> bool:
	dir = Vector3(dir.x, 0.0, dir.z)
	if dir.length() < 0.01:
		return false
	dir = dir.normalized()
	var r := rng.randf_range(T.wide.x, T.wide.y)
	var side := dir.cross(Vector3.UP) * (1.0 if rng.randf() < 0.5 else -1.0)
	var mid := player + dir * (lerpf(T.ahead.x, T.ahead.y, far if far >= 0.0 else rng.randf()) + r) + side * r * (T.aside as float) * (far if far >= 0.0 else rng.randf())
	if not open_at(mid, r):
		return false
	field = {"at": mid, "r": r, "thick": rng.randf_range(T.thick.x, T.thick.y)}
	return true


## No field, and a while until one: a new world, or a new start in this one.
func drop() -> void:
	field = {}
	here = 0.0
	_wait = T.first


## player: where the player's ship is, in the world; vel: which way it's going. The field there is goes once it's left behind, and after
## a while there's another ahead. Draws nothing.
func step(delta: float, player: Vector3, vel: Vector3) -> void:
	if not field.is_empty():
		if player.distance_to(field.at) > (field.r as float) + T.left:
			field = {}
			_wait = T.every * rng.randf_range(0.6, 1.4)
	elif vel.length() > 5.0:
		var sector: Dictionary = Galaxy.sectors.get(Galaxy.hex_of(player), {})
		_wait -= delta * (T.empty if not sector.is_empty() and (sector.bodies as Array).is_empty() else 1.0)
		if _wait <= 0.0 and not start(player, vel):
			_wait = 15.0   # not here: further on, perhaps
	here = at(player)


func _ready() -> void:
	var code := Shader.new()
	code.code = LOOK
	_look = ShaderMaterial.new()
	_look.shader = code
	_look.set_shader_parameter("span", T.span)
	_look.set_shader_parameter("size", T.mote)
	_look.set_shader_parameter("tint", TINT)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _look
	_motes = MultiMesh.new()
	_motes.transform_format = MultiMesh.TRANSFORM_3D
	_motes.use_custom_data = true
	_motes.mesh = quad
	_motes.instance_count = T.motes
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in T.motes:
		_motes.set_instance_transform(i, Transform3D.IDENTITY)
		_motes.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _motes
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)   # they're wherever the camera is
	add_child(node)
	visible = false


## cam: the camera, in the space world's own coordinates; origin: where those start in the world; player: the player's ship, in the
## world, and vel which way it's going. on: whether there's anyone under way in open space for there to be dust for.
func update(delta: float, cam: Vector3, origin: Vector3, player: Vector3, vel: Vector3, on: bool) -> void:
	if on:
		step(delta, player, vel)
	else:
		here = 0.0
	_seen = move_toward(_seen, here, delta * 0.5)
	visible = _seen > 0.01
	if not visible:
		return
	_look.set_shader_parameter("amount", clampf(_seen, 0.0, 1.0))
	_look.set_shader_parameter("eye", (cam + origin).posmod(T.span))   # only where it is in the box matters, and small numbers keep it exact
	_look.set_shader_parameter("eye_here", cam)


## How many motes there are round the camera now: for a test.
func motes() -> int:
	return int(T.motes * _seen) if visible else 0
