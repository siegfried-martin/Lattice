class_name BenchTour
## The tour of how the player's weapons wear and are put right (MIL-40), for `make tour-bench`: a gunboat's guns, laser and missiles
## fired and worn, days going by, the bench opened and a weapon zeroed well, zeroed badly and tuned, the port's service, a better bench
## from the outfitter, and the day going by with nothing to pay. Its screenshots are bench_*.png.

## tour: the DebugTour, for its ship and its camera.
static func run(tour: Node) -> void:
	var main: Node3D = tour.main
	var combat: Combat = main.space_world.combat
	var wear: Condition = main.wear
	var bench: Bench = main.bench
	var wrong := 0
	main.input_override = {"thrust": 0.0}
	Galaxy.sim.grant(200000.0)
	var at: Vector3 = Galaxy.sectors.values().filter(func(s): return s.bodies.is_empty())[0].center + Vector3(0.0, 100.0, 0.0)
	tour._teleport(tour.space_clear(at), Vector3.FORWARD, 0.0)
	await tour._wait(1.0)
	main.space_world.ambient.clear()
	main.space_world.ambient._quiet = 1000.0
	main.space_world.events._wait = 1e9
	main.switch_ship(Hulls.of(Hulls.GUNBOAT))
	await tour._wait(0.5)
	var where: Dictionary = Fittings.places(Hulls.GUNBOAT)
	print("tour: a gunboat's weapons: %s; all as new %s; the bench can be opened %s, and leaves one at up to %+d%%" % [
		wear.points.keys().map(func(m): return "%s (%s, %s)" % [m, where[m], wear.kind(m)]), wear.worst() > -0.01, bench.usable(), roundi(bench.best())])

	# Fired: each gun wears by its own rounds, and a worn one's round does less.
	var guns: Array = wear.of_kind("cannon")
	var held := 0.0
	for seat in [0, 1]:
		if seat == 1:
			await tour._press(KEY_G)   # the gunner's seat, for a ship whose guns are in its turret
		main.input_override = {"thrust": 0.0, "fire": true}
		await tour._wait(4.0)
		main.input_override = {"thrust": 0.0}
		held += 4.0
	if main.station != main.Station.PILOT:
		await tour._press(KEY_G)
	var fired: Array = guns.filter(func(m): return wear.of(m) < 0.0)
	print("tour: the trigger held %.0f s from each seat: %s" % [held / 2.0, guns.map(func(m): return "%s %.2f" % [m, wear.of(m)])])
	wrong += 0 if not fired.is_empty() and wear.changed else 1
	# One at the bottom, one at the top: what a round from each does.
	if not fired.is_empty():
		var gun: String = fired[0]
		var done := {}
		for to in [-10.0, 10.0]:
			wear.points[gun] = to
			combat.rounds.clear()
			main.guns_t.clear()
			main.input_override = {"thrust": 0.0, "fire": true}
			await tour._wait(0.4)
			main.input_override = {"thrust": 0.0}
			done[to] = combat.rounds.map(func(r): return snappedf(r.dmg, 0.01))
			await tour._wait(1.0)
		var low: float = (done[-10.0] as Array).min() if not (done[-10.0] as Array).is_empty() else 0.0
		var high: float = (done[10.0] as Array).max() if not (done[10.0] as Array).is_empty() else 0.0
		print("tour: %s at -10%% and at +10%%: its rounds do %.2f and %.2f, %.3f between them" % [gun, low, high, high / maxf(low, 0.001)])
		wrong += 0 if absf(high / maxf(low, 0.001) - 1.1 / 0.9) < 0.02 else 1
		wear.points[gun] = -6.0
	if not wear.of_kind("laser").is_empty():
		var was: float = wear.of(wear.of_kind("laser")[0])
		main.input_override = {"thrust": 0.0, "alt": true}
		await tour._wait(1.5)
		main.input_override = {"thrust": 0.0}
		print("tour: the laser held 1.5 s: %.3f to %.3f" % [was, wear.of(wear.of_kind("laser")[0])])
		wrong += 0 if wear.of(wear.of_kind("laser")[0]) < was else 1
	if not wear.of_kind("missile").is_empty():
		var launcher: String = wear.of_kind("missile")[0]
		var was: float = wear.of(launcher)
		main.fire_missile()
		await tour._wait(0.3)
		var flown: Dictionary = combat.player_missile if combat.player_missile != null else {}
		print("tour: a missile away: the launcher %.2f to %.2f; it does %.1f of %.1f" % [was, wear.of(launcher), flown.get("dmg", 0.0), Combat.T.missile_damage])
		wrong += 0 if wear.of(launcher) < was else 1
		if main.station == main.Station.MISSILE:
			main._end_missile_view()
		await tour._wait(0.5)

	# Days: three of them, by the simulation's clock, with one ship and nothing to pay for it.
	var before := wear.points.duplicate()
	var had: float = Galaxy.sim.player().wealth
	Galaxy.sim.advance_game_seconds(3 * 86400)
	await tour._wait(1.3)
	var quiet: String = wear.points.keys().filter(func(m): return before[m] == 0.0)[0] if wear.points.values().has(0.0) or before.values().has(0.0) else ""
	print("tour: three days on: %s; one that hadn't fired is at %.2f; credits %.0f to %.0f, with %d ship" % [
		wear.points.keys().map(func(m): return "%.2f" % wear.points[m]), wear.of(quiet) if quiet != "" else 0.0, had, Galaxy.sim.player().wealth, Galaxy.sim.player().fleet.size()])
	wrong += 0 if wear.points.keys().all(func(m): return wear.points[m] < before[m] or before[m] == -10.0) and is_equal_approx(had, Galaxy.sim.player().wealth) else 1
	await tour._shot("bench_01_dash")

	# The bench: the worst of them is on it. Zeroed by someone who reads each group and turns the wheels by it.
	await tour._press(KEY_F2)
	await tour._wait(0.6)
	print("tour: F2 opens the bench %s; on it: %s at %s; '%s'" % [bench.open, bench.mount, Condition.words(wear.of(bench.mount)), bench.note()])
	wrong += 0 if bench.open and bench.game is Bench.Zeroing else 1
	await tour._shot("bench_02_zeroing")
	var z := bench.game as Bench.Zeroing
	for k in Bench.Zeroing.GROUPS:
		await tour._click(bench._fire)
		var group: Array = z.groups[-1]
		var mid: Vector2 = group.reduce(func(s, p): return s + p, Vector2.ZERO) / group.size()
		for axis in 2:
			for n in absi(roundi(mid[axis])):
				bench.turn(axis, -signi(roundi(mid[axis])))
		await tour._wait(0.2)
		if k == 1:
			await tour._shot("bench_03_two_groups")
	var first: String = bench.mount
	var was_at: float = wear.of(first)
	await tour._click(bench._set)
	print("tour: zeroed with care, %d groups, wheels at %s: it throws %.2f clicks off; '%s'" % [z.groups.size(), z.dial, z.centre().length(), bench.said])
	wrong += 0 if wear.of(first) > maxf(was_at, 0.0) and wear.of(first) <= bench.best() else 1
	await tour._shot("bench_04_set")
	# And by someone who fires once and leaves it: it's no better than it was.
	await tour._click(bench._fire)   # again
	await tour._click(bench._fire)
	var kept: float = wear.of(first)
	await tour._click(bench._set)
	print("tour: fired once and set: '%s'; it's still at %.2f" % [bench.said, wear.of(first)])
	wrong += 0 if wear.of(first) == kept and "no better" in bench.said else 1

	# Another weapon, tuned: begun, held on the pitch and the phase for a while, and locked.
	var other: String = wear.points.keys().filter(func(m): return m != first)[0]
	bench.pick(other)
	await tour._click(main.cockpit._tabs.get_child(Bench.TUNING))
	await tour._wait(0.3)
	var t := bench.game as Bench.Tuning
	print("tour: the other way, on %s at %s: %s; the knobs can be turned before it's begun %s" % [other, Condition.words(wear.of(other)), bench.game is Bench.Tuning, (bench._knobs[0] as HSlider).editable])
	wrong += 0 if t != null and bench.mount == other else 1
	await tour._click(bench._go)
	await tour._wait(1.2)
	await tour._shot("bench_05_out_of_tune")
	var hold := Timer.new()
	hold.wait_time = 0.03
	hold.autostart = true
	hold.timeout.connect(func():
		if bench.game == t and t.going:
			(bench._knobs[0] as HSlider).value = t.want
			(bench._knobs[1] as HSlider).value = fposmod(0.5 - t.turned / TAU, 1.0))
	tour.add_child(hold)
	await tour._wait(2.0)
	await tour._shot("bench_06_in_tune")
	var other_was: float = wear.of(other)
	await tour._click(bench._go)   # lock
	hold.queue_free()
	print("tour: tuned and locked with %.0f s left: '%s'" % [t.left, bench.said])
	wrong += 0 if wear.of(other) > maxf(other_was, 0.0) else 1
	await tour._shot("bench_07_locked")
	# Left to run out, untouched, it's left as it is.
	await tour._click(bench._go)   # again
	await tour._click(bench._go)   # begin
	(bench.game as Bench.Tuning).left = 0.6
	await tour._wait(1.2)
	print("tour: the time run out with nothing done: over %s; '%s'" % [bench.done, bench.said])
	wrong += 0 if bench.done and "no better" in bench.said else 1
	await tour._press(KEY_F2)
	await tour._wait(0.4)
	print("tour: F2 puts it away: %s" % (not bench.open))

	# The ship's page has them, the worst first.
	await tour._press(KEY_H)
	await tour._wait(0.5)
	await tour._shot("bench_08_ship_page")
	await tour._press(KEY_H)
	await tour._wait(0.3)

	# In port: the simulation has it with the ship, the port sees to what's worn for its fee, and leaves what's better than new.
	wear.points[first] = -8.0   # the one that was zeroed, worn down again; the one that was tuned is still better than new
	wear.changed = true
	var menu: Control = main.landing_menu
	tour._land_at(Galaxy.home)
	await tour._wait(1.0)
	menu.show_tab(0)
	await tour._wait(0.3)
	var fee := wear.fee()
	var rich: float = Galaxy.sim.player().wealth
	var best_before: float = wear.of(other)
	print("tour: landed: the simulation keeps '%s'; the port asks %.0f; the bench can be opened %s" % [Galaxy.sim.wear(), fee, bench.usable()])
	wrong += 0 if Galaxy.sim.wear() == wear.write() and fee > 0.0 and not bench.usable() else 1
	await tour._shot("bench_09_port")
	await tour._click(tour._button_saying(menu, "Service them for %s credits" % menu._num(fee)))
	await tour._wait(0.3)
	print("tour: serviced: credits %.0f to %.0f; the worst is %.2f; the best still %.2f; the simulation keeps '%s'; the port asks %.0f now" % [
		rich, Galaxy.sim.player().wealth, wear.worst(), wear.of(other), Galaxy.sim.wear(), wear.fee()])
	wrong += 0 if is_equal_approx(rich - fee, Galaxy.sim.player().wealth) and wear.worst() == 0.0 and wear.of(other) == best_before and wear.fee() == 0.0 else 1
	await tour._shot("bench_10_serviced")

	# The outfitter: the bench's place is never empty, and a better one goes in it. What's on the mounts stays as it was.
	var page: Outfitter = menu.outfitter
	menu.every_ship = true
	menu.show_tab(2)
	await tour._wait(0.3)
	menu._outfit(0)
	await tour._wait(0.4)
	page.pick("bench")
	await tour._wait(0.3)
	await tour._shot("bench_11_outfitter")
	page.put(Fittings.one("precision bench"))
	var ask: float = page.cost()
	page.settle()
	await tour._wait(0.3)
	page.close()
	print("tour: a precision bench for %.0f: '%s'; the bench now leaves one at up to %+d%%; the weapons are as they were: %s" % [
		ask, main.me.parts, roundi(bench.best()), absf(wear.of(other) - best_before) < 0.01 and Galaxy.sim.wear() == wear.write()])
	wrong += 0 if bench.best() == 10.0 and absf(wear.of(other) - best_before) < 0.01 and "bench=" in (main.me.parts as String) else 1

	# A second ship: it costs what it did by the day, and the one that's flown nothing.
	for o in Galaxy.sim.yard(true):
		if int(o["class"]) == Hulls.FIGHTER:
			menu._add_ship(o.variant, "a fighter")
			break
	await tour._wait(0.3)
	main.take_off()
	await tour._wait(1.0)
	var two: float = Galaxy.sim.player().wealth
	Galaxy.sim.advance_game_seconds(86400)
	await tour._wait(1.3)
	print("tour: a day with %d ships: credits %.0f to %.0f" % [Galaxy.sim.player().fleet.size(), two, Galaxy.sim.player().wealth])
	wrong += 0 if Galaxy.sim.player().fleet.size() == 2 and Galaxy.sim.player().wealth < two else 1
	await tour._shot("bench_12_under_way")
	print("tour: %d wrong in the checks" % wrong)
