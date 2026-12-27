# Checks the rendered world built from the simulation's map (ARC-10), over several seeds. Run by
# `make check`:  godot --headless --path . --script res://tests/world_map.gd
extends SceneTree

const SEEDS := 8


func _initialize() -> void:
	var bad := 0
	for s in range(1, SEEDS + 1):
		var g: Node = load("res://scripts/galaxy.gd").new(s)
		bad += _check(g, s)
		g.free()
	if bad == 0:
		print("world map: ok, %d worlds" % SEEDS)
	quit(1 if bad > 0 else 0)


var _fails := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		if _fails <= 20:
			printerr("world map: ", what)


func _check(g: Node, s: int) -> int:
	_fails = 0
	var net: RoadNet = g.net
	var at := "seed %d: " % s
	_expect(not net.sites.is_empty() and not g.start.is_empty(), at + "no interchanges or no start")
	for b in g.bodies:
		_expect(g.hex_of(b.world) == b.sector, at + "%s is outside its sector" % b.name)
		_expect(g.clearance(b.world, b) > (b.radius as float) + 100.0, at + "%s touches another body" % b.name)
		# Its docking stations have room, and a way in.
		for xf in g.docks_of(b):
			for p in [xf.origin, xf * Vector3(0.0, 0.0, DockingStation.ROADS)]:
				for o in g.bodies + g.stations:
					var gap: float = p.distance_to(o.world) - o.radius - DockingStation.BALL
					_expect(o == b or gap > 40.0, at + "a dock of %s is %.0f m from %s" % [b.name, gap, o.name])
				for x in g.gates:
					_expect(p.distance_to(x.world.origin) > DockingStation.BALL + 40.0, at + "a dock of %s is on the gate %s" % [b.name, x.label])
	for gate in g.gates:
		var o: Vector3 = gate.world.origin
		_expect(g.is_valid(gate.sector), at + "gate %s is off the map" % gate.label)
		_expect(g.clearance(o) > 400.0, at + "gate %s is %.0f m from a surface" % [gate.label, g.clearance(o)])
		for other in gate_neighbours(g, gate):
			_expect(o.distance_to(other.world.origin) > 100.0, at + "gates %s and %s overlap" % [gate.label, other.label])
	for r in net.roads:
		var t: Track = r.track
		_expect(absf(t.length - (r.stops[-1].u as float)) < 1.0, at + "%s is %.0f m long, not %.0f" % [r.name, t.length, r.stops[-1].u])
		# Ramps on one side never overlap, and every place maps back to where its gate stands.
		for d in [1, -1]:
			var spans: Array = []
			for l in r.links:
				var end: Dictionary = l.to if l.from.is_empty() else l.from
				if end.d == d:
					var far: float = end.u + d * RoadNet.RAMP_LEN * (-1.0 if l.from.is_empty() else 1.0)
					spans.append([minf(end.u, far), maxf(end.u, far), l.label])
			spans.sort_custom(func(a, b): return a[0] < b[0])
			for i in range(1, spans.size()):
				_expect(spans[i][0] > spans[i - 1][1], at + "%s: ramps overlap, %s and %s" % [r.name, spans[i - 1][2], spans[i][2]])
			for sp in spans:
				_expect(sp[0] > 200.0 and sp[1] < t.length - 200.0, at + "%s: ramp %s is too near the road's end" % [r.name, sp[2]])
		for k in r.stops.size():
			var stop: Dictionary = r.stops[k]
			# A road that stops at another ends, on the map, at their junction.
			var want: Vector3 = net.sites[stop.site].pos
			for j in net.joins:
				if j.stub == r.id and k == (0 if j.stub_end == 0 else r.stops.size() - 1):
					want = net.world_at(j.road, j.u)
			_expect(net.world_at(r.id, stop.u).distance_to(want) < 1.0, at + "%s doesn't map back to %s" % [r.name, net.sites[stop.site].name])
	for j in net.jct_gates:
		_expect(not j.depart or not j.pair.is_empty(), at + "junction gate %s leads nowhere" % j.label)
	for i in net.sites.size():
		var n := _reached(net, i).size()
		_expect(n == net.sites.size(), at + "from %s only %d of %d exits can be reached" % [net.sites[i].name, n, net.sites.size()])
	# A lane there is always a lane back, one straight over the other.
	for lanes in [g.hop_lanes, g.gate_lanes]:
		for k in lanes:
			var back: Dictionary = lanes[Vector2i(k.y, k.x) if k is Vector2i else Vector3i(k.x, k.y, 1 - k.z)]
			_expect(lanes[k].is_empty() == back.is_empty(), at + "lane %s goes one way only" % [k])
			if not back.is_empty() and not lanes[k].is_empty():
				var off: Vector3 = (lanes[k].entry as Vector3) - (back.exit as Vector3)
				_expect(Vector2(off.x, off.z).length() < 1.0 and absf(off.y) > 200.0, at + "lanes %s are %s apart" % [k, off])
	if "--list" in OS.get_cmdline_user_args():
		print("world map: %slanes between planets %d of %d, to gates %d of %d" % [at, g.hop_lanes.values().filter(func(l): return not l.is_empty()).size(), g.hop_lanes.size(),
			g.gate_lanes.values().filter(func(l): return not l.is_empty()).size(), g.gate_lanes.size()])
	_check_ways(g, at)
	return _fails


## Everyone under way in the simulation has a way to go on screen (ARC-13): from where they set out to
## where they're going, clear of planets, and not much longer than it should be.
func _check_ways(g: Node, at: String) -> void:
	g.sim.advance_game_seconds(12 * 86400)
	for t in g.sim.travellers(Vector2.ZERO, 1e9, true):
		var path: Array = []
		for n in t.nodes:
			if path.is_empty() or path[-1] != g.node_site[n]:
				path.append(g.node_site[n])
		var legs: Array = g.net.trip(path)
		_expect(not legs.is_empty(), at + "no way by road through sites %s" % [path])
		if legs.is_empty():
			continue
		_expect(_leaves(g.net, legs[0], path[0], true) and _leaves(g.net, legs[-1], path[-1], false), at + "trip %s starts or ends elsewhere" % [path])
		for l in legs:
			_expect((l.u1 - l.u0) * l.d > 0.0, at + "trip %s goes backwards on road %d" % [path, l.road])


func _leaves(net: RoadNet, leg: Dictionary, site: int, first: bool) -> bool:
	return net.world_at(leg.road, leg.u0 if first else leg.u1).distance_to(net.sites[site].pos) < 1.0


func gate_neighbours(g: Node, gate: Dictionary) -> Array:
	return g.sectors[gate.sector].gates.filter(func(o): return o.id > gate.id) if g.is_valid(gate.sector) else []


## Sites whose exit can be reached from site i's entrance without leaving the Lattice.
func _reached(net: RoadNet, i: int) -> Dictionary:
	var found := {i: true}
	var seen := {}
	var todo: Array = []
	for g in net.gates:
		if g.kind == "on" and g.site == i:
			todo.append([g.road, g.d, g.u])
	while not todo.is_empty():
		var at: Array = todo.pop_back()
		if seen.has(at):
			continue
		seen[at] = true
		for g in net.roads[at[0]].gates:
			if g.d != at[1] or (g.u - at[2]) * g.d <= 0.0:
				continue
			if g.kind == "off":
				found[g.site] = true
			elif g.kind == "jct" and g.depart:
				todo.append([g.pair.road, g.pair.d, g.pair.u])
	return found
