class_name EventsTour
## The tour of what's found under way (EVT-1), for `make tour-events`: each kind begun ahead of the player, gone to and played through.
## A derelict, its scrap and its lockbox, let pass, asked about again and opened, and another that's bait; a trader with pirates on it
## who's saved and pays; a stranded ship given fuel; a trader flown with until it turns off, and another that's set upon on the way; and
## a message taken and landed. Its screenshots are event_*.png.

## tour: the DebugTour, for its ship and its camera.
static func run(tour: Node) -> void:
	var main: Node3D = tour.main
	var board: Board = main.board
	var space: Node3D = main.space_world
	var ambient: Ambient = space.ambient
	var combat: Combat = space.combat
	var events: Events = space.events
	main.input_override = {"thrust": 0.0}
	var mend := Timer.new()   # the tour's ship isn't to be lost, and stays where it's put
	mend.wait_time = 0.2
	mend.autostart = true
	mend.timeout.connect(func():
		main.hull = maxf(main.hull, main.flight.cls.hull * 0.8)
		main.flight.set_speed = 0.0
		main.flight.velocity = Vector3.ZERO)
	tour.add_child(mend)
	# Nobody's sector, with none of the simulation's own pirates about, facing the nearest planet that's somebody's: that's where it's bound.
	var at: Vector3 = Galaxy.sectors.values().filter(func(s): return s.bodies.is_empty() and not Galaxy.sim.travellers(Vector2(s.center.x, s.center.z) / Galaxy.WIDTH, 1.5, false).any(
		func(t): return t.pirate))[0].center + Vector3(0.0, 100.0, 0.0)
	var to: int = events._planet(at, Vector3.ZERO)
	var facing: Vector3 = ((Galaxy.bodies[to].world as Vector3) - at).normalized()
	tour._teleport(tour.space_clear(at), facing, 0.0)
	await tour._wait(1.5)
	ambient.clear()
	ambient._quiet = 1000.0
	events._wait = 1e9   # none of its own while the tour runs them
	events.rng.seed = 3
	await tour._wait(1.5)
	var here: Vector3 = main._to_world(main.flight.pos)
	print("tour: in an empty sector %s, clear of planets %s, bound for %s; the first of its own would be in %.0f s, every %.0f s here" % [events._empty(here), events._clear(here),
		Galaxy.bodies[main._for_events().bound].name if main._for_events().bound >= 0 else "nowhere", Events.T.first / Events.T.empty, Events.T.every / Events.T.empty])

	# Each kind, put as far off as it ever is and left alone: it's still there, off the sensors, and on the radar once the player has flown on.
	var wrong := 0
	for kind in Events.KINDS:
		tour._teleport(tour.space_clear(at), facing, 0.0)
		await tour._wait(0.3)
		var ok: bool = events.start(kind, main._to_world(main.flight.pos), 1.0)
		var key: String = events.now.get("key", "")
		var began: float = (events._group().ships[0].pos as Vector3).distance_to(main._to_world(main.flight.pos)) if ok else 0.0
		await tour._wait(1.5)
		var there: bool = ok and events.now.get("key", "-") == key and not events._group().is_empty()
		var seen: bool = main.contacts.any(func(c): return c.get("event", false))
		var shown := false
		if there:
			_go_to(tour, main, events._group(), 3400.0)
			await tour._wait(0.6)
			shown = main.contacts.any(func(c): return c.get("event", false)) and (main.hud.radar.blips as Array).any(func(b): return b.get("ring", false))
		wrong += 0 if ok and there and shown and (not seen or began < Combat.SENSOR_RANGE) else 1
		print("tour: %s%s at its farthest: begun %s, %.0f m off; a second and a half on it's still there %s, on sensors %s; flown towards, it's on the radar %s" % [
			"" if ok and there and shown else "WRONG: ", kind, ok, began, there, seen, shown])
		await _clear_away(tour, main)
	# Turned down, it's over, and the next can come.
	tour._teleport(tour.space_clear(at), facing, 0.0)
	for kind in ["convoy", "stranded", "message"]:
		var turned := await _begin(tour, main, kind, 900.0)
		await tour._wait_until(func(): return not board.asking().is_empty(), 6.0)
		await _answer(tour, board, KEY_2)
		await tour._wait(1.0)
		var over: bool = events.now.is_empty() and not turned.is_empty() and not turned.has("event") and not turned.ships[0].get("event", false)
		wrong += 0 if over else 1
		print("tour: %s%s turned down: it's over %s, and its ship is marked %s" % ["" if over else "WRONG: ", kind, events.now.is_empty(), turned.ships[0].get("event", false) if not turned.is_empty() else "?"])
		await _clear_away(tour, main)
		tour._teleport(tour.space_clear(at), facing, 0.0)
		await tour._wait(0.3)
	print("tour: %d wrong in the checks" % wrong)
	tour._teleport(tour.space_clear(at), facing, 0.0)
	await tour._wait(0.5)
	# A derelict: on the radar from a way off, scrap for reaching it, and a lockbox.
	var g := await _begin(tour, main, "derelict", 2600.0)
	await tour._shot("event_01_a_derelict_far_off")
	var wealth: float = Galaxy.sim.player().wealth
	events.now.trap = false
	_go_to(tour, main, g, 120.0)
	await tour._wait_until(func(): return not board.asking().is_empty(), 5.0)
	print("tour: at the derelict: '%s'; %s says '%s', to answer %s" % [main.msg, board.feed[-1].who, board.feed[-1].text, board.asking()])
	await tour._shot("event_02_its_lockbox")
	await tour._wait_until(func(): return board.asking().is_empty(), Board.T.reply_for + 3.0)
	print("tour: let pass: still to open %s, stage %s" % [events.now.get("box"), events.now.get("stage")])
	main.target_id = "c%d" % g.ships[0].id
	await tour._wait(0.3)
	print("tour: the HUD offers '%s'" % main._offers())
	await tour._press(KEY_L)
	await tour._wait_until(func(): return not board.asking().is_empty(), 5.0)
	print("tour: hailed: asked again %s" % [board.asking()])
	await tour._press(KEY_1)
	await tour._wait(1.0)
	print("tour: opened: credits %.0f to %.0f; '%s'; the event is over %s; hailed now: '%s'" % [wealth, Galaxy.sim.player().wealth, main.job_news, events.now.is_empty(), space.hails.why_not(g.ships[0])])
	await tour._shot("event_03_opened")
	await _clear_away(tour, main)
	# And one that's bait.
	g = await _begin(tour, main, "derelict", 120.0)
	events.now.trap = true
	await tour._wait_until(func(): return not board.asking().is_empty(), 5.0)
	wealth = Galaxy.sim.player().wealth
	await tour._press(KEY_1)
	await tour._wait(1.5)
	print("tour: bait: credits %.0f to %.0f; '%s'; %d bands after the player" % [wealth, Galaxy.sim.player().wealth, main.job_news, ambient.after_player().size()])
	await tour._shot("event_04_bait")
	await _clear_away(tour, main)

	# A trader with pirates on it, who'll pay.
	g = await _begin(tour, main, "distress", 3000.0)
	await tour._wait_until(func(): return not board.asking().is_empty(), 6.0)
	var foes: Dictionary = ambient._by_key(g.versus)
	print("tour: distress: stage %s, pirates on it %s; %s says '%s', to answer %s; promised %s" % [events.now.get("stage"), not foes.is_empty(), board.feed[-1].who, board.feed[-1].text, board.asking(), g.get("reward")])
	await tour._shot("event_05_a_call_for_help")
	await _answer(tour, board, KEY_1)
	wealth = Galaxy.sim.player().wealth
	if not foes.is_empty():
		_destroy(ambient, combat, foes)
	await tour._wait(2.5)
	print("tour: the pirates gone: credits %.0f to %.0f; '%s'; the event is over %s" % [wealth, Galaxy.sim.player().wealth, main.job_news, events.now.is_empty()])
	await _clear_away(tour, main)

	# A stranded ship.
	g = await _begin(tour, main, "stranded", 1500.0)
	await tour._wait_until(func(): return not board.asking().is_empty(), 6.0)
	print("tour: stranded: it's still %s, says of itself %s; %s says '%s', to answer %s" % [g.ships[0].speed < 1.0, ambient.about(g.ships[0]), board.feed[-1].who, board.feed[-1].text, board.asking()])
	await tour._shot("event_06_stranded")
	wealth = Galaxy.sim.player().wealth
	var fuel: float = main.fuel
	await _answer(tour, board, KEY_1)
	await tour._wait(3.0)
	print("tour: fuel given: the tank %.0f to %.0f of %.0f, credits %.0f to %.0f; '%s'; it's under way %s at %.0f m/s" % [fuel, main.fuel, main.flight.cls.fuel, wealth, Galaxy.sim.player().wealth,
		main.job_news, not g.waiting, g.ships[0].speed if not g.ships.is_empty() else 0.0])
	await _clear_away(tour, main)
	# With a dry tank there's nothing to give.
	main.fuel = 0.0
	g = await _begin(tour, main, "stranded", 1500.0)
	await tour._wait_until(func(): return not board.asking().is_empty(), 6.0)
	print("tour: stranded, and the player dry too: to answer %s" % [board.asking()])
	await _answer(tour, board, KEY_1)
	main.fuel = main.flight.cls.fuel
	await _clear_away(tour, main)

	# A trader who wants company: flown with until it turns off.
	for ambushed in [false, true]:
		g = await _begin(tour, main, "convoy", 900.0)
		await tour._wait_until(func(): return not board.asking().is_empty(), 6.0)
		print("tour: company: %s says '%s', to answer %s" % [board.feed[-1].who, board.feed[-1].text, board.asking()])
		if not ambushed:
			await tour._shot("event_07_fly_with_me")
		await _answer(tour, board, KEY_1)
		wealth = Galaxy.sim.player().wealth
		var fee: float = events.now.pay
		events.now.ambush = 0.5 if ambushed else -1.0
		# Most of the way is taken as flown: the tour hasn't a minute and a half for it.
		events.now.from = (g.ships[0].pos as Vector3) - (g.ships[0].dir as Vector3) * (Events.T.run * (0.5 if ambushed else 1.0) - 250.0)
		if ambushed:
			await tour._wait_until(func(): return g.versus != "", 8.0)
			foes = ambient._by_key(g.versus)
			print("tour: set upon on the way: %s, the fee %.0f to %.0f" % [not foes.is_empty(), fee, events.now.get("pay", 0.0)])
			await tour._shot("event_08_set_upon")
			if not foes.is_empty():
				_destroy(ambient, combat, foes)
			await tour._wait(2.0)
			if not events.now.is_empty():
				_go_to(tour, main, g, 600.0)
				events.now.from = (g.ships[0].pos as Vector3) - (g.ships[0].dir as Vector3) * (Events.T.run - 250.0)
		await tour._wait_until(func(): return events.now.is_empty(), 12.0)
		print("tour: they turn off: credits %.0f to %.0f; %s says '%s'; '%s'" % [wealth, Galaxy.sim.player().wealth, board.feed[-1].who, board.feed[-1].text, main.job_news])
		await _clear_away(tour, main)
	# And one that's left behind.
	g = await _begin(tour, main, "convoy", 900.0)
	await tour._wait_until(func(): return not board.asking().is_empty(), 6.0)
	await _answer(tour, board, KEY_1)
	events.now.alone = Events.T.alone - 1.0
	_go_to(tour, main, g, Events.T.keep + 800.0)
	await tour._wait(2.5)
	print("tour: left behind: '%s'; the event is over %s" % [main.job_news, events.now.is_empty()])
	await _clear_away(tour, main)

	# A message for the port the player's making for.
	tour._teleport(tour.space_clear(at), facing, 0.0)
	await tour._wait(0.5)
	g = await _begin(tour, main, "message", 1500.0)
	if g.is_empty():
		return
	await tour._wait_until(func(): return not board.asking().is_empty(), 6.0)
	print("tour: a message: %s says '%s', to answer %s" % [board.feed[-1].who, board.feed[-1].text, board.asking()])
	await tour._shot("event_09_a_message")
	await _answer(tour, board, KEY_1)
	await tour._wait(0.5)
	print("tour: taken: %s; '%s'" % [events.carrying, main.job_news])
	var kept: Dictionary = JSON.parse_string(JSON.stringify(events.kept()))
	events.restore(kept)
	print("tour: kept and put back: %s" % [events.carrying])
	# One of its own, as it comes.
	await _clear_away(tour, main)
	events._wait = 0.5
	await tour._wait_until(func(): return not events.now.is_empty(), 15.0)
	var own: Dictionary = events._group()
	print("tour: one of its own: %s, %s, %.0f m off, on sensors %s" % [events.now.get("kind", "none"), own.get("name", ""), (own.ships[0].pos as Vector3).distance_to(main._to_world(main.flight.pos)) if not own.is_empty() else 0.0,
		main.contacts.any(func(c): return c.get("event", false))])
	events._wait = 1e9
	# Landed where the message was for.
	wealth = Galaxy.sim.player().wealth
	tour._land_at(to)
	await tour._wait(1.0)
	print("tour: landed at %s: credits %.0f to %.0f, still carrying %s; '%s'" % [Galaxy.bodies[to].name, wealth, Galaxy.sim.player().wealth, events.carrying, main.job_news])
	await tour._shot("event_10_the_message_in")


## Begins one, and puts the player this far from it. Back: its group.
static func _begin(tour: Node, main: Node3D, kind: String, far: float) -> Dictionary:
	var events: Events = main.space_world.events
	var ok: bool = events.start(kind, main._to_world(main.flight.pos))
	var g: Dictionary = events._group()
	if not ok or g.is_empty():
		print("tour: no %s could begin here" % kind)
		return {}
	var lead: Dictionary = g.ships[0]
	var from: float = (lead.pos as Vector3).distance_to(main._to_world(main.flight.pos))
	_go_to(tour, main, g, far)
	await tour._wait(0.6)
	var c: Array = main.contacts.filter(func(x): return is_same(x.ship, lead))
	print("tour: a %s: %s, begun %.0f m off and now %.0f; a contact %s, marked %s, its lines %s" % [kind, g.name, from, (lead.pos as Vector3).distance_to(main._to_world(main.flight.pos)),
		not c.is_empty(), c[0].event if not c.is_empty() else false, main.space_world.ambient.about(lead)])
	return g


## Puts the player this far from a group's first ship, looking at it.
static func _go_to(tour: Node, main: Node3D, g: Dictionary, far: float) -> void:
	var lead: Dictionary = g.ships[0]
	var from: Vector3 = main._to_world(main.flight.pos)
	var way: Vector3 = ((lead.pos as Vector3) - from).normalized()
	main.flight.place((lead.pos as Vector3) - way * far - main.space_world.center, way, 0.0)


## A band's ships are gone, as if they'd been shot.
static func _destroy(ambient: Ambient, combat: Combat, g: Dictionary) -> void:
	for s in (g.ships as Array).duplicate():
		combat.remove_ship(s)
		ambient.lost(s, {"player": true})   # by the player, as Combat would tell it


## Everyone's gone, and nothing's under way.
static func _clear_away(tour: Node, main: Node3D) -> void:
	main.board.unhail()
	main.board.end_hail()
	main.space_world.events.drop()
	main.space_world.events._wait = 1e9
	main.space_world.ambient.clear()
	main.space_world.ambient._quiet = 1000.0
	await tour._wait(1.3)


## Answers whoever's calling, and waits for what they say to it.
static func _answer(tour: Node, board: Board, key: int) -> void:
	if board.asking().is_empty():
		print("tour: nothing to answer")
		return
	var n: int = board.feed.size()
	await tour._press(key)
	await tour._wait_until(func(): return board.feed.size() >= n + 2 or not board.talking(), 10.0)
	await tour._wait(0.4)
	print("tour: answered '%s'; %s says '%s'" % [board.feed[n].text if board.feed.size() > n else "?", board.feed[-1].who, board.feed[-1].text])
