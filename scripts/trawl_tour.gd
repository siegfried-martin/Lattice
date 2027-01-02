class_name TrawlTour
## The tour of the dust and the trawl (EVT-7), for `make tour-trawl`: out in empty space with no dust, the trawl's button as it always
## is; a field of dust put ahead, and flown into, with a few motes out of the window and the button glowing; the trawl opened from
## that button; a throw built and made at a gold piece, which comes home as scrap; a bucket that two black pieces fill before it
## reaches the gold; the window put away with its X; the field left behind; the scrap sold at a landing; and a wide trawl fitted.
## Its screenshots are trawl_*.png.

## tour: the DebugTour, for its ship and its camera.
static func run(tour: Node) -> void:
	var main: Node3D = tour.main
	var space: Node3D = main.space_world
	var trawl: Trawl = main.trawl
	var T: Dictionary = Trawl.T
	var wrong := 0
	main.input_override = {"thrust": 0.0}
	Galaxy.sim.grant(100000.0)
	# Out where there's nothing: no dust, and the trawl's button as it always is.
	var dust: Dust = space.dust
	var start := Vector3.ZERO
	var along := Vector3.FORWARD
	for c in Galaxy.sectors:
		if Galaxy.sectors[c].bodies.is_empty() and Dust.open_at(Galaxy.sectors[c].center + along * 4000.0, Dust.T.wide.y + 3000.0):
			start = Galaxy.sectors[c].center
			break
	tour._teleport(start, along, 0.0)
	await tour._wait(1.0)
	space.ambient.clear()
	space.ambient._quiet = 1000.0
	space.events._wait = 1e9
	dust.drop()
	dust._wait = 1e9
	main.input_override = {"thrust": 1.0}
	await tour._wait(2.0)
	print("tour: in %s with no dust: it's %.2f thick here, %d motes out of the window, the trawl can be opened %s and its button glows %s" % [
		Galaxy.sector_name(Galaxy.hex_of(start)), space.dusty, dust.motes(), trawl.usable(), main.cockpit._frame.glows.get("trawl", false)])
	wrong += 0 if space.dusty == 0.0 and dust.motes() == 0 and trawl.usable() and not main.cockpit._frame.glows.get("trawl", false) else 1
	await tour._shot("trawl_00_no_dust")
	# A field, put ahead as one would be; and then its middle, where it's thickest.
	var put: bool = dust.start(main._to_world(main.flight.pos), along)
	var field: Dictionary = dust.field
	var off: float = (field.at as Vector3).distance_to(main._to_world(main.flight.pos))
	tour._teleport((field.at as Vector3) - along * (field.r as float) * 0.45, along, main.flight.cls.max_speed)
	await tour._wait(3.5)
	print("tour: a field of dust put ahead %s, %.0f m across with its middle %.0f m off; in it the dust is %.2f thick of %.2f at its middle; %d motes out of the window; the trawl's button glows %s" % [
		put, (field.r as float) * 2.0, off, space.dusty, field.thick, dust.motes(), main.cockpit._frame.glows.get("trawl", false)])
	wrong += 0 if put and space.dusty > 0.3 and dust.motes() > 50 and dust.motes() <= Dust.T.motes and main.cockpit._frame.glows.get("trawl", false) else 1
	# The dash: speed and pitch up the left of the frame, and the visor and the trawl up the right.
	var lay: Dictionary = main.cockpit._frame.lay
	print("tour: the frame has the speed at %s and the pitch at %s, and up its right side the visor at %s and the trawl at %s; the trawl has no face on the dash %s" % [
		lay.get("speed"), lay.get("pitch"), lay.get("visor"), lay.get("trawl"), not trawl.visible])
	wrong += 0 if lay.has("speed") and lay.has("pitch") and (lay.pitch as Rect2).end.x < Cockpit.SIDE and (lay.speed as Rect2).end.x <= (lay.pitch as Rect2).position.x \
		and (lay.trawl as Rect2).position.x > main.cockpit.size.x - Cockpit.SIDE and (lay.visor as Rect2).end.y < (lay.trawl as Rect2).position.y and not trawl.visible else 1
	await tour._shot("trawl_01_dust")

	# The trawl: opened, things go by at the ship's speed.
	await tour._press(KEY_F3)
	await tour._wait(4.0)
	var view: Trawl.View = trawl._view
	print("tour: F3 opens the trawl %s; after 4 s at %.0f m/s there are %d pieces in sight, %d of them gold; the ship's picture is %s" % [
		trawl.open, trawl.flow, trawl.run.pieces.size(), trawl.run.pieces.filter(func(p): return p.gold).size(), trawl.ship_image.get_size()])
	wrong += 0 if trawl.open and trawl.flow > 50.0 and trawl.run.pieces.size() > 0 and trawl.ship_image.get_width() > 0 else 1
	await tour._shot("trawl_02_open")

	# A throw at a gold piece: where it will be when the bucket comes back by it. The mouse goes down astern, the throw builds, and
	# letting go makes it.
	trawl.run.pieces.clear()
	var gold: Dictionary = trawl.run.add(true, Vector2(140.0, -75.0))
	gold.vel = Vector2(0.0, 2.0)
	var flow: float = trawl.flow
	var far: float = 300.0
	var then := Vector2.ZERO
	for k in 8:
		then = (gold.at as Vector2) + ((gold.vel as Vector2) - Vector2(flow, 0.0)) * (T.charge + T.reach / T.out + (T.reach - far) / T.back)
		far = then.length()
	var before: float = Galaxy.sim.salvage(0.0)
	_mouse(view, view.at(then), true)
	await tour._wait(T.charge * 0.6)
	await tour._shot("trawl_03_throw")
	await tour._wait_until(func(): return trawl.run.power >= 1.0, 3.0)
	_mouse(view, view.at(then), false)
	print("tour: held astern for %.1f s and let go: the bucket's out %s, for %s" % [T.charge, not trawl.run.bucket.is_empty(), trawl.run.bucket.get("to")])
	wrong += 0 if not trawl.run.bucket.is_empty() and trawl.run.power < 0.0 else 1
	await tour._wait_until(func(): return trawl.run.bucket.is_empty() or not trawl.run.bucket.held.is_empty(), 6.0)
	await tour._wait(0.25)
	await tour._shot("trawl_04_caught")
	await tour._wait_until(func(): return trawl.run.bucket.is_empty(), 6.0)
	await tour._wait(0.2)
	var after: float = Galaxy.sim.salvage(0.0)
	print("tour: it came home: '%s'; scrap aboard %.0f to %.0f, for a piece worth %.0f" % [trawl.said, before, after, gold.worth])
	wrong += 0 if is_equal_approx(after - before, gold.worth) and "Aboard" in trawl.said else 1
	await tour._shot("trawl_05_aboard")

	# A bucket for two, and two black pieces it meets before the gold one: the gold stays where it is.
	main.input_override = {"thrust": -1.0}
	await tour._wait_until(func(): return main.flight.forward_speed() < 0.5, 8.0)
	main.input_override = {"thrust": 0.0}
	await tour._wait(0.3)
	trawl.run.pieces.clear()
	for i in 3:
		var p: Dictionary = trawl.run.add(i == 0, Vector2(-170.0 - 130.0 * i, 60.0 + 45.0 * i))
		p.vel = Vector2.ZERO
	var line: Vector2 = trawl.run.pieces[2].at
	_mouse(view, view.at(line * 1.2), true)
	await tour._wait_until(func(): return trawl.run.power >= 1.0, 3.0)
	_mouse(view, view.at(line * 1.2), false)
	await tour._wait_until(func(): return not trawl.run.bucket.is_empty() and trawl.run.bucket.held.size() >= 2 and (trawl.run.bucket.at as Vector2).length() < 260.0, 6.0)
	await tour._shot("trawl_06_full")
	await tour._wait_until(func(): return trawl.run.bucket.is_empty(), 6.0)
	await tour._wait(0.2)
	print("tour: standing still, two black pieces beyond a gold one: '%s'; the gold one's still out there %s; scrap aboard still %.0f; nothing new goes by %s" % [
		trawl.said, trawl.run.pieces.size() == 1 and trawl.run.pieces[0].gold, Galaxy.sim.salvage(0.0), trawl.run.pieces.size() == 1])
	wrong += 0 if "Nothing" in trawl.said and trawl.run.pieces.size() == 1 and trawl.run.pieces[0].gold and is_equal_approx(Galaxy.sim.salvage(0.0), after) else 1

	# The X at the top right of the window puts it away, as it does every window's.
	await tour._click(main.cockpit._shut)
	await tour._wait(0.4)
	var shut_trawl: bool = not trawl.open
	await tour._press(KEY_Y)
	await tour._wait(0.5)
	var radio_open: bool = main.cockpit.open == main.comms
	await tour._shot("trawl_07_channel_x")
	await tour._click(main.cockpit._shut)
	await tour._wait(0.4)
	print("tour: the X put the trawl away %s; the channel's monitor opened %s and the X put it away %s" % [shut_trawl, radio_open, main.cockpit.open == null])
	wrong += 0 if shut_trawl and radio_open and main.cockpit.open == null else 1

	# The field left behind: no dust, no glow, and a while until another.
	tour._teleport((field.at as Vector3) - along * ((field.r as float) + Dust.T.left + 200.0), -along, main.flight.cls.max_speed)   # back the way it came: the other way is off the map
	await tour._wait(3.0)
	print("tour: %.0f m past the field's edge: there's a field %s, the dust is %.2f thick, %d motes, and the button glows %s" % [
		Dust.T.left + 200.0, not dust.field.is_empty(), space.dusty, dust.motes(), main.cockpit._frame.glows.get("trawl", false)])
	wrong += 0 if dust.field.is_empty() and space.dusty == 0.0 and dust.motes() == 0 and not main.cockpit._frame.glows.get("trawl", false) else 1

	# Landing, the port buys the scrap with the rest, and there's no trawl to open in port.
	var aboard: float = Galaxy.sim.salvage(0.0)
	var rich: float = Galaxy.sim.player().wealth
	tour._land_at(Galaxy.home)
	await tour._wait(1.0)
	print("tour: landed with %.0f aboard: '%s'; credits %.0f to %.0f; the trawl can be opened %s" % [aboard, main.landed.get("note", ""), rich, Galaxy.sim.player().wealth, trawl.usable()])
	wrong += 0 if Galaxy.sim.player().wealth > rich + aboard * 0.5 and aboard > 0.0 and not trawl.usable() else 1

	# The outfitter: a wide trawl in the trawl's place, which is never empty.
	var menu: Control = main.landing_menu
	var page: Outfitter = menu.outfitter
	menu.every_ship = true
	menu.show_tab(2)
	await tour._wait(0.3)
	menu._outfit(0)
	await tour._wait(0.4)
	page.pick("trawl")
	await tour._wait(0.3)
	await tour._shot("trawl_09_outfitter")
	page.put(Fittings.one("wide trawl"))
	var ask: float = page.cost()
	page.settle()
	await tour._wait(0.3)
	page.close()
	print("tour: a wide trawl for %.0f: '%s'; its bucket holds %d" % [ask, main.me.parts, main.trawl.state.call().holds])
	wrong += 0 if main.trawl.state.call().holds == 4 else 1
	print("tour: %d wrong in the checks" % wrong)


## The mouse's left button going down or coming up at a place on the trawl's glass.
static func _mouse(view: Control, at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	view._gui_input(e)
