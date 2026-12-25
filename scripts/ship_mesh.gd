class_name ShipMesh
## Procedural ship models from primitive meshes. Noses point down -Z. Each hull's parts are merged
## into one mesh of a few surfaces and shared by every ship of it, so a crowd of ships is cheap;
## what differs is the materials: a stripe and tint in the owner's colour, and the engines.
## Metas: "glow" and "body" for set_engine_glow, "turret_heads" for aim_turrets.

const BEACON_SHADER := preload("res://shaders/beacon.gdshader")
const GLOW_STEPS := 8

enum { HULL, DARK, STRIPE, GLASS, GLOW }   # surfaces

const NEUTRAL := Color(0.6, 0.62, 0.66)
const PLAYER_TINT := Color(0.4, 0.8, 1.0)

static var _meshes := {}
static var _mats := {}


## A ship of this hull (Hulls.of) in its owner's colour. beacon: a glow at the stern that shows
## from far off.
static func build(hull: Dictionary, tint: Color, beacon := true, glow := Color(1.0, 0.6, 0.35)) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _mesh_for(hull)
	body.set_surface_override_material(HULL, _shared("hull", NEUTRAL.lerp(tint, 0.3)))
	body.set_surface_override_material(DARK, _shared("dark", Color(0.16, 0.17, 0.2)))
	body.set_surface_override_material(STRIPE, _shared("stripe", tint))
	body.set_surface_override_material(GLASS, _shared("glass", Color(0.04, 0.08, 0.14)))
	root.add_child(body)
	var heads: Array = []
	for at in hull.turrets:
		var head := MeshInstance3D.new()
		head.mesh = _turret_mesh(Hulls.turret_scale(hull))
		head.material_override = _shared("dark", Color(0.16, 0.17, 0.2))
		head.position = at
		root.add_child(head)
		heads.append(head)
	root.set_meta("turret_heads", heads)
	root.set_meta("body", body)
	root.set_meta("glow", glow)
	root.set_meta("glow_step", -1)
	set_engine_glow(root, 0.5)
	if beacon:
		_beacon(root, Vector3(0, 0, (hull.size as Vector3).z * 0.55), glow, 2.0 + (hull.size as Vector3).x * 0.35)
	return root


## Engine brightness follows speed: dark when stopped, full at top speed.
static func set_engine_glow(ship: Node3D, speed_frac: float) -> void:
	var step := roundi(clampf(speed_frac, 0.0, 1.0) * GLOW_STEPS)
	if step == ship.get_meta("glow_step"):
		return
	ship.set_meta("glow_step", step)
	(ship.get_meta("body") as MeshInstance3D).set_surface_override_material(GLOW, _engine_mat(ship.get_meta("glow"), step))


## How much of a ship can be seen, from 0 to 1: it fades in from far off, and away as it sets down.
static func set_shown(ship: Node3D, k: float) -> void:
	for part in ship.get_children():
		if part.has_meta("beacon"):
			part.set_instance_shader_parameter("intensity", k)
		elif part is GeometryInstance3D:
			part.transparency = 1.0 - k


## Points a ship's turrets along dir (world); up is the ship's.
static func aim_turrets(ship: Node3D, dir: Vector3) -> void:
	for head in ship.get_meta("turret_heads"):
		if absf(dir.normalized().dot(Vector3.UP)) < 0.99:
			(head as Node3D).global_basis = Basis.looking_at(dir, Vector3.UP)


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


static func _shared(kind: String, c: Color) -> StandardMaterial3D:
	var key := kind + c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.5
	m.roughness = 0.45
	if kind == "stripe":
		m.metallic = 0.1
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.35
	elif kind == "glass":
		m.metallic = 0.9
		m.roughness = 0.1
		m.emission_enabled = true
		m.emission = Color(0.15, 0.4, 0.7)
		m.emission_energy_multiplier = 0.6
	_mats[key] = m
	return m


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


# --- Meshes -------------------------------------------------------------------------------

static func _mesh_for(hull: Dictionary) -> ArrayMesh:
	var key: String = hull.name
	if _meshes.has(key):
		return _meshes[key]
	var parts := _Parts.new()
	var s: Vector3 = hull.size
	match hull.sim_class:
		Hulls.COURIER:
			_courier(parts, s, hull.tier)
		Hulls.SCOUT:
			_scout(parts, s, hull.tier)
		Hulls.FREIGHTER:
			_freighter(parts, s, hull.tier)
		Hulls.GUNSHIP:
			_gunship(parts, s, hull.tier)
		Hulls.POD:
			_escape_pod(parts, s)
	_meshes[key] = parts.commit()
	return _meshes[key]


## A stubby capsule with one big engine and a window.
static func _escape_pod(p: _Parts, s: Vector3) -> void:
	p.box(HULL, Vector3(s.x * 0.7, s.y * 0.7, s.z * 0.5), Vector3.ZERO)
	p.cone(HULL, s.x * 0.5, s.z * 0.3, Vector3(0, 0, -s.z * 0.4))
	p.box(STRIPE, Vector3(s.x * 0.76, s.y * 0.76, s.z * 0.12), Vector3(0, 0, s.z * 0.1))
	p.ball(GLASS, Vector3(s.x * 0.5, s.y * 0.4, s.z * 0.26), Vector3(0, s.y * 0.32, -s.z * 0.16))
	for sx in [-1.0, 1.0]:
		p.box(DARK, Vector3(s.x * 0.5, s.y * 0.08, s.z * 0.22), Vector3(sx * s.x * 0.5, 0, s.z * 0.24))
	p.engine(Vector3(0, 0, s.z * 0.34), s.x * 0.3, s.z * 0.26)


## A slim dart with a cargo pod slung under it.
static func _courier(p: _Parts, s: Vector3, tier: int) -> void:
	p.box(HULL, Vector3(s.x * 0.34, s.y * 0.6, s.z * 0.62), Vector3(0, 0, s.z * 0.06))
	p.cone(HULL, s.x * 0.17, s.z * 0.24, Vector3(0, 0, -s.z * 0.37), Vector3(1, 1, s.y * 0.6 / (s.x * 0.34)))
	p.box(STRIPE, Vector3(s.x * 0.36, s.y * 0.14, s.z * 0.3), Vector3(0, s.y * 0.18, s.z * 0.1))
	p.box(DARK, Vector3(s.x * 0.5, s.y * 0.4, s.z * 0.34), Vector3(0, -s.y * 0.42, s.z * 0.06))
	p.box(HULL, Vector3(s.x, s.y * 0.06, s.z * 0.16), Vector3(0, 0, s.z * 0.26))
	p.ball(GLASS, Vector3(s.x * 0.26, s.y * 0.42, s.z * 0.18), Vector3(0, s.y * 0.26, -s.z * 0.2))
	for sx in [-1.0, 1.0]:
		p.engine(Vector3(sx * s.x * 0.24, 0, s.z * 0.4), s.x * 0.11, s.z * 0.24)
	if tier >= 3:
		p.engine(Vector3(0, s.y * 0.28, s.z * 0.4), s.x * 0.11, s.z * 0.24)


## Wide swept wings and a sensor dish.
static func _scout(p: _Parts, s: Vector3, tier: int) -> void:
	p.box(HULL, Vector3(s.x * 0.2, s.y * 0.4, s.z * 0.6), Vector3(0, 0, s.z * 0.05))
	p.cone(HULL, s.x * 0.1, s.z * 0.28, Vector3(0, 0, -s.z * 0.36), Vector3(1, 1, 0.6))
	p.box(HULL, Vector3(s.x, s.y * 0.07, s.z * 0.26), Vector3(0, -s.y * 0.05, s.z * 0.16))
	p.ball(GLASS, Vector3(s.x * 0.14, s.y * 0.4, s.z * 0.2), Vector3(0, s.y * 0.2, -s.z * 0.12))
	p.ball(STRIPE, Vector3(s.x * 0.26, s.y * 0.12, s.x * 0.26), Vector3(0, s.y * 0.44, s.z * 0.14))
	for sx in [-1.0, 1.0]:
		p.box(STRIPE, Vector3(s.x * 0.03, s.y * 0.5, s.z * 0.24), Vector3(sx * s.x * 0.49, s.y * 0.12, s.z * 0.2))
		p.engine(Vector3(sx * s.x * 0.16, 0, s.z * 0.32), s.x * 0.07, s.z * 0.26)
		if tier >= 2:
			p.box(DARK, Vector3(s.x * 0.05, s.y * 0.14, s.z * 0.3), Vector3(sx * s.x * 0.3, -s.y * 0.16, 0))


## A bulky hauler: much longer with each tier, and a little wider, but never too wide for a Lattice lane.
static func _freighter(p: _Parts, s: Vector3, tier: int) -> void:
	# Across, it's drawn for a hull 22 wide and 16 high, and scaled.
	var k := Vector3(s.x / 22.0, s.y / 16.0, 1.0)
	p.box(HULL, Vector3(11, 9, s.z * 0.78) * k, Vector3(0, 0, 0))
	p.box(DARK, Vector3(9, 7, s.z * 0.1) * k, Vector3(0, -0.5, -s.z * 0.43) * k)
	p.box(HULL, Vector3(8, 5, 9.0 * k.y) * k, Vector3(0, 6, -s.z * 0.27) * k)
	p.box(GLASS, Vector3(7.5, 1.5, 0.6) * k, Vector3(0, 6.6, -s.z * 0.27 - 4.4 * k.y) * k)
	p.box(DARK, Vector3(0.8, 7, 7.0 * k.y) * k, Vector3(0, 7, s.z * 0.33) * k)
	p.box(STRIPE, Vector3(11.4, 1.4, s.z * 0.74) * k, Vector3(0, 3.0, 0) * k)
	var bays := maxi(2 + tier * 2, int(s.z / 12.0))
	var pitch := s.z * 0.7 / bays
	for sx in [-1.0, 1.0]:
		for i in bays:
			p.box(DARK if (i + int(sx > 0.0)) % 3 == 0 else HULL if (i + int(sx > 0.0)) % 3 == 1 else STRIPE,
				Vector3(5.4, 6.4, pitch * 0.92) * k, Vector3(sx * 8.3, 0.0, -s.z * 0.33 + (i + 0.5) * pitch) * k)
	for ex in [-3.2, 3.2]:
		for ey in [-2.2, 2.2]:
			p.engine(Vector3(ex, ey, s.z * 0.44) * k, 1.9 * minf(k.x, k.y), s.z * 0.13)


## A heavy wedge with guns either side of the nose.
static func _gunship(p: _Parts, s: Vector3, tier: int) -> void:
	p.box(HULL, Vector3(s.x * 0.42, s.y * 0.6, s.z * 0.56), Vector3(0, 0, s.z * 0.1))
	p.box(HULL, Vector3(s.x * 0.3, s.y * 0.42, s.z * 0.34), Vector3(0, -s.y * 0.04, -s.z * 0.3))
	p.box(DARK, Vector3(s.x * 0.86, s.y * 0.2, s.z * 0.34), Vector3(0, -s.y * 0.05, s.z * 0.14))
	p.box(STRIPE, Vector3(s.x * 0.44, s.y * 0.12, s.z * 0.22), Vector3(0, s.y * 0.26, s.z * 0.26))
	p.ball(GLASS, Vector3(s.x * 0.2, s.y * 0.3, s.z * 0.2), Vector3(0, s.y * 0.26, -s.z * 0.18))
	for sx in [-1.0, 1.0]:
		p.box(HULL, Vector3(s.x * 0.12, s.y * 0.7, s.z * 0.42), Vector3(sx * s.x * 0.44, 0, s.z * 0.14))
		p.box(STRIPE, Vector3(s.x * 0.13, s.y * 0.1, s.z * 0.2), Vector3(sx * s.x * 0.44, s.y * 0.2, s.z * 0.06))
		p.engine(Vector3(sx * s.x * 0.14, 0, s.z * 0.42), s.x * 0.1, s.z * 0.16)
		for g in (tier + 1) / 2 + 1:
			p.tube(DARK, s.x * 0.02, s.z * 0.3, Vector3(sx * s.x * (0.1 + 0.1 * g), -s.y * 0.1, -s.z * 0.36))


static func _turret_mesh(k: float) -> ArrayMesh:
	var key := "turret%.2f" % k
	if _meshes.has(key):
		return _meshes[key]
	var p := _Parts.new()
	p.ball(DARK, Vector3(5.0, 3.6, 5.0) * k, Vector3.ZERO)
	for bx in [-0.9, 0.9]:
		p.tube(DARK, 0.35 * k, 6.5 * k, Vector3(bx, 0.3, -4.0) * k)
	_meshes[key] = p.commit()
	return _meshes[key]


## Collects primitives by surface and merges them.
class _Parts:
	var tools: Array = [null, null, null, null, null]

	func _add(surface: int, mesh: Mesh, xf: Transform3D) -> void:
		if tools[surface] == null:
			tools[surface] = SurfaceTool.new()
			tools[surface].begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[surface].append_from(mesh, 0, xf)

	func box(surface: int, size: Vector3, at: Vector3) -> void:
		_add(surface, MeshUtil.box(size.x, size.y, size.z), Transform3D(Basis(), at))

	func ball(surface: int, size: Vector3, at: Vector3) -> void:
		var m := SphereMesh.new()
		m.radius = 0.5
		m.height = 1.0
		m.radial_segments = 12
		m.rings = 6
		_add(surface, m, Transform3D(Basis.from_scale(size), at))

	## A cylinder along the nose.
	func tube(surface: int, r: float, length: float, at: Vector3) -> void:
		_add(surface, MeshUtil.cylinder(r, r, length, 10), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at))

	## A nose cone: base radius r, pointing ahead. squash scales it across.
	func cone(surface: int, r: float, length: float, at: Vector3, squash := Vector3.ONE) -> void:
		var b := Basis.from_scale(Vector3(squash.x, squash.z, 1.0)) * Basis(Vector3.RIGHT, -PI * 0.5)
		_add(surface, MeshUtil.cylinder(r * 0.06, r, length, 10), Transform3D(b, at))

	func engine(at: Vector3, r: float, length: float) -> void:
		tube(DARK, r, length, at)
		tube(GLOW, r * 0.75, 0.2, at + Vector3(0, 0, length * 0.5 + 0.05))

	## Every surface is there, in order, even if nothing is on it: overrides go by number.
	func commit() -> ArrayMesh:
		var out := ArrayMesh.new()
		for i in tools.size():
			if tools[i] == null:
				tools[i] = SurfaceTool.new()
				tools[i].begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[i].append_from(MeshUtil.box(0.01, 0.01, 0.01), 0, Transform3D())
			tools[i].commit(out)
		return out
