# Checks the rendered world built from the simulation's map (ARC-10), over several seeds. Run by
# `make check`, one process a world:  godot --headless --path . --script res://tests/world_map.gd -- 3   (none given: all of them)
extends SceneTree

const SEEDS := 8


func _initialize() -> void:
	var bad := 0
	var seeds: Array = Array(OS.get_cmdline_user_args()).map(func(a): return int(a))
	if seeds.is_empty():
		seeds = range(1, SEEDS + 1)
	for s in seeds:
		var g: Node = load("res://scripts/galaxy.gd").new(s)
		bad += _check(g, s)
		g.free()
	if bad == 0:
		print("world map: ok, %s" % ", ".join(seeds.map(func(s): return "seed %d" % s)))
	quit(1 if bad > 0 else 0)


var _fails := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		if _fails <= 20:
			printerr("world map: ", what)


## Whose space each sector is (WLD-27), and what a planet says of itself: the map's ground, its key, and what pointing at a planet shows. A faction
## goes by its leader's name, and the Authority's by CTA (FAC-13).
func _check_cultures(g: Node, at: String) -> void:
	var seen := {}
	for c in g.sectors:
		var whose: int = g.sectors[c].culture
		seen[whose] = true
		_expect(whose >= -1 and whose < g.CULTURE_COLORS.size(), at + "sector %s is of culture %d" % [g.sectors[c].name, whose])
	for whose in [-1, 0, 1, 2, 3]:
		_expect(seen.has(whose), at + "no sector is %s" % ("a gap" if whose < 0 else g.culture_name(whose) + "'s"))
	_expect(g.culture_name(0) == "CTA" and g.faction_name(g.PIRATES) == "Pirates", at + "the CTA or the pirates go by another name")
	var named := 0
	var kinds := {"whole": 0, "mixed": 0, "none": 0}
	for b in g.bodies:
		var here: int = g.sectors[b.sector].culture
		_expect(b.authority == (here == 0), at + "%s is in %s space and %s the CTA's" % [b.name, "CTA" if here == 0 else "other", "is" if b.authority else "isn't"])
		_expect(b.culture == maxi(here, 0), at + "%s builds culture %d's ships in culture %d's space" % [b.name, b.culture, here])
		var facts := {}
		for f in g.planet_facts(b.id):
			facts[f[0]] = f[1]
			_expect(f[1] != "", at + "%s has nothing to say for %s" % [b.name, f[0]])
		# Its culture is the one half or more of its people are, and more than are anything else; on a border that's none (WLD-28). Where
		# they aren't all one culture's it says who they are, the most first.
		var who: Dictionary = g.people(b.sector)
		var shares: PackedFloat32Array = who.shares
		var most := 0
		var sum := 0.0
		for k in shares.size():
			sum += shares[k]
			most = k if shares[k] > shares[most] else most
			_expect(shares[k] >= 0.0 and shares[k] <= 1.0001, at + "%s has %f of its people of culture %d" % [b.name, shares[k], k])
		_expect(absf(sum - 1.0) < 0.001, at + "%s's people come to %f" % [b.name, sum])
		var tied: bool = Array(shares).count(shares[most]) > 1
		_expect(who.culture == (most if shares[most] >= 0.4999 and not tied else -1), at + "%s is of culture %d with %s" % [b.name, who.culture, shares])
		_expect(facts.Culture == ("none" if who.culture < 0 else g.culture_name(who.culture)), at + "%s, of culture %d, says %s" % [b.name, who.culture, facts.Culture])
		var whole: bool = shares[most] > 0.995
		_expect(facts.keys() == ["Governor", "Faction", "Culture"] + ([] if whole else ["People"]) + ["Wealth", "Defences", "Exports"], at + "%s says %s" % [b.name, facts.keys()])
		if not whole:
			_expect((facts.People as String).begins_with(g.culture_name(most) + " ") or tied, at + "%s, mostly %s, has people %s" % [b.name, g.culture_name(most), facts.People])
		# In a culture's own space it's the most there are, though on a border not half; and the CTA's core is the CTA's all through.
		if here >= 0:
			_expect(shares[here] >= shares[most] - 0.0001, at + "%s is in culture %d's space and mostly %d's" % [b.name, here, most])
		kinds[("whole" if whole else "mixed") if who.culture >= 0 else "none"] += 1
		var root: int = g.owners[b.id]
		if root == g.PIRATES:
			_expect(facts.Faction == "Pirates", at + "the haven %s is of %s" % [b.name, facts.Faction])
		elif b.authority:
			_expect(facts.Faction == "CTA" and facts.Culture == "CTA", at + "the CTA's %s is of %s, %s" % [b.name, facts.Faction, facts.Culture])
			_expect(g.faction_words(root) == "the CTA" and g.faction_s(root) == "CTA", at + "the CTA in a sentence is %s" % g.faction_words(root))
		elif g.owners.count(root) > 1:
			# A faction goes by whoever governs the planet at its head, not by that planet.
			var leader: String = g.sim.character(g.sim.planet(root).governor).name
			_expect(facts.Faction == leader and leader != g.bodies[root].name, at + "%s is of %s, led by %s" % [b.name, facts.Faction, leader])
			_expect(g.faction_words(root) == leader + "'s faction", at + "%s's faction in a sentence is %s" % [leader, g.faction_words(root)])
			if root == b.id:
				_expect(facts.Governor == leader, at + "%s leads from %s, which %s governs" % [leader, b.name, facts.Governor])
			named += 1
		else:
			_expect(facts.Faction == "none: independent", at + "%s, alone, is of %s" % [b.name, facts.Faction])
	_expect(named > 0, at + "no planet is in a faction")
	_expect(kinds.whole > 0 and kinds.mixed > 0, at + "planets all one culture's %d, mostly one's %d, of none %d" % [kinds.whole, kinds.mixed, kinds.none])
	print("world map: planets and moons all one culture's %d, mostly one's %d, of none %d" % [kinds.whole, kinds.mixed, kinds.none])


## Where a new game starts (CHR-17), and what it has on its map: the sector they're in and those round it, and what they come to (WLD-29).
func _check_start(g: Node, at: String) -> void:
	var b: Dictionary = g.bodies[g.choose_home()]
	_expect(b.kind == "planet" and g.owners[b.id] != g.PIRATES, at + "a new game starts at %s, a %s of %s" % [b.name, b.kind, g.faction_of(b.id)])
	_expect(g.net.sites.all(func(x): return not x.planets.has(b.id)), at + "a new game starts at %s, on the Lattice" % b.name)
	var off := 99
	for c in g.sectors:
		if g.sectors[c].culture == 0:
			off = mini(off, g.hex_distance(c, b.sector))
	_expect(g.sectors[b.sector].culture > 0 and off >= g.FROM_CORE, at + "a new game starts at %s, %d sectors from the CTA's space" % [b.name, off])
	_expect(g.choose_home() == b.id, at + "the same world starts somewhere else the second time")
	g.discover(true)
	_expect(g.seen.is_empty() and not g.knows(b.world), at + "a new game's map has something on it")
	g.visit(b.sector)
	_expect(g.knows(b.world) and g.seen.size() >= 3 and g.seen.size() <= 7, at + "the first sector put %d on the map" % g.seen.size())
	_expect(g.seen.keys().all(func(c): return g.hex_distance(c, b.sector) <= 1), at + "the first sector showed more than those next to it")
	var had: int = g.seen.size()
	var middle: Vector2i = g.size / 2
	var next: Array = g.seen.keys()
	next.sort_custom(func(c, d): return g.hex_distance(c, middle) < g.hex_distance(d, middle))
	g.visit(next[0])
	_expect(g.seen.size() > had, at + "the next sector showed nothing new")
	# Saved and put back, as JSON has it; and a game saved before this has all of it.
	var all: Dictionary = g.seen.duplicate()
	g.discover(true)
	g.put_seen(JSON.parse_string(JSON.stringify(g.seen_list())))
	_expect(g.seen.is_empty(), at + "an empty map came back with something on it")
	g.seen = all.duplicate()
	var kept: Variant = JSON.parse_string(JSON.stringify(g.seen_list()))
	g.discover(true)
	g.put_seen(kept)
	_expect(g.seen.size() == all.size() and all.keys().all(func(c): return g.seen.has(c)), at + "%d sectors were saved and %d came back" % [all.size(), g.seen.size()])
	g.put_seen(null)
	_expect(g.seen.size() == g.sectors.size(), at + "an old save came back with %d sectors on its map" % g.seen.size())


func _check(g: Node, s: int) -> int:
	_fails = 0
	var net: RoadNet = g.net
	var at := "seed %d: " % s
	_expect(not net.sites.is_empty() and not g.start.is_empty(), at + "no interchanges or no start")
	for b in g.bodies:
		_expect(g.hex_of(b.world) == b.sector, at + "%s is outside its sector" % b.name)
		_expect(absf(b.world.y) <= g.PLANETS_Y + g.PLANET.y * 0.3, at + "%s is %.0f m off the middle height" % [b.name, b.world.y])
		_expect(g.clearance(b.world, b) > (b.radius as float) + 100.0, at + "%s touches another body" % b.name)
		# Its docking stations have room, and a way in.
		for xf in g.docks_of(b):
			for p in [xf.origin, xf * Vector3(0.0, 0.0, DockingStation.ROADS)]:
				for o in g.bodies + g.stations:
					var gap: float = p.distance_to(o.world) - o.radius - DockingStation.BALL
					_expect(o == b or gap > 40.0, at + "a dock of %s is %.0f m from %s" % [b.name, gap, o.name])
				for x in g.gates:
					_expect(p.distance_to(x.world.origin) > DockingStation.BALL + 40.0, at + "a dock of %s is on the gate %s" % [b.name, x.label])
	_check_cultures(g, at)
	_check_start(g, at)
	for gate in g.gates:
		var o: Vector3 = gate.world.origin
		_expect(g.is_valid(gate.sector), at + "gate %s is off the map" % gate.label)
		_expect(absf(o.y) < g.SECTOR_HALF_H - 60.0, at + "gate %s is through the ceiling, at %.0f m" % [gate.label, o.y])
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
	var exits: int = net.sites.filter(func(x): return not x.bend).size()
	for i in net.sites.size():
		if net.sites[i].bend:
			continue
		var n := _reached(net, i).size()
		_expect(n == exits, at + "from %s only %d of %d exits can be reached" % [net.sites[i].name, n, exits])
	_check_sectors(g, at)
	# A lane is worth going to: what's left to fly at its ends is a good deal less than the way without it (WLD-26).
	for h in g.hops:
		var way: float = (h.from.world as Vector3).distance_to(h.to.world)
		var left: float = (h.from.world as Vector3).distance_to(h.entry) + (h.exit as Vector3).distance_to(h.to.world)
		_expect(left <= way * (1.0 - g.LANE_SAVES) + 2.0 * g.LANE_STACK, at + "the lane from %s to %s leaves %.0f m of %.0f to fly" % [h.from.name, h.to.name, left, way])
	# A lane there is always a lane back, one straight over the other.
	for lanes in [g.hop_lanes, g.gate_lanes, g.edge_lanes]:
		for k in lanes:
			var back: Dictionary = lanes[Vector3i(k.x, k.y, 1 - k.z) if k is Vector3i else Vector2i(k.x, 1 - k.y) if lanes == g.edge_lanes else Vector2i(k.y, k.x)]
			_expect(lanes[k].is_empty() == back.is_empty(), at + "lane %s goes one way only" % [k])
			if not back.is_empty() and not lanes[k].is_empty():
				var off: Vector3 = (lanes[k].entry as Vector3) - (back.exit as Vector3)
				_expect(Vector2(off.x, off.z).length() < 1.0 and absf(off.y) > 200.0, at + "lanes %s are %s apart" % [k, off])
	# The lane to a planet off the Lattice (WLD-26) comes in from near the edge of its sector, and isn't ever dark.
	var built := 0
	for k in g.edge_lanes:
		var lane: Dictionary = g.edge_lanes[k]
		var b: Dictionary = g.bodies[k.x]
		_expect(b.kind == "planet" and not g.net.sites.any(func(x): return x.planets.has(b.id)), at + "%s has a lane from the edge and a gate" % b.name)
		if lane.is_empty():
			continue
		built += 1
		var far: Vector3 = lane.exit if k.y == 1 else lane.entry
		_expect(g.hex_of(far) == b.sector and g.hex_sdf(far, b.sector) > -0.25 * g.WIDTH, at + "%s's lane starts %.0f m inside its sector" % [b.name, -g.hex_sdf(far, b.sector)])
		_expect(not g.lane_dark(lane), at + "%s's lane is dark" % b.name)
	_expect(built > 0 and built >= g.edge_lanes.size() * 0.7, at + "only %d of %d lanes from the edge are built" % [built, g.edge_lanes.size()])
	# Raiders at a gate switch off its own lanes, both ways, and no others (WLD-9).
	for k in g.gate_lanes:
		if not g.gate_lanes[k].is_empty():
			g.dark = {k.x: true}
			for l in g.gate_lanes:
				_expect(g.gate_lanes[l].is_empty() or g.lane_dark(g.gate_lanes[l]) == (l.x == k.x), at + "lane %s is lit or dark with gate %d's" % [l, k.x])
			_expect(not g.hop_lanes.values().any(func(h): return not h.is_empty() and g.lane_dark(h)) and g.lanes_at(k.x) > 0, at + "a lane between planets is dark")
			g.dark = {}
			break
	if "--list" in OS.get_cmdline_user_args():
		print("world map: %slanes between planets %d of %d, to gates %d of %d, from the edge %d of %d" % [at, g.hop_lanes.values().filter(func(l): return not l.is_empty()).size(), g.hop_lanes.size(),
			g.gate_lanes.values().filter(func(l): return not l.is_empty()).size(), g.gate_lanes.size(), built, g.edge_lanes.size()])
	_check_ways(g, at)
	return _fails


## A road is well inside a sector or not in it (GEN-4): every sector one enters has a stop of its own, with an exit where anyone
## lives, and a rest stop has fuel.
func _check_sectors(g: Node, at: String) -> void:
	var stop := {}
	for s in g.net.sites:
		var c: Vector2i = g.hex_of(s.pos)
		stop[c] = stop.get(c, false) or not s.bend
		if s.rest:
			_expect(g.sectors[c].bodies.is_empty(), at + "%s is where people live" % s.name)
			_expect(g.stations.any(func(st): return st.name == s.name and (st.world as Vector3).distance_to(s.pos) < 3200.0), at + "%s has no station" % s.name)
	for r in g.net.roads:
		var u := 0.0
		while u < (r.track as Track).length:
			var c: Vector2i = g.hex_of(g.net.world_at(r.id, u))
			_expect(stop.has(c), at + "%s cuts across sector %s" % [r.name, g.sector_name(c)])
			_expect(g.sectors[c].bodies.is_empty() or stop.get(c, false), at + "%s goes by %s with no exit" % [r.name, g.sector_name(c)])
			u += 40.0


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
