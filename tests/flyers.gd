# Checks what the space world decides for several players flying in it at once (NET-7): the docks keep each of them a slot, and what's
# only looked at near somebody is looked at near any of them. Run by `make check`:
#   godot --headless --path . --script res://tests/flyers.gd
extends SceneTree

var _fails := 0
var _ambient_done := false
var _fleets_done := false
var _events_done := false
var _nobody_done := false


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

	_ambient(galaxy, space, body)
	_expect(_ambient_done, "the ambient ships' part didn't get to its end")
	_fleets(galaxy, space)
	_expect(_fleets_done, "the fleets' part didn't get to its end")
	_events(galaxy, space)
	_expect(_events_done, "the events' part didn't get to its end")
	_nobody(space, body)
	_expect(_nobody_done, "with nobody flying, the world's step didn't get to its end")

	print("flyers: ok" if _fails == 0 else "flyers: %d failed" % _fails)
	quit(1 if _fails > 0 else 0)


## The ships that are nobody in particular, with two players flying in different sectors: each has their own turn up, flown once,
## and their own account of where they are and who's after them.
func _ambient(galaxy: Node, space: Node3D, here: Dictionary) -> void:
	var ambient: Node = space.ambient
	var there := {}
	for b in galaxy.bodies:
		if b != null and b.kind == "planet" and b.sector != here.sector and galaxy.owners[b.id] >= 0 and galaxy.owners[b.id] != galaxy.PIRATES \
				and galaxy.sim.siege(b.id).siege < 0 and (b.world as Vector3).distance_to(here.world) > 40000.0:
			there = b
			break
	if there.is_empty():
		_expect(false, "no second planet far from the first")
		return
	var a: int = galaxy.player_id
	var b: int = galaxy.sim.add_player(there.id)
	_expect(a >= 0 and b >= 0 and a != b, "two players: %d and %d" % [a, b])
	var by := func(body: Dictionary) -> Vector3: return (body.world as Vector3) + Vector3.RIGHT * ((body.radius as float) + 2500.0)
	var two: Array = [{"id": a, "pos": by.call(here), "vel": Vector3.ZERO, "among": false}, {"id": b, "pos": by.call(there), "vel": Vector3.ZERO, "among": false}]
	space.fleets.active = true
	ambient.rng.seed = 5
	ambient.groups.clear()
	ambient.seats.clear()
	ambient.seat(a).quiet = 1e6   # nobody's attacked: this is about who turns up
	ambient.seat(b).quiet = 1e6
	for i in 1200:
		ambient.update(0.25, two)
	var near := func(g: Dictionary, f: Dictionary) -> bool: return g.ships.any(func(s): return (s.pos as Vector3).distance_to(f.pos) <= ambient.GONE)
	var for_a: Array = ambient.groups.filter(func(g): return g.for == a)
	var for_b: Array = ambient.groups.filter(func(g): return g.for == b)
	_expect(not for_a.is_empty() and not for_b.is_empty() and for_a.size() + for_b.size() == ambient.groups.size(),
		"after five minutes, %d groups for one player and %d for the other, of %d" % [for_a.size(), for_b.size(), ambient.groups.size()])
	_expect(for_a.all(func(g): return near.call(g, two[0]) and not near.call(g, two[1])) and for_b.all(func(g): return near.call(g, two[1])), "a group that's near nobody, or the wrong player")
	_expect(ambient.seat(a).area.get("sector", -1) >= 0 and ambient.seat(b).area.get("sector", -1) >= 0 and ambient.seat(a).area.sector != ambient.seat(b).area.sector and ambient.whose == -1,
		"where each is: sectors %s and %s" % [ambient.seat(a).area.get("sector", -1), ambient.seat(b).area.get("sector", -1)])
	_expect(is_equal_approx(ambient.seat(a).quiet, ambient.seat(b).quiet) and ambient.seat(a).quiet < 1e6, "the wait for pirates isn't counted for each")

	# Who's after one of them is nothing to the other.
	if not for_b.is_empty():
		for_b[0].hostile = true
		ambient.whose = b
		var theirs: bool = ambient.fighting()
		ambient.whose = a
		_expect(theirs and not ambient.fighting(), "a fight that's one player's is the other's too")
		ambient.whose = -1
		for_b[0].hostile = false

	# One lands, with the other nowhere near: theirs are gone, and the other's aren't.
	ambient.whose = b
	ambient.clear()
	ambient.whose = -1
	_expect(ambient.groups.size() == for_a.size() and ambient.groups.all(func(g): return g.for == a), "after one of two landed, %d groups, of %d that were the other's" % [ambient.groups.size(), for_a.size()])

	# And those nobody's near any more are forgotten, whoever they were for.
	two[0].pos = by.call(there)
	ambient.update(0.25, [two[0]])
	_expect(ambient.groups.all(func(g): return near.call(g, two[0])), "a group that nobody's near is still there")
	for g in ambient.groups.duplicate():
		for s in g.ships:
			space.combat.remove_ship(s)
	ambient.groups.clear()
	space.fleets.active = false
	_ambient_done = true


## The simulation's characters, with two players flying far apart: whoever's about either of them is here, once, and is gone when
## nobody's near; and what's each player's own (the army they're with, whether they can be attacked) is theirs alone.
func _fleets(galaxy: Node, space: Node3D) -> void:
	var fleets: Node = space.fleets
	var all: Array = galaxy.sim.travellers(Vector2.ZERO, 1e9, false)
	var first: Dictionary = all[0]
	var second := {}
	for t in all:
		if (t.position as Vector2).distance_to(first.position) > fleets.QUERY * 2.5:
			second = t
			break
	if second.is_empty():
		_expect(false, "no two travellers far apart")
		return
	var a: int = galaxy.player_id
	var b: int = galaxy.sim.players()[-1]
	var at := func(t: Dictionary) -> Vector3: return Vector3(t.position.x, 0.0, t.position.y) * galaxy.WIDTH
	var two: Array = [{"id": a, "pos": at.call(first), "vel": Vector3.ZERO, "among": false}, {"id": b, "pos": at.call(second), "vel": Vector3.ZERO, "among": false}]
	var about := func(p: Vector3) -> Array: return fleets.fleets.values().filter(func(f): return not f.gone and Vector2(p.x, p.z).distance_to(Vector2(fleets._where(f).x, fleets._where(f).z)) < fleets.QUERY * galaxy.WIDTH)
	fleets.seats.clear()
	fleets._poll = 0.0
	fleets.update(0.1, two)
	var one: int = about.call(two[0].pos).size()
	var other: int = about.call(two[1].pos).size()
	_expect(one > 0 and other > 0 and fleets.fleets.has(str(first.leader) if first.army < 0 else "a%d" % first.army) and fleets.fleets.has(str(second.leader) if second.army < 0 else "a%d" % second.army),
		"with two flying far apart, %d fleets about one and %d about the other, of %d" % [one, other, fleets.fleets.size()])
	_expect(fleets.fleets.values().filter(func(f): return f.shown).size() > 0 and fleets.whose == -1, "none of them shown")
	# A fight is the business of whoever it's after, or of whoever's nearest if it's between others: not of someone far off.
	var theirs: Dictionary = about.call(two[1].pos)[0] if other > 0 else {}
	if not theirs.is_empty():
		var busy := func(id: int) -> bool:
			space.whose = id
			var is_so: bool = space.ambient.fighting()
			space.whose = -1
			return is_so
		_expect(not busy.call(a) and not busy.call(b), "somebody's fighting before anything's begun")
		theirs.taken = true
		_expect(busy.call(b) and not busy.call(a), "a fight between others by one player: theirs %s, the other's %s" % [busy.call(b), busy.call(a)])
		theirs.for = a
		_expect(busy.call(a) and not busy.call(b), "a fleet that's after one player: theirs %s, the other's %s" % [busy.call(a), busy.call(b)])
		theirs.taken = false
		theirs.erase("for")
	fleets._poll = 0.0
	fleets.update(0.1, [two[0]])
	_expect(about.call(two[1].pos).is_empty() and about.call(two[0].pos).size() == one, "with one of them gone, %d fleets still where they were and %d where the other is, of %d" % [
		about.call(two[1].pos).size(), about.call(two[0].pos).size(), one])
	fleets.whose = b
	fleets.serving = 7
	fleets.active = true
	fleets.whose = -1
	_expect(fleets.serving == -1 and not fleets.active and fleets.seat(b).serving == 7 and fleets.seat(b).active, "what's one player's is the other's too")
	fleets.seats.clear()
	fleets.clear()
	_fleets_done = true


## What's found under way (EVT-1), with two players: each has their own, ahead of their own way, and one's being over is nothing to
## the other's.
func _events(galaxy: Node, space: Node3D) -> void:
	var events: Node = space.events
	var ambient: Node = space.ambient
	var a: int = galaxy.player_id
	var b: int = galaxy.sim.players()[-1]
	var empty: Array = []
	for c in galaxy.sectors:
		if galaxy.sectors[c].bodies.is_empty() and galaxy.clearance(galaxy.sectors[c].center) > 6000.0:
			empty.append(galaxy.sectors[c].center)
	if empty.size() < 2:
		_expect(false, "no two empty sectors")
		return
	events.state = func() -> Dictionary: return {"dir": Vector3.FORWARD, "fuel": 1.0, "tank": 1.0, "drive": true, "busy": false, "bound": -1, "quote": 100.0}
	events.rng.seed = 3
	events.seats.clear()
	ambient.groups.clear()
	var ok := true
	for who in [[a, empty[0]], [b, empty[1]]]:
		space.whose = who[0]
		ok = events.start("derelict", who[1], 0.5) and ok
	space.whose = -1
	var one: Dictionary = events.seats.get(a, {}).get("now", {})
	var other: Dictionary = events.seats.get(b, {}).get("now", {})
	_expect(ok and not one.is_empty() and not other.is_empty() and one.key != other.key, "two players' finds: %s and %s" % [one.get("key", "none"), other.get("key", "none")])
	var theirs: Array = ambient.groups.filter(func(g): return g.key == one.get("key", "") or g.key == other.get("key", ""))
	_expect(theirs.size() == 2 and theirs[0].for != theirs[1].for and theirs.all(func(g): return events.keeps(g)), "each one's find isn't kept, or isn't theirs")
	_expect(events.now.key == one.key, "this game's own player's find is the other's")
	space.whose = b
	events.drop()
	space.whose = -1
	_expect(events.seats[b].now.is_empty() and events.seats[a].now.get("key", "") == one.key and events.keeps(theirs[0]) != events.keeps(theirs[1]), "one player's find being over ended the other's")
	for g in ambient.groups.duplicate():
		for sh in g.ships:
			space.combat.remove_ship(sh)
	ambient.groups.clear()
	events.seats.clear()
	_events_done = true


## Everyone's in port (a server with all its players landed): the world goes on being decided with nobody flying in it, and whoever
## was about isn't kept for ever.
func _nobody(space: Node3D, body: Dictionary) -> void:
	var by: Vector3 = (body.world as Vector3) + Vector3.RIGHT * ((body.radius as float) + 3000.0)
	var one := [{"id": -1, "pos": by, "vel": Vector3.ZERO, "among": false}]
	for i in 40:   # ten seconds with somebody there, so there's traffic about
		space.decide(0.25, one)
	# A server's world has no sector of its own: the docks that stand are those of wherever somebody's flying.
	var far: Dictionary = {}
	for b in _bodies(space):
		if b.kind == "planet" and b.sector != body.sector and space.docks.ports.has(b.id) == false and not far.has("id"):
			far = b
	var two: Array = one + [{"id": 2, "pos": (far.world as Vector3) + Vector3.RIGHT * ((far.radius as float) + 3000.0), "vel": Vector3.ZERO, "among": false}]
	space.decide(0.6, two)
	_expect(space.docks.ports.has(body.id) and space.docks.ports.has(far.id), "with two flying in two sectors, both sectors' docks aren't up")
	space.decide(0.6, one)
	_expect(space.docks.ports.has(body.id) and not space.docks.ports.has(far.id), "the docks of a sector nobody's in are still up")
	var had: int = space.combat.ships.size()
	for i in 240:   # and a minute with nobody
		space.decide(0.25, [])
	_expect(space.docks.ports.is_empty(), "with nobody flying there are docks up")
	_expect(space.flyers.is_empty() and space.combat.ships.size() <= had, "with nobody flying there are %d ships, of %d before" % [space.combat.ships.size(), had])
	print("flyers: with nobody flying, %d ships of %d are still about after a minute" % [space.combat.ships.size(), had])
	_nobody_done = true


func _bodies(space: Node3D) -> Array:
	return space.get_tree().root.get_node("Galaxy").bodies.filter(func(b): return b != null)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("flyers: ", what)
