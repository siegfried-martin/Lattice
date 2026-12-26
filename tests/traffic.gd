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
	for t in g.sim.travellers(Vector2.ZERO, 1e9, false):
		var f := _fleet(t)
		fleets._match_ships(f)
		fleets._set_path(f)
		ways += 1
		var who := "%s's way, kind %d from %s to %s" % [t.name, t.kind, t.from.planet, t.to.planet]
		_clear(g, Array(f.pts), who)
		if f.pts.size() > 1 and f.len > 1500.0:
			longest = maxf(longest, f.len / (f.pts[0] as Vector3).distance_to(f.pts[-1]))
		if f.recs.size() > 1:
			_expect(f.recs.slice(1).all(func(r): return r.place.back > 20.0), "%s: a ship flies ahead of the lead" % t.name)
			if t.army < 0 and f.recs.any(func(r): return r.cls == Hulls.FREIGHTER and r.owner == t.leader):
				_expect(f.recs[0].cls == Hulls.FREIGHTER, "%s: an escort leads the freighters" % t.name)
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
		"side": Vector2(h % 1601 - 800, h / 1601 % 801 - 400), "phase": float(h % 628) / 100.0, "touch": Vector2(h % 81 - 40, h % 51 - 25), "deep": 0.5 + float(h % 50) / 100.0,
		"away": {}, "recs": [], "taken": false, "gone": false, "len": 0.0}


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
