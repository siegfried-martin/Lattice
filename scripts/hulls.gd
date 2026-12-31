class_name Hulls
## The simulation's thirteen ships as ships to fly (CHR-12, MIL-14, MIL-16), in its order. Speed, cargo and combat power
## come from the simulation (load_stats); handling, hull points and weapons are here. Proposed, and placeholder (OPN-28).

enum { SHUTTLE, HEAVY_SHUTTLE, LATTICE_SHUTTLE, HAULER, HEAVY_HAULER, FREIGHTER, HEAVY_FREIGHTER, SCOUT, ADVANCED_SCOUT, FIGHTER, GUNBOAT, WARSHIP, CAPITAL }

const COUNT := 13
# Acceleration is a share of top speed a second, and less the bigger the ship: ACCEL for the smallest, falling
# with the square root of size, so a ship twice as long, wide and high gains 0.71 of what the other does.
const ACCEL := 0.45
const ACCEL_BY_SIZE := 1.0 / 6.0   # by volume
const SMALLEST := 216.0      # a shuttle's length x width x height
const BRAKE := 1.8           # and it slows this many times faster than it speeds up
const UNLIMITED := Items.NO_LIMIT
const TURN_STILL := 1.6      # a ship turns this many times faster than `turn` at a standstill,
const TURN_FLAT_OUT := 0.8   # and this many at top speed: slow down to turn tighter

# size: width, height, length in metres. heft: the volume it handles like, where that isn't its size's. turn: how fast it
# yaws, degrees a second, at two thirds of its top speed or so (agility). tier: its size, 0 to 4, which says how much it can carry at the least (Items).
# fit: what's on its mounts (MIL-33), each line [item, how many, "turret" if it's in one]; for a missile or a blocker the number is its rounds until it next
# lands. Cannons fixed ahead fire from the helm, a turret's from the gunner's seat, each round doing `turret` damage. missile: a launcher's reload in seconds;
# tubes how many launchers. eye: how far over the turret the gunner sees and fires from. bay: what flies out of it in a fight.
const CANNON := "light cannon"
const HEAVY := "heavy cannon"
const LASER := "standard laser"
const MISSILE := "standard missile"
const BLOCKER := ["standard blocker", Items.NO_LIMIT]
const SHIPS := [
	{"name": "Shuttle", "hull": 110.0, "size": Vector3(6, 3, 12), "turn": 46.0, "damp": 1.2, "tier": 0, "fit": [[CANNON, 1], BLOCKER]},
	{"name": "Heavy shuttle", "hull": 220.0, "size": Vector3(12.5, 6, 21), "turn": 34.0, "damp": 1.0, "turret": 5.0, "eye": 5.0, "missile": 12.0,
		"tier": 1, "fit": [[CANNON, 1], [CANNON, 2, "turret"], [MISSILE, 1], BLOCKER]},
	{"name": "Lattice shuttle", "hull": 170.0, "size": Vector3(9.2, 9.2, 18), "heft": 700.0, "turn": 38.0, "damp": 1.1, "missile": 12.0,
		"tier": 1, "fit": [[CANNON, 1], [MISSILE, 1], BLOCKER]},
	{"name": "Hauler", "hull": 600.0, "size": Vector3(24, 24, 69), "heft": 17600.0, "turn": 20.0, "damp": 0.8, "turret": 10.0, "eye": 11.0, "missile": 12.0,
		"tier": 2, "fit": [[CANNON, 2, "turret"], [MISSILE, 1], BLOCKER]},
	{"name": "Heavy hauler", "hull": 1300.0, "size": Vector3(31, 31, 139), "heft": 44000.0, "turn": 13.0, "damp": 0.8, "turret": 10.0, "eye": 13.0, "missile": 12.0,
		"tier": 3, "fit": [[CANNON, 2, "turret"], [MISSILE, 1], BLOCKER]},
	{"name": "Freighter", "hull": 450.0, "size": Vector3(25, 23, 90), "heft": 17600.0, "turn": 22.0, "damp": 0.8, "turret": 5.0, "eye": 10.0, "missile": 12.0,
		"tier": 2, "fit": [[CANNON, 2, "turret"], [MISSILE, 1], BLOCKER]},
	{"name": "Heavy freighter", "hull": 1000.0, "size": Vector3(29, 30, 160), "heft": 44000.0, "turn": 14.0, "damp": 0.8, "turret": 5.0, "eye": 11.0, "missile": 12.0,
		"tier": 3, "fit": [[CANNON, 2, "turret"], [MISSILE, 1], BLOCKER]},
	{"name": "Scout", "hull": 120.0, "size": Vector3(13, 4, 19), "turn": 40.0, "damp": 1.2, "missile": 10.0, "tier": 1, "fit": [[CANNON, 2], [MISSILE, 1]]},
	{"name": "Advanced scout", "hull": 230.0, "size": Vector3(18, 6, 29.5), "turn": 38.0, "damp": 1.2, "missile": 8.0,
		"tier": 2, "fit": [[CANNON, 2], [LASER, 1], [MISSILE, 2]]},
	{"name": "Fighter", "hull": 170.0, "size": Vector3(14, 5.5, 15), "turn": 62.0, "damp": 1.3, "missile": 10.0, "tier": 1, "fit": [[CANNON, 2], [LASER, 1], [MISSILE, 1]]},
	{"name": "Gunboat", "hull": 800.0, "size": Vector3(18, 9, 30), "turn": 50.0, "damp": 1.2, "turret": 25.0, "eye": 6.0, "missile": 5.0,
		"tier": 2, "fit": [[HEAVY, 2, "turret"], [MISSILE, 6], BLOCKER]},
	{"name": "Warship", "hull": 4000.0, "size": Vector3(29, 24, 110), "heft": 9000.0, "turn": 24.0, "damp": 1.0, "turret": 40.0, "eye": 12.0, "missile": 6.0,
		"tier": 3, "fit": [[HEAVY, 2, "turret"], [MISSILE, 20], BLOCKER], "bay": [FIGHTER, 2]},
	{"name": "Capital ship", "hull": 15000.0, "size": Vector3(36, 41, 230), "heft": 44000.0, "turn": 10.0, "damp": 0.8, "turret": 60.0, "eye": 20.0, "missile": 6.0, "tubes": 2,
		"tier": 4, "fit": [[HEAVY, 2, "turret"], [LASER, 1, "turret"], [MISSILE, 30], BLOCKER], "bay": [GUNBOAT, 2]},
]
const TANK := 100.0
const POD := 13               # not one of the simulation's classes
const POD_HULL := 60.0       # a missile ends it, and so do six rounds from a gun, or a rock head on

static var _stats: Array = []   # the simulation's, by class
static var _made := {}


static var _pod := {}


## Takes the simulation's figures: LatticeSim.hulls(). width_per_second: metres in a sector width, over
## the seconds in a game day.
static func load_stats(stats: Array, width_per_second: float) -> void:
	_made.clear()
	_stats = stats
	for s in _stats:
		s.speed_ms = s.speed * width_per_second


## One of the big round or boxy ones.
static func big_cargo(cls: int) -> bool:
	return cls >= HAULER and cls <= HEAVY_FREIGHTER


## A merchant's ship, from the heavy and the lattice shuttle up.
static func trades(cls: int) -> bool:
	return cls in [HEAVY_SHUTTLE, LATTICE_SHUTTLE] or big_cargo(cls)


## How much of its turning rate a ship has at a speed, given as a share of its top speed.
static func agility(share: float) -> float:
	return lerpf(TURN_STILL, TURN_FLAT_OUT, clampf(absf(share), 0.0, 1.0))


## A hull's dictionary: what flight, combat, collisions and the HUD go by. The same one every time.
static func of(cls: int) -> Dictionary:
	if _made.has(cls):
		return _made[cls]
	var s: Dictionary = _stats[cls]
	var f: Dictionary = SHIPS[cls]
	var size: Vector3 = f.size
	var accel: float = ACCEL * pow(f.get("heft", size.x * size.y * size.z) / SMALLEST, -ACCEL_BY_SIZE) * s.speed_ms
	var big := big_cargo(cls)
	var long := smoothstep(30.0, 90.0, size.z)   # a long ship is seen from higher up, over its stern
	var r := size.x * 0.5 if big else (size.x + size.y) * 0.25
	# Where it fires from is where its weapons are (ShipDesigns).
	var fit := ShipDesigns.of(cls)
	var on: Array = f.fit
	var tubes: int = f.get("tubes", 1)
	var weight := Items.fit_weight(on, tubes)
	var out := {
		"name": f.name, "sim_class": cls, "highway": s.drive, "max_speed": s.speed_ms, "accel": accel, "brake": accel * BRAKE,
		"reverse": -minf(15.0, s.speed_ms * 0.2), "turn_yaw": f.turn, "turn_pitch": f.turn * 0.8, "damp": f.damp,
		"cam": Vector3(0.0, lerpf(size.z * 0.4 + 3.0, size.z * 0.72, long), lerpf(size.z * 1.45 + 15.0, size.z * 1.5, long)), "cam_tilt": lerpf(6.0, 17.0, long),
		"size": size, "radius": 14.0 + size.z * 0.16 if size.z > 60.0 else maxf(size.z * 0.4, 5.0),
		"hit_r": maxf(r * 1.15, 4.5),   # weapons hit within this of the same core
		"hull_r": r, "hull_half": maxf(size.z * 0.5 - r, 0.5),   # collision capsule: radius, half-length of its core along the nose
		"under": -fit.kit.bounds().position.y,   # from its middle down to the lowest of it
		"hull": f.hull, "guns": Items.count(on, "cannon"), "turret": Items.count(on, "cannon", "turret") > 0, "turrets": fit.turrets.map(func(t): return t.pivot),
		"turret_damage": f.get("turret", 0.0), "eye": f.get("eye", 0.0), "laser": Items.count(on, "laser") > 0, "turret_laser": Items.count(on, "laser", "turret") > 0,
		"missile": f.get("missile", 0.0), "missiles": Items.rounds(on, "missile"), "tubes": tubes, "blocker": Items.rounds(on, "blocker") != 0,
		"tier": f.tier, "fit": on, "fit_weight": weight, "room": Items.room(f.tier, weight),
		"bay": f.get("bay", []), "nose": Vector3(0.0, 0.0, -size.z * 0.5 - 1.0),
		"muzzles": fit.muzzles, "lenses": fit.lenses, "launchers": fit.launchers,
		"turret_reach": ShipParts.TURRET_REACH * (fit.turrets[0].k as float) if not fit.turrets.is_empty() else 0.0,   # from its middle to the ends of its guns
		"fuel": TANK if s.drive else 0.0, "combat": s.combat, "cargo": s.cargo, "price": s.price,
	}
	_made[cls] = out
	return out


## The escape pod (CHR-15), as a hull: it isn't flown like a ship (Combat.fly_guided), and carries nothing.
static func pod() -> Dictionary:
	if _pod.is_empty():
		_pod = {"name": "Escape pod", "sim_class": POD, "highway": false, "max_speed": Combat.T.pod_boost_speed, "accel": 60.0,
			"brake": 60.0, "reverse": 0.0, "turn_yaw": 60.0, "turn_pitch": 60.0, "damp": 3.0, "cam": Vector3(0.0, 3.2, 13.0), "cam_tilt": 6.0,
			"under": 1.3, "size": Vector3(2.6, 2.6, 6.0), "radius": 3.0, "hit_r": 3.0, "hull_r": 1.3, "hull_half": 1.7, "hull": POD_HULL, "guns": 0, "turret": false,
			"turrets": [], "turret_damage": 0.0, "eye": 0.0, "laser": false, "turret_laser": false, "missile": 0.0, "missiles": 0, "tubes": 1,
			"blocker": false, "bay": [], "nose": Vector3(0.0, 0.0, -4.0), "muzzles": [], "lenses": [], "launchers": [], "turret_reach": 0.0,
			"tier": 0, "fit": [], "fit_weight": 0, "room": 0, "fuel": 0.0, "combat": 0.0, "cargo": 0.0, "price": 0.0}
	return _pod


## The gunner's eye, a good way off the turret itself: past the ship's own deck and tower there's more to see, and to shoot at.
static func gunner_eye(hull: Dictionary) -> Vector3:
	return (hull.turrets[0] as Vector3) + Vector3.UP * (hull.eye as float)


## What it carries, in words.
static func weapons_text(hull: Dictionary) -> String:
	var out: Array = []
	if hull.guns > 0:
		out.append("%d gun%s" % [hull.guns, "" if hull.guns == 1 else "s"])
	if hull.turret:
		out.append("turret with a laser" if hull.turret_laser else "light turret" if hull.turret_damage < 10.0 else "turret")
	if hull.laser:
		out.append("laser")
	if hull.missiles == UNLIMITED:
		out.append("missiles" if hull.tubes == 1 else "%d missile launchers" % hull.tubes)
	elif hull.missiles > 0:
		out.append("%d missile%s" % [hull.missiles, "" if hull.missiles == 1 else "s"])
	if hull.blocker:
		out.append("blockers")
	if not hull.bay.is_empty():
		out.append("%d %ss aboard" % [hull.bay[1], (SHIPS[hull.bay[0]].name as String).to_lower()])
	return ", ".join(out)
