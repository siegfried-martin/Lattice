# Checks slipstreams (EVT-8): that the fields of knots are where they were and clear of every planet; that a knot goes round and comes
# back; that one shot sets off the knot it hits and a miss sets off nothing, and either way there's a wait for the next; that a knot
# gone off sets off those within its reach while it's arcing, and no others; and that each ripple flown through carries the ship
# faster, up to the most there is, and that it wears off. Run by `make check`:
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
	# The fields: the same each time, most squares with one, none near a planet, a moon or a station, and each knot within its round.
	var fields: Array = []
	var squares := 0
	for c in galaxy.sectors:
		var mid: Vector3 = galaxy.sectors[c].center
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var cell: Vector2i = slip.cell_of(mid) + Vector2i(dx, dz)
				squares += 1
				var f: Dictionary = slip.field(cell)
				if f.is_empty():
					continue
				fields.append([cell, f])
				_expect(slip.cell_of(f.at) == cell and slip.clear_at(f.at, T.clear + T.wide.y), "the field of %s is at %s" % [cell, f.at])
				_expect(f.knots.size() >= T.knots.x and f.knots.size() <= T.knots.y, "%d knots in a field" % f.knots.size())
				for i in f.knots.size():
					var far: float = slip.knot_at(f, i, 37.0).distance_to(f.at)
					_expect(far <= T.wide.y * 1.02 and far >= T.wide.x * 0.4, "a knot %.0f m from its field's middle" % far)
					_expect(slip.knot_at(f, i, 5.0).is_equal_approx(slip.knot_at(f, i, 5.0 + f.knots[i].per)) and not slip.knot_at(f, i, 5.0).is_equal_approx(slip.knot_at(f, i, 25.0)), "a knot's round")
	var was := JSON.stringify(fields.map(func(f): return [f[0], f[1].at, f[1].knots.size()]))
	slip._fields = {}
	_expect(was == JSON.stringify(fields.map(func(f): return [f[0], slip.field(f[0]).at, slip.field(f[0]).knots.size()])), "the fields aren't where they were")
	_expect(fields.size() > squares * 0.4 and fields.size() < squares * 0.9, "%d fields in %d squares" % [fields.size(), squares])
	for b in galaxy.bodies:
		if b != null:
			_expect(not slip.clear_at(b.world + Vector3(b.radius + 300.0, 0.0, 0.0)), "the visor works 300 m over %s" % b.name)
	_expect(slip.clear_at(fields[0][1].at), "the visor doesn't work at a field's middle")

	# A shot. From beside a field, at one of its knots where it will be: it goes off, and there's a wait. A shot at nothing misses.
	var f: Dictionary = fields[0][1]
	var cell: Vector2i = fields[0][0]
	var from: Vector3 = (f.at as Vector3) + Vector3(0.0, 0.0, 2000.0)
	var s: Node3D = slip.new()
	s.step(0.0, from)
	_expect(s.near.size() >= f.knots.size() and s.loaded() and not s.live(), "%d knots in sight of a field of %d" % [s.near.size(), f.knots.size()])
	var aim: Vector3 = slip.knot_at(f, 0, s.clock + 2000.0 / T.bolt)   # near enough where it will be: it moves a few metres in that time
	_expect(s.fire(from, aim - from) and not s.loaded() and not s.fire(from, aim - from) and s.wait == T.charge, "the shot")
	var what := {}
	for i in 120:
		what.merge(s.step(1.0 / 60.0, from))
	_expect(what.has("hit") and not what.has("missed") and s.lit.has([cell, 0]) and s.bolt.is_empty(), "a shot at a knot: %s" % what)
	_expect(s.wait > T.charge - 2.1 and s.wait < T.charge - 1.9, "the wait, two seconds on: %.1f" % s.wait)
	var miss: Node3D = slip.new()
	miss.step(0.0, from)
	miss.fire(from, Vector3.UP)
	what = {}
	for i in 240:
		what.merge(miss.step(1.0 / 60.0, from))
	_expect(what.has("missed") and not what.has("hit") and miss.lit.is_empty() and not miss.loaded() and not miss.live(), "a shot at nothing: %s" % what)
	for i in int(T.charge) + 1:
		miss.step(1.0, from)
	_expect(miss.loaded(), "another shot, after the wait")

	# A field going off. Whatever's within reach of a knot that's arcing goes off too, and so on; what never comes within reach of one
	# doesn't. Over every field, set off at its first knot: what went off was within reach of something that had, and the rest wasn't.
	var most := 0
	var total := 0
	var alone := 0
	for pair in fields.slice(0, 60):
		var g: Dictionary = pair[1]
		var one: Node3D = slip.new()
		var by: Vector3 = (g.at as Vector3) + Vector3(0.0, 0.0, 1500.0)
		one.clock = 11.0
		one.step(0.0, by)
		one._set_off(one.near.filter(func(k): return k.cell == pair[0] and k.i == 0)[0], by)
		var went: Array = [0]
		for step in int((T.link + T.hot) * (g.knots.size() + 1) * 30.0):
			one.step(1.0 / 30.0, by)
			for key in one.lit:
				if key[0] == pair[0] and not went.has(key[1]):
					went.append(key[1])
					var near_one := false
					for other in one.lit:
						var since: float = one.clock - (one.lit[other].t as float)
						if other != key and since >= T.link - 0.001 and (one.lit[key].at as Vector3).distance_to(one.lit[other].at) < T.reach:
							near_one = true
					_expect(near_one, "a knot went off out of reach of any that had")
		_expect(not one.live(), "a field still going off after %d knots' worth of time" % (g.knots.size() + 1))
		for k in one.near:
			if k.cell == pair[0]:
				for key in one.lit:
					_expect((k.at as Vector3).distance_to(one.lit[key].at) >= T.reach * 0.5 or one.clock - (one.lit[key].t as float) > T.link + T.hot, "a knot left standing beside one that's arcing")
		most = maxi(most, went.size())
		total += went.size()
		alone += 1 if went.size() == 1 else 0
		one.free()
	_expect(most >= 4 and alone > 0 and alone < 40 and total > 90, "60 fields set off: %d knots in all, %d at most, %d with only the first" % [total, most, alone])

	# The ripples. Each knot that went off is one, where it was. Flown through, it carries the ship faster, and each one more does, up
	# to the most; then it wears off.
	_expect(s.ripples().size() == s.lit.size() and s.mult == 1.0 and s.level == 0, "ripples before any's flown through")
	var first: Vector3 = s.lit[[cell, 0]].at
	s.free()
	s = slip.new()   # with that one alone, to count by
	s.clock = 20.0
	s.lit[[cell, 0]] = {"at": first, "t": 10.0, "from": first, "used": false}
	s.back[cell] = 10.0 + T.again
	what = {}
	for i in 60:
		what.merge(s.step(1.0 / 60.0, first + Vector3(0.0, 0.0, T.ripple * 2.0)))
	_expect(not what.has("passed") and s.level == 0, "carried by a ripple two widths off")
	what = s.step(1.0 / 60.0, first + Vector3(T.ripple * 0.5, 0.0, 0.0))
	_expect(what.get("passed", 0) == 1 and s.level == 1 and s.lit[[cell, 0]].used and s.held > T.holds - 0.1, "flown through one: %s" % what)
	for i in 300:
		s.step(1.0 / 60.0, first)
	_expect(s.level == 1 and is_equal_approx(s.mult, 1.0 + T.gain), "a ripple isn't used twice: %d, and the ship's at %.2f of its speed" % [s.level, s.mult])
	for n in 6:
		s.lit[[cell, 100 + n]] = {"at": from, "t": s.clock - 5.0, "from": from, "used": false}
		s.step(1.0 / 60.0, from)
	_expect(s.level == T.most, "seven ripples flown through carry it as %d" % s.level)
	for i in 600:
		s.step(1.0 / 60.0, from + Vector3(0.0, 5000.0, 0.0))
	_expect(is_equal_approx(s.mult, 1.0 + T.gain * T.most), "at its fastest: %.2f" % s.mult)
	for i in int(T.holds) * 60:
		s.step(1.0 / 60.0, from + Vector3(0.0, 5000.0, 0.0))
	_expect(s.level == 0 and s.mult < 1.0 + T.gain * T.most, "still carried %.0f s after the last" % (T.holds + 10.0))
	for i in 600:
		s.step(1.0 / 60.0, from + Vector3(0.0, 5000.0, 0.0))
	_expect(s.mult == 1.0, "it never wears off: %.2f" % s.mult)
	# A ripple that nobody flies through goes, and in the end the field has its knots again.
	for i in int(T.again) + 5:
		s.step(1.0, from + Vector3(0.0, 5000.0, 0.0))
	s.step(0.0, from)
	_expect(s.lit.is_empty() and s.ripples().is_empty() and s.near.any(func(k): return k.cell == cell and k.i == 0), "a field that never has its knots again")
	s.calm()
	s.free()
	miss.free()
	_grazed()
	if _fails == 0:
		print("slip: ok %d fields in %d squares of space; set off at one knot, a field lights %.1f of them, %d at most" % [fields.size(), squares, float(total) / 60.0, most])
	quit(1 if _fails > 0 else 0)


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
