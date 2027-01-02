class_name WayTour
## The tour of what's met under way in empty space (EVT-7, EVT-8) and of being called on the channel (DLG-5), for `make tour-way`:
## the speed over the pitch up the left of the frame; a few small rocks put ahead, near the ship's way; one shot to dust from the
## helm, and the scrap in it; a lot of portals opened ahead, from a way off and from near; the ship carried faster through one, and
## faster through more; the speed wearing off; and someone waiting on an answer, said over the view, until they have one. Its
## screenshots are way_*.png.

## tour: the DebugTour, for its ship and its camera.
static func run(tour: Node) -> void:
	var main: Node3D = tour.main
	var space: Node3D = main.space_world
	var slip: Slip = space.slip
	var loose: LooseRocks = space.loose
	var T: Dictionary = Slip.T
	var wrong := 0
	main.input_override = {"thrust": 0.0}
	# Out in the open, in a sector with nothing in it, in a ship with guns.
	var from := Vector3.ZERO
	var way := Vector3.FORWARD
	for c in Galaxy.sectors:
		if Galaxy.sectors[c].bodies.is_empty() and Slip.clear_at(Galaxy.sectors[c].center, 9000.0):
			from = Galaxy.sectors[c].center
			break
	tour._teleport(from, way, 0.0)
	await tour._wait(1.0)
	main.test_ship(Hulls.FIGHTER)
	space.ambient.clear()
	space.ambient._quiet = 1000.0
	space.events._wait = 1e9
	slip.clear()
	slip._wait = 1e9
	loose._ahead_t[Galaxy.player_id] = 1e9
	var top: float = main.flight.cls.max_speed
	tour._teleport(from, way, top)
	main.input_override = {"thrust": 1.0}
	await tour._wait(2.0)
	# The dash: the speed over the pitch, up the left of the frame, and nothing up the right.
	var lay: Dictionary = main.cockpit._frame.lay
	var speed: Rect2 = lay.get("speed", Rect2())
	var pitch: Rect2 = lay.get("pitch", Rect2())
	print("tour: in %s: the frame has the speed at %s and the pitch at %s; there's a visor or a trawl %s" % [Galaxy.sector_name(Galaxy.hex_of(from)), speed, pitch, lay.has("visor") or lay.has("trawl")])
	wrong += 0 if speed.size.y > 0.0 and pitch.size.y > 0.0 and speed.end.y < pitch.position.y and speed.end.x < Cockpit.SIDE and pitch.end.x < Cockpit.SIDE \
		and absf(speed.get_center().x - pitch.get_center().x) < 2.0 and not lay.has("visor") and not lay.has("trawl") else 1

	# Rocks ahead, as they'd be put there.
	var at: Vector3 = main._to_world(main.flight.pos)
	var lot: Array = loose.ahead(at, main.flight.velocity)
	var off: Array = lot.map(func(r): return roundi(Geometry3D.get_closest_point_to_segment(r.pos, at, at + way * 9000.0).distance_to(r.pos)))
	print("tour: %d rocks put ahead of a ship at %.0f m/s, %s m on and %s m off its way, of %s m" % [lot.size(), main.flight.velocity.length(),
		lot.map(func(r): return roundi(((r.pos as Vector3) - at).dot(way))), off, lot.map(func(r): return snappedf(r.r, 0.1))])
	wrong += 0 if not lot.is_empty() and lot.size() <= 3 else 1
	await tour._wait_until(func(): return ((lot[0].pos as Vector3) - main._to_world(main.flight.pos)).dot(way) < 650.0, 30.0)
	await tour._shot("way_01_rocks_ahead")
	# One shot from the helm: it goes to dust, and there's scrap in it.
	var rock: Dictionary = lot[0]
	var before: int = loose.list.size()
	tour._teleport((rock.pos as Vector3) - way * 160.0, way, 0.0)
	main.input_override = {"thrust": 0.0}
	await tour._wait(0.4)
	await tour._shot("way_02_a_rock")
	main.input_override = {"thrust": 0.0, "fire": true}
	var broke: bool = await tour._wait_until(func(): return not loose.list.has(rock), 8.0)
	main.input_override = {"thrust": 0.0}
	await tour._wait(0.3)
	print("tour: fired on a rock of %.1f m from 160 m: gone %s, with %d rocks where there were %d; told '%s'" % [rock.r, broke, loose.list.size(), before, main.msg])
	wrong += 0 if broke and loose.list.size() == before - 1 and "Scrap" in main.msg else 1
	await tour._shot("way_03_scrap")
	loose.list.duplicate().map(func(r): loose._remove(r))

	# Portals ahead, as they'd open.
	tour._teleport(from, way, top)
	main.input_override = {"thrust": 1.0}
	await tour._wait(1.0)
	at = main._to_world(main.flight.pos)
	var opened: int = slip.start(at, main.flight.velocity, 3)
	var ports: Array = slip.open.duplicate()
	print("tour: %d portals opened ahead of a ship at %.0f m/s: %s m on, %s m off its way" % [opened, main.flight.velocity.length(),
		ports.map(func(p): return roundi(((p.at as Vector3) - at).dot(way))),
		ports.map(func(p): return roundi(Geometry3D.get_closest_point_to_segment(p.at, at, at + way * 9000.0).distance_to(p.at)))])
	wrong += 0 if opened == 3 else 1
	await tour._wait(2.5)
	await tour._shot("way_04_portals_ahead")
	# Near the first: what one looks like.
	var first: Vector3 = ports[0].at
	tour._teleport(first - way * 330.0 + Vector3.RIGHT * 25.0, (first - (first - way * 330.0 + Vector3.RIGHT * 25.0)), 0.0)
	main.input_override = {"thrust": 0.0}
	await tour._wait(0.6)
	await tour._shot("way_05_a_portal")
	await tour._wait(0.9)
	await tour._shot("way_06_a_portal_later")
	# Through it, and through the others: faster each time.
	for i in ports.size():
		var p: Vector3 = ports[i].at
		tour._teleport(p - way * 200.0, way, top)
		main.input_override = {"thrust": 1.0}
		var through: bool = await tour._wait_until(func(): return slip.level == i + 1, 6.0)
		await tour._wait(2.5)
		print("tour: through portal %d %s: carried by %d, %d still open, at %.0f m/s of a top speed of %.0f" % [i + 1, through, slip.level, slip.open.size(), main.flight.forward_speed(), top])
		wrong += 0 if through and slip.open.size() == ports.size() - 1 - i and main.flight.forward_speed() > top * (1.0 + T.gain * (i + 0.5)) else 1
		if i == 0:
			await tour._shot("way_07_carried")
	await tour._shot("way_08_carried_by_three")
	# It wears off.
	slip.held = 1.0
	await tour._wait(8.0)
	print("tour: and after: carried by %d, at %.0f m/s" % [slip.level, main.flight.forward_speed()])
	wrong += 0 if slip.level == 0 and main.flight.forward_speed() < top * 1.05 else 1

	# Someone's waiting on an answer: it's said over the view, with what can be said back, until they have one.
	var got := [-2]
	main.board.hail("Maren Oss, of the Tidewater", Color(0.75, 0.9, 1.0), "Our drive's gone and we're drifting. Can you spare the fuel to get us to port?",
		["I'll bring it over.", "I've none to spare."], func(n: int): got[0] = n)
	await tour._wait(1.0)
	var ask: Dictionary = main.hud.ask
	print("tour: hailed: over the view '%s' from %s, to answer %s" % [ask.get("text", ""), ask.get("who", ""), ask.get("asks", [])])
	wrong += 0 if not ask.is_empty() and (ask.asks as Array).size() == 2 else 1
	await tour._shot("way_09_asked")
	await tour._press(KEY_1)
	await tour._wait(0.5)
	print("tour: 1 answers with %d, and it's gone %s" % [got[0], main.hud.ask.is_empty()])
	wrong += 0 if got[0] == 0 and main.hud.ask.is_empty() else 1
	await tour._shot("way_10_answered")
	print("tour: %d wrong in the checks" % wrong)
