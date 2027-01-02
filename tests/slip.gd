# Checks slipstreams (EVT-8): that the knots are where they were and clear of every planet; that each comes and goes to its own beat,
# and the ones that open more are there for less of the time; that the one shot hits a knot only while it's there, and hit or miss
# there's a wait for the next; that a hit opens as many rips as the knot gives, ahead of the ship the way it's going and none of them
# on its line, and a better visor opens more; and that each rip flown through carries the ship faster, up to the most there is, once
# each, and that it wears off. Run by `make check`:
#   godot --headless --path . --script res://tests/slip.gd
extends SceneTree

var _fails := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("slip: ", what)


## A time at which a knot is all there.
func _when(T: Dictionary, k: Dictionary) -> float:
	return fposmod(T.fades + 0.1 - (k.phase as float), k.per)


func _initialize() -> void:
	await process_frame
	var galaxy: Node = root.get_node("Galaxy")
	var slip: GDScript = load("res://scripts/slip.gd")
	var hulls: GDScript = load("res://scripts/hulls.gd")
	var fittings: GDScript = load("res://scripts/fittings.gd")
	var T: Dictionary = slip.T
	# The knots: the same each time, so many to a square, none near a planet, a moon or a station, and of each kind about as many
	# as there should be.
	var all: Array = []
	var squares := 0
	var kinds := [0, 0, 0]
	var open_cell := Vector2i.ZERO   # a square with knots in it, in a sector with nothing else
	var found := false
	for c in galaxy.sectors:
		var mid: Vector3 = galaxy.sectors[c].center
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				var cell: Vector2i = slip.cell_of(mid) + Vector2i(dx, dz)
				squares += 1
				var ks: Array = slip.knots(cell)
				_expect(ks.size() <= T.knots.y, "%d knots in a square" % ks.size())
				for k in ks:
					all.append([cell, k.at, k.gives, k.per, k.phase])
					kinds[k.gives - 1] += 1
					_expect(slip.cell_of(k.at) == cell and absf(k.at.y) <= T.deep and slip.clear_at(k.at), "a knot at %s" % [k.at])
					_expect(k.per >= T.per.x and k.per <= T.per.y and k.gives >= 1 and k.gives <= 3, "a knot that gives %d every %.1f s" % [k.gives, k.per])
				if not found and dx == 0 and dz == 0 and not ks.is_empty() and galaxy.sectors[c].bodies.is_empty():
					open_cell = cell
					found = true
	var was := JSON.stringify(all)
	slip._knots = {}
	var again: Array = []
	for one in all:
		if again.is_empty() or again[-1][0] != one[0]:
			for k in slip.knots(one[0]):
				again.append([one[0], k.at, k.gives, k.per, k.phase])
	_expect(was == JSON.stringify(again), "the knots aren't where they were")
	_expect(all.size() > squares and all.size() < squares * T.knots.y, "%d knots in %d squares" % [all.size(), squares])
	_expect(kinds[0] > kinds[1] and kinds[1] > kinds[2] and kinds[2] > all.size() / 12, "knots that give one, two and three: %s" % [kinds])
	for b in galaxy.bodies:
		if b != null:
			_expect(not slip.clear_at(b.world + Vector3(b.radius + 300.0, 0.0, 0.0)), "the visor works 300 m over %s" % b.name)
	_expect(found and slip.clear_at(slip.knots(open_cell)[0].at), "the visor doesn't work at a knot out in the open")

	# Coming and going: each to its beat, there and then not, and the ones that give more for less of the time.
	var share := [0.0, 0.0, 0.0]
	var of := [0, 0, 0]
	for one in all.slice(0, 300):
		var k := {"gives": one[2], "per": one[3], "phase": one[4]}
		var on := 0
		var full := false
		for i in 400:
			var now: float = slip.there(k, i * 0.25)
			_expect(now >= 0.0 and now <= 1.0 and is_equal_approx(now, slip.there(k, i * 0.25 + k.per)), "a knot's beat")
			on += 1 if now > 0.0 else 0
			full = full or now == 1.0
		_expect(full and on > 0 and on < 400, "a knot that's there %d quarter seconds of 400" % on)
		share[k.gives - 1] += on / 400.0
		of[k.gives - 1] += 1
		_expect(slip.there(k, _when(T, k)) == 1.0, "when a knot's all there")
	_expect(share[0] / of[0] > share[1] / of[1] and share[1] / of[1] > share[2] / of[2], "how much of the time each kind is there: %s of %s" % [share, of])

	# A shot. At a knot while it's there: it opens what the knot gives, and there's a wait. The rips are ahead of the ship the way it's
	# going, each further on than the last, each off its line by more than a rip is wide, and the same again from the same start.
	var ks: Array = slip.knots(open_cell)
	var k0: Dictionary = ks[0]
	var from: Vector3 = (k0.at as Vector3) + Vector3(0.0, 0.0, 1500.0)
	var course := {"at": from, "way": Vector3.FORWARD, "speed": 61.0}
	var s: Node3D = slip.new()
	s.clock = _when(T, k0)
	s.step(0.0, from)
	_expect(s.near.any(func(k): return k.cell == open_cell and k.i == 0 and k.show == 1.0) and s.loaded(), "a knot in sight, and a shot to take")
	var got: Dictionary = s.fire(from, (k0.at as Vector3) - from + Vector3(20.0, 10.0, 0.0), course)
	_expect(got.get("hit", false) and got.get("opened", 0) == k0.gives and s.rips.size() == k0.gives, "a shot at a knot that gives %d: %s" % [k0.gives, got])
	_expect(not s.loaded() and s.wait == T.charge and s.fire(from, (k0.at as Vector3) - from, course).is_empty(), "a second shot")
	_expect(s.spent.has([open_cell, 0]) and not s.near.any(func(k): return k.cell == open_cell and k.i == 0), "a knot that's been hit is still there")
	var last := 0.0
	for r in s.rips:
		var to: Vector3 = (r.at as Vector3) - from
		var along := to.dot(Vector3.FORWARD)
		var beside := (to - Vector3.FORWARD * along).length()
		_expect(along >= T.lead.x - 1.0 and along > last + T.gap.x - 1.0 or last == 0.0 and along >= T.lead.x - 1.0, "a rip %.0f m ahead after one %.0f m ahead" % [along, last])
		_expect(beside > T.rip and beside <= Vector2(T.off.y, T.rise).length() + 1.0, "a rip %.0f m off the ship's way" % beside)
		last = along
	var twin: Node3D = slip.new()
	twin.clock = s.clock
	twin.step(0.0, from)
	twin.fire(from, (k0.at as Vector3) - from, course)
	_expect(JSON.stringify(twin.rips.map(func(r): return r.at)) == JSON.stringify(s.rips.map(func(r): return r.at)), "the same shot opens rips somewhere else")
	twin.free()
	# A faster ship's are further off.
	var quick: Node3D = slip.new()
	quick.clock = s.clock
	quick.step(0.0, from)
	quick.fire(from, (k0.at as Vector3) - from, {"at": from, "way": Vector3.FORWARD, "speed": 200.0})
	_expect(is_equal_approx(((quick.rips[0].at as Vector3) - from).dot(Vector3.FORWARD), 200.0 * T.lead.y), "a fast ship's first rip is %s" % [quick.rips[0].at - from])
	quick.free()
	# A better visor opens more, and none more than the most.
	for more in [1, 2, 9]:
		var better: Node3D = slip.new()
		better.more = more
		better.clock = s.clock
		better.step(0.0, from)
		var n: int = better.fire(from, (k0.at as Vector3) - from, course).get("opened", 0)
		_expect(n == mini(k0.gives + more, T.most), "a visor that opens %d more, at a knot that gives %d: %d" % [more, k0.gives, n])
		better.free()
	# While it isn't there it can't be hit, and nor can nothing: the shot's gone all the same.
	for aim in [(k0.at as Vector3) - from, Vector3.UP]:
		var miss: Node3D = slip.new()
		miss.clock = _when(T, k0) + (T.there[k0.gives - 1] as float) + 0.2 if aim != Vector3.UP else _when(T, k0)
		miss.step(0.0, from)
		got = miss.fire(from, aim, course)
		_expect(not got.is_empty() and not got.hit and got.opened == 0 and miss.rips.is_empty() and not miss.loaded(), "a shot at %s: %s" % ["a knot that isn't there" if aim != Vector3.UP else "nothing", got])
		for i in int(T.charge) + 1:
			miss.step(1.0, from)
		_expect(miss.loaded(), "another shot, after the wait")
		miss.free()

	# The rips. Flown through, one carries the ship faster, and each one more does, up to the most; then it wears off.
	_expect(s.mult == 1.0 and s.level == 0, "carried before any's flown through")
	var first: Vector3 = s.rips[0].at
	s.rips = [s.rips[0]]
	var what := {}
	for i in 60:
		what.merge(s.step(1.0 / 60.0, first + Vector3(0.0, 0.0, T.rip * 2.0)))
	_expect(not what.has("passed") and s.level == 0 and s.rips.size() == 1, "carried by a rip two widths off")
	what = s.step(1.0 / 60.0, first + Vector3(T.rip * 0.5, 0.0, 0.0))
	_expect(what.get("passed", 0) == 1 and s.level == 1 and s.rips.is_empty() and s.held > T.holds - 0.1, "flown through one: %s" % what)
	for i in 300:
		s.step(1.0 / 60.0, first)
	_expect(s.level == 1 and is_equal_approx(s.mult, 1.0 + T.gain), "a rip isn't used twice: %d, and the ship's at %.2f of its speed" % [s.level, s.mult])
	for n in T.most + 2:
		s.rips.append({"at": from, "t": s.clock - 5.0, "used": false, "look": 0.0})
		s.step(1.0 / 60.0, from)
	_expect(s.level == T.most, "%d rips flown through carry it as %d" % [T.most + 3, s.level])
	for i in 600:
		s.step(1.0 / 60.0, from + Vector3(0.0, 5000.0, 0.0))
	_expect(is_equal_approx(s.mult, 1.0 + T.gain * T.most), "at its fastest: %.2f" % s.mult)
	for i in int(T.holds) * 60:
		s.step(1.0 / 60.0, from + Vector3(0.0, 5000.0, 0.0))
	_expect(s.level == 0 and s.mult < 1.0 + T.gain * T.most, "still carried %.0f s after the last" % (T.holds + 10.0))
	for i in 600:
		s.step(1.0 / 60.0, from + Vector3(0.0, 5000.0, 0.0))
	_expect(s.mult == 1.0, "it never wears off: %.2f" % s.mult)
	# A rip that nobody flies through goes, and in the end the knot's there again.
	s.rips.append({"at": from + Vector3(0.0, 0.0, -9000.0), "t": s.clock, "used": false, "look": 0.0})
	for i in int(maxf(T.again, T.lasts)) + 5:
		s.step(1.0, from)
	_expect(s.rips.is_empty() and s.spent.is_empty() and s.near.any(func(k): return k.cell == open_cell and k.i == 0), "a rip that never goes, or a knot that never comes back")
	s.calm()
	s.free()
	# Every ship has a place for a better visor, and none is built with one.
	for cls in hulls.COUNT:
		_expect(hulls.of(cls).visor.is_empty() and fittings.stock(cls).has("visor"), "%s's visor" % hulls.of(cls).name)
	_expect(hulls.of(hulls.GUNBOAT, "visor=survey visor*-1").visor.get("more", 0) == 1 and hulls.of(hulls.GUNBOAT, "visor=pathfinder visor*-1").visor.get("more", 0) == 2
		and fittings.outside("visor=survey visor*-1") == "", "a better visor fitted")
	_in_the_way(galaxy, slip)
	_grazed()
	if _fails == 0:
		print("slip: ok %d knots in %d squares of space, %s of them giving one, two and three; there %.0f%%, %.0f%% and %.0f%% of the time" % [
			all.size(), squares, kinds, 100.0 * share[0] / of[0], 100.0 * share[1] / of[1], 100.0 * share[2] / of[2]])
	quit(1 if _fails > 0 else 0)


## Shots taken on the way toward planets, moons and stations: a rip opens only in empty space, and none behind a planet or a moon.
func _in_the_way(galaxy: Node, slip: GDScript) -> void:
	var T: Dictionary = slip.T
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var things: Array = galaxy.bodies.filter(func(b): return b != null) + galaxy.stations
	var shots := 0
	var opened := 0
	for i in 3000:
		var o: Dictionary = things[rng.randi() % things.size()]
		var at: Vector3 = (o.world as Vector3) + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * ((o.radius as float) + rng.randf_range(T.clear, T.clear * 2.0))
		if not slip.clear_at(at):
			continue
		shots += 1
		var s: Node3D = slip.new()
		s.shots = i
		s._open({"cell": Vector2i(i, 0), "i": 0, "gives": 3}, {"at": at, "way": ((o.world as Vector3) - at).rotated(Vector3.UP, rng.randf_range(-0.5, 0.5)), "speed": 61.0 if i % 2 == 0 else 92.0})
		var from := at
		for r in s.rips:
			opened += 1
			var clear := true
			for k in 21:
				clear = clear and galaxy.clearance(from.lerp(r.at, k / 20.0)) >= 0.0
			_expect(clear and slip.clear_at(r.at), "a rip by %s, or behind it" % o.name)
			from = r.at
		s.free()
	_expect(shots > 1000 and opened > 0 and opened < shots * 3, "%d rips from %d shots toward something" % [opened, shots])
	# A hit with no room for even one is a shot kept.
	var home: Dictionary = galaxy.bodies[galaxy.home]
	var s: Node3D = slip.new()
	var at: Vector3 = (home.world as Vector3) + Vector3.BACK * ((home.radius as float) + T.clear + 50.0)
	s.near = [{"cell": Vector2i.ZERO, "i": 0, "at": at + Vector3.RIGHT * 900.0, "gives": 3, "show": 1.0}]
	var got: Dictionary = s.fire(at, Vector3.RIGHT, {"at": at, "way": Vector3.FORWARD, "speed": 61.0})
	_expect(got.get("hit", false) and got.get("opened", -1) == 0 and s.loaded() and s.near.size() == 1 and s.spent.is_empty() and s.rips.is_empty(), "a hit flying straight at %s: %s" % [home.name, got])
	s.free()


## Scraping along something in a slipstream doesn't carry the ship any faster: what it's given to hold is its own speed, and the stream's on top of that.
func _grazed() -> void:
	var f: RefCounted = load("res://scripts/space_flight.gd").new()
	f.cls = load("res://scripts/hulls.gd").of(0)
	f.place(Vector3.ZERO, Vector3.FORWARD, f.cls.max_speed)
	f.stream = 2.2
	var most := 0.0
	for i in 60:
		f.update(1.0 / 60.0, 1.0)
		f.set_velocity(f.velocity)
		most = maxf(most, f.forward_speed())
	var ought: float = f.cls.max_speed * f.stream
	_expect(most <= ought * 1.01, "scraping along in a slipstream takes a ship to %.0f m/s, and it ought to do %.0f" % [most, ought])
