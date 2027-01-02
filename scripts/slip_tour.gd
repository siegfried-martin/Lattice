class_name SlipTour
## The tour of slipstreams (EVT-8), for `make tour-slip`: the visor's button dark beside a planet and lit out in the open; the visor on,
## with the knots that are there just now and the one under the crosshair marked; the shot, and the visor off again a moment after
## it with the helm never left; the rips it opened ahead, out of the window; the ship carried faster through one, and faster through
## more; the wait for another shot; Esc, which keeps the shot; a miss, which doesn't; a hit with no empty space ahead, which keeps it too; the speed wearing off; and a better visor from
## the outfitter. Its screenshots are slip_*.png.

## tour: the DebugTour, for its ship and its camera.
static func run(tour: Node) -> void:
	var main: Node3D = tour.main
	var space: Node3D = main.space_world
	var slip: Slip = space.slip
	var T: Dictionary = Slip.T
	var wrong := 0
	Galaxy.sim.grant(100000.0)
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

	# Out in the open, in a sector with nothing in it, flying.
	var from := Vector3.ZERO
	for c in Galaxy.sectors:
		if Galaxy.sectors[c].bodies.is_empty() and Slip.clear_at(Galaxy.sectors[c].center, 6000.0):
			from = Galaxy.sectors[c].center
			break
	tour._teleport(from, Vector3.FORWARD, 0.0)
	main.input_override = {"thrust": 1.0}
	await tour._wait(2.0)
	space.ambient.clear()
	var top: float = main.flight.cls.max_speed
	print("tour: in %s the visor's button works %s; %d knots within sight, %d of them there just now" % [
		Galaxy.sector_name(Galaxy.hex_of(from)), main.cockpit._frame.names.visor[2], slip.near.size(), slip.near.filter(func(k): return k.show > 0.0).size()])
	wrong += 0 if main.cockpit._frame.names.visor[2] and slip.near.size() >= 8 else 1
	await tour._press(KEY_F2)
	await tour._wait(0.4)
	# The nearest knot ahead that gives the most: looked at, and waited for.
	var pick := {}
	for k in slip.near:
		var to: Vector3 = (k.at as Vector3) - main._to_world(main.flight.pos)
		if to.z < -1200.0 and (pick.is_empty() or k.gives > pick.gives or k.gives == pick.gives and to.length() < ((pick.at as Vector3) - main._to_world(main.flight.pos)).length()):
			pick = k
	var mine := func() -> Dictionary:
		for k in slip.near:
			if k.cell == pick.cell and k.i == pick.i:
				return k
		return {}
	_look_at(main, pick.at)
	await tour._wait_until(func(): return (mine.call().get("show", 0.0) as float) <= 0.0, 15.0)
	await tour._wait(0.1)
	_look_at(main, pick.at)
	await tour._wait(0.05)
	var gone: bool = (mine.call().get("show", 1.0) as float) <= 0.0
	await tour._shot("slip_02_not_there", true)
	await tour._wait_until(func(): return (mine.call().get("show", 0.0) as float) >= 1.0, 15.0)
	_look_at(main, pick.at)
	await tour._wait(0.05)
	print("tour: F2 puts the visor on %s: '%s'; the crosshair's up %s, the glass is tinted %s, still at the helm %s; a knot that gives %d, %.0f m off, was gone %s and is there %s" % [
		main.visor, main.hud.left_lines[0][0], main.hud.crosshair, main._visor_glass.visible, main.station == main.Station.PILOT, pick.gives,
		(pick.at as Vector3).distance_to(main._to_world(main.flight.pos)), gone, mine.call().get("show", 0.0)])
	wrong += 0 if main.visor and "VISOR" in main.hud.left_lines[0][0] and main.hud.crosshair and main._visor_glass.visible and main.station == main.Station.PILOT and gone and mine.call().get("show", 0.0) >= 1.0 else 1
	await tour._shot("slip_03_there", true)

	# The shot. It's there at once; the rips open ahead; and the visor's off again a moment later.
	var ship_at: Vector3 = main._to_world(main.flight.pos)
	var way: Vector3 = main.flight.velocity.normalized()
	main.visor_fire()
	var opened: int = slip.rips.size()
	await tour._wait(0.1)
	await tour._shot("slip_04_the_shot", true)
	await tour._wait(0.6)
	var ahead := true
	for r in slip.rips:
		var to: Vector3 = (r.at as Vector3) - ship_at
		ahead = ahead and to.dot(way) >= T.lead.x - 1.0 and (to - way * to.dot(way)).length() > T.rip
	print("tour: the shot hit %s and opened %d rips for a knot that gives %d, all ahead and none on the ship's line %s; the visor came off by itself %s, and the helm was never left %s" % [
		slip.shot.get("hit", false), opened, pick.gives, ahead, not main.visor, main.station == main.Station.PILOT])
	wrong += 0 if slip.shot.get("hit", false) and opened == pick.gives and ahead and not main.visor and main.station == main.Station.PILOT else 1
	await tour._wait(1.0)
	await tour._shot("slip_05_rips_ahead")
	await tour._press(KEY_F2)
	await tour._wait(0.3)
	print("tour: F2 again at once: the visor's on %s, its button works %s, and there are %.0f s to wait" % [main.visor, main.cockpit._frame.names.visor[2], slip.wait])
	wrong += 0 if not main.visor and not main.cockpit._frame.names.visor[2] and slip.wait > T.charge - 10.0 else 1

	# Through the rips, one after another: each carries the ship faster.
	var fastest := 0.0
	var passed := 0
	var first := true
	for r in slip.rips.duplicate():
		var at: Vector3 = r.at
		var to: Vector3 = (at - main._to_world(main.flight.pos)).normalized()
		tour._teleport(at - to * 420.0, to, main.flight.forward_speed())
		if first:
			first = false
			await tour._wait(0.3)
			await tour._shot("slip_06_one_close", true)
		var had: int = slip.level
		await tour._wait_until(func(): return slip.level > had or not slip.rips.has(r), 12.0)
		passed += 1 if slip.level > had else 0
		await tour._wait(1.5)
		fastest = maxf(fastest, main.flight.forward_speed())
		print("tour: through a rip: carried by %d, at %.2f of its speed, %.0f m/s of a top speed of %.0f; the speed reads '%s'" % [slip.level, slip.mult, main.flight.forward_speed(), top, main.hud.left_lines[2][0]])
	wrong += 0 if passed == opened and slip.level >= passed and fastest > top * 1.15 and slip.rips.is_empty() else 1
	await tour._shot("slip_07_carried")

	# Esc takes the visor off with the shot still to take.
	slip.wait = 0.0
	await tour._wait(0.3)
	await tour._press(KEY_F2)
	await tour._wait(0.3)
	var on: bool = main.visor
	await tour._press(KEY_ESCAPE)
	await tour._wait(0.3)
	print("tour: the visor on %s, and Esc takes it off %s with the shot kept %s" % [on, not main.visor, slip.loaded()])
	wrong += 0 if on and not main.visor and slip.loaded() else 1
	# A shot at nothing is a shot all the same: nothing opens, the visor comes off, and there's the wait.
	await tour._press(KEY_F2)
	await tour._wait(0.3)
	main.visor_pitch = deg_to_rad(75.0)
	await tour._wait(0.05)
	main.input_override = {"thrust": 1.0, "fire": true}   # with the button kept down: the visor stays till it's let go, and the guns keep quiet
	main.visor_fire()
	await tour._wait(0.8)
	var kept: bool = main.visor
	main.input_override = {"thrust": 1.0}
	await tour._wait(0.3)
	print("tour: with the button kept down the visor stays on %s, and let go it's off %s" % [kept, not main.visor])
	wrong += 0 if kept and not main.visor else 1
	print("tour: a shot at nothing: hit %s, %d rips, the visor's off %s, and %.0f s to wait" % [slip.shot.get("hit", true), slip.rips.size(), not main.visor, slip.wait])
	wrong += 0 if not slip.shot.get("hit", true) and slip.rips.is_empty() and not main.visor and slip.wait > T.charge - 2.0 else 1

	# Flying straight at a planet there's no empty space ahead for a rip: a hit opens none, the shot's kept, and the screen says why.
	slip.wait = 0.0
	var off := Vector3.BACK
	for i in 24:
		off = Vector3.BACK.rotated(Vector3.UP, TAU * i / 24.0)
		if Slip.clear_at((home.world as Vector3) + off * ((home.radius as float) + T.clear + 150.0), T.clear + 100.0):
			break
	tour._teleport((home.world as Vector3) + off * ((home.radius as float) + T.clear + 150.0), -off, 0.0)
	main.input_override = {"thrust": 0.0}
	await tour._wait(0.3)
	await tour._press(KEY_F2)
	await tour._wait(0.3)
	var worn: bool = main.visor
	var beside: Vector3 = off.cross(Vector3.UP)
	main.visor_yaw = atan2(-beside.x, -beside.z)
	main.visor_pitch = 0.0
	slip.near = [{"cell": Vector2i.ZERO, "i": 0, "at": main._to_world(main.ship.transform * main._visor_eye()) + beside * 900.0, "gives": 3, "show": 1.0}]
	main.visor_fire()
	await tour._wait(0.6)
	print("tour: a hit flying straight at %s, the visor on %s: %d rips, the shot kept %s, the visor still on %s: '%s'" % [home.name, worn, slip.rips.size(), slip.loaded(), main.visor, main.msg])
	wrong += 0 if worn and slip.rips.is_empty() and slip.loaded() and main.visor and main.msg != "" else 1
	await tour._shot("slip_09_no_room", true)
	await tour._press(KEY_ESCAPE)
	tour._teleport(from, Vector3.FORWARD, top)
	main.input_override = {"thrust": 1.0}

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

	# The outfitter: a better visor in the visor's place, which is never empty.
	var menu: Control = main.landing_menu
	var page: Outfitter = menu.outfitter
	menu.every_ship = true
	menu.show_tab(2)
	await tour._wait(0.3)
	menu._outfit(0)
	await tour._wait(0.4)
	page.pick("visor")
	await tour._wait(0.3)
	await tour._shot("slip_08_outfitter")
	page.put(Fittings.one("pathfinder visor"))
	var ask: float = page.cost()
	page.settle()
	await tour._wait(0.3)
	page.close()
	print("tour: a pathfinder visor for %.0f: '%s'; it opens %d more" % [ask, main.me.parts, main.flight.cls.visor.get("more", 0)])
	wrong += 0 if main.flight.cls.visor.get("more", 0) == 2 else 1
	print("tour: %d wrong in the checks" % wrong)


## The visor turned to a place in the world.
static func _look_at(main: Node3D, world: Vector3) -> void:
	var way: Vector3 = (world - main._to_world(main.ship.transform * main._visor_eye())).normalized()
	main.visor_yaw = atan2(-way.x, -way.z)
	main.visor_pitch = asin(clampf(way.y, -1.0, 1.0))
