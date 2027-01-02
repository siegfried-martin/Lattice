class_name Hulls
## The simulation's thirteen ships as ships to fly (CHR-12, MIL-14, MIL-16), in its order. Speed, cargo and combat power
## come from the simulation (load_stats); handling, hull points and weapons are here. Proposed, and placeholder (OPN-28).

enum { SHUTTLE, HEAVY_SHUTTLE, LATTICE_SHUTTLE, HAULER, HEAVY_HAULER, FREIGHTER, HEAVY_FREIGHTER, SCOUT, ADVANCED_SCOUT, FIGHTER, GUNBOAT, WARSHIP, CAPITAL,
	PIGLET, WARTHOG, SMAXIAN_SCOUT, DESTROYER, WAR_BOAR, CRUISER, BATTLE_COMMAND,   # the cultures' own (MIL-34): Smaxian,
	WEAPON_MASTER, SIEGE_MASTER, BATTLESHIP,                                         # Traxian,
	WASP, HORNET, MANTIS, DRAGONFLY, LIGHT_CARRIER, HEAVY_CARRIER, CATERPILLAR }     # and Flaxian

const COUNT := 30
const COMMON := 13             # the Trade Authority's, which come first and are sold everywhere
const CULTURES := ["CTA", "Smaxian", "Traxian", "Flaxian"]   # in the simulation's order (ShipCulture)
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
		"tier": 3, "fit": [[HEAVY, 2, "turret"], [MISSILE, 20], BLOCKER], "bay": [FIGHTER, FIGHTER]},
	{"name": "Capital ship", "hull": 15000.0, "size": Vector3(36, 41, 230), "heft": 44000.0, "turn": 10.0, "damp": 0.8, "turret": 60.0, "eye": 20.0, "missile": 6.0, "tubes": 2,
		"tier": 4, "fit": [[HEAVY, 2, "turret"], [LASER, 1, "turret"], [MISSILE, 30], BLOCKER], "bay": [GUNBOAT, GUNBOAT]},

	# The cultures' ships (MIL-34), from the human's table. kit: its model in the culture kit (KitShips). Hull points and handling are those of the
	# Authority's ship whose place each takes, until the round is balanced, but for the Smaxians' hulls: theirs is the heavy armour, a third more,
	# and more than half as much again on those with a ram (MIL-35).
	{"name": "Piglet", "kit": "smaxian_piglet", "hull": 220.0, "size": Vector3(9, 4.5, 12), "turn": 62.0, "damp": 1.3, "tier": 1, "fit": [[CANNON, 1], ["Smaxian laser", 1]]},
	{"name": "Warthog", "kit": "smaxian_warthog", "hull": 1300.0, "size": Vector3(15, 12, 29), "turn": 50.0, "damp": 1.2, "missile": 5.0,
		"tier": 2, "fit": [["pneumatic ram", 1], [HEAVY, 1], ["javelin missile", 4], ["Smaxian blocker", Items.NO_LIMIT], ["afterburner", 1]]},
	{"name": "Smaxian scout", "kit": "smaxian_scout", "hull": 160.0, "size": Vector3(10.5, 8.5, 19), "turn": 40.0, "damp": 1.2, "missile": 10.0,
		"tier": 1, "fit": [[CANNON, 1], ["javelin missile", 4]]},
	{"name": "Destroyer", "kit": "smaxian_destroyer", "hull": 370.0, "size": Vector3(18, 10, 33), "turn": 38.0, "damp": 1.2,
		"tier": 2, "fit": [["pneumatic ram", 1], [CANNON, 1], ["Smaxian blocker", Items.NO_LIMIT], ["afterburner", 1]]},
	{"name": "War boar", "kit": "smaxian_war_boar", "hull": 6400.0, "size": Vector3(36, 24.5, 86), "heft": 9000.0, "turn": 24.0, "damp": 1.0, "missile": 6.0,
		"tier": 3, "fit": [["pneumatic ram", 1], ["Smaxian laser", 2], [HEAVY, 2], ["javelin missile", 8], ["afterburner", 1]]},
	{"name": "Cruiser", "kit": "smaxian_cruiser", "hull": 5200.0, "size": Vector3(46, 24.5, 107), "heft": 9000.0, "turn": 24.0, "damp": 1.0, "turret": 40.0, "eye": 12.0, "missile": 6.0,
		"tier": 3, "fit": [["Smaxian blocker", Items.NO_LIMIT], [HEAVY, 2, "turret"], ["javelin missile", 8]], "bay": [PIGLET, PIGLET]},
	{"name": "Battle command", "kit": "smaxian_battle_command", "hull": 19500.0, "size": Vector3(79, 44, 205), "heft": 44000.0, "turn": 10.0, "damp": 0.8, "turret": 60.0, "eye": 20.0, "missile": 6.0,
		"tier": 4, "fit": [["Smaxian blocker", Items.NO_LIMIT], [HEAVY, 4, "turret"], ["javelin missile", 30]], "bay": [WARTHOG, WARTHOG]},

	{"name": "Weapon master", "kit": "traxian_weapon_master", "astern": 2.0, "hull": 800.0, "size": Vector3(8.5, 28, 27), "turn": 50.0, "damp": 1.2, "turret": 25.0, "eye": 6.0,
		"tier": 2, "fit": [["Traxian cannon", 4, "turret"], ["mine", 1]]},
	{"name": "Siege master", "kit": "traxian_siege_master", "astern": 2.0, "hull": 800.0, "size": Vector3(23, 10, 27), "turn": 50.0, "damp": 1.2, "missile": 5.0,
		"tier": 2, "fit": [["Traxian missile", 12], ["mine", 1]]},
	{"name": "Battleship", "kit": "traxian_battleship", "hull": 15000.0, "size": Vector3(55, 35, 181), "heft": 44000.0, "turn": 10.0, "damp": 0.8, "turret": 60.0, "eye": 20.0, "missile": 6.0,
		"tier": 4, "fit": [["Traxian cannon", 4, "turret"], [LASER, 2, "turret"], ["Traxian missile", 30]], "bay": [WEAPON_MASTER, SIEGE_MASTER]},

	{"name": "Wasp", "kit": "flaxian_wasp", "hull": 170.0, "size": Vector3(15, 3.5, 13.5), "turn": 62.0, "damp": 1.3, "tier": 1, "fit": [["Flaxian cannon", 2]]},
	{"name": "Hornet", "kit": "flaxian_hornet", "hull": 170.0, "size": Vector3(15, 5.5, 16), "turn": 62.0, "damp": 1.3, "tier": 1, "fit": [["conventional bomb", Items.NO_LIMIT], [CANNON, 2]]},
	{"name": "Mantis", "kit": "flaxian_mantis", "hull": 800.0, "size": Vector3(24.5, 6.5, 26), "turn": 50.0, "damp": 1.2, "tier": 2, "fit": [["Flaxian cannon", 3], ["conventional bomb", 2]]},
	{"name": "Dragonfly", "kit": "flaxian_dragonfly", "hull": 4000.0, "size": Vector3(49, 9, 51), "heft": 9000.0, "turn": 24.0, "damp": 1.0, "turret": 10.0, "eye": 8.0, "missile": 6.0,
		"tier": 3, "fit": [[CANNON, 4, "turret"], ["EMP bomb", 4], ["Flaxian missile", 8]]},
	{"name": "Light carrier", "kit": "flaxian_light_carrier", "hull": 15000.0, "size": Vector3(60, 12, 172), "heft": 44000.0, "turn": 10.0, "damp": 0.8, "turret": 10.0, "eye": 14.0, "missile": 6.0,
		"tier": 4, "fit": [[CANNON, 2, "turret"], ["Flaxian missile", 12]], "bay": [WASP, WASP, HORNET, HORNET]},
	# At four fifths of the kit's size, which is 104 m across: a station's bay has 84 m for a ship (MIL-25).
	{"name": "Heavy carrier", "kit": "flaxian_heavy_carrier", "scale": 0.8, "hull": 15000.0, "size": Vector3(83, 25, 187), "heft": 44000.0, "turn": 10.0, "damp": 0.8, "turret": 60.0, "eye": 20.0, "missile": 6.0,
		"tier": 4, "fit": [[HEAVY, 2, "turret"], ["Flaxian missile", 20]], "bay": [DRAGONFLY, DRAGONFLY]},
	{"name": "Caterpillar", "kit": "flaxian_caterpillar", "hull": 170.0, "size": Vector3(9.5, 9.5, 27), "heft": 700.0, "turn": 38.0, "damp": 1.1, "tier": 2, "fit": []},
]
const TANK := 100.0
const POD := 255              # not one of the simulation's classes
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


# What a ship's weapons do that the Authority's don't (Items.ACTS), and whether it has a ram and an afterburner (MIL-35).
const NO_ARMS := {"cannon": {}, "laser": {}, "missile": {}, "blocker": {}, "ram": false, "afterburner": false}
const BORE_FROM := 2.0        # a gun nearer a ship's middle than this fires straight ahead, as a shuttle's always has


## How far to one side its fixed guns are, taken together: nothing for a pair either side of its middle, and for a lone gun out on
## one flank, as some of the cultures' ships have (MIL-34), how far out that is.
static func _bore(muzzles: Array) -> float:
	var x := 0.0
	for g in muzzles:
		x += (g as Vector3).x
	return 0.0 if muzzles.is_empty() or absf(x) / muzzles.size() < BORE_FROM else x / muzzles.size()


## The way a ship's fixed guns fire when it's pointing this way: straight ahead, but for guns all on one side of it, which are set to
## cross its line of flight at the range it's fighting at, or they'd never hit what it's pointing at. right: its starboard.
static func bore(hull: Dictionary, forward: Vector3, right: Vector3, at_range: float) -> Vector3:
	var x: float = hull.get("bore", 0.0)
	return forward if x == 0.0 else (forward * maxf(at_range, 60.0) - right * x).normalized()


## The Authority's ship whose place one takes (MIL-34), as the simulation has it: a piglet is a fighter to whoever asks what kind of ship it is.
static func like(cls: int) -> int:
	return _stats[cls].get("like", cls) if cls >= 0 and cls < _stats.size() else cls


## Whose it is: 0 the Trade Authority's, then Smaxian, Traxian, Flaxian (CULTURES).
static func culture(cls: int) -> int:
	return _stats[cls].get("culture", 0) if cls >= 0 and cls < _stats.size() else 0


## A merchant's ship, from the heavy and the lattice shuttle up.
static func trades(cls: int) -> bool:
	return like(cls) in [HEAVY_SHUTTLE, LATTICE_SHUTTLE] or big_cargo(cls)


## How much of its turning rate a ship has at a speed, given as a share of its top speed.
static func agility(share: float) -> float:
	return lerpf(TURN_STILL, TURN_FLAT_OUT, clampf(absf(share), 0.0, 1.0))


# What a turret's rounds do, by the ship's tier, on a ship that wasn't built with one of its kind: a light one's, and a heavy one's.
const LIGHT_TURRET := [5.0, 5.0, 5.0, 10.0, 10.0]
const HEAVY_TURRET := [15.0, 15.0, 25.0, 40.0, 60.0]
const GUNNER_EYE := [4.0, 5.0, 8.0, 12.0, 18.0]     # how far over it the gunner sees from, and a launcher's reload in seconds, where the ship's own list has none
const RELOAD := [12.0, 12.0, 8.0, 6.0, 6.0]


## A hull's dictionary: what flight, combat, collisions and the HUD go by. The same one every time.
## parts: what's been changed on its mounts (MIL-37), as Fittings.write has it; "" for the ship as it's built.
static func of(cls: int, parts := "") -> Dictionary:
	var key := "%d %s" % [cls, parts]
	if _made.has(key):
		return _made[key]
	var s: Dictionary = _stats[cls]
	var f: Dictionary = SHIPS[cls]
	var loadout := Fittings.read(cls, parts)
	var size: Vector3 = f.size
	var accel: float = ACCEL * pow(f.get("heft", size.x * size.y * size.z) / SMALLEST, -ACCEL_BY_SIZE) * s.speed_ms
	var big := big_cargo(cls)
	var long := smoothstep(30.0, 90.0, size.z)   # a long ship is seen from higher up, over its stern
	var r := size.x * 0.5 if big else (size.x + size.y) * 0.25
	# Where it fires from is where its weapons are (ShipDesigns).
	var fit := ShipDesigns.of(cls, parts)
	var on: Array = f.fit if parts == "" else _lines(cls, loadout)
	var tubes: int = f.get("tubes", 1) if parts == "" else maxi(1, fit.launchers.size())
	var weight := Fittings.total(cls, loadout)
	var fixed := _batteries(cls, loadout, fit.muzzles, fit.muzzle_on)
	var turned := _batteries(cls, loadout, fit.turrets.filter(func(t): return not t.get("laser", false)).map(func(t): return t.pivot),
		fit.turrets.filter(func(t): return not t.get("laser", false)).map(func(t): return t.mount))
	var laser: Dictionary = Items.acts(on, "laser")
	# More lasers than it was built with burn that much harder.
	var hotter := _lasers(on) / maxf(1.0, _lasers(f.fit))
	if hotter > 1.0:
		laser = laser.duplicate()
		laser.dps = (laser.get("dps", 1.0) as float) * hotter
	var guns: Array = fit.turrets.filter(func(t): return not t.get("laser", false))   # a turret that's only a laser fires no rounds
	var beams: Array = fit.turrets.filter(func(t): return t.get("laser", false))
	var out := {
		"name": f.name, "sim_class": cls, "highway": s.drive, "max_speed": s.speed_ms, "accel": accel, "brake": accel * BRAKE,
		# Astern it's slow, but for the Traxian masters, which back away at twice what they do ahead (MIL-36).
		"reverse": -s.speed_ms * (f.astern as float) if f.has("astern") else -minf(15.0, s.speed_ms * 0.2), "astern": f.get("astern", 0.0), "turn_yaw": f.turn, "turn_pitch": f.turn * 0.8, "damp": f.damp,
		"cam": Vector3(0.0, lerpf(size.z * 0.4 + 3.0, size.z * 0.72, long), lerpf(size.z * 1.45 + 15.0, size.z * 1.5, long)), "cam_tilt": lerpf(6.0, 17.0, long),
		"size": size, "radius": 14.0 + size.z * 0.16 if size.z > 60.0 else maxf(size.z * 0.4, 5.0),
		"hit_r": maxf(r * 1.15, 4.5),   # weapons hit within this of the same core
		"hull_r": r, "hull_half": maxf(size.z * 0.5 - r, 0.5),   # collision capsule: radius, half-length of its core along the nose
		"under": -fit.kit.bounds().position.y,   # from its middle down to the lowest of it
		"hull": f.hull, "guns": Items.count(on, "cannon"), "turret": Items.count(on, "cannon", "turret") > 0, "turrets": guns.map(func(t): return t.pivot),
		"turret_damage": turned[0].damage if not turned.is_empty() else 0.0, "eye": f.get("eye", GUNNER_EYE[f.tier]),
		# Its cannons, those alike together: {acts (Items.ACTS), damage a round, from: [where]}. A gun fixed ahead has a `bore` too, and a turret a `reach`.
		"fixed": fixed, "turned": turned, "laser": Items.count(on, "laser") > 0, "turret_laser": Items.count(on, "laser", "turret") > 0,
		"missile": 0.0 if fit.launchers.is_empty() else f.get("missile", RELOAD[f.tier]), "missiles": Items.rounds(on, "missile"), "tubes": tubes, "blocker": Items.rounds(on, "blocker") != 0, "blockers": Items.rounds(on, "blocker"),
		"tier": f.tier, "fit": on, "fit_weight": weight, "room": Fittings.room(cls), "parts": parts, "loadout": loadout,
		"bay": f.get("bay", []), "nose": Vector3(0.0, 0.0, -size.z * 0.5 - 1.0),
		"muzzles": fit.muzzles, "lenses": fit.lenses, "launchers": fit.launchers, "bore": _bore(fit.muzzles),
		"turret_reach": ShipParts.TURRET_REACH * (fit.turrets[0].k as float) if not fit.turrets.is_empty() else 0.0,   # from its middle to the ends of its guns
		"laser_at": (beams[0].pivot if not beams.is_empty() else guns[0].pivot if not guns.is_empty() else Vector3.ZERO),   # where a turret's laser shines from
		"turret_up": ((guns[0].get("basis", Basis()) as Basis).y if not guns.is_empty() else Vector3.UP),   # which way its mount stands: a turret can be on a ship's side
		"culture": culture(cls), "like": like(cls), "docks": fit.get("docks", []), "paint": fit.get("paint", ShipMesh.NEUTRAL),
		"fuel": TANK if s.drive or Items.has(on, "afterburner") else 0.0,   # an afterburner burns Lattice fuel, so a ship with one has a tank
		"arms": {"cannon": turned[0].acts if fixed.is_empty() and not turned.is_empty() else {} if fixed.is_empty() else fixed[0].acts, "laser": laser, "missile": Items.acts(on, "missile"), "blocker": Items.acts(on, "blocker"),
			"ram": Items.has(on, "pneumatic ram"), "afterburner": Items.has(on, "afterburner")}, "combat": s.combat, "cargo": s.cargo, "price": s.price,
		"autopilot": Items.acts(on, "autopilot"), "gunner": Items.acts(on, "gunner"),   # its programs (MIL-39), or {}
		"bench": Items.acts(on, "bench"),   # a better bench than the one every ship has (MIL-40), or {}
		"trawl": Items.acts(on, "trawl"),   # and a better trawl (EVT-7)
	}
	_made[key] = out
	return out


static func _lasers(fit: Array) -> float:
	return Items.count(fit, "laser") + Items.count(fit, "laser", "turret")


## A loadout as the lines of a fit (Items), with those alike together.
static func _lines(cls: int, loadout: Dictionary) -> Array:
	var out: Array = []
	if Items.has(SHIPS[cls].fit, "pneumatic ram"):
		out.append(["pneumatic ram", 1])
	var names: Array = loadout.keys()
	names.sort()
	for name in names:
		var on: Variant = loadout[name]
		if on == null:
			continue
		var p := Fittings.of(on.part)
		for what in Fittings.makes(on.part):
			var item := Items.of(what)
			var where := "turret" if p.get("turret", false) else ""
			var many: int = on.rounds if item.kind in ["missile", "blocker"] else 1 if what != p.item else p.get("n", 1)
			var i := out.find_custom(func(l): return l[0] == what and (l[2] if l.size() > 2 else "") == where)
			if i < 0:
				out.append([what, many, where])
			else:
				out[i][1] = many if many < 0 else maxi(0, out[i][1]) + many if (out[i][1] as int) >= 0 else out[i][1]
	return out


## Its cannons by make: a ship can have more than one (MIL-37), and each fires at its own rate. from: where they are, and mounts: what each is on.
static func _batteries(cls: int, loadout: Dictionary, from: Array, mounts: Array) -> Array:
	var f: Dictionary = SHIPS[cls]
	var out: Array = []
	for i in from.size():
		var part: String = loadout[mounts[i]].part
		var at := out.find_custom(func(b): return b.part == part)
		if at < 0:
			var p := Fittings.of(part)
			var acts: Dictionary = Items.ACTS.get(p.item, {})
			var damage: float = Combat.T.cannon_damage
			if p.get("turret", false):
				# The ship's own figure for the kind it was built with (MIL-33); else what a ship of its size gets.
				var own: bool = f.has("turret") and Fittings.stock(cls).values().any(func(o): return o != null and Fittings.of(o.part).get("turret", false) and Fittings.of(o.part).item == p.item)
				damage = f.turret if own else (HEAVY_TURRET if p.get("heavy", false) else LIGHT_TURRET)[f.tier]
			elif p.item == HEAVY:
				acts = Items.HEAVY_FIXED
			out.append({"part": part, "acts": acts, "damage": damage, "from": [], "mounts": []})
			at = out.size() - 1
		out[at].from.append(from[i])
		out[at].mounts.append(mounts[i])   # which mount each is on: each wears by itself (MIL-40)
	for b in out:
		b.bore = _bore(b.from)
	return out


## The escape pod (CHR-15), as a hull: it isn't flown like a ship (Combat.fly_guided), and carries nothing.
static func pod() -> Dictionary:
	if _pod.is_empty():
		_pod = {"name": "Escape pod", "sim_class": POD, "highway": false, "max_speed": Combat.T.pod_boost_speed, "accel": 60.0,
			"brake": 60.0, "reverse": 0.0, "turn_yaw": 60.0, "turn_pitch": 60.0, "damp": 3.0, "cam": Vector3(0.0, 3.2, 13.0), "cam_tilt": 6.0,
			"under": 1.3, "size": Vector3(2.6, 2.6, 6.0), "radius": 3.0, "hit_r": 3.0, "hull_r": 1.3, "hull_half": 1.7, "hull": POD_HULL, "guns": 0, "turret": false,
			"turrets": [], "turret_damage": 0.0, "eye": 0.0, "laser": false, "turret_laser": false, "missile": 0.0, "missiles": 0, "tubes": 1,
			"blocker": false, "blockers": 0, "bay": [], "nose": Vector3(0.0, 0.0, -4.0), "muzzles": [], "lenses": [], "launchers": [], "turret_reach": 0.0, "laser_at": Vector3.ZERO, "arms": NO_ARMS, "culture": 0, "like": POD, "docks": [], "paint": ShipMesh.NEUTRAL,
			"tier": 0, "fit": [], "fit_weight": 0, "room": 0, "parts": "", "loadout": {}, "fixed": [], "turned": [], "fuel": 0.0, "combat": 0.0, "cargo": 0.0, "price": 0.0, "autopilot": {}, "gunner": {}, "bench": {}, "trawl": {}}
	return _pod


## The gunner's eye, a good way off the turret itself: past the ship's own deck and tower there's more to see, and to shoot at.
static func gunner_eye(hull: Dictionary) -> Vector3:
	return (hull.turrets[0] as Vector3) + (hull.get("turret_up", Vector3.UP) as Vector3) * (hull.eye as float)


## What it carries, in words.
static func weapons_text(hull: Dictionary) -> String:
	var out: Array = []
	var arms: Dictionary = hull.get("arms", NO_ARMS)
	if arms.ram:
		out.append("ram")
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
		var what: String = {"MINE": "mine", "EMP BOMB": "EMP bomb", "BOMB": "bomb"}.get(arms.blocker.get("label", ""), "")
		out.append("blockers" if what == "" else "%ss" % what if hull.blockers < 0 else "%d %s%s" % [hull.blockers, what, "" if hull.blockers == 1 else "s"])
	if arms.afterburner:
		out.append("afterburner")
	if not hull.bay.is_empty():
		out.append("%s aboard" % bay_text(hull))
	return ", ".join(out)


## What's in its bay, in words: "2 fighters", "2 wasps and 2 hornets", "a weapon master and a siege master".
static func bay_text(hull: Dictionary) -> String:
	var kinds: Array = []
	var many := {}
	for c in hull.bay:
		if not many.has(c):
			kinds.append(c)
		many[c] = (many.get(c, 0) as int) + 1
	var out: Array = []
	for c in kinds:
		var what := (SHIPS[c].name as String).to_lower()
		out.append("%d %ss" % [many[c], what] if many[c] > 1 else "%s %s" % ["an" if what[0] in "aeiou" else "a", what])
	return " and ".join(out)
