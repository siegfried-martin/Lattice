class_name Dust
extends Node3D
## Dust in open space (EVT-7): streaks of it across a sector, most where nobody lives. Where it is depends only on the world's number,
## so it's where it was the last time (`streaks()`, `at()`): the map draws it once a sector's been seen, and the trawl (Trawl) gathers it
## for scrap. This node (child of the space world) is what's seen of it out of the window: motes round the camera, as thick as the dust.

const T := {
	"empty": Vector2i(2, 3),       # streaks in a sector with nothing in it,
	"lived": Vector2i(0, 1),       # and in one with a planet
	"long": Vector2(4000.0, 11000.0),
	"wide": Vector2(450.0, 900.0),     # how far from its middle line a streak has thinned to six tenths
	"thick": Vector2(0.55, 1.0),       # at its middle, in an empty sector,
	"thin": 0.6,                       # and this much of that in one that's lived in
	"motes": 3600,                     # round the camera, in a box
	"span": 260.0,                     # this wide: one in twenty or so is in sight at once
	"mote": 0.4,                       # how big one is, in metres
}
const TINT := Color(0.95, 0.82, 0.55)

static var _known := {}        # the streaks of each sector, once they've been asked for
static var _of := -1           # and the world they're of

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

var _motes: MultiMesh
var _look: ShaderMaterial
var _seen := 0.0               # how thick it's drawn now: it comes and goes slowly


## A sector's streaks: [{a, b (its ends, in the world), wide, thick}].
static func streaks(c: Vector2i) -> Array:
	if _of != Galaxy.this_seed:
		_known = {}
		_of = Galaxy.this_seed
	if _known.has(c):
		return _known[c]
	var out: Array = []
	if Galaxy.sectors.has(c):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([Galaxy.this_seed, c.x, c.y, "dust"])
		var empty: bool = Galaxy.sectors[c].bodies.is_empty()
		var n: Vector2i = T.empty if empty else T.lived
		for i in rng.randi_range(n.x, n.y):
			var mid: Vector3 = Galaxy.sectors[c].center + Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * Galaxy.HEX_R * 0.55
			mid.y = rng.randf_range(-120.0, 120.0)
			var way := Vector3.RIGHT.rotated(Vector3.UP, rng.randf_range(0.0, TAU))
			var half: float = rng.randf_range(T.long.x, T.long.y) * 0.5
			out.append({"a": mid - way * half, "b": mid + way * half, "wide": rng.randf_range(T.wide.x, T.wide.y),
				"thick": rng.randf_range(T.thick.x, T.thick.y) * (1.0 if empty else T.thin)})
	_known[c] = out
	return out


## How thick the dust is at a place in the world, from 0 to 1.
static func at(p: Vector3) -> float:
	var here := Galaxy.hex_of(p)
	var most := 0.0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			for s in streaks(here + Vector2i(dx, dy)):
				var along: Vector3 = (s.b as Vector3) - (s.a as Vector3)
				var t := clampf((p - (s.a as Vector3)).dot(along) / along.length_squared(), 0.0, 1.0)
				var off: float = p.distance_to((s.a as Vector3) + along * t) / (s.wide as float)
				most = maxf(most, (s.thick as float) * exp(-0.5 * off * off))
	return most if most > 0.02 else 0.0


## How thick a sector's dust is at its thickest, in a word for the map; "" for none.
static func words(c: Vector2i) -> String:
	var most := 0.0
	for s in streaks(c):
		most = maxf(most, s.thick)
	return "" if most <= 0.0 else "Thick dust" if most > 0.75 else "Dust" if most > 0.45 else "A little dust"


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


## cam: the camera, in the space world's own coordinates; origin: where those start in the world. thick: the dust where the player is.
func update(delta: float, cam: Vector3, origin: Vector3, thick: float) -> void:
	_seen = move_toward(_seen, thick, delta * 0.5)
	visible = _seen > 0.01
	if not visible:
		return
	_look.set_shader_parameter("amount", clampf(_seen, 0.0, 1.0))
	_look.set_shader_parameter("eye", (cam + origin).posmod(T.span))   # only where it is in the box matters, and small numbers keep it exact
	_look.set_shader_parameter("eye_here", cam)


## How many motes there are round the camera now: for a test.
func motes() -> int:
	return int(T.motes * _seen) if visible else 0
