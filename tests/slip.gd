# Checks slipstreams (EVT-8): that a lot of portals opens ahead of the ship the way it's going, each further on than the last and each
# a little off its way and no more; that a faster ship's are further off; that none opens near a planet or behind one; that they come
# by themselves to a ship under way in empty space, one lot at a time, and not to one standing still; that each one flown through
# carries the ship faster, up to the most there is, and that it wears off; and that one left behind is gone. Run by `make check`:
#   godot --headless --path . --script res://tests/slip.gd
extends SceneTree

var _fails := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("slip: ", what)


func _initialize() -> void:
	await process_frame
	var galaxy: Node = root.get_node("Galaxy")
	var slip: GDScript = load("res://scripts/slip.gd")
	var T: Dictionary = slip.T
	# Somewhere out in the open: the middle of a sector with nothing in it.
	var from := Vector3.INF
	for c in galaxy.sectors:
		if galaxy.sectors[c].bodies.is_empty() and slip.clear_at(galaxy.sectors[c].center, 8000.0):
			from = galaxy.sectors[c].center
			break
	_expect(from != Vector3.INF, "no sector with nothing in it")

	# A lot: as many as asked for, ahead, each further on, each off the ship's way by a little.
	var s: Node3D = slip.new()
	s.rng.seed = 5
	var lots := 0
	var portals := 0
	var widest := 0.0
	var straight := 0
	for i in 300:
		var n := 1 + i % 3
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * 0.7)
		var speed := 40.0 + (i % 5) * 30.0
		s.open = []
		_expect(s.start(from, way * speed, n) == n and s.open.size() == n, "a lot of %d opened %d" % [n, s.open.size()])
		lots += 1
		portals += s.open.size()
		var last := 0.0
		for p in s.open:
			var to: Vector3 = (p.at as Vector3) - from
			var along := to.dot(way)
			var beside := (to - way * along).length()
			var lead := maxf(T.lead.x, speed * T.lead.y)
			var gap := maxf(T.gap.x, speed * T.gap.y)
			_expect(absf(along - (lead if last == 0.0 else last + gap)) < 0.5, "a portal %.0f m ahead after one %.0f m ahead, at %.0f m/s" % [along, last, speed])
			_expect(beside >= T.off.x - 0.5 and beside <= Vector2(T.off.y, T.rise).length() + 0.5, "a portal %.0f m off the ship's way" % beside)
			_expect(rad_to_deg(atan2(beside, along)) < 10.0, "a portal %.1f degrees off the ship's course" % rad_to_deg(atan2(beside, along)))
			_expect(slip.clear_at(p.at), "a portal that isn't in empty space")
			widest = maxf(widest, beside)
			straight += 1 if beside < T.wide else 0
			last = along
	_expect(s.lots == lots, "%d lots counted of %d" % [s.lots, lots])
	_expect(straight == 0, "%d portals flown through by flying straight on" % straight)
	# How many there are in one, left to chance: one more often than two, and two than three.
	var by := [0, 0, 0]
	for i in 600:
		s.open = []
		by[s.start(from, Vector3.FORWARD * 90.0) - 1] += 1
	_expect(by[0] > by[1] and by[1] > by[2] and by[2] > 40, "lots of one, two and three: %s" % [by])
	# Standing still there's no way to be going.
	s.open = []
	_expect(s.start(from, Vector3.ZERO) == 0 and s.open.is_empty(), "portals for a ship that's going nowhere")
	# None near a planet or a moon, whichever way the ship's going; and none behind one.
	for b in galaxy.bodies:
		if b == null:
			continue
		var over: Vector3 = b.world + Vector3(b.radius + 300.0, 0.0, 0.0)
		_expect(not slip.clear_at(over), "empty space 300 m over %s" % b.name)
		for way in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT]:
			s.open = []
			s.start(over, way * 20.0, 3)
			_expect(s.open.all(func(p): return slip.clear_at(p.at)), "a portal near %s" % b.name)
		var far: Vector3 = b.world + Vector3(b.radius + 4000.0, 0.0, 0.0)
		var beyond: Vector3 = b.world - Vector3(b.radius + 4000.0, 0.0, 0.0)
		if slip.clear_at(beyond):
			_expect(not slip.open_to(far, beyond), "a portal opens behind %s" % b.name)
	s.free()

	# Under way: nothing at once, nothing for a ship standing still however long, and then a lot ahead.
	s = slip.new()
	s.rng.seed = 9
	var ship := from
	var vel := Vector3.FORWARD * 80.0
	s.step(1.0, ship, vel)
	_expect(s.open.is_empty(), "portals as soon as the ship's under way")
	for i in 600:
		s.step(1.0, ship, Vector3.ZERO)
	_expect(s.open.is_empty(), "portals for a ship that's standing still")
	var took := 1.0
	while s.open.is_empty() and took < 500.0:
		took += 1.0
		s.step(1.0, ship, vel)
	_expect(not s.open.is_empty() and absf(took - T.first) <= 1.5, "the first portals after %.0f s under way" % took)
	# One lot at a time: while there's one open, no more.
	var n: int = s.open.size()
	for i in 5:
		s.step(1.0, ship, vel)
	_expect(s.open.size() == n and s.lots == 1, "more portals while there are some: %d after %d" % [s.open.size(), n])
	# Flown by and not through, it's gone once it's behind, and there's a wait for the next.
	var left: Vector3 = s.open[-1].at
	ship = left + Vector3.FORWARD * (T.behind + 50.0) + Vector3.RIGHT * (T.wide + 300.0)
	s.step(0.1, ship, vel)
	_expect(s.open.is_empty() and s.level == 0 and s.mult == 1.0, "a portal that was flown past: %d left, carried by %d" % [s.open.size(), s.level])
	took = 0.0
	while s.open.is_empty() and took < 500.0:
		took += 1.0
		s.step(1.0, ship, vel)
	_expect(not s.open.is_empty() and took >= T.every.x - 1.0 and took <= T.every.y + 1.5, "the next portals %.0f s after the last were gone" % took)

	# Through them: each carries the ship faster, once, up to the most, and it wears off.
	s.open = []
	s.start(ship, vel, 3)
	for i in 3:
		s.step(1.0, ship, vel)   # they open one after another
	_expect(s.open.size() == 3 and s.level == 0, "carried before it's through anything")
	for i in 3:
		var at: Vector3 = s.open[0].at
		var got: Dictionary = s.step(0.1, at + Vector3(T.wide * 0.6, 0.0, 0.0), vel)
		_expect(got.get("passed", 0) == i + 1 and s.level == i + 1 and s.open.size() == 2 - i, "through portal %d: %s, carried by %d, %d left" % [i + 1, got, s.level, s.open.size()])
		_expect(s.step(0.1, at, Vector3.ZERO).is_empty() and s.level == i + 1, "through the same portal twice")
	for i in 80:
		s.step(0.1, ship, Vector3.ZERO)
	_expect(is_equal_approx(s.mult, 1.0 + T.gain * 3), "three portals make it %.2f times as fast" % s.mult)
	# No more than the most.
	for i in T.most + 2:
		s.open = [{"at": ship, "way": Vector3.FORWARD, "t": s.clock - 5.0, "look": 0.0, "for": 0}]
		s.step(0.1, ship, Vector3.ZERO)
	_expect(s.level == T.most, "carried by %d of %d at the most" % [s.level, T.most])
	for i in int(T.holds) + 1:
		s.step(1.0, ship, Vector3.ZERO)
	_expect(s.level == 0, "still carried %.0f s after the last portal" % (T.holds + 1.0))
	for i in 100:
		s.step(0.1, ship, Vector3.ZERO)
	_expect(is_equal_approx(s.mult, 1.0), "the speed didn't wear off: %.2f" % s.mult)
	# One that's been there long enough is gone; landing or the Lattice ends what's carrying the ship; a new start clears it all.
	s.open = [{"at": ship + Vector3.FORWARD * 3000.0, "way": Vector3.FORWARD, "t": s.clock, "look": 0.0, "for": 0}]
	s.step(T.lasts - 1.0, ship, Vector3.ZERO)
	_expect(s.open.size() == 1, "a portal gone before its time")
	s.step(2.0, ship, Vector3.ZERO)
	_expect(s.open.is_empty(), "a portal that stays for ever")
	s.level = 2
	s.held = 10.0
	s.mult = 1.6
	s.calm()
	_expect(s.level == 0 and s.mult == 1.0, "calm")
	s.open = [{"at": ship, "way": Vector3.FORWARD, "t": 1e9, "look": 0.0, "for": 0}]
	s.clear()
	_expect(s.open.is_empty() and s._wait == T.first, "a new start")

	# Two flying, far apart (NET-7): each has a lot opened ahead of their own way, on their own wait; each is carried by what they fly
	# through themselves, whoever it opened for; and one who's no longer flying isn't carried.
	s.clear()
	var there := ship + Vector3.BACK * 40000.0
	var two: Array = [{"id": 7, "pos": ship, "vel": vel}, {"id": 9, "pos": there, "vel": Vector3.BACK * 80.0}]
	for i in int(T.first) + 2:
		s.step_all(1.0, two)
	var for_7: Array = s.open.filter(func(p): return p.for == 7)
	var for_9: Array = s.open.filter(func(p): return p.for == 9)
	_expect(not for_7.is_empty() and not for_9.is_empty() and for_7.size() + for_9.size() == s.open.size(), "with two flying, %d portals for one and %d for the other, of %d" % [
		for_7.size(), for_9.size(), s.open.size()])
	_expect(for_7.all(func(p): return (p.at as Vector3).distance_to(ship) < (p.at as Vector3).distance_to(there))
		and for_9.all(func(p): return (p.at as Vector3).distance_to(there) < (p.at as Vector3).distance_to(ship)), "a portal that opened ahead of the other of two")
	for i in 5:
		s.step_all(1.0, two)   # they open one after another
	var had: int = s.open.size()
	two[1].pos = for_7[0].at   # the second flies through one that opened for the first
	var got: Dictionary = s.step_all(0.1, two)
	_expect(got.has(9) and not got.has(7) and s.rider(9).level == 1 and s.rider(7).level == 0 and s.open.size() == had - 1,
		"through the other's portal: %s, carried by %d and %d, %d of %d left" % [got, s.rider(9).level, s.rider(7).level, s.open.size(), had])
	s.whose = 7
	_expect(s.level == 0 and s.mult == 1.0, "this game's own ship is carried by what another flew through")
	s.whose = 9
	_expect(s.level == 1, "this game's own ship isn't carried by what it flew through")
	s.step_all(0.1, [two[0]])
	_expect(not s.riders.has(9) and s.riders.has(7), "one who's gone is still carried")
	s.free()

	print("slip: %s  %d lots opened out in the open, %d portals, none more than %.0f m off the ship's way and %d of them on it; left to chance, %s lots of one, two and three" % [
		"ok" if _fails == 0 else "%d wrong" % _fails, lots, portals, widest, straight, by])
	quit(0 if _fails == 0 else 1)
