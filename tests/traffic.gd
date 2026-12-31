# Checks the ways ships fly on screen (ARC-13, TRD-15): everyone under way in the simulation keeps out of planets,
# moons and stations, and those bound the same way don't share one line. Run by `make check`:
#   godot --headless --path . --script res://tests/traffic.gd
extends SceneTree

var _fails := 0


func _initialize() -> void:
	await process_frame   # the autoloads aren't there before
	var g: Node = root.get_node("Galaxy")
	var space: Node3D = load("res://scripts/space_world.gd").new()
	space.near = g.bodies + g.stations
	space.keep_off = space.near
	var fleets: Node = load("res://scripts/fleets.gd").new()
	var ambient: Node = load("res://scripts/ambient.gd").new()
	ambient.rng.seed = 5
	fleets._clock = g.sim.clock()
	var ways := 0
	var longest := 0.0
	var by_gate := 0
	for t in g.sim.travellers(Vector2.ZERO, 1e9, false):
		var f := _fleet(t)
		fleets._match_ships(f)
		fleets._set_path(f)
		ways += 1
		var who := "%s's way, kind %d from %s to %s" % [t.name, t.kind, t.from.planet, t.to.planet]
		_clear(g, Array(f.pts), who)
		_strung_out(g, fleets, f, who)
		by_gate += _past_gates(g, f, who)
		if f.pts.size() > 1 and f.len > 1500.0:
			longest = maxf(longest, f.len / (f.pts[0] as Vector3).distance_to(f.pts[-1]))
		if f.recs.size() > 1:
			_expect(f.recs.slice(1).all(func(r): return r.place.back > 20.0), "%s: a ship flies ahead of the lead" % t.name)
			if t.army < 0 and f.recs.any(func(r): return Hulls.trades(r.cls) and r.owner == t.leader):
				_expect(Hulls.trades(f.recs[0].cls), "%s: an escort leads the cargo ships" % t.name)
	# The spawned ones, from a hundred places.
	var spawned := 0
	for i in 100:
		var at: Vector3 = g.bodies[i % g.bodies.size()].world + Vector3(2500.0, 0.0, 900.0)
		var ends: Array = ambient._ends(at)
		if ends.size() < 2:
			continue
		var a: Dictionary = ends[ambient.rng.randi() % ends.size()]
		var b: Dictionary = ends[ambient.rng.randi() % ends.size()]
		if a == b or (a.pos as Vector3).distance_to(b.pos) < a.radius + b.radius + 1500.0:
			continue
		var from: Array = ambient._leaving(a, b.pos)
		var to: Array = ambient._arriving(b, a.pos)
		_clear(g, from + fleets.own_line(from[-1], to[0], Vector2(ambient.rng.randf_range(-800.0, 800.0), 200.0)) + to, "spawned, %s to %s" % [a.name, b.name])
		spawned += 1
	_docks(g)
	_armies(g, fleets)
	_expect(by_gate > 0, "nobody without a drive comes by a gate")
	_expect(ways > 100 and spawned > 30, "only %d ways and %d spawned to look at" % [ways, spawned])
	if _fails == 0:
		print("traffic: ok, %d ways and %d spawned, the most roundabout %.1f times the straight line" % [ways, spawned, longest])
	else:
		print("traffic: %d wrong" % _fails)
	for n in [space, fleets, ambient]:
		n.free()
	quit(1 if _fails > 0 else 0)


func _fleet(t: Dictionary) -> Dictionary:
	var h := hash(str(t.leader))
	return {"key": str(t.leader), "leader": t.leader, "army": t.army, "info": t, "leg_key": [], "pts": PackedVector3Array(), "s": 0.0,
		"side": Vector2(h % 1601 - 800, h / 1601 % 801 - 400), "phase": float(h % 628) / 100.0, "touch": Vector2(h % 81 - 40, h % 51 - 25) / 40.0, "muster": {},
		"away": {}, "recs": [], "taken": false, "gone": false, "len": 0.0}


## Those with a ship that has no Lattice Drive go by a gate and not through it (WLD-11). A prize in tow doesn't count: it goes where
## its captor does (SYS-14). Returns 1 for one that comes to a gate.
func _past_gates(g: Node, f: Dictionary, who: String) -> int:
	var t: Dictionary = f.info
	var hulls: GDScript = load("res://scripts/hulls.gd")
	if t.ships.all(func(s): return s.towed or hulls.of(s["class"]).highway):
		return 0
	for i in range(1, f.pts.size()):
		for x in g.gates:
			if x.kind in ["on", "off"] and g._seg_dist(x.world.origin, f.pts[i - 1], f.pts[i]) < 10.0:
				_expect(false, "%s goes through a Lattice gate with no drive" % who)
	return 1 if g.node_site.has(maxi(t.to.node, maxi(t.from.node, t.gate))) else 0


## The ships behind the lead, out to the sides of its way, are clear of the ground too.
func _strung_out(g: Node, fleets: Node, f: Dictionary, who: String) -> void:
	for r in f.recs.slice(1):
		var s := 0.0
		while s < f.len:
			var at: Array = fleets._sample(f, s)
			var beside := Vector2(r.place.x, r.place.y).limit_length(fleets._room(f, s))
			var p: Vector3 = at[0] + (at[1] as Vector3).cross(Vector3.UP).normalized() * beside.x + Vector3.UP * beside.y
			var gap: float = g.clearance(p)
			if gap < 60.0:
				_expect(false, "%s: a ship behind goes %.0f m from the ground" % [who, gap])
				return
			s += 100.0


## Every planet has docks enough, clear of the moons, the gates and each other, and a way in to each.
func _docks(g: Node) -> void:
	var station: GDScript = load("res://scripts/docking_station.gd")
	var tally := {}
	var worst := INF
	for b in g.bodies:
		var at: Array = g.docks_of(b)
		var n: int = at.size() + (0 if b.kind == "planet" else 1)
		tally[n] = tally.get(n, 0) + 1
		_expect(n >= 2 and n <= 4, "%s has %d docking stations" % [b.name, at.size()])
		for i in at.size():
			for p in [at[i].origin, at[i] * Vector3(0.0, 0.0, station.ROADS)]:
				for o in g.bodies + g.stations:
					var gap: float = p.distance_to(o.world) - o.radius - station.BALL
					if o != b:
						worst = minf(worst, gap)
						_expect(gap > 60.0, "a dock of %s is %.0f m from %s" % [b.name, gap, o.name])
				for x in g.gates:
					_expect(p.distance_to(x.world.origin) > station.BALL + 100.0, "a dock of %s is on the gate %s" % [b.name, x.label])
			for k in range(i + 1, at.size()):
				_expect(at[i].origin.distance_to(at[k].origin) > station.BALL * 2.0, "two docks of %s run into each other" % b.name)
	var hulls: GDScript = load("res://scripts/hulls.gd")
	for cls in hulls.COUNT:
		var hull: Dictionary = hulls.of(cls)
		var size: Vector3 = hull.size
		# A culture's ship docks where the Authority's ship it stands for does (MIL-34).
		_expect(station.small(hull) != (hulls.like(cls) in [hulls.HAULER, hulls.HEAVY_HAULER, hulls.FREIGHTER, hulls.HEAVY_FREIGHTER, hulls.WARSHIP, hulls.CAPITAL]), "%s docks in the wrong slots" % hull.name)
		for i in station.slots_for(hull):
			var room: Vector3 = station.room(i)
			_expect(size.x * 0.5 < room.x and size.y * 0.5 < room.y, "%s is too big for slot %d" % [hull.name, i])
	print("traffic: planets with 2, 3 and 4 docking stations: %s, the nearest to anything else %.0f m" % [tally, worst])


## An army that's gathering has room where it stands, and faces a way it can go.
func _armies(g: Node, fleets: Node) -> void:
	var some := 0
	for t in g.sim.travellers(Vector2.ZERO, 1e9, false):
		if t.army < 0 or t.from.planet < 0 or t.wait == 0:
			continue
		var place: Dictionary = fleets.place_for(t.army, t.from.planet)
		var near := INF
		for i in 20:
			near = minf(near, g.clearance(fleets.drawn_up(place, i, 95.0)))
		_expect(near > 440.0, "army %d stands %.0f m from the ground at %s" % [t.army, near, g.bodies[t.from.planet].name])
		_expect(absf((place.dir as Vector3).length() - 1.0) < 0.01, "army %d faces nowhere" % t.army)
		var out: Dictionary = g.sim.setting_out(t.army)
		if out.is_empty():
			continue
		some += 1
		# Its way starts where it stands, and goes the way it faces.
		var f := _fleet(t)
		f.info = out.merged({"action": 1, "wait": 0}, true)
		f.info.ships = t.ships
		f.info.speed = t.speed
		fleets._match_ships(f)
		fleets._set_path(f)
		_expect(f.pts[0].distance_to(place.pos) < 1.0, "army %d sets out %.0f m from where it stands" % [t.army, f.pts[0].distance_to(place.pos)])
		var turn: float = rad_to_deg((fleets._sample(f, 800.0)[0] - f.pts[0]).angle_to(place.dir))
		_expect(turn < 75.0, "army %d sets out %.0f degrees off the way it faces" % [t.army, turn])
		_clear(g, Array(f.pts), "army %d setting out" % t.army)
	print("traffic: %d armies gathering" % some)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		if _fails <= 15:
			printerr("traffic: ", what)


func _clear(g: Node, way: Array, who: String) -> void:
	for i in range(1, way.size()):
		for o in g.bodies + g.stations:
			var gap: float = g._seg_dist(o.world, way[i - 1], way[i]) - o.radius
			if gap < 20.0:
				_expect(false, "%s goes %.0f m from the surface of %s" % [who, gap, o.name])
				return
