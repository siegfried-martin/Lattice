extends Node3D
## Open-space scene. This node is offset by -center of the current sector (floating origin),
## so the player always flies near the origin. Children are placed in world coordinates.
## Rendering rules: the current sector renders normally; neighbouring sectors show only their
## planets and moons, pushed out and hazed; sectors two or more away render
## nothing. Asteroid clusters also show when the player is inside or near one.
## Also answers what's solid: planets, stations, asteroids and ships, for collisions, landing
## and weapon fire.

# A neighbouring sector's planets look this many times further off than they are, from STRETCH_LEN or more
# outside their sector. It eases in and out, so coming closer they never grow in a rush or stop short.
const STRETCH := 2.5
const STRETCH_LEN := 10000.0
const HAZE := 0.75
const SEPARATE_RANGE := 1500.0  # ships further from the player than this can pass through each other
const LANE_MARK_SPACING := 700.0
const GATE_NEAR := 5000.0
const ROCK_OUT := 2.15         # times a rock's radius (for fire) that its shape goes out to, at the very most
const ROCK_CELL := 120.0
const LAND_STATION := 250.0   # a ship can put in at a station from this near its hub's edge

const WALL_SHADER := preload("res://shaders/sector_wall.gdshader")
const SKY_SHADER := preload("res://shaders/space_sky.gdshader")
const PLANET_SHADER := preload("res://shaders/planet.gdshader")
const PLANET_RING_SHADER := preload("res://shaders/planet_ring.gdshader")
const BEACON_SHADER := preload("res://shaders/beacon.gdshader")
const ASTEROID_SHADER := preload("res://shaders/asteroid.gdshader")

var current := Vector2i(-99, -99)
var center := Vector3.ZERO
var slip: Slip                 # the portals that are open, and what's carrying the player's ship (EVT-8)
var slipped := {}              # what came of it this frame: Slip.step's
var sector_vis := {}      # Vector2i -> {walls, lines}
var gate_nodes: Array = []  # {gate, node, dark}: shown in the current sector or when close by
var _dark_t := 0.0          # until the lanes that are off are looked up again
var body_vis: Array = []  # {data, node, mat, appear}
var station_vis: Array = []  # {data, node, ring}
var rocks: Array = []     # {data, nodes, offsets, omegas, radii, hurt: the damage done to each that's been hit}
var rock_meshes: Array = []
var loose: LooseRocks     # and those not in a cluster
var bumped := {}          # the last rock collide_asteroids found in the way: {vel, r, loose: which of those it is, if it is}
var wall_mat: ShaderMaterial
var flash_mat: ShaderMaterial
var rock_mat: ShaderMaterial
var rock_noise := [_rock_noise(1), _rock_noise(2), _rock_noise(3)]   # the three shapes there are
var quiet := false          # a tournament is on (Tournament): everyone else waits
var _stood: Array = []       # on a server, the sectors whose docks are up: those with somebody flying in them (decide)
var ast_time := 0.0
var lane_marks: MeshInstance3D = null   # along the hop lane being ridden
var rng := RandomNumberGenerator.new()
var near: Array = []        # planets, moons and stations round the player: {world, radius}
# Who's flying here (NET-7), as Flyers has them. For a game by itself that's one, made each frame from what main says. What's decided
# here is decided for whoever's in it, and isn't asked of main.
var flyers: Array = []
# Which player is being seen to just now by what's under this: -1 for this game's own, as it is whenever nobody's said. Ambient's and
# Fleets' own names for what's one player's (their job, who's after them, the army they're with) read whoever this says.
var whose := -1
var docks: Docks            # the docking stations of the current sector, and the ships at them
var keep_off: Array = []    # what ships keep off: what's near, and the docking stations not far from the player
var _near_t := 0.0
var combat: Combat
var fleets: Fleets        # the simulation's ships near the player
var sieges: Sieges        # the sieges being fought out near them (OPN-4)
var guns: PlanetGuns      # what planets' towers do about pirates otherwise (MIL-25)
var ambient: Ambient      # and those that are nobody in particular (TRD-15)
var wing: Wing            # the player's own fleet (MIL-32)
var toll: Toll            # and pirates who'd sooner be paid (PIR-25)
var hails: Hails          # and whoever the player calls up (DLG-8)
var events: Events        # and what's found under way (EVT-1)


func build() -> void:
	rng.seed = 99
	_build_env()
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = WALL_SHADER
	flash_mat = ShaderMaterial.new()
	flash_mat.shader = BEACON_SHADER
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.albedo_color = Color(0.1, 0.2, 0.45)
	line_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var wall_mesh := _hex_prism_mesh()
	var line_mesh := _hex_lines_mesh()
	for c in Galaxy.sectors:
		var root := Node3D.new()
		root.name = "Sector_" + Galaxy.sector_name(c)
		root.position = Galaxy.sector_center(c)
		add_child(root)
		var walls := MeshInstance3D.new()
		walls.mesh = wall_mesh
		walls.material_override = wall_mat
		walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(walls)
		var lines := MeshInstance3D.new()
		lines.mesh = line_mesh
		lines.material_override = line_mat
		root.add_child(lines)
		sector_vis[c] = {"walls": walls, "lines": lines}
	for g in Galaxy.gates:
		var node := GateBuilder.build(g, true)
		node.transform = g.world
		add_child(node)
		gate_nodes.append({"gate": g, "node": node})
	for b in Galaxy.bodies:
		body_vis.append(_build_body(b))
	for st in Galaxy.stations:
		station_vis.append(_build_station(st))
	_build_asteroids()
	loose = LooseRocks.new()
	loose.space = self
	add_child(loose)
	if WorldServer.serving() or WorldServer.joined():   # the whole game (NET-1): what a ship is there is more than its team
		combat = WorldCombat.new() if Net.server() else WorldSeen.new()
	else:
		combat = CombatServer.new() if Net.server() else CombatClient.new() if Net.client() else Combat.new()
	combat.world = self
	add_child(combat)
	fleets = Fleets.new()
	fleets.combat = combat
	fleets.space = self
	add_child(fleets)
	sieges = Sieges.new()
	sieges.combat = combat
	sieges.space = self
	sieges.fleets = fleets
	add_child(sieges)
	ambient = Ambient.new()
	ambient.combat = combat
	ambient.space = self
	ambient.fleets = fleets
	add_child(ambient)
	docks = Docks.new()
	docks.combat = combat
	toll = Toll.new()
	toll.ambient = ambient
	toll.fleets = fleets
	toll.combat = combat
	add_child(toll)
	hails = Hails.new()
	hails.ambient = ambient
	hails.fleets = fleets
	hails.combat = combat
	hails.toll = toll
	hails.docks = docks
	add_child(hails)
	events = Events.new()
	events.space = self
	events.ambient = ambient
	events.fleets = fleets
	events.combat = combat
	events.hails = hails
	hails.events = events
	add_child(events)
	slip = Slip.new()
	add_child(slip)
	wing = Wing.new()
	wing.combat = combat
	wing.space = self
	add_child(wing)
	docks.space = self
	docks.ambient = ambient
	add_child(docks)
	guns = PlanetGuns.new()
	guns.combat = combat
	guns.space = self
	add_child(guns)


func _build_env() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.2, 0.24, 0.35)
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.03
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.6
	sun.rotation_degrees = Vector3(-35, -40, 0)
	add_child(sun)


func _build_body(b: Dictionary) -> Dictionary:
	var node := Node3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 96 if b.kind == "planet" else 48
	sphere.rings = 48 if b.kind == "planet" else 24
	var pal: Array = b.palette
	var m := ShaderMaterial.new()
	m.shader = PLANET_SHADER
	m.set_shader_parameter("col_a", pal[0])
	m.set_shader_parameter("col_b", pal[1])
	m.set_shader_parameter("col_c", pal[2])
	m.set_shader_parameter("atmo", pal[3] if b.kind == "planet" else Color(0, 0, 0))
	m.set_shader_parameter("seed", b.seed)
	m.set_shader_parameter("banding", b.banding)
	MeshUtil.part(node, sphere, Vector3.ZERO, m)
	if b.ringed:
		var plane := PlaneMesh.new()
		plane.size = Vector2(4.6, 4.6)
		var rm := ShaderMaterial.new()
		rm.shader = PLANET_RING_SHADER
		rm.set_shader_parameter("tint", (pal[1] as Color).lerp(Color.WHITE, 0.3))
		var ring := MeshUtil.part(node, plane, Vector3.ZERO, rm)
		ring.rotation = b.ring_tilt
	node.position = b.world
	node.scale = Vector3.ONE * b.radius
	add_child(node)
	return {"data": b, "node": node, "mat": m, "appear": 1.0}


## Service station: a hub with a slowly turning ring, docking arms and lights.
func _build_station(st: Dictionary) -> Dictionary:
	var node := Node3D.new()
	node.position = st.world
	var hull := ShipMesh._mat(Color(0.55, 0.57, 0.6), 0.6, 0.45)
	var dark := ShipMesh._mat(Color(0.22, 0.24, 0.27), 0.6, 0.5)
	var amber := ShipMesh._glow_mat(Color(1.0, 0.7, 0.35))
	var green := ShipMesh._glow_mat(GateBuilder.ON_TINT)
	MeshUtil.part(node, MeshUtil.cylinder(28.0, 28.0, 120.0, 24), Vector3.ZERO, hull)
	MeshUtil.part(node, MeshUtil.cylinder(12.0, 28.0, 30.0, 24), Vector3(0, 75, 0), dark)
	MeshUtil.part(node, MeshUtil.cylinder(28.0, 14.0, 30.0, 24), Vector3(0, -75, 0), dark)
	var ring := Node3D.new()
	node.add_child(ring)
	var torus := TorusMesh.new()
	torus.inner_radius = 100.0
	torus.outer_radius = 124.0
	torus.rings = 48
	torus.ring_segments = 12
	MeshUtil.part(ring, torus, Vector3.ZERO, hull)
	for k in 4:
		var spoke := MeshUtil.part(ring, MeshUtil.box(80.0, 6.0, 8.0), Vector3(66, 0, 0).rotated(Vector3.UP, k * PI * 0.5), dark)
		spoke.rotation.y = k * PI * 0.5
	for k in 16:
		var at := Vector3(112, 12.5, 0).rotated(Vector3.UP, k * TAU / 16.0)
		MeshUtil.part(ring, MeshUtil.box(3.0, 1.0, 3.0), at, amber if k % 2 == 0 else green)
	# Docking arms, lit green, either side of the hub.
	for sgn in [-1.0, 1.0]:
		MeshUtil.part(node, MeshUtil.box(8.0, 8.0, 70.0), Vector3(0, 40, sgn * 60.0), dark)
		MeshUtil.part(node, MeshUtil.box(10.0, 2.0, 2.0), Vector3(0, 45, sgn * 95.0), green)
	ShipMesh._beacon(node, Vector3(0, 95, 0), GateBuilder.ON_TINT, 40.0)
	add_child(node)
	return {"data": st, "node": node, "ring": ring}


## The player is riding a hop lane, or none ({}): shows faint frames along it, so there's something going
## by, and takes the blank back off the gate it comes out of.
func ride(hop: Dictionary) -> void:
	if lane_marks != null:
		lane_marks.queue_free()
		lane_marks = null
	for gn in gate_nodes:
		if gn.gate.kind == "hop_out":
			gn.node.get_node("Back").visible = hop.is_empty() or gn.gate.hop.id != hop.id
	if hop.is_empty():
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = GateBuilder.HOP_TINT
	m.emission_energy_multiplier = 0.7
	# Sized to the hop gates, which grow with Galaxy.ROAD_SCALE.
	var w := 40.0 * Galaxy.ROAD_SCALE
	var h := 26.0 * Galaxy.ROAD_SCALE
	var t := 0.6 * Galaxy.ROAD_SCALE
	var parts := [[MeshUtil.box(w, t, t), Vector3(0, h * 0.5, 0)], [MeshUtil.box(w, t, t), Vector3(0, -h * 0.5, 0)],
		[MeshUtil.box(t, h, t), Vector3(w * 0.5, 0, 0)], [MeshUtil.box(t, h, t), Vector3(-w * 0.5, 0, 0)]]
	var basis := Basis.looking_at(hop.dir, Vector3.UP)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dist := LANE_MARK_SPACING
	while dist < hop.length - LANE_MARK_SPACING * 0.5:
		for part in parts:
			st.append_from(part[0], 0, Transform3D(basis, hop.dir * dist + basis * (part[1] as Vector3)))
		dist += LANE_MARK_SPACING
	lane_marks = MeshInstance3D.new()
	lane_marks.mesh = st.commit()
	lane_marks.material_override = m
	lane_marks.position = hop.entry
	add_child(lane_marks)


func _hex_corners() -> Array:
	var pts: Array = []
	for k in 6:
		var a := deg_to_rad(30.0 + 60.0 * k)
		pts.append(Vector3(cos(a), 0.0, sin(a)) * Galaxy.HEX_R)
	return pts


func _hex_prism_mesh() -> ArrayMesh:
	var h := Galaxy.SECTOR_HALF_H
	var c := _hex_corners()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6:
		var a: Vector3 = c[k]
		var b: Vector3 = c[(k + 1) % 6]
		var w := a.distance_to(b)
		var quad := [[a + Vector3.DOWN * h, Vector2(0, -h)], [b + Vector3.DOWN * h, Vector2(w, -h)],
			[b + Vector3.UP * h, Vector2(w, h)], [a + Vector3.UP * h, Vector2(0, h)]]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(quad[i][1])
			st.add_vertex(quad[i][0])
	for y in [-h, h]:
		for k in 6:
			var a: Vector3 = c[k]
			var b: Vector3 = c[(k + 1) % 6]
			for v in [Vector3.ZERO, a, b]:
				st.set_uv(Vector2(v.x, v.z))
				st.add_vertex(v + Vector3.UP * y)
	return st.commit()


func _hex_lines_mesh() -> ArrayMesh:
	var h := Galaxy.SECTOR_HALF_H
	var c := _hex_corners()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	for k in 6:
		var a: Vector3 = c[k]
		var b: Vector3 = c[(k + 1) % 6]
		for y in [-h, h]:
			st.add_vertex(a + Vector3.UP * y)
			st.add_vertex(b + Vector3.UP * y)
		st.add_vertex(a + Vector3.DOWN * h)
		st.add_vertex(a + Vector3.UP * h)
	return st.commit()


# --- Asteroids ----------------------------------------------------------------------------

static func _rock_noise(noise_seed: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = 0.9
	return noise


## How far out a rock's surface is in the direction n, before it's sized.
static func _rock_shape(noise: FastNoiseLite, n: Vector3) -> float:
	return 1.0 + 0.4 * noise.get_noise_3dv(n) + 0.12 * noise.get_noise_3dv(n * 3.3)


func _rock_mesh(noise_seed: int) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 7
	var arrays := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var noise := _rock_noise(noise_seed)
	for i in verts.size():
		var n := verts[i].normalized()
		verts[i] = n * _rock_shape(noise, n)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.deindex()
	st.generate_normals()
	return st.commit()


## How fast a rock goes round, m/s: most drift, and a few don't.
static func _rock_speed(r: RandomNumberGenerator) -> float:
	return r.randf_range(35.0, 95.0) if r.randf() < 0.05 else clampf(exp(r.randfn(log(8.0), 0.75)), 1.0, 35.0)


func _build_asteroids() -> void:
	rock_mat = ShaderMaterial.new()
	rock_mat.shader = ASTEROID_SHADER
	rock_meshes = [_rock_mesh(1), _rock_mesh(2), _rock_mesh(3)]
	for cl in Galaxy.clusters:
		var r := RandomNumberGenerator.new()
		r.seed = cl.seed
		var n: int = cl.count
		var offsets := PackedVector3Array()
		var omegas := PackedFloat32Array()
		var radii := PackedFloat32Array()
		var shapes: Array = []   # each its basis, the axis it tumbles about and how fast
		var xforms: Array = [[], [], []]
		var customs: Array = [[], [], []]
		var sigma: float = cl.sigma
		for i in n:
			# Mostly small rocks, a few large ones.
			var size := clampf(4.0 * pow(1.0 - r.randf() * 0.999, -0.55), LooseRocks.LEAST / 0.85, 90.0)
			var off: Vector3
			var omega: float
			if cl.kind == "belt":
				var ang := r.randf() * TAU
				var rad: float = cl.radius + r.randfn(0.0, sigma)
				off = Vector3(cos(ang) * rad, r.randfn(0.0, sigma * 0.25), sin(ang) * rad)
				omega = _rock_speed(r) / maxf(rad, 50.0)
			else:
				off = Vector3(r.randfn(0.0, sigma), r.randfn(0.0, minf(sigma * 0.35, Galaxy.ROCKS_Y)), r.randfn(0.0, sigma))
				omega = _rock_speed(r) * (1.0 if r.randf() < 0.75 else -1.0) / maxf(Vector2(off.x, off.z).length(), 150.0)
			var basis := Basis.from_euler(Vector3(r.randf() * TAU, r.randf() * TAU, r.randf() * TAU))
			basis = basis.scaled(Vector3(size, size * r.randf_range(0.6, 1.0), size * r.randf_range(0.7, 1.2)))
			offsets.append(off)
			omegas.append(omega)
			radii.append(size * 0.85)
			xforms[i % 3].append(Transform3D(basis, off))
			var spin := r.randf_range(0.05, 0.5)
			var seed_ := r.randf()
			customs[i % 3].append(Color(omega, spin, seed_, 0.0))
			shapes.append([basis.inverse(), Vector3(sin(seed_ * 12.1), cos(seed_ * 7.3), sin(seed_ * 3.7) + 0.2).normalized(), spin])   # as the shader has it
		var nodes: Array = []
		var ext: float = cl.extent
		for v in 3:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = rock_meshes[v]
			mm.instance_count = xforms[v].size()
			for i in xforms[v].size():
				mm.set_instance_transform(i, xforms[v][i])
				mm.set_instance_custom_data(i, customs[v][i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = rock_mat
			mmi.custom_aabb = AABB(Vector3(-ext, -ext, -ext), Vector3(ext, ext, ext) * 2.0)
			mmi.position = cl.center
			add_child(mmi)
			nodes.append(mmi)
		# A rock keeps its height and its distance from the middle as it goes round, so it can be found by those.
		var cells := {}
		var biggest := 0.0
		for i in n:
			var key := Vector2i(int(Vector2(offsets[i].x, offsets[i].z).length() / ROCK_CELL), floori(offsets[i].y / ROCK_CELL))
			if not cells.has(key):
				cells[key] = PackedInt32Array()
			cells[key].append(i)
			biggest = maxf(biggest, radii[i])
		rocks.append({"data": cl, "nodes": nodes, "offsets": offsets, "omegas": omegas, "radii": radii, "shapes": shapes, "cells": cells, "biggest": biggest, "hurt": {}})


## The rocks of a cluster that could be within reach of a place, given from its middle: all those near its height and as
## far out, wherever they've got to on their way round.
static func _rocks_by(rk: Dictionary, rel: Vector3, reach: float) -> PackedInt32Array:
	reach += rk.biggest
	var out := Vector2(rel.x, rel.z).length()
	var cells: Dictionary = rk.cells
	var found := PackedInt32Array()
	for x in range(maxi(0, int((out - reach) / ROCK_CELL)), int((out + reach) / ROCK_CELL) + 1):
		for y in range(floori((rel.y - reach) / ROCK_CELL), floori((rel.y + reach) / ROCK_CELL) + 1):
			var here: Variant = cells.get(Vector2i(x, y))
			if here != null:
				found.append_array(here)
	return found


## Push-out needed to separate a ship at p_local from any rock, by the rock's shape as it's drawn; ZERO if clear. ahead: from the
## ship's middle to the middle of its nose, for one longer than it's wide.
func collide_asteroids(p_local: Vector3, ship_r: float, ahead := Vector3.ZERO) -> Vector3:
	var p := p_local + center
	var push := Vector3.ZERO
	for rk in rocks:
		var c: Vector3 = rk.data.center
		if p.distance_to(c) > (rk.data.extent as float) + 100.0:
			continue
		var offsets: PackedVector3Array = rk.offsets
		var omegas: PackedFloat32Array = rk.omegas
		var radii: PackedFloat32Array = rk.radii
		var rel := p - c
		for i in _rocks_by(rk, rel, (ship_r + ahead.length()) + rk.biggest * (ROCK_OUT - 1.0)):
			var rp := offsets[i].rotated(Vector3.UP, omegas[i] * ast_time)
			var dv := rel - rp
			if ahead != Vector3.ZERO:   # from the part of the ship that's nearest
				dv += ahead * clampf(-dv.dot(ahead) / ahead.length_squared(), -1.0, 1.0)
			var dist := dv.length()
			if dist >= radii[i] * ROCK_OUT + ship_r:
				continue
			var shape: Array = rk.shapes[i]
			var out := (shape[0] as Basis) * dv.rotated(Vector3.UP, -omegas[i] * ast_time)
			out = out.rotated(shape[1], -(shape[2] as float) * ast_time)
			var min_d := dist * _rock_shape(rock_noise[i % 3], out.normalized()) / maxf(out.length(), 0.001) + ship_r
			if dist < min_d:
				push += (dv / maxf(dist, 0.001)) * (min_d - dist)
				bumped = {"vel": Vector3.UP.cross(rp) * omegas[i], "r": radii[i], "loose": {}}
	if loose != null:
		for rock in loose.list:
			var dv: Vector3 = p - (rock.pos as Vector3)
			if ahead != Vector3.ZERO:
				dv += ahead * clampf(-dv.dot(ahead) / ahead.length_squared(), -1.0, 1.0)
			var min_d: float = (rock.r as float) + ship_r
			if dv.length_squared() < min_d * min_d:
				push += dv.normalized() * (min_d - dv.length())
				bumped = {"vel": rock.vel, "r": rock.r, "loose": rock}
	return push


## Fire of this much damage landed at p, in world coordinates: a rock there takes it, and comes to pieces once it's had enough. mine: the player's fire.
func rock_hit(p: Vector3, dmg: float, mine := false) -> void:
	if loose.hit(p, dmg, mine):
		return
	for rk in rocks:
		var rel: Vector3 = p - (rk.data.center as Vector3)
		if rel.length() > (rk.data.extent as float) + 100.0:
			continue
		for i in _rocks_by(rk, rel, 3.0):
			var r: float = rk.radii[i]
			var at := (rk.offsets[i] as Vector3).rotated(Vector3.UP, rk.omegas[i] * ast_time)
			if rel.distance_to(at) > r + 3.0:
				continue
			rk.hurt[i] = rk.hurt.get(i, 0.0) + dmg
			if rk.hurt[i] >= r * LooseRocks.TOUGH:
				_take_out(rk, i)
				loose.burst((rk.data.center as Vector3) + at, Vector3.UP.cross(at) * rk.omegas[i], r, mine)
			return


## The player shot a rock to dust, and there's scrap in it worth about this (MIL-31). Not in a tournament.
func salvaged(worth: float) -> void:
	if quiet:
		return
	var all: float = Galaxy.sim.salvage(worth)
	combat.say("Scrap recovered: about %d credits" % roundi(worth) + ("   (%d aboard)" % roundi(all) if all > worth + 1.0 else ""))


## Rock i of a cluster isn't there any more.
func _take_out(rk: Dictionary, i: int) -> void:
	var off: Vector3 = rk.offsets[i]
	var key := Vector2i(int(Vector2(off.x, off.z).length() / ROCK_CELL), floori(off.y / ROCK_CELL))
	var left: PackedInt32Array = rk.cells[key]
	left.remove_at(left.find(i))
	rk.cells[key] = left
	if not rk.nodes.is_empty():
		(rk.nodes[i % 3] as MultiMeshInstance3D).multimesh.set_instance_transform(i / 3, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), off))


# --- Sector switching -----------------------------------------------------------------------

func set_current_sector(c: Vector2i) -> void:
	current = c
	center = Galaxy.sector_center(c)
	position = -center
	for rk in rocks:
		for n in rk.nodes:
			(n as MultiMeshInstance3D).set_instance_shader_parameter("middle", (rk.data.center as Vector3) - center)
	for k in sector_vis:
		var v: Dictionary = sector_vis[k]
		v.walls.visible = k == c
		v.lines.visible = k == c
	docks.put_up(Galaxy.sectors[current].bodies)
	_near_t = 0.0
	for b in body_vis:
		var node: Node3D = b.node
		var show := Galaxy.hex_distance(b.data.sector, c) <= 1
		if show and not node.visible:
			b.appear = 0.0
		node.visible = show


## v, slowed if need be so that a ship at p gliding on for this many seconds doesn't go into a planet.
func glide(p: Vector3, v: Vector3, seconds: float) -> Vector3:
	for o in near:
		var to: Vector3 = (o.world as Vector3) - p
		var sink := v.dot(to.normalized()) * seconds
		var room := maxf(to.length() - (o.radius as float) - 10.0, 0.0)
		if sink > room:
			v *= room / sink
	return v


func gate_local(g: Dictionary) -> Transform3D:
	var t: Transform3D = g.world
	return Transform3D(t.basis, t.origin - center)


## The hop gates whose lanes are off look it, and those that are on again (WLD-9).
func _show_dark() -> void:
	for gn in gate_nodes:
		if gn.gate.has("hop") and gn.get("dark", false) != Galaxy.lane_dark(gn.gate.hop):
			gn.dark = not gn.get("dark", false)
			GateBuilder.darken(gn.node, gn.gate, gn.dark)


## Gates the player can interact with: those in the current sector plus any close by, so a
## gate near a sector border still works from the neighbouring sector.
func current_gates() -> Array:
	var out: Array = []
	for gn in gate_nodes:
		if gn.node.visible:
			out.append(gn.gate)
	return out


## Bodies and stations of the current sector, at their true sector-local position. radius is
## how close a ship's centre can get.
func solid_bodies() -> Array:
	var out: Array = []
	for b in Galaxy.sectors[current].bodies:
		out.append({"pos": b.world - center, "radius": b.radius * 1.02 + 30.0})
	for st in Galaxy.sectors[current].stations:
		out.append({"pos": st.world - center, "radius": st.radius})
	return out


## Planets, moons and service stations in the current sector. A planet is landed at by one of its docking stations (Docks), a service
## station from near it.
## {name, kind ("planet" / "moon" / "station"), id (not a station: the simulation's planet), pos (sector-local), surface, land}: ships are
## slowed within land of a planet's pos, and can put in at a service station within it; surface is the collision distance.
func landing_sites() -> Array:
	var out: Array = []
	for b in Galaxy.sectors[current].bodies:
		out.append(site_of(b))
	for st in Galaxy.sectors[current].stations:
		out.append({"name": st.name, "kind": "station", "station": Galaxy.stations.find(st), "holder": st.holder, "pos": st.world - center, "surface": st.radius, "land": st.radius + LAND_STATION})
	return out


func site_of(b: Dictionary) -> Dictionary:
	return {"name": b.name, "kind": b.kind, "id": b.id, "pos": b.world - center, "surface": (b.radius as float) * 1.02 + 30.0, "land": (b.radius as float) + Galaxy.land_depth(b)}


## Stations shown (current sector, or close by), sector-local.
func visible_stations() -> Array:
	var out: Array = []
	for sv in station_vis:
		if sv.node.visible:
			out.append({"pos": (sv.data.world as Vector3) - center, "name": sv.data.name})
	return out


## First solid thing (asteroid, planet, moon, station) on the segment a..b in world
## coordinates, as a fraction along it, or -1. Weapon fire stops there.
func obstacle_hit(a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 1e-6:
		return -1.0
	var hits := PackedFloat32Array()
	for rk in rocks:
		var cc: Vector3 = rk.data.center
		if _seg_sphere(a, ab, len2, cc, (rk.data.extent as float) + 100.0) < 0.0:
			continue
		var offsets: PackedVector3Array = rk.offsets
		var omegas: PackedFloat32Array = rk.omegas
		var radii: PackedFloat32Array = rk.radii
		for i in _rocks_by(rk, (a + b) * 0.5 - cc, sqrt(len2) * 0.5):
			hits.append(_seg_sphere(a, ab, len2, cc + offsets[i].rotated(Vector3.UP, omegas[i] * ast_time), radii[i]))
	for rock in loose.list:
		hits.append(_seg_sphere(a, ab, len2, rock.pos, rock.r))
	for o in near:   # nothing's fired farther off than those
		hits.append(_seg_sphere(a, ab, len2, o.world, (o.radius as float) * (1.0 if o.has("kind") else 0.95)))
	hits.append(docks.hit_by(a, b))
	var best := -1.0
	for t in hits:
		if t >= 0.0 and (best < 0.0 or t < best):
			best = t
	return best


## Fraction along a..a+ab where it first enters the sphere (0 if it starts inside), or -1.
static func _seg_sphere(a: Vector3, ab: Vector3, len2: float, c: Vector3, r: float) -> float:
	var ac := c - a
	if ac.length_squared() < r * r:
		return 0.0
	var along := ac.dot(ab) / len2   # how far on it passes nearest, which may be past the end
	var off2 := (a + ab * along).distance_squared_to(c)
	if along < 0.0 or off2 > r * r:
		return -1.0
	var t := along - sqrt((r * r - off2) / len2)
	return maxf(t, 0.0) if t <= 1.0 else -1.0


## p, or the nearest place to it that's at least gap off every planet, moon and station.
func off_planets(p: Vector3, gap: float) -> Vector3:
	for o in keep_off:
		var from: Vector3 = p - (o.world as Vector3)
		var least: float = (o.radius as float) + gap
		if from.length_squared() < least * least:
			p = o.world + (from.normalized() if from.length_squared() > 1.0 else Vector3.UP) * least
	return p


## The way to turn, for a ship at p that wants to go along dir, so as not to fly into a planet. goal: what it's going for, if that's
## something on or by one: then it need only mind that one once it's upon it, or if it stands between them.
func steer_clear(p: Vector3, dir: Vector3, gap: float, goal := Vector3.INF) -> Vector3:
	for o in keep_off:
		if goal != Vector3.INF and p.distance_to(goal) > 200.0:
			var by := goal.distance_to(o.world)
			if by < (o.radius as float) + gap and Galaxy._seg_dist(o.world, p, goal) > minf(o.radius, by - 1.0):
				continue
		var to: Vector3 = (o.world as Vector3) - p
		var along := to.dot(dir)
		var least: float = (o.radius as float) + gap
		if along <= 0.0 or to.length() - least > 700.0:
			continue
		var off := dir * along - to
		var by_it := off.length()
		if by_it < least:
			off = off.normalized() if off.length() > 1.0 else dir.cross(Vector3.UP).normalized()
			# Well to the side of it if it's straight ahead, and only just if it's only just in the way: or whoever's passing would twitch.
			dir = (to + off * lerpf(least * 1.15, least, by_it / least)).normalized() if to.length() > least else (off - to.normalized() * 0.3).normalized()
	return dir


## Whether a planet, moon or station stands between two places.
func hidden(a: Vector3, b: Vector3) -> bool:
	return near.any(func(o): return Galaxy._seg_dist(o.world, a, b) < (o.radius as float))


## The same, for a ship that wants this much room.
func in_the_way(a: Vector3, b: Vector3, gap: float) -> bool:
	return keep_off.any(func(o): return Galaxy._seg_dist(o.world, a, b) < (o.radius as float) + gap)


## Visible bodies with their displayed (possibly pushed-out) global positions.
func visible_bodies() -> Array:
	var out: Array = []
	for b in body_vis:
		if b.node.visible:
			out.append({"id": b.data.id, "pos": b.node.global_position, "name": b.data.name, "kind": b.data.kind, "sector": b.data.sector, "radius": b.data.radius})
	return out


# --- Per frame ----------------------------------------------------------------------------

## How many times further off than it is a planet looks, from this far outside its sector.
static func stretch(excess: float) -> float:
	return 1.0 + (STRETCH - 1.0) * smoothstep(0.0, STRETCH_LEN, excess)


## Whether a place is in a cluster of rocks, or by one.
func among(p: Vector3) -> bool:
	for rk in rocks:
		var cl: Dictionary = rk.data
		if p.distance_to(cl.center) < cl.extent and absf(p.y - (cl.center as Vector3).y) < (cl.sigma as float) * 2.0 \
				and (cl.kind != "belt" or absf(p.distance_to(cl.center) - (cl.radius as float)) < (cl.sigma as float) * 2.5):
			return true
	return false


func update(delta: float, player_local: Vector3, cam_local: Vector3, vel := Vector3.ZERO) -> void:
	var player_world := player_local + center
	wall_mat.set_shader_parameter("player_pos", player_local)
	flyers = [{"id": Galaxy.player_id, "pos": player_world, "vel": vel, "among": among(player_world)}]
	slip.whose = Galaxy.player_id
	slipped = slip.update(delta, flyers, not quiet).get(Galaxy.player_id, {})
	_dark_t -= delta
	if _dark_t <= 0.0:
		_dark_t = 1.0
		Galaxy.refresh_dark()
		_show_dark()
	for gn in gate_nodes:
		var g: Dictionary = gn.gate
		gn.node.visible = g.sector == current or (g.world.origin as Vector3).distance_to(player_world) < GATE_NEAR
	ast_time += delta
	rock_mat.set_shader_parameter("sim_time", ast_time)
	for rk in rocks:
		var cl: Dictionary = rk.data
		var show: bool = cl.sector == current or player_world.distance_to(cl.center) < (cl.extent as float) * 1.5
		for n in rk.nodes:
			n.visible = show
	for sv in station_vis:
		var st: Dictionary = sv.data
		sv.node.visible = st.sector == current or (st.world as Vector3).distance_to(player_world) < GATE_NEAR
		(sv.ring as Node3D).rotation.y = ast_time * 0.05
	for b in body_vis:
		var node: Node3D = b.node
		if not node.visible:
			continue
		b.appear = minf(1.0, b.appear + delta * 0.7)
		var data: Dictionary = b.data
		var world: Vector3 = data.world
		var haze := 0.0
		if data.sector == current:
			node.position = world
		else:
			# Push neighbour bodies out along the view ray: not at all at that sector's border.
			var excess: float = Galaxy.hex_sdf(player_world, data.sector)
			var factor := stretch(excess)
			var rel := (world - center) - cam_local
			node.global_position = cam_local + rel * factor
			haze = HAZE * (factor - 1.0) / (STRETCH - 1.0)
		(b.mat as ShaderMaterial).set_shader_parameter("haze", haze)
		node.scale = Vector3.ONE * data.radius * ease(b.appear, 0.5)
	_near_t -= delta
	if _near_t <= 0.0:
		_near_t = 0.5
		look_near(player_world)
	if not WorldServer.joined():   # a game that's joined the world decides none of it: the server does (NET-2)
		_decide(delta)
	else:
		docks.show_all(delta, flyers)


## What's decided here, for a server (NET-2): everything that flies and everything that's put in anybody's way, round whoever's flying
## (`who`, as Flyers has them), with nothing drawn for anyone and no player of this game's own. Combat is stepped by whoever calls this.
func decide(delta: float, who: Array) -> void:
	flyers = who
	if not quiet:
		slip.step_all(delta, flyers)
	_near_t -= delta
	if _near_t <= 0.0:
		_near_t = 0.5
		# The docks of every sector somebody's flying in stand (set_current_sector puts up the one, for a game by itself).
		var here: Array = []
		for f in flyers:
			var c := Galaxy.hex_of(f.pos)
			if Galaxy.sectors.has(c) and not here.has(c):
				here.append(c)
		here.sort()
		if here != _stood:
			_stood = here
			var bodies: Array = []
			for c in here:
				bodies.append_array(Galaxy.sectors[c].bodies)
			docks.put_up(bodies)
		near = []
		keep_off = []
		for f in flyers:   # what ships keep off and what stops a shot, round each of them
			var had := near
			var kept := keep_off
			look_near(f.pos)
			near = had + near.filter(func(o): return not had.has(o))
			keep_off = kept + keep_off.filter(func(o): return not kept.any(func(k): return k.world == o.world))
	_decide(delta)


func _decide(delta: float) -> void:
	loose.update(delta, flyers)
	if quiet:
		return
	fleets.update(delta, flyers)
	sieges.update(delta, flyers)
	ambient.update(delta, flyers)
	events.update(delta, flyers)
	docks.update(delta, flyers)
	guns.update(delta, flyers)


## Finds what's round a place, for ships to keep off and for what stands in the way of a shot.
func look_near(at: Vector3) -> void:
	near = (Galaxy.bodies + Galaxy.stations).filter(func(o): return at.distance_to(o.world) < 14000.0)
	keep_off = near + docks.by(at, 3500.0).map(func(s): return {"world": s.xf.origin, "radius": DockingStation.BALL})


# --- Effects -------------------------------------------------------------------------------

func flash(p: Vector3, tint: Color, size: float) -> void:
	var q := MeshInstance3D.new()
	q.mesh = QuadMesh.new()
	q.material_override = flash_mat
	q.extra_cull_margin = 500.0
	q.position = p
	add_child(q)
	q.set_instance_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	var tw := q.create_tween()
	tw.tween_method(func(v: float): q.set_instance_shader_parameter("intensity", v), 4.0, 0.0, 0.8)
	tw.parallel().tween_method(func(v: float): q.set_instance_shader_parameter("base_size", v), size * 0.2, size, 0.8)
	tw.tween_callback(q.queue_free)


# --- Collisions ---------------------------------------------------------------------------

## Keeps ships from passing through each other. Other ships that overlap are pushed apart.
## The player (player: a capsule in world coordinates, plus vel) bounces off another ship as
## off a planet: they get the whole push-out, returned for main to apply and bounce on, and
## the other ship is knocked away. With no player ({}), as on a server, it's only the others, wherever they are.
func separate_ships(player: Dictionary) -> Vector3:
	var caps: Array = []
	for s in combat.ships:
		if (player.is_empty() or (s.pos as Vector3).distance_squared_to(player.pos) < SEPARATE_RANGE * SEPARATE_RANGE) and not s.has("fixed"):   # Docks keeps the player off those
			caps.append({"ship": s, "cap": SpaceFlight.capsule(s.hull, s.pos, s.dir)})
	# Only the pairs close enough to touch, or this would be the slowest thing in the game.
	var pairs: Array = []
	for i in caps.size():
		var a: Dictionary = caps[i].cap
		for j in range(i + 1, caps.size()):
			var b: Dictionary = caps[j].cap
			var reach: float = a.r + a.half + b.r + b.half
			if (a.pos as Vector3).distance_squared_to(b.pos) < reach * reach:
				pairs.append([caps[i], caps[j]])
	var player_push := Vector3.ZERO
	var me := player.duplicate()
	# A few passes, so a pile of ships sorts itself out rather than shuffling the overlap on.
	for pass_i in 4:
		for a in caps if not me.is_empty() else []:
			var pp := SpaceFlight.capsule_push(me, a.cap)
			if pp != Vector3.ZERO:
				player_push += pp
				me.pos = (me.pos as Vector3) + pp
				_knock_ship(a.ship, -pp.normalized(), player.get("vel", Vector3.ZERO))
		for pair in pairs:
			var push := SpaceFlight.capsule_push(pair[0].cap, pair[1].cap)
			if push != Vector3.ZERO:
				_move_body(pair[0], push * 0.5)
				_move_body(pair[1], -push * 0.5)
	return player_push


## Velocity after bouncing off a surface with normal n (pointing away from it): the part
## into the surface is reflected, and the ship loses speed, as the player does off a planet.
static func knock_off(vel: Vector3, n: Vector3) -> Vector3:
	var vn := vel.dot(n)
	if vn >= 0.0:
		return vel
	return (vel - n * vn * 1.3) * 0.6


## Another ship hit by the player (moving at pvel) is knocked away along n, at half the speed
## they met at; it recovers its course as the knock decays.
func _knock_ship(s: Dictionary, n: Vector3, pvel: Vector3) -> void:
	if docks.has(s):
		return
	var v: Vector3 = (s.vel as Vector3) + (s.knock as Vector3)
	var closing := -(v - pvel).dot(n)
	if closing > 0.0:
		s.knock = (s.knock as Vector3) + n * closing * 0.5


func _move_body(b: Dictionary, by: Vector3) -> void:
	if docks.has(b.ship):
		return   # it goes its own way, and others round it
	b.cap.pos = (b.cap.pos as Vector3) + by
	b.ship.pos = (b.ship.pos as Vector3) + by


# --- Sensors ------------------------------------------------------------------------------

## What can be looked up that isn't a ship: planets and moons in sight, docking and service stations, and gates. In world
## coordinates, where it's seen: {id, kind ("planet", "moon", "dock", "station" or "gate"), name, cls, pos, radius, dist (to its
## surface), near (enough to be picked without aiming at it), planet (the one it's to do with), gate}.
func places(p: Vector3) -> Array:
	var out: Array = []
	for b in body_vis:
		if b.node.visible:
			var d: Dictionary = b.data
			var off: float = maxf(0.0, p.distance_to(d.world) - (d.radius as float))
			out.append({"id": "b%d" % d.id, "kind": d.kind, "name": d.name, "cls": "Planet" if d.kind == "planet" else "Moon", "pos": (b.node as Node3D).global_position + center,
				"radius": d.radius, "dist": off, "near": d.sector == current, "planet": d.id})
	for port in docks.ports.values():
		for i in port.at.size():
			var at: Vector3 = port.at[i].origin
			var off := p.distance_to(at)
			if off < 9000.0:
				out.append({"id": "d%d.%d" % [port.body.id, i], "kind": "dock", "name": "%s Dock %d" % [port.body.name, i + 1], "cls": "Docking station", "pos": at,
					"radius": 130.0, "dist": off, "near": off < 4000.0, "planet": port.body.id})
	for i in station_vis.size():
		var sv: Dictionary = station_vis[i]
		if sv.node.visible:
			out.append({"id": "s%d" % i, "kind": "station", "name": sv.data.name, "cls": "Service station", "pos": sv.data.world, "radius": sv.data.radius,
				"dist": maxf(0.0, p.distance_to(sv.data.world) - (sv.data.radius as float)), "near": true, "planet": sv.data.holder})
	for g in current_gates():
		var at: Vector3 = g.world.origin
		var hop: bool = g.kind.begins_with("hop")
		out.append({"id": "g%d" % g.id, "kind": "gate", "name": g.label, "cls": ("Hop lane, dark, way %s" if hop and Galaxy.lane_dark(g.hop) else "Hop lane, way %s" if hop else "Lattice gate, way %s") % ("in" if GateBuilder.is_entry(g) else "out"), "pos": at,
			"radius": GateBuilder.size_for(g).x * 0.5, "dist": p.distance_to(at), "near": GateBuilder.is_entry(g), "gate": g,
			"planet": Galaxy.gate_holder(g)})
	return out


## Every ship within sensor range of p (world coordinates), nearest first:
## {id, name, cls, pos, vel, hp_frac, hostile, pirate, friend, test, radius, dist, docked, ship}.
func contacts(p: Vector3) -> Array:
	var near: Array = []
	for s in combat.ships:
		var d := p.distance_to(s.pos)
		if d > Combat.SENSOR_RANGE:
			continue
		var sim: bool = s.kind == "sim"
		near.append({"id": "c%d" % s.id, "name": s.crew.name_of(s) if sim else s.name, "cls": s.hull.name, "pos": s.pos, "vel": s.vel, "test": not sim,
			"hp_frac": (s.hp as float) / (s.max_hp as float), "hostile": s.crew.is_hostile(s) if sim else s.kind != "dummy",
			"pirate": sim and s.crew.is_pirate(s), "friend": sim and s.crew.is_friend(s), "radius": s.radius, "dist": d, "docked": docks.has(s), "ship": s, "event": s.get("event", false)})
	near.sort_custom(func(a, b): return a.dist < b.dist)
	return near
