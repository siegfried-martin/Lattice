class_name ShipDesigns
## Which parts make each ship (MIL-29), and putting them together. A design is only a list, so a new ship, or another
## fit for one, is a few lines here:
##
##   sections   the hull from bow to stern: [part (ShipParts), its frame, how long, and what else it takes]
##   pods, boxes, drums, tanks, wings, fins   what stands out either side of it
##   rings, spoiler   and round it, or across its tail
##   engines    on the plate at the stern: [x, y, radius]
##   fit        what's on its mounts, by section and socket ("2.top"); "" is an open mount, and one not named isn't there.
##              Every ship has one open to grow into: for a turret, if it has one, and otherwise for a gun (MIL-37)
##
## Sizes and how many of each weapon a ship has are Hulls' to say; tests/ship_parts.gd checks the two agree.

const P := preload("res://scripts/ship_parts.gd")

static var _made := {}


## {kit: the hull and all that's fixed to it, turrets: [{base, pivot, k}], muzzles, lenses, launcher, racks: where they fire
## from, sockets: [{name, takes, at, fit}]}, with the ship's middle at the origin and its nose to -Z.
##
## parts: a loadout as text (Fittings.write) for a ship that isn't as it was built (MIL-37). A turret says which mount it's on, and
## muzzle_on says it of each of the muzzles.
static func of(cls: int, parts := "") -> Dictionary:
	parts = Fittings.outside(parts)
	var key := "%d %s" % [cls, parts]
	if not _made.has(key):
		var changed := {}   # {mount: the part now, or ""}
		if parts != "":
			var was := Fittings.stock(cls)
			var now := Fittings.read(cls, parts)
			for name in now:
				if now[name] == null or was[name] == null or now[name].part != was[name].part:
					if now[name] != null or was[name] != null:
						changed[name] = "" if now[name] == null else now[name].part
		var tier: int = Hulls.SHIPS[cls].tier
		var kit: String = Hulls.SHIPS[cls].get("kit", "")   # a culture's ship, from the culture kit (MIL-34)
		var out := KitShips.of(kit, Hulls.SHIPS[cls].get("scale", 1.0), changed, tier) if kit != "" else assemble(design(cls), changed, tier)
		# Every ship has a mount on its engines. One built with an afterburner shows it already.
		var engines := Fittings.engines(out.kit)
		var built: bool = Items.has(Hulls.SHIPS[cls].fit, "afterburner")
		if changed.get(Fittings.ENGINE, "") != "":
			Fittings.burner(out.kit, engines)
		out.sockets.append({"name": Fittings.ENGINE, "takes": "engine", "at": Transform3D(engines[0].basis, engines[0].at), "fit": "afterburner" if built else ""})
		# Cannons first: those are the turrets that fire rounds, and the first of them the gunner's.
		out.turrets = out.turrets.filter(func(t): return not t.get("laser", false)) + out.turrets.filter(func(t): return t.get("laser", false))
		_made[key] = out
	return _made[key]


## The thirteen. What each is for shows from far off: cargo ships are round and bulky, and those that ride the Lattice have a
## ring at the stern; scouts are needles with swept wings; fighters and gunboats have broad wings and tails; a warship is a
## blade with bays at its sides, and a capital ship a bigger one with a tower.
static func design(cls: int) -> Dictionary:
	match cls:
		Hulls.SHUTTLE:   # the one everybody starts with: a van. A flat-faced cab, a crate, and an engine boxed in on either side
			var cab := P.frame(3.7, -1.35, 0.95, 0.12)
			var crate := P.frame(4.1, -1.5, 1.6, 0.1)
			return {"length": 12.0, "sections": [["cab", cab, 3.7], ["crate", crate, 7.4]],
				"boxes": [{"at": Vector3(2.62, -0.75, 6.0), "w": 1.15, "h": 1.3, "length": 5.0, "r": 0.5}],
				"fit": {"0.roof0": "rack", "0.roof1": "gun", "1.belly": ""}}
		Hulls.HEAVY_SHUTTLE:   # the same grown fat, with a round tank slung either side and a light turret on its roof
			var nose := P.frame(5.8, -2.5, 0.3, 0.8)
			var body := P.frame(5.4, -2.5, 2.6, 0.9)
			return {"length": 21.0, "sections": [["bow", nose, 7.6, 0.5, 2], ["shoulder", nose, body, 1.4, false, 0.5], ["cargo", body, 10.2]],
				"engines": [[-1.2, -0.3, 0.95], [1.2, -0.3, 0.95]], "tanks": [{"at": Vector3(4.35, -0.1, -2.0), "r": 1.85, "length": 11.0}],
				"fit": {"0.nose0": "rack", "0.nose1": "", "0.nose2": "gun", "0.nose3": "", "0.chin": "missile", "2.roof": "turret", "2.belly": ""}}
		Hulls.LATTICE_SHUTTLE:   # small, with one hold and the ring of its drive round the stern, as a freighter has
			var nose := P.frame(4.6, -2.1, 0.4, 0.7)
			var body := P.frame(4.4, -2.1, 2.3, 0.8)
			return {"length": 18.0, "sections": [["bow", nose, 7.0, 0.5, 2], ["shoulder", nose, body, 1.2, false, 0.5], ["cargo", body, 8.2]],
				"engines": [[-1.0, -0.2, 0.8], [1.0, -0.2, 0.8]], "rings": [{"at": Vector3(0, 0.1, 5.6), "r": 4.6, "deep": 1.7, "spokes": 2.2}],
				"fit": {"0.nose0": "rack", "0.nose1": "", "0.nose2": "gun", "0.nose3": "", "0.chin": "missile", "2.roof": ""}}
		Hulls.HAULER:
			return _hauler(P.frame(17.0, -8.5, 6.5, 1.1), 2, 15.0, 11.4)
		Hulls.HEAVY_HAULER:
			return _hauler(P.frame(20.0, -12.5, 9.0, 1.1), 5, 20.0, 14.9)
		Hulls.FREIGHTER:
			return _freighter(P.frame(20.0, -10.0, 7.4, 1.1), 5, [4, 2.5], 11.6)
		Hulls.HEAVY_FREIGHTER:
			return _freighter(P.frame(20.0, -12.5, 9.0, 1.1), 12, [3, 4.5], 14.6)
		Hulls.SCOUT:
			var f := P.frame(2.7, -1.0, 0.7, 0.5)
			return {"length": 18.0, "sections": [["needle", f, 13.0, 0.5], ["stern", f, 3.9, 0.5]], "engines": [[0.0, 0.0, 0.72]],
				"wings": [{"at": Vector3(1.2, -0.3, 1.0), "root": 6.0, "tip": 1.4, "span": 5.2, "sweep": 6.0, "thick": 0.28, "tilt": -0.1}],
				"fins": [{"at": Vector3(1.0, 0.6, 5.2), "root": 3.0, "tip": 1.1, "high": 2.0, "sweep": 2.2, "thick": 0.22, "tilt": 0.5}],
				"fit": {"0.port": "gun", "0.starboard": "gun", "0.belly": "missile", "1.top": ""}}
		Hulls.ADVANCED_SCOUT:   # longer, with small wings at the nose too and an engine out on each side
			var f := P.frame(3.8, -1.5, 1.1, 0.7)
			return {"length": 28.0, "sections": [["needle", f, 18.5, 0.75], ["mid", f, 4.0, 0.6], ["stern", f, 4.0, 0.6]], "engines": [[0.0, 0.0, 1.0]],
				"wings": [{"at": Vector3(1.7, -0.5, 2.0), "root": 8.5, "tip": 1.8, "span": 7.2, "sweep": 8.0, "thick": 0.36, "tilt": -0.1},
					{"at": Vector3(1.0, 0.1, -6.2), "root": 2.4, "tip": 0.7, "span": 2.8, "sweep": 2.4, "thick": 0.24, "tilt": 0.08}],
				"pods": [{"at": Vector3(3.1, 0.35, 13.2), "w": 1.6, "h": 1.6, "length": 7.6, "r": 0.66}],
				"fins": [{"at": Vector3(1.4, 1.0, 7.8), "root": 4.4, "tip": 1.6, "high": 3.0, "sweep": 3.4, "thick": 0.3, "tilt": 0.5}],
				"fit": {"0.port": "gun", "0.starboard": "gun", "0.belly": "laser", "1.belly": "launcher", "1.top": ""}}
		Hulls.FIGHTER:   # short and broad: guns either side of the cockpit, stub wings and a tail
			var f := P.frame(4.2, -1.6, 0.8, 0.65)
			return {"length": 15.0, "sections": [["bow", f, 7.6, 0.5, 2], ["stern", f, 5.4, 0.5]], "engines": [[-1.0, 0.0, 0.92], [1.0, 0.0, 0.92]],
				"wings": [{"at": Vector3(2.0, -0.6, -0.2), "root": 6.0, "tip": 3.4, "span": 4.9, "sweep": 1.6, "thick": 0.4, "tilt": -0.16}],
				"fins": [{"at": Vector3(1.75, 0.7, 2.6), "root": 3.6, "tip": 1.8, "high": 2.7, "sweep": 2.2, "thick": 0.26, "tilt": 0.22}],
				"fit": {"0.nose0": "", "0.nose1": "gun", "0.nose2": "gun", "0.nose3": "laser", "0.chin": "missile"}}
		Hulls.GUNBOAT:   # a turret amidships, wings with engines on them, and a wing across its tail
			var f := P.frame(8.0, -3.2, 1.4, 1.1)
			return {"length": 30.0, "sections": [["bow", f, 11.4, 1.0, 1], ["mid", f, 8.0, 0.8], ["stern", f, 7.8, 0.8]], "engines": [[-1.7, 0.0, 1.25], [1.7, 0.0, 1.25]],
				"wings": [{"at": Vector3(3.8, -1.0, -1.0), "root": 9.0, "tip": 6.0, "span": 5.0, "sweep": 2.0, "thick": 0.8, "tilt": -0.1}],
				"pods": [{"at": Vector3(7.4, -1.7, 11.5), "w": 2.6, "h": 2.6, "length": 11.0, "r": 1.12}],
				"fins": [{"at": Vector3(3.4, 1.2, 7.2), "root": 5.2, "tip": 2.6, "high": 4.0, "sweep": 3.4, "thick": 0.45, "tilt": 0.12}],
				"spoiler": {"at": Vector3(0, 5.2, 12.4), "size": Vector3(9.4, 0.4, 2.6)},
				"fit": {"1.top": "turret", "1.belly": "light_launcher", "0.chin": "rack", "2.belly": ""}}
		Hulls.WARSHIP:
			var f := P.frame(17.0, -7.0, 4.0, 2.0)
			return {"length": 110.0, "sections": [["prow", f, 32.0, 1.0], ["mid", f, 11.0, 1.0], ["mid", f, 11.0, 1.0], ["bay", f, 26.0, 1.0, 5.6], ["tower", f, 14.0, 1.0, 9.0], ["stern", f, 11.5, 1.2]],
				"engines": [[-5.0, 0.0, 2.3], [0.0, 0.0, 2.3], [5.0, 0.0, 2.3]],
				"fins": [{"at": Vector3(7.4, 3.0, 40.0), "root": 13.0, "tip": 6.0, "high": 8.0, "sweep": 7.0, "thick": 0.9, "tilt": 0.5}],
				"fit": {"1.top": "turret", "2.top": "launcher", "3.top": "racks", "2.belly": "", "5.top": ""}}
	var f := P.frame(25.0, -13.0, 8.0, 3.0)
	return {"length": 230.0, "sections": [["prow", f, 66.0, 2.0], ["mid", f, 16.0, 2.0], ["mid", f, 13.0, 2.0], ["mid", f, 13.0, 2.0], ["bay", f, 46.0, 2.0, 5.2], ["tower", f, 32.0, 2.0, 13.0], ["mid", f, 14.0, 2.0], ["stern", f, 21.0, 2.0]],
		"engines": [[-7.6, 3.6, 3.6], [7.6, 3.6, 3.6], [-7.6, -4.2, 3.6], [7.6, -4.2, 3.6], [0.0, 0.0, 3.6]],
		"fins": [{"at": Vector3(11.0, 6.0, 84.0), "root": 24.0, "tip": 11.0, "high": 13.0, "sweep": 13.0, "thick": 1.5, "tilt": 0.35},
			{"at": Vector3(8.0, -11.0, 78.0), "root": 26.0, "tip": 12.0, "high": -5.0, "sweep": 12.0, "thick": 1.5, "tilt": -0.3}],
		"fit": {"1.top": "heavy_turret", "2.top": "launcher", "3.top": "launcher", "4.top": "racks", "6.top": "", "1.port": "", "1.starboard": "", "3.port": "", "3.starboard": ""}}


## Round tanks in a row between a bridge and an engine room, and a turret that sees over them: it has no way to run (TRD-18).
static func _hauler(f: Dictionary, barrels: int, each: float, r: float) -> Dictionary:
	var sections: Array = [["hauler_bow", f, 17.5]]
	for i in barrels:
		sections.append(["barrel", f, each, r])
	sections.append(["hauler_stern", f, 16.2])
	var last := barrels + 1
	var y: float = -(f.y1 - f.y0) * 0.2
	return {"length": 17.5 + barrels * each + 16.2 + 4.3, "sections": sections, "engines": [[-f.w * 0.29, y, 2.9], [f.w * 0.29, y, 2.9]],
		"fit": {"0.top": "launcher", "%d.top" % last: "turret", "%d.shelf0" % last: "rack", "%d.shelf1" % last: "", "0.belly": ""}}


## Holds in a row, slimmer than a hauler's tanks, and the ring of its drive round the stern. Its turret is a light one.
static func _freighter(f: Dictionary, holds: int, tanks: Array, ring: float) -> Dictionary:
	var sections: Array = [["hauler_bow", f, 19.5]]
	for i in holds:
		sections.append(["hold", f, 10.0, tanks[0], tanks[1]])
	sections.append(["hauler_stern", f, 16.2])
	var length := 19.5 + holds * 10.0 + 16.2 + 4.3
	var last := holds + 1
	var y: float = -(f.y1 - f.y0) * 0.2
	return {"length": length, "sections": sections, "engines": [[-6.3, y, 2.65], [0.0, y, 2.65], [6.3, y, 2.65]],
		"rings": [{"at": Vector3(0, (f.y0 + f.y1) * 0.5, length * 0.5 - 6.4), "r": ring, "deep": 3.4, "spokes": 8.0}],
		"fit": {"0.top": "light_turret", "2.top": "launcher", "%d.shelf0" % last: "rack", "%d.shelf1" % last: "", "0.belly": ""}}


# --- Putting one together -----------------------------------------------------------------

static func assemble(d: Dictionary, changed := {}, tier := 0) -> Dictionary:
	var kit := ShipKit.new()
	var out := {"kit": kit, "turrets": [], "muzzles": [], "lenses": [], "racks": [], "launchers": [], "sockets": [], "muzzle_on": []}
	var z: float = -d.length * 0.5
	var last := {}
	for i in d.sections.size():
		var s: Array = d.sections[i]
		var here := Transform3D(Basis(), Vector3(0, 0, z))
		var sockets: Array = []
		kit.within(here, func(): sockets.assign(Callable(P, s[0]).callv([kit] + s.slice(1))))
		for k in sockets:
			k.name = "%d.%s" % [i, k.name]
			k.at = here * (k.at as Transform3D)
			k.fit = d.fit.get(k.name)
			out.sockets.append(k)
		last = s[2] if s[0] == "shoulder" else s[1]
		z += s[3] if s[0] == "shoulder" else s[2]
	for e in d.get("engines", []):
		kit.within(Transform3D(Basis(), Vector3(e[0], (last.y0 + last.y1) * 0.5 + e[1], z + 0.2)), func(): P.engine(kit, e[2]))
	for side in [1.0, -1.0]:
		var mirror := Basis.from_scale(Vector3(side, 1, 1))
		for o in d.get("pods", []):
			var at: Vector3 = o.at   # the middle of its bell's end
			kit.within(Transform3D(mirror, Vector3(side * at.x, at.y, at.z - o.length)), func(): P.pod(kit, o.w, o.h, o.length, o.r))
			var gap: float = at.x - o.w * 0.5
			for v in [0.42, 0.7]:
				kit.box(P.DARK, Vector3(o.w * 0.5, o.h * 0.4, o.length * 0.12), Vector3(side * gap, at.y, at.z - o.length * (1.0 - v)))
		for o in d.get("boxes", []):
			var at: Vector3 = o.at
			kit.within(Transform3D(mirror, Vector3(side * at.x, at.y, at.z - o.length)), func(): P.boxed_engine(kit, o.w, o.h, o.length, o.r))
		for o in d.get("drums", []):
			var at: Vector3 = o.at
			kit.within(Transform3D(Basis.from_scale(Vector3(-side, 1, 1)), Vector3(side * at.x, at.y, at.z)), func(): P.drum(kit, o.r, o.h, at.x - (last.w as float) * 0.42))
		for o in d.get("wings", []):
			kit.within(Transform3D(mirror * Basis.from_euler(Vector3(0, 0, o.tilt)), Vector3(side * o.at.x, o.at.y, o.at.z)), func(): P.wing(kit, o.root, o.tip, o.span, o.sweep, o.thick))
		for o in d.get("fins", []):
			kit.within(Transform3D(mirror * Basis.from_euler(Vector3(0, 0, -o.tilt)), Vector3(side * o.at.x, o.at.y, o.at.z)), func(): P.fin(kit, o.root, o.tip, o.high, o.sweep, o.thick))
		for o in d.get("tanks", []):
			var at: Vector3 = o.at   # its front end
			kit.within(Transform3D(Basis(), Vector3(side * at.x, at.y, at.z)), func():
				kit.lathe(P.HULL, [Vector2(0, 0), Vector2(o.r * 0.6, 0.25), Vector2(o.r, 1.2), Vector2(o.r, o.length - 1.2), Vector2(o.r * 0.6, o.length - 0.25), Vector2(0, o.length)], 18)
				kit.lathe(P.STRIPE, [Vector2(o.r + 0.04, o.length * 0.62), Vector2(o.r + 0.04, o.length * 0.74)], 18)
				for v in [0.25, 0.86]:
					kit.lathe(P.DARK, [Vector2(o.r - 0.05, o.length * v - 0.2), Vector2(o.r + 0.1, o.length * v - 0.18), Vector2(o.r + 0.1, o.length * v + 0.18), Vector2(o.r - 0.05, o.length * v + 0.2)], 18))
	for o in d.get("rings", []):
		kit.within(Transform3D(Basis(), o.at), func(): P.drive_ring(kit, o.r, o.deep, o.spokes))
	if d.has("spoiler"):
		kit.box(P.HULL, d.spoiler.size, d.spoiler.at)
		kit.box(P.STRIPE, (d.spoiler.size as Vector3) * Vector3(0.5, 1.1, 1.02), d.spoiler.at)
	out.hull = kit.bounds()   # before anything stands on it
	for k in out.sockets:
		if k.fit == null:
			continue
		if changed.has(k.name):
			Fittings.draw(kit, changed[k.name], k.takes, tier, k.at, out, k.name)
			continue
		var had: int = out.turrets.size()
		_fit(kit, k, out)
		while out.muzzle_on.size() < out.muzzles.size():
			out.muzzle_on.append(k.name)
		for i in range(had, out.turrets.size()):
			out.turrets[i].mount = k.name
	return out


## Stands a weapon on its mount, or the mount alone.
static func _fit(kit: ShipKit, socket: Dictionary, out: Dictionary) -> void:
	var at: Transform3D = socket.at
	var what: String = socket.fit
	assert(what == "" or what in P.TAKES[socket.takes], "%s doesn't go on %s" % [what, socket.name])
	kit.within(at, func(): _stand(kit, socket.takes, what, at, out))


static func _stand(kit: ShipKit, takes: String, what: String, at: Transform3D, out: Dictionary) -> void:
	match takes:
		"half", "full":
			var k: float = 1.0 if takes == "full" else P.LIGHT
			P.cradle(kit, k)
			_fixed(kit, what, k, Transform3D(Basis(), Vector3(0, 0.12 * k, 0)), at, out)
		"pair":
			for x in [-0.55, 0.55]:
				kit.within(Transform3D(Basis(), Vector3(x, 0, 0)), func(): P.cradle(kit, P.LIGHT))
			if what == "turret":
				_turret(kit, P.LIGHT, at, out)
			elif what == "launcher":
				out.launchers.append(at * P.launcher(kit, P.LIGHT))
		"square":
			match what:
				"light_turret":
					P.split(kit)
					var up := Transform3D(Basis(), Vector3(0, 0.72, 0))
					kit.within(up, func(): _turret(kit, P.LIGHT, at * up, out))
				"light_launcher":
					P.split(kit)
					var up := Transform3D(Basis(), Vector3(0, 0.72, 0))
					kit.within(up, func(): out.launchers.append(at * up * P.launcher(kit, P.LIGHT)))
				"heavy_turret":
					P.square(kit, false)
					_turret(kit, P.HEAVY, at, out)
				"racks":
					var places := P.split(kit)
					for i in [0, 3]:
						kit.within(places[i], func(): _fixed(kit, "rack", P.LIGHT, Transform3D(), at * (places[i] as Transform3D), out))
				"lasers":
					P.square(kit, false)
					for x in [-1.15, 1.15]:
						var on := Transform3D(Basis(), Vector3(x, 0.55, 0))
						kit.within(on, func():
							P.cradle(kit, 1.0)
							_fixed(kit, "laser", 1.0, Transform3D(), at * on, out))
				_:
					P.square(kit, what == "")
					if what == "turret":
						_turret(kit, 1.0, at, out)
					elif what == "launcher":
						out.launchers.append(at * P.launcher(kit, 1.0))


static func _fixed(kit: ShipKit, what: String, k: float, up: Transform3D, at: Transform3D, out: Dictionary) -> void:
	var from: Array = []
	match what:
		"gun":
			kit.within(up, func(): from.append(P.gun(kit, k)))
			out.muzzles.append(at * up * (from[0] as Vector3))
		"laser":
			kit.within(up, func(): from.append(P.laser(kit, k)))
			out.lenses.append(at * up * (from[0] as Vector3))
		"missile":
			kit.within(up, func(): from.append(P.missile(kit, k)))
			out.launchers.append(at * up * (from[0] as Vector3))
		"rack":
			kit.within(up, func(): from.append(P.rack(kit, k)))
			out.racks.append(at * up * (from[0] as Vector3))


## The ring's part of the hull. What turns is made apart (ShipMesh).
static func _turret(kit: ShipKit, k: float, at: Transform3D, out: Dictionary) -> void:
	P.turret_ring(kit, k)
	out.turrets.append({"base": at.origin, "pivot": at.origin + Vector3.UP * P.TURRET_PIVOT * k, "k": k})
