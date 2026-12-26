class_name ShipDesigns
## Which parts make each ship (MIL-29), and putting them together. A design is only a list, so a new ship, or another
## fit for one, is a few lines here:
##
##   sections   the hull from bow to stern: [part (ShipParts), its frame, how long, and what else it takes]
##   pods, drums   what stands out either side of it
##   engines    on the plate at the stern: [x, y, radius]
##   fit        what's on its mounts, by section and socket ("2.top"); "" is an open mount, and one not named isn't there
##
## Sizes and how many of each weapon a ship has are Hulls' to say; tests/ship_parts.gd checks the two agree.

const P := preload("res://scripts/ship_parts.gd")

static var _made := {}


## {kit: the hull and all that's fixed to it, turrets: [{base, pivot, k}], muzzles, lenses, launcher, racks: where they fire
## from, sockets: [{name, takes, at, fit}]}, with the ship's middle at the origin and its nose to -Z.
static func of(cls: int, tier: int) -> Dictionary:
	var key := cls * 3 + tier
	if not _made.has(key):
		_made[key] = assemble(design(cls, tier))
	return _made[key]


static func design(cls: int, tier: int) -> Dictionary:
	match cls:
		Hulls.COURIER:
			return _courier(tier)
		Hulls.SCOUT:
			return _scout(tier)
		Hulls.FREIGHTER:
			return _freighter(tier)
	return _gunship(tier)


# --- The twelve ---------------------------------------------------------------------------

## A small nose with a cargo body behind it, and an engine pod either side. No weapons, only canisters.
static func _courier(tier: int) -> Dictionary:
	match tier:
		1:
			var nose := P.frame(3.8, -1.5, 0.6, 0.65)
			var body := P.frame(3.2, -1.5, 1.5, 0.6)
			return {"length": 12.0, "sections": [["bow", nose, 6.1, 0.5, 1], ["shoulder", nose, body, 1.0, false, 0.5], ["cargo", body, 4.1]],
				"pods": [{"at": Vector3(2.5, -0.35, 6.0), "w": 1.5, "h": 1.6, "length": 6.4, "r": 0.62}],
				"fit": {"0.nose0": "rack", "0.nose1": ""}}
		2:
			var nose := P.frame(3.8, -2.0, 0.2, 0.65)
			var body := P.frame(4.0, -2.0, 1.9, 0.75)
			return {"length": 16.0, "sections": [["bow", nose, 6.1, 0.5, 1], ["shoulder", nose, body, 1.5, false, 0.5], ["cargo", body, 7.6]],
				"pods": [{"at": Vector3(3.1, -0.5, 8.0), "w": 1.9, "h": 2.0, "length": 8.8, "r": 0.8}],
				"fit": {"0.nose0": "rack", "0.nose1": "rack"}}
	var nose := P.frame(5.8, -2.5, 0.3, 0.8)
	var body := P.frame(5.0, -2.5, 2.4, 0.9)
	return {"length": 21.0, "sections": [["bow", nose, 7.6, 0.5, 2], ["shoulder", nose, body, 2.0, false, 0.5], ["cargo", body, 10.6]],
		"pods": [{"at": Vector3(3.85, -0.7, 10.5), "w": 2.3, "h": 2.5, "length": 12.4, "r": 1.02}],
		"fit": {"0.nose0": "rack", "0.nose1": "", "0.nose2": "", "0.nose3": "rack"}}


## The same nose with guns in it, a flat back for a launcher, and a sensor drum out on each side.
static func _scout(tier: int) -> Dictionary:
	match tier:
		1:
			var f := P.frame(3.8, -1.5, 0.6, 0.65)
			return {"length": 11.0, "sections": [["bow", f, 6.1, 0.5, 1], ["stern", f, 3.6, 0.5]], "engines": [[-0.9, 0.0, 0.8], [0.9, 0.0, 0.8]],
				"drums": [{"at": Vector3(3.25, -0.55, 2.5), "r": 1.25, "h": 1.35}], "fit": {"0.nose0": "gun", "0.nose1": "", "1.top": "launcher"}}
		2:
			var f := P.frame(3.8, -2.0, 0.2, 0.65)
			return {"length": 15.0, "sections": [["bow", f, 6.1, 0.5, 1], ["mid", f, 3.8, 0.5], ["stern", f, 3.7, 0.5]], "engines": [[-0.92, 0.0, 0.86], [0.92, 0.0, 0.86]],
				"drums": [{"at": Vector3(4.4, -1.0, 3.4), "r": 1.6, "h": 1.6}], "fit": {"0.nose0": "gun", "0.nose1": "gun", "1.top": "launcher"}}
	var f := P.frame(5.8, -2.5, 0.3, 0.9)
	return {"length": 19.0, "sections": [["bow", f, 7.6, 0.5, 2], ["mid", f, 4.8, 0.5], ["stern", f, 4.7, 0.5]], "engines": [[-1.35, 0.0, 1.18], [1.35, 0.0, 1.18]],
		"drums": [{"at": Vector3(5.45, -1.2, 4.0), "r": 2.05, "h": 2.0}],
		"fit": {"0.nose0": "", "0.nose1": "gun", "0.nose2": "gun", "0.nose3": "laser", "1.top": "launcher", "2.top": ""}}


## The same bow and stern on every one, and more holds between them. Its turret is a light one.
static func _freighter(tier: int) -> Dictionary:
	var f: Dictionary = [P.frame(21.4, -8.0, 5.4, 1.1), P.frame(20.0, -10.0, 7.4, 1.1), P.frame(20.0, -12.5, 9.0, 1.1)][tier - 1]
	var holds: int = [1, 7, 15][tier - 1]
	var tanks: Array = [[0, 0.0], [4, 2.5], [3, 4.5]][tier - 1]
	var sections: Array = [["hauler_bow", f, 19.5]]
	for i in holds:
		sections.append(["hold", f, 10.0, tanks[0], tanks[1]])
	sections.append(["hauler_stern", f, 16.2])
	var last := holds + 1
	var fit := {"1.top": "launcher", "%d.top" % last: "light_turret", "%d.shelf0" % last: "rack", "%d.shelf1" % last: "rack"}
	if tier == 2:
		fit["4.top"] = ""
	elif tier == 3:
		fit.merge({"0.top": "light_turret", "6.top": "", "11.top": ""})
	var y: float = -(f.y1 - f.y0) * 0.2
	return {"length": 19.5 + holds * 10.0 + 16.2 + 4.3, "sections": sections, "engines": [[-6.3, y, 2.65], [0.0, y, 2.65], [6.3, y, 2.65]], "fit": fit}


## Guns in the nose, and a flat back for turrets, which stand ahead of the launcher so they can see past it. The biggest is broader behind, with windows across the step.
static func _gunship(tier: int) -> Dictionary:
	match tier:
		1:
			var f := P.frame(7.6, -3.0, 1.6, 1.3)
			return {"length": 24.0, "sections": [["bow", f, 12.2, 1.0, 1], ["stern", f, 9.0, 1.0]], "engines": [[0.0, 0.0, 1.35]],
				"pods": [{"at": Vector3(5.95, -1.0, 12.0), "w": 3.6, "h": 3.6, "length": 13.0, "r": 1.6}],
				"fit": {"0.nose0": "gun", "0.nose1": "gun", "0.chin": "laser", "1.top": "launcher"}}
		2:
			var f := P.frame(11.6, -5.5, 1.1, 1.9)
			return {"length": 52.0, "sections": [["bow", f, 16.0, 1.0, 2], ["mid", f, 10.0, 1.0], ["mid", f, 10.0, 1.0], ["stern", f, 13.0, 1.0]], "engines": [[0.0, 0.0, 1.8]],
				"pods": [{"at": Vector3(8.45, -2.4, 26.0), "w": 4.6, "h": 4.6, "length": 25.0, "r": 2.1}],
				"fit": {"0.nose0": "gun", "0.nose1": "gun", "0.nose2": "gun", "0.nose3": "laser", "1.top": "turret", "2.top": "launcher", "3.top": "racks"}}
	var nose := P.frame(11.6, -7.0, -0.4, 1.9)
	var f := P.frame(14.0, -7.0, 1.9, 1.4)
	var sections: Array = [["bow", nose, 16.0, 1.0, 2, false], ["shoulder", nose, f, 5.0, true, 1.0]]
	for i in 6:
		sections.append(["mid", f, 10.0, 1.0])
	sections.append(["stern", f, 11.0, 1.0])
	return {"length": 95.0, "sections": sections, "engines": [[-3.6, 0.0, 1.85], [3.6, 0.0, 1.85]],
		"pods": [{"at": Vector3(10.9, -2.8, 47.5), "w": 6.4, "h": 6.0, "length": 36.0, "r": 2.75}],
		"fit": {"0.nose0": "gun", "0.nose1": "gun", "0.nose2": "gun", "0.nose3": "gun", "2.top": "turret", "3.top": "", "4.top": "turret", "5.top": "launcher",
			"6.top": "", "7.top": "racks", "3.port": "lasers", "3.starboard": "lasers", "4.port": "", "4.starboard": ""}}


# --- Putting one together -----------------------------------------------------------------

static func assemble(d: Dictionary) -> Dictionary:
	var kit := ShipKit.new()
	var out := {"kit": kit, "turrets": [], "muzzles": [], "lenses": [], "racks": [], "launcher": Vector3.ZERO, "sockets": []}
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
		for o in d.get("drums", []):
			var at: Vector3 = o.at
			kit.within(Transform3D(Basis.from_scale(Vector3(-side, 1, 1)), Vector3(side * at.x, at.y, at.z)), func(): P.drum(kit, o.r, o.h, at.x - (last.w as float) * 0.42))
	out.hull = kit.bounds()   # before anything stands on it
	for k in out.sockets:
		if k.fit != null:
			_fit(kit, k, out)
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
				out.launcher = at * P.launcher(kit, P.LIGHT)
		"square":
			match what:
				"light_turret":
					P.split(kit)
					var up := Transform3D(Basis(), Vector3(0, 0.72, 0))
					kit.within(up, func(): _turret(kit, P.LIGHT, at * up, out))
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
						out.launcher = at * P.launcher(kit, 1.0)


static func _fixed(kit: ShipKit, what: String, k: float, up: Transform3D, at: Transform3D, out: Dictionary) -> void:
	var from: Array = []
	match what:
		"gun":
			kit.within(up, func(): from.append(P.gun(kit, k)))
			out.muzzles.append(at * up * (from[0] as Vector3))
		"laser":
			kit.within(up, func(): from.append(P.laser(kit, k)))
			out.lenses.append(at * up * (from[0] as Vector3))
		"rack":
			kit.within(up, func(): from.append(P.rack(kit, k)))
			out.racks.append(at * up * (from[0] as Vector3))


## The ring's part of the hull. What turns is made apart (ShipMesh).
static func _turret(kit: ShipKit, k: float, at: Transform3D, out: Dictionary) -> void:
	P.turret_ring(kit, k)
	out.turrets.append({"base": at.origin, "pivot": at.origin + Vector3.UP * P.TURRET_PIVOT * k, "k": k})
