class_name KitShips
## The cultures' ships (MIL-34), put together from the culture kit (docs/concept-art/culture-kit): a model for each part in
## models/culture/, and layout.json there, which says where each part goes on each ship. What comes of it is what ShipDesigns
## makes of its own parts: a hull to draw, and where it fires from.
##
## In the kit a ship stands on its keel with its stern at the origin; here its middle is at the origin, as every ship's is.

const DIR := "res://models/culture/"
const SURFACE := {"hull": ShipKit.HULL, "dark_metal": ShipKit.DARK, "faction_stripe": ShipKit.STRIPE, "glass": ShipKit.GLASS, "engine_glow": ShipKit.GLOW,
	"scrap": ShipKit.SCRAP}
# What's fitted, as the kit names it, and where that fires from.
const FIRES := {
	"CTA light cannon": "muzzles", "CTA heavy cannon": "muzzles", "Flaxian cannon": "muzzles",
	"Smaxian laser": "lenses",
	"Smaxian javelin rack": "launchers", "Traxian missile launcher": "launchers", "Flaxian missile launcher": "launchers",
	"Smaxian blocker": "racks", "Traxian mine layer": "racks", "Flaxian conventional bomb": "racks", "Flaxian EMP bomb": "racks",
}

# Open mounts besides the kit's own, so that each of these has room for another turret, if it has one, and otherwise another gun (MIL-37):
# what kind, which way it faces, and where, in the kit's measure. They're on flat hull, clear of what docks there.
const MORE := {
	"smaxian_piglet": [["half", Vector3.DOWN, Vector3(0, 0.3, -6.8)]],
	"smaxian_warthog": [["full", Vector3.UP, Vector3(-5.2, 5.3, -7.2)], ["full", Vector3.UP, Vector3(5.2, 5.3, -7.2)]],
	"smaxian_scout": [["half", Vector3.DOWN, Vector3(0, 0.6, -10.8)]],
	"smaxian_destroyer": [["half", Vector3.UP, Vector3(0, 9.54, -16.2)]],
	"smaxian_war_boar": [["full", Vector3.UP, Vector3(-5.5, 18.9, -57.0)], ["full", Vector3.UP, Vector3(5.5, 18.9, -57.0)]],
	"traxian_weapon_master": [["pair", Vector3.RIGHT, Vector3(2.35, 0, -12.0)]],
	"traxian_siege_master": [["half", Vector3.UP, Vector3(-4.0, 2.35, -11.8)], ["half", Vector3.UP, Vector3(4.0, 2.35, -11.8)]],
	"flaxian_wasp": [["half", Vector3.DOWN, Vector3(-2.5, 1.26, -5.2)], ["half", Vector3.DOWN, Vector3(2.5, 1.26, -5.2)]],
	"flaxian_hornet": [["half", Vector3.DOWN, Vector3(-1.8, 1.52, -9.5)], ["half", Vector3.DOWN, Vector3(1.8, 1.52, -9.5)]],
	"flaxian_mantis": [["half", Vector3.DOWN, Vector3(-6.2, 1.77, -16.5)], ["half", Vector3.DOWN, Vector3(6.2, 1.77, -16.5)]],
	"flaxian_dragonfly": [["pair", Vector3.UP, Vector3(-9.0, 4.78, -37.5)], ["pair", Vector3.UP, Vector3(9.0, 4.78, -37.5)]],
	"flaxian_light_carrier": [["pair", Vector3.UP, Vector3(0, 16.85, -37.5)], ["pair", Vector3.DOWN, Vector3(0, 6.68, -138.0)]],
	"flaxian_heavy_carrier": [["square", Vector3.UP, Vector3(0, 25.12, -162.0)]],
}
# How an open mount of each kind is made up.
const OPEN := {"half": [["mount_S", 0.0, 0.5]], "pair": [["mount_S", -0.55, 0.5], ["mount_S", 0.55, 0.5]], "full": [["mount_S", 0.0, 1.0]], "square": [["mount_M_open", 0.0, 1.0]]}

static var _layout := {}
static var _parts := {}
static var _made := {}


static func layout() -> Dictionary:
	if _layout.is_empty():
		_layout = JSON.parse_string(FileAccess.get_file_as_string(DIR + "layout.json")).ships
		for key in MORE:
			for i in MORE[key].size():
				_layout[key].sockets["X%d" % (i + 1)] = _open(MORE[key][i])
	return _layout


## One of those as the layout would have it.
static func _open(m: Array) -> Dictionary:
	var basis := func(b: Basis) -> Array: return [b.x, b.y, b.z].map(func(v): return [v.x, v.y, v.z])
	var up: Vector3 = m[1]
	var at: Vector3 = m[2]
	return {"mount": m[0], "position": [at.x, at.y, at.z], "basis_xyz": basis.call(Basis(up.cross(Vector3.BACK), up, Vector3.BACK)), "fitted": null,
		"parts": OPEN[m[0]].map(func(p): return {"part": p[0], "position": [p[1], 0.0, 0.0], "basis_xyz": basis.call(Basis.from_scale(Vector3.ONE * (p[2] as float)))})}


## A part's triangles by surface ({v, n} each), the box round it, and the colour of its plating.
static func part(name: String) -> Dictionary:
	if _parts.has(name):
		return _parts[name]
	var out := {"tris": [], "box": AABB(), "paint": ShipMesh.NEUTRAL}
	for i in ShipKit.SURFACES:
		out.tris.append({"v": PackedVector3Array(), "n": PackedVector3Array()})
	var scene: PackedScene = load(DIR + name + ".glb")
	assert(scene != null, "no part called %s" % name)
	var root := scene.instantiate()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false) + ([root] if root is MeshInstance3D else []):
		var at: Transform3D = _from_root(m, root)
		var mesh: Mesh = (m as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			var kind := (mat.resource_name if mat != null else "hull").get_slice(".", 0)
			assert(SURFACE.has(kind), "%s has a surface of %s" % [name, kind])
			if kind == "hull" and mat is BaseMaterial3D:
				out.paint = (mat as BaseMaterial3D).albedo_color
			var arrays := mesh.surface_get_arrays(i)
			var v: PackedVector3Array = at * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var n: PackedVector3Array = Transform3D(at.basis.orthonormalized(), Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			var to: Dictionary = out.tris[SURFACE[kind]]
			if arrays[Mesh.ARRAY_INDEX] == null:
				to.v.append_array(v)
				to.n.append_array(n)
			else:
				for k in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
					to.v.append(v[k])
					to.n.append(n[k])
			for p in v:
				out.box = AABB(p, Vector3.ZERO) if first else out.box.expand(p)
				first = false
	root.free()
	_parts[name] = out
	return out


static func _from_root(node: Node, root: Node) -> Transform3D:
	var at := Transform3D()
	var n := node
	while n != null and n is Node3D:
		at = (n as Node3D).transform * at
		if n == root:
			break
		n = n.get_parent()
	return at


## Draws a part into a kit, in the kit's present axes.
static func draw(kit: ShipKit, name: String) -> void:
	var p := part(name)
	for s in ShipKit.SURFACES:
		if not p.tris[s].v.is_empty():
			kit.add(s, p.tris[s].v, p.tris[s].n)


## A part of a turret that turns, as a mesh of its own: [[part, where, how big], ...] about the turret's own origin.
static func turning(parts: Array) -> ArrayMesh:
	var kit := ShipKit.new()
	for p in parts:
		kit.within(Transform3D(Basis.from_scale(Vector3.ONE * (p[2] as float)), p[1]), func(): draw(kit, p[0]))
	return kit.body()


## {kit, hull, turrets: [{base, pivot, k, basis, laser, house, guns}], muzzles, lenses, racks, launchers, sockets: [{name, takes, at, fit}],
## docks: [{ship, at}], paint}, as ShipDesigns.assemble gives. A turret's basis is its mount's: which way is up for it.
## scale: how big against the kit's own size, which is a proposal: a ship has to fit where ships dock (MIL-25).
## changed: {mount: the part that's on it now, or ""}, where that isn't what it was built with (MIL-37).
static func of(key: String, scale := 1.0, changed := {}, tier := 0) -> Dictionary:
	var made := key + str(changed)
	if _made.has(made):
		return _made[made]
	var ship: Dictionary = layout()[key]
	# Where its middle is: of the hull alone, as its weapons stand out from it.
	var bare := ShipKit.new()
	for h in ship.hull:
		bare.within(_xf(h), func(): draw(bare, h.part))
	var to_middle := Transform3D(Basis.from_scale(Vector3.ONE * scale), -bare.bounds().get_center() * scale)
	var kit := ShipKit.new()
	var out := {"kit": kit, "turrets": [], "muzzles": [], "lenses": [], "racks": [], "launchers": [], "sockets": [], "docks": [], "muzzle_on": [], "paint": part(ship.hull[0].part).paint}
	kit.xf = to_middle
	for h in ship.hull:
		kit.within(_xf(h), func(): draw(kit, h.part))
	kit.xf = Transform3D()
	out.hull = kit.bounds()
	var names: Array = ship.sockets.keys()
	names.sort()
	for name in names:
		var s: Dictionary = ship.sockets[name]
		var at := to_middle * _xf(s)
		var fitted: String = s.fitted if s.fitted != null else ""
		out.sockets.append({"name": name, "takes": s.mount, "at": at, "fit": fitted})
		if changed.has(name):
			Fittings.draw(kit, changed[name], s.mount, tier, at, out, name)
			continue
		var house: Array = []
		var guns: Array = []
		var weapon := ""
		for p in s.parts:
			var local := _xf(p)
			var k := local.basis.x.length() * scale
			var name_of: String = p.part
			if name_of.ends_with("_guns"):
				guns.append([name_of, local.origin * scale, k])
			elif name_of.ends_with("_yaw") or name_of == "S_turret_shield":
				house.append([name_of, local.origin * scale, k])   # turned as the kit shows it; here it's turned by where it aims
			else:
				kit.fine = true
				kit.within(at * local, func(): draw(kit, name_of))
				kit.fine = false
				if not name_of.begins_with("mount_") and not name_of.ends_with("_base") and name_of != "M_capital_barbette":
					weapon = name_of
		if not guns.is_empty():
			var up: Vector3 = guns[0][1]
			var turn := at.basis.orthonormalized()
			out.turrets.append({"base": at.origin, "pivot": at.origin + turn * up, "k": guns[0][2],
				"basis": turn, "laser": "laser" in fitted.to_lower(), "house": house, "guns": guns.map(func(g): return [g[0], Vector3.ZERO, g[2]]), "lift": up, "mount": name})
		elif FIRES.has(fitted) and weapon != "":
			out[FIRES[fitted]].append(at * (fires_from(weapon, FIRES[fitted]) * _xf(s.parts[-1]).basis.x.length()))
			if FIRES[fitted] == "muzzles":
				out.muzzle_on.append(name)
	var docks: Array = ship.docks.keys()
	docks.sort()
	for name in docks:
		out.docks.append({"ship": ship.docks[name].ship, "at": to_middle * _xf(ship.docks[name])})
	_made[made] = out
	return out


## Where a weapon's model fires from, about its own origin: a gun and a laser from the front of them, the rest from on top.
static func fires_from(weapon: String, kind: String) -> Vector3:
	var box: AABB = part(weapon).box
	return Vector3(0.0, box.get_center().y, box.position.z) if kind in ["muzzles", "lenses"] else Vector3(0.0, box.end.y, 0.0)


## A place in the layout: where, and its three axes with their scale.
static func _xf(o: Dictionary) -> Transform3D:
	var b: Array = o.basis_xyz
	return Transform3D(Basis(_v(b[0]), _v(b[1]), _v(b[2])), _v(o.position))


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
