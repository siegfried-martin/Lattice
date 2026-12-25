class_name Hulls
## The simulation's hulls as ships to fly (MIL-14, MIL-16): four classes in three tiers. Speed, cargo and
## combat power come from the simulation (load_stats); handling, hull points and weapons are here,
## and drafted so that firepower follows combat power. Proposed, and placeholder (OPN-28).

enum { COURIER, SCOUT, FREIGHTER, GUNSHIP }

const NAMES := ["Courier", "Scout", "Freighter", "Gunship"]
const TIERS := ["I", "II", "III"]
const TIER_HANDLING := 0.8   # turning falls with tier as speed does
# Acceleration is a share of top speed a second, and less the bigger the ship: ACCEL for the smallest, falling
# with the square root of size, so a ship twice as long, wide and high gains 0.71 of what the other does.
const ACCEL := 0.45
const ACCEL_BY_SIZE := 1.0 / 6.0   # by volume
const SMALLEST := 216.0      # a courier I's length x width x height
# The big hulls grew a long way in length without getting any more sluggish: these handle like ships of this volume.
const HANDLES_LIKE := {FREIGHTER: [17600.0, 29700.0, 44000.0], GUNSHIP: [1680.0, 3808.0, 8000.0]}
const BRAKE := 1.8           # and it slows this many times faster than it speeds up

# By class: how it handles at tier 1.
const HANDLING := [
	{"turn_yaw": 50.0, "turn_pitch": 40.0, "damp": 1.2},
	{"turn_yaw": 52.0, "turn_pitch": 42.0, "damp": 1.2},
	{"turn_yaw": 22.0, "turn_pitch": 16.0, "damp": 0.8},
	{"turn_yaw": 40.0, "turn_pitch": 32.0, "damp": 1.1},
]
# By class, then tier. size: width, height, length in metres. guns fire ahead from the helm, and
# turrets from the gunner's seat; missile is the launcher's reload in seconds, 0 for none.
const FITTINGS := [
	[
		{"hull": 100.0, "size": Vector3(6, 3, 12), "guns": 0, "turrets": 0, "laser": false, "missile": 0.0, "blocker": true},
		{"hull": 150.0, "size": Vector3(8, 4, 16), "guns": 0, "turrets": 0, "laser": false, "missile": 0.0, "blocker": true},
		{"hull": 220.0, "size": Vector3(10, 5, 21), "guns": 0, "turrets": 0, "laser": false, "missile": 0.0, "blocker": true},
	],
	[
		{"hull": 120.0, "size": Vector3(9, 3, 11), "guns": 1, "turrets": 0, "laser": false, "missile": 10.0, "blocker": false},
		{"hull": 220.0, "size": Vector3(12, 4, 15), "guns": 2, "turrets": 0, "laser": false, "missile": 10.0, "blocker": false},
		{"hull": 390.0, "size": Vector3(15, 5, 19), "guns": 2, "turrets": 0, "laser": true, "missile": 10.0, "blocker": false},
	],
	[
		{"hull": 400.0, "size": Vector3(22, 16, 50), "guns": 0, "turrets": 1, "laser": false, "missile": 15.0, "blocker": true},
		{"hull": 700.0, "size": Vector3(25, 20, 110), "guns": 0, "turrets": 1, "laser": false, "missile": 15.0, "blocker": true},
		{"hull": 1200.0, "size": Vector3(29, 25, 190), "guns": 0, "turrets": 2, "laser": false, "missile": 15.0, "blocker": true},
	],
	[
		{"hull": 300.0, "size": Vector3(16, 7, 24), "guns": 2, "turrets": 0, "laser": true, "missile": 6.0, "blocker": false},
		{"hull": 540.0, "size": Vector3(22, 11, 52), "guns": 3, "turrets": 1, "laser": true, "missile": 5.0, "blocker": true},
		{"hull": 970.0, "size": Vector3(29, 14, 95), "guns": 4, "turrets": 2, "laser": true, "missile": 4.0, "blocker": true},
	],
]
const TURRET_DAMAGE := [0.0, 0.0, 5.0, 10.0]   # by class: a freighter's is a light one
const TANK := 100.0
const POD := 4                # not one of the simulation's classes
const POD_HULL := 60.0       # a missile ends it, and so do six rounds from a gun, or a rock head on

static var _stats: Array = []   # the simulation's, by class x 3 + tier - 1
static var _made := {}


static var _pod := {}


## Takes the simulation's figures: LatticeSim.hulls(). width_per_second: metres in a sector width, over
## the seconds in a game day.
static func load_stats(stats: Array, width_per_second: float) -> void:
	_made.clear()
	_stats = stats
	for s in _stats:
		s.speed_ms = s.speed * width_per_second


## A hull's dictionary: what flight, combat, collisions and the HUD go by. The same one every time.
static func of(cls: int, tier := 1, drive := true) -> Dictionary:
	var key := (cls * 3 + tier - 1) * 2 + int(drive)
	if _made.has(key):
		return _made[key]
	var s: Dictionary = _stats[cls * 3 + tier - 1]
	var h: Dictionary = HANDLING[cls]
	var f: Dictionary = FITTINGS[cls][tier - 1]
	var size: Vector3 = f.size
	var k := pow(TIER_HANDLING, tier - 1)
	var bulk: float = HANDLES_LIKE[cls][tier - 1] if HANDLES_LIKE.has(cls) else size.x * size.y * size.z
	var accel: float = ACCEL * pow(bulk / SMALLEST, -ACCEL_BY_SIZE) * s.speed_ms
	var r := (size.x + size.y) * 0.25 if cls != FREIGHTER else size.x * 0.5
	var turrets: Array = []
	for i in int(f.turrets):
		turrets.append(turret_place(cls, size, i))
	var out := {
		"name": "%s %s" % [NAMES[cls], TIERS[tier - 1]], "sim_class": cls, "tier": tier, "highway": drive,
		"max_speed": s.speed_ms, "accel": accel, "brake": accel * BRAKE, "reverse": -minf(15.0, s.speed_ms * 0.2),
		"turn_yaw": h.turn_yaw * k, "turn_pitch": h.turn_pitch * k, "damp": h.damp,
		"cam": Vector3(0.0, size.z * 0.4, size.z * 1.6) if cls == FREIGHTER else Vector3(0.0, size.z * 0.32 + 1.0, size.z * 1.25 + 4.0),
		"size": size, "radius": maxf(size.z * 0.4, 5.0) if cls != FREIGHTER else 14.0 + size.z * 0.16,
		"hit_r": maxf(r * 1.15, 4.5),   # weapons hit within this of the same core
		"hull_r": r, "hull_half": maxf(size.z * 0.5 - r, 0.5),   # collision capsule: radius, half-length of its core along the nose
		"hull": f.hull, "guns": f.guns, "turret": f.turrets > 0, "turrets": turrets, "turret_damage": TURRET_DAMAGE[cls],
		"laser": f.laser, "missile": f.missile, "blocker": f.blocker, "nose": Vector3(0.0, 0.0, -size.z * 0.5 - 1.0),
		"fuel": TANK if drive else 0.0, "combat": s.combat, "cargo": s.cargo, "price": s.price,
	}
	_made[key] = out
	return out


## The escape pod (CHR-15), as a hull: it isn't flown like a ship (Combat.fly_guided), and carries nothing.
static func pod() -> Dictionary:
	if _pod.is_empty():
		_pod = {"name": "Escape pod", "sim_class": POD, "tier": 1, "highway": false, "max_speed": Combat.T.pod_boost_speed, "accel": 60.0,
			"brake": 60.0, "reverse": 0.0, "turn_yaw": 60.0, "turn_pitch": 60.0, "damp": 3.0, "cam": Vector3(0.0, 3.2, 13.0),
			"size": Vector3(2.6, 2.6, 6.0), "radius": 3.0, "hit_r": 3.0, "hull_r": 1.3, "hull_half": 1.7, "hull": POD_HULL, "guns": 0, "turret": false,
			"turrets": [], "turret_damage": 0.0, "laser": false, "missile": 0.0, "blocker": false, "nose": Vector3(0.0, 0.0, -4.0),
			"fuel": 0.0, "combat": 0.0, "cargo": 0.0, "price": 0.0}
	return _pod


## Where turret i stands on a hull: along its back.
static func turret_place(cls: int, size: Vector3, i: int) -> Vector3:
	var z: float = [0.12, -0.28][i] if cls == FREIGHTER else [0.18, -0.02][i]
	return Vector3(0.0, size.y * (0.34 if cls == FREIGHTER else 0.42), size.z * z)


## The gunner's eye: just above the first turret.
static func gunner_eye(hull: Dictionary) -> Vector3:
	return (hull.turrets[0] as Vector3) + Vector3.UP * (8.5 if hull.sim_class == FREIGHTER else 5.0) * turret_scale(hull)


## How big its turrets are: they grow with the ship.
static func turret_scale(hull: Dictionary) -> float:
	var size: Vector3 = hull.size
	return size.y / 16.0 if hull.sim_class == FREIGHTER else 0.6 * size.x / 17.0


## Where guns fire from, across the nose.
static func gun_places(hull: Dictionary) -> Array:
	var out: Array = []
	var n: int = hull.guns
	for i in n:
		out.append((hull.nose as Vector3) + Vector3(((i + 0.5) / n - 0.5) * (hull.size as Vector3).x * 0.6, 0.0, 0.0))
	return out


## What it carries, in words.
static func weapons_text(hull: Dictionary) -> String:
	var out: Array = []
	if hull.guns > 0:
		out.append("%d gun%s" % [hull.guns, "" if hull.guns == 1 else "s"])
	if hull.turret:
		out.append("%d turret%s" % [hull.turrets.size(), "" if hull.turrets.size() == 1 else "s"])
	if hull.laser:
		out.append("laser")
	if hull.missile > 0.0:
		out.append("missiles")
	if hull.blocker:
		out.append("blockers")
	return ", ".join(out)
