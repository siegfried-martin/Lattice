# Checks the dust in open space and the trawl that gathers it (EVT-7): that the dust is where it was, and mostly where nobody lives,
# and that the trawl pays for more line and more speed, loses what it's carrying to a clump it was too greedy for, and rewards
# easing in before one. Run by `make check`:
#   godot --headless --path . --script res://tests/trawl.gd
extends SceneTree

var _fails := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("trawl: ", what)


func _initialize() -> void:
	await process_frame
	var galaxy: Node = root.get_node("Galaxy")
	var dust: GDScript = load("res://scripts/dust.gd")
	var trawl: GDScript = load("res://scripts/trawl.gd")
	var hulls: GDScript = load("res://scripts/hulls.gd")
	var fittings: GDScript = load("res://scripts/fittings.gd")
	var T: Dictionary = trawl.T
	# The dust: the same each time it's asked for, mostly where nobody lives, thickest along a streak's middle and gone well off it.
	var empty := [0, 0]
	var lived := [0, 0]
	var streaks := 0
	for c in galaxy.sectors:
		var here: Array = dust.streaks(c)
		var tally: Array = empty if galaxy.sectors[c].bodies.is_empty() else lived
		tally[0] += 1
		tally[1] += here.size()
		streaks += here.size()
		for s in here:
			var mid: Vector3 = ((s.a as Vector3) + (s.b as Vector3)) * 0.5
			_expect(is_equal_approx(dust.at(mid), maxf(s.thick, dust.at(mid))) and dust.at(mid) >= s.thick - 0.001 and dust.at(mid) <= 1.0, "dust at the middle of a streak in %s: %.2f of %.2f" % [c, dust.at(mid), s.thick])
			_expect(dust.at(mid + Vector3(0.0, 6000.0, 0.0)) == 0.0, "dust 6 km over a streak")
			_expect(galaxy.hex_distance(galaxy.hex_of(s.a), c) <= 1 and galaxy.hex_distance(galaxy.hex_of(s.b), c) <= 1, "a streak of %s ends far from it" % c)
		_expect(dust.words(c) != "" or here.is_empty(), "no word for the dust in %s" % c)
	dust._known = {}
	for c in galaxy.sectors:
		_expect(dust.streaks(c).size() <= 3 and JSON.stringify(dust.streaks(c).map(func(s): return [s.a, s.b, s.wide, s.thick])) == JSON.stringify(dust.streaks(c).map(func(s): return [s.a, s.b, s.wide, s.thick])), "streaks of %s" % c)
	var again := 0
	for c in galaxy.sectors:
		again += dust.streaks(c).size()
	_expect(again == streaks and streaks > 50, "%d streaks, then %d" % [streaks, again])
	_expect(empty[0] > 0 and lived[0] > 0 and float(empty[1]) / empty[0] > 2.0 * float(lived[1]) / lived[0], "streaks a sector: %.2f where nobody lives, %.2f where somebody does" % [float(empty[1]) / empty[0], float(lived[1]) / lived[0]])
	_expect(dust.at(Vector3(-1e6, 0.0, -1e6)) == 0.0, "dust off the map")

	# The trawl. Nothing without dust, or with the line in, or standing still; more with more line, and more with more speed.
	var rng := RandomNumberGenerator.new()
	var quiet := func(line: float, thick: float, speed: float, seconds: float) -> float:
		rng.seed = 1
		var r: RefCounted = trawl.Run.new(rng)
		r.line = line
		for i in int(seconds * 30.0):
			r.clumps.clear()
			r.step(1.0 / 30.0, thick, speed, 0.0)
		return r.held
	_expect(quiet.call(1.0, 0.0, 1.0, 30.0) == 0.0 and quiet.call(0.0, 1.0, 1.0, 30.0) == 0.0 and quiet.call(1.0, 1.0, 0.0, 30.0) == 0.0, "something for nothing")
	_expect(quiet.call(1.0, 1.0, 1.0, 20.0) > quiet.call(0.3, 1.0, 1.0, 20.0) * 1.5 and quiet.call(1.0, 1.0, 1.0, 20.0) > quiet.call(1.0, 1.0, 0.5, 20.0) * 1.5
		and quiet.call(1.0, 1.0, 1.0, 20.0) > quiet.call(1.0, 0.4, 1.0, 20.0) * 2.0, "more line, more speed and thicker dust each gather more")
	_expect(quiet.call(1.0, 0.3, 1.0, 120.0) > quiet.call(1.0, 0.3, 1.0, 60.0) * 2.2, "it's worth leaving out: %.0f in two minutes, %.0f in one" % [quiet.call(1.0, 0.3, 1.0, 120.0), quiet.call(1.0, 0.3, 1.0, 60.0)])
	_expect(quiet.call(1.0, 1.0, 1.0, 200.0) == 0.0, "a collector too full for a full line at top speed doesn't part it")
	# Brought all the way in, what's in the collector is aboard, and only then.
	rng.seed = 2
	var r: RefCounted = trawl.Run.new(rng)
	var got := {}
	for i in 30 * 10:
		r.clumps.clear()
		got = r.step(1.0 / 30.0, 1.0, 0.6, 1.0)
	var had: float = r.held
	_expect(r.line == 1.0 and had > 0.0 and got.is_empty() and r.strain > 0.0 and r.strain < 1.0, "ten seconds out: line %.2f, %.1f held, strain %.2f" % [r.line, had, r.strain])
	var aboard := 0.0
	for i in 30 * 5:
		r.clumps.clear()
		aboard += r.step(1.0 / 30.0, 0.0, 0.6, -1.0).get("banked", 0.0)
	_expect(r.line == 0.0 and r.held == 0.0 and is_equal_approx(aboard, had), "brought in: %.1f aboard of %.1f" % [aboard, had])
	# A big clump on a long line parts it, and what was held is lost; the same clump on a short line is caught.
	for short in [false, true]:
		r = trawl.Run.new(rng)
		r.line = 0.25 if short else 1.0
		r.held = 100.0
		r.clumps.append({"at": 0.01, "size": 0.9})
		got = r.step(0.1, 0.0, 1.0, 0.0)
		if short:
			_expect(got.has("caught") and r.held > 100.0 and r.line == 0.25 and r.rig == 0.0, "a clump on a short line: %s" % got)
		else:
			_expect(is_equal_approx(got.get("parted", 0.0), 100.0) and r.held == 0.0 and r.line == 0.0 and r.rig == T.rig, "a clump on a long line: %s" % got)
			_expect(r.step(1.0, 1.0, 1.0, 1.0).is_empty() and r.line == 0.0, "a line out while another's being rigged")
			for i in 30 * 9:
				r.step(1.0 / 30.0, 1.0, 1.0, 1.0)
			_expect(r.rig == 0.0 and r.line > 0.0, "a new line, rigged")
	# Over ten minutes of thick dust at top speed: someone who eases in before each clump that's too big, and banks now and then, takes
	# home more than someone who lets it all out and leaves it.
	var take := func(careful: bool, seed_: int, gathers: float) -> Array:
		rng.seed = seed_
		var run: RefCounted = trawl.Run.new(rng)
		run.gathers = gathers
		var home := 0.0
		var lost := 0.0
		for i in 30 * 600:
			var pull := 1.0
			if careful:
				if run.clumps.any(func(c): return run.load_with(c.size, 1.0) > 0.92):
					pull = -1.0
				elif run.held > 250.0:
					pull = -1.0
				elif run.load_with(0.0, 1.0) > 0.8:
					pull = 0.0
			var what: Dictionary = run.step(1.0 / 30.0, 1.0, 1.0, pull)
			home += what.get("banked", 0.0)
			lost += what.get("parted", 0.0)
		return [home, lost]
	var with_care := 0.0
	var left_out := 0.0
	var wide := 0.0
	var parted := 0.0
	for seed_ in 40:
		with_care += take.call(true, seed_, 1.0)[0]
		wide += take.call(true, seed_, 2.0)[0]
		var greedy: Array = take.call(false, seed_, 1.0)
		left_out += greedy[0]
		parted += greedy[1]
	_expect(with_care > 0.0 and left_out == 0.0 and parted > 0.0, "left out, it brings home %.0f and loses %.0f" % [left_out / 40.0, parted / 40.0])
	_expect(wide > with_care * 1.6, "a wide trawl brings home %.0f to the basic one's %.0f" % [wide / 40.0, with_care / 40.0])
	# Every ship has a place for a better one, and none is built with it.
	for cls in hulls.COUNT:
		_expect(hulls.of(cls).trawl.is_empty() and fittings.stock(cls).has("trawl"), "%s's trawl" % hulls.of(cls).name)
	_expect(hulls.of(hulls.GUNBOAT, "trawl=wide trawl*-1").trawl.get("gathers", 0.0) == 2.0 and fittings.outside("trawl=wide trawl*-1") == "", "a wide trawl fitted")
	if _fails == 0:
		print("trawl: ok %d streaks, %.1f a sector where nobody lives and %.1f where somebody does; ten minutes in thick dust bring home %.0f with care, %.0f with a wide trawl" % [
			streaks, float(empty[1]) / empty[0], float(lived[1]) / lived[0], with_care / 40.0, wide / 40.0])
	quit(1 if _fails > 0 else 0)
