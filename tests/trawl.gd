# Checks the dust in open space and the trawl (EVT-7): that a field of dust is put ahead of the player, on their way, well clear of
# every planet, station and cluster of asteroids, one at a time, and is gone once it's left behind; that what goes by the ship goes
# by at its speed, with more of it, gold and black, where the dust is; that the bucket takes what it meets on its way back and no
# more than it holds; and that a throw that's aimed brings home more than one that isn't. Run by `make check`:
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
	# The dust. A field is put ahead of someone under way: on their way, so that flying on goes through it; thickest at its middle
	# and nothing at its edge; and never near a planet, a moon, a station or a cluster of asteroids.
	var D: Dictionary = dust.T
	var made := 0
	var refused := 0
	var d: Node3D = dust.new()
	d.rng.seed = 11
	for c in galaxy.sectors:
		for turn in 4:
			var from: Vector3 = galaxy.sectors[c].center + Vector3(600.0 * turn, 0.0, -400.0 * turn)
			var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 4.0 + 0.3)
			d.field = {}
			if not d.start(from, way):
				refused += 1
				_expect(d.field.is_empty(), "a field that couldn't be there is there")
				continue
			made += 1
			var f: Dictionary = d.field
			var to: Vector3 = (f.at as Vector3) - from
			var along := to.dot(way)
			var beside := (to - way * along).length()
			_expect(f.r >= D.wide.x and f.r <= D.wide.y and along >= D.ahead.x + f.r - 1.0 and along <= D.ahead.y + f.r + 1.0, "a field %.0f m wide, %.0f m ahead" % [f.r, along])
			_expect(beside <= f.r * D.aside + 1.0 and d.at(from + way * along) > 0.0, "a field %.0f m off the way of someone who'd fly through it" % beside)
			_expect(is_equal_approx(d.at(f.at), f.thick) and f.thick >= D.thick.x and d.at((f.at as Vector3) + Vector3(f.r + 1.0, 0.0, 0.0)) == 0.0 and d.at(from) == 0.0, "how thick a field is")
			_expect(d.at((f.at as Vector3) + Vector3(f.r * 0.5, 0.0, 0.0)) < f.thick and d.at((f.at as Vector3) + Vector3(f.r * 0.5, 0.0, 0.0)) > d.at((f.at as Vector3) + Vector3(f.r * 0.9, 0.0, 0.0)), "a field doesn't thin toward its edge")
			_expect(galaxy.clearance(f.at) >= D.clear + f.r, "a field %.0f m from a planet" % galaxy.clearance(f.at))
			for st in galaxy.stations:
				_expect((f.at as Vector3).distance_to(st.world) - st.radius >= D.clear + f.r, "a field by a station")
			for cl in galaxy.clusters:
				_expect((f.at as Vector3).distance_to(cl.center) >= cl.extent + D.rocks + f.r, "a field %.0f m from the middle of some asteroids %.0f m across" % [(f.at as Vector3).distance_to(cl.center), cl.extent])
	_expect(made > 40 and refused > 40, "%d fields put there and %d refused, of %d tries" % [made, refused, made + refused])
	for b in galaxy.bodies:
		if b != null:
			_expect(not dust.open_at(b.world + Vector3(b.radius + 3000.0, 0.0, 0.0), 1200.0), "a field 3 km over %s" % b.name)
	for cl in galaxy.clusters:
		_expect(not dust.open_at(cl.center + Vector3(cl.extent + 500.0, 0.0, 0.0), 1200.0), "a field beside some asteroids")
	# Under way: none at first, none for someone standing still, then one ahead; only one at a time; gone once it's left behind, and
	# then a while until the next.
	var open_sector := Vector2i.ZERO
	for c in galaxy.sectors:
		if galaxy.sectors[c].bodies.is_empty() and dust.open_at(galaxy.sectors[c].center, D.wide.y + D.ahead.y + 4000.0):
			open_sector = c
			break
	var me: Vector3 = galaxy.sectors[open_sector].center
	d.drop()
	d.step(1.0, me, Vector3.FORWARD * 60.0)
	_expect(d.field.is_empty() and d.here == 0.0, "a field at once")
	for i in 600:
		d.step(1.0, me, Vector3.ZERO)
	_expect(d.field.is_empty(), "a field for someone standing still")
	for i in int(D.first):
		d.step(1.0, me, Vector3.FORWARD * 60.0)
	_expect(not d.field.is_empty(), "no field after %.0f s under way where nobody lives" % D.first)
	var first: Dictionary = d.field
	for i in 600:
		d.step(1.0, me, Vector3.FORWARD * 60.0)
	_expect(is_same(d.field, first), "a second field while the first's there")
	d.step(1.0, first.at, Vector3.FORWARD * 60.0)
	_expect(is_equal_approx(d.here, first.thick), "at a field's middle it's %.2f thick, of %.2f" % [d.here, first.thick])
	var past: Vector3 = (first.at as Vector3) + Vector3.FORWARD * (first.r + D.left + 10.0)
	d.step(1.0, past, Vector3.FORWARD * 60.0)
	_expect(d.field.is_empty() and d.here == 0.0, "a field that's been left behind is still there")
	for i in int(D.every * 0.6 / D.empty) - 2:
		d.step(1.0, past, Vector3.FORWARD * 60.0)
	_expect(d.field.is_empty(), "the next field at once")
	d.free()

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
		print("trawl: ok %d fields of dust put ahead and %d refused for what's near; ten minutes in thick dust at 90 m/s bring home %.0f with an aim, %.0f without one, %.0f with a wide trawl" % [
			made, refused, with_aim, without, wide])
	quit(1 if _fails > 0 else 0)
