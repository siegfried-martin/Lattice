# Checks that a world made in place of another is the same as one made fresh (Galaxy.make), which is what the menu does when it's answered
# (NET-12). Run by `make check`:
#   godot --headless --path . --script res://tests/menu.gd
extends SceneTree

var _fails := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("menu: ", what)


func _initialize() -> void:
	await process_frame
	var galaxy: GDScript = load("res://scripts/galaxy.gd")
	var fresh: Node = galaxy.new(7)
	var was: Node = galaxy.new(3)
	_expect(_all(was) != _all(fresh), "worlds 3 and 7 are the same")
	was.seen[Vector2i(0, 0)] = true
	was.docks_of(was.bodies[0])
	_expect(was.make(7), "it couldn't be made again")
	_expect(_all(was) == _all(fresh), "world 7 isn't the same made in world 3's place")
	_expect(was.seen.is_empty() and was.player_id == -1 and was._docks.is_empty(), "something of the last world is left")
	_expect(not Worlds.asks(), "a test is asked which world to play")
	fresh.free()
	was.free()
	_saved()
	if _fails == 0:
		print("menu: ok")
	quit(1 if _fails > 0 else 0)


## A saved game is offered only if this version can read it.
func _saved() -> void:
	var saves: GDScript = load("res://scripts/saves.gd")
	saves.path = "user://menu_test"
	for v in [Worlds._save_version(), Worlds._save_version() - 1]:
		var f := FileAccess.open(saves.path + ".json", FileAccess.WRITE)
		f.store_string(JSON.stringify({"planet": 1, "save": v}))
		f.close()
		_expect(saves.outdated() == (v != Worlds._save_version()), "a save of version %d is taken for %s" % [v, "an old one" if saves.outdated() else "one that works"])
	DirAccess.remove_absolute(saves.path + ".json")


## All that's laid out in a world, in words.
func _all(g: Node) -> String:
	var out := [g.size, g.sectors.size(), g.start.pos]
	for list in [g.bodies, g.stations, g.clusters]:
		for o in list:
			out.append([o.get("name", ""), o.get("world", o.get("center"))])
	for gate in g.gates:
		out.append(gate.world)
	for hop in g.hops:
		out.append(hop.length)
	for road in g.roads:
		out.append((road.track as Track).length)
	return str(out)
