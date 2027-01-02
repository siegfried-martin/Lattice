# Checks how the player's weapons wear and are put right (MIL-40): the numbers, what a port asks, and that each way of working at the
# bench rewards doing it well. Run by `make check`:
#   godot --headless --path . --script res://tests/condition.gd
extends SceneTree

var _fails := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("condition: ", what)


func _initialize() -> void:
	await process_frame
	var hulls: GDScript = load("res://scripts/hulls.gd")
	var fittings: GDScript = load("res://scripts/fittings.gd")
	var condition: GDScript = load("res://scripts/condition.gd")
	var bench: GDScript = load("res://scripts/bench.gd")
	var T: Dictionary = condition.T
	# Every gun of every ship knows its mount, and that mount has a condition.
	var armed := 0
	for cls in hulls.COUNT:
		var h: Dictionary = hulls.of(cls)
		var has: Array = condition.weapons(h.loadout)
		for b in h.fixed + h.turned:
			_expect(b.mounts.size() == b.from.size() and b.mounts.all(func(m): return m in has and condition.kind_of(h.loadout, m) == "cannon"), "%s's guns and their mounts: %s" % [h.name, b.mounts])
		_expect((h.laser or h.turret_laser) == has.any(func(m): return condition.kind_of(h.loadout, m) == "laser") or h.turret_laser, "%s's lasers" % h.name)
		_expect(has.all(func(m): return not fittings.INSIDE.has(m)), "%s has a program that wears" % h.name)
		_expect(h.bench.is_empty(), "%s is built with a bench that's bought" % h.name)
		armed += 1 if not has.is_empty() else 0
	_expect(armed > 20, "only %d ships have a weapon that wears" % armed)

	var gunboat: Dictionary = hulls.of(hulls.GUNBOAT)
	var all: Array = condition.weapons(gunboat.loadout)
	var c: RefCounted = condition.new()
	c.take(gunboat.loadout, "")
	_expect(c.points.size() == all.size() and c.write() == "" and c.worst() == 0.0 and c.fee() == 0.0 and not c.changed, "a gunboat as new: %s" % c.points)
	var gun: String = all[0]
	for i in 500:
		c.fired(gun)
	_expect(is_equal_approx(c.of(gun), -500.0 * T.round) and c.mult(gun) < 1.0 and c.changed and c.of(all[-1]) == 0.0, "500 rounds leave it at %.2f" % c.of(gun))
	for i in 100000:
		c.fired(gun)
	_expect(c.of(gun) == -T.most and is_equal_approx(c.mult(gun), 0.9), "it can't go under the bottom: %.2f" % c.of(gun))
	# A port's fee is by the part's price, and it leaves alone what's better than new.
	var price: float = fittings.of(gunboat.loadout[gun].part).price
	_expect(is_equal_approx(c.fee(), maxf(T.fee_least, roundf(price * T.fee))), "the fee for one at the bottom: %.1f of a part at %.0f" % [c.fee(), price])
	_expect(c.set_to(all[-1], 7.0) and not c.set_to(all[-1], 3.0) and c.of(all[-1]) == 7.0 and is_equal_approx(c.mult(all[-1]), 1.07), "the bench's work, which is never for the worse")
	var text: String = c.write()
	var again: RefCounted = condition.new()
	again.take(gunboat.loadout, text)
	_expect(again.points == c.points and not again.changed, "written and read: '%s' gives %s" % [text, again.points])
	# Another part on a mount is as new, whatever was there.
	var other: Dictionary = gunboat.loadout.duplicate(true)
	var had: String = other[gun].part
	other[gun].part = fittings.choices(hulls.GUNBOAT, gun).filter(func(p): return p != had and condition.kind_of({gun: {"part": p}}, gun) != "")[0]
	again.take(other, text)
	_expect(again.of(gun) == 0.0 and again.of(all[-1]) == 7.0, "a new part on a worn mount: %.1f" % again.of(gun))
	c.serviced()
	_expect(c.of(gun) == 0.0 and c.of(all[-1]) == 7.0 and c.fee() == 0.0, "serviced: %s" % c.points)
	# Days wear everything, and what's above new twice as fast.
	c.aged(4.0)
	_expect(is_equal_approx(c.of(gun), -4.0 * T.day) and is_equal_approx(c.of(all[-1]), 7.0 - 4.0 * T.day * T.above), "four days: %.2f and %.2f" % [c.of(gun), c.of(all[-1])])
	_expect(is_equal_approx(c.mult_of("cannon"), 1.0 + c.of_kind("cannon").reduce(func(s, m): return s + c.of(m), 0.0) / c.of_kind("cannon").size() / 100.0), "a kind together")
	# A lent ship's weapons are as new, and stay so.
	c.on = false
	c.fired(gun)
	c.aged(10.0)
	_expect(c.mult(gun) == 1.0 and c.mult_of("cannon") == 1.0, "a lent ship wears")
	c.on = true
	_expect(is_equal_approx(c.of(gun), -4.0 * T.day), "a lent ship wore the player's own")

	# The bench. Marks run from nothing to full, and a bench leaves a weapon no better than its own best.
	_expect(bench.marks(0.0) == 1.0 and bench.marks(bench.T.full) == 1.0 and bench.marks(bench.T.none) == 0.0 and bench.marks(100.0) == 0.0, "marks")
	_expect(bench.left_at(1.0, 5.0) == 5.0 and bench.left_at(0.0, 5.0) == -T.most and bench.left_at(1.0, 10.0) == 10.0, "what marks leave")
	var rng := RandomNumberGenerator.new()
	var idle := 0.0
	var careful := 0.0
	var good := 0
	var n := 300
	for seed_ in n:
		for worn in [0.0, 1.0]:
			# Zeroing: left alone it's nowhere; someone who reads each group and turns the wheels by it gets it in.
			rng.seed = seed_ * 2 + int(worn)
			var z: RefCounted = bench.Zeroing.new(rng, worn)
			idle += bench.marks(z.miss())
			for k in z.GROUPS:
				var group: Array = z.fire()
				var mid: Vector2 = group.reduce(func(s, p): return s + p, Vector2.ZERO) / group.size()
				for axis in 2:
					z.turn(axis, -roundi(mid[axis]))
			_expect(z.fire().is_empty() and z.groups.size() == z.GROUPS, "more groups than there are")
			careful += bench.marks(z.miss())
			good += 1 if bench.left_at(bench.marks(z.miss()), bench.T.basic) > 0.0 else 0
	_expect(idle / (2 * n) < 0.1, "zeroing, left alone, scores %.2f" % (idle / (2 * n)))
	_expect(careful / (2 * n) > 0.75 and good > 2 * n * 0.8, "zeroing, done with care, scores %.2f, and %d of %d are left better than new" % [careful / (2 * n), good, 2 * n])
	var zeroed := careful / (2 * n)
	idle = 0.0
	careful = 0.0
	var late := 0.0
	for seed_ in n:
		# Tuning: left alone it's out; held on the pitch and the phase it's a ring; and set once and left, it's wandered off again.
		for how in 3:
			rng.seed = seed_
			var t: RefCounted = bench.Tuning.new(rng, 0.5)
			t.going = true
			for step in 60 * 12:
				if how == 1 or how == 2 and step < 60:
					t.knobs.x = t.want
					t.knobs.y = fposmod(0.5 - t.turned / TAU, 1.0)
				t.step(1.0 / 60.0)
			if how == 0:
				idle += bench.marks(t.miss())
			elif how == 1:
				careful += bench.marks(t.miss())
				_expect(absf(t.skew()) < 0.05, "held in tune, it's %.2f out of step" % t.skew())
			else:
				late += bench.marks(t.miss())
		var left: RefCounted = bench.Tuning.new(rng, 0.5)
		left.going = true
		for step in 60 * 31:
			left.step(1.0 / 60.0)
		_expect(not left.going and left.left == 0.0, "the time doesn't run out")
	_expect(idle / n < 0.25, "tuning, left alone, scores %.2f" % (idle / n))
	_expect(careful / n > 0.95, "tuning, held in tune, scores %.2f" % (careful / n))
	_expect(late / n < careful / n - 0.3, "tuning, set once and left, scores %.2f" % (late / n))
	if _fails == 0:
		print("condition: ok %d ships' weapons, zeroing %.2f with care, tuning %.2f held and %.2f left" % [armed, zeroed, careful / n, late / n])
	quit(1 if _fails > 0 else 0)
