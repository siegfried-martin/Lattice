class_name Towers
## The defence towers round a planet or moon: the simulation's outer defences, its stations (PRD-21, MIL-25), as
## something to see. They mark the edge of a planet's own space, and a ship can dock at one (OPN-4). Placeholders:
## they don't fire, and can't be hurt.

const UP := 200.0              # how far over a planet's surface they stand, and over a moon's
const UP_MOON := 125.0
const FEWEST := 4              # round a planet with a first level of stations, and round a moon
const FEWEST_MOON := 3
const MORE := 2                # for each level after that
const MORE_MOON := 1
const MOST := 20
const MOST_MOON := 10
const R := 14.0                # a tower is solid within this of its upright core
const HALF := 32.0             # and this is half the core's length
const KEEP_OFF := 44.0         # what others steer round, as a ball
const DOCK_GAP := 15.0         # a ship can dock from this near, hull to hull
const DOCK_SPEED := 10.0       # going no faster than this, in m/s
const DOCK_SIDE := 0.5         # with its nose at least 60 degrees off the tower, and the tower not above or below
const GUIDE_GAP := 90.0        # the pilot is told what's missing from this near
const GUIDE_SPEED := 40.0      # if they're going slowly enough to mean it

static var _mesh: ArrayMesh


static func up(b: Dictionary) -> float:
	return UP if b.kind == "planet" else UP_MOON


## How many a planet has, with its stations at this level. There's always a first level's worth.
static func count(b: Dictionary, level: int) -> int:
	return mini(FEWEST + MORE * maxi(0, level - 1), MOST) if b.kind == "planet" else mini(FEWEST_MOON + MORE_MOON * maxi(0, level - 1), MOST_MOON)


## Where a planet's towers stand, in world coordinates, spread evenly round it. They all stand upright.
static func places(b: Dictionary, level: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := count(b, level)
	var r: float = (b.radius as float) + up(b)
	for i in n:
		var y := 0.85 * (1.0 - 2.0 * (i + 0.5) / n)
		var ang: float = (b.seed as float) + i * PI * (3.0 - sqrt(5.0))
		out.append(b.world + Vector3(cos(ang) * sqrt(1.0 - y * y), y, sin(ang) * sqrt(1.0 - y * y)) * r)
	return out


## A tower as something to bump into.
static func capsule(p: Vector3) -> Dictionary:
	return {"pos": p, "axis": Vector3.UP, "r": R, "half": HALF}


## How a ship (a capsule) lies to a tower: {gap, hull to hull; side, whether the tower is abreast of it}.
static func lie(ship: Dictionary, p: Vector3) -> Dictionary:
	var e: Vector3 = (ship.axis as Vector3) * (ship.half as float)
	var c := Geometry3D.get_closest_points_between_segments((ship.pos as Vector3) - e, (ship.pos as Vector3) + e, p - Vector3.UP * HALF, p + Vector3.UP * HALF)
	var to := c[1] - c[0]
	var way := to.normalized()
	return {"gap": to.length() - R - (ship.r as float), "side": absf(way.dot(ship.axis)) < DOCK_SIDE and absf(way.y) < DOCK_SIDE}


## All of a planet's towers as one node, their guns facing out.
static func build(b: Dictionary, at: PackedVector3Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh()
	mm.instance_count = at.size()
	for i in at.size():
		var out: Vector3 = at[i] - (b.world as Vector3)
		mm.set_instance_transform(i, Transform3D(Basis.looking_at(Vector3(out.x, 0.0, out.z).normalized(), Vector3.UP), out))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.position = b.world
	return node


## An upright column with a gun turret at each end, a lit collar to dock at round its middle, and lights up its sides.
static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var hull: Array = [[MeshUtil.cylinder(9.0, 9.0, 66.0, 8), Vector3.ZERO]]
	var dark: Array = [[MeshUtil.cylinder(12.5, 12.5, 12.0, 24), Vector3.ZERO]]
	var green: Array = []
	var amber: Array = []
	for s in [-1.0, 1.0]:
		hull.append([MeshUtil.cylinder(13.0 if s > 0.0 else 9.0, 9.0 if s > 0.0 else 13.0, 8.0, 8), Vector3(0, s * 28.0, 0)])
		dark.append([MeshUtil.cylinder(13.0, 13.0, 4.0, 8), Vector3(0, s * 34.0, 0)])
		hull.append([MeshUtil.box(15.0, 9.0, 16.0), Vector3(0, s * 40.5, 0)])
		for x in [-4.0, 4.0]:
			dark.append([MeshUtil.box(2.2, 2.2, 22.0), Vector3(x, s * 40.5, -18.0)])
		green.append([MeshUtil.cylinder(12.9, 12.9, 1.0, 24), Vector3(0, s * 4.0, 0)])
		amber.append([MeshUtil.box(4.0, 1.0, 4.0), Vector3(0, s * 45.5, 4.0)])
		for x in [-9.0, 9.0]:
			amber.append([MeshUtil.box(0.6, 10.0, 1.2), Vector3(x, s * 16.0, 0)])
		dark.append([MeshUtil.box(1.2, 16.0, 7.0), Vector3(0, s * 16.0, 11.5)])
	for g in [[hull, ShipMesh._mat(Color(0.55, 0.57, 0.6), 0.6, 0.45)], [dark, ShipMesh._mat(Color(0.22, 0.24, 0.27), 0.6, 0.5)],
			[green, ShipMesh._glow_mat(GateBuilder.ON_TINT)], [amber, ShipMesh._glow_mat(Color(1.0, 0.7, 0.35))]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in g[0]:
			st.append_from(part[0], 0, Transform3D(Basis.IDENTITY, part[1]))
		st.set_material(g[1])
		_mesh = st.commit(_mesh)
	return _mesh
