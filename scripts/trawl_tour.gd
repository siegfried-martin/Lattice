class_name TrawlTour
## The tour of the dust and the trawl (EVT-7), for `make tour-trawl`: a streak of dust found and flown along, seen out of the window and
## on the map; the trawl let out, worked round the clumps and brought in for scrap; a line parted by one that was too big; the
## collector coming in by itself at a landing; and a wide trawl fitted. Its screenshots are trawl_*.png.

## tour: the DebugTour, for its ship and its camera.
static func run(tour: Node) -> void:
	var main: Node3D = tour.main
	var space: Node3D = main.space_world
	var trawl: Trawl = main.trawl
	var wrong := 0
	main.input_override = {"thrust": 0.0}
	Galaxy.sim.grant(100000.0)
	# The thickest streak of a sector where nobody lives, from one end of it.
	var best := {}
	for c in Galaxy.sectors:
		for s in Dust.streaks(c):
			if Galaxy.sectors[c].bodies.is_empty() and (best.is_empty() or s.thick > best.thick):
				best = s
	var along: Vector3 = ((best.b as Vector3) - (best.a as Vector3)).normalized()
	var start: Vector3 = (best.a as Vector3) + along * 800.0
	tour._teleport(start, along, 0.0)
	await tour._wait(1.0)
	space.ambient.clear()
	space.ambient._quiet = 1000.0
	space.events._wait = 1e9
	await tour._wait(2.5)
	var off: Vector3 = start + along.cross(Vector3.UP) * 4000.0
	print("tour: a streak %.1f km long and %.0f m wide in %s, %.2f thick; at its middle line the dust is %.2f, 4 km to the side %.2f; out of the window %d motes; '%s'; the trawl can be opened %s" % [
		(best.b as Vector3).distance_to(best.a) / 1000.0, best.wide, Galaxy.sector_name(Galaxy.hex_of(start)), best.thick, space.dusty, Dust.at(off), space.dust.motes(), trawl.note(), trawl.usable()])
	wrong += 0 if space.dusty > 0.4 and Dust.at(off) < 0.05 and space.dust.motes() > 100 and trawl.usable() else 1
	main.input_override = {"thrust": 1.0}
	await tour._wait(2.5)
	await tour._shot("trawl_01_dust")

	# The trawl: out, eased in before a clump that's too big, and brought in when there's enough in it.
	await tour._press(KEY_F3)
	await tour._wait(0.5)
	print("tour: F3 opens the trawl %s; '%s'" % [trawl.open, trawl.note()])
	wrong += 0 if trawl.open else 1
	await tour._shot("trawl_02_open")
	trawl._out.button_down.emit()
	await tour._wait(2.0)
	trawl._out.button_up.emit()
	print("tour: let out for 2 s: line %.2f, strain %.2f, %.1f credits in the collector, at %.0f%% of top speed" % [trawl.run.line, trawl.run.strain, trawl.run.held, trawl.speed * 100.0])
	wrong += 0 if trawl.run.line > 0.4 and trawl.run.held > 0.0 and trawl.pull == 0.0 else 1
	var hand := Timer.new()   # someone at it, who watches what's coming
	hand.wait_time = 0.05
	hand.autostart = true
	hand.timeout.connect(func():
		var r := trawl.run
		trawl.pull = -1.0 if r.clumps.any(func(c): return r.load_with(c.size, trawl.speed) > 0.92) else 0.0 if r.load_with(0.0, trawl.speed) > 0.8 else 1.0)
	tour.add_child(hand)
	var seen := 0
	for i in 40:
		# Kept in the streak: back to its start when the end's near.
		if main._to_world(main.flight.pos).distance_to(best.b) < 1200.0:
			tour._teleport(start, along, main.flight.forward_speed())
		await tour._wait(0.5)
		if not trawl.run.clumps.is_empty() and seen < 2:
			seen += 1
			await tour._shot("trawl_03_clump_%d" % seen)
	hand.queue_free()
	var held: float = trawl.run.held
	print("tour: worked for 20 s: line %.2f, %.0f credits in the collector, %d clumps coming; '%s'" % [trawl.run.line, held, trawl.run.clumps.size(), trawl.said])
	wrong += 0 if held > 20.0 and trawl.run.rig == 0.0 else 1
	var before: float = Galaxy.sim.salvage(0.0)
	trawl.run.clumps.clear()
	trawl._in.button_down.emit()
	await tour._wait_until(func(): return trawl.run.line <= 0.0, 6.0)
	trawl._in.button_up.emit()
	await tour._wait(0.3)
	var after: float = Galaxy.sim.salvage(0.0)
	print("tour: brought in: '%s'; scrap aboard %.0f to %.0f; '%s'" % [trawl.said, before, after, main.msg])
	wrong += 0 if after > before + 20.0 and "Aboard" in trawl.said else 1
	await tour._shot("trawl_04_aboard")

	# Greed: all the line out, a full collector, and a big clump. The line parts and what was in it is gone.
	trawl.run.line = 1.0
	trawl.run.held = 180.0
	trawl.run.clumps = [{"at": 0.35, "size": 1.0}]
	await tour._wait(0.4)
	await tour._shot("trawl_05_too_big")
	await tour._wait(1.5)
	print("tour: a big clump on a full line: '%s'; line %.2f, %.0f in the collector, a new line in %.0f s; the buttons work %s; scrap aboard still %.0f" % [
		trawl.said, trawl.run.line, trawl.run.held, trawl.run.rig, not trawl._out.disabled, Galaxy.sim.salvage(0.0)])
	wrong += 0 if "parted" in trawl.said and trawl.run.rig > 0.0 and trawl._out.disabled and is_equal_approx(Galaxy.sim.salvage(0.0), after) else 1
	await tour._shot("trawl_06_parted")
	await tour._press(KEY_F3)
	await tour._wait(0.3)

	# Left out with nobody at it, it still gathers, and still parts.
	trawl.run.rig = 0.0
	trawl.run.line = 0.5
	await tour._wait(2.0)
	print("tour: put away with the line half out: %.1f in the collector after 2 s, on the dash" % trawl.run.held)
	wrong += 0 if trawl.run.held > 0.0 and not trawl.open else 1
	await tour._shot("trawl_07_dash")

	# The map has the streaks of what's been seen.
	main.input_override = {"thrust": 0.0}
	main.toggle_map()
	await tour._wait(0.8)
	await tour._shot("trawl_08_map")
	main.toggle_map()
	await tour._wait(0.3)

	# Out of the dust there's nothing to gather, and the motes go.
	tour._teleport(off, along, 0.0)
	main.input_override = {"thrust": 1.0}
	await tour._wait(0.5)
	trawl.run.clumps.clear()   # one that was already coming would still be caught
	var had: float = trawl.run.held
	await tour._wait(3.0)
	print("tour: 4 km off the streak: dust %.2f, %d motes, '%s'; the collector has %.1f, from %.1f" % [space.dusty, space.dust.motes(), trawl.note(), trawl.run.held, had])
	wrong += 0 if space.dusty == 0.0 and space.dust.motes() == 0 and is_equal_approx(trawl.run.held, had) else 1

	# Landing, the collector comes in with the ship, and the port buys what was in it with the rest.
	trawl.run.held = 120.0
	main.input_override = {"thrust": 0.0}
	var aboard: float = Galaxy.sim.salvage(0.0)
	var rich: float = Galaxy.sim.player().wealth
	tour._land_at(Galaxy.home)
	await tour._wait(1.0)
	print("tour: landed with %.0f aboard and 120 in the collector: '%s'; credits %.0f to %.0f; the line's in %s; the trawl can be opened %s" % [
		aboard, main.landed.get("note", ""), rich, Galaxy.sim.player().wealth, trawl.run.line == 0.0, trawl.usable()])
	wrong += 0 if Galaxy.sim.player().wealth > rich + 100.0 and trawl.run.line == 0.0 and not trawl.usable() else 1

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
	print("tour: a wide trawl for %.0f: '%s'; it gathers %.0f times as fast" % [ask, main.me.parts, main.trawl.state.call().gathers])
	wrong += 0 if main.trawl.state.call().gathers == 2.0 else 1
	print("tour: %d wrong in the checks" % wrong)
