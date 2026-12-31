class_name DockingStation
## The stations round a planet or moon: the simulation's outer defences (PRD-21, MIL-25), and where ships put in
## (MIL-10). Two upright columns with a gun turret at each end, a bridge joining them near the top and another near the
## bottom, and a small bridge out from the far side of each. Large ships dock four at a time in the bay between the
## columns, two over two, and small ones over and under the bridges at the sides, two to each.
##
## Each column is a defence tower, and far out beyond the docks there are more on their own: only a ball with guns in it, and a ring.
## A planet has two for each level of its stations, half of them on the side a siege comes from (MIL-10); and two batteries
## for each level of its planetary defences, which stay under the ground until it's besieged. Sieges (sieges.gd) fights with them.
##
## A station's own axes: x along it, y up, z out into space, away from the planet. Ships dock nose in, along -z.
## This is what a station is like. Docks (docks.gd) puts them up and runs them.

const UP := 240.0              # how far over a planet's surface they stand, and over a moon's
const UP_MOON := 200.0
const ROUND_SMALL := 265.0      # never nearer the middle of a small moon than this, or three of them run into each other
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
const SIDE_Y := 17.0           # how far over or under a side bridge a ship's middle is

const TOWER_UP := 820.0        # how far over the surface the towers on their own stand, and over a moon's
const TOWER_UP_MOON := 600.0
const TOWER_FLAT := 0.75       # and how far up and down they go, against out: spread over and under the planet, but wider than tall
const BALL_R := 10.0           # a gun turret: a ball
const RING_R := 13.5           # and the ring round one on its own
const DEEP_DOWN := 9.0         # a battery is this far down when it's put away
const LANE := 235.0            # and how far from a station, and the way in and out of it
const GOLDEN := 2.399963
const REACH_Y := 95.0          # a small ship this far over or under a side bridge can still dock at it,
const REACH_Z := 45.0          # and this far to the front or back

static var _hull: ArrayMesh
static var _guns: ArrayMesh
static var _tower: ArrayMesh
static var _wreck: ArrayMesh
static var _battery: ArrayMesh
static var _crater: ArrayMesh
static var _turret: ArrayMesh


static func up(b: Dictionary) -> float:
	return UP if b.kind == "planet" else maxf(UP_MOON, ROUND_SMALL - (b.radius as float))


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


## A planet's towers with its stations at this level, two to a level: [{xf (its middle), dock (whose column it is, or -1), x (which: -1 or 1)}].
## The docks' columns come first, one of each, then the other; then those on their own, each as far from all the rest as there's
## room for, more round the planet than over and under it, and each where it was if there are more now.
static func towers(b: Dictionary, level: int, docks: Array, others: Array, gates: PackedVector3Array) -> Array:
	var out: Array = []
	for x in [-1.0, 1.0]:
		for i in docks.size():
			if out.size() < level * 2:
				out.append({"xf": (docks[i] as Transform3D) * Transform3D(Basis.IDENTITY, Vector3(x * COL_X, 0, 0)), "dock": i, "x": x})
	if out.size() == level * 2:
		return out
	var r: float = (b.radius as float) + (TOWER_UP if b.kind == "planet" else TOWER_UP_MOON)
	var spots: Array = []   # [place, how far from the nearest tower so far]
	for i in 220:
		var ang: float = (b.seed as float) + 1.3 + i * GOLDEN
		var way := Vector3(cos(ang), 0.0, sin(ang))
		var at: Vector3 = b.world + (way + Vector3.UP * lerpf(-TOWER_FLAT, TOWER_FLAT, fposmod(i * 0.618034, 1.0))).normalized() * r
		if others.any(func(o): return at.distance_to(o.world) < (o.radius as float) + 150.0) or Array(gates).any(func(g): return at.distance_to(g) < 320.0) \
				or docks.any(func(d): return Geometry3D.get_closest_point_to_segment(at, d.origin, d.origin + d.basis.z * ROADS * 2.0).distance_to(at) < LANE):
			continue
		spots.append([at, docks.reduce(func(least, d): return minf(least, at.distance_to(d.origin)), INF)])
	while out.size() < level * 2 and not spots.is_empty():
		var best: Array = spots[0]
		for s in spots:
			if s[1] > best[1]:
				best = s
		var at: Vector3 = best[0]
		out.append({"xf": Transform3D(Basis.looking_at(((b.world as Vector3) - at) * Vector3(1, 0, 1), Vector3.UP), at), "dock": -1, "x": 0.0})
		for s in spots:
			s[1] = minf(s[1], at.distance_to(s[0]))
	return out


## Its batteries on the ground, two for each level of its planetary defences, their y straight up from it.
static func batteries(b: Dictionary, level: int) -> Array:
	var out: Array = []
	for i in level * 2:
		var ang: float = (b.seed as float) + i * GOLDEN
		var up_way: Vector3 = (Vector3(cos(ang), 0.0, sin(ang)) + Vector3.UP * [0.1, 0.5, -0.4, 0.3, -0.7, 0.75, -0.15][i % 7]).normalized()
		var side: Vector3 = up_way.cross(Vector3.UP).normalized()
		out.append(Transform3D(Basis(side, up_way, side.cross(up_way)), (b.world as Vector3) + up_way * (b.radius as float)))
	return out


## Which of these places come first in a siege from this side: their numbers, the nearest to it first.
static func facing(b: Dictionary, places_at: Array, breach: Vector3) -> Array:
	var order: Array = range(places_at.size())
	var off := places_at.map(func(p): return ((p as Vector3) - (b.world as Vector3)).normalized().dot(breach))
	order.sort_custom(func(i, j): return off[i] > off[j])
	return order


## Warships, capital ships and the two bigger sizes of merchant ship dock in the bay, and all the rest at the sides (MIL-25).
static func small(hull: Dictionary) -> bool:
	return not (Hulls.big_cargo(hull.sim_class) or Hulls.like(hull.sim_class) in [Hulls.WARSHIP, Hulls.CAPITAL])


## The slots a ship of this hull can use.
static func slots_for(hull: Dictionary) -> Array:
	return range(LARGE, SLOTS) if small(hull) else range(LARGE)


## The middle of a slot, in the station's own axes.
static func slot(i: int) -> Vector3:
	if i < LARGE:
		return Vector3(43.0 * (1.0 if i % 2 == 0 else -1.0), 35.0 * (1.0 if i < 2 else -1.0), 0.0)
	var k := i - LARGE
	return Vector3((142.0 + 30.0 * (k / 4)) * (1.0 if k % 2 == 0 else -1.0), SIDE_Y * (1.0 if k % 4 < 2 else -1.0), 0.0)


## How far from a slot's middle a ship may be and still be in it.
static func room(i: int) -> Vector3:
	return Vector3(42.0, 34.0, 60.0) if i < LARGE else Vector3(15.0, 15.0, 25.0)


## The slots a small ship at this place (in the station's own axes) could settle into, or a large one, the likeliest first. How high
## it is hardly matters, as that's the hardest to judge from behind a ship: from anywhere over or under a side bridge it comes down
## or up to it, and in the bay it goes to whichever half it's nearer. Empty if it isn't at any.
static func near_slots(local: Vector3, is_small: bool) -> Array:
	var out: Array = []
	for i in range(LARGE, SLOTS) if is_small else range(LARGE):
		var off := local - slot(i)
		var most := room(i)
		if is_small:
			# Its own column of space first, and then the one beside it on the same bridge; never through the bridge.
			if signf(local.y) != signf(slot(i).y) and absf(local.y) > 1.0 or absf(local.y) > REACH_Y or absf(off.z) > REACH_Z or absf(off.x) > 15.0 + 30.0:
				continue
			if absf(local.x) < 127.0 or absf(local.x) > (ARM_X + 20.0 if absf(local.y) > 32.0 else 187.0):   # outside is the bridge's end post
				continue
		elif absf(off.x) > most.x or absf(off.y) > most.y or absf(off.z) > most.z + 25.0:
			continue
		out.append(i)
	out.sort_custom(func(a, b): return local.distance_squared_to(slot(a)) < local.distance_squared_to(slot(b)))
	return out


## What's solid, as capsules in the station's own axes: {pos, axis, r, half}.
static func parts() -> Array:
	var out: Array = []
	for s in [-1.0, 1.0]:
		out.append({"pos": Vector3(s * COL_X, 0, 0), "axis": Vector3.UP, "r": COL_R, "half": COL_HALF})
		out.append({"pos": Vector3(0, s * BRIDGE_Y, 0), "axis": Vector3.RIGHT, "r": BRIDGE_R, "half": COL_X})
		out.append({"pos": Vector3(s * (COL_X + ARM_X) * 0.5, 0, 0), "axis": Vector3.RIGHT, "r": ARM_R, "half": (ARM_X - COL_X) * 0.5})
		out.append({"pos": Vector3(s * ARM_X, 0, 0), "axis": Vector3.UP, "r": ARM_R, "half": 16.0})
	return out


## Where the two turrets of a dock's column are, the lower one upside down. One on its own is its tower's middle.
static func turrets() -> Array:
	return [Transform3D(Basis.IDENTITY, Vector3(0, 98.0, 0)), Transform3D(Basis(Vector3.BACK, PI), Vector3(0, -98.0, 0))]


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


## What's round a tower on its own: a ring, open, that its ball turns in.
static func tower_mesh() -> ArrayMesh:
	if _tower != null:
		return _tower
	var ring := TorusMesh.new()
	ring.inner_radius = RING_R - 2.2
	ring.outer_radius = RING_R
	ring.rings = 28
	ring.ring_segments = 8
	var dark: Array = [[ring, Vector3.ZERO]]
	var amber: Array = []
	for i in 4:
		var way := Vector3(cos(i * PI * 0.5), 0, sin(i * PI * 0.5))
		dark.append([MeshUtil.box(4.0, 4.4, 4.0), way * RING_R])
		amber.append([MeshUtil.box(1.2, 1.2, 1.2), way * (RING_R + 2.2)])
	_tower = _put_together([[dark, ShipMesh._mat(Color(0.3, 0.32, 0.35), 0.6, 0.5)], [amber, ShipMesh._glow_mat(Color(1.0, 0.7, 0.35))]])
	return _tower


## What's left of one: half a shell, burnt, and bits.
static func wreck_mesh() -> ArrayMesh:
	if _wreck != null:
		return _wreck
	var half := SphereMesh.new()
	half.radius = BALL_R
	half.height = BALL_R
	half.is_hemisphere = true
	half.radial_segments = 14
	half.rings = 6
	var hull: Array = [[half, Transform3D(Basis.from_euler(Vector3(0.7, 0.3, 2.2)), Vector3(-2, -2, 0))]]
	for i in 6:
		hull.append([MeshUtil.box(2.0 + i % 3 * 1.6, 1.4, 4.0 - i % 2 * 1.6), Transform3D(Basis.from_euler(Vector3(i, i * 2.0, i * 0.7)), Vector3(sin(i * 2.4) * (9.0 + 2.6 * i), 9.0 * cos(i * 1.7), cos(i * 2.4) * (8.0 + 2.8 * i)))])
	var embers: Array = [[MeshUtil.box(5.0, 0.8, 2.0), Transform3D(Basis.from_euler(Vector3(0.7, 0.3, 2.2)), Vector3(-1.0, -1.4, 0.4))]]
	_wreck = _put_together([[hull, ShipMesh._mat(Color(0.13, 0.12, 0.12), 0.4, 0.8)], [embers, ShipMesh._glow_mat(Color(1.0, 0.35, 0.12))]])
	return _wreck


const FORT := 0.55             # batteries and craters are drawn bigger than they are

## A battery on the ground: a low round fort, and rockets in it, pointing up.
static func battery_mesh() -> ArrayMesh:
	if _battery != null:
		return _battery
	var hull: Array = [[MeshUtil.cylinder(7.0, 10.0, 5.0, 8), Vector3(0, 2.0, 0)], [MeshUtil.box(9.0, 5.0, 7.0), Vector3(0, 6.5, 0)]]
	var dark: Array = []
	var amber: Array = [[MeshUtil.cylinder(7.4, 7.4, 0.6, 16), Vector3(0, 4.6, 0)]]
	for x in [-2.6, 0.0, 2.6]:
		for z in [-1.7, 1.7]:
			dark.append([MeshUtil.cylinder(1.0, 1.0, 5.0, 8), Vector3(x, 8.6, z)])
	_battery = _put_together([[hull, ShipMesh._mat(Color(0.5, 0.52, 0.56), 0.6, 0.45)], [dark, ShipMesh._mat(Color(0.2, 0.22, 0.25), 0.6, 0.5)],
		[amber, ShipMesh._glow_mat(Color(1.0, 0.45, 0.3))]])
	return _battery


static func crater_mesh() -> ArrayMesh:
	if _crater != null:
		return _crater
	_crater = _put_together([[[[MeshUtil.cylinder(6.0, 13.0, 2.6, 9), Vector3(0, 0.6, 0)], [MeshUtil.box(5.0, 3.0, 4.0), Transform3D(Basis.from_euler(Vector3(0.4, 0.5, 0.3)), Vector3(2, 2.4, 1))]],
		ShipMesh._mat(Color(0.1, 0.09, 0.09), 0.2, 0.9)], [[[MeshUtil.cylinder(3.5, 3.5, 0.5, 8), Vector3(0, 2.0, 0)]], ShipMesh._glow_mat(Color(1.0, 0.3, 0.1))]])
	return _crater


## What a turret at the end of a dock's column stands in: a collar.
static func turret_mesh() -> ArrayMesh:
	if _turret != null:
		return _turret
	_turret = _put_together([[[[MeshUtil.cylinder(7.5, 12.0, 6.0, 16), Vector3(0, 2.0, 0)]], ShipMesh._mat(Color(0.3, 0.32, 0.35), 0.6, 0.5)],
		[[[MeshUtil.cylinder(8.6, 8.6, 0.8, 20), Vector3(0, 4.6, 0)]], ShipMesh._glow_mat(Color(1.0, 0.7, 0.35))]])
	return _turret


const GUNS_AT := Vector3(0, 11.0, 0)
const GUNS_REACH := 23.0       # from the middle of the ball to the ends of its guns


## The turret itself, all of which turns: a ball with two guns in it.
static func guns_mesh() -> ArrayMesh:
	if _guns != null:
		return _guns
	var ball := SphereMesh.new()
	ball.radius = BALL_R
	ball.height = BALL_R * 2.0
	ball.radial_segments = 24
	ball.rings = 12
	var dark: Array = [[MeshUtil.box(11.5, 5.0, 4.0), Vector3(0, 0, -8.4)]]
	for x in [-3.6, 3.6]:
		dark.append([MeshUtil.box(2.0, 2.0, 15.0), Vector3(x, 0, -GUNS_REACH + 7.5)])
	_guns = _put_together([[[[ball, Vector3.ZERO]], ShipMesh._mat(Color(0.55, 0.57, 0.6), 0.5, 0.45)], [dark, ShipMesh._mat(Color(0.2, 0.22, 0.25), 0.6, 0.5)],
		[[[MeshUtil.box(2.4, 1.0, 1.0), Vector3(0, 5.2, -8.4)]], ShipMesh._glow_mat(Color(1.0, 0.45, 0.3))]])
	return _guns


static func _put_together(groups: Array) -> ArrayMesh:
	var out: ArrayMesh = null
	for g in groups:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in g[0]:
			st.append_from(part[0], 0, part[1] if part[1] is Transform3D else Transform3D(Basis.IDENTITY, part[1]))
		st.set_material(g[1])
		out = st.commit(out)
	return out
