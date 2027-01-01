class_name ShipMesh
## Ships as nodes. ShipDesigns puts each hull together from parts; here its meshes are shared by every ship of it, so a
## crowd of them is cheap. What differs is the materials: the stripes in the owner's colour, and the engines.
## Metas: "glow" and "body" for set_engine_glow, "turrets" for aim_turrets, "solids" for set_shown.
## A turret stands on its mount, which may be on the ship's side or its belly (MIL-34): it turns about the mount's up, not the ship's.

const BEACON_SHADER := preload("res://shaders/beacon.gdshader")
const HULL_SHADER := preload("res://shaders/hull.gdshader")
const GLOW_STEPS := 8

const NEUTRAL := Color(0.56, 0.575, 0.6)
const DARK := Color(0.17, 0.18, 0.2)
const SCRAP := Color(0.36, 0.17, 0.09)   # the Smaxians' plates that don't match
const FILL := 0.055   # light of its own, so the side away from the sun, which is often the one seen, isn't black
const PLAYER_TINT := Color(0.4, 0.8, 1.0)
const DETAIL_FROM := Vector3(300.0, 22.0, 1800.0)   # detail is drawn as near as this many of the ship's lengths: least, a length, most, m
const TIP := Vector2(-0.12, 1.45)   # how far down and up a turret's guns tip, radians

static var _meshes := {}
static var _mats := {}


## A ship of this hull (Hulls.of) in its owner's colour. beacon: a glow at the stern that shows
## from far off.
static func build(hull: Dictionary, tint: Color, beacon := true, glow := Color(1.0, 0.6, 0.35)) -> Node3D:
	var root := Node3D.new()
	var long: float = (hull.size as Vector3).z
	var made := _made(hull)
	var plate := clampf(long * 0.06, 1.3, 4.5)
	var solids: Array = []
	var paint: Color = hull.get("paint", NEUTRAL)
	var body := _solid(root, made.body, tint, plate, solids, paint)
	var detail := _solid(root, made.detail, tint, plate, solids, paint)
	detail.visibility_range_end = clampf(long * DETAIL_FROM.y, DETAIL_FROM.x, DETAIL_FROM.z)
	detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var turrets: Array = []
	for t in made.turrets:
		var mount := Node3D.new()
		var up: Basis = t.get("basis", Basis())
		mount.transform = Transform3D(up, t.base)
		root.add_child(mount)
		var house := Node3D.new()
		mount.add_child(house)
		var guns := Node3D.new()
		guns.position = t.get("lift", (t.pivot as Vector3) - (t.base as Vector3))
		house.add_child(guns)
		_solid(house, _kit_mesh(t.house) if t.has("house") else _turret_mesh("house", t.k), tint, plate, solids, paint)
		_solid(guns, _kit_mesh(t.guns) if t.has("guns") else _turret_mesh("guns", t.k), tint, plate, solids, paint)
		turrets.append([house, guns, up])
	root.set_meta("turrets", turrets)
	root.set_meta("solids", solids)
	root.set_meta("body", body)
	root.set_meta("glow", glow)
	root.set_meta("glow_step", -1)
	set_engine_glow(root, 0.5)
	if beacon:
		_beacon(root, Vector3(0, 0, long * 0.55), glow, 2.0 + (hull.size as Vector3).x * 0.35)
	return root


static func _solid(parent: Node3D, mesh: Mesh, tint: Color, plate: float, solids: Array, paint := NEUTRAL) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.set_surface_override_material(ShipKit.HULL, _paint("hull", paint, plate))
	m.set_surface_override_material(ShipKit.DARK, _paint("dark", DARK, plate))
	m.set_surface_override_material(ShipKit.SCRAP, _paint("scrap", SCRAP, plate))
	m.set_surface_override_material(ShipKit.STRIPE, _paint("stripe", _livery(tint), plate))
	m.set_surface_override_material(ShipKit.GLASS, _glass())
	parent.add_child(m)
	solids.append(m)
	return m


## Engine brightness follows speed: dark when stopped, full at top speed.
static func set_engine_glow(ship: Node3D, speed_frac: float) -> void:
	var step := roundi(clampf(speed_frac, 0.0, 1.0) * GLOW_STEPS)
	if step == ship.get_meta("glow_step"):
		return
	ship.set_meta("glow_step", step)
	(ship.get_meta("body") as MeshInstance3D).set_surface_override_material(ShipKit.GLOW, _engine_mat(ship.get_meta("glow"), step))


## How much of a ship can be seen, from 0 to 1: it fades in from far off, and away as it sets down.
static func set_shown(ship: Node3D, k: float) -> void:
	for m in ship.get_meta("solids"):
		(m as GeometryInstance3D).transparency = 1.0 - k
	for part in ship.get_children():
		if part.has_meta("beacon"):
			part.set_instance_shader_parameter("intensity", k)


## Points a ship's turrets along dir (world), as near as their guns can tip.
static func aim_turrets(ship: Node3D, dir: Vector3) -> void:
	var d := (ship.global_basis.inverse() * dir).normalized()
	for t in ship.get_meta("turrets"):
		var l: Vector3 = (t[2] as Basis).inverse() * d   # in its mount's axes
		(t[0] as Node3D).rotation.y = atan2(-l.x, -l.z)
		(t[1] as Node3D).rotation.x = clampf(asin(clampf(l.y, -1.0, 1.0)), TIP.x, TIP.y)


# --- Meshes -------------------------------------------------------------------------------

## {body, detail, turrets} of a hull.
static func _made(hull: Dictionary) -> Dictionary:
	var key := "%s %s" % [hull.name, Fittings.outside(hull.get("parts", ""))]
	if not _meshes.has(key):
		var kit: ShipKit
		var turrets: Array = []
		if hull.sim_class == Hulls.POD:
			kit = ShipKit.new()
			ShipParts.escape_pod(kit)
		else:
			var d := ShipDesigns.of(hull.sim_class, hull.get("parts", ""))
			kit = d.kit
			turrets = d.turrets
		_meshes[key] = {"body": kit.body(), "detail": kit.detail_mesh(), "turrets": turrets}
	return _meshes[key]


static func _turret_mesh(what: String, k: float) -> ArrayMesh:
	var key := "%s%.2f" % [what, k]
	if not _meshes.has(key):
		var kit := ShipKit.new()
		if what == "house":
			ShipParts.turret_house(kit, k)
		else:
			ShipParts.turret_guns(kit, k)
		_meshes[key] = kit.body()
	return _meshes[key]


## A culture's turret (KitShips): its parts that turn, as one mesh.
static func _kit_mesh(parts: Array) -> ArrayMesh:
	var key := str(parts)
	if not _meshes.has(key):
		_meshes[key] = KitShips.turning(parts)
	return _meshes[key]


# --- Materials ----------------------------------------------------------------------------

static func _mat(c: Color, metallic := 0.5, rough := 0.45) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metallic
	m.roughness = rough
	return m


static func _glow_mat(glow: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = glow
	m.emission_energy_multiplier = 6.0
	return m


static func _beacon(root: Node3D, at: Vector3, glow: Color, size: float) -> void:
	var b := MeshInstance3D.new()
	b.mesh = QuadMesh.new()
	var bm := ShaderMaterial.new()
	bm.shader = BEACON_SHADER
	b.material_override = bm
	b.position = at
	b.set_meta("beacon", true)
	b.extra_cull_margin = 200.0
	b.set_instance_shader_parameter("tint", Vector3(glow.r, glow.g, glow.b))
	b.set_instance_shader_parameter("base_size", size)
	root.add_child(b)


## An owner's colour as paint: deeper than it is on the map, or in the light it washes out.
static func _livery(c: Color) -> Color:
	return Color.from_hsv(c.h, minf(c.s * 1.35, 1.0), c.v * 0.72)


## Plating (hull.gdshader) in a colour, its plates about this long.
static func _paint(kind: String, c: Color, plate: float) -> ShaderMaterial:
	var key := "%s%s%.1f" % [kind, c.to_html(), plate]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = HULL_SHADER
	m.set_shader_parameter("paint", c)
	m.set_shader_parameter("plate", plate)
	m.set_shader_parameter("seam", plate * 0.007)
	m.set_shader_parameter("shine", FILL)
	m.set_shader_parameter("lift", plate * {"hull": 0.0, "dark": 0.004, "stripe": 0.008, "scrap": 0.002}[kind])
	if kind == "dark":
		m.set_shader_parameter("metal", 0.6)
		m.set_shader_parameter("rough", 0.45)
	elif kind == "scrap":
		m.set_shader_parameter("metal", 0.3)
		m.set_shader_parameter("rough", 0.8)
		m.set_shader_parameter("wear", 0.9)
	elif kind == "stripe":
		m.set_shader_parameter("metal", 0.05)
		m.set_shader_parameter("wear", 0.7)
		m.set_shader_parameter("shine", 0.14)
	_mats[key] = m
	return m


static func _glass() -> StandardMaterial3D:
	if not _mats.has("glass"):
		var m := _mat(Color(0.012, 0.018, 0.028), 0.1, 0.12)
		m.emission_enabled = true
		m.emission = Color(0.15, 0.4, 0.7)
		m.emission_energy_multiplier = 0.02
		_mats["glass"] = m
	return _mats["glass"]


static func _engine_mat(glow: Color, step: int) -> StandardMaterial3D:
	var key := "glow%d%s" % [step, glow.to_html()]
	if _mats.has(key):
		return _mats[key]
	var f := float(step) / GLOW_STEPS
	var m := StandardMaterial3D.new()
	m.albedo_color = glow * (0.15 * f)
	m.emission_enabled = true
	m.emission = glow
	m.emission_energy_multiplier = 7.0 * f
	_mats[key] = m
	return m
