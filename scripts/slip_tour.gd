class_name SlipTour
## The tour of slipstreams (EVT-8), for `make tour-slip`: the visor's button dark beside a planet and lit out in the open; the visor on,
## with a field of knots ahead and what the one under the reticle would arc to; the shot, the field going off, and the visor coming off
## by itself with the helm never left; the ripples out of the window; the ship carried faster through one, and faster through more;
## the wait for another shot; Esc, which keeps the shot; and the speed wearing off. Its screenshots are slip_*.png.

## tour: the DebugTour, for its ship and its camera.
static func run(tour: Node) -> void:
	var main: Node3D = tour.main
	var space: Node3D = main.space_world
	var slip: Slip = space.slip
	var T: Dictionary = Slip.T
	var wrong := 0
	main.input_override = {"thrust": 0.0}
	# Beside a planet there's no visor to put on.
	var home: Dictionary = Galaxy.bodies[Galaxy.home]
	tour._teleport((home.world as Vector3) + Vector3((home.radius as float) + 500.0, 0.0, 0.0), Vector3.RIGHT, 0.0)
	await tour._wait(1.0)
	space.ambient.clear()
	space.ambient._quiet = 1000.0
	space.events._wait = 1e9
	await tour._press(KEY_F2)
	await tour._wait(0.3)
	print("tour: 500 m over %s the visor's button works %s, and F2 puts it on %s" % [home.name, main.cockpit._frame.names.visor[2], main.visor])
	wrong += 0 if not main.cockpit._frame.names.visor[2] and not main.visor else 1
	await tour._shot("slip_01_by_a_planet")

	# A field with plenty of knots, from 2.4 km off, flying at it.
	var best := {}
	var where := Vector2i.ZERO
	for c in Galaxy.sectors:
		if not Galaxy.sectors[c].bodies.is_empty():
			continue
		var mid: Vector3 = Galaxy.sectors[c].center
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var f := Slip.field(Slip.cell_of(mid) + Vector2i(dx, dz))
				if not f.is_empty() and (best.is_empty() or f.knots.size() > best.knots.size()):
					best = f
					where = Slip.cell_of(mid) + Vector2i(dx, dz)
	var from: Vector3 = (best.at as Vector3) + Vector3(0.0, 0.0, 2400.0)
	tour._teleport(from, Vector3.FORWARD, 0.0)
	main.input_override = {"thrust": 1.0}
	await tour._wait(2.0)
	space.ambient.clear()
	print("tour: a field of %d knots in %s, 2.4 km ahead; the visor's button works %s; %d knots within sight" % [
		best.knots.size(), Galaxy.sector_name(Galaxy.hex_of(best.at)), main.cockpit._frame.names.visor[2], slip.near.size()])
	wrong += 0 if main.cockpit._frame.names.visor[2] and slip.near.size() >= best.knots.size() else 1
	await tour._press(KEY_F2)
	await tour._wait(0.4)
	# The knot with the most others within its reach just now, under the reticle.
	var mine: Array = slip.near.filter(func(k): return k.cell == where)
	var pick: Dictionary = mine[0]
	var most := -1
	for k in mine:
		var n: int = mine.filter(func(o): return (o.at as Vector3).distance_to(k.at) < T.reach).size()
		if n > most:
			most = n
			pick = k
	_look_at(main, Slip.knot_at(best, pick.i, slip.clock))
	await tour._wait(0.5)
	_look_at(main, Slip.knot_at(best, pick.i, slip.clock))
	await tour._wait(0.05)
	print("tour: F2 puts the visor on %s: '%s'; the crosshair's up %s, the glass is tinted %s, still at the helm %s; the knot under it has %d others in reach" % [
		main.visor, main.hud.left_lines[0][0], main.hud.crosshair, main._visor_glass.visible, main.station == main.Station.PILOT, most - 1])
	wrong += 0 if main.visor and "VISOR" in main.hud.left_lines[0][0] and main.hud.crosshair and main._visor_glass.visible and main.station == main.Station.PILOT else 1
	await tour._shot("slip_02_visor")

	# The shot: led by as far as the knot goes while the bolt's on its way.
	var eye: Vector3 = main._to_world(main.ship.transform * main._visor_eye())
	_look_at(main, Slip.knot_at(best, pick.i, slip.clock + eye.distance_to(pick.at) / T.bolt))
	await tour._wait(0.05)
	main.visor_fire()
	var shot := not slip.bolt.is_empty()
	await tour._wait_until(func(): return slip.bolt.is_empty(), 4.0)
	print("tour: the shot's away %s, and hit %s; no second one %s" % [shot, slip.lit.has([where, pick.i]), not slip.loaded()])
	wrong += 0 if shot and slip.lit.has([where, pick.i]) and not slip.loaded() else 1
	await tour._wait(0.9)
	await tour._shot("slip_03_going_off", true)
	await tour._wait_until(func(): return not main.visor, 30.0)
	var went: int = slip.lit.size()
	print("tour: the field went off: %d of its %d knots; the visor came off by itself %s, and the helm was never left %s; %d ripples" % [
		went, best.knots.size(), not main.visor, main.station == main.Station.PILOT, slip.ripples().size()])
	wrong += 0 if went >= 1 and not main.visor and main.station == main.Station.PILOT and slip.ripples().size() == went else 1
	await tour._wait(1.0)
	await tour._shot("slip_04_ripples")
	await tour._press(KEY_F2)
	await tour._wait(0.3)
	print("tour: F2 again at once: the visor's on %s, its button works %s, and there are %.0f s to wait" % [main.visor, main.cockpit._frame.names.visor[2], slip.wait])
	wrong += 0 if not main.visor and not main.cockpit._frame.names.visor[2] and slip.wait > T.charge - 40.0 else 1

	# Through the ripples, one after another: each carries the ship faster.
	var top: float = main.flight.cls.max_speed
	var fastest := 0.0
	var passed := 0
	for r in slip.ripples().slice(0, 4):
		var at: Vector3 = r.at
		var way: Vector3 = (at - main._to_world(main.flight.pos)).normalized()
		tour._teleport(at - way * 500.0, way, main.flight.forward_speed())
		var had: int = slip.level
		await tour._wait_until(func(): return slip.level > had or r.used, 12.0)
		passed += 1 if slip.level > had else 0
		if passed == 1:
			await tour._wait(0.15)
			await tour._shot("slip_05_through_one", true)
		await tour._wait(1.5)
		fastest = maxf(fastest, main.flight.forward_speed())
		print("tour: through a ripple: carried by %d, at %.2f of its speed, %.0f m/s of a top speed of %.0f; the speed reads '%s'" % [slip.level, slip.mult, main.flight.forward_speed(), top, main.hud.left_lines[2][0]])
	wrong += 0 if passed >= 1 and slip.level >= passed and fastest > top * 1.15 else 1
	await tour._shot("slip_06_carried")

	# Esc takes the visor off with the shot still to take.
	slip.wait = 0.0
	tour._teleport(from, Vector3.FORWARD, main.flight.forward_speed())
	await tour._wait(0.5)
	await tour._press(KEY_F2)
	await tour._wait(0.3)
	var on: bool = main.visor
	await tour._press(KEY_ESCAPE)
	await tour._wait(0.3)
	print("tour: the visor on %s, and Esc takes it off %s with the shot kept %s" % [on, not main.visor, slip.loaded()])
	wrong += 0 if on and not main.visor and slip.loaded() else 1

	# It wears off.
	slip.held = 1.0
	await tour._wait(1.5 + (slip.mult - 1.0) / T.eases)
	await tour._wait(2.0)
	print("tour: after the last of it: carried by %d, at %.2f of its speed, %.0f m/s" % [slip.level, slip.mult, main.flight.forward_speed()])
	wrong += 0 if slip.level == 0 and slip.mult == 1.0 and main.flight.forward_speed() < top * 1.02 else 1
	# And landing ends it.
	slip.level = 2
	slip.held = 20.0
	slip.mult = 1.6
	main.input_override = {"thrust": 0.0}
	tour._land_at(Galaxy.home)
	await tour._wait(0.8)
	print("tour: landed: carried by %d, at %.2f" % [slip.level, slip.mult])
	wrong += 0 if slip.level == 0 and slip.mult == 1.0 else 1
	print("tour: %d wrong in the checks" % wrong)


## The visor turned to a place in the world.
static func _look_at(main: Node3D, world: Vector3) -> void:
	var way: Vector3 = (world - main._to_world(main.ship.transform * main._visor_eye())).normalized()
	main.visor_yaw = atan2(-way.x, -way.z)
	main.visor_pitch = asin(clampf(way.y, -1.0, 1.0))
