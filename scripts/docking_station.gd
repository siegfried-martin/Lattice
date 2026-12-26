class_name DockingStation
## The stations round a planet or moon: the simulation's outer defences (PRD-21, MIL-25), and where ships put in
## (OPN-4). Two upright columns with a gun turret at each end, a bridge joining them near the top and another near the
## bottom, and a small bridge out from the far side of each. Large ships dock four at a time in the bay between the
## columns, two over two, and small ones over and under the bridges at the sides, two to each. Placeholders: the guns
## don't fire, and nothing here can be hurt.
##
## A station's own axes: x along it, y up, z out into space, away from the planet. Ships dock nose in, along -z.
## This is what a station is like. Docks (docks.gd) puts them up and runs them.

const UP := 240.0              # how far over a planet's surface they stand, and over a moon's
const UP_MOON := 200.0
const COL_X := 108.0           # the columns' middles
const COL_R := 18.0            # solid within this of a column's middle
const COL_HALF := 100.0        # half as tall as one is, turrets and all, less the round ends
const BRIDGE_Y := 80.0
const BRIDGE_R := 8.0
const ARM_X := 192.0           # the end of a side bridge
const ARM_R := 3.0
const DEEP := 20.0             # half as far as the bridges go, front to back
const BALL := 205.0            # a ball round all of it, for those who steer clear
const ROOM := 100.0            # and this much between a station's ball and a moon or a gate, at the least
const ROADS := 500.0           # ships come and go by a place this far out from it
const LARGE := 4               # slots for large ships, the first ones
const SMALL := 8
const SLOTS := LARGE + SMALL
const SMALL_SHIP := Vector3(18.0, 9.0, 30.0)   # the biggest that goes at the sides

static var _hull: ArrayMesh
static var _turret: ArrayMesh


static func up(b: Dictionary) -> float:
	return UP if b.kind == "planet" else UP_MOON


## How many a planet has, with its stations at this level (MIL-25): 2 if it's weakly defended, 3, or 4 if it's strong.
## A moon has one fewer.
static func count(b: Dictionary, level: int) -> int:
	return (2 if level <= 5 else 3 if level <= 9 else 4) - (0 if b.kind == "planet" else 1)


## Where they stand: spread evenly round the planet, a little over and under its middle, turned so that they're as clear
## as can be of the moons, gates and lanes about it. gates: the places to keep clear of.
static func places(b: Dictionary, level: int, others: Array, gates: PackedVector3Array) -> Array:
	var n := count(b, level)
	var r: float = (b.radius as float) + up(b)
	var best: Array = []
	var best_gap := -INF
	for k in 12:
		var out: Array = []
		var least := INF
		for i in n:
			# Each can stand a little to the side of its even share, or higher or lower, if there's more room there.
			var its: Transform3D
			var its_gap := -INF
			var side := 1.0 if (i + int(b.id)) % 2 == 0 else -1.0
			for y in [0.18 * side, -0.18 * side, 0.5 * side, -0.5 * side]:
				for shift in [0.0, 0.12, -0.12, 0.24, -0.24, 0.36, -0.36]:
					var ang: float = (b.seed as float) + TAU * (i + k / 12.0) / n + shift
					var way := Vector3(cos(ang), 0.0, sin(ang))
					var at: Vector3 = b.world + (way + Vector3.UP * y).normalized() * r
					var gap := INF   # what's left over once everything has the room it needs
					for p in [at, at + way * ROADS]:   # the way in counts as much as the place itself
						for o in others:
							gap = minf(gap, (p as Vector3).distance_to(o.world) - (o.radius as float) - BALL - ROOM)
						for g in gates:
							gap = minf(gap, (p as Vector3).distance_to(g) - BALL - ROOM)
					for other in out:
						gap = minf(gap, at.distance_to(other.origin) - BALL * 2.0)
					if gap > its_gap:
						its_gap = gap
						its = Transform3D(Basis.looking_at(-way, Vector3.UP), at)
					if gap > ROOM:
						break
				if its_gap > 0.0:
					break
			out.append(its)
			least = minf(least, its_gap)
		if least > best_gap:
			best_gap = least
			best = out
	return best


static func small(hull: Dictionary) -> bool:
	var s: Vector3 = hull.size
	return s.x <= SMALL_SHIP.x and s.y <= SMALL_SHIP.y and s.z <= SMALL_SHIP.z


## The slots a ship of this hull can use.
static func slots_for(hull: Dictionary) -> Array:
	return range(LARGE, SLOTS) if small(hull) else range(LARGE)


## The middle of a slot, in the station's own axes.
static func slot(i: int) -> Vector3:
	if i < LARGE:
		return Vector3(43.0 * (1.0 if i % 2 == 0 else -1.0), 35.0 * (1.0 if i < 2 else -1.0), 0.0)
	var k := i - LARGE
	return Vector3((142.0 + 30.0 * (k / 4)) * (1.0 if k % 2 == 0 else -1.0), 13.0 * (1.0 if k % 4 < 2 else -1.0), 0.0)


## How far from a slot's middle a ship may be and still be in it.
static func room(i: int) -> Vector3:
	return Vector3(42.0, 34.0, 60.0) if i < LARGE else Vector3(15.0, 15.0, 25.0)


## What's solid, as capsules in the station's own axes: {pos, axis, r, half}.
static func parts() -> Array:
	var out: Array = []
	for s in [-1.0, 1.0]:
		out.append({"pos": Vector3(s * COL_X, 0, 0), "axis": Vector3.UP, "r": COL_R, "half": COL_HALF})
		out.append({"pos": Vector3(0, s * BRIDGE_Y, 0), "axis": Vector3.RIGHT, "r": BRIDGE_R, "half": COL_X})
		out.append({"pos": Vector3(s * (COL_X + ARM_X) * 0.5, 0, 0), "axis": Vector3.RIGHT, "r": ARM_R, "half": (ARM_X - COL_X) * 0.5})
		out.append({"pos": Vector3(s * ARM_X, 0, 0), "axis": Vector3.UP, "r": ARM_R, "half": 16.0})
	return out


## Where its four turrets are, upside down at the bottom.
static func turrets() -> Array:
	var out: Array = []
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			out.append(Transform3D(Basis.IDENTITY if y > 0.0 else Basis(Vector3.BACK, PI), Vector3(x * COL_X, y * 98.0, 0.0)))
	return out


## Everything but the turrets.
static func mesh() -> ArrayMesh:
	if _hull != null:
		return _hull
	var hull: Array = []
	var dark: Array = []
	var green: Array = []
	var amber: Array = []
	for s in [-1.0, 1.0]:
		var x: float = s * COL_X
		hull.append([MeshUtil.cylinder(13.0, 13.0, 180.0, 8), Vector3(x, 0, 0)])
		dark.append([MeshUtil.cylinder(17.5, 17.5, 20.0, 24), Vector3(x, 0, 0)])
		for t in [-1.0, 1.0]:
			hull.append([MeshUtil.cylinder(18.0 if t > 0.0 else 13.0, 13.0 if t > 0.0 else 18.0, 12.0, 8), Vector3(x, t * 86.0, 0)])
			dark.append([MeshUtil.cylinder(16.0, 16.0, 6.0, 24), Vector3(x, t * 95.0, 0)])
			amber.append([MeshUtil.cylinder(18.0, 18.0, 1.2, 24), Vector3(x, t * 10.5, 0)])
			dark.append([MeshUtil.box(30.0, 14.0, 20.0), Vector3(x, t * BRIDGE_Y, 0)])
			for z in [-13.2, 13.2]:
				amber.append([MeshUtil.box(2.0, 26.0, 0.8), Vector3(x, t * 40.0, z)])
			# A side bridge's slots, over it and under it.
			for i in 2:
				var at := Vector3(s * (142.0 + 30.0 * i), t * ARM_R, 0)
				dark.append([MeshUtil.box(9.0, 3.0, 16.0), at])
				green.append([MeshUtil.box(12.0, 0.8, 1.2), at + Vector3(0, t * 1.0, 9.0)])
		hull.append([MeshUtil.box(ARM_X - COL_X, 5.0, 9.0), Vector3(s * (COL_X + ARM_X) * 0.5, 0, 0)])
		hull.append([MeshUtil.box(5.0, 34.0, 14.0), Vector3(s * ARM_X, 0, 0)])
		amber.append([MeshUtil.box(5.6, 1.2, 14.6), Vector3(s * ARM_X, 15.0, 0)])
		amber.append([MeshUtil.box(5.6, 1.2, 14.6), Vector3(s * ARM_X, -15.0, 0)])
		# The bridges over and under the bay, with the clamps that hold the ships in it.
		hull.append([MeshUtil.box(COL_X * 2.0, 9.0, DEEP * 2.0), Vector3(0, s * BRIDGE_Y, 0)])
		for z in [-DEEP, DEEP]:
			dark.append([MeshUtil.box(COL_X * 2.0 - 26.0, 4.0, 4.0), Vector3(0, s * (BRIDGE_Y - 6.0), z)])
		for i in 2:
			var at := Vector3(slot(i).x, 0, 0)
			for z in [-14.0, 14.0]:
				dark.append([MeshUtil.box(3.0, 22.0, 5.0), at + Vector3(-11.0, s * 65.0, z)])
				dark.append([MeshUtil.box(3.0, 22.0, 5.0), at + Vector3(11.0, s * 65.0, z)])
			green.append([MeshUtil.box(34.0, 1.2, 1.2), at + Vector3(0, s * (BRIDGE_Y - 6.0), DEEP + 2.4)])
	_hull = _put_together([[hull, ShipMesh._mat(Color(0.55, 0.57, 0.6), 0.6, 0.45)], [dark, ShipMesh._mat(Color(0.22, 0.24, 0.27), 0.6, 0.5)],
		[green, ShipMesh._glow_mat(GateBuilder.ON_TINT)], [amber, ShipMesh._glow_mat(Color(1.0, 0.7, 0.35))]])
	return _hull


## A turret, standing on its ring, its guns along -z.
static func turret_mesh() -> ArrayMesh:
	if _turret != null:
		return _turret
	var hull: Array = [[MeshUtil.box(22.0, 12.0, 24.0), Vector3(0, 7.0, 0)], [MeshUtil.box(14.0, 5.0, 14.0), Vector3(0, 15.0, 3.0)]]
	var dark: Array = []
	for x in [-6.0, 6.0]:
		dark.append([MeshUtil.box(3.4, 3.4, 34.0), Vector3(x, 7.0, -26.0)])
	var amber: Array = [[MeshUtil.box(6.0, 1.2, 6.0), Vector3(0, 18.0, 3.0)]]
	_turret = _put_together([[hull, ShipMesh._mat(Color(0.5, 0.52, 0.56), 0.6, 0.45)], [dark, ShipMesh._mat(Color(0.2, 0.22, 0.25), 0.6, 0.5)],
		[amber, ShipMesh._glow_mat(Color(1.0, 0.45, 0.3))]])
	return _turret


static func _put_together(groups: Array) -> ArrayMesh:
	var out: ArrayMesh = null
	for g in groups:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in g[0]:
			st.append_from(part[0], 0, Transform3D(Basis.IDENTITY, part[1]))
		st.set_material(g[1])
		out = st.commit(out)
	return out
