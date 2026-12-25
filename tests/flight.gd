# Checks how ships fly and how the reticle moves (docs/WORLD_AND_TRAVEL.md). Run by `make check`:
#   godot --headless --path . --script res://tests/flight.gd
extends SceneTree

const DT := 1.0 / 60.0

var _fails := 0
var _flight: GDScript
var _hulls: GDScript


func _initialize() -> void:
	await process_frame   # the autoloads, which these scripts use, aren't there before
	_flight = load("res://scripts/space_flight.gd")
	_hulls = load("res://scripts/hulls.gd")
	for cls in 4:
		for tier in [1, 2, 3]:
			_check(_hulls.of(cls, tier))
	_distance()
	if _fails == 0:
		print("flight: ok, 12 hulls")
	quit(1 if _fails > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("flight: ", what)


func _ship(hull: Dictionary, speed: float) -> RefCounted:
	var f: RefCounted = _flight.new()
	f.cls = hull
	f.place(Vector3.ZERO, Vector3.FORWARD, speed)
	return f


func _run(f: RefCounted, seconds: float, thrust: float) -> void:
	for i in roundi(seconds / DT):
		f.update(DT, thrust)


func _check(hull: Dictionary) -> void:
	var top: float = hull.max_speed
	var share: float = hull.accel / top
	_expect(share > 0.18 and share < 0.46, "%s gains %.0f%% of its top speed a second" % [hull.name, share * 100.0])

	# Slowing stops at a standstill while the key is held, and goes astern on the next press.
	var f := _ship(hull, top)
	_run(f, 20.0, -1.0)
	_expect(is_zero_approx(f.forward_speed()), "%s didn't stop at a standstill: %.1f m/s" % [hull.name, f.forward_speed()])
	f.update(DT, 0.0)
	_run(f, 5.0, -1.0)
	_expect(is_equal_approx(f.forward_speed(), hull.reverse), "%s didn't go astern on the second press: %.1f m/s" % [hull.name, f.forward_speed()])
	# Speeding up goes straight through it.
	_run(f, 1.5, 1.0)
	_expect(f.forward_speed() > 0.0, "%s stuck going from astern to ahead" % hull.name)

	# A turn costs some speed while it lasts, and it all comes back without touching the throttle.
	f = _ship(hull, top)
	var least := top
	for i in 180:
		f.want_yaw = f.yaw + 0.6
		f.update(DT, 0.0)
		least = minf(least, f.forward_speed())
	_expect(least < top * 0.8 and least > top * 0.7, "%s fell to %.0f%% in a hard turn" % [hull.name, least / top * 100.0])
	f.aim_at(f.yaw, f.pitch)
	_run(f, 2.0, 0.0)
	_expect(is_equal_approx(f.forward_speed(), top), "%s only came back to %.0f%% after a turn" % [hull.name, f.forward_speed() / top * 100.0])

	# The reticle slows down as it arrives, and never passes its limits however hard the mouse is thrown.
	f = _ship(hull, 0.0)
	f.aim(Vector2(-200.0, 0.0))
	var last := 0.0
	var step := INF
	for i in 12:
		f.update(DT, 0.0)
		_expect(f.aim_yaw - last < step, "%s: the reticle sped up on its way" % hull.name)
		step = f.aim_yaw - last
		last = f.aim_yaw
	for way in [Vector2(-9000.0, -9000.0), Vector2(9000.0, 9000.0), Vector2(-60.0, 40.0)]:
		for i in 60:
			f.aim(way)
			f.update(DT, 0.0)
			_expect(absf(wrapf(f.aim_yaw - f.yaw, -PI, PI)) <= _flight.AIM_LEAD_YAW + 0.02 and absf(f.aim_pitch) <= _flight.MAX_PITCH + 0.001,
				"%s: the reticle is out of reach" % hull.name)


## Coming up on a neighbouring sector, how far off its planets look: never a sudden change.
func _distance() -> void:
	var space: GDScript = load("res://scripts/space_world.gd")
	var last := INF
	var most := 0.0
	for i in range(1600, 0, -1):
		var excess := i * 10.0
		var looks: float = (excess + 4000.0) * space.stretch(excess)
		_expect(looks < last, "a planet moves away as the ship nears it, %.0f m out" % excess)
		if last < INF:
			most = maxf(most, (last - looks) / looks / 10.0 / (1.0 / (excess + 4000.0)))
		last = looks
	# 1 is how fast something grows with no stretching at all.
	_expect(most < 2.5, "a neighbour's planet grows %.1f times as fast as it should" % most)
	print("flight: a neighbour's planet grows at most %.1f times as fast as with no stretching" % most)
