# Checks what the space world decides for several players flying in it at once (NET-7): the docks keep each of them a slot, and what's
# only looked at near somebody is looked at near any of them. Run by `make check`:
#   godot --headless --path . --script res://tests/flyers.gd
extends SceneTree

var _fails := 0


func _initialize() -> void:
	await process_frame   # the autoloads aren't there before
	var hulls: GDScript = load("res://scripts/hulls.gd")
	var station: GDScript = load("res://scripts/docking_station.gd")
	var galaxy: Node = root.get_node("Galaxy")
	var space: Node3D = load("res://scripts/space_world.gd").new()
	root.add_child(space)
	space.build()
	var docks: Node = space.docks
	var shuttle: Dictionary = hulls.of(0)
	var body := {}
	for b in galaxy.bodies:
		if b != null and b.kind == "planet" and galaxy.owners[b.id] >= 0 and galaxy.sim.siege(b.id).siege < 0:
			body = b
			break
	if not body.is_empty():
		space.set_current_sector(body.sector)
		space.keep_off = []
	if body.is_empty() or not docks.ports.has(body.id):
		print("flyers: no planet with docks")
		quit(1)
		return
	var xf: Transform3D = docks.ports[body.id].at[0]
	var mine: Array = station.slots_for(shuttle)
	_expect(mine.size() >= 2, "a shuttle has only %d slots to choose from" % mine.size())
	docks.visits.clear()
	var here: Vector3 = xf * station.slot(mine[0])
	var there: Vector3 = xf * station.slot(mine[1])
	var far: Vector3 = (body.world as Vector3) + Vector3.UP * 90000.0

	# Nobody flying: every slot's free.
	docks.player = {}
	_expect(docks.players.is_empty() and docks._free(body, 0, mine[0]) and docks._free(body, 0, mine[1]), "a slot's taken with nobody there")

	# One, as main says it: theirs is taken and the next isn't.
	docks.player = {"pos": here, "hull": shuttle}
	_expect(docks.players.size() == 1 and not docks._free(body, 0, mine[0]) and docks._free(body, 0, mine[1]), "the one player's slot isn't theirs")
	var alone: int = docks._left_for(body, docks.players[0])

	# Two: each has their own, the count of what's left is one less for both, and one who's nowhere near has the lot.
	docks.players = [{"pos": here, "hull": shuttle}, {"pos": there, "hull": shuttle}]
	_expect(not docks._free(body, 0, mine[0]) and not docks._free(body, 0, mine[1]), "the second player's slot is free for anyone")
	_expect(docks._left_for(body, docks.players[0]) == alone - 1 and docks._left_for(body, docks.players[1]) == alone - 1,
		"with two players in dock there are %d and %d slots left, of %d with one" % [docks._left_for(body, docks.players[0]), docks._left_for(body, docks.players[1]), alone])
	_expect(docks._left_for(body, {"pos": far, "hull": shuttle}) == station.SLOTS, "a player nowhere near a planet is counted there")

	# A planet's shown, and its guns look about them, for whoever's nearest: not only the first.
	var port: Dictionary = docks.ports[body.id]
	var near: Vector3 = (body.world as Vector3) + Vector3.RIGHT * ((body.radius as float) + 800.0)
	var away := [{"id": 1, "pos": far, "vel": Vector3.ZERO, "among": false}]
	var both: Array = away + [{"id": 2, "pos": near, "vel": Vector3.ZERO, "among": false}]
	docks._poll = 0.0
	docks.update(0.1, away)
	_expect(not port.shown, "a planet's ships are out with nobody near")
	docks._poll = 0.0
	docks.update(0.1, both)
	_expect(port.shown, "a planet's ships aren't out for the second of two flying")
	docks._poll = 0.0
	docks.update(0.1, away)
	_expect(not port.shown, "a planet's ships stay out after whoever was near has gone")
	_expect(Flyers.nearest(both, near).id == 2 and Flyers.nearest([], near).is_empty() and Flyers.off([], near) == INF and Flyers.within(both, near, 10.0) and not Flyers.within(away, near, 10.0),
		"who's nearest isn't")

	print("flyers: ok" if _fails == 0 else "flyers: %d failed" % _fails)
	quit(1 if _fails > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("flyers: ", what)
