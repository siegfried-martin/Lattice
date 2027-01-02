# Checks the dust in open space and the trawl (EVT-7): that the dust is where it was, and mostly where nobody lives; that what goes by
# the ship goes by at its speed, with more gold where the dust is; that the bucket takes what it meets on its way back and no more
# than it holds; and that a throw that's aimed brings home more than one that isn't. Run by `make check`:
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

	# The trawl. Nothing goes by a ship that's standing still; at speed there's more of it, and more gold in the dust than out of it.
	var rng := RandomNumberGenerator.new()
	var seen := func(flow: float, thick: float, seconds: float) -> Array:
		rng.seed = 1
		var r: RefCounted = trawl.Run.new(rng)
		var n := [0, 0]
		for i in int(seconds * 30.0):
			var had: int = r.pieces.size()
			r.step(1.0 / 30.0, flow, thick)
			if r.pieces.size() > had:
				n[1 if r.pieces[-1].gold else 0] += 1
		return n
	var still: Array = seen.call(0.0, 1.0, 60.0)
	var thin: Array = seen.call(90.0, 0.0, 1200.0)
	var thick: Array = seen.call(90.0, 1.0, 1200.0)
	var fast: Array = seen.call(180.0, 0.0, 1200.0)
	_expect(still == [0, 0], "things go by a ship that's still: %s" % [still])
	_expect(thin[0] > thin[1] * 4 and thin[1] > 10 and thick[1] > thin[1] * 3 and fast[1] > thin[1] * 1.5, "twenty minutes at 90 m/s: %s out of the dust, %s in it; at 180 m/s %s" % [thin, thick, fast])
	# A piece goes by at the ship's speed, but for its own drift, and is gone once it's out of sight astern.
	var r: RefCounted = trawl.Run.new(rng)
	var p: Dictionary = r.add(true, Vector2(100.0, 120.0))
	p.vel = Vector2(0.0, 5.0)
	r.step(1.0, 90.0, 0.0)
	r.pieces = [p]
	_expect((p.at as Vector2).is_equal_approx(Vector2(10.0, 125.0)), "a piece after a second at 90 m/s: %s" % p.at)
	for i in 20:
		r.step(1.0, 90.0, 0.0)
	_expect(not r.pieces.has(p), "a piece that's gone by is still there")
	# A throw: the mouse held, which builds it, and let go astern. Not ahead, nor without holding, nor with the bucket out.
	r = trawl.Run.new(rng)
	_expect(not r.cast(Vector2(-100.0, 0.0)) and r.bucket.is_empty(), "a throw without holding")
	_expect(r.hold() and r.power == 0.0, "holding")
	_expect(not r.cast(Vector2(50.0, 10.0)) and r.power < 0.0, "a throw ahead")
	r.hold()
	for i in 30:
		r.step(T.charge / 60.0, 0.0, 0.0)
	_expect(is_equal_approx(r.power, 0.5), "half way through holding: %.2f" % r.power)
	_expect(r.cast(Vector2(-4.0, 3.0)) and (r.bucket.to as Vector2).is_equal_approx(Vector2(-0.8, 0.6) * (T.short + T.reach) * 0.5) and not r.hold(), "a throw at half: %s" % [r.bucket])
	r = trawl.Run.new(rng)
	r.hold()
	r.step(T.charge * 3.0, 0.0, 0.0)
	_expect(r.power == 1.0 and r.cast(Vector2(-1.0, 0.0)) and is_equal_approx((r.bucket.to as Vector2).x, -T.reach), "the longest throw")
	r = trawl.Run.new(rng)
	r.hold()
	r.step(T.charge, 0.0, 0.0)
	_expect(r.cast(Vector2(-1.0, 1.0)) and absf((r.bucket.to as Vector2).y) < r.half and (r.bucket.to as Vector2).length() > T.short, "a long throw to one side goes out of sight: %s" % [r.bucket.to])
	# On its way out the bucket's shut. On its way back it takes what's in its way, the furthest first, while there's room: so two black
	# pieces beyond a gold one leave the gold where it is.
	for case in [[true, false, false], [false, false, true], [false, true, true]]:
		r = trawl.Run.new(rng)
		r.holds = 2
		var lay: Array = []
		for i in 3:
			lay.append(r.add(case[i], Vector2(-150.0 - 120.0 * i, 0.0)))
			lay[-1].vel = Vector2.ZERO
		r.hold()
		r.step(T.charge, 0.0, 0.0)
		r.cast(Vector2(-1.0, 0.0))
		var got := {}
		var out_with := -1
		for i in 600:
			got = r.step(1.0 / 60.0, 0.0, 0.0)
			if not r.bucket.is_empty() and r.bucket.going:
				out_with = r.bucket.held.size()
			if not got.is_empty():
				break
		_expect(out_with == 0, "the bucket took something on its way out")
		_expect(got.get("gold", 0) + got.get("junk", 0) == 2 and r.pieces == [lay[0]] and r.bucket.is_empty(), "three in the way of a bucket for two: %s, %d left" % [got, r.pieces.size()])
		_expect(got.get("gold", 0) == case.slice(1).count(true) and is_equal_approx(got.get("worth", -1.0), (lay[1].worth as float) + (lay[2].worth as float)), "what came home of %s: %s" % [case, got])
	# Put away with the bucket out, it's aboard at once with what's in it.
	r = trawl.Run.new(rng)
	r.bucket = {"at": Vector2(-200.0, 0.0), "to": Vector2(-300.0, 0.0), "going": false, "held": [r.add(true, Vector2.ZERO)]}
	var kept: Dictionary = r.stow()
	_expect(kept.gold == 1 and kept.worth >= T.worth.x and r.bucket.is_empty(), "stowed: %s" % kept)
	# Ten minutes in the thickest dust at 90 m/s. Someone who throws where a gold piece will be when the bucket comes back by it takes
	# home far more than someone who throws anywhere astern; and a bucket for four more than a bucket for two.
	var take := func(aimed: bool, seed_: int, holds: int) -> float:
		rng.seed = seed_
		var hand := RandomNumberGenerator.new()
		hand.seed = seed_ + 1000
		var run: RefCounted = trawl.Run.new(rng)
		run.holds = holds
		var home := 0.0
		var flow := 90.0
		var at := Vector2.ZERO
		var held_for := 0.0
		for i in 60 * 600:
			if run.bucket.is_empty() and run.power < 0.0:
				at = Vector2.ZERO
				if aimed:
					for piece in run.pieces:
						if not piece.gold:
							continue
						# Where it will be when the bucket, thrown as far as it goes, comes back to it.
						var far: float = (piece.at as Vector2).length()
						var then: Vector2 = piece.at
						for k in 6:
							then = (piece.at as Vector2) + ((piece.vel as Vector2) - Vector2(flow, 0.0)) * (T.charge + trawl.Run.time_out(T.reach) + (T.reach - far) / T.back)
							far = then.length()
						if then.x < -20.0 and far < T.reach - 20.0:
							at = then
							break
				else:
					at = Vector2(-hand.randf_range(50.0, 600.0), hand.randf_range(-250.0, 250.0))
				if at != Vector2.ZERO:
					run.hold()
					held_for = 0.0
			elif run.power >= 0.0:
				held_for += 1.0 / 60.0
				if held_for >= T.charge:
					run.cast(at)
			home += run.step(1.0 / 60.0, flow, 1.0).get("worth", 0.0)
		return home
	var with_aim := 0.0
	var without := 0.0
	var wide := 0.0
	for seed_ in 12:
		with_aim += take.call(true, seed_, T.holds) / 12.0
		without += take.call(false, seed_, T.holds) / 12.0
		wide += take.call(true, seed_, 4) / 12.0
	_expect(with_aim > without * 2.0 and without >= 0.0 and with_aim > 500.0, "ten minutes: %.0f credits with an aim, %.0f without" % [with_aim, without])
	_expect(wide >= with_aim, "a bucket for four brings home %.0f to the basic one's %.0f" % [wide, with_aim])
	# Every ship has a place for a better one, and none is built with it.
	for cls in hulls.COUNT:
		_expect(hulls.of(cls).trawl.is_empty() and fittings.stock(cls).has("trawl"), "%s's trawl" % hulls.of(cls).name)
	_expect(hulls.of(hulls.GUNBOAT, "trawl=wide trawl*-1").trawl.get("holds", 0) == 4 and fittings.outside("trawl=wide trawl*-1") == "", "a wide trawl fitted")
	if _fails == 0:
		print("trawl: ok %d streaks, %.1f a sector where nobody lives and %.1f where somebody does; ten minutes in thick dust at 90 m/s bring home %.0f with an aim, %.0f without one, %.0f with a wide trawl" % [
			streaks, float(empty[1]) / empty[0], float(lived[1]) / lived[0], with_aim, without, wide])
	quit(1 if _fails > 0 else 0)
