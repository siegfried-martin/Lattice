# Checks that the simulation binding loads and runs (ARC-4). Run by `make check`:
#   godot --headless --path . --script res://tests/sim_binding.gd
extends SceneTree


func _initialize() -> void:
	quit(0 if _run() else 1)


func _run() -> bool:
	if not ClassDB.class_exists("LatticeSim"):
		printerr("sim binding: LatticeSim isn't registered (run make gdext)")
		return false
	var sim: RefCounted = ClassDB.instantiate("LatticeSim")
	if not sim.start(42, "[debug]\npings = 10\n"):
		return false
	# One real minute is one game day at the default clock (WLD-15), in uneven frames.
	for i in 3600:
		sim.advance(1.0 / 60.0)
	var snap: Dictionary = sim.snapshot()
	if snap.day != 1 or snap.seed != 42 or snap.events_processed < 1 or snap.planets < 2 or snap.characters < snap.planets:
		printerr("sim binding: unexpected snapshot ", snap)
		return false
	var planet: Dictionary = sim.planet(0)
	if planet.is_empty() or planet.population <= 0 or not planet.prices.has("food"):
		printerr("sim binding: unexpected planet ", planet)
		return false
	if not _map_ok(sim):
		return false
	print("sim binding: ok day %d, %d planets, %d characters, population %.0f" % [
		snap.day, snap.planets, snap.characters, snap.population])
	return true


# The layout the rendered map is built from (ARC-10): the same hex grid, and no index out of range.
func _map_ok(sim: RefCounted) -> bool:
	var m: Dictionary = sim.map()
	var n: int = m.planets.size()
	if m.sectors.size() != m.size.x * m.size.y or n != sim.snapshot().planets or m.edges.is_empty():
		printerr("sim binding: unexpected map, %d sectors, %d planets, %d edges" % [m.sectors.size(), n, m.edges.size()])
		return false
	for s in m.sectors:
		var centre := Vector2(s.coord.x + 0.5 * (s.coord.y & 1), s.coord.y * sqrt(3.0) / 2.0)
		if centre.distance_to(s.position) > 0.0001:
			printerr("sim binding: sector %s is at %s, not %s" % [s.coord, s.position, centre])
			return false
	for e in m.edges:
		if mini(e.a, e.b) < 0 or maxi(e.a, e.b) >= m.nodes.size():
			printerr("sim binding: bad Lattice edge ", e)
			return false
	for h in m.hops:
		if mini(h.a, h.b) < 0 or maxi(h.a, h.b) >= n:
			printerr("sim binding: bad hop lane ", h)
			return false
	var owners: PackedInt32Array = sim.owners()
	for o in owners:
		if o != -2 and (o < 0 or o >= n):
			printerr("sim binding: bad owner ", o)
			return false
	return owners.size() == n
