# Checks the rocks met under way (EVT-7) and how small a rock can be: that now and then a few small rocks are put ahead of a ship
# under way in empty space, near the way it's going and not in it, and none for one standing still, among the asteroids or near a
# planet; that each goes to dust under fire and gives the player its scrap, with no pieces; that no piece of a bigger rock is
# smaller than the least there is; and that no rock in a cluster is. Run by `make check`:
#   godot --headless --path . --script res://tests/rocks.gd
extends SceneTree

var _fails := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("rocks: ", what)


## Stands in for the space world: counts the scrap the player is given.
class Finder extends Node3D:
	var rock_meshes := [null, null, null]
	var rock_mat: Material
	var combat: Node
	var quiet := false
	var near: Array = []      # every planet, moon and station, here: the space world has those near the player
	var rocks: Array = []     # and the clusters
	var found := 0

	func flash(_p: Vector3, _color: Color, _size: float) -> void:
		pass

	func salvaged(_worth: float) -> void:
		found += 1


func _initialize() -> void:
	await process_frame
	var galaxy: Node = root.get_node("Galaxy")
	var rocks: GDScript = load("res://scripts/loose_rocks.gd")
	var slip: GDScript = load("res://scripts/slip.gd")
	var A: Dictionary = rocks.AHEAD
	var finder := Finder.new()
	root.add_child(finder)
	finder.near = galaxy.bodies.filter(func(b): return b != null) + galaxy.stations
	finder.rocks = galaxy.clusters.map(func(cl): return {"data": cl})
	var loose: Node3D = rocks.new()
	loose.space = finder
	finder.add_child(loose)
	loose.rng.seed = 3
	var from := Vector3.INF
	for c in galaxy.sectors:
		if galaxy.sectors[c].bodies.is_empty() and loose.empty_at(galaxy.sectors[c].center) and slip.clear_at(galaxy.sectors[c].center, 8000.0):
			from = galaxy.sectors[c].center
			break
	_expect(from != Vector3.INF, "no sector with nothing in it")

	# A lot ahead: one to three, ahead of the ship, near its way and not in it, small, and hardly moving.
	var lots := 0
	var all := 0
	var nearest := INF
	var widest := 0.0
	for i in 300:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * 0.37)
		var speed := 30.0 + (i % 6) * 30.0
		loose.list.clear()
		var got: Array = loose.ahead(from, way * speed)
		_expect(got.size() >= A.lot.x and got.size() <= A.lot.y and loose.list.size() == got.size(), "a lot of %d rocks" % got.size())
		lots += 1
		all += got.size()
		var far := maxf(speed * A.far.x, A.far.y)
		for rock in got:
			var to: Vector3 = (rock.pos as Vector3) - from
			var along := to.dot(way)
			var beside := (to - way * along).length()
			_expect(along >= far - 0.5 and along <= far + A.on * A.lot.y, "a rock %.0f m ahead of a ship at %.0f m/s" % [along, speed])
			_expect(beside >= A.off.x * 0.6 - 0.5 and beside <= A.off.y + 0.5, "a rock %.0f m off the ship's way" % beside)
			_expect(rad_to_deg(atan2(beside, along)) < 8.0, "a rock %.1f degrees off the ship's course" % rad_to_deg(atan2(beside, along)))
			_expect(rock.r >= A.size.x and rock.r <= rocks.DUST and (rock.vel as Vector3).length() <= A.drift * 1.5, "a rock of %.1f m going at %.1f m/s" % [rock.r, (rock.vel as Vector3).length()])
			nearest = minf(nearest, beside - (rock.r as float))
			widest = maxf(widest, beside)
	# Each goes to dust when it's had enough, with no pieces, and the player's fire finds the scrap in it.
	loose.list.clear()
	var lot: Array = loose.ahead(from, Vector3.FORWARD * 90.0)
	finder.found = 0
	var shots := 0
	for rock in lot.duplicate():
		while loose.list.has(rock) and shots < 100:
			loose.hit(rock.pos, 10.0, true)   # a cannon's round
			shots += 1
	_expect(loose.list.is_empty() and finder.found == lot.size(), "%d rocks shot: %d left, scrap %d times" % [lot.size(), loose.list.size(), finder.found])
	_expect(shots <= lot.size() * ceili(rocks.DUST * rocks.TOUGH / 10.0), "%d rounds for %d small rocks" % [shots, lot.size()])
	# Someone else's fire breaks one and finds nothing.
	lot = loose.ahead(from, Vector3.FORWARD * 90.0)
	finder.found = 0
	for rock in lot.duplicate():
		loose.hit(rock.pos, 1000.0, false)
	_expect(loose.list.is_empty() and finder.found == 0, "scrap from a rock the player didn't shoot")

	# None near a planet, a moon or a station, or by a cluster of asteroids.
	for b in galaxy.bodies:
		if b == null:
			continue
		loose.list.clear()
		var over: Vector3 = b.world + Vector3(b.radius + 300.0, 0.0, 0.0)
		_expect(loose.ahead(over - Vector3.FORWARD * maxf(40.0 * A.far.x, A.far.y), Vector3.FORWARD * 40.0).is_empty(), "rocks put 300 m over %s" % b.name)
	for cl in galaxy.clusters:
		_expect(not loose.empty_at((cl.center as Vector3) + Vector3(cl.extent + A.rocks - 50.0, 0.0, 0.0)), "rocks put beside a cluster of asteroids")

	# Under way: none at once, none standing still, none among the asteroids, and then a lot after a while, and another later.
	loose.list.clear()
	loose.rng.seed = 4
	var ship := from
	var vel := Vector3.FORWARD * 80.0
	loose.update(1.0, [{"id": 0, "pos": ship, "vel": vel, "among": false}])
	_expect(loose.list.is_empty(), "rocks as soon as the ship's under way")
	for i in 300:
		loose.update(1.0, [{"id": 0, "pos": ship, "vel": Vector3.ZERO, "among": false}])
	_expect(loose.list.is_empty(), "rocks for a ship standing still")
	finder.quiet = true
	for i in 300:
		loose.update(1.0, [{"id": 0, "pos": ship, "vel": vel, "among": false}])
	_expect(loose.list.is_empty(), "rocks in a tournament")
	finder.quiet = false
	var took := 1.0
	while loose.list.is_empty() and took < 400.0:
		took += 1.0
		loose.update(1.0, [{"id": 0, "pos": ship, "vel": vel, "among": false}])
	_expect(not loose.list.is_empty() and absf(took - A.first) <= 1.5, "the first rocks after %.0f s under way" % took)
	loose.list.clear()
	took = 0.0
	while loose.list.is_empty() and took < 400.0:
		took += 1.0
		loose.update(1.0, [{"id": 0, "pos": ship, "vel": vel, "among": false}])
	_expect(not loose.list.is_empty() and took >= A.every.x - 1.0 and took <= A.every.y + 1.5, "the next rocks %.0f s after the last" % took)

	# Two flying, far apart (NET-7): each has rocks put ahead of their own way, one that's far from one of them stays while it's near the
	# other, and whoever's gone has nothing kept for them.
	loose.list.clear()
	loose._ahead_t.clear()
	var there := ship + Vector3.BACK * 30000.0   # behind, so that the same way ahead of it is as empty
	var two: Array = [{"id": 7, "pos": ship, "vel": vel, "among": false}, {"id": 9, "pos": there, "vel": Vector3.BACK * 80.0, "among": false}]
	var mine := func(at: Vector3) -> int: return loose.list.filter(func(r): return (r.pos as Vector3).distance_to(at) < LooseRocks.GONE).size()
	took = 0.0
	while (mine.call(ship) == 0 or mine.call(there) == 0) and took < 400.0:
		took += 1.0
		loose.update(1.0, two)
	_expect(mine.call(ship) > 0 and mine.call(there) > 0, "with two flying, rocks for %d and %d of them" % [mine.call(ship), mine.call(there)])
	_expect(mine.call(ship) + mine.call(there) == loose.list.size(), "a rock that's near neither of two flying")
	var far_one: int = mine.call(there)
	loose.update(1.0, two)
	_expect(mine.call(there) >= far_one and far_one > 0, "a rock went for being far from one of two flying")
	loose.update(1.0, [two[0]])
	_expect(mine.call(there) == 0 and not loose._ahead_t.has(9) and loose._ahead_t.has(7), "what was one's is kept after they've gone")

	# How small a rock can be: the pieces of a bigger one are no smaller than the least, and those go to dust. A cluster's are no
	# smaller either.
	var least := INF
	for i in 60:
		loose.list.clear()
		loose.burst(from, Vector3.ZERO, rocks.DUST + 0.1 + i * 0.5)
		_expect(loose.list.size() >= rocks.PIECES.x, "a rock of %.1f m broke into %d" % [rocks.DUST + 0.1 + i * 0.5, loose.list.size()])
		for rock in loose.list:
			least = minf(least, rock.r)
	_expect(least >= rocks.LEAST and least < rocks.DUST, "a piece of a rock is %.1f m" % least)
	loose.list.clear()
	loose.burst(from, Vector3.ZERO, rocks.DUST)
	_expect(loose.list.is_empty(), "a rock of %.1f m came to pieces" % rocks.DUST)
	var space: Node3D = load("res://scripts/space_world.gd").new()
	space._build_asteroids()
	var smallest := INF
	var count := 0
	for rk in space.rocks:
		for r in rk.radii:
			smallest = minf(smallest, r)
			count += 1
	_expect(count > 0 and smallest >= rocks.LEAST - 0.01, "a rock of %.1f m in a cluster" % smallest)
	space.free()
	finder.free()

	print("rocks: %s  %d lots of rocks put ahead, %d rocks, each %.0f to %.0f m off the ship's way; the smallest rock anywhere is %.1f m, of %d in the clusters" % [
		"ok" if _fails == 0 else "%d wrong" % _fails, lots, all, nearest, widest, minf(smallest, least), count])
	quit(0 if _fails == 0 else 1)
