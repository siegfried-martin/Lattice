class_name HailTour
## The tour of hailing (DLG-8), for `make tour-hail`: a trader hailed in peace and asked where it's bound; pirates on the player, and the
## same trader asked for help, who can only call it in; a patrol asked, which comes; pirates asked their price and paid; a ship with a
## drive asked for Lattice fuel; and one of the simulation's own, armed and on nobody's business but theirs, paid to fight. Its
## screenshots are hail_*.png.

## tour: the DebugTour, for its ship and its camera.
static func run(tour: Node) -> void:
	var main: Node3D = tour.main
	var board: Board = main.board
	var space: Node3D = main.space_world
	var ambient: Ambient = space.ambient
	var combat: Combat = space.combat
	main.input_override = {"thrust": 0.0}
	# The tour's ship isn't to be lost while it talks: it's put right every frame, and the tour's pirates have no missiles, so that
	# nothing takes a whole hull off it at once. (Mended five times a second, it was lost in the patrol's fight most times.)
	tour.get_tree().process_frame.connect(func():
		main.hull = main.flight.cls.hull
		main.flight.set_speed = 0.0   # and stays where it's put, whatever knocks it
		main.flight.velocity = Vector3.ZERO)
	if "--hired" in OS.get_cmdline_user_args():   # only the last part: TOUR_ARGS=--hired
		await _hired(tour, main)
		return
	# Nobody's sector, with none of the simulation's own pirates about: they'd join in.
	var at: Vector3 = Galaxy.sectors.values().filter(func(s): return s.bodies.is_empty() and not Galaxy.sim.travellers(Vector2(s.center.x, s.center.z) / Galaxy.WIDTH, 1.5, false).any(
		func(t): return t.pirate))[0].center
	tour._teleport(tour.space_clear(at + Vector3(0.0, 100.0, 0.0)), Vector3.RIGHT, 0.0)
	await tour._wait(1.5)
	ambient.clear()
	ambient._quiet = 1000.0
	await tour._wait(1.2)
	var here: Vector3 = main._to_world(main.flight.pos)
	var lawful: Array = range(Galaxy.bodies.size()).filter(func(i): return Galaxy.bodies[i].kind == "planet" and Galaxy.owners[i] >= 0)
	var faction: int = Galaxy.owners[lawful[0]]

	# A trader, in peace.
	var trader := _group(ambient, "trader", faction, "%s trader" % Galaxy.bodies[lawful[0]].name, [Hulls.of(Hulls.HAULER)], here + Vector3(500.0, 10.0, -260.0))
	trader.home = lawful[0]
	trader.dest = lawful[1]
	trader.to = Galaxy.bodies[lawful[1]].name
	trader.good = "ore"
	await tour._wait(0.5)
	print("tour: nothing targeted: '%s'" % await _key(tour, main, KEY_L))
	await _hail(tour, main, trader, "a trader in peace")
	await tour._shot("hail_01_a_trader")
	await _answer(tour, board, KEY_2)
	await tour._shot("hail_02_where_bound")
	print("tour: the map has marked %s" % [board.pins.map(func(p): return Galaxy.bodies[p.planet].name)])

	# Pirates, and the trader again: it has nothing to fight with.
	var foes := _pirates(ambient, combat, here, 2)
	ambient._turn(foes, "fight")
	await tour._wait(0.6)
	await _hail(tour, main, trader, "the trader, with pirates on the player")
	await _answer(tour, board, KEY_3)
	await tour._shot("hail_03_called_in")
	print("tour: called in: the pirates are wanted %s, answered in %.0f s of %.0f heard" % [foes.wanted, foes.answer, foes.heard])

	# A patrol, which comes.
	var patrol := _group(ambient, "patrol", faction, "%s patrol" % Galaxy.faction_s(faction), [Hulls.of(Hulls.GUNBOAT), Hulls.of(Hulls.FIGHTER)], here + Vector3(-500.0, 30.0, 420.0))
	await tour._wait(0.5)
	await _hail(tour, main, patrol, "a patrol, with pirates on the player")
	await _answer(tour, board, KEY_3)
	print("tour: the patrol is against %s (the pirates are %s), %s, its ships %s; the pirates also fight %s" % [patrol.versus, foes.key, patrol.mode,
		patrol.ships.map(func(s): return s.ai.mode), foes.also])
	var had: int = foes.ships.size()
	await tour._wait(6.0)
	await tour._shot("hail_04_the_patrol_comes")
	await tour._wait_until(func(): return foes.ships.is_empty() or patrol.ships.is_empty(), 50.0)
	print("tour: after the fight: %d of %d pirates left, %d of the patrol's 2, which is now %s" % [foes.ships.size(), had, patrol.ships.size(), patrol.mode])
	for g in [foes, patrol]:
		for s in (g.ships as Array).duplicate():
			combat.remove_ship(s)
	await tour._wait(1.0)

	# Pirates who are only passing, asked their price.
	var band := _pirates(ambient, combat, here, 2)
	await tour._wait(0.6)
	var wealth: float = Galaxy.sim.player().wealth
	await _hail(tour, main, band, "pirates who are passing")
	await _answer(tour, board, KEY_3)
	await tour._shot("hail_05_their_price")
	await _answer(tour, board, KEY_1)
	await tour._shot("hail_06_paid")
	print("tour: paid the pirates: credits %.0f to %.0f, spared %s for %s days, they're hostile %s; '%s'" % [wealth, Galaxy.sim.player().wealth, ambient.area.get("spared"),
		ambient.area.get("paid"), band.hostile, main.msg])
	await _hail(tour, main, band, "the pirates again, paid")
	await _answer(tour, board, KEY_3)
	for s in (band.ships as Array).duplicate():
		combat.remove_ship(s)

	# Out of Lattice fuel: a ship with a drive sells some.
	var tanker := _group(ambient, "trader", faction, "%s courier" % Galaxy.bodies[lawful[1]].name, [Hulls.of(Hulls.LATTICE_SHUTTLE)], here + Vector3(300.0, 20.0, 300.0))
	tanker.home = lawful[1]
	tanker.dest = lawful[0]
	main.fuel = 0.0
	wealth = Galaxy.sim.player().wealth
	await tour._wait(0.5)
	await _hail(tour, main, tanker, "a courier, with the tank dry")
	await _answer(tour, board, KEY_3)
	await tour._shot("hail_07_fuel_offered")
	await _answer(tour, board, KEY_1)
	print("tour: bought fuel: the tank has %.1f of %.1f, credits %.0f to %.0f; '%s'" % [main.fuel, main.flight.cls.fuel, wealth, Galaxy.sim.player().wealth, main.msg])
	await tour._shot("hail_08_fuel_aboard")
	# And it's a ship's card in the chat that has the button.
	await _hail(tour, main, trader, "the trader, for the keys line")
	print("tour: the HUD offers '%s'" % main._offers())
	board.end_hail()
	ambient.clear()
	ambient._quiet = 1000.0
	await _hired(tour, main)


## One of the simulation's own, who'd fight for money: found where it is, with pirates set on the player beside it.
static func _hired(tour: Node, main: Node3D) -> void:
	var board: Board = main.board
	var space: Node3D = main.space_world
	var ambient: Ambient = space.ambient
	var combat: Combat = space.combat
	var fleets: Fleets = space.fleets
	var tried := 0
	for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, false):
		if t.pirate or t.army >= 0 or t.battle >= 0 or not (t.ships as Array).any(func(s): return not Hulls.trades(s["class"]) and Hulls.of(s["class"]).combat > 0.0):
			continue
		if tried >= 6:
			break
		tried += 1
		tour._teleport(tour.space_clear(Vector3(t.position.x, 0.0, t.position.y) * Galaxy.WIDTH + Vector3(0.0, 150.0, 400.0)), Vector3.RIGHT, 0.0)
		await tour._wait(1.5)
		ambient.clear()
		ambient._quiet = 1000.0
		await tour._wait(1.5)   # what the place is like is looked up again
		var found: Array = fleets.fleets.values().filter(func(x): return x.leader == t.leader and x.recs.any(func(r): return not r.ship.is_empty()))
		var f: Dictionary = {} if found.is_empty() else found[0]
		if f.is_empty() or f.taken:
			var theirs: Array = fleets.fleets.values().filter(func(x): return x.leader == t.leader)
			print("tour: %s isn't on sensors, or is busy: %d fleets here, theirs %s" % [t.name, fleets.fleets.size(),
				theirs.map(func(x): return [x.recs.size(), x.recs.filter(func(r): return not r.ship.is_empty()).size(), x.taken, x.stage, x.info.get("docked", "?")])])
			continue
		var ship: Dictionary = f.recs.filter(func(r): return not r.ship.is_empty())[0].ship
		var about: Dictionary = fleets.hailed(ship)
		if about.is_empty() or about.duty or not about.armed or space.docks.has(ship):
			print("tour: %s wouldn't be hired: %s" % [t.name, about])
			continue
		var here: Vector3 = main._to_world(main.flight.pos)
		var foes := _pirates(ambient, combat, here, 2)
		if foes.is_empty():
			print("tour: no pirates would come near %s" % t.name)
			continue
		ambient._turn(foes, "fight")
		await tour._wait(0.8)
		var id: int = ship.rec.owner
		print("tour: %s (%s), %s, worth %.0f; can be hailed from the chat %s" % [t.name, fleets.role(Galaxy.sim.character(id)), Galaxy.sim.character(id).activity, about.worth, main.can_hail(id)])
		# From their card in the chat.
		await tour._press(KEY_Y)
		await tour._wait(0.5)
		main.comms._log.meta_clicked.emit("ship:%d" % id)
		await tour._wait(0.4)
		print("tour: their card has the button %s" % main.comms._hail.visible)
		await tour._shot("hail_09_the_card")
		if main.comms._hail.visible:
			await tour._click(main.comms._hail)
		else:
			main.hail_by_name(id)
		await tour._wait_until(func(): return not board.asking().is_empty(), 8.0)
		print("tour: hailed from the card: %s says '%s', to answer %s; the target is %s" % [board.feed[-1].who, board.feed[-1].text, board.asking(), main.target().get("name", "nobody")])
		await tour._press(KEY_Y)
		await tour._wait(0.4)
		var wealth: float = Galaxy.sim.player().wealth
		var theirs: float = Galaxy.sim.character(id).wealth
		await _answer(tour, board, KEY_3)
		await tour._shot("hail_10_a_price_to_fight")
		await _answer(tour, board, KEY_1)
		print("tour: hired: credits %.0f to %.0f, theirs %.0f to %.0f; taken %s, helping '%s', a friend %s, their ships %s against '%s'; the pirates against '%s'; '%s'" % [
			wealth, Galaxy.sim.player().wealth, theirs, Galaxy.sim.character(id).wealth, f.taken, f.get("helping", ""), fleets.is_friend(ship),
			f.recs.filter(func(r): return not r.ship.is_empty()).map(func(r): return r.ship.ai.mode), ship.side.against, foes.ships[0].side.against if not foes.ships.is_empty() else "", main.msg])
		if not f.has("helping"):
			for s in (foes.ships as Array).duplicate():
				combat.remove_ship(s)
			continue
		await tour._wait(6.0)
		await tour._shot("hail_11_hired_guns")
		var had: int = foes.ships.size()
		await tour._wait_until(func(): return foes.ships.is_empty() or not f.has("helping"), 50.0)
		print("tour: after the fight: %d of %d pirates left; still helping %s" % [foes.ships.size(), had, f.has("helping")])
		for s in (foes.ships as Array).duplicate():
			combat.remove_ship(s)
		ambient.clear()
		await tour._wait(2.5)
		print("tour: with the pirates gone: taken %s, helping %s, hostile %s, their ships %s; '%s'" % [f.taken, f.has("helping"), f.hostile,
			f.recs.filter(func(r): return not r.ship.is_empty()).map(func(r): return [r.ship.ai.mode, r.ship.side.team]), main.msg])
		return
	print("tour: nobody of the simulation's could be hired, of %d tried" % tried)


## A group of Ambient's, put where it's wanted and flying straight on.
static func _group(ambient: Ambient, kind: String, faction: int, name: String, hulls: Array, at: Vector3) -> Dictionary:
	return ambient._group(kind, faction, name, hulls, at, at + Vector3.RIGHT)


## A band of pirates beside the player, as many as asked for at the most.
static func _pirates(ambient: Ambient, combat: Combat, here: Vector3, most: int) -> Dictionary:
	var g: Dictionary = ambient.prowlers(here)
	if g.is_empty():   # too near a port that's kept for any to come of themselves
		g = ambient._group("pirate", Galaxy.PIRATES, "Pirates", [Hulls.of(Hulls.FIGHTER), Hulls.of(Hulls.FIGHTER)], here + Vector3(1300.0, 40.0, 0.0), here)
	g.mind = false
	while g.ships.size() > most:
		combat.remove_ship(g.ships.pop_back())
	for s in g.ships:
		s.pos = here + Vector3(1300.0, 40.0, 200.0 * g.ships.find(s))
		s.ai.missiles = 0
	return g


## Targets a group's first ship and hails it with the key, and waits for them to answer.
static func _hail(tour: Node, main: Node3D, g: Dictionary, what: String) -> void:
	var board: Board = main.board
	if g.is_empty() or g.ships.is_empty():
		print("tour: %s: there's nobody" % what)
		return
	main.target_id = "c%d" % g.ships[0].id
	await tour._wait(0.3)
	var offers: String = main._offers()
	var said: String = await _key(tour, main, KEY_L)
	await tour._wait_until(func(): return not board.asking().is_empty() or not board.hailing(), 8.0)
	print("tour: %s: offered %s; %s says '%s', to answer %s%s" % [what, offers, board.feed[-1].who if not board.feed.is_empty() else "nobody", board.feed[-1].text if not board.feed.is_empty() else "",
		board.asking(), "" if said == "" else "; told '%s'" % said])


## Presses a key, and says what the player's told for it, if anything new.
static func _key(tour: Node, main: Node3D, key: int) -> String:
	var was: String = main.msg
	await tour._press(key)
	await tour._wait(0.2)
	return main.msg if main.msg != was else ""


## Answers whoever's hailed, and waits for what they say to it.
static func _answer(tour: Node, board: Board, key: int) -> void:
	if board.asking().is_empty():
		print("tour: nothing to answer")
		return
	var n: int = board.feed.size()
	await tour._press(key)
	await tour._wait_until(func(): return board.feed.size() >= n + 2 or not board.talking(), 10.0)
	await tour._wait(0.4)
	print("tour: answered '%s'; %s says '%s'%s" % [board.feed[n].text if board.feed.size() > n else "?", board.feed[-1].who, board.feed[-1].text,
		", to answer %s" % [board.asking()] if not board.asking().is_empty() else ""])
