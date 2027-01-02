extends Node
## Dev aid: `godot --path . -- --tour` flies a scripted route and saves screenshots to
## user://tour/, then quits. Not used in normal play. `make` runs it with a dummy sound card, so nobody has to listen to it.

const OURS := 99   # the device of the keys a tour presses itself

var main: Node
var _tape: AudioEffectRecord   # --record: what there was to hear goes in sound_<part>.wav


func _ready() -> void:
	# Keep running when the compositor throttles a hidden window.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	# Whoever's at the machine keeps their keyboard, and what they type doesn't end up in here.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	set_process_input(true)
	# And their screen: into the bottom corner of the last monitor.
	var room := DisplayServer.screen_get_usable_rect(DisplayServer.get_screen_count() - 1)
	DisplayServer.window_set_position(room.end - DisplayServer.window_get_size() - Vector2i(20, 20))
	DirAccess.make_dir_recursive_absolute("user://tour")
	if "--record" in OS.get_cmdline_user_args():
		_tape = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, _tape)
		_tape.set_recording_active(true)
	_run()


func _exit_tree() -> void:
	print("tour: heard %s" % main.sounds.played)
	if _tape != null:
		var parts := Array(OS.get_cmdline_user_args()).filter(func(a): return a not in ["--tour", "--record"])
		_tape.get_recording().save_to_wav("user://tour/sound%s.wav" % "".join(parts).replace("--", "_"))


## Before anything else sees it: a window can be handed the keyboard whatever it asked for.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.device != OURS:
		get_viewport().set_input_as_handled()


func _shot(name: String, at_once := false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	while Cockpit.opening() and not at_once:   # something's still opening out of the cockpit (CKP-2): the picture's of it open
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://tour/%s.png" % name)
	print("tour: saved %s  mode=%d docked=%s pos=%s speed=%.0f t=%.1f" % [name, main.mode, main.docked, main.ship.position.snappedf(1.0), main.flight.velocity.length(), main.elapsed])


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _wait_until(cond: Callable, limit: float) -> bool:
	var t0: float = main.elapsed
	var last := -1
	while not cond.call() and main.elapsed - t0 < limit:
		await _wait(0.1)
		if int(main.elapsed) / 20 != last:
			last = int(main.elapsed) / 20
			print("tour: .. t=%.1f fps=%d mode=%d pos=%s" % [main.elapsed, Engine.get_frames_per_second(), main.mode, main.ship.position.snappedf(1.0)])
	return cond.call()


## Pitch toward a target angle (degrees) with fake mouse input; on the highway, also yaw to
## follow the road.
func _hold_pitch(target_deg: float, thrust := 1.0) -> void:
	var err: float = target_deg - rad_to_deg(main.flight.pitch)
	var mx := 0.0
	if main.mode == 1:
		var f: Vector3 = Galaxy.carr_fwd(main.hw_road, main.hw_d, main.hw_u)
		var yerr := rad_to_deg(wrapf(atan2(-f.x, -f.z) - main.flight.yaw, -PI, PI))
		mx = -clampf(yerr, -6.0, 6.0)
	main.input_override = {"thrust": thrust, "mouse": Vector2(mx, -clampf(err, -6.0, 6.0))}


func _run() -> void:
	# A new game starts in a ship with no drive, off a planet's docks. The tours start in one that has, by a way into the Lattice.
	await _wait(0.6)
	await _shot("00_new_game")
	main.switch_ship(Hulls.of(Hulls.LATTICE_SHUTTLE))
	_teleport(Galaxy.start.pos, -(Galaxy.start.gate.world as Transform3D).basis.z, 25.0)
	main.msg_t = 0.0
	if "--combat" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _combat_part()
		get_tree().quit()
		return
	if "--collide" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _collide_part()
		get_tree().quit()
		return
	if "--rough" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _rough_part()
		get_tree().quit()
		return
	if "--land" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _land_part()
		get_tree().quit()
		return
	if "--ships" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _ships_part()
		get_tree().quit()
		return
	if "--pirates" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _pirates_part()
		get_tree().quit()
		return
	if "--haul" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _haul_part()
		get_tree().quit()
		return
	if "--law" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _law_part()
		get_tree().quit()
		return
	if "--guns" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _guns_part()
		get_tree().quit()
		return
	if "--living" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _living_part()
		get_tree().quit()
		return
	if "--bounty" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _bounty_part()
		get_tree().quit()
		return
	if "--convoys" in OS.get_cmdline_user_args():
		await _convoys_part()
		get_tree().quit()
		return
	if "--traffic" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _traffic_part()
		get_tree().quit()
		return
	if "--port-map" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _port_map_part()
		get_tree().quit()
		return
	if "--discover" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _discover_part()
		get_tree().quit()
		return
	if "--map" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _map_part()
		get_tree().quit()
		return
	if "--forks" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _forks_part()
		get_tree().quit()
		return
	if "--jct" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _jct_free_part()
		get_tree().quit()
		return
	if "--models" in OS.get_cmdline_user_args():
		await _wait(0.5)
		await _models_part()
		get_tree().quit()
		return
	if "--follow" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _follow_part()
		get_tree().quit()
		return
	if "--dock" in OS.get_cmdline_user_args():
		await _dock_part()
		get_tree().quit()
		return
	if "--army" in OS.get_cmdline_user_args():
		await _army_part()
		get_tree().quit()
		return
	if "--work" in OS.get_cmdline_user_args():
		await _work_part()
		get_tree().quit()
		return
	if "--battle" in OS.get_cmdline_user_args():
		await _battle_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--bays" in OS.get_cmdline_user_args():
		await _bays_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--smaxian" in OS.get_cmdline_user_args():
		await _smaxian_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--arms" in OS.get_cmdline_user_args():
		await _arms_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--siege" in OS.get_cmdline_user_args():
		await _siege_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--programs" in OS.get_cmdline_user_args():
		await _programs_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--outfit" in OS.get_cmdline_user_args():
		await _outfit_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--wing" in OS.get_cmdline_user_args():
		await _wing_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--tournament" in OS.get_cmdline_user_args():
		await _tournament_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--service" in OS.get_cmdline_user_args():
		await _service_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--radio" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _radio_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--wild" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _wild_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--look" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _look_part()
		get_tree().quit()
		return
	if "--toll" in OS.get_cmdline_user_args():
		await _toll_part()
		get_tree().quit()
		return
	if "--answer" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _answer_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--way" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await WayTour.run(self)
		print("tour: done")
		get_tree().quit()
		return
	if "--events" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await EventsTour.run(self)
		print("tour: done")
		get_tree().quit()
		return
	if "--hail" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await HailTour.run(self)
		print("tour: done")
		get_tree().quit()
		return
	if "--board" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await BoardTour.run(self)
		print("tour: done")
		get_tree().quit()
		return
	if "--faction" in OS.get_cmdline_user_args():
		await _faction_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--governor" in OS.get_cmdline_user_args():
		await _governor_part()
		print("tour: done")
		get_tree().quit()
		return
	if "--pod" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _pod_part()
		get_tree().quit()
		return
	if "--edge" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _edge_part()
		get_tree().quit()
		return
	if "--hop-only" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _hop_part()
		get_tree().quit()
		return
	if _arg("--hull", -1.0) >= 0.0:   # the same, in another ship
		main.switch_ship(Hulls.of(int(_arg("--hull", 0.0))))
	main.input_override = {"thrust": 1.0}
	await _wait(1.5)
	await _shot("01_space_start")
	await _wait_until(func(): return main.mode == 1, 60.0)
	await _wait(1.0)
	await _shot("02_highway_free")
	main.input_override = {"thrust": 0.0}
	main.toggle_dock()
	await _wait(3.0)
	await _shot("03_docked")
	# Looking round on the road, and left alone, back again.
	main.input_override = {"mouse": Vector2(60, 10)}
	await _wait(0.4)
	main.input_override = {}
	main.input_override = {"thrust": 0.0}
	await _shot("03b_docked_looking_round")
	print("tour: looking %s round on the road" % main.look)
	await _wait(8.0)
	print("tour: and %s after a while" % main.look)
	main.drive.change_lane(-1)
	await _wait(4.0)
	await _shot("04_docked_left_lane")

	main.toggle_dock()
	var t0: float = main.elapsed
	while main.elapsed - t0 < 5.0:
		_hold_pitch(35.0)
		await _wait(0.05)
	await _shot("05_highway_ceiling")
	# Docking works from anywhere under the ceiling.
	main.input_override = {"thrust": 0.0}
	main.toggle_dock()
	print("tour: re-dock docked=%s msg=%s" % [main.docked, main.msg])

	# Ride to where a road ends at another, and keep left at the junction.
	var end := _road_end()
	_dock_at(end.road, end.d, end.u - end.d * 700.0)
	main.drive.change_lane(-1)
	main.drive.change_lane(-1)
	if await _wait_until(func(): return not main.hud.nav.get("lanes", {}).is_empty() and main.hud.nav.lanes.kind == "jct_end" \
			and Galaxy.upcoming(main.drive.road, main.drive.d, main.drive.u, 1)[0].dist < 500.0, 60.0):
		await _shot("06a_junction_approach")
	if await _wait_until(func(): return not main.drive.on_road and main.drive.link.get("kind", "") == "jct_on", 60.0):
		await _wait(1.0)
		await _shot("06b_junction_out")
	# Then keep right for an exit on the road it leads to.
	await _wait_until(func(): return main.drive.on_road, 30.0)
	for l in Galaxy.roads[main.drive.road].links:
		if l.kind == "off":
			_dock_at(l.road, l.from.d, l.from.u - l.from.d * 500.0)
			break
	await _wait(1.0)
	for i in 3:
		main.drive.change_lane(1)
	await _wait_until(func(): return main.mode == 0, 150.0)
	await _wait(1.0)
	await _shot("07_space_after_exit")
	await _look_part()

	await _hop_part()
	get_tree().quit()


## Where a road stops at another: the split gates across its end, as {road, d, u}.
func _road_end() -> Dictionary:
	for g in Galaxy.net.jct_gates:
		if g.depart and g.has("terminal"):
			return g
	return {}


func _dock_at(road: int, d: int, u: float) -> void:
	main.hw_road = road
	main.hw_d = d
	main.hw_dv = d
	main.hw_u = u
	main.drive.dock_road(road, d, u, 0.0, 32.0, main.flight.cls)


## A new game's map (WLD-29): where it starts, what's on the map there and two sectors on, and jobs shown where there's nothing on it.
func _discover_part() -> void:
	var map: Control = main.map_screen
	var home: Dictionary = Galaxy.bodies[Galaxy.choose_home()]
	Galaxy.discover(true)
	_teleport(home.world + Vector3(0.0, 0.0, (home.radius as float) + 1500.0), Vector3.FORWARD, 0.0)
	await _wait(0.3)
	print("tour: starts at %s in %s, %s: %d of %d sectors on the map" % [home.name, Galaxy.sector_name(home.sector), Galaxy.space_name(home.sector), Galaxy.seen.size(), Galaxy.sectors.size()])
	main.toggle_map()
	await _wait(0.4)
	await _shot("d01_new_map")
	map.zoom_by(0.0001, map._view().get_center())
	await _wait(0.2)
	await _shot("d02_new_map_all_of_it")
	map.pointer = map._at(Galaxy.sector_center(Galaxy.size / 2))
	await _wait(0.2)
	await _shot("d03_pointing_at_nothing")
	map.pointer = Vector2.INF
	# A job to somewhere they haven't been, a sweep of two sectors, and one on offer to each.
	main._me_t = 1e9   # so the made-up job stays
	var far: Dictionary = {}
	for b in Galaxy.bodies:
		if b.kind == "planet" and not Galaxy.seen.has(b.sector) and Galaxy.hex_distance(b.sector, home.sector) == 4:
			far = b
	var index: int = Galaxy.sectors[far.sector].index
	var sweep := {"id": -5, "kind": Jobs.SCOUT, "sector": index, "sector2": index + 1, "next": -1, "done": 0.0, "left": 9.0, "to": -1, "rush": false}
	var carry := {"id": -6, "kind": Jobs.COURIER, "authority": true, "sector": -1, "sector2": -1, "next": far.id, "outbound": true, "alone": true, "done": 0.0, "left": 9.0, "to": far.id, "rush": false}
	for step in [[carry, {}, "d04_job_to_the_unknown"], [sweep, {}, "d05_sweep_of_the_unknown"], [{}, carry, "d06_offer_to_the_unknown"], [{}, sweep, "d07_sweep_on_offer"]]:
		map.job = step[0]
		map.offer = step[1]
		await _wait(0.2)
		await _shot(step[2])
	map.frame(Jobs.stops(sweep).map(func(s): return s.at))
	await _wait(0.2)
	await _shot("d08_sweep_closer")
	map.job = {}
	map.offer = {}
	# On toward the middle, a sector at a time.
	var at: Vector2i = home.sector
	for i in 4:
		var next := at
		for c in Galaxy.sectors:
			if Galaxy.hex_distance(c, at) == 1 and Galaxy.hex_distance(c, Galaxy.size / 2) < Galaxy.hex_distance(next, Galaxy.size / 2):
				next = c
		at = next
		_teleport(Galaxy.sector_center(at) + Vector3.UP * 900.0, Vector3.FORWARD, 0.0)
		await _wait(0.3)
		print("tour: in %s: %d sectors on the map" % [Galaxy.sector_name(at), Galaxy.seen.size()])
	map.opened()
	await _wait(0.2)
	await _shot("d09_four_sectors_on")
	map.zoom_by(0.0001, map._view().get_center())
	await _wait(0.2)
	await _shot("d10_four_sectors_on_all_of_it")
	main.toggle_map()


## The map, now and after the simulation has run on for a year.
func _map_part() -> void:
	main.toggle_map()
	await _wait(0.5)
	await _shot("m01_map")
	var map: Control = main.map_screen
	map.key(KEY_L)
	await _wait(0.2)
	await _shot("m03_sector_names")
	map.key(KEY_L)
	main._me_t = 1e9   # so the made-up job stays
	map.job = {"kind": Jobs.SCOUT, "sector": 63, "sector2": 64, "next": -1, "done": 0.0, "left": 9.0, "to": 0, "rush": false}
	var middle: Vector2 = map._view().get_center()
	for step in [[2.2, "m04_planets"], [2.0, "m05_names_and_exits"], [2.6, "m06_gates"], [2.4, "m07_gates_close"]]:
		map.zoom_by(step[0], middle)
		if step[1] == "m04_planets":
			map.opened()
		await _wait(0.2)
		await _shot(step[1])
		if step[1] == "m04_planets":
			# Pointing at a planet says what marking it as a target does: who governs it, whose it is, what it sells.
			var shown: Array = Galaxy.bodies.filter(func(b): return b.kind == "planet" and Galaxy.owners.count(Galaxy.owners[b.id]) > 1 \
				and (map._view() as Rect2).grow(-120.0).has_point(map._at(b.world)))
			if not shown.is_empty():
				map.pointer = map._at(shown[0].world)
				await _wait(0.2)
				print("tour: pointing at %s: %s" % [shown[0].name, map._planet_lines(shown[0])])
				await _shot("m04b_pointing_at_a_planet")
				map.pointer = Vector2.INF
	# By hand: the wheel, a drag, and the keys.
	map.zoom_by(0.0001, middle)
	var spot := Vector2(500, 400)
	var under := func() -> Vector2: return (spot - map._origin) / map._scale
	var before: Vector2 = under.call()
	for i in 6:
		var w := InputEventMouseButton.new()
		w.button_index = MOUSE_BUTTON_WHEEL_UP
		w.pressed = true
		w.position = spot
		w.global_position = spot
		get_viewport().push_input(w, true)
	print("tour: map wheel: zoom %.2f, the spot under the mouse moved %.0f m" % [map._zoom, before.distance_to(under.call())])
	var at: Vector2 = map._middle
	var drag := InputEventMouseMotion.new()
	drag.position = spot
	drag.global_position = spot
	drag.relative = Vector2(80, 0)
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(drag, true)
	print("tour: map drag of 80 px moved it %.0f px" % [(at.x - map._middle.x) * map._scale])
	for code in [KEY_L, KEY_F]:
		var k := InputEventKey.new()
		k.physical_keycode = code
		k.pressed = true
		k.device = OURS
		get_viewport().push_input(k, true)
	print("tour: map keys: names %s, zoom %.2f, ship %.0f px from the middle" % [map._sector_names, map._zoom, map._at(map.ship_pos).distance_to(middle)])
	map.key(KEY_L)
	map.zoom_by(0.0001, middle)
	main._me_t = 0.0
	for i in 365:
		Galaxy.sim.advance_game_seconds(86400)
		if i % 7 == 0:
			main.map_screen._poll = 0.0
			await get_tree().process_frame
	main.map_screen._poll = 0.0
	await _wait(0.3)
	await _shot("m02_map_a_year_on")
	main.toggle_map()


## The simulation's ships (ARC-13): who's about, whether they fly smoothly, one attacking, one lost.
func _ships_part() -> void:
	var fleets: Fleets = main.space_world.fleets
	var combat: Combat = main.space_world.combat
	main.input_override = {"thrust": 0.0}

	# Every hull, side by side.
	var row := Node3D.new()
	main.add_child(row)
	for cls in Hulls.COUNT:
		var hull := Hulls.of(cls)
		var node := ShipMesh.build(hull, Galaxy.FACTION_COLORS[cls % 5], false)
		node.position = Vector3((cls % 6 - 2.5) * 55.0, 0.0, (cls / 6) * -200.0)
		node.rotation.y = 0.5
		row.add_child(node)
		print("tour: hull %s %.0f m/s, hull %d, %s" % [hull.name, hull.max_speed, hull.hull, Hulls.weapons_text(hull)])
	row.position = main.flight.pos + Vector3(0, 400, 0)
	main.set_process(false)
	main.camera.look_at_from_position(row.position + Vector3(0, 90, 190), row.position + Vector3(0, 0, -40))
	main.hud.visible = false
	await _shot("s00_hulls")
	main.hud.visible = true
	main.set_process(true)
	row.queue_free()

	# Ships about at the start, watched for smoothness.
	await _wait(1.0)
	var last := {}
	var worst := 0.0
	var worst_ship := ""
	var snaps := 0
	var frames := 0
	var quick := 0
	var t0: float = main.elapsed
	var t_last: float = main.elapsed
	var most := 0
	var fps_low := 999
	while main.elapsed - t0 < 25.0:
		await get_tree().process_frame
		var dt: float = main.elapsed - t_last
		t_last = main.elapsed
		if main.elapsed - t0 > 3.0:
			fps_low = mini(fps_low, int(Engine.get_frames_per_second()))
		most = maxi(most, combat.ships.size())
		var now := {}
		for s in combat.ships:
			if s.crew != fleets:
				continue
			now[s.id] = s.pos
			if last.has(s.id) and dt > 0.0:
				var v: float = (s.pos as Vector3).distance_to(last[s.id]) / dt
				var f: Dictionary = fleets.fleets.get(s.fleet, {"pace": 0.0})
				if v > 1000.0:
					snaps += 1
					print("tour: jump %s %.0f m, kind %s leg %s s %.0f of %.0f pace %.0f" % [s.name, v * dt, f.info.kind, f.info.leg, f.s, f.len, f.pace])
				elif f.pace < 300.0:
					frames += 1
					quick += int(v > (s.max_speed as float) * 1.25)
				if v <= 1000.0 and f.pace < 300.0 and v / (s.max_speed as float) > worst:
					worst = v / (s.max_speed as float)
					worst_ship = "%s at %.0f m/s, kind %s" % [s.hull.name, v, f.get("info", {}).get("kind", -1)]
		last = now
	print("tour: ships up to %d on screen, %d fleets known, fps low %d; %.1f%% of the time over 1.25x top speed, fastest %.2fx (%s), %d jumps" % [
		most, fleets.fleets.size(), fps_low, 100.0 * quick / maxi(1, frames), worst, worst_ship, snaps])
	await _shot("s01_ships_about")

	# Follow a merchant.
	var merchant := {}
	for c in main.contacts:
		if c.ship.kind == "sim" and c.ship.crew == fleets and fleets.who(c.ship.rec.owner).activity == "trading" and fleets.fleets[c.ship.fleet].info.kind == 0:
			merchant = c.ship
			break
	if not merchant.is_empty():
		main.target_id = "c%d" % merchant.id
		main.switch_ship(Hulls.of(Hulls.GUNBOAT))
		t0 = main.elapsed
		_teleport(merchant.pos - merchant.dir * 130.0 + Vector3.UP * 25.0, merchant.dir, 40.0)
		await _wait(0.4)
		await _shot("s02_merchant")
		print("tour: following %s: %s" % [merchant.name, fleets.about(merchant)])
		# Fire on it: its faction takes against the player, and a ship lost is lost.
		var owner: int = merchant.rec.owner
		var before: Dictionary = Galaxy.sim.character(owner)
		combat._damage_ship(merchant, 5.0)
		await _wait(1.0)
		print("tour: provoked, fleet mode %s, flagged by %d" % [fleets.fleets.get(merchant.fleet, {}).get("mode", "-"), Galaxy.sim.player().flagged])
		combat._damage_ship(merchant, 99999.0)
		var after: Dictionary = Galaxy.sim.character(owner)
		print("tour: destroyed one of %s's ships: %d -> %d in the simulation, planet %d, alive %s" % [before.name, before.ships, after.ships, after.planet, after.alive])
		await _shot("s03_destroyed")


## A pirate fleet out raiding sets on the player, and shoots them down; then a battle of the simulation's.
func _pirates_part() -> void:
	var fleets: Fleets = main.space_world.fleets
	main.input_override = {"thrust": 0.0}
	# Near a pirate out raiding, in a freighter.
	main.switch_ship(Hulls.of(Hulls.FREIGHTER))
	await _wait(0.6)
	var raider := {}
	for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, false):
		if t.pirate and t.battle < 0 and Galaxy.sim.would_attack(t.leader):
			raider = t
			break
	if raider.is_empty():
		print("tour: no pirate raiding just now")
	else:
		var k: float = clampf((Galaxy.sim.clock() - raider.depart) / maxf(1.0, raider.arrive - raider.depart), 0.0, 1.0)
		var at: Vector3 = Galaxy.to_world((raider.from.position as Vector2).lerp(raider.to.position, k))
		_teleport(at + Vector3(1500, 0, 1500), Vector3.FORWARD, 30.0)
		await _wait(0.8)
		var f: Dictionary = fleets.fleets.get(str(raider.leader), {})
		print("tour: raider %s, %d ships, on screen %s, wait %d" % [raider.name, raider.ships.size(), not f.is_empty() and fleets._on_screen(f), raider.wait])
		if not f.is_empty():
			at = fleets._where(f)
			_teleport(at + Vector3(900, 40, 900), Vector3(-1, 0, -1), 30.0)
		var came: bool = await _wait_until(func(): return fleets.fleets.values().any(func(x): return x.taken), 10.0)
		main.target_nearest()
		print("tour: attacked %s, msg '%s'" % [came, main.msg])
		await _wait(4.0)
		main.target_nearest()
		await _wait(0.1)
		await _shot("s04_pirates")
		var h0: float = main.hull
		await _wait(12.0)
		print("tour: after 12 s of it, hull %.0f -> %.0f" % [h0, main.hull])
		await _shot("s05_under_fire")
		if main.landed.is_empty():
			main._damage_player(99999.0)
		await _wait(0.4)
		print("tour: shot down, landed at %s, taken fleets left %d" % [main.landed.get("name", "-"), fleets.fleets.values().filter(func(x): return x.taken).size()])
		await _shot("s06_pod")
		main.take_off()
		await _wait(1.0)

	# One of the simulation's own battles: they last a few seconds here, so be quick.
	for tries in 150:
		var fight := {}
		for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, false):
			if t.battle >= 0 and (fight.is_empty() or t.ships.size() > fight.ships.size()):
				fight = t
		if not fight.is_empty() and fight.ships.size() > 2:
			var p: Vector3 = Galaxy.to_world(fight.position)
			_teleport(p + Vector3(900, 100, 900), Vector3(-1, 0, -1), 0.0)
			fleets._poll = 0.0
			await get_tree().process_frame
			await get_tree().process_frame
			for f in fleets.fleets.values():
				if f.info.battle == fight.battle and fleets._on_screen(f):
					_teleport(fleets._centre(f) + Vector3(600, 150, 600), Vector3(-1, -0.15, -1), 0.0)
					break
			# Frame times before any screenshot, which takes a while to save.
			var frames: Array = []
			var last := Time.get_ticks_usec()
			while frames.size() < 90:
				await get_tree().process_frame
				frames.append((Time.get_ticks_usec() - last) / 1000.0)
				last = Time.get_ticks_usec()
			frames.sort()
			print("tour: %d ships about, frame ms: middle %.1f, 95 in 100 under %.1f, worst %.1f" % [main.space_world.combat.ships.size(), frames[45], frames[85], frames[-1]])
			for i in 3:
				await _wait(1.0)
				print("tour: battle of %s, day %d: %s, %d rounds in the air" % [fight.name, Galaxy.day(), fleets.fleets.values().filter(
					func(f): return f.info.battle == fight.battle).map(func(f): return "%d ships of %s, side %d, shown %s" % [f.recs.size(), f.info.name, f.info.side, fleets._on_screen(f)]), main.space_world.combat.rounds.size()])
				await _shot("s07_battle%d" % i)
			break
		Galaxy.sim.advance_game_seconds(3600)
		await get_tree().process_frame


## The simulation's travellers on the Lattice, and everyone on the map.
func _traffic_part() -> void:
	var gw: Transform3D = Galaxy.start.gate.world
	main.fuel = main.flight.cls.fuel
	_teleport(gw.origin + gw.basis.z * 300.0, -gw.basis.z, 35.0)
	main.input_override = {"thrust": 1.0}
	await _wait_until(func(): return main.mode == 1, 30.0)
	main.input_override = {"thrust": 0.0}
	main.toggle_dock()
	var most := 0
	for i in 4:
		await _wait(5.0)
		most = maxi(most, main.highway.npcs.size())
		await _shot("s1%d_lattice" % i)
	for n in main.highway.npcs:
		if n.dir == main.hw_d and (n.u - main.hw_u) * n.dir > 60.0 and (n.u - main.hw_u) * n.dir < 400.0:
			main.following = n.who
			main.following_name = n.trip.info.name
	await _wait(0.2)
	await _shot("s14_following")
	print("tour: following '%s'" % [main.hud.left_lines[-1][0]])
	var speeds: Array = main.highway.npcs.map(func(n): return roundi(n.cur))
	print("tour: lattice %d ships in sight at most, speeds %s, fps %d" % [most, speeds, Engine.get_frames_per_second()])
	main.toggle_map()
	main.map_screen.show_ships = true
	main.map_screen._poll = 0.0
	await _wait(1.5)
	await _shot("s08_map_ships")


func _hop_part() -> void:
	# Take a hop lane (jump to one if this sector has none).
	var hop_gate := {}
	for g in Galaxy.gates:
		if g.kind != "hop_in":
			continue
		# The approach starts 500 m back; skip lanes where a planet is in the way.
		var gw: Transform3D = g.world
		if not Galaxy._segment_clear(gw.origin + gw.basis.z * 500.0, gw.origin):
			continue
		if hop_gate.is_empty() or g.sector == main.space_world.current:
			hop_gate = g
	main.space_world.set_current_sector(hop_gate.sector)
	var xf: Transform3D = main.space_world.gate_local(hop_gate)
	main.flight.place(xf.origin + xf.basis.z * 500.0, -xf.basis.z, 35.0)
	main.input_override = {"thrust": 1.0}
	await _wait(2.0)
	await _shot("08_hop_approach")
	await _wait_until(func(): return main.mode == 2, 60.0)
	main.input_override = {"thrust": 0.0, "mouse": Vector2(40, 12)}   # the mouse doesn't turn the view here
	await _wait(3.5)
	print("tour: the mouse moved all through the hop, and the view turned by %s" % main.look)
	await _shot("09_hop_ride")
	main.input_override = {"thrust": 1.0}
	await _wait_until(func(): return main.mode == 0, 120.0)
	await _wait(1.0)
	await _shot("10_hop_arrived")
	# A gate from behind, a Lattice exit from both sides, and what a hard turn does to the speed meter.
	main.input_override = {"thrust": 0.0}
	xf = hop_gate.world
	_teleport(xf.origin - xf.basis.z * 420.0 + xf.basis.x * 60.0, xf.basis.z, 0.0)
	await _wait(0.6)
	await _shot("11_gate_back")
	for g in Galaxy.gates:
		if g.kind == "off":
			xf = g.world
			_teleport(xf.origin - xf.basis.z * 420.0 + xf.basis.x * 60.0, xf.basis.z, 0.0)
			await _wait(0.6)
			await _shot("12_exit_front")
			_teleport(xf.origin + xf.basis.z * 420.0 + xf.basis.x * 60.0, -xf.basis.z, 0.0)
			await _wait(0.6)
			await _shot("13_exit_back")
			break
	main.switch_ship(Hulls.of(Hulls.GUNBOAT))
	var b: Dictionary = Galaxy.bodies[0]
	_teleport(b.world + Vector3((b.radius as float) + 1500.0, 0, 0), Vector3.LEFT, main.flight.cls.max_speed)
	await _wait(0.3)
	await _shot("14_planet")
	main.input_override = {"thrust": 0.0, "mouse": Vector2(60, 0)}
	await _wait(1.6)
	await _shot("15_turning")
	main.input_override = {"thrust": 0.0}
	await _wait(3.0)
	await _shot("16_straight_again")


## The lanes to planets off the Lattice (WLD-26): on the map, taken both ways, and who else is using them. And haulers at a gate, which
## they pass by.
func _edge_part() -> void:
	var lane := {}
	for k in Galaxy.edge_lanes:
		var l: Dictionary = Galaxy.edge_lanes[k]
		if k.y == 0 and not l.is_empty() and Galaxy._segment_clear(l.entry - l.dir * 900.0, l.entry) \
				and (lane.is_empty() or l.to.world.distance_to(Galaxy.start.pos) < lane.to.world.distance_to(Galaxy.start.pos)):
			lane = l
	var back: Dictionary = Galaxy.edge_lanes[Vector2i(lane.to.id, 1)]
	main.input_override = {"thrust": 0.0}
	main.switch_ship(Hulls.of(Hulls.HAULER))
	main.toggle_map()
	await _wait(0.4)
	main.map_screen.frame([Galaxy.sector_center(lane.to.sector) - Vector3.ONE * 20000.0, Galaxy.sector_center(lane.to.sector) + Vector3.ONE * 20000.0])
	await _wait(0.3)
	await _shot("edge_01_map")
	main.map_screen.zoom_by(3.0, main.map_screen._at(lane.to.world))
	await _wait(0.3)
	await _shot("edge_02_map_close")
	main.toggle_map()
	for l in [lane, back]:
		var way := "in" if l == lane else "out"
		_teleport((l.entry as Vector3) - (l.dir as Vector3) * 800.0 + Vector3.UP * 60.0, l.dir, 0.0)
		await _wait(1.0)
		await _shot("edge_03_%s_gate" % way)
		_teleport((l.entry as Vector3) - (l.dir as Vector3) * 400.0, l.dir, 35.0)
		main.input_override = {"thrust": 1.0}
		var went := await _wait_until(func(): return main.mode == main.Mode.HOP, 60.0)
		var from: String = main.msg
		await _wait(1.0)
		await _shot("edge_04_%s_ride" % way)
		var there := await _wait_until(func(): return main.mode == main.Mode.SPACE, 120.0)
		print("tour: lane %s %s, %.0f m: went %s '%s', arrived %s '%s', %.0f m from the end" % [way, l.to.name, l.length, went, from, there, main.msg,
			(main.space_world.center + main.flight.pos).distance_to(l.exit)])
		main.input_override = {"thrust": 0.0}
		await _wait(1.0)
		await _shot("edge_05_%s_arrived" % way)
	# Everyone else: some at a lane from the edge, and some at a gate that they don't go through.
	var fleets: Fleets = main.space_world.fleets
	for at_gate in [false, true]:
		var shown := 0
		for day in 40:
			for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, false):
				if shown >= 3 or t.army >= 0 or t.battle >= 0 or t.wait > 0:
					continue
				var k: float = clampf((Galaxy.sim.clock() - t.depart) / maxf(1.0, t.arrive - t.depart), 0.0, 1.0)
				var node: int = t.to.node if t.to.node >= 0 else t.from.node if t.from.node >= 0 else t.gate
				if node < 0 or Galaxy.mouths.has(node) == at_gate or (at_gate and (t.to.node < 0 or t.to.road or k < 0.5)) or k > 0.9:
					continue
				_teleport(Galaxy.to_world(t.position) + Vector3(0, 900, 0), Vector3.FORWARD, 0.0)
				await _wait(1.0)
				var f: Dictionary = fleets.fleets.get(str(t.leader), {})
				if f.is_empty() or not fleets._on_screen(f):
					continue
				shown += 1
				var pts: Array = Array(f.pts)
				var frame := INF
				for i in range(1, pts.size()):
					for g in Galaxy.gates:
						if g.kind in ["on", "off"]:
							frame = minf(frame, Galaxy._seg_dist(g.world.origin, pts[i - 1], pts[i]))
				var lead: Dictionary = f.recs[0].ship if not f.recs[0].ship.is_empty() else fleets._any_ship(f)
				var from: Vector3 = (lead.pos as Vector3) - (lead.dir as Vector3) * 260.0 + Vector3.UP * 90.0
				_teleport(from, lead.dir, 0.0)
				await _wait(0.5)
				await _shot("edge_%s_%d" % ["08_past_gate" if at_gate else "07_others", shown])
				print("tour: %s, a %s, kind %d, outbound %s, %.2f to %.2f of the lane, way of %.0f m in %.0f s, nearest a Lattice gate's middle %.0f m" % [
					t.name, lead.hull.name, t.kind, t.outbound, t.lane_from, t.lane_to, f.len, f.times[-1] - f.t0, frame])
			if shown >= 3:
				break
			Galaxy.sim.advance_game_seconds(21600)
			await _wait(0.1)
		print("tour: %d %s" % [shown, "by a gate" if at_gate else "at a lane from the edge"])


## Convoys on their way and setting down, and the reticle on one of their ships.
func _convoys_part() -> void:
	var fleets: Fleets = main.space_world.fleets
	main.input_override = {"thrust": 0.0}
	main.switch_ship(Hulls.of(Hulls.SHUTTLE))
	await _wait(0.6)
	var shown := 0
	var tried := 0
	var inside := 0
	for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, false):
		if shown >= 4 or tried >= 24:
			break
		var landing: bool = shown == 3
		if t.battle >= 0 or t.wait > 0 or t.pirate or t.ships.size() < (4 if shown < 3 else 2) or t.kind != 0 or (landing and t.to.planet < 0):
			continue
		var k: float = clampf((Galaxy.sim.clock() - t.depart) / maxf(1.0, t.arrive - t.depart), 0.0, 1.0)
		if (k < 0.75 or k > 0.95 if landing else k > 0.7) or (shown < 2 and not t.ships.any(func(s): return Hulls.trades(s["class"]))):
			continue
		tried += 1
		_teleport(Galaxy.to_world(t.position) + Vector3(0, 900, 0), Vector3.FORWARD, 0.0)
		await _wait(1.0)
		var key: String = "a%d" % t.army if t.army >= 0 else str(t.leader)
		var f: Dictionary = fleets.fleets.get(key, {})
		if f.is_empty() or not fleets._on_screen(f):
			continue
		if landing:
			await _wait_until(func(): return f.gone or f.len - f.s < 120.0, 40.0)
		else:
			await _wait(4.0)
		if not fleets._on_screen(f):
			continue
		shown += 1
		var lead: Dictionary = f.recs[0].ship if not f.recs[0].ship.is_empty() else fleets._any_ship(f)
		var side: Vector3 = (lead.dir as Vector3).cross(Vector3.UP).normalized()
		var back: float = 60.0 * f.recs.size()
		var from: Vector3 = (lead.pos as Vector3) - (lead.dir as Vector3) * back + side * (260.0 + back) + Vector3.UP * 130.0
		_teleport(from, ((lead.pos as Vector3) - (lead.dir as Vector3) * back * 0.6 - from).normalized(), 0.0)
		await _wait(0.4)
		main.flight.aim_at(_angles_to(from, lead.pos).x, _angles_to(from, lead.pos).y)
		await _wait(0.1)
		await _shot("w0%d_convoy%s" % [shown, "_landing" if landing else ""])
		print("tour: convoy %s, %s, lead %s, hover '%s'" % [t.name, f.recs.map(func(r): return Hulls.of(r.cls).name), lead.hull.name, main.hud.hover.get("name", "")])
		if main.hover_id != "":
			var want: String = main.hover_id
			main.cycle_target()
			await _wait(0.1)
			print("tour: Tab takes the one under the reticle: %s" % [main.target_id == want])
			await _shot("w1%d_target" % shown)
	# Everyone about, for a while: nobody is ever inside a planet.
	var t0: float = main.elapsed
	while main.elapsed - t0 < 25.0:
		await _wait(0.1)
		for s in main.space_world.combat.ships:
			if Galaxy.clearance(s.pos) < 0.0:
				inside += 1
	print("tour: %d ships seen, %d times inside a planet, fps %d" % [main.space_world.combat.ships.size(), inside, Engine.get_frames_per_second()])


## Yaw and pitch that point from a to b.
func _angles_to(a: Vector3, b: Vector3) -> Vector2:
	var d := (b - a).normalized()
	return Vector2(atan2(-d.x, -d.z), asin(clampf(d.y, -1.0, 1.0)))


## The newest target drone, or a test ship.
func _drone() -> Dictionary:
	var ships: Array = main.space_world.combat.ships
	for i in range(ships.size() - 1, -1, -1):
		if ships[i].kind != "sim":
			return ships[i]
	return {}


func _combat_part() -> void:
	var combat: Combat = main.space_world.combat
	# The start is at a Lattice gate; face away from it so drifting doesn't carry us in.
	main.flight.place(main.flight.pos, -main.flight.forward(), 25.0)
	main.input_override = {"thrust": 0.0}
	main.switch_ship(Hulls.of(Hulls.GUNBOAT))
	await _shot("c01_start_speed_meter")
	main.spawn_test_ship(KEY_P)
	await _wait(1.5)
	await _shot("c02_drone_pilot_view")
	main.target_nearest()
	print("tour: R -> %s  (contacts %d, in combat %s)" % [main.target().get("name", "-"), main.contacts.size(), main.in_combat()])
	main.target_nearest()
	print("tour: R again -> %s" % main.target().get("name", "-"))
	main.cycle_target()
	print("tour: Tab -> %s" % main.target().get("name", "-"))
	while not main.target().get("id", "").begins_with("c"):
		main.cycle_target()
	await _wait(0.2)
	await _shot("c02b_target_drone")

	# Turret on the drone.
	main.to_turret()
	var t0: float = main.elapsed
	while main.elapsed - t0 < 3.0 and not _drone().is_empty():
		var tgt: Vector3 = _drone().pos
		var ang := _angles_to(main._to_world(main.ship.transform * Hulls.gunner_eye(main.flight.cls)), tgt)
		main.turret_yaw = ang.x
		main.turret_pitch = ang.y
		main.input_override = {"thrust": 0.0, "fire": true}
		await _wait(0.05)
	await _shot("c03_turret_cannon")
	main.input_override = {"thrust": 0.0, "alt": true}
	await _wait(0.1)
	main.input_override = {"thrust": 0.0}
	await _wait(0.8)
	await _shot("c04_turret_blocker")

	# From the gunner's seat the radar turns with the turret, and the ship's own mark with the ship: looking to starboard, it points left.
	main.turret_yaw = main.flight.yaw - PI * 0.5
	main.turret_pitch = 0.0
	await _wait(0.3)
	var mark: Vector2 = main.hud.radar.nose
	print("tour: the gunner looks to starboard, and the radar has the ship heading %s  (%s)" % [mark.snapped(Vector2(0.01, 0.01)), "ok" if mark.distance_to(Vector2.LEFT) < 0.1 else "WRONG: it should be to the left"])
	await _shot("c04b_radar_with_turret")
	# Missile at the drone (spawn a fresh one if the cannon killed it). It leaves the way the turret faces, not the ship.
	if _drone().is_empty():
		main.spawn_test_ship(KEY_P)
		await _wait(0.5)
	var drone_at := _angles_to(main._to_world(main.ship.transform * Hulls.gunner_eye(main.flight.cls)), _drone().pos)
	main.turret_yaw = drone_at.x
	main.turret_pitch = drone_at.y
	var faced: Vector3 = main._turret_dir()
	main.fire_missile()
	var leaves: Vector3 = -Combat.missile_basis(combat.player_missile).z
	print("tour: the missile leaves %.1f degrees off the turret and %.1f off the bow  (%s)" % [rad_to_deg(leaves.angle_to(faced)), rad_to_deg(leaves.angle_to(main.flight.forward())),
		"ok" if leaves.angle_to(faced) < 0.02 else "WRONG: it should leave the way the turret faces"])
	await _wait(0.6)
	await _shot("c05_missile_launch")
	Combat.dodge_guided(main.space_world.combat.player_missile, -1)
	await _wait(0.3)
	await _shot("c06_missile_dodge")
	t0 = main.elapsed
	while main.station == 2 and main.elapsed - t0 < 12.0:
		var m: Dictionary = combat.player_missile
		if not m.is_empty() and not _drone().is_empty():
			var ang := _angles_to(m.pos, _drone().pos)
			m.aim_yaw = ang.x
			m.aim_pitch = ang.y
		main.input_override = {"thrust": 0.0, "boost": main.elapsed - t0 > 1.0}
		await _wait(0.05)
		if main.elapsed - t0 > 1.4 and main.elapsed - t0 < 1.5:
			await _shot("c07_missile_boost")
	await _shot("c08_missile_result")

	# Detonate beside a fresh drone rather than hitting it.
	await _wait_until(func(): return main.missile_cd <= 0.0 and main.station == 0, 10.0)
	main.spawn_test_ship(KEY_P)
	await _wait(0.3)
	var drone: Dictionary = combat.ships[-1]
	main.fire_missile()
	t0 = main.elapsed
	while main.station == 2 and main.elapsed - t0 < 10.0 and not combat.player_missile.is_empty():
		var m: Dictionary = combat.player_missile
		var aim: Vector3 = (drone.pos as Vector3) + Vector3.UP * 40.0
		var ang := _angles_to(m.pos, aim)
		m.aim_yaw = ang.x
		m.aim_pitch = ang.y
		main.input_override = {"thrust": 0.0}
		if (m.pos as Vector3).distance_to(drone.pos) < 58.0:
			await _shot("c08b_before_detonate")
			combat.detonate_player_missile()
			print("tour: detonated, drone hp %.0f / %.0f  msg=%s" % [drone.hp, drone.max_hp, main.msg])
			await _wait(0.15)
			await _shot("c08c_detonation")
			break
		await _wait(0.02)

	# A hostile freighter that fires its missile soon.
	main.input_override = {"thrust": 0.0}
	main.spawn_test_ship(KEY_O)
	var fr: Dictionary = combat.ships[-1]
	fr.ai.missile_at = 2.0
	await _wait_until(func(): return not combat.incoming_missiles().is_empty(), 20.0)
	await _wait(1.0)
	main.target_nearest()
	print("tour: in combat %s, R -> %s" % [main.in_combat(), main.target().get("name", "-")])
	await _wait(0.1)
	await _shot("c09_missile_warning")
	main.to_turret()
	t0 = main.elapsed
	var blocked := false
	while main.elapsed - t0 < 8.0 and not combat.incoming_missiles().is_empty():
		var em: Dictionary = combat.incoming_missiles()[0]
		var ang := _angles_to(main._to_world(main.ship.transform * Hulls.gunner_eye(main.flight.cls)), em.pos)
		main.turret_yaw = ang.x
		main.turret_pitch = ang.y
		var near: bool = (em.pos as Vector3).distance_to(main._to_world(main.flight.pos)) < 700.0
		main.input_override = {"thrust": 0.0, "fire": true, "alt": near and not blocked}
		if near and not blocked:
			blocked = true
			await _wait(0.1)
			await _shot("c10_turret_vs_missile")
		await _wait(0.05)
	await _shot("c11_after_defence")

	# Fighter against fighter.
	main.input_override = {"thrust": 1.0}
	main.to_pilot()
	main.switch_ship(Hulls.of(Hulls.GUNBOAT))
	main.spawn_test_ship(KEY_I)
	await _wait(6.0)
	await _shot("c12_fighter_incoming")
	t0 = main.elapsed
	while main.elapsed - t0 < 4.0:
		var ships: Array = combat.ships
		var tgt: Dictionary = {}
		for sh in ships:
			if sh.kind == "fighter":
				tgt = sh
		if tgt.is_empty():
			break
		var ang := _angles_to(main._to_world(main.flight.pos), tgt.pos)
		main.flight.aim_at(ang.x, ang.y)
		main.input_override = {"thrust": 1.0, "fire": true, "alt": true}
		await _wait(0.05)
		if main.elapsed - t0 > 2.0 and main.elapsed - t0 < 2.06:
			await _shot("c13_fighter_guns_laser")
	await _shot("c14_end")


## Free flight through junction gates: an off-ramp's onto the road that ends there, then a road's end.
func _jct_free_part() -> void:
	main.input_override = {"thrust": 1.0}
	await _wait_until(func(): return main.mode == 1, 60.0)
	for step in 2:
		var g: Dictionary = {}
		for jg in Galaxy.net.jct_gates:
			if jg.depart and ((step == 0 and jg.has("link")) or (step == 1 and jg.has("terminal") and jg.terminal.left)):
				g = jg
				break
		var xf: Transform3D = g.hw
		main.flight.place(xf.origin + xf.basis.z * 150.0 - Vector3.UP * (xf.origin.y - 20.0), -xf.basis.z, 35.0)
		var road: int = g.pair.road
		main.hw_road = g.road
		main.hw_d = g.d
		main.hw_dv = g.d
		main.hw_u = Galaxy.road_track(g.road).project(main.flight.pos, g.u, 8)
		main.input_override = {"thrust": 1.0}
		await _wait(1.0)
		await _shot("j%d_before" % (step * 2 + 1))
		await _wait_until(func(): return main.hw_road == road, 20.0)
		print("tour: jct free step %d -> road %d  msg=%s" % [step, main.hw_road, main.msg])
		await _wait(1.2)
		await _shot("j%d_after" % (step * 2 + 2))


## Docked, up to an exit and up to a junction on the same road: what tells them apart.
func _forks_part() -> void:
	main.input_override = {"thrust": 1.0}
	await _wait_until(func(): return main.mode == 1, 60.0)
	main.input_override = {"thrust": 0.0}
	main.toggle_dock()
	await _wait(3.0)
	for kind in ["off", "jct_off"]:
		for l in Galaxy.roads[Galaxy.net.joins[0].road].links:
			if l.kind != kind:
				continue
			_dock_at(l.road, l.from.d, l.from.u - l.from.d * 420.0)
			await _wait(1.0)
			await _shot("f_%s_ahead" % kind)
			for i in 3:
				main.drive.change_lane(1)
			await _wait_until(func(): return not main.drive.on_road and main.drive.s > 130.0, 30.0)
			await _shot("f_%s_ramp" % kind)
			break
	var end := _road_end()
	_dock_at(end.road, end.d, end.u - end.d * 260.0)
	await _wait(1.0)
	await _shot("f_road_end")


## Deepest overlap between any two ships in open space, player included.
func _space_overlap() -> float:
	var caps: Array = [SpaceFlight.capsule(main.flight.cls, main._to_world(main.flight.pos), main.flight.forward())]
	for s in main.space_world.combat.ships:
		caps.append(SpaceFlight.capsule(s.hull, s.pos, s.dir))
	var worst := 0.0
	for i in caps.size():
		for j in range(i + 1, caps.size()):
			worst = maxf(worst, SpaceFlight.capsule_push(caps[i], caps[j]).length())
	return worst


## Deepest overlap on the Lattice between the docked player and traffic, or traffic itself.
func _lattice_overlap() -> float:
	var caps: Array = [SpaceFlight.capsule(main.flight.cls, main.ship.position, -main.ship.basis.z)]
	for n in main.highway.npcs:
		caps.append(SpaceFlight.capsule(n.hull, n.node.position, -n.node.basis.z))
	var worst := 0.0
	_overlap_who = ""
	for i in caps.size():
		for j in range(i + 1, caps.size()):
			var by := SpaceFlight.capsule_push(caps[i], caps[j]).length()
			if by > worst:
				worst = by
				var a: Dictionary = main.highway.npcs[j - 1]
				_overlap_who = "%s lane %d lat %.0f shift %.0f with %s" % [a.hull.name, a.lane, a.lat, a.shift, "the player lat %.0f" % main.drive.lat if i == 0 else
					"%s lane %d lat %.0f shift %.0f" % [main.highway.npcs[i - 1].hull.name, main.highway.npcs[i - 1].lane, main.highway.npcs[i - 1].lat, main.highway.npcs[i - 1].shift]]
	return worst


var _overlap_who := ""


## Ships forced into each other in open space, then docked Lattice traffic at 4x speed.
func _collide_part() -> void:
	var combat: Combat = main.space_world.combat
	main.flight.place(main.flight.pos, -main.flight.forward(), 10.0)
	main.input_override = {"thrust": 0.0}
	var here: Vector3 = main._to_world(main.flight.pos)
	for i in 6:
		combat.spawn_dummy(here + main.flight.forward() * (60.0 + 30.0 * i), Hulls.of(Hulls.FREIGHTER).max_speed)
	await get_tree().process_frame
	print("tour: collide spawn overlap %.1f m" % _space_overlap())
	var worst := 0.0
	var t0: float = main.elapsed
	while main.elapsed - t0 < 6.0:
		await get_tree().process_frame
		worst = maxf(worst, _space_overlap())
	print("tour: collide open space worst overlap after the first frame %.1f m" % worst)
	await _shot("k1_open_space")

	# Ram a stationary ship: the player bounces off it as off a planet, and it's knocked away.
	var start_world: Vector3 = main._to_world(main.flight.pos)
	var start_fwd: Vector3 = main.flight.forward()
	for sh in combat.ships.duplicate():
		combat._damage_ship(sh, 99999.0)
	here = main._to_world(main.flight.pos)
	var ahead: Vector3 = main.flight.forward()
	combat.spawn_dummy(here + ahead * 160.0, 0.0)
	var drone: Dictionary = combat.ships[-1]
	drone.speed = 0.0
	drone.dir = ahead
	main.flight.place(main.flight.pos, ahead, 35.0)
	main.input_override = {"thrust": 1.0}
	var fwd_min := 99.0
	var knocked := 0.0
	t0 = main.elapsed
	while main.elapsed - t0 < 6.0:
		await get_tree().process_frame
		fwd_min = minf(fwd_min, main.flight.velocity.dot(ahead))
		knocked = maxf(knocked, (drone.knock as Vector3).length())
	print("tour: collide ram at 35 m/s -> lowest forward speed %.1f m/s (negative = bounced back), drone knocked up to %.1f m/s" % [fwd_min, knocked])
	main.input_override = {"thrust": 0.0}
	await _shot("k1b_rammed")
	_teleport(start_world, start_fwd, 10.0)

	main.input_override = {"thrust": 1.0}
	main.flight.place(main.flight.pos, main.flight.forward() * -1.0, 30.0)
	await _wait_until(func(): return main.mode == 1, 60.0)
	main.input_override = {"thrust": 0.0}
	main.toggle_dock()
	main.fuel = 100000.0   # 90 s at 4x is further than a tank goes
	Engine.time_scale = 4.0
	worst = 0.0
	var samples := 0
	var bad := 0
	t0 = main.elapsed
	while main.elapsed - t0 < 90.0 and main.mode == 1:
		await get_tree().process_frame
		if main.docked and main.drive.on_road:
			var o := _lattice_overlap()
			worst = maxf(worst, o)
			samples += 1
			bad += int(o > 2.0)
			if o > 2.0 and bad % 5 == 1:
				print("tour: overlap %.1f m, %s" % [o, _overlap_who])
			if int(main.elapsed - t0) % 20 == 0 and samples % 30 == 0:
				main.drive.change_lane(1 if randf() < 0.5 else -1)
	Engine.time_scale = 1.0
	print("tour: collide lattice %d samples, %d with overlap > 2 m, worst %.1f m, traffic now %d, %.0f s, mode %d, fps %d" % [samples, bad, worst, main.highway.npcs.size(),
		main.elapsed - t0, main.mode, Engine.get_frames_per_second()])
	await _shot("k2_lattice")


# --- Landing, fuel, asteroids ---------------------------------------------------------------

func _teleport(world: Vector3, face: Vector3, speed: float) -> void:
	main.space_world.set_current_sector(Galaxy.hex_of(world))
	main.flight.place(world - main.space_world.center, face.normalized(), speed)


## Puts in at a planet, wherever the ship is.
## Answering a ship on the channel (DLG-5): one too far off for sensors is marked until it's near enough to be the target, and one that
## calls for help from a fight near by is the target at once.
## Looking round without steering: V held, and G in a ship with no turret.
func _look_part() -> void:
	var was: int = main.flight.cls.sim_class
	main.test_ship(Hulls.FIGHTER)
	main.input_override = {"thrust": 0.0}
	await _wait(0.5)
	var heading: Vector3 = main.flight.forward()
	main.input_override = {"look": true, "mouse": Vector2(-50, 8)}
	await _wait(0.4)
	main.input_override = {"look": true}
	await _shot("07b_looking_round")
	print("tour: V: looking %s round in space, and turned %.1f degrees by it" % [main.look, rad_to_deg(heading.angle_to(main.flight.forward()))])
	main.input_override = {"thrust": 0.0}
	await _wait(1.5)
	main.to_turret()
	main.input_override = {"mouse": Vector2(-50, -40)}
	await _wait(0.6)
	main.input_override = {"thrust": 0.0}
	await _wait(1.5)
	await _shot("07c_look_mode")
	print("tour: G: looking %s, view %.0f degrees up, turned %.1f degrees by it, target under the crosshair '%s'" % [main.look, rad_to_deg(asin(-main.camera.basis.z.y)),
		rad_to_deg(heading.angle_to(main.flight.forward())), main.hover_id])
	main.input_override = {"mouse": Vector2(0, 60)}
	await _wait(1.0)
	print("tour: and %.0f degrees down" % rad_to_deg(asin(main.camera.basis.z.y)))
	main.to_pilot()
	main.input_override = {"thrust": 0.0}
	await _wait(1.5)
	print("tour: T: looking %s, crosshair %s" % [main.look, main.hud.crosshair])
	main.test_ship(Hulls.GUNBOAT)
	main.to_turret()
	await _wait(0.2)
	print("tour: G in a gunboat: at the turret %s, looking around %s" % [main.station == 1, main.looking])
	main.to_pilot()
	main.test_ship(was)
	await _wait(0.5)


func _answer_part() -> void:
	main.input_override = {"thrust": 0.0}
	var board: Board = main.board
	var far := {}
	for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, false):
		if t.army < 0 and t.battle < 0 and not t.pirate and t.leader != Galaxy.player_id and t.arrive - Galaxy.sim.clock() > 86400.0 * 2:
			far = t
			break
	var at := Vector3(far.position.x, 0.0, far.position.y) * Galaxy.WIDTH
	_teleport(space_clear(at + Vector3(9000.0, 300.0, 0.0)), Vector3.RIGHT, 0.0)
	await _wait(2.0)
	await _answer_as(far.leader)
	await _wait(0.5)
	print("tour: %s answered from afar: target '%s', hailed %s, marked %s" % [far.name, main.target().get("name", ""), main.hailed, main.hud.markers.filter(func(m): return far.name in m.text)])
	await _shot("answer_01_afar")
	_teleport(main.space_world.fleets.whereabouts(far.leader).pos + Vector3(900.0, 150.0, 0.0), Vector3.LEFT, 0.0)
	await _wait_until(func(): return main.hailed.is_empty(), 6.0)
	print("tour: up close: target '%s', hailed %s" % [main.target().get("name", ""), main.hailed])
	await _shot("answer_02_near")
	# Somebody set upon near by.
	var here: Vector3 = main._to_world(main.flight.pos)
	main.target_id = ""
	main.following = ""
	var b := _set_to(here + Vector3(-2500.0, 0.0, 0.0))
	await _wait(1.5)
	var victim := {}
	for t in Galaxy.sim.travellers(Vector2(here.x, here.z) / Galaxy.WIDTH, 1.0, false):
		if t.battle == b and t.side == 1:
			victim = t
	print("tour: battle %d, on %s" % [b, victim.get("name", "nobody")])
	if not victim.is_empty():
		await _answer_as(victim.leader)
		await _wait(0.5)
		print("tour: they called: target '%s', hostile %s, hailed %s" % [main.target().get("name", ""), main.target().get("hostile", "-"), main.hailed])
		await _shot("answer_03_attacked")


## Who's about where nobody lives (TRD-15), the radar by a port, a gate with raiders at it (WLD-9), and sectors on the map.
func _wild_part() -> void:
	main.input_override = {"thrust": 0.0}
	var ambient: Ambient = main.space_world.ambient
	var home: Dictionary = Galaxy.bodies[Galaxy.home]
	var busy: Dictionary = home
	for b in Galaxy.bodies:
		if Galaxy.sim.planet(b.id).population > Galaxy.sim.planet(busy.id).population:
			busy = b
	_teleport(space_clear((busy.world as Vector3) + Vector3((busy.radius as float) + 1800.0, 200.0, 0.0)), Vector3.LEFT, 0.0)
	await _wait(5.0)
	await _shot("wild_01_radar_by_a_port")
	# Nobody's space, a long way from anyone.
	var best := {}
	for c in Galaxy.sectors:
		var at: Vector3 = Galaxy.sectors[c].center
		var a: Dictionary = Galaxy.sim.area(Vector2(at.x, at.z) / Galaxy.WIDTH)
		if a.holder == -1 and Galaxy.sectors[c].bodies.is_empty() and (best.is_empty() or at.distance_to(home.world) < best.far):
			best = {"at": at, "far": at.distance_to(home.world)}
	_teleport(space_clear((best.at as Vector3) + Vector3(0.0, 200.0, 0.0)), Vector3.RIGHT, 0.0)
	await _wait(1.5)
	ambient._quiet = 1000.0
	print("tour: in the wild: %s; lawless %.2f" % [ambient.area, ambient.lawless()])
	var me: Vector3 = main._to_world(main.flight.pos)
	var t: Dictionary = ambient.passing(me)
	print("tour: passing: %s to %s, %d ships" % [t.get("name", "nobody"), t.get("to", "-"), t.get("ships", []).size()])
	var p: Dictionary = ambient.prowlers(me)
	print("tour: prowling: %d ships, hostile %s" % [p.get("ships", []).size(), p.get("hostile", "-")])
	if not p.is_empty():
		p.mind = true
		p.way = [me]
		main.target_id = "c%d" % p.ships[0].id
		await _wait(3.0)
		await _shot("wild_02_prowlers")
		for g in ambient.groups.duplicate():   # nobody else for them to go for
			if g != p:
				for s in g.ships:
					main.space_world.combat.remove_ship(s)
				ambient.groups.erase(g)
		while p.ships.size() > 1:
			main.space_world.combat.remove_ship(p.ships.pop_back())
		ambient._quiet = 0.0
		var came := await _wait_until(func(): return p.hostile, 40.0)
		print("tour: they came for the player: %s, at %.0f m; '%s'" % [came, (p.ships[0].pos as Vector3).distance_to(me) if not p.ships.is_empty() else -1.0, main.msg])
		await _shot("wild_03_seen")
	ambient.clear()
	ambient._quiet = 1000.0
	# A gate with raiders at it.
	var site := -1
	for day in 60:
		for n in Galaxy.sim.dark_gates():
			if site < 0 and Galaxy.lanes_at(Galaxy.node_site[n]) > 0:
				site = Galaxy.node_site[n]
		if site >= 0:
			break
		Galaxy.sim.advance_game_seconds(21600)
	if site < 0:
		print("tour: no gate went dark in fifteen days")
	else:
		var lane := {}
		for k in Galaxy.gate_lanes:
			if k.x == site and k.z == 1 and not Galaxy.gate_lanes[k].is_empty():
				lane = Galaxy.gate_lanes[k]
		_teleport((lane.entry as Vector3) - (lane.dir as Vector3) * 500.0, lane.dir, 0.0)
		await _wait(1.5)
		await _shot("wild_04_dark_lane")
		main.input_override = {"thrust": 1.0}
		var crossed := await _wait_until(func(): return "dark" in main.msg or main.mode == main.Mode.HOP, 40.0)
		print("tour: dark %s, flew at %s: %s, mode %d, '%s'" % [Galaxy.lane_dark(lane), lane.to.name, crossed, main.mode, main.msg])
		await _shot("wild_05_would_not_take_it")
		main.input_override = {"thrust": 0.0}
		# Seeing off the raiders lights it again. They hold station by the gate, and may be after the player already.
		var there: Vector3 = Galaxy.net.sites[site].pos
		_teleport(space_clear(there + Vector3(0.0, 500.0, 2500.0)), Vector3.FORWARD, 0.0)
		await _wait(4.0)
		var raiders: Array = Galaxy.sim.travellers(Vector2(there.x, there.z) / Galaxy.WIDTH, 0.3, false).filter(func(r): return r.leader >= 0 and Galaxy.sim.character(r.leader).activity == "raiding")
		print("tour: by the gate: %s" % [raiders.map(func(r): return "%s, pirate %s, taken %s" % [r.name, r.pirate, main.space_world.fleets.fleets.values().any(func(f): return f.leader == r.leader and f.taken)])])
		await _shot("wild_06_at_the_gate")
		for s in main.space_world.combat.ships.duplicate():
			if s.kind == "sim" and s.crew == main.space_world.fleets and raiders.any(func(r): return s.crew.fleets.get(s.fleet, {}).get("leader", -1) == r.leader):
				main.space_world.combat._damage_ship(s, 1e6)
				print("tour: shot down %s" % s.crew.name_of(s))
		var lit := await _wait_until(func(): return not Galaxy.lane_dark(lane), 40.0)
		print("tour: with them gone, lit again: %s" % lit)
		_teleport((lane.entry as Vector3) - (lane.dir as Vector3) * 500.0, lane.dir, 0.0)
		await _wait(1.5)
		await _shot("wild_06_lit_again")
	# The map: sectors by name, one spoken of on the channel, and one pointed at.
	main.board.sectors = []
	main.board._pin_sector(Galaxy.sim.area(Vector2((best.at as Vector3).x, (best.at as Vector3).z) / Galaxy.WIDTH).sector, "CTA notice. Pirates raided shipping here, a day ago.")
	main.toggle_map()
	await _wait(0.3)
	var point := InputEventMouseMotion.new()
	point.position = main.map_screen._at((best.at as Vector3) + Vector3(0.0, 0.0, 3000.0))
	point.global_position = point.position
	get_viewport().push_input(point)
	await _wait(0.3)
	await _shot("wild_07_map")
	main.toggle_map()


## Pirates who'd sooner be paid (PIR-25): refused, paid, the peace while it lasts, and the end of it; a trader who pays; and a planet's towers.
func _toll_part() -> void:
	main.input_override = {"thrust": 0.0}
	var ambient: Ambient = main.space_world.ambient
	var toll: Toll = main.space_world.toll
	var combat: Combat = main.space_world.combat
	# Nobody's sector, with none of the simulation's own pirates about: they'd join in.
	var at: Vector3 = Galaxy.sectors.values().filter(func(s): return s.bodies.is_empty() and not Galaxy.sim.travellers(Vector2(s.center.x, s.center.z) / Galaxy.WIDTH, 1.5, false).any(
		func(t): return t.pirate))[0].center
	_teleport(space_clear(at + Vector3(0.0, 100.0, 0.0)), Vector3.RIGHT, 0.0)
	await _wait(1.5)
	var here: Vector3 = main._to_world(main.flight.pos)
	for round_ in 2:
		ambient.clear()
		ambient._quiet = 1000.0
		await _wait(1.2)
		var g: Dictionary = ambient.prowlers(here)
		g.mind = false
		while g.ships.size() > 2:
			combat.remove_ship(g.ships.pop_back())
		for s in g.ships:
			s.pos = here + Vector3(1500.0, 40.0, 200.0 * g.ships.find(s))
		ambient._turn(g, "fight")
		var waits := toll.hail(g.key, g.name)
		var hp: float = main.hull
		print("tour: asked %s: %s, they say '%s', to answer %s" % [waits, toll.asked.get("want", {}), main.board.feed[-1].text if not main.board.feed.is_empty() else "", main.board.asking()])
		await _wait(9.0)
		await _shot("toll_0%d_asked" % (round_ * 2 + 1))
		print("tour: waiting: %.0f m off, holding %s, hull %.0f of %.0f, rounds %d" % [(g.ships[0].pos as Vector3).distance_to(main._to_world(main.flight.pos)), g.ships[0].ai.get("hold"), main.hull, hp, combat.rounds.size()])
		var had: float = Galaxy.sim.player().wealth
		await _press(KEY_2 if round_ == 0 else KEY_1)
		await _wait(6.0)
		print("tour: %s: credits %.0f to %.0f, hostile %s, mode %s, holding %s, hull %.0f, area %s, '%s'" % ["refused" if round_ == 0 else "paid", had, Galaxy.sim.player().wealth, g.hostile, g.mode,
			g.ships[0].ai.get("hold") if not g.ships.is_empty() else "-", main.hull, ambient.area.get("paid"), main.board.feed[-1].text])
		await _shot("toll_0%d_answered" % (round_ * 2 + 2))
		if round_ == 1:
			print("tour: attacks an hour %.2f; come out: tempted %s" % [ambient.attack_rate(), ambient._tempted(g)])
			toll.fired_on(g.ships[0])
			ambient.hit(g.ships[0])
			await _wait(1.5)
			print("tour: fired on one: hostile %s, paid %s, spared %s, '%s'" % [g.hostile, ambient.area.get("paid"), ambient.area.get("spared"), main.msg])
	ambient.clear()
	ambient._quiet = 1000.0
	await _wait(1.2)
	# A pirate of the simulation's: the money's theirs, and they go on with what they were doing.
	var fleets: Fleets = main.space_world.fleets
	var met := 0
	for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, false):
		if not t.pirate or t.army >= 0 or t.battle >= 0 or t.arrive - Galaxy.sim.clock() < 86400.0:
			continue
		_teleport(space_clear(Vector3(t.position.x, 0.0, t.position.y) * Galaxy.WIDTH + Vector3(700.0, 200.0, 0.0)), Vector3.LEFT, 0.0)
		await _wait(1.5)
		var f: Dictionary = fleets.fleets.get(str(t.leader), {})
		if f.is_empty() or f.recs.is_empty():
			continue
		if not f.taken:
			fleets._engage(f)
		if not f.taken:
			continue
		await _wait(1.0)
		if met == 1:   # and another of them, turned down: paying somebody else calls it off as well
			var g: Dictionary = ambient.prowlers(main._to_world(main.flight.pos))
			if g.is_empty():   # not here
				Galaxy.sim.crossed(Galaxy.PIRATES)
				continue
			await _press(KEY_2)
			g.mind = false
			ambient._turn(g, "fight")
			main.space_world.toll.hail(g.key, g.name)
			var after: bool = f.taken and f.hostile
			await _press(KEY_1)
			await _wait(0.5)
			print("tour: %s turned down, attacking %s; another band paid %s, and now attacking %s" % [t.name, after, ambient.area.get("paid", 0.0) > 0.0, f.taken and f.hostile])
			Galaxy.sim.crossed(Galaxy.PIRATES)
			break
		var theirs: float = Galaxy.sim.character(t.leader).get("wealth", -1.0)
		var asks: Array = main.board.asking()
		await _press(KEY_1)
		await _wait(1.5)
		print("tour: %s asked %s: their credits %.0f to %.0f, taken %s, hostile %s, would attack %s" % [t.name, asks, theirs, Galaxy.sim.character(t.leader).get("wealth", -1.0), f.taken, f.hostile, Galaxy.sim.would_attack(t.leader)])
		Galaxy.sim.crossed(Galaxy.PIRATES)
		ambient.clear()
		met += 1
	ambient.clear()
	ambient._quiet = 1000.0
	await _wait(1.2)
	# A trader who pays, as most do.
	var port: Dictionary = Galaxy.bodies[Galaxy.home]
	_teleport(space_clear((port.world as Vector3) + Vector3((port.radius as float) + 2600.0, 200.0, 0.0)), Vector3.LEFT, 0.0)
	await _wait(1.5)
	for i in 12:
		var t: Dictionary = ambient.traffic(main._to_world(main.flight.pos))
		if t.is_empty() or t.kind != "trader" or t.good == "" or t.ships.size() > 1 or t.versus != "":
			continue
		ambient.set_upon(t)
		var p: Dictionary = ambient._by_key(t.versus)
		if p.get("deal", 0.0) <= 0.0:
			continue
		var hp: float = t.ships[0].hp
		var paid := await _wait_until(func(): return t.get("paid", false), 30.0)
		print("tour: %s paid %s, hull %.0f of %.0f, pirates %s, it is on its way: %s" % [t.name, paid, t.ships[0].hp if not t.ships.is_empty() else 0.0, hp, p.mode, t.mode])
		break
	# How a strong planet's towers stand.
	var strong: Dictionary = port
	for b in Galaxy.bodies:
		if b.kind == "planet" and Galaxy.sim.planet(b.id).stations > Galaxy.sim.planet(strong.id).stations:
			strong = b
	_teleport((strong.world as Vector3) + Vector3(2600.0, 250.0, 0.0), Vector3.LEFT, 0.0)
	await _wait(4.0)
	var ups: Array = DockingStation.towers(strong, int(Galaxy.sim.planet(strong.id).stations), [], [], PackedVector3Array()).map(func(t): return roundi(((t.xf as Transform3D).origin - (strong.world as Vector3)).y))
	print("tour: %s, %d towers, heights %s" % [strong.name, ups.size(), ups])
	await _shot("toll_05_towers")


## Someone calls for help, whether they need it or not, and the player says to hold on.
func _answer_as(id: int) -> void:
	var board: Board = main.board
	board._end()
	board._alerts = []
	board._look = 60.0
	board._listen()
	board._channel = board._channel.filter(func(m): return m.id == id)
	print("tour: %d on the channel by that number, it calls: %s" % [board._channel.size(), board.force("notice.attack")])
	await _wait_until(func(): return not board.asking().is_empty(), 10.0)
	await _press(KEY_1)


## The radio (SND-6): on the dash, opened in the middle of the screen in flight, over the map and in port, and clicks that go on and back.
func _radio_part() -> void:
	Music.kept = "user://tour/radio.json"   # not the player's own
	DirAccess.remove_absolute(Music.kept)
	var music := Music.new()
	add_child(music)
	main.radio.listen_to(music)
	main.input_override = {"thrust": 1.0}
	while Music.by(music.playing()) == "":
		music.next()
	await _wait(2.0)
	await _shot("radio_01_on_the_dash")
	await _press(KEY_K)
	var from: Vector3 = main.flight.pos
	await _wait(1.0)
	await _shot("radio_02_open")
	print("tour: paused %s, flown %.0f m with it open" % [get_tree().paused, main.flight.pos.distance_to(from)])
	for b in [main.radio.on, main.radio.back, main.radio.on, main.radio.dislike, main.radio.dislike]:
		var was: String = Music.title(music.playing())
		await _click(b)
		print("tour: %s: %s, then %s; disliked %d" % [b.text, was, Music.title(music.playing()), music.off().size()])
	await _shot("radio_03_disliked")
	for i in 7:
		music.dislike()
	await _press(KEY_M)   # the map puts away what's open, and the radio opens over it
	await _press(KEY_K)
	await _wait(0.5)
	await _shot("radio_04_over_the_map")
	await _press(KEY_M)
	_land_at(Galaxy.home)
	await _wait(6.0)
	await _shot("radio_05_in_port")
	await _press(KEY_K)
	await _wait(0.3)
	await _shot("radio_06_port_closed")
	DirAccess.remove_absolute(Music.kept)


func _click(b: Button) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = b.get_global_rect().get_center()
		e.global_position = e.position
		get_viewport().push_input(e, true)
	await _wait(0.2)


func _press(code: int) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.pressed = true
	k.device = OURS
	get_viewport().push_input(k, true)
	await _wait(0.1)


func _land_at(planet: int) -> void:
	var b: Dictionary = Galaxy.bodies[planet]
	_teleport(b.world + Vector3((b.radius as float) + 300.0, 0, 0), Vector3.LEFT, 0.0)
	for site in main.space_world.landing_sites():
		if site.get("id", -1) == planet:
			main.land(site)
			return


## Making a living: the port, the market, the yard and the job board, then a job flown, and traffic and
## pirates on the way (TRD-15).
## A big hauler with no Lattice Drive, at planets off the Lattice: what the boards have for it, and the best of it taken.
func _haul_part() -> void:
	main.input_override = {"thrust": 0.0}
	main.switch_ship(Hulls.of(Hulls.HEAVY_HAULER))
	var best := {}
	var off := 0
	var none := 0
	for b in Galaxy.bodies:
		if Galaxy.owners[b.id] == Galaxy.PIRATES or not Galaxy.sim.planet(b.id).fringe:
			continue
		off += 1
		Galaxy.sim.dock(b.id)
		var jobs: Array = Galaxy.sim.board().filter(func(j): return j.why == "" and j.mine <= j.allowed)
		none += int(jobs.is_empty())
		for j in jobs:
			if int(j.kind) == Jobs.HAUL and (best.is_empty() or j.pay / maxf(j.mine, 1.0) > best.pay / maxf(best.mine, 1.0)):
				best = j.merged({"from": b.id})
	print("tour: %d lawful planets off the Lattice, %d with nothing for a heavy hauler" % [off, none])
	if best.is_empty():
		return
	_land_at(best.from)
	var menu: Control = main.landing_menu
	menu.show_tab(3)
	await _wait(0.3)
	await _shot("h01_board")
	await menu._accept(best)
	print("tour: %s from %s for %d, %.1f days there; '%s'" % [Jobs.title(best), Jobs.planet(best.from), best.pay, best.mine, menu._note.text])
	main.take_off()
	await _wait(2.0)
	await _shot("h02_loaded")
	main.toggle_map()
	await _wait(0.3)
	await _shot("h03_where_to")


## Pirates in a busy, orderly place: on a trader, then on the player, then a pirate of the simulation's. Patrols come, and
## nobody without a name runs.
func _law_part() -> void:
	main.input_override = {"thrust": 0.0}
	main.switch_ship(Hulls.of(Hulls.WARSHIP))
	var ambient: Ambient = main.space_world.ambient
	var best := {}
	var most := 0.0
	for b in Galaxy.bodies:
		var a: Dictionary = Galaxy.sim.area(Vector2(b.world.x, b.world.z) / Galaxy.WIDTH)
		if b.kind == "planet" and a.holder >= 0 and a.people * a.order > most:
			most = a.people * a.order
			best = b
	var spot: Vector3 = (best.world as Vector3) + Vector3(0.7, 0.1, 0.7) * ((best.radius as float) + 2200.0)
	_teleport(spot, (best.world as Vector3) - spot, 0.0)
	await _wait(1.5)
	print("tour: %s: area %s, law %.2f, %.2f attacks an hour" % [best.name, ambient.area, ambient.law(), ambient.attack_rate()])
	# One of the three alone, with a number after --law: they take a while.
	var only := OS.get_cmdline_user_args().slice(OS.get_cmdline_user_args().find("--law") + 1)
	for round in 3:
		if not only.is_empty() and only[0] != str(round):
			continue
		ambient.clear()
		main.hull = main.flight.cls.hull
		await _wait(1.2)
		ambient._quiet = 1000.0
		var what: String = ["on a trader", "on the player", "in an empty place"][round]
		if round == 0:
			ambient.raid(best, main._to_world(main.flight.pos))
		else:
			ambient.area.bar = 3.0
			ambient.area.spared = false
			ambient.area.power = 8.0
			ambient.attack(main._to_world(main.flight.pos))
		var pirates: Dictionary = ambient.groups.filter(func(g): return g.kind == "pirate").pop_back()
		var t0: float = main.elapsed
		var came := -1.0
		var said := ""
		var fled := false
		var shot := false
		print("tour: %s: %s" % [what, pirates.ships.map(func(s): return s.hull.name)])
		while ambient.groups.has(pirates) and main.elapsed - t0 < (30.0 if round == 2 else 100.0):
			await _wait(0.25)
			main.hull = maxf(main.hull, 200.0)
			if round == 2:
				ambient.area.holder = -1   # nobody to call on
				ambient._area_t = 1.0
			fled = fled or pirates.mode == "flee" or pirates.ships.any(func(s): return s.ai.mode == "flee")
			if main.msg != said:
				said = main.msg
				print("tour: %5.1f s  %s" % [main.elapsed - t0, said])
			if pirates.ships.is_empty():
				break
			var law: Array = ambient.groups.filter(func(g): return g.kind == "patrol" and g.versus == pirates.key)
			if came < 0.0 and not law.is_empty():
				came = main.elapsed - t0
				print("tour: %5.1f s  a patrol: %s, %.0f m off" % [came, law[0].ships.map(func(s): return s.hull.name), (law[0].ships[0].pos as Vector3).distance_to(pirates.ships[0].pos)])
			if not shot and came >= 0.0 and not law.is_empty() and (law[0].ships[0].pos as Vector3).distance_to(pirates.ships[0].pos) < 900.0:
				shot = true
				main.target_id = ""
				main.target_nearest()
				await _wait(0.2)
				await _shot("q0%d_law" % round)
		print("tour: %s: over %s after %.0f s, %d pirates left, a patrol came %s, any of them ran %s; about: %s" % [what, not ambient.groups.has(pirates), main.elapsed - t0, pirates.ships.size(), came >= 0.0, fled,
			ambient.groups.map(func(g): return "%s %s to %s" % [g.name, g.mode, g.to])])


## Pirates who chase the player in under a planet's guns (MIL-25): what those do about it, from where the player is and from beside a turret.
func _guns_part() -> void:
	main.input_override = {"thrust": 0.0}
	main.switch_ship(Hulls.of(Hulls.WARSHIP))
	var ambient: Ambient = main.space_world.ambient
	var best := {}
	for b in Galaxy.bodies:
		if b.kind == "planet" and Galaxy.owners[b.id] >= 0 and (best.is_empty() or Galaxy.towers_of(b).size() > Galaxy.towers_of(best).size()):
			best = b
	var out := Vector3(0.7, 0.05, 0.7).normalized()
	var spot: Vector3 = (best.world as Vector3) + out * ((best.radius as float) + 1300.0)
	_teleport(spot, -out, 0.0)
	await _wait(1.5)
	ambient.clear()
	ambient._quiet = 1000.0
	var port: Dictionary = main.space_world.docks.ports[best.id]
	print("tour: %s, %d towers" % [best.name, port.towers.size()])
	var right := out.cross(Vector3.UP).normalized()
	var g: Dictionary = ambient._group("pirate", Galaxy.PIRATES, "Pirates", [0, 1, 2].map(func(_i): return Hulls.of(Hulls.FIGHTER)) + [Hulls.of(Hulls.GUNBOAT)], spot + out * 900.0 + right * 500.0, spot)
	ambient._turn(g, "fight")
	var t0: float = main.elapsed
	var shots := 0
	var next := 0.0
	var said := ""
	while main.elapsed - t0 < 60.0 and not g.ships.is_empty():
		await _wait(0.1)
		main.hull = main.flight.cls.hull
		if main.msg != said:
			said = main.msg
			print("tour: %5.1f s  %s" % [main.elapsed - t0, said])
		var firing: Array = main.space_world.combat.rounds.filter(func(r): return r.side.team == "guns")
		if shots < 6 and firing.size() > 4 and main.elapsed > next:
			shots += 1
			next = main.elapsed + 3.0
			var at: Vector3 = g.ships[0].pos if shots % 3 == 0 else (firing[-1].pos as Vector3) if shots % 3 == 1 else (best.world as Vector3)
			main.flight.place(main.flight.pos, (at - main._to_world(main.flight.pos)).normalized(), 0.0)
			await _wait(0.1)
			await _shot("guns_%d" % shots)
	print("tour: after %.0f s, %d pirates left: %s" % [main.elapsed - t0, g.ships.size(), g.ships.map(func(s): return "%s %.0f%%" % [s.hull.name, 100.0 * s.hp / s.max_hp])])


func _living_part() -> void:
	main.input_override = {"thrust": 0.0}
	var home: int = Galaxy.net.sites[Galaxy.start.gate.site].holder
	_land_at(home)
	var menu: Control = main.landing_menu
	for i in 4:
		menu.show_tab(i)
		await _wait(0.2)
		await _shot("v0%d_%s" % [i + 1, String(menu.TABS[i]).to_lower()])
	# What the yard has, and with the testing button, all there is.
	var stock: Array = Galaxy.sim.yard()
	menu.every_ship = true
	menu.show_tab(2)
	await _wait(0.2)
	print("tour: the yard has %s; every ship: %d" % [stock.map(func(o): return Hulls.of(o["class"]).name), Galaxy.sim.yard(true).size()])
	await _shot("v03b_every_ship")
	menu.every_ship = false
	# Buy the best thing going, and sell a little of it back.
	var goods: Array = Galaxy.sim.market()
	goods.sort_custom(func(a, b): return menu._gain(a) > menu._gain(b))
	menu.show_tab(1)
	menu._buy(goods[0], menu.ANY, goods[0].best_price)
	await _wait(0.2)
	print("tour: %s; best at %s for %.2f" % [menu._note.text, Jobs.planet(goods[0].best), goods[0].best_price])
	await _shot("v05_bought")
	menu._sell(10.0)
	print("tour: %s" % menu._note.text)
	# The rest thrown out from the job board, which has no loads for a hold with something in it: two presses.
	menu.show_tab(3)
	menu._dump()
	await _wait(0.2)
	print("tour: %d jobs with %.0f tons aboard" % [Galaxy.sim.board().size(), Galaxy.sim.player().cargo])
	await _shot("v05b_dump_it")
	menu._dump()
	print("tour: %s; %.0f tons aboard" % [menu._note.text, Galaxy.sim.player().cargo])
	# Take the best job there is.
	var jobs: Array = Galaxy.sim.board()
	print("tour: %d jobs: %s" % [jobs.size(), ", ".join(jobs.map(func(j): return "%s %d%s" % [Jobs.title(j), j.pay, "" if j.why == "" else " (%s)" % j.why]))])
	menu.show_tab(3)
	await menu._accept(jobs[0])
	await _wait(0.2)
	await _shot("v06_job_taken")
	main.take_off()
	await _wait(2.0)
	await _shot("v07_on_the_job")
	main.toggle_map()
	await _wait(0.3)
	await _shot("v08_job_on_map")
	main.toggle_map()

	# Who turns up in 40 seconds, at the rates they come.
	var ambient: Ambient = main.space_world.ambient
	var seen := {}
	var kinds := {}
	var most := 0
	print("tour: area %s, %.2f attacks an hour" % [ambient.area, ambient.attack_rate()])
	# Out by the interchange, clear of the planets.
	var gate: Vector3 = Galaxy.net.sites[Galaxy.start.gate.site].pos
	var out: Vector3 = (gate - (Galaxy.bodies[home].world as Vector3)).normalized()
	_teleport(gate + out * 1200.0 + Vector3.UP * 500.0, out, 15.0)
	var t0: float = main.elapsed
	while main.elapsed - t0 < 40.0 and main.landed.is_empty():
		await _wait(0.5)
		most = maxi(most, ambient.groups.size())
		for g in ambient.groups:
			if not seen.has(g.key):
				seen[g.key] = true
				kinds[g.kind] = kinds.get(g.kind, 0) + 1
	print("tour: in 40 s %s turned up, at most %d groups about, fps %d" % [kinds, most, Engine.get_frames_per_second()])
	for i in 20:
		if ambient.groups.is_empty():
			ambient.traffic(main._to_world(main.flight.pos))
	if not ambient.groups.is_empty():
		var g: Dictionary = ambient.groups[0]
		var s: Dictionary = g.ships[0]
		# Clear of the planet it left, or coming up behind it is a landing.
		await _wait_until(func(): return Galaxy.clearance(s.pos) > 600.0, 40.0)
		_teleport((s.pos as Vector3) - (s.dir as Vector3) * 160.0 + Vector3.UP * 25.0, s.dir, 40.0)
		await _wait(0.4)
		main.target_id = "c%d" % s.id
		await _wait(0.3)
		await _shot("v09_a_trader")
		print("tour: a trader: %s" % [ambient.about(s)])
	# Pirates that are nobody in particular.
	await _wait(0.5)
	var band: Dictionary = {}
	ambient.area.risk = 1.0
	ambient.area.power = 1.0
	ambient._area_t = 100.0
	for i in 40:
		if band.is_empty():
			band = ambient.attack(main._to_world(main.flight.pos))
	print("tour: attacked by %d ships, power %s, msg '%s'" % [band.get("ships", []).size(), band.get("ships", []).map(func(s): return s.hull.name), main.msg])
	if band.is_empty():
		return
	var h0: float = main.hull
	await _wait_until(func(): return band.ships.any(func(s): return (s.pos as Vector3).distance_to(main._to_world(main.flight.pos)) < 700.0), 60.0)
	main.target_nearest()
	await _wait(2.0)
	await _shot("v10_pirates")
	await _wait(10.0)
	print("tour: hull %.0f -> %.0f, cargo %.0f, job %s" % [h0, main.hull, main.me.cargo, Jobs.title(main.job) if not main.job.is_empty() else "none"])
	if main.landed.is_empty():
		main._damage_player(99999.0)
	await _wait(0.4)
	print("tour: shot down: %s; %s; job left %s, %d ships about" % [main.landed.get("name", "-"), menu._note.text, not main.job.is_empty(), main.space_world.combat.ships.size()])
	await _shot("v11_pod")
	# Whatever the yard will sell them.
	for o in Galaxy.sim.yard():
		if o.why == "":
			menu.show_tab(2)
			menu._buy_ship(o.variant, "ship")
			break
	await _wait(0.2)
	print("tour: flying a %s, %d credits, fuel %.0f" % [main.flight.cls.name, main.me.wealth, main.fuel])
	await _shot("v12_yard_after")


## The map from port: as it is, then each kind of job on offer.
func _port_map_part() -> void:
	var menu: Control = main.landing_menu
	var seen := {}
	for b in Galaxy.bodies:
		if Galaxy.owners[b.id] == Galaxy.PIRATES or b.kind != "planet":
			continue
		Galaxy.sim.dock(b.id)
		var fresh: Array = Galaxy.sim.board().filter(func(j): return not seen.has(int(j.kind)))
		if fresh.is_empty():
			continue
		_land_at(b.id)
		menu.show_tab(3)
		await _wait_until(func(): return get_tree().paused, 5.0)
		if seen.is_empty():
			await _shot("pm_00_board")
			await _press(KEY_M)
			print("tour: M in port: map %s" % main.map_screen.visible)
			await _shot("pm_01_map")
			await _press(KEY_M)
			print("tour: M again: map %s, still landed %s" % [main.map_screen.visible, not main.landed.is_empty()])
		for j in fresh:
			if seen.has(int(j.kind)):
				continue
			seen[int(j.kind)] = true
			menu.map.emit(j)
			await _wait(0.2)
			print("tour: kind %d, %s: %s" % [j.kind, Jobs.title(j), Jobs.stops(j).map(func(s): return s.name)])
			await _shot("pm_kind_%02d" % j.kind)
			menu.map.emit({})
	print("tour: %d kinds of job seen on the map" % seen.size())


## A bounty from the board to the pay (MSN-10), and a patrol's hours counted.
func _bounty_part() -> void:
	main.input_override = {"thrust": 0.0}
	main.switch_ship(Hulls.of(Hulls.WARSHIP))
	var ambient: Ambient = main.space_world.ambient
	var menu: Control = main.landing_menu
	var found := {}
	var quiet := INF   # the bounty in the quietest sector: where a warlord's fleet is, a ship that sits and waits is lost
	var risk := func(j: Dictionary) -> float:
		var at: Vector3 = Galaxy.sector_center(Jobs.coord(j.sector))
		return Galaxy.sim.area(Vector2(at.x, at.z) / Galaxy.WIDTH).risk
	var counts := {}
	for b in Galaxy.bodies:
		if Galaxy.owners[b.id] == Galaxy.PIRATES:
			continue
		Galaxy.sim.dock(b.id)
		for j in Galaxy.sim.board():
			counts[int(j.kind)] = counts.get(int(j.kind), 0) + 1
			if j.why != "" or j.quarry >= 0:
				continue
			if int(j.kind) == Jobs.PATROL and not found.has(Jobs.PATROL) or int(j.kind) == Jobs.BOUNTY and risk.call(j) < quiet:
				found[int(j.kind)] = b.id
				if int(j.kind) == Jobs.BOUNTY:
					quiet = risk.call(j)
	print("tour: on every board together, by kind: %s" % [counts])
	for kind in [Jobs.BOUNTY, Jobs.PATROL]:
		if not found.has(kind):
			print("tour: no %s to be had" % ["bounty" if kind == Jobs.BOUNTY else "patrol"])
			continue
		if kind == Jobs.PATROL:   # days have gone by, and someone may have taken it
			for b in Galaxy.bodies:
				if Galaxy.owners[b.id] != Galaxy.PIRATES:
					Galaxy.sim.dock(b.id)
					if Galaxy.sim.board().any(func(j): return int(j.kind) == kind and j.why == ""):
						found[kind] = b.id
						break
		_land_at(found[kind])
		menu.show_tab(3)
		await _wait(0.2)
		await _shot("w01_board_%d" % kind)
		for j in Galaxy.sim.board():
			if int(j.kind) == kind and j.why == "" and j.quarry < 0 and (kind == Jobs.PATROL or risk.call(j) <= quiet + 0.01):
				await menu._accept(j)
				break
		main.take_off()
		var had: float = main.me.wealth
		print("tour: took %s for %d; %s" % [Jobs.title(main.job), main.job.pay, Jobs.status(main.job)])
		_teleport(Galaxy.sector_center(Jobs.coord(main.job.sector)) + Vector3(0, 300, 0), Vector3.FORWARD, 30.0)
		await _wait(1.5)
		if kind == Jobs.BOUNTY:
			while main.job.next < 0:
				if not await _wait_until(func(): return ambient.groups.any(func(g): return g.kind == "bounty"), 180.0):
					print("tour: nobody turned up; %s, near a planet %s, fighting %s" % [ambient.area, ambient._near_lawful(main._to_world(main.flight.pos), Ambient.SAFE), ambient.fighting()])
					break
				var g: Dictionary = ambient.groups.filter(func(x): return x.kind == "bounty")[0]
				await _wait(3.0)
				main.target_nearest()
				await _wait(0.3)
				await _shot("w02_target_%d" % roundi(main.job.done))
				if not g.ships.is_empty():
					main.space_world.combat._damage_ship(g.ships[0], 99999.0)
				await _wait(0.7)
				print("tour: %s; '%s'" % [Jobs.status(main.job), main.msg])
		else:
			await _wait(20.0)
			await _shot("w03_on_patrol")
			print("tour: after 20 s of it: %s, %.1f attacks an hour" % [Jobs.status(main.job), ambient.attack_rate()])
			for i in 4:
				Galaxy.sim.advance_game_seconds(86400 / 2)
				main._me_t = 0.0
				await _wait(0.2)
			print("tour: and two days: %s" % Jobs.status(main.job))
		if main.job.get("next", -1) >= 0:
			_land_at(main.job.next)
			await _wait(0.2)
			await _shot("w04_paid_%d" % kind)
			print("tour: %s; %d -> %d credits" % [menu._note.text, had, main.me.wealth])
			main.take_off()
		else:
			Galaxy.sim.abandon()


func _land_part() -> void:
	main.input_override = {"thrust": 0.0}
	await _shot("l01_space_fuel_bar")

	# A service station: fly at it until the landing menu comes up.
	var st: Dictionary = Galaxy.stations.filter(func(s): return Galaxy.bodies.any(func(b): return b.kind == "planet" and b.system == s.system))[0]   # one with a planet by it
	var from: Vector3 = st.world + Vector3(700, 0, 250)
	_teleport(from, st.world - from, 30.0)
	main.fuel = 30.0
	main.input_override = {"thrust": 1.0}
	await _wait(1.5)
	await _shot("l02_station_approach")
	await _wait_until(func(): return not main.zone.is_empty(), 40.0)
	main.land_here()
	print("tour: Z at %.0f m/s: '%s'" % [main.flight.velocity.length(), main.msg])
	main.input_override = {"thrust": -1.0}
	await _wait_until(func(): return main._landing().ok, 20.0)
	main.land_here()
	await _wait(0.3)
	print("tour: landing at %s at %.0f m/s, paused=%s" % [main.landed.get("name", "-"), main.flight.velocity.length(), get_tree().paused])
	await _shot("l03_still_slowing")
	await _wait_until(func(): return get_tree().paused, 20.0)
	print("tour: landed, paused=%s, speed %.1f" % [get_tree().paused, main.flight.velocity.length()])
	await _shot("l03_station_menu")
	main.refuel()
	await _wait(0.2)
	print("tour: fuel after refuel %.0f" % main.fuel)
	await _shot("l04_refuelled")
	var was: Vector3 = main._to_world(main.flight.pos)
	var faced: Vector3 = main.flight.forward()
	main.take_off()
	main.input_override = {"thrust": 0.0}
	await _wait(0.3)
	print("tour: back in the ship, paused=%s landed=%s, moved %.1f m, turned %.1f deg, speed %.1f" % [get_tree().paused, not main.landed.is_empty(),
		was.distance_to(main._to_world(main.flight.pos)), rad_to_deg(faced.angle_to(main.flight.forward())), main.flight.velocity.length()])
	await _shot("l05_took_off")

	# A planet.
	var pl: Dictionary = {}
	for b in Galaxy.bodies:
		if b.kind == "planet" and b.system == st.system:
			pl = b
			break
	var dir := Vector3(1, 0, 0.3).normalized()
	from = (pl.world as Vector3) + dir * ((pl.radius as float) + 1100.0)
	_teleport(from, -dir, 30.0)
	main.input_override = {"thrust": 1.0}
	for depth in [0.02, 0.3, 0.6, 0.85]:
		await _wait_until(func(): return main.zone.get("depth", 0.0) >= depth, 60.0)
		print("tour: %.0f m up over %s, depth %.2f, %.0f m/s" % [(main.zone.pos as Vector3).distance_to(main.flight.pos) - (pl.radius as float), pl.name, main.zone.get("depth", 0.0), main.flight.velocity.length()])
		await _shot("l06_down_%02d" % int(depth * 100.0))
	main.land_here()
	print("tour: Z down there: '%s'" % main.msg)
	_land_at(pl.id)
	await _wait_until(func(): return get_tree().paused, 20.0)
	await _wait(0.3)
	await _shot("l06_planet_menu")
	main.take_off()
	await _wait(1.0)

	# A planet with moons, from a distance.
	var moons := {}
	for b in Galaxy.bodies:
		if b.kind == "moon":
			var parent: String = b.name.get_slice("-", 0)
			moons[parent] = moons.get(parent, 0) + 1
	var best := ""
	for k in moons:
		if best == "" or moons[k] > moons[best]:
			best = k
	for b in Galaxy.bodies:
		if b.name == best:
			# From the sector's middle side, so the view point stays in the planet's own sector.
			var toward: Vector3 = (Galaxy.sector_center(b.sector) - (b.world as Vector3)) * Vector3(1, 0, 1)
			var view: Vector3 = (b.world as Vector3) + (toward.normalized() + Vector3.UP * 0.25).normalized() * ((b.radius as float) * 3.0 + 3500.0)
			_teleport(view, (b.world as Vector3) - view, 0.0)
	main.input_override = {"thrust": 0.0}
	await _wait(1.5)
	print("tour: %s has %d moons" % [best, moons.get(best, 0)])
	await _shot("l07_moons")

	# Asteroids: fire into one, then fly into one.
	var rk: Dictionary = main.space_world.rocks[0]
	var big := 0
	for i in (rk.radii as PackedFloat32Array).size():
		if rk.radii[i] > rk.radii[big]:
			big = i
	var rock_at := func() -> Vector3:
		return (rk.data.center as Vector3) + (rk.offsets[big] as Vector3).rotated(Vector3.UP, rk.omegas[big] * main.space_world.ast_time)
	var rp: Vector3 = rock_at.call()
	from = rp + Vector3(0, 0, (rk.radii[big] as float) + 250.0)
	_teleport(from, rp - from, 0.0)
	main.switch_ship(Hulls.of(Hulls.GUNBOAT))
	await _wait(0.5)
	var combat: Combat = main.space_world.combat
	rp = rock_at.call()
	var here: Vector3 = main._to_world(main.flight.pos)
	combat.fire_cannon(here + (rp - here).normalized() * 10.0, (rp - here).normalized(), Vector3.ZERO, Combat.PLAYER)
	var t0: float = main.elapsed
	await _wait_until(func(): return combat.rounds.is_empty(), 3.0)
	print("tour: round at a rock %.0f m away stopped after %.2f s (life %.1f s)" % [here.distance_to(rp), main.elapsed - t0, Combat.T.cannon_life])
	main.switch_ship(Hulls.of(Hulls.FREIGHTER))
	rp = rock_at.call()
	from = rp + Vector3(0, 0, (rk.radii[big] as float) + 120.0)
	_teleport(from, rp - from, 30.0)
	var hull0: float = main.hull
	main.input_override = {"thrust": 1.0}
	await _wait_until(func(): return main.hull < hull0, 10.0)
	await _wait(0.4)
	print("tour: asteroid impact hull %.0f -> %.0f, speed now %.0f" % [hull0, main.hull, main.flight.velocity.length()])
	await _shot("l08_asteroid_hit")

	# Fuel: refused at an entrance when empty, dropped out of the Lattice when it runs dry.
	var g: Dictionary = Galaxy.start.gate
	var gw: Transform3D = g.world
	main.fuel = 0.0
	_teleport(gw.origin + gw.basis.z * 300.0, -gw.basis.z, 30.0)
	await _wait(12.0)
	print("tour: empty tank at the entrance -> mode %d (0 = open space), msg '%s'" % [main.mode, main.msg])
	main.fuel = 3.0
	_teleport(gw.origin + gw.basis.z * 300.0, -gw.basis.z, 30.0)
	await _wait_until(func(): return main.mode == 1, 30.0)
	main.input_override = {"thrust": 0.0}
	main.toggle_dock()
	await _wait(2.0)
	await _shot("l09_low_fuel_lattice")
	await _wait_until(func(): return main.mode == 0, 60.0)
	await _wait(0.5)
	print("tour: dropped out at %s in sector %s, fuel %.1f" % [main._to_world(main.flight.pos).snappedf(1.0), Galaxy.sector_name(main.space_world.current), main.fuel])
	await _shot("l10_dropped_out")


## What a shuttle finds to do on its own side of the Lattice (MSN-7, MSN-18), dangerous work (MSN-19), a pirate planet whose pirates come
## out, and rocks: broken up, and coming by.
func _rough_part() -> void:
	var menu: Control = main.landing_menu
	var ambient: Ambient = main.space_world.ambient
	main.input_override = {"thrust": 0.0}
	main.switch_ship(Hulls.of(Hulls.SHUTTLE))
	var tally := {}
	var best := {}
	var most := -1
	var risky := {}
	for b in Galaxy.bodies:
		if Galaxy.owners[b.id] == Galaxy.PIRATES:
			continue
		Galaxy.sim.dock(b.id)
		var kinds := {}
		for j in Galaxy.sim.board():
			var what := "relief" if j.relief_load else "message" if Jobs.dispatch(j) else "kind %d" % j.kind
			kinds[what] = true
			tally[what] = tally.get(what, 0) + 1
			if Jobs.dangerous(j) and (risky.is_empty() or j.pay > risky.pay):
				risky = j.merged({"at": b.id}, true)
		if kinds.size() + (3 if kinds.has("relief") else 0) > most:
			most = kinds.size() + (3 if kinds.has("relief") else 0)
			best = b
	print("tour: a shuttle's jobs: %s" % tally)
	_land_at(best.id)
	menu.show_tab(3)
	await _wait(0.3)
	await _shot("r01_shuttle_board")
	for j in Galaxy.sim.board():
		print("tour:   %s  |  %s  |  %.0f cr" % [Jobs.title(j), Jobs.terms(j), j.pay])
	for j in Galaxy.sim.board():
		if Jobs.dispatch(j):
			await menu._accept(j)
			print("tour: took %s; '%s'; job %s" % [Jobs.title(j), menu._note.text, Jobs.status(Galaxy.sim.job())])
			break
	main.take_off()
	await _wait(3.0)
	await _shot("r02_on_the_way")
	if not risky.is_empty():
		print("tour: the best paid dangerous one: %s, %.0f cr, %s; %.1f attacks an hour more with it" % [Jobs.title(risky), risky.pay, Jobs.terms(risky), Ambient.ON_DANGEROUS * risky.danger])

	# Round a planet pirates hold.
	main.switch_ship(Hulls.of(Hulls.WARSHIP))
	var lair := {}
	for b in Galaxy.bodies:
		if Galaxy.owners[b.id] == Galaxy.PIRATES and b.kind == "planet":
			lair = b
			break
	var side: Vector3 = ((Galaxy.sector_center(lair.sector) - (lair.world as Vector3)) * Vector3(1, 0, 1)).normalized()
	_teleport((lair.world as Vector3) + side * ((lair.radius as float) + 2400.0), -side, 30.0)
	await _wait(2.0)
	await _shot("r03_pirate_planet")
	var t0: float = main.elapsed
	var came := await _wait_until(func(): return ambient.fighting(), 60.0)
	print("tour: near %s: pirates came: %s after %.0f s; '%s'; spared %s" % [lair.name, came, main.elapsed - t0, main.msg, ambient.area.get("spared")])
	await _wait(5.0)
	main.target_nearest()
	await _wait(0.3)
	await _shot("r04_they_come")

	# Rocks. A big one, shot to pieces from close by.
	for g in ambient.groups.duplicate():
		for s in g.ships:
			main.space_world.combat.remove_ship(s)
		ambient.groups.erase(g)
	var rk: Dictionary = {}
	for r in main.space_world.rocks:
		if r.data.kind == "clump" and Galaxy.owners[_nearest_body(r.data.center).id] != Galaxy.PIRATES:
			rk = r
			break
	var big := 0
	for i in (rk.radii as PackedFloat32Array).size():
		if rk.radii[i] > rk.radii[big]:
			big = i
	var where := func() -> Vector3: return (rk.data.center as Vector3) + (rk.offsets[big] as Vector3).rotated(Vector3.UP, rk.omegas[big] * main.space_world.ast_time)
	var at: Vector3 = where.call()
	var from: Vector3 = at + Vector3(0, 20, (rk.radii[big] as float) + 190.0)
	_teleport(from, at - from, 0.0)
	await _wait(0.5)
	await _shot("r05_rock")
	var n := 0
	while rk.hurt.get(big, 0.0) < (rk.radii[big] as float) * LooseRocks.TOUGH and n < 80:
		at = where.call()
		var me: Vector3 = main._to_world(main.flight.pos)
		main.space_world.combat.fire_cannon(me + (at - me).normalized() * 25.0, (at - me).normalized(), Vector3.ZERO, Combat.PLAYER, 20.0)
		n += 1
		await _wait(0.1)
	await _wait(1.0)
	print("tour: a rock of %.0f m broke after %d rounds of 20, into %s" % [rk.radii[big], n, main.space_world.loose.list.map(func(r): return "%.0f m" % r.r)])
	await _shot("r06_broken")
	# The smallest leave scrap, if it's the player who shoots them (MIL-31).
	for by in [Combat.NOBODY, Combat.PLAYER, Combat.PLAYER]:
		var me: Vector3 = main._to_world(main.flight.pos)
		var up := me + Vector3(0, 60, 0)
		main.space_world.loose.add(up, Vector3.ZERO, 3.0)
		main.msg_t = 0.0
		main.space_world.combat.fire_cannon(me + Vector3(0, 25, 0), Vector3.UP, Vector3.ZERO, by, 20.0)
		await _wait(0.6)
		print("tour: a small rock shot by %s: '%s'" % ["the player" if by.player else "somebody else", main.msg if main.msg_t > 0.0 else ""])
	await _shot("r06b_scrap")
	# And one that comes by, dead on.
	for i in 3:
		var hull0: float = main.hull
		var rock: Dictionary = main.space_world.loose.stray(main._to_world(main.flight.pos), Vector3.ZERO, 0.0)
		var hit := await _wait_until(func(): return main.hull < hull0 or rock not in main.space_world.loose.list, 25.0)
		print("tour: a stray of %.1f m at %.0f m/s: hull %.0f -> %.0f (%s), the ship's now going %.1f m/s" % [rock.r, (rock.vel as Vector3).length(), hull0, main.hull, hit, main.flight.velocity.length()])
	await _shot("r07_struck")

	# The Lattice, with someone after the player.
	print("tour: who's after them: %s" % [main._angry()])


func _nearest_body(p: Vector3) -> Dictionary:
	return Galaxy.bodies.reduce(func(a, b): return a if p.distance_to(a.world) < p.distance_to(b.world) else b)


## Losing the ship (CHR-15, CHR-18): the pod under fire, a gate, a rock, down on a planet, and shot down.
func _pod_part() -> void:
	Saves.path = "user://tour_save"
	Saves.on = true
	main.input_override = {"thrust": 0.0}
	var home: Dictionary = {}
	for b in Galaxy.bodies:
		if b.kind == "planet" and Galaxy.owners[b.id] != Galaxy.PIRATES and not (home != {} and home.sector == main.space_world.current):
			if home.is_empty() or b.sector == main.space_world.current:
				home = b
	_land_at(home.id)
	await _wait(0.4)
	await _shot("p01_in_port")
	Galaxy.sim.buy(0, 100.0, 1e12)
	var had: Dictionary = Galaxy.sim.player()
	var t0 := Time.get_ticks_msec()
	main.take_off()
	print("tour: saved in %d ms, %.0f credits, %.0f tons" % [Time.get_ticks_msec() - t0, had.wealth, had.cargo])

	# Pirates about, and the ship goes.
	var out: Vector3 = (home.world as Vector3) + Vector3(0.8, 0.0, 0.6) * ((home.radius as float) + 6000.0)
	_teleport(out, -Vector3(0.8, 0.0, 0.6), 40.0)
	await _wait(0.5)
	var amb: Ambient = main.space_world.ambient
	var g: Dictionary = amb._group("pirate", Galaxy.PIRATES, "Pirates", [Hulls.of(Hulls.GUNBOAT), Hulls.of(Hulls.GUNBOAT)], out + Vector3(700, 60, -500), out)
	amb._turn(g, "fight")
	await _wait(1.0)
	main._damage_player(1e6)
	await _wait(0.35)
	await _shot("p02_pod_away")
	print("tour: in the pod, station %d, hull %.0f, ships %d, nearest haven %s" % [main.station, main.hull, Galaxy.sim.player().ships, main._haven().name])
	main.input_override = {"boost": true}
	await _wait(2.0)
	await _shot("p03_boosting")
	print("tour: %.0f m/s boosting" % main.pod.speed)
	main.input_override = {"mouse": Vector2(3, 0)}
	await _wait(1.0)
	await _shot("p04_turning")
	# A gate turns it away.
	var gw: Transform3D = Galaxy.start.gate.world
	var into := func(p: Vector3, dir: Vector3) -> void:
		main.space_world.set_current_sector(Galaxy.hex_of(p))
		main.pod = Combat.new_pod(p, dir)
		main.flight.pos = p - main.space_world.center
		main.input_override = {"thrust": 0.0}
	into.call(gw.origin + gw.basis.z * 250.0, -gw.basis.z)
	await _wait(2.2)
	print("tour: through a gate: mode %d (0 = open space), msg '%s'" % [main.mode, main.msg])
	# A pirates' planet turns it away, and a rock hurts it.
	for b in Galaxy.bodies:
		if Galaxy.owners[b.id] == Galaxy.PIRATES:
			into.call((b.world as Vector3) + Vector3(0, 0, (b.radius as float) + 700.0), Vector3.FORWARD)
			await _wait(3.5)
			await _shot("p05_not_here")
			await _wait(3.0)
			print("tour: at the pirates' %s: landed=%s, %.0f m up" % [b.name, not main.landed.is_empty(), main._to_world(main.flight.pos).distance_to(b.world) - (b.radius as float)])
			break
	# Down at home.
	into.call((home.world as Vector3) + Vector3(0.8, 0.0, 0.6) * ((home.radius as float) + 1500.0), -Vector3(0.8, 0.0, 0.6))
	await _wait(3.0)
	await _shot("p06_coming_down")
	await _wait_until(func(): return not main.landed.is_empty(), 20.0)
	await _wait(1.0)
	await _shot("p07_down")
	var me: Dictionary = Galaxy.sim.player()
	print("tour: down at %s: %d ship, %.0f credits, %.0f tons, flying a %s" % [main.landed.get("name", "-"), me.ships, me.wealth, me.cargo, main.flight.cls.name])
	main.take_off()

	# And lost: back to that landing.
	_teleport(out, -Vector3(0.8, 0.0, 0.6), 40.0)
	await _wait(3.0)
	var day: float = Galaxy.sim.clock()
	main._damage_player(1e6)
	await _wait(0.5)
	main._damage_player(1e6)
	await _wait(2.5)
	await _shot("p08_dead")
	t0 = Time.get_ticks_msec()
	main.back_to_life()
	print("tour: loaded in %d ms, %.0f s earlier" % [Time.get_ticks_msec() - t0, day - Galaxy.sim.clock()])
	await _wait(0.5)
	await _shot("p09_back_in_port")
	me = Galaxy.sim.player()
	print("tour: back at %s: %d ship, %.0f credits, paused=%s, dead=%s" % [main.landed.get("name", "-"), me.ships, me.wealth, get_tree().paused, main.dead_t >= 0.0])
	main.take_off()
	await _wait(1.0)
	print("tour: flying again, station %d mode %d" % [main.station, main.mode])
	_land_at(home.id)
	await _wait(0.5)
	main.start_over()
	await _wait(1.0)
	await _shot("p10_new_game")
	print("tour: new game: day %d, %.0f credits, saved game there: %s" % [Galaxy.day(), Galaxy.sim.player().wealth, Saves.exists()])


## Every ship by itself, from behind and above as the player sees one, then from ahead, and all of them side by side.
func _models_part() -> void:
	main.input_override = {"thrust": 0.0}
	main.set_process(false)
	main.hud.visible = false
	main.ship.visible = false
	var at: Vector3 = main.flight.pos + Vector3(0, 900, 0)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	for cls in Hulls.COUNT:
		var hull := Hulls.of(cls)
		if only != "" and only not in (hull.name as String).to_lower():
			continue
		var node := ShipMesh.build(hull, Galaxy.FACTION_COLORS[cls % 5], false)
		main.add_child(node)
		node.position = at
		ShipMesh.set_engine_glow(node, 0.8)
		var far: float = (hull.size as Vector3).length() * 0.62
		var file := (hull.name as String).to_lower().replace(" ", "_")
		main.camera.look_at_from_position(at + Vector3(0.62, 0.5, 0.62).normalized() * far, at)
		await _shot("k_%s_back" % file)
		main.camera.look_at_from_position(at + Vector3(-0.6, 0.35, -0.75).normalized() * far, at)
		await _shot("k_%s_front" % file)
		if hull.turret:
			ShipMesh.aim_turrets(node, Vector3(1, 0.3, -0.4).normalized())
			main.camera.global_transform = Transform3D(Basis.looking_at(Vector3(0.2, -0.12, -1)), at + Hulls.gunner_eye(hull))
			await _shot("k_%s_gunner" % file)
		node.queue_free()
	var x := 0.0
	var row := Node3D.new()
	main.add_child(row)
	row.position = at
	for cls in [Hulls.SHUTTLE, Hulls.SCOUT, Hulls.FIGHTER, Hulls.ADVANCED_SCOUT, Hulls.HEAVY_SHUTTLE, Hulls.LATTICE_SHUTTLE, Hulls.GUNBOAT, Hulls.HAULER, Hulls.FREIGHTER, Hulls.WARSHIP, Hulls.HEAVY_HAULER, Hulls.HEAVY_FREIGHTER, Hulls.CAPITAL]:
		var hull := Hulls.of(cls)
		var node := ShipMesh.build(hull, Galaxy.FACTION_COLORS[cls % 5], false)
		x += (hull.size as Vector3).x * 0.5 + 5.0
		node.position = Vector3(x, 0, -(hull.size as Vector3).z * 0.5)
		x += (hull.size as Vector3).x * 0.5 + 5.0
		row.add_child(node)
	main.camera.look_at_from_position(at + Vector3(x * 0.42, 70, 75), at + Vector3(x * 0.46, 0, -40))
	await _shot("k_all")
	# Each culture's own (MIL-34), in the order of the human's table.
	for culture in range(1, Hulls.CULTURES.size()):
		row.visible = false
		var own := Node3D.new()
		main.add_child(own)
		own.position = at
		var w := 0.0
		var longest := 0.0
		for cls in range(Hulls.COMMON, Hulls.COUNT):
			var hull := Hulls.of(cls)
			if hull.culture != culture:
				continue
			var node := ShipMesh.build(hull, Galaxy.FACTION_COLORS[culture], false)
			ShipMesh.set_engine_glow(node, 0.8)
			w += (hull.size as Vector3).x * 0.5 + 6.0
			node.position = Vector3(w, 0, -(hull.size as Vector3).z * 0.5)
			w += (hull.size as Vector3).x * 0.5 + 6.0
			longest = maxf(longest, (hull.size as Vector3).z)
			own.add_child(node)
		main.camera.look_at_from_position(at + Vector3(w * 0.5, maxf(w, longest) * 0.62, longest * 0.3), at + Vector3(w * 0.5, 0, -longest * 0.42))
		await _shot("k_%s" % (Hulls.CULTURES[culture] as String).to_lower())
		own.queue_free()
		await get_tree().process_frame
	row.visible = true
	# What a crowd of them costs to draw: sixty, near and far, against none.
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var cost: Array = []
	for with in [false, true]:
		row.visible = false
		if with:
			for i in 60:
				var hull := Hulls.of(i % Hulls.COUNT)
				var node := ShipMesh.build(hull, Galaxy.FACTION_COLORS[i % 5])
				main.add_child(node)
				node.position = at + Vector3(x * 0.46, 0, -40) + Vector3((i % 10 - 4.5) * 45.0, (i / 10 % 2) * 40.0, -90.0 * (i / 10))
		await _wait(0.5)
		var gpu := 0.0
		var cpu := 0.0
		for i in 60:
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view) / 60.0
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(view) / 60.0
		cost.append("gpu %.2f ms, cpu %.2f ms, %d draws" % [gpu, cpu, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("tour: without ships ", cost[0], "; with sixty ", cost[1])
	await _shot("k_crowd")


## The player's own pages, then seeing traders in from behind them with F, and how well that keeps its place.
func _follow_part() -> void:
	main.input_override = {"thrust": 0.0}
	var hull := Hulls.of(Hulls.CAPITAL if "--big" in OS.get_cmdline_user_args() else Hulls.WARSHIP)
	main.switch_ship(hull)
	var ambient: Ambient = main.space_world.ambient
	var jobs: Array = []
	for b in Galaxy.bodies:
		if Galaxy.owners[b.id] != Galaxy.PIRATES:
			Galaxy.sim.dock(b.id)
			jobs += Galaxy.sim.board().filter(func(j): return int(j.kind) == Jobs.ESCORT and j.why == "")
	jobs.sort_custom(func(a, b): return a.days < b.days)
	var j: Dictionary = jobs[0]
	for i in main.status_menu.PAGES.size():
		main.status_menu.open(i)
		await _wait(0.4)
		await _shot("f0%d_page" % (i + 1) if i < 3 else "f00_credits")
	main.status_menu.close()
	_land_at(j.at)
	await _wait(0.2)
	main.landing_menu._accept(j)
	main.status_menu.open(0)
	await _wait(0.3)
	await _shot("f04_job_in_port")
	print("tour: over the port: page up %s, menu up %s, mouse free" % [main.status_menu.visible, main.landing_menu.visible])
	main.status_menu.close()
	main.take_off()
	await _wait_until(func(): return ambient.convoy != "", 10.0)
	var g: Dictionary = ambient._by_key(ambient.convoy)
	main.follow()
	print("tour: %s; %d traders; with nothing targeted F says '%s'" % [Jobs.title(j), g.ships.size(), main.msg])
	var lead: Dictionary = g.ships[-1]
	_teleport((lead.pos as Vector3) + (lead.dir as Vector3) * 300.0, lead.dir, 0.0)
	g.waves = []   # nobody comes for them this time
	await _wait(0.3)
	main.target_id = "c%d" % lead.id
	await _wait(0.1)
	main.follow()
	print("tour: ahead of them F says '%s', offers '%s'" % [main.msg, main.hud.offer])
	_teleport((lead.pos as Vector3) - (lead.dir as Vector3) * 330.0 + Vector3(60, 40, 0), lead.dir, 0.0)
	await _wait(0.3)
	main.target_id = "c%d" % lead.id
	await _wait(0.2)
	await _shot("f05_offer")
	print("tour: behind them it offers '%s'" % main.hud.offer)
	main.follow()
	# A touch of the helm takes it back, and a small knock of the mouse doesn't.
	await _wait(0.3)
	main.input_override = {"thrust": 0.0, "mouse": Vector2(4, 0)}
	await get_tree().process_frame
	main.input_override = {"thrust": 0.0}
	await _wait(0.2)
	var knocked: bool = main.trail != null
	main.input_override = {"thrust": 1.0}
	await _wait(0.1)
	var pressed: bool = main.trail != null
	main.input_override = {"thrust": 0.0}
	main.follow()
	await _wait(0.1)
	var again: bool = main.trail != null
	main._keep_station(0.016, Vector2(80, 0), 0.0)
	print("tour: still following after a knock %s, after W %s, on F again %s, after a push of the mouse %s" % [knocked, pressed, again, main.trail != null])
	main.follow()
	var from: float = main.elapsed
	var gaps: Array = []
	var beside: Array = []
	var off: Array = []
	var hull_was: float = main.hull
	var shots := 0
	var near_rock := INF
	var skipped := false
	while main.trail != null and main.elapsed - from < 130.0:
		await _wait(0.2)
		if not skipped and main.elapsed - from > 55.0 and main.trail != null and not main.trail.over:
			skipped = true   # past the empty stretch, all of them alike
			var on: Vector3 = (g.way[-1] as Vector3) - ((g.way[-1] as Vector3) - (g.ships[0].pos as Vector3)).normalized() * 1100.0 - (g.ships[0].pos as Vector3)
			for s in g.ships:
				s.pos += on
			g.way = [g.way[-1]]
			main.flight.pos += on
			main.trail._see()
		if main.trail == null or main.trail.over:
			if shots < 3:
				shots = 3
				print("tour: %.0f s: they're in; slowing" % (main.elapsed - from))
			continue
		lead = main.trail.lead
		var to: Vector3 = (lead.pos as Vector3) - main._to_world(main.flight.pos)
		if main.elapsed - from > 12.0:
			gaps.append(to.dot(lead.dir))
			beside.append((to - (lead.dir as Vector3) * to.dot(lead.dir)).length())
			off.append(rad_to_deg(main.flight.forward().angle_to(lead.dir)))
		if fposmod(main.elapsed - from, 10.0) < 0.2:
			print("tour: %5.1f s  %4.0f m behind, %3.0f aside, heading %4.1f off, %2.0f m/s to their %2.0f, wants %s" % [main.elapsed - from, to.dot(lead.dir), (to - (lead.dir as Vector3) * to.dot(lead.dir)).length(),
				rad_to_deg(main.flight.forward().angle_to(lead.dir)), main.flight.forward_speed(), (lead.vel as Vector3).length(), main.trail.place.round()])
		if shots < 2 and main.elapsed - from > 15.0 + 25.0 * shots:
			shots += 1
			await _shot("f06_following_%d" % shots)
	if not gaps.is_empty():
		var mean: float = gaps.reduce(func(a, x): return a + x) / gaps.size()
		print("tour: followed %.0f s: %.0f m behind on the whole, %.0f to %.0f; aside %.0f to %.0f; heading off by %.1f on the whole, %.1f at worst; hull %.0f of %.0f" % [main.elapsed - from, mean, gaps.min(), gaps.max(),
			beside.min(), beside.max(), off.reduce(func(a, x): return a + x) / off.size(), off.max(), main.hull, hull_was])
	print("tour: trail over %s, speed %.0f, act '%s'" % [main.trail == null, main.flight.forward_speed(), Jobs.now(main.job, main._to_world(main.flight.pos))])
	await _shot("f07_in")


## A planet's docking stations: what they look like, docking at one in ships of both sizes and what stops it, others
## coming and going, and looking up places with Tab.
func _dock_part() -> void:
	main.input_override = {"thrust": 0.0}
	await _wait(0.5)
	var space = main.space_world
	var docks: Docks = space.docks
	# One in a busy place, with a moon or two.
	var b: Dictionary = {}
	for x in Galaxy.bodies:
		if x.kind == "planet" and Galaxy.owners[x.id] != Galaxy.PIRATES and Galaxy.docks_of(x).size() == 3 and (b.is_empty() or Galaxy.sim.in_port(x.id).size() > Galaxy.sim.in_port(b.id).size()):
			b = x
	var xf: Transform3D = Galaxy.docks_of(b)[0]
	print("tour: %s, radius %.0f, stations at level %d: %d of them; %d fleets in port" % [b.name, b.radius, Galaxy.sim.planet(b.id).stations, Galaxy.docks_of(b).size(), Galaxy.sim.in_port(b.id).size()])
	_teleport(xf * Vector3(500.0, 260.0, 1500.0), xf.basis * Vector3(-500.0, -260.0, -1500.0), 0.0)
	await _wait(2.5)
	await _shot("t01_planet")
	if "--defences" in OS.get_cmdline_user_args():
		await _defences_look(b, docks)
		return
	_teleport(xf * Vector3(0.0, 40.0, 620.0), -xf.basis.z, 0.0)
	await _wait(2.0)
	print("tour: ships here: %s" % [docks.visits.map(func(v): return "%s %s" % [v.ship.hull.name, v.state])])
	await _shot("t02_front")
	_teleport(xf * Vector3(330.0, 120.0, 260.0), xf.basis * Vector3(-330.0, -120.0, -260.0), 0.0)
	await _wait(8.0)
	await _shot("t03_side")
	# Docking, in a small ship and a big one, wherever there's room.
	for hull in [Hulls.of(Hulls.LATTICE_SHUTTLE), Hulls.of(Hulls.HAULER), Hulls.of(Hulls.FREIGHTER), Hulls.of(Hulls.WARSHIP)]:
		main.switch_ship(hull)
		await _wait_until(func(): return not docks._free_slot(b, hull, b.world, true).is_empty(), 40.0)
		var free := docks._free_slot(b, hull, b.world, true)
		if free.is_empty():
			print("tour: no room for %s" % hull.name)
			continue
		var at: Transform3D = Galaxy.docks_of(b)[free.st]
		var slot := DockingStation.slot(free.slot)
		var wrong := DockingStation.slot(0 if DockingStation.small(hull) else 4)
		for c in [["off it", at * (slot + Vector3(0, 0, 300.0)), 2.0], ["the wrong kind", at * wrong, 0.0], ["too fast", at * (slot + Vector3(4, 3, 20.0)), 25.0], ["right", at * (slot + Vector3(6, -4, 12.0)), 3.0]]:
			_teleport(c[1], -at.basis.z.rotated(Vector3.UP, 0.15), c[2])
			main.msg_t = 0.0
			await _wait(0.1)
			var ok: bool = main._landing().ok
			main._hud_space()
			var line: String = main.hud.offer
			if c[0] == "right":
				await _shot("t04_%s" % hull.name.to_lower().replace(" ", "_"))
			main.land_here()
			print("tour: %s, %s: can land %s, shows '%s', Z says '%s'" % [hull.name, c[0], ok, line, main.msg if main.landed.is_empty() else "(docked)"])
		await _wait_until(func(): return get_tree().paused, 12.0)
		await _wait(0.2)
		print("tour: docked: %s, %s, paused %s, %.1f m from the middle" % [main.landed.get("name", "nowhere"), main.landed.get("kind", "-"), get_tree().paused, main._to_world(main.flight.pos).distance_to(at * slot)])
		main.take_off()
	# How far off a slot the small ones can be, over, under and to the side, and where they end up.
	main.switch_ship(Hulls.of(Hulls.SHUTTLE))
	for off in [Vector3(0, 40, 5), Vector3(6, 75, -20), Vector3(-10, 92, 30), Vector3(0, 110, 0), Vector3(0, 20, 60), Vector3(28, 45, 0)]:
		await _wait_until(func(): return not docks._free_slot(b, main.flight.cls, b.world, true).is_empty(), 40.0)
		var at := Galaxy.docks_of(b)[docks._free_slot(b, main.flight.cls, b.world, true).st] as Transform3D
		var slot := DockingStation.slot(4)
		_teleport(at * (slot + off), -at.basis.z, 2.0)
		await _wait(0.1)
		var offered: Dictionary = main._landing()
		main.land_here()
		if off.y == 75.0:
			await _wait(0.6)
			await _shot("t04b_coming_down")
		await _wait_until(func(): return get_tree().paused or main.landed.is_empty(), 15.0)
		print("tour: %s off a side slot: %s" % [off, "no: '%s'" % offered.why if main.landed.is_empty() else "in, %.1f m from the middle of slot %d, hull %.0f" % [main._to_world(main.flight.pos).distance_to(main.landed.slot_at), main.dock.get("slot", -1), main.hull]])
		if not main.landed.is_empty() and off.y == 40.0:
			var had: float = main.me.wealth
			var e := InputEventKey.new()
			e.physical_keycode = KEY_KP_MULTIPLY
			e.pressed = true
			e.device = OURS
			Input.parse_input_event(e)
			await _wait(0.3)
			print("tour: numpad * in port: %.0f credits, from %.0f; it says '%s'" % [main.me.wealth, had, main.landing_menu._note.text])
			main.landing_menu.show_tab(3)
			await _wait(0.2)
			await _shot("t04c_jobs")
		main.take_off()
	# At a column, nose on and fast.
	main.switch_ship(Hulls.of(Hulls.WARSHIP))
	_teleport(xf * Vector3(DockingStation.COL_X, 30.0, 260.0), -xf.basis.z, 80.0)
	await _wait(4.0)
	print("tour: flown at a column: now %s from it at %.0f m/s" % [xf.affine_inverse() * main._to_world(main.flight.pos) - Vector3(DockingStation.COL_X, 30.0, 0.0), main.flight.velocity.length()])
	# Coming and going, for a while.
	_teleport(xf * Vector3(-260.0, 150.0, 900.0), xf.basis * Vector3(260.0, -150.0, -900.0), 0.0)
	var from: float = main.elapsed
	var tally := {}
	var turns := {}
	var was := {}
	var worst := INF
	var through := {}
	var frames: Array = []
	var shot := false
	while main.elapsed - from < 60.0:
		await _wait(0.1)
		frames.append(1000.0 / maxf(1.0, Engine.get_frames_per_second()))
		for v in docks.visits:
			if was.get(v.ship.id, "") != v.state:
				tally[v.state] = tally.get(v.state, 0) + 1
				turns[v.ship.id] = turns.get(v.ship.id, []) + ["%s %s %.1f" % [v.state, v.ship.fleet, main.elapsed - from]]
				was[v.ship.id] = v.state
		for s in space.combat.ships:
			worst = minf(worst, Galaxy.clearance(s.pos))
			if docks.push(SpaceFlight.capsule(s.hull, s.pos, s.dir)).length() > 1.0:
				var near: Array = docks.by(s.pos, 200.0)
				through[s.id] = "%s, %s, at %s, %.0f m/s" % [s.hull.name, was.get(s.id, "passing"), ((near[0].xf as Transform3D).affine_inverse() * (s.pos as Vector3)).round() if not near.is_empty() else "?", s.speed]
		if not shot and main.elapsed - from > 25.0:
			shot = true
			await _shot("t05_traffic")
	print("tour: in a minute: %s; nearest to the ground %.0f m; through a station: %s; frame %.1f ms, at worst %.1f" % [tally, worst, through.values(), frames.reduce(func(a, x): return a + x) / frames.size(), frames.max()])
	for id in turns:
		if turns[id].size() > 4:
			print("tour: ship %d can't make up its mind: %s" % [id, turns[id].slice(0, 8)])
	await _shot("t06_later")
	# Places looked up.
	main.switch_ship(Hulls.of(Hulls.SCOUT))
	for kind in ["planet", "dock", "gate"]:
		var there: Array = main.places.filter(func(p): return p.kind == kind and p.near)
		if there.is_empty():
			continue
		var p: Dictionary = there[0]
		var back: float = (p.radius as float) * 6.0 + 300.0
		_teleport((p.pos as Vector3) + Vector3(0.3, 0.2, 1.0).normalized() * back, Vector3(-0.3, -0.2, -1.0), 0.0)
		await _wait(0.6)
		main.target_id = ""
		main.cycle_target()
		await _wait(0.2)
		print("tour: Tab at %s: %s, %s" % [p.name, main.marked().get("name", "-"), main.hud.target.get("about", [])])
		await _shot("t07_%s" % kind)


## A planet's defences: how far apart they are, one on its own, the end of a dock's column, and a battery up out of the ground.
func _defences_look(b: Dictionary, docks: Docks) -> void:
	var port: Dictionary = docks.ports[b.id]
	var at: Array = port.towers.map(func(t): return t.xf.origin)
	for i in at.size():
		var least := INF
		for k in at.size():
			if k != i:
				least = minf(least, (at[i] as Vector3).distance_to(at[k]))
		print("tour: tower %d, %s, %.0f m up, the nearest other %.0f m off" % [i, "a dock's" if port.towers[i].dock >= 0 else "alone", (at[i] as Vector3).distance_to(b.world) - b.radius, least])
	# And the testing keys: money still comes, and the numpad doesn't change ship any more.
	for code in [KEY_KP_1, KEY_KP_ADD, KEY_KP_MULTIPLY]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = true
		main._unhandled_input(e)
		print("tour: %s: %s, %.0f credits" % [OS.get_keycode_string(code), main.flight.cls.name, main.me.wealth])
	port.held = true   # as in a siege
	await _wait(6.0)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main.ship.visible = false
	main.hud.visible = false
	var r: float = b.radius
	var mid: Vector3 = main.space_world.to_global(b.world)
	var off := mid - (b.world as Vector3)
	var cam: Camera3D = main.camera
	cam.look_at_from_position(mid + Vector3(0.5, 0.45, 1.0).normalized() * (r + 1900.0), mid)
	await _shot("t10_all")
	var alone: int = range(at.size()).filter(func(i): return port.towers[i].dock < 0)[0]
	var out: Vector3 = ((at[alone] as Vector3) - (b.world as Vector3)).normalized()
	cam.look_at_from_position((at[alone] as Vector3) + off + (out + out.cross(Vector3.UP)).normalized() * 62.0 + Vector3.UP * 18.0, (at[alone] as Vector3) + off)
	await _shot("t11_alone")
	var top: Vector3 = docks.eye(port, 0).origin
	cam.look_at_from_position(top + off + port.towers[0].xf.basis * Vector3(-50.0, 22.0, 60.0), top + off)
	await _shot("t12_column")
	var g: Transform3D = port.grounds[0]
	cam.look_at_from_position(g.origin + off + g.basis.y * 26.0 + g.basis.x * 44.0, g.origin + off + g.basis.y * 3.0)
	await _shot("t13_battery")
	main.process_mode = Node.PROCESS_MODE_INHERIT


## Signing on with an armada (MIL-28): the board, the muster, standing by, the march, the siege and a battle at a
## gate; or with --foe, an army that's hostile to the player; or with --guard, holding a planet near revolt (MSN-17).
func _army_part() -> void:
	var args := OS.get_cmdline_user_args()
	main.input_override = {"thrust": 0.0}
	main.switch_ship(Hulls.of(Hulls.WARSHIP))
	var ambient: Ambient = main.space_world.ambient
	var fleets: Fleets = main.space_world.fleets
	var menu: Control = main.landing_menu
	var want_guard: bool = "--guard" in args
	var offers := _army_offers(want_guard)
	if offers.is_empty():
		print("tour: nobody's hiring")
		return
	var j: Dictionary = offers[0]
	var home: int = j.to if j.guard else j.at
	_land_at(home)
	menu.show_tab(3)
	await _wait(0.2)
	await _shot("g01_board")
	for o in Galaxy.sim.board():
		if o.army == j.army:
			j = o
	if "--foe" in args:
		await _army_foe(j.army, home)
		return
	await menu._accept(j)
	print("tour: %s: %s; '%s'" % [Jobs.title(j), Jobs.terms(j), menu._note.text])
	menu.show_tab(0)
	await _wait(0.2)
	await _shot("g02_on_duty")
	main.take_off()
	await _wait(1.0)
	var key := "a%d" % j.army
	var b: Dictionary = Galaxy.bodies[home]
	_teleport((b.world as Vector3) + Vector3((b.radius as float) + 1900.0, 250.0, 0.0), Vector3(-1, -0.1, 0), 0.0)
	await _wait(2.5)
	if not j.guard:
		var place := fleets.place_for(j.army, home)
		var dir: Vector3 = place.dir
		_teleport(Fleets.your_place(place) - dir * 700.0 + Vector3.UP * 160.0, dir - Vector3.UP * 0.2, 0.0)
		await _wait(12.0)
	print("tour: off %s: '%s'  %s; on screen %s" % [b.name, main.msg, Jobs.status(main.job), fleets.fleets.has(key) and fleets._on_screen(fleets.fleets[key])])
	await _shot("g03_muster")
	if j.guard:
		ambient._duty_t = 0.2
		await _wait(3.0)
		print("tour: raid: '%s', groups %s" % [main.msg, ambient.groups.map(func(g): return "%s x%d %s" % [g.name, g.ships.size(), g.mode])])
		main.target_nearest()
		await _wait(6.0)
		await _shot("g04_raid")
		_land_at(home)
		for i in 6:
			main.stand_by()
			print("tour: stood by: '%s'  %s" % [menu._note.text, Jobs.status(main.job) if not main.job.is_empty() else "no job"])
			if main.landed.get("alarm", false):
				await _shot("g05_alarm")
				main.take_off()
				await _wait(3.0)
				print("tour: up: '%s', groups %s" % [main.msg, ambient.groups.filter(func(g): return g.has("versus")).map(func(g): return "%s x%d %s" % [g.name, g.ships.size(), g.mode])])
				if i == 0:
					main.target_nearest()
					await _wait(4.0)
					await _shot("g05b_raiders")
				_land_at(home)
		menu.show_tab(3)
		menu._abandon()
		print("tour: left: '%s'" % menu._note.text)
		return
	_land_at(home)
	for i in 4:
		main.stand_by()
		print("tour: stood by: '%s'  %s" % [menu._note.text, Jobs.status(main.job) if not main.job.is_empty() else "no job"])
		if main.job.is_empty() or int(main.job.action) != Jobs.MUSTER:
			break
	await _shot("g06_stood_by")
	# Most come to nothing: on to the next, until one sets out.
	for i in 20:
		if not main.job.is_empty():
			break
		main.take_off()
		offers = _army_offers(false)
		if offers.is_empty():
			break
		j = offers[i % offers.size()]
		_land_at(j.at)
		await menu._accept(j)
		for k in 4:
			main.stand_by()
			if main.job.is_empty() or int(main.job.action) != Jobs.MUSTER:
				break
		print("tour: another, %s, strength %.0f of %.0f: '%s'" % [Jobs.title(j), j.strength, j.hoped, menu._note.text])
	main.take_off()
	if main.job.is_empty():
		return
	key = "a%d" % main.job.army
	await _wait(6.0)
	var army: Dictionary = fleets.fleets.get(key, {})
	if not army.is_empty():
		var lead: Array = fleets._sample(army, army.s)
		print("tour: up again: %.0f m from the lead, %.0f degrees off its way, facing %.0f degrees off the lead" % [main._to_world(main.flight.pos).distance_to(lead[0]),
			rad_to_deg(main.flight.forward().angle_to(lead[1])), rad_to_deg(main.flight.forward().angle_to((lead[0] as Vector3) - main._to_world(main.flight.pos)))])
	await _shot("g06b_setting_out")
	if not army.is_empty():
		var with: Array = main.contacts.filter(func(c): return main._with_us(c.ship) and Trail.why_not(c.ship, main._to_world(main.flight.pos), main.flight.forward()) == "")
		print("tour: %d of the armada in sight, %d of them to be followed from here" % [main.contacts.filter(func(c): return main._with_us(c.ship)).size(), with.size()])
		if not with.is_empty():
			main.target_id = with[0].id
			await _wait(0.1)
			main.follow()
			var gap: Array = []
			for i in 100:
				await _wait(0.2)
				if main.trail != null and not main.trail.over:
					gap.append((main.trail.lead.pos as Vector3).distance_to(main._to_world(main.flight.pos)))
			print("tour: following %s for 20 s: %s m off, hull %.0f, trail %s" % [with[0].name, "%.0f to %.0f" % [gap.min(), gap.max()] if not gap.is_empty() else "-", main.hull, main.trail != null])
			await _shot("g06c_following")
			if main.trail != null:
				main._let_go()
	# With it wherever it goes, and past the empty stretches.
	var t0: float = main.elapsed
	var said := ""
	var shots := {}
	while not main.job.is_empty() and main.elapsed - t0 < 150.0:
		if main.msg != said:
			said = main.msg
			print("tour: %5.1f s  day %d  %s  |  %s" % [main.elapsed - t0, Galaxy.day(), said, Jobs.status(main.job)])
		var where: Vector3 = fleets.army_place(main.job.army_position)
		var p: Vector3 = main._to_world(main.flight.pos)
		var act: int = int(main.job.action)
		if p.distance_to(where) > 2200.0:
			_teleport(space_clear(where + Vector3(300, 250, 1300)), Vector3(-0.2, -0.18, -1), 0.0)
		main.hull = maxf(main.hull, 60.0)
		var f: Dictionary = fleets.fleets.get(key, {})
		var on: bool = not f.is_empty() and fleets._on_screen(f)
		var what: String = "battle" if on and f.stage >= 0 else str(act)
		if on and not shots.has(what):
			await _wait(1.5)
			shots[what] = true
			main.target_nearest()
			await _wait(0.1)
			print("tour: army doing %s with %d ships, %d on screen, friend %s" % [what, f.info.ships.size(), f.recs.filter(func(r): return not r.ship.is_empty()).size(), fleets.is_friend(f.recs[0].ship) if not f.recs[0].ship.is_empty() else "?"])
			await _shot("g07_army_%s" % what)
		if act == Jobs.MARCH or act == Jobs.HOLD:
			Galaxy.sim.advance_game_seconds(86400 / 8)
		await _wait(0.5)
	print("tour: after %.0f s: %s; '%s'" % [main.elapsed - t0, Jobs.status(main.job) if not main.job.is_empty() else "no job", main.msg])
	# A battle at a gate, wherever there is one: it's fought here like any in open space.
	if not main.job.is_empty():
		Galaxy.sim.abandon()
	for i in 400:
		var there := {}
		for t in Galaxy.sim.travellers(Vector2(4, 4), 100.0, false):
			if t.army >= 0 and t.battle >= 0 and t.from.node >= 0:
				there[t.battle] = there.get(t.battle, []) + [t]
		for id in there:
			if there[id].size() < 2 or there[id].any(func(t): return t.ships.size() < 4):
				continue
			var at: Vector3 = Galaxy.net.sites[Galaxy.node_site[there[id][0].from.node]].pos
			_teleport(space_clear(at + Vector3(0, 700, 3300)), Vector3(0, -0.15, -1), 0.0)
			await _wait(3.0)
			print("tour: battle at a gate, day %d: %s; fought here %s; '%s'" % [Galaxy.day(), there[id].map(func(t): return "%s side %d: %d ships" % [t.name, t.side, t.ships.size()]), fleets.fights.keys(), main.msg])
			await _wait(10.0)
			await _shot("g09_gate_battle")
			var began: float = main.elapsed
			while fleets.fights.has(id) and main.elapsed - began < 60.0:
				await _wait(1.0)
			print("tour: %s after %.0f s, '%s'" % ["over" if not fleets.fights.has(id) else "still going", main.elapsed - began, main.msg])
			return
		Galaxy.sim.advance_game_seconds(86400 / 4)
	print("tour: no battle at a gate to speak of in 100 days")


## What the player could sign on with, the likeliest to set out and the biggest first, as soon as there's any.
func _army_offers(guards: bool) -> Array:
	var offers: Array = []
	for i in 120:
		var ports := 0
		var at := {}
		for b in Galaxy.bodies:
			if Galaxy.owners[b.id] == Galaxy.PIRATES:
				continue
			ports += 1
			Galaxy.sim.dock(b.id)
			for j in Galaxy.sim.board():
				if j.army >= 0 and j.why == "" and j.guard == guards and (guards or not j.relief):
					at[b.id] = true
					offers.append(j)
		if not offers.is_empty():
			print("tour: day %d: %d offers at %d of %d ports, for %s a day" % [Galaxy.day(), offers.size(), at.size(), ports, _spread_of(offers)])
			break
		Galaxy.sim.advance_game_seconds(86400 * 2)
	offers.sort_custom(func(a, b): return a.strength * minf(1.0, a.strength / a.hoped) > b.strength * minf(1.0, b.strength / b.hoped))
	return offers


func space_clear(p: Vector3) -> Vector3:
	return main.space_world.off_planets(p, 150.0)


## An army the player has crossed: it sends someone after them, and they go back to it.
func _army_foe(army: int, home: int) -> void:
	var fleets: Fleets = main.space_world.fleets
	main.take_off()
	var b: Dictionary = Galaxy.bodies[home]
	_teleport((b.world as Vector3) + Vector3((b.radius as float) + 1900.0, 250.0, 0.0), Vector3(-1, -0.1, 0), 0.0)
	await _wait(2.5)
	var key := "a%d" % army
	var f: Dictionary = fleets.fleets.get(key, {})
	if f.is_empty():
		print("tour: it isn't here")
		return
	print("tour: %d ships of it, sends %s" % [f.recs.size(), Galaxy.sim.army_sends(army)])
	var shown: Array = f.recs.filter(func(r): return not r.ship.is_empty())
	if shown.is_empty():   # it's in a siege by now, or too far off to be flying here: nobody to cross
		print("tour: none of its ships are flying here")
		return
	fleets.hit(shown[0].ship)
	var t0: float = main.elapsed
	var said := ""
	var shot := false
	while main.elapsed - t0 < 60.0:
		await _wait(0.5)
		main.hull = maxf(main.hull, 60.0)
		if main.msg != said:
			said = main.msg
			var out: Array = fleets.fleets.values().filter(func(g): return g.has("from"))
			print("tour: %5.1f s  %s  |  out: %s, army %d on screen" % [main.elapsed - t0, said, out.map(func(g): return "%s x%d %s" % [g.key, g.recs.size(), g.mode]), f.recs.size()])
		if main.elapsed - t0 > 12.0 and not shot:
			shot = true
			main.target_nearest()
			await _wait(0.2)
			await _shot("g10_hostile_army")
		if main.elapsed - t0 > 20.0 and fleets.fleets.values().any(func(g): return g.has("from")):
			var p: Vector3 = main._to_world(main.flight.pos)
			_teleport(p + Vector3(5200.0, 0, 0), Vector3.LEFT, 0.0)
			await _wait(3.0)
			print("tour: ran for it: '%s', out %d, army %d ships" % [main.msg, fleets.fleets.values().filter(func(g): return g.has("from")).size(), fleets.fleets.get(key, {"recs": []}).recs.size()])
			return


static func _spread_of(offers: Array) -> String:
	var pay: Array = offers.map(func(j): return j.pay)
	pay.sort()
	return "%d to %d" % [pay[0], pay[-1]]


## Seeing traders through (TRD-15), and hunting a real pirate fleet down (PIR-23).
func _work_part() -> void:
	main.input_override = {"thrust": 0.0}
	main.switch_ship(Hulls.of(Hulls.WARSHIP))
	var ambient: Ambient = main.space_world.ambient
	var fleets: Fleets = main.space_world.fleets
	var menu: Control = main.landing_menu
	var escorts: Array = []
	var hunts: Array = []
	var ports := 0
	for b in Galaxy.bodies:
		if Galaxy.owners[b.id] == Galaxy.PIRATES:
			continue
		ports += 1
		Galaxy.sim.dock(b.id)
		for j in Galaxy.sim.board():
			if j.quarry >= 0:
				hunts.append(j)
			elif int(j.kind) == Jobs.ESCORT:
				escorts.append(j)
	print("tour: %d ports, %d escorts at %d of them for %s, %d hunts at %d for %s" % [ports, escorts.size(), _spread(escorts), escorts.map(func(j): return roundi(j.pay)),
		hunts.size(), _spread(hunts), hunts.map(func(j): return "%s %d" % [j.quarry_name, j.pay])])
	escorts.sort_custom(func(a, b): return a.days < b.days)
	if not escorts.is_empty() and "--hunt" not in OS.get_cmdline_user_args():
		var j: Dictionary = escorts[0]
		_land_at(j.at)
		menu.show_tab(3)
		await _wait(0.2)
		await _shot("k01_board")
		await menu._accept(j)
		print("tour: %s: %s; '%s'" % [Jobs.title(j), Jobs.terms(j), menu._note.text])
		main.take_off()
		await _wait(1.5)
		var t0: float = main.elapsed
		var said := ""
		var shot := 0
		var hit := 0.0
		while ambient.convoy != "" and main.elapsed - t0 < 200.0:
			await _wait(0.25)
			if main.msg != said:
				said = main.msg
				print("tour: %5.1f s  %s" % [main.elapsed - t0, said])
			var g: Dictionary = ambient._by_key(ambient.convoy)
			if g.is_empty():
				continue
			var lead: Dictionary = g.ships[0]
			var p: Vector3 = main._to_world(main.flight.pos)
			if p.distance_to(lead.pos) > 900.0 or shot == 0:
				_teleport((lead.pos as Vector3) - (lead.dir as Vector3) * 330.0 + Vector3(60, 50, 0), lead.dir, 40.0)
			main.hull = maxf(main.hull, 50.0)
			# Past the empty stretches.
			if g.versus == "" and not g.waiting:
				if hit == 0.0:
					g.waves = [0.0]
				elif ambient._to_go(g) > 1200.0:
					var on: Vector3 = (g.way[-1] as Vector3) - (g.way[-1] as Vector3 - (lead.pos as Vector3)).normalized() * 1000.0 - (lead.pos as Vector3)
					for s in g.ships:
						s.pos += on
					g.way = [g.way[-1]]
			if shot == 0:
				shot = 1
				await _wait(0.3)
				await _shot("k02_together")
			if g.versus != "":
				hit += 0.25
				var foe: Dictionary = ambient._by_key(g.versus)
				if shot == 1 and hit > 14.0:
					shot = 2
					main.target_nearest()
					await _wait(0.2)
					await _shot("k03_ambush")
				if fposmod(hit, 12.0) < 0.2 and hit > 12.0 and not foe.is_empty():
					print("tour: traders' hulls %s; pirates %d; mine %.0f" % [g.ships.map(func(s): return "%d/%d" % [s.hp, s.max_hp]), foe.ships.size(), main.hull])
					main.space_world.combat._damage_ship(foe.ships[0], 99999.0)
		print("tour: after %.0f s: %s; '%s'" % [main.elapsed - t0, Jobs.status(main.job) if not main.job.is_empty() else "no job", main.msg])
		await _wait(0.8)
		print("tour: the news: '%s'" % main.hud.news)
		await _shot("k03b_news")
		if not main.job.is_empty() and main.job.over:
			_land_at(j.to)
			await _wait(0.2)
			print("tour: %s" % menu._note.text)
			main.take_off()
		elif not main.job.is_empty():
			Galaxy.sim.abandon()
	if main.station == 3:
		main.zone = main._haven()
		main._pod_down()
		await _wait(1.0)
		main.take_off()
	await _wait(1.0)
	main.switch_ship(Hulls.of(Hulls.WARSHIP))
	if hunts.is_empty() or "--hunt" not in OS.get_cmdline_user_args():
		return
	var h: Dictionary = hunts[0]
	_land_at(h.at)
	menu.show_tab(3)
	await _wait(0.2)
	await _shot("k04_hunt_board")
	await menu._accept(h)
	print("tour: %s: %s; '%s'" % [Jobs.title(h), Jobs.terms(h), menu._note.text])
	main.take_off()
	await _wait(0.8)
	print("tour: %s" % Jobs.status(main.job))
	main.toggle_map()
	await _wait(0.3)
	await _shot("k05_hunt_map")
	main.toggle_map()
	# Go where it is, as if the player had found it.
	for i in 60:
		var q: Dictionary = {}
		for t in Galaxy.sim.travellers(Vector2(4, 4), 100.0, false):
			if t.leader == h.quarry:
				q = t
		if not q.is_empty():
			var at := Galaxy.to_world(q.position)
			_teleport(at + Vector3(0, 300, 1500), Vector3(0, -0.2, -1), 0.0)
			await _wait(2.0)
			if fleets.fleets.has(str(h.quarry)) and fleets._on_screen(fleets.fleets[str(h.quarry)]):
				break
		Galaxy.sim.advance_game_seconds(86400 / 2)
		await _wait(0.1)
	print("tour: found it %s, '%s', %s" % [fleets.fleets.has(str(h.quarry)), main.msg, Jobs.status(main.job) if not main.job.is_empty() else "no job"])
	var f: Dictionary = fleets.fleets.get(str(h.quarry), {})
	if f.is_empty() or main.job.is_empty():
		return
	_teleport(fleets._where(f) + Vector3(0, 100, 500), Vector3(0, -0.2, -1), 0.0)
	main.target_nearest()
	await _wait(0.4)
	await _shot("k06_quarry")
	while not f.recs.is_empty() and not main.job.is_empty() and not main.job.over:
		var rec: Dictionary = f.recs.filter(func(r): return not r.ship.is_empty())[0]
		fleets.hit(rec.ship)
		main.space_world.combat._damage_ship(rec.ship, 99999.0)
		main.hull = main.flight.cls.hull
		main._me_t = 0.0
		await _wait(0.8)
		print("tour: '%s'  %s" % [main.msg, Jobs.status(main.job) if not main.job.is_empty() else "no job"])
	if not main.job.is_empty():
		_land_at(main.job.at)
		await _wait(0.2)
		print("tour: %s" % menu._note.text)
		main.take_off()


static func _spread(jobs: Array) -> int:
	var at := {}
	for j in jobs:
		at[j.at] = true
	return at.size()


## Two of the simulation's fleets set on each other near the player, to be fought out here: once to watch, once to
## join; then a trader with pirates on it.
func _battle_part() -> void:
	var fleets: Fleets = main.space_world.fleets
	var combat: Combat = main.space_world.combat
	main.input_override = {"thrust": 0.0}
	main.switch_ship(Hulls.of(Hulls.WARSHIP))
	var at: Vector3 = main._to_world(main.flight.pos)
	var home := at
	for i in 40:
		var p := at + Vector3(fposmod(i * 7919.0, 40000.0) - 20000.0, 0.0, fposmod(i * 104729.0, 40000.0) - 20000.0)
		if Galaxy.clearance(p) > 4000.0:
			at = p
			break
	for round in 2:
		_teleport(at + Vector3(0, 250, 1400), Vector3(0, -0.15, -1), 0.0)
		await _wait(0.6)
		var b := _set_to(at)
		if b < 0:
			print("tour: nobody to fight just now")
			break
		fleets._poll = 0.0
		await _wait_until(func(): return fleets.fights.has(b), 5.0)
		print("tour: battle %d fought here %s, msg '%s'" % [b, fleets.fights.has(b), main.msg])
		await _wait(1.5)
		if round == 1:
			await _wait(0.1)
			for c in main.contacts:
				if c.ship.get("crew") == fleets and fleets.fleets[c.ship.fleet].stage == b and not c.pirate:
					main.target_id = c.id
			var t: Dictionary = main.target()
			if t.is_empty():
				print("tour: it's over already")
				break
			main.join_fight()
			print("tour: J on %s, msg '%s', friend %s" % [t.get("name", "-"), main.msg, t.ship.crew.is_friend(t.ship)])
		var t0: float = main.elapsed
		var last := Time.get_ticks_usec()
		var frames: Array = []
		var shot := 0
		var said: String = ""
		while fleets.fights.has(b) and main.elapsed - t0 < 110.0:
			await get_tree().process_frame
			frames.append((Time.get_ticks_usec() - last) / 1000.0)
			last = Time.get_ticks_usec()
			if main.msg != said:
				said = main.msg
				print("tour: %5.1f s  %s" % [main.elapsed - t0, said])
			for s in combat.ships:
				if round == 0 and s.side.on_player and s.kind == "sim" and s.ai.mode != "path" and not s.has("told"):
					s.told = true
					print("tour: %5.1f s  after the player: %s of %s, mode %s, side %s, msg '%s'" % [main.elapsed - t0, s.name, s.fleet, s.ai.mode, s.side, main.msg])
			var near: Array = fleets._in_fight(b).filter(func(f): return not f.recs.is_empty())
			if not near.is_empty() and main.elapsed - t0 > 4.0 + 12.0 * shot and shot < 4:
				shot += 1
				var c := Vector3.ZERO
				var n := 0
				for f in near:
					for r in f.recs:
						if not r.ship.is_empty():
							c += r.ship.pos
							n += 1
				c /= maxi(n, 1)
				_teleport(c + Vector3(120, 160, 700), Vector3(-0.15, -0.2, -1).normalized(), 0.0)
				main.target_nearest()
				await _wait(0.2)
				print("tour: %d s in, %s, %d rounds and %d missiles in the air, hull %.0f" % [main.elapsed - t0, near.map(func(f): return "%s side %d: %d ships, %s" % [f.info.name, f.info.side, f.recs.size(), f.mode]), combat.rounds.size(), combat.missiles.size(), main.hull])
				await _shot("b%d_%d" % [round, shot])
				last = Time.get_ticks_usec()
		frames.sort()
		print("tour: over %s after %.0f s, frame ms middle %.1f, 99 in 100 under %.1f, msg '%s', owed %.0f, hull %.0f" % [not fleets.fights.has(b), main.elapsed - t0,
			frames[frames.size() / 2], frames[frames.size() * 99 / 100], main.msg, Galaxy.sim.owed(), main.hull])
		fleets.release_all()
		if main.station == 3:
			main.zone = main._haven()
			main._pod_down()
			await _wait(1.0)
			main.take_off()
			await _wait(0.5)
			main.switch_ship(Hulls.of(Hulls.WARSHIP))
		main.hull = main.flight.cls.hull

	var ambient: Ambient = main.space_world.ambient
	ambient.area.power = 1.0
	ambient._area_t = 1000.0
	_teleport(home, Vector3.FORWARD, 0.0)
	await _wait(0.5)
	for g in ambient.groups.duplicate():
		g.way = [Vector3.ZERO]
	var trader := {}
	for i in 60:
		trader = ambient.traffic(main._to_world(main.flight.pos))
		if not trader.is_empty() and trader.kind == "trader" and trader.good != "":
			break
		trader = {}
	if trader.is_empty():
		print("tour: no trader to set upon")
		return
	if trader.versus == "":
		ambient.set_upon(trader)
	var pirates: Dictionary = ambient._by_key(trader.versus)
	_teleport((trader.ships[0].pos as Vector3) + Vector3(0, 80, 900), Vector3(0, -0.1, -1), 0.0)
	await _wait(3.0)
	print("tour: %s with %d ships, %s; %d pirates; %s; msg '%s'" % [trader.name, trader.ships.size(), trader.mode, pirates.ships.size(), ambient.about(trader.ships[0]), main.msg])
	await _shot("b2_help")
	ambient.ask_to_join(trader.ships[0])
	await _wait(1.0)
	print("tour: helping: friend %s, pirates hostile %s, msg '%s'" % [ambient.is_friend(trader.ships[0]) if not trader.ships.is_empty() else "-", pirates.hostile, main.msg])
	for s in pirates.ships.duplicate():
		combat._damage_ship(s, 99999.0)
	await _wait(1.5)
	print("tour: saved: mode %s, msg '%s'" % [trader.mode, main.msg])


## Sets a pirate on someone, both moved to about here. Returns the battle, or -1.
func _set_to(at: Vector3) -> int:
	var pirates: Array = []
	var others: Array = []
	for t in Galaxy.sim.travellers(Vector2.ZERO, 1e9, false):
		if t.army >= 0 or t.battle >= 0 or t.staged:
			continue
		if t.pirate:
			pirates.append(t)
		elif t.faction >= 0:
			others.append(t)
	# As even a fight as there is, and not a small one.
	for list in [pirates, others]:
		for t in list:
			t.combat = Galaxy.sim.character(t.leader).combat
		list.sort_custom(func(a, b): return absf(a.combat - 8.0) < absf(b.combat - 8.0))
	for p in pirates:
		others.sort_custom(func(a, b): return absf(a.combat - p.combat) < absf(b.combat - p.combat))
		for o in others:
			var b: int = Galaxy.sim.start_battle(p.leader, o.leader, Vector2(at.x, at.z) / Galaxy.WIDTH)
			if b >= 0:
				return b
	return -1


## Ships with bays: a pirates' warship and what comes out of it, then the player's own capital ship set upon; and missiles
## running out.
## The outfitter (MIL-37): a gunboat, a capital ship and a culture's ship changed about at a yard, and then flown.
func _outfit_part() -> void:
	main.input_override = {"thrust": 0.0}
	var menu: Control = main.landing_menu
	var page: Outfitter = menu.outfitter
	var combat: Combat = main.space_world.combat
	Galaxy.sim.grant(5e6)
	_land_at(Galaxy.home)
	await _wait(1.0)
	menu.show_tab(2)
	await _shot("outfit_01_yard")
	_click(_button_saying(menu, "Outfit it"))
	await _wait(0.4)
	print("tour: the page opens with a click: %s; in stock here: %s" % [page.visible, Fittings.PARTS.keys().filter(func(p): return page._has(p))])
	await _shot("outfit_02_shuttle")
	page.close()
	menu.every_ship = true
	var ship := func(cls: int, how: String) -> void:
		for o in Galaxy.sim.yard(true):
			if int(o["class"]) == cls:
				menu.call(how, o.variant, Hulls.of(cls).name)
	var put := func(part: String) -> void:
		page.put(Fittings.one(part))
		print("tour: %s on %s: %s" % [part, page._places[page.mount], page._note.text if page._note.text != "" else "planned, %.0f to pay, weight %d" % [page.cost(), Fittings.total(page.cls, page.plan)]])
	# A gunboat: an afterburner, and cannons of two makes in place of its missiles and its blocker.
	ship.call(Hulls.GUNBOAT, "_buy_ship")
	menu._outfit(0)
	await _wait(0.3)
	await _shot("outfit_03_gunboat")
	page.pick("engine")
	put.call("afterburner")
	page.pick("1.belly")
	await _wait(0.3)
	await _shot("outfit_04_square_mount")
	page.put({})
	put.call("Flaxian cannon")
	page.pick("0.chin")
	put.call("light cannon")
	await _wait(0.3)
	await _shot("outfit_05_planned")
	page._round = 2.6
	page._over = -1.2
	page._turn(0.0, 0.0)
	page._idle = 0.0
	await _wait(0.2)
	await _shot("outfit_06_from_below")
	var had: float = main.me.wealth
	var said: float = page.cost()
	page.settle()
	print("tour: %s; paid %.0f of %.0f said; the ship has: %s" % [page._note.text, had - (main.me.wealth as float), said, Hulls.weapons_text(main.flight.cls)])
	await _shot("outfit_07_done")
	page.close()
	# Big ones and small ones with other people's parts on them, for the look of it.
	for job in [[Hulls.CAPITAL, {"1.port": "missile launcher", "1.starboard": "heavy turret", "3.port": "Traxian turret", "3.starboard": "Flaxian cannon", "engine": "afterburner"}],
			[Hulls.BATTLESHIP, {"Q4": "laser turret", "F3": "heavy cannon", "F9": "Traxian cannon", "F2": "Flaxian cannon", "engine": "afterburner"}],
			[Hulls.WASP, {"F1": "heavy cannon", "engine": "afterburner"}], [Hulls.SCOUT, {"0.port": "Traxian cannon", "0.belly": "standard blocker", "engine": "afterburner"}],
			[Hulls.FREIGHTER, {"0.top": "heavy turret", "engine": "afterburner", "6.shelf1": "heavy cannon"}]]:
		ship.call(job[0], "_add_ship")
		var which: int = main.me.fleet.size() - 1
		menu._outfit(which)
		for mount in job[1]:
			page.pick(mount)
			put.call(job[1][mount])
		await _wait(0.3)
		var name: String = (Hulls.SHIPS[job[0]].name as String).to_lower().replace(" ", "_")
		await _shot("outfit_10_%s" % name)
		page._round = 0.5
		page._over = 0.1
		page._turn(0.0, 0.0)
		page._idle = 0.0
		await _wait(0.1)
		await _shot("outfit_11_%s_astern" % name)
		page.settle()
		print("tour: the %s: %s %s" % [name, page._note.text, main.me.fleet[which].parts])
		page.close()
		if job[0] in [Hulls.CAPITAL, Hulls.BATTLESHIP, Hulls.FREIGHTER]:
			menu._sell_ship(which, name)
	# Every ship with its open mounts filled, from over it and from under: another turret where one goes, and a gun anywhere else.
	for cls in Hulls.COUNT:
		page.open({"back": 0.5, "fleet": [{"class": cls, "parts": ""}]}, 0, true)
		for mount in page.plan:
			if page.plan[mount] == null and mount != Fittings.ENGINE:
				page.plan[mount] = Fittings.one("light turret" if Fittings.stands(cls, mount, "light turret") else "light cannon")
		page._start(page.plan)
		for over in [0.25, -0.95]:
			page._round = deg_to_rad(215.0)
			page._over = over
			page._turn(0.0, 0.0)
			page._idle = 0.0
			await _wait(0.1)
			await _shot("outfit_20_%02d_%s" % [cls, "over" if over > 0.0 else "under"])
	page.close()
	menu.show_tab(2)
	await _wait(0.2)
	await _shot("outfit_12_fleet")
	# Out to fly it: each make of cannon fires at its own rate, and the afterburner lights.
	main.take_off()
	await _wait_until(func(): return main.landed.is_empty(), 20.0)
	await _wait(4.0)
	print("tour: flying the %s with %d beside it: %s" % [main.flight.cls.name, main.space_world.wing.ships.size(), main.space_world.wing.ships.map(func(s): return Hulls.weapons_text(s.cls))])
	var fired := {}
	var seen := {}
	main.input_override = {"thrust": 0.0, "fire": true}
	var t0: float = main.elapsed
	while main.elapsed - t0 < 5.0:
		await get_tree().process_frame
		for r in combat.rounds:
			if r.side.get("player", false) and not seen.has(r.node):
				seen[r.node] = true
				fired[r.dmg] = (fired.get(r.dmg, 0) as int) + 1
	print("tour: in %.1f s from the helm, by damage: %s" % [main.elapsed - t0, fired])
	await _shot("outfit_13_firing")
	main.input_override = {"thrust": 1.0, "burn": true}
	var most := 0.0   # the planet's close, and slows a ship that gets near
	t0 = main.elapsed
	while main.elapsed - t0 < 3.0:
		await get_tree().process_frame
		most = maxf(most, main.flight.velocity.length())
	print("tour: afterburner: up to %.0f m/s where the ship's top speed is %.0f, %.0f fuel left" % [most, main.flight.cls.max_speed, main.fuel])
	await _shot("outfit_14_afterburner")
	main.input_override = {"thrust": 0.0}
	var parts: String = main.me.parts
	_land_at(Galaxy.home)
	await _wait(1.0)
	menu._outfit(0)
	await _wait(0.3)
	print("tour: back in port with %s: %s" % [main.me.parts, main.me.parts == parts])
	await _shot("outfit_15_again")


## The programs (MIL-39): bought at a yard, and then the ship flies round somebody hostile while the player's at the turret, and fires at them while
## the player's at the helm.
func _programs_part() -> void:
	main.input_override = {"thrust": 0.0}
	var menu: Control = main.landing_menu
	var page: Outfitter = menu.outfitter
	Galaxy.sim.grant(5e6)
	_land_at(Galaxy.home)
	await _wait(1.0)
	menu.show_tab(2)
	menu.every_ship = true
	menu._outfit(0)
	page.pick("gunner")
	page.put(Fittings.one("basic gunner"))
	print("tour: a gunner for a shuttle: '%s'" % page._note.text)
	await _shot("prog_01_no_turret")
	page.close()
	for o in Galaxy.sim.yard(true):
		if int(o["class"]) == Hulls.GUNBOAT:
			menu._buy_ship(o.variant, "Gunboat")
	menu._outfit(0)
	await _wait(0.3)
	page.pick("autopilot")
	await _wait(0.2)
	await _shot("prog_02_autopilots")
	page.put(Fittings.one("basic autopilot"))
	page.put(Fittings.one("expert autopilot"))
	page.pick("gunner")
	page.put(Fittings.one("advanced gunner"))
	await _wait(0.2)
	await _shot("prog_03_both_planned")
	print("tour: %.0f to pay; %s" % [page.cost(), Fittings.write(page.cls, page.plan)])
	page.settle()
	page.close()
	print("tour: %s; the ship's autopilot %s, gunner %s" % [page._note.text, main.flight.cls.autopilot, main.flight.cls.gunner])
	main.take_off()
	await _wait_until(func(): return main.landed.is_empty(), 20.0)
	main.space_world.ambient.clear()
	_teleport(main._to_world(main.flight.pos) + Vector3(2500, 200, 2500), Vector3.FORWARD, 20.0)
	await _press(KEY_H)
	await _wait(0.5)
	await _shot("prog_04_ships_page")
	main.status_menu.close()
	# To the turret with somebody hostile targeted: the ship flies itself round them.
	main.spawn_test_ship(KEY_O)
	await _wait(0.3)
	main.target_nearest()
	main.to_turret()
	await _wait(0.2)
	print("tour: at the turret, the autopilot's on: %s" % (main.autopilot != null))
	var s: Dictionary = main.target().ship
	s.hp = 1e6
	s.max_hp = 1e6
	var t0: float = main.elapsed
	var far: Array = []
	var shots := 0
	while main.elapsed - t0 < 60.0:
		await _wait(0.1)
		main.hull = main.flight.cls.hull
		if main.target().is_empty() or main.station != main.Station.TURRET:
			break
		var to: Vector3 = (main.target().pos as Vector3) - main._to_world(main.flight.pos)
		var way := to.normalized()
		main.turret_yaw = atan2(-way.x, -way.z)
		main.turret_pitch = asin(way.y)
		if main.elapsed - t0 > 30.0:
			far.append(to.length())
		if main.elapsed - t0 > 20.0 + 20.0 * shots and shots < 2:
			shots += 1
			await _shot("prog_05_at_the_turret_%d" % shots)
	print("tour: round them at %s m for %d looks, %.0f m/s of %.0f, '%s'" % ["%.0f to %.0f" % [far.min(), far.max()] if not far.is_empty() else "-", far.size(), main.flight.forward_speed(), main.flight.cls.max_speed, main._program_lines()])
	# Back to the helm: it's the player's, and the gunner fires.
	main.to_pilot()
	var hp: float = s.hp
	await _wait(6.0)
	print("tour: at the helm: autopilot %s; the gunner's on %s and has done %.0f damage" % [main.autopilot != null, main.gunner.foe.get("name", "nobody"), hp - (s.hp as float)])
	await _shot("prog_06_at_the_helm")
	# F from the helm, and a touch of it takes it back.
	await _press(KEY_F)
	var on: bool = main.autopilot != null
	await _wait(3.0)
	await _shot("prog_07_both_at_it")
	main.input_override = {"thrust": 1.0}
	await _wait(0.1)
	print("tour: F puts it on %s, W takes it off %s" % [on, main.autopilot == null])
	main.input_override = {"thrust": 0.0}
	# The target's lost, with another about: a good one finds it.
	await _press(KEY_F)
	main.spawn_test_ship(KEY_I)
	await _wait(0.3)
	var was: String = main.target_id
	s.hp = 1.0
	await _wait_until(func(): return main.target_id not in [was, ""], 20.0)
	await _wait(0.5)
	print("tour: the first is %s, and the target's now %s" % ["gone" if s.gone else "still there", main.target().get("name", "nobody")])
	main.to_turret()
	await _wait(8.0)
	await _shot("prog_08_the_next")
	# The player chooses somebody else, to hail them: it's left alone for a while, and then it's back to the enemy.
	for c in main.contacts:
		if not c.hostile and not c.test and not c.docked:
			main.target_id = c.id
			await _wait(4.0)
			var kept: bool = main.target_id == c.id
			main.hull = main.flight.cls.hull
			await _wait(8.0)
			print("tour: chose %s: still the target after 4 s %s, and after 12 s it's %s" % [c.name, kept, main.target().get("name", "nobody")])
			break
	main.hull = main.flight.cls.hull
	_land_at(Galaxy.home)
	await _wait(1.0)
	print("tour: in port: autopilot %s, the gunner's on %s, parts %s" % [main.autopilot != null, main.gunner.foe.get("name", "nobody"), main.me.parts])


func _button_saying(under: Node, text: String) -> Button:
	for b in under.find_children("*", "Button", true, false):
		if (b as Button).text == text and (b as Button).is_visible_in_tree():
			return b
	return null


## The player's own fleet (MIL-32).
func _wing_part() -> void:
	main.input_override = {"thrust": 0.0}   # and the mouse stays with whoever's at the machine
	var menu: Control = main.landing_menu
	menu.every_ship = true   # what this yard happens to have isn't the point
	var wing: Wing = main.space_world.wing
	var combat: Combat = main.space_world.combat
	var buy := func(cls: int, how: String) -> void:
		for o in Galaxy.sim.yard(true):
			if int(o["class"]) == cls:
				menu.call(how, o.variant, Hulls.of(cls).name)
		print("tour: %s; fleet %s, %d credits" % [menu._note.text, main.me.fleet.map(func(f): return Hulls.of(f["class"]).name), main.me.wealth])
	Galaxy.sim.grant(3e6)
	if "--road" in OS.get_cmdline_user_args():
		await _wing_road()
		return
	_land_at(Galaxy.home)
	await _wait(1.0)
	menu.show_tab(2)
	await _shot("wing_01_yard_before")
	buy.call(Hulls.WARSHIP, "_buy_ship")
	buy.call(Hulls.WARSHIP, "_add_ship")
	buy.call(Hulls.GUNBOAT, "_add_ship")
	buy.call(Hulls.FIGHTER, "_add_ship")
	await _wait(0.3)
	await _shot("wing_02_yard_after")
	main.take_off()
	await _wait(2.0)
	await _shot("wing_03_leaving")
	var home: Dictionary = Galaxy.bodies[Galaxy.home]
	_teleport(space_clear((home.world as Vector3) + Vector3(9000, 200, 0)), Vector3.RIGHT, 40.0)
	wing.stow()
	wing.bring_out(main._to_world(main.flight.pos), main.flight.forward())
	main.input_override = {"thrust": 1.0}
	await _wait(20.0)
	var off := func() -> Array: return wing.ships.map(func(s): return "-" if s.node.is_empty() else "%.0f m, %.0f m/s" % [(s.node.pos as Vector3).distance_to(main._to_world(main.flight.pos)), s.node.speed])
	print("tour: with them at %s, and the player at %.0f m/s" % [off.call(), main.flight.velocity.length()])
	await _shot("wing_04_formation")
	for i in 20:
		main.input_override = {"thrust": 1.0, "mouse": Vector2(25, 0)}
		await _wait(0.05)
	main.input_override = {"thrust": 1.0}
	await _wait(1.0)
	print("tour: in a turn, at %s" % [off.call()])
	await _shot("wing_05_turning")
	await _wait(3.0)
	await _shot("wing_05b_after_it")
	main.input_override = {"thrust": 0.0, "look": true, "mouse": Vector2(120, 6)}
	await _wait(0.4)
	main.input_override = {"thrust": 0.0, "look": true}
	await _wait(0.3)
	await _shot("wing_06_looking_back")
	main.input_override = {"thrust": 0.0}
	# What's in the bays, the player's and the other warship's.
	var small := func() -> Array: return wing.craft.map(func(c): return "%s of %s, %s" % [c.cls.name, "theirs" if c.of == null else "the other", "docked" if c.node.is_empty() else c.node.ai.mode])
	main.send_out()
	await _wait(8.0)
	print("tour: %s: %s" % [main.msg, small.call()])
	await _shot("wing_06b_undocked")
	combat._damage_ship(wing.craft[-1].node, 1e6, Combat.after_player())
	main.send_out()
	var back: bool = await _wait_until(func(): return wing.craft.all(func(c): return c.node.is_empty()), 40.0)
	print("tour: one lost, and docked %s: %s" % [back, small.call()])
	# Defensive: they go for whoever attacks.
	var here: Vector3 = main._to_world(main.flight.pos)
	var ambient: Ambient = main.space_world.ambient
	var band := ambient._group("pirate", Galaxy.PIRATES, "Pirates", [Hulls.of(Hulls.GUNBOAT), Hulls.of(Hulls.FIGHTER)], here + main.flight.forward() * 1700.0, here)
	await _wait(3.0)
	print("tour: defensive, pirates about: modes %s" % [wing.ships.map(func(s): return s.node.ai.mode)])
	ambient._turn(band, "fight")
	band.hostile = true
	await _wait(5.0)
	print("tour: attacked: modes %s" % [wing.ships.map(func(s): return s.node.ai.mode)])
	await _shot("wing_07_defending")
	var t0: float = main.elapsed
	await _wait_until(func(): return band.ships.is_empty(), 40.0)
	print("tour: %d of the pirates left after %.0f s; ours %s" % [band.ships.size(), main.elapsed - t0, wing.ships.map(func(s): return "%s %d%%" % [s.cls.name, 100.0 * s.node.hp / s.node.max_hp])])
	for s in band.ships.duplicate():
		combat.remove_ship(s)
	# Aggressive: they go for pirates who've done nothing yet.
	main.change_stance()
	main.hull = main.flight.cls.hull
	here = main._to_world(main.flight.pos)
	band = ambient._group("pirate", Galaxy.PIRATES, "Pirates", [Hulls.of(Hulls.GUNBOAT)], here + main.flight.forward() * 1700.0, here + main.flight.forward().cross(Vector3.UP) * 400.0)
	await _wait(3.0)
	print("tour: aggressive: modes %s, sought %d, msg %s" % [wing.ships.map(func(s): return s.node.ai.mode), combat.sought.size(), main.msg])
	await _shot("wing_08_aggressive")
	await _wait_until(func(): return band.ships.is_empty(), 30.0)
	print("tour: %d of them left%s; ours %s" % [band.ships.size(), "".join(band.ships.map(func(s): return ", %d%% at %d m, %s" % [100.0 * s.hp / s.max_hp, (s.pos as Vector3).distance_to(main._to_world(main.flight.pos)), s.ai.mode])), wing.ships.map(func(s): return s.node.ai.mode)])
	for s in band.ships.duplicate():
		combat.remove_ship(s)
	main.change_stance()
	# Set on somebody.
	here = main._to_world(main.flight.pos)
	band = ambient._group("patrol", Galaxy.owners[Galaxy.home], "A patrol", [Hulls.of(Hulls.FIGHTER)], here + main.flight.forward() * 1200.0, here + Vector3(5000, 0, 5000))
	await _wait(1.0)
	main.set_on()
	print("tour: E with nobody targeted: %s" % main.msg)
	main.target_id = "c%d" % band.ships[0].id
	await _wait(0.3)
	print("tour: offered: %s" % main.hud.offer)
	await _shot("wing_09_target")
	main.set_on()
	print("tour: E: %s" % main.msg)
	await _wait(3.0)
	await _shot("wing_10_attacking")
	await _wait_until(func(): return band.ships.is_empty(), 30.0)
	await _wait(1.0)
	print("tour: %d left; attacking %s; the faction after us: %s" % [band.ships.size(), wing.attacking().get("name", "nobody"), Galaxy.sim.player().flagged])
	_land_at(Galaxy.home)
	await _wait(0.5)
	print("tour: after landing: %s" % [small.call()])


## Down a hop lane: they come after, each when it gets there.
func _wing_hop() -> void:
	var wing: Wing = main.space_world.wing
	var far := func() -> Array: return wing.ships.map(func(s): return "-" if s.node.is_empty() else roundi((s.node.pos as Vector3).distance_to(main._to_world(main.flight.pos))))
	var g: Dictionary = Galaxy.gates.filter(func(x): return x.kind == "hop_in" and not Galaxy.lane_dark(x.hop))[0]
	var xf: Transform3D = g.world
	main.input_override = {"thrust": 1.0}
	_teleport(xf.origin + xf.basis.z * 1500.0, -xf.basis.z, 30.0)
	wing.stow()
	wing.bring_out(main._to_world(main.flight.pos), main.flight.forward())
	var in_it: bool = await _wait_until(func(): return main.mode == 2, 60.0)
	print("tour: in the hop lane %s, with them at %s m" % [in_it, far.call()])
	await _wait(1.0)
	await _shot("wing_16_hop")
	await _wait_until(func(): return main.mode == 0, 60.0)
	main.input_override = {"thrust": 0.0}
	print("tour: out of it, with them at %s m" % [far.call()])
	await _wait(1.0)
	main.input_override = {"thrust": 0.0, "look": true, "mouse": Vector2(130, 0)}
	await _wait(0.4)
	main.input_override = {"thrust": 0.0, "look": true}
	for i in 4:
		await _wait(3.0)
		print("tour: and then %s" % [far.call()])
		await _shot("wing_17_coming_out_%d" % i)
	main.input_override = {"thrust": 0.0}


## The same on the Lattice, which not all of them can enter, and when the player loses the ship they fly.
func _wing_road() -> void:
	main.input_override = {"thrust": 0.0}   # and the mouse stays with whoever's at the machine
	var menu: Control = main.landing_menu
	menu.every_ship = true   # what this yard happens to have isn't the point
	var wing: Wing = main.space_world.wing
	_land_at(Galaxy.home)
	await _wait(0.5)
	for want in [[Hulls.WARSHIP, "_buy_ship"], [Hulls.WARSHIP, "_add_ship"], [Hulls.ADVANCED_SCOUT, "_add_ship"], [Hulls.GUNBOAT, "_add_ship"]]:
		for o in Galaxy.sim.yard(true):
			if int(o["class"]) == want[0]:
				menu.call(want[1], o.variant, Hulls.of(want[0]).name)
	main.take_off()
	var gate: Dictionary = Galaxy.start.gate
	_teleport(Galaxy.start.pos, -(gate.world as Transform3D).basis.z, 25.0)
	main.input_override = {"thrust": 1.0}
	await _wait_until(func(): return main.mode == 1 or main.msg.contains("Lattice Drive"), 40.0)
	print("tour: at the gate: mode %d, %s" % [main.mode, main.msg])
	main.input_override = {"thrust": 0.0}
	_land_at(Galaxy.home)
	await _wait(0.5)
	menu.show_tab(2)
	menu._sell_ship(3, "Gunboat")
	print("tour: %s; fleet %s" % [menu._note.text, main.me.fleet.map(func(f): return Hulls.of(f["class"]).name)])
	main.take_off()
	_teleport(Galaxy.start.pos, -(gate.world as Transform3D).basis.z, 25.0)
	main.input_override = {"thrust": 1.0}
	await _wait_until(func(): return main.mode == 1, 40.0)
	await _wait(2.0)
	main.toggle_dock()
	await _wait(3.0)
	await _shot("wing_11_lattice")
	main.look = Vector2(PI * 0.93, 0.1)
	main.look_t = 0.0
	await _wait(0.2)
	await _shot("wing_12_lattice_behind")
	main.input_override = {"thrust": 0.0}
	main._drop_out()
	await _wait(6.0)
	await _shot("wing_13_out_again")
	print("tour: out of the Lattice, with them at %s m" % [wing.ships.map(func(s): return roundi((s.node.pos as Vector3).distance_to(main._to_world(main.flight.pos))))])
	await _wing_hop()
	# Losing the ship they fly.
	main._damage_player(1e6)
	await _wait(2.0)
	await _shot("wing_14_pod")
	print("tour: in a %s, with %s; %s" % [main.flight.cls.name, wing.ships.map(func(s): return s.cls.name), main._lost])
	var home: Dictionary = main._haven()
	_teleport((home.world as Vector3) + Vector3(0, 0, (home.radius as float) + 900.0), Vector3.FORWARD, 100.0)
	main.pod.pos = main._to_world(main.flight.pos)
	main.pod.yaw = 0.0
	main.pod.pitch = 0.0
	main.pod.aim_yaw = 0.0
	main.pod.aim_pitch = 0.0
	await _wait_until(func(): return not main.landed.is_empty(), 60.0)
	await _wait(1.0)
	await _shot("wing_15_took_over")
	print("tour: landed in a %s, fleet %s: %s" % [main.flight.cls.name, main.me.fleet.size(), menu._note.text])


## Serving a governor (CHR-22).
func _service_part() -> void:
	main.input_override = {"thrust": 0.0}   # and the mouse stays with whoever's at the machine
	var menu: Control = main.landing_menu
	main.switch_ship(Hulls.of(Hulls.WARSHIP))
	var place := -1
	var said := {}
	for b in Galaxy.bodies:
		if b.kind != "planet" or Galaxy.owners[b.id] < 0:
			continue
		Galaxy.sim.dock(b.id)
		var t: Dictionary = Galaxy.sim.terms()
		said[t.why] = said.get(t.why, 0) + 1
		if t.why == "" and place < 0:
			place = b.id
	print("tour: what governors say to a warship: %s" % said)
	if place < 0:
		return
	_land_at(place)
	await _wait(1.0)
	menu.show_tab(4)
	await _shot("service_01_terms")
	print("tour: %s" % Galaxy.sim.terms())
	Galaxy.sim.swear()
	main._show_port()
	menu.show_tab(4)
	await _shot("service_02_sworn")
	print("tour: %s" % Galaxy.sim.service())
	main.take_off()
	await _wait(1.0)
	main.input_override = {"thrust": 0.0}
	var day := 0
	var asked := 0
	while day < 720 and asked < 4 and not Galaxy.sim.service().is_empty():
		Galaxy.sim.advance(60.0)
		day += 1
		if day % 20 == 0:
			await get_tree().process_frame
		var o: Dictionary = Galaxy.sim.orders()
		if o.is_empty() or o.taken:
			continue
		asked += 1
		print("tour: day %d: %s, %s to answer, %s" % [day, Jobs.order(o), Jobs.days(o.left), o.why])
		main._look_up()
		await _wait(0.5)
		if asked == 1:
			await _shot("service_03_orders")
			main.status_menu.open(0)
			await _wait(0.5)
			await _shot("service_04_answer")
			main.status_menu.close()
		main.answer_orders(asked % 2 == 1)
		await _wait(0.3)
		print("tour: %s; job %s" % [main.job_news, Jobs.title(main.job) if not main.job.is_empty() else "-"])
		if asked == 1:
			await _shot("service_05_going")
		if not main.job.is_empty():
			Galaxy.sim.abandon()
	print("tour: %d orders in %d days; %s" % [asked, day, Galaxy.sim.service()])


## Governing a planet (CHR-24): asking for one, the three pages, a while away, and trouble at home.
func _faction_part() -> void:
	main.input_override = {"thrust": 0.0}
	var menu: Control = main.landing_menu
	main.switch_ship(Hulls.of(Hulls.WARSHIP))
	Galaxy.sim.grant(3e6)
	for i in 60:   # wars and grudges to talk about
		Galaxy.sim.advance(60.0)
	Galaxy.refresh_owners()
	# A lord with planets under them, in a faction with rivals.
	var place := -1
	for b in Galaxy.bodies:
		if b.kind != "planet" or Galaxy.owners[b.id] < 0 or Galaxy.owners[b.id] == b.id:
			continue
		Galaxy.sim.dock(b.id)
		if not Galaxy.sim.appoint():
			continue
		var r: Dictionary = Galaxy.sim.realm()
		if r.vassals.size() > 0 and r.rivals.size() >= 2 and Galaxy.sim.commanders().size() > 0:
			place = b.id
			break
		Galaxy.sim.step_down()
	if place < 0:
		print("tour: no lord to be")
		return
	_land_at(place)
	await _wait(1.0)
	main._look_up()
	menu._seat.view = 3
	menu.show_tab(4)
	await _shot("faction_01_lord")
	print("tour: %s" % Galaxy.sim.realm())
	for v in Galaxy.sim.realm().rivals:
		if not v.war and not v.truce:
			Galaxy.sim.vote(v.root, 1)
			break
	if not Galaxy.sim.realm().lords.is_empty():
		Galaxy.sim.back(Galaxy.sim.realm().lords[0])
	main._show_port()
	await _shot("faction_02_voted")
	menu._seat.view = 4
	menu.show_tab(4)
	await _shot("faction_03_fleets")
	menu._seat.view = 3
	print("tour: left: %s" % Galaxy.sim.break_away())
	main._look_up()
	main._show_port()
	await _shot("faction_04_leader")
	print("tour: news: %s" % main.job_news)
	for v in Galaxy.sim.realm().rivals:
		if not v.war and not v.truce:
			menu._seat.realm._sure = "war%d" % v.root
			break
	menu.show_tab(4)
	await _shot("faction_05_sure")
	menu._seat.view = 4
	menu.show_tab(4)
	await _shot("faction_06_targets")
	for h in 6:   # someone strong to lead it, if there's anyone to hire
		for c in Galaxy.sim.recruits():
			if c.why == "":
				Galaxy.sim.hire(c.who)
				break
	for t in Galaxy.sim.targets():
		if t.why == "":
			print("tour: sending %s: %s" % [t, Galaxy.sim.send_fleet(t.planet)])
			break
	main._look_up()
	main._show_port()
	await _shot("faction_07_sent")
	for day in 90:
		Galaxy.sim.advance(60.0)
		var had: String = main.job_news
		main._look_up()
		if main.job_news != had:
			print("tour: day %d: %s" % [day + 1, main.job_news])
		if day % 10 == 0:
			await get_tree().process_frame
		if main.own_planet.planet < 0:
			break
	main._show_port()
	menu._seat.view = 3
	menu.show_tab(4)
	await _shot("faction_08_later")
	await _faction_sends()
	# What the others say to them.
	var said := {}
	var shown := 0
	for b in Galaxy.bodies:
		if main.own_planet.planet < 0 or b.kind != "planet" or Galaxy.owners[b.id] < 0:
			continue
		Galaxy.sim.dock(b.id)
		var a: Dictionary = Galaxy.sim.audience()
		if a.is_empty():
			continue
		for w in ["serve: " + a.why_serve, "have: " + a.why_have, "gift: " + a.why_gift]:
			said[w] = said.get(w, 0) + 1
		if (a.why_serve == "" or a.why_have == "") and shown < 2:
			shown += 1
			_land_at(b.id)
			await _wait(0.5)
			menu.show_tab(4)
			await _shot("faction_09_audience_%d" % shown)
	print("tour: what they say: %s" % said)


## Somebody with somewhere to send a fleet, sending it.
func _faction_sends() -> void:
	var menu: Control = main.landing_menu
	if main.own_planet.planet >= 0:
		_land_at(main.own_planet.planet)
		Galaxy.sim.step_down()
	for b in Galaxy.bodies:
		if b.kind != "planet" or Galaxy.owners[b.id] < 0:
			continue
		Galaxy.sim.dock(b.id)
		if not Galaxy.sim.appoint():
			continue
		for t in Galaxy.sim.targets():
			if t.why != "":
				continue
			_land_at(b.id)
			main._look_up()
			await _wait(0.5)
			menu._seat.view = 4
			menu.show_tab(4)
			await _shot("faction_10_can_send")
			print("tour: sending %s: %s" % [t, Galaxy.sim.send_fleet(t.planet)])
			main._look_up()
			main._show_port()
			await _shot("faction_11_sent")
			print("tour: job %s" % main.job)
			for day in 40:
				Galaxy.sim.advance(60.0)
				var had: String = main.job_news
				main._look_up()
				if main.job_news != had:
					print("tour: day %d: %s" % [day + 1, main.job_news])
			return
		Galaxy.sim.step_down()


func _governor_part() -> void:
	main.input_override = {"thrust": 0.0}
	var menu: Control = main.landing_menu
	main.switch_ship(Hulls.of(Hulls.WARSHIP))
	Galaxy.sim.grant(5e5)
	var place := -1
	var most := 0.0
	for b in Galaxy.bodies:
		if b.kind != "planet" or Galaxy.owners[b.id] < 0 or Galaxy.owners[b.id] == b.id:
			continue
		Galaxy.sim.dock(b.id)
		var pay: float = Galaxy.sim.terms().get("pay", 0.0)
		if Galaxy.sim.terms().get("why", "-") == "" and pay > most:
			most = pay
			place = b.id
	if place < 0:
		print("tour: nobody would have them")
		return
	_land_at(place)
	await _wait(1.0)
	menu.show_tab(4)
	await _shot("governor_01_before")
	Galaxy.sim.swear()
	Galaxy.sim.seek(true)
	main._show_port()
	await _shot("governor_02_asked")
	print("tour: standing %s" % Galaxy.sim.standing())
	menu.test_seat.emit()
	menu.show_tab(4)
	await _shot("governor_03_planet")
	print("tour: %s" % Galaxy.sim.seat())
	menu._seat.view = 1
	menu.show_tab(4)
	await _shot("governor_04_defence")
	for c in menu._body.get_children():
		if c is ScrollContainer:
			c.scroll_vertical = 10000
	await _shot("governor_05_recruits")
	for h in Galaxy.sim.recruits():
		if h.why == "":
			menu._seat._done(Galaxy.sim.hire(h.who), "%s serves you now" % h.name)
			break
	Galaxy.sim.leave_hiring(false)
	main._show_port()
	print("tour: %s" % menu._note.text)
	menu._seat.view = 2
	for k in [6, 2, 0]:
		Galaxy.sim.plan(k)
	main._show_port()
	await _shot("governor_06_projects")
	Galaxy.sim.set_taxes(0.3, 0.1)
	menu._seat.view = 0
	main._show_port()
	await _shot("governor_07_taxed")
	main.take_off()
	await _wait(1.0)
	main.input_override = {"thrust": 0.0}
	print("tour: faction %s, news: %s" % [main.me.get("faction", -1), main.job_news])
	for month in 8:
		for day in 30:
			Galaxy.sim.advance(60.0)
		main._look_up()
		await get_tree().process_frame
		var s: Dictionary = main.own_planet
		if s.planet < 0:
			print("tour: lost it: %s" % main.job_news)
			break
		print("tour: month %d: order %s, danger %.3f, treasury %d, share %d, building %s, besieged %s, %d commanders" % [month + 1, SeatPage.order(s), s.danger, s.treasury, s.share, SeatPage.building(s), s.besieged, Galaxy.sim.commanders().size()])
	main.status_menu.open(0)
	await _wait(0.5)
	await _shot("governor_08_character")
	main.status_menu.close()
	if main.own_planet.planet >= 0:
		main.own_planet.besieged = true   # as it shows, until it's next looked up
		main.hud.queue_redraw()
		await _wait(0.2)
		await _shot("governor_09_siege")
	for b in Galaxy.bodies:
		if b.kind == "planet" and b.id != place and Galaxy.owners[b.id] >= 0:
			_land_at(b.id)
			break
	await _wait(1.0)
	menu.show_tab(4)
	await _shot("governor_10_elsewhere")
	if main.own_planet.planet >= 0:
		_land_at(place)
		Galaxy.sim.step_down()
		main._look_up()
	for b in Galaxy.bodies:
		if b.kind != "planet" or b.id == place or Galaxy.owners[b.id] < 0:
			continue
		Galaxy.sim.dock(b.id)
		if not Galaxy.sim.appoint():
			continue
		if Galaxy.sim.recruits().size() >= 3:
			_land_at(b.id)
			await _wait(0.5)
			menu._seat.view = 1
			menu.show_tab(4)
			await _shot("governor_11_would_serve")
			return
		Galaxy.sim.step_down()


## The Smaxians' weapons (MIL-35), the player's and those of the computer's ships: javelins, a solid blocker, an afterburner, a ram and their laser.
func _smaxian_part() -> void:
	var combat: Combat = main.space_world.combat
	var amb: Ambient = main.space_world.ambient
	main.input_override = {"thrust": 0.0}
	var at: Vector3 = main._to_world(main.flight.pos)
	for i in 40:
		var p := at + Vector3(fposmod(i * 7919.0, 40000.0) - 20000.0, 0.0, fposmod(i * 104729.0, 40000.0) - 20000.0)
		if Galaxy.clearance(p) > 4000.0:
			at = p
			break
	_teleport(at, Vector3.FORWARD, 20.0)
	main.switch_ship(Hulls.of(Hulls.WARTHOG))
	main.hull = 1e5
	await _wait(0.5)
	var here: Vector3 = main._to_world(main.flight.pos)
	# Something big to hit, standing still dead ahead.
	combat.spawn_dummy(here + main.flight.forward() * 520.0, 0.1)
	var mark: Dictionary = combat.ships[-1]
	mark.hp = 5000.0
	mark.max_hp = 5000.0
	await _wait(0.3)
	for i in 2:
		main.fire_missile()
		main.missile_cd = 0.0
		await _wait(0.25)
	print("tour: javelins: %d left, station %d, nothing to steer %s, in flight %d, msg '%s'" % [main.missiles_left, main.station, combat.player_missile.is_empty(), combat.missiles.size(), main.msg])
	await _shot("z01_javelins")
	await _wait(1.6)
	print("tour: javelins: the drone has %d of %d, msg '%s'" % [mark.hp, mark.max_hp, main.msg])
	main.input_override = {"thrust": 0.0, "alt": true}
	await _wait(0.1)
	main.input_override = {"thrust": 0.0}
	await _wait(0.7)
	print("tour: solid blocker: %d out, solid %s" % [combat.blockers.size(), combat.blockers.all(func(b): return b.solid)])
	await _shot("z02_solid_blocker")
	main.status_menu.open(1)
	await _wait(0.4)
	await _shot("z03_page")
	main.status_menu.close()
	# Lit, and into the hauler with it.
	var fuel: float = main.fuel
	main.input_override = {"thrust": 1.0, "burn": true}
	await _wait(2.5)
	print("tour: afterburner: %.0f m/s of %.0f, fuel %.0f of %.0f" % [main.flight.forward_speed(), main.flight.cls.max_speed, main.fuel, fuel])
	await _shot("z04_afterburner")
	var before: float = mark.hp
	var mine: float = main.hull
	await _wait_until(func(): return mark.gone or mark.hp < before, 8.0)
	print("tour: ram: the drone lost %d, the warthog %d, now at %.0f m/s; msg '%s'" % [before - (mark.hp as float), mine - main.hull, main.flight.forward_speed(), main.msg])
	await _shot("z05_rammed")
	main.input_override = {"thrust": 0.0}
	# Their laser, on a piglet: short.
	main.switch_ship(Hulls.of(Hulls.PIGLET))
	main.hull = 1e5
	here = main._to_world(main.flight.pos)
	_teleport(here + Vector3(0, 600, 0), Vector3.FORWARD, 0.0)
	await _wait(0.3)
	here = main._to_world(main.flight.pos)
	combat.spawn_dummy(here + main.flight.forward() * 190.0, 0.1)
	var near: Dictionary = combat.ships[-1]
	near.hp = 5000.0
	near.max_hp = 5000.0
	await _wait(0.2)
	main.input_override = {"thrust": 0.0, "alt": true}
	await _wait(0.6)
	print("tour: Smaxian laser: heat %.2f after 0.6 s, the drone has %d of %d" % [combat.laser_heat, near.hp, near.max_hp])
	await _shot("z06_laser")
	main.input_override = {"thrust": 0.0}
	# And theirs: a warthog, a destroyer and a war boar after the player.
	main.switch_ship(Hulls.of(Hulls.CAPITAL))
	main.hull = 1e6
	here = main._to_world(main.flight.pos)
	var g: Dictionary = amb._group("pirate", Galaxy.PIRATES, "Pirates", [Hulls.of(Hulls.WAR_BOAR), Hulls.of(Hulls.WARTHOG), Hulls.of(Hulls.DESTROYER)], here + main.flight.forward() * 1500.0 + Vector3(200, 60, 0), here)
	amb._turn(g, "fight")
	var took := 0.0
	for i in 6:
		var had: float = main.hull
		await _wait(2.5)
		took += had - main.hull
		var seen := {"javelins": combat.missiles.filter(func(m): return m.has("rocket")).size(), "guided": combat.missiles.filter(func(m): return not m.has("rocket")).size(),
			"solid": combat.blockers.filter(func(b): return b.solid).size(), "lit": g.ships.filter(func(s): return not s.gone and (s.ai.get("burn", 0.0) as float) > 0.0).size()}
		print("tour: attacked: %s; nearest %d m; the capital ship has taken %d" % [seen, g.ships.filter(func(s): return not s.gone).map(func(s): return (s.pos as Vector3).distance_to(main._to_world(main.flight.pos))).min(), took])
		await _shot("z1%d_attacked" % i)
	main.input_override = {}


## The Traxians' and the Flaxians' weapons (MIL-36), in the player's hands and then in the computer's.
func _arms_part() -> void:
	var combat: Combat = main.space_world.combat
	var amb: Ambient = main.space_world.ambient
	main.input_override = {"thrust": 0.0}
	var at: Vector3 = main._to_world(main.flight.pos)
	for i in 40:
		var p := at + Vector3(fposmod(i * 7919.0, 40000.0) - 20000.0, 0.0, fposmod(i * 104729.0, 40000.0) - 20000.0)
		if Galaxy.clearance(p) > 4000.0:
			at = p
			break
	var n := 0
	# A drone standing still this far ahead of wherever the player is put next, with plenty of hull.
	var drone := func(ahead: float) -> Dictionary:
		var here: Vector3 = main._to_world(main.flight.pos)
		combat.spawn_dummy(here + main.flight.forward() * ahead, 0.0)
		var s: Dictionary = combat.ships[-1]
		s.hp = 5000.0
		s.max_hp = 5000.0
		return s
	var press := func() -> void:   # the right button, down and up
		main.input_override = {"thrust": 0.0, "alt": true}
		await _wait(0.1)
		main.input_override = {"thrust": 0.0}
	# A weapon master: its mine, laid by a drone, backed away from and set off.
	_teleport(at, Vector3.FORWARD, 0.0)
	main.switch_ship(Hulls.of(Hulls.WEAPON_MASTER))
	main.hull = 1e5
	await _wait(0.5)
	var mark: Dictionary = drone.call(110.0)
	await _wait(0.3)
	await press.call()
	await _wait(0.8)
	print("tour: mine: %d out of %d pieces, %d left aboard, the drone has %d" % [combat.blockers.size(), combat.blockers[0].nodes.size() if not combat.blockers.is_empty() else 0, main.blockers_left, mark.hp])
	await _shot("w01_mine_laid")
	main.input_override = {"thrust": -1.0}
	await _wait(0.6)
	main.input_override = {"thrust": 0.0}
	await _wait(0.1)
	main.input_override = {"thrust": -1.0}
	await _wait(2.5)
	print("tour: astern: %.0f m/s, and ahead at most %.0f" % [main.flight.forward_speed(), main.flight.cls.max_speed])
	await _shot("w02_astern")
	main.input_override = {"thrust": 0.0}
	await press.call()
	await _wait(0.15)
	await _shot("w03_mine_set_off")
	print("tour: mine set off: %d out, the drone has %d of %d; msg '%s'" % [combat.blockers.size(), mark.hp, mark.max_hp, main.msg])
	await press.call()
	await _wait(0.3)
	print("tour: none left: '%s'" % main.msg)
	main.status_menu.open(1)
	await _wait(0.4)
	await _shot("w04_weapon_master_page")
	main.status_menu.close()
	# Its turret's cannon, at a drone farther off than the Authority's reach.
	_teleport(at + Vector3(0, 800, 0), Vector3.FORWARD, 0.0)
	await _wait(0.3)
	mark = drone.call(2600.0)
	main.to_turret()
	await _wait(0.4)
	var to_mark: Vector3 = ((mark.pos as Vector3) - main._to_world(main.flight.pos)).normalized()
	main.turret_yaw = atan2(-to_mark.x, -to_mark.z)
	main.turret_pitch = asin(clampf(to_mark.y, -1.0, 1.0))
	main.input_override = {"thrust": 0.0, "fire": true}
	await _wait(0.3)
	var volley: int = combat.rounds.filter(func(r): return r.side.player).size()
	await _wait(4.7)
	print("tour: Traxian cannon: %d rounds in flight after 0.3 s; a drone 2,600 m off has %d of %d" % [volley, mark.hp, mark.max_hp])
	await _shot("w05_traxian_cannon")
	main.input_override = {"thrust": 0.0}
	# Its turrets are on its port side: the gunner can't bring them round to starboard, through the ship.
	var stbd: Vector3 = main.ship.transform.basis.x
	main.turret_yaw = atan2(-stbd.x, -stbd.z)
	main.turret_pitch = 0.0
	await _wait(0.2)
	print("tour: weapon master: %d turrets; aimed to starboard, the gunner looks %.0f degrees off the beam on that side" % [main.flight.cls.turrets.size(), rad_to_deg(main._turret_dir().angle_to(stbd))])
	await _shot("w05b_as_far_as_it_goes")
	main.turret_yaw = atan2(stbd.x, stbd.z)
	await _wait(0.2)
	print("tour: weapon master: aimed to port, %.0f degrees off the beam on that side" % rad_to_deg(main._turret_dir().angle_to(-stbd)))
	await _shot("w05c_to_port")
	main.station = main.Station.PILOT
	# A siege master's missile: slow, long, and a wide blast.
	_teleport(at + Vector3(0, 1600, 0), Vector3.FORWARD, 0.0)
	main.switch_ship(Hulls.of(Hulls.SIEGE_MASTER))
	main.hull = 1e5
	await _wait(0.3)
	mark = drone.call(420.0)
	var by: Dictionary = drone.call(420.0)
	by.pos = (mark.pos as Vector3) + Vector3(70, 0, 0)
	await _wait(0.2)
	main.fire_missile()
	await _wait(0.5)
	var m: Dictionary = combat.player_missile
	print("tour: Traxian missile: %.0f m/s, fuse %.1f s, %d left" % [m.get("speed", 0.0), m.get("fuse", 0.0), main.missiles_left])
	await _shot("w06_traxian_missile")
	await _wait_until(func(): return combat.player_missile.is_empty(), 12.0)
	await _wait(0.1)
	await _shot("w07_traxian_hit")
	print("tour: Traxian missile: the drone it hit has %d of %d, and one 70 m off %d; msg '%s'" % [mark.hp, mark.max_hp, by.hp, main.msg])
	await _wait_until(func(): return main.station == main.Station.PILOT, 4.0)
	# A dragonfly: an EMP bomb thrown and set off by a drone that's under way, then a Flaxian missile after it.
	_teleport(at + Vector3(0, 2400, 0), Vector3.FORWARD, 0.0)
	main.switch_ship(Hulls.of(Hulls.DRAGONFLY))
	main.hull = 1e5
	await _wait(0.3)
	var here: Vector3 = main._to_world(main.flight.pos)
	var g: Dictionary = amb._group("pirate", Galaxy.PIRATES, "Pirates", [Hulls.of(Hulls.FIGHTER)], here + main.flight.forward() * 260.0 + Vector3(120, 0, 0), here + main.flight.forward() * 260.0 - Vector3(4000, 0, 0))
	var runner: Dictionary = g.ships[0]
	runner.hp = 5000.0
	runner.max_hp = 5000.0
	amb._turn(g, "fight")
	await _wait(1.0)
	await press.call()
	await _wait(1.2)
	await _shot("w08_emp_thrown")
	var was: float = runner.speed
	await press.call()
	await _wait(0.15)
	await _shot("w09_emp_set_off")
	await _wait(1.5)
	print("tour: EMP: %d left; the fighter did %.0f m/s and now %.0f of %.0f, slowed for %.1f s more, hull %d of %d, %.0f m off" % [main.blockers_left, was, runner.speed, runner.max_speed, runner.get("slow_t", 0.0), runner.hp, runner.max_hp,
		(runner.pos as Vector3).distance_to(main._to_world(main.flight.pos))])
	main.fire_missile()
	await _wait(0.4)
	print("tour: Flaxian missile: %.0f m/s, fuse %.1f s" % [combat.player_missile.get("speed", 0.0), combat.player_missile.get("fuse", 0.0)])
	if not combat.player_missile.is_empty():
		combat.player_missile.fuse = 0.0
	await _wait_until(func(): return main.station == main.Station.PILOT, 5.0)
	main.status_menu.open(1)
	await _wait(0.4)
	await _shot("w10_dragonfly_page")
	main.status_menu.close()
	amb._turn(g, "flee")
	# A hornet's bomb into a drone, and a wasp's cannon.
	_teleport(at + Vector3(0, 3200, 0), Vector3.FORWARD, 0.0)
	main.switch_ship(Hulls.of(Hulls.HORNET))
	main.hull = 1e5
	await _wait(0.3)
	mark = drone.call(260.0)
	await _wait(0.2)
	await press.call()
	await _wait(0.5)
	await _shot("w11_bomb_away")
	await _wait_until(func(): return mark.hp < mark.max_hp, 5.0)
	await _wait(0.05)
	await _shot("w12_bomb_hit")
	print("tour: bomb: the drone has %d of %d; %d out" % [mark.hp, mark.max_hp, combat.blockers.size()])
	main.switch_ship(Hulls.of(Hulls.WASP))
	main.hull = 1e5
	await _wait(0.3)
	var had: float = mark.hp
	main.input_override = {"thrust": 0.0, "fire": true}
	await _wait(2.0)
	print("tour: Flaxian cannon: %d from the drone in 2 s" % (had - (mark.hp as float)))
	await _shot("w13_flaxian_cannon")
	main.input_override = {"thrust": 0.0}
	main.status_menu.open(1)
	await _wait(0.4)
	await _shot("w14_wasp_page")
	main.status_menu.close()
	# Someone else's EMP, thrown in the player's way: it goes off by itself when the player's well inside it.
	_teleport(at + Vector3(0, 3700, 0), Vector3.FORWARD, 0.0)
	await _wait(0.2)
	main.input_override = {"thrust": 1.0}
	await _wait(3.0)
	var free: float = main.flight.forward_speed()
	here = main._to_world(main.flight.pos)
	var far_off: Dictionary = amb._group("pirate", Galaxy.PIRATES, "Pirates", [Hulls.of(Hulls.DRAGONFLY)], here - main.flight.forward() * 6000.0, here)
	amb._turn(far_off, "fight")
	await _wait(0.2)
	combat.fire_blocker(here + main.flight.forward() * 700.0, -main.flight.forward(), Vector3.ZERO, far_off.ships[0].side, Hulls.of(Hulls.DRAGONFLY).arms.blocker)
	var caught := await _wait_until(func(): return main._slow_t > 0.0, 6.0)
	print("tour: EMP on the player: caught %s, msg '%s'" % [caught, main.msg])
	await _shot("w15_caught_by_an_emp")
	await _wait(2.5)
	print("tour: EMP on the player: a wasp did %.0f m/s and now %.0f of %.0f, for %.1f s more, hull %d; msg '%s'" % [free, main.flight.forward_speed(), main.flight.cls.max_speed, main._slow_t, main.hull, main.msg])
	await _shot("w16_slowed")
	main.input_override = {"thrust": 0.0}
	# And theirs: the two masters, a mantis and a dragonfly after the player.
	_teleport(at + Vector3(0, 4700, 0), Vector3.FORWARD, 0.0)
	main.switch_ship(Hulls.of(Hulls.CAPITAL))
	main.hull = 1e6
	await _wait(0.3)
	here = main._to_world(main.flight.pos)
	g = amb._group("pirate", Galaxy.PIRATES, "Pirates", [Hulls.of(Hulls.WEAPON_MASTER), Hulls.of(Hulls.SIEGE_MASTER), Hulls.of(Hulls.MANTIS), Hulls.of(Hulls.DRAGONFLY), Hulls.of(Hulls.DRAGONFLY)], here + main.flight.forward() * 1500.0 + Vector3(200, 60, 0), here)
	amb._turn(g, "fight")
	main.input_override = {"thrust": 1.0}
	var took := 0.0
	var seen := {}
	var slowed := false
	for i in 10:
		var hull_was: float = main.hull
		for k in 25:
			await _wait(0.1)
			slowed = slowed or main._slow_t > 0.0
			for b in combat.blockers:
				if not b.side.player and not b.has("seen"):
					b.seen = true
					var what: String = b.kind.get("label", "BLOCKER")
					seen[what] = (seen.get(what, 0) as int) + 1
		took += hull_was - main.hull
		var left: Array = g.ships.filter(func(s): return not s.gone)
		print("tour: attacked: thrown so far %s; missiles in flight %d; astern %d; slowed %s; nearest %d m; the capital ship has taken %d" % [seen, combat.missiles.size(),
			left.filter(func(s): return (s.speed as float) < 0.0).size(), slowed,
			left.map(func(s): return (s.pos as Vector3).distance_to(main._to_world(main.flight.pos))).min() if not left.is_empty() else -1, took])
		print("tour: attacked: %s" % ", ".join(left.map(func(s): return "%s %d m" % [s.hull.name, (s.pos as Vector3).distance_to(main._to_world(main.flight.pos))])))
		await _shot("w%d_attacked" % (20 + i))
	main.input_override = {}


func _bays_part() -> void:
	var combat: Combat = main.space_world.combat
	var amb: Ambient = main.space_world.ambient
	main.input_override = {"thrust": 0.0}
	var at: Vector3 = main._to_world(main.flight.pos)
	for i in 40:
		var p := at + Vector3(fposmod(i * 7919.0, 40000.0) - 20000.0, 0.0, fposmod(i * 104729.0, 40000.0) - 20000.0)
		if Galaxy.clearance(p) > 4000.0:
			at = p
			break
	_teleport(at, Vector3.FORWARD, 20.0)
	main.switch_ship(Hulls.of(Hulls.ADVANCED_SCOUT))
	await _wait(0.5)
	for i in 3:
		main.fire_missile()
		await _wait(0.3)
		print("tour: missile %d, %d left, station %d, msg '%s'" % [i + 1, main.missiles_left, main.station, main.msg])
		if not combat.player_missile.is_empty():
			combat.player_missile.fuse = 0.0
		await _wait_until(func(): return main.station != 2, 5.0)
		main.missile_cd = 0.0
	await _shot("y01_no_missiles")
	var tally := func() -> String:
		var out: Array = []
		for s in combat.ships:
			if s.kind == "sim" and (s.pos as Vector3).distance_to(main._to_world(main.flight.pos)) < 4000.0 and (s.has("mother") or s.side.on_player):
				out.append("%s %d%%" % [s.crew.name_of(s), roundi(100.0 * s.hp / s.max_hp)])
		return ", ".join(out)
	var wing: Wing = main.space_world.wing
	var small := func() -> String: return ", ".join(wing.craft.map(func(c): return "%s %s %d%%" % [c.cls.name, "docked" if c.node.is_empty() else "%s at %d m" % [c.node.ai.mode, (c.node.pos as Vector3).distance_to(main._to_world(main.flight.pos))], roundi(100.0 * (c.hp if c.node.is_empty() else c.node.hp / c.node.max_hp))]))
	for mine in [Hulls.CAPITAL, Hulls.WARSHIP]:
		main.switch_ship(Hulls.of(mine))
		main.hull = 1e5
		main.send_out()
		print("tour: %s, missiles %d; B: '%s'" % [main.flight.cls.name, main.missiles_left, main.msg])
		await _wait(0.4)
		await _shot("y%02d_undocking" % mine)
		await _wait(6.0)
		print("tour: undocked: %s; offered '%s'" % [small.call(), main.hud.offer])
		await _shot("y%02d_escorting" % mine)
		var here: Vector3 = main._to_world(main.flight.pos)
		var g: Dictionary = amb._group("pirate", Galaxy.PIRATES, "Pirates", [Hulls.of(mine)], here + main.flight.forward() * 1100.0 + Vector3(120, 60, 0), here)
		amb._turn(g, "fight")
		await _wait(1.2)
		await _shot("y%02d_away" % mine)
		var t0: float = main.elapsed
		var shot := 0
		if mine == Hulls.CAPITAL:
			main.to_turret()
		while main.elapsed - t0 < 24.0 and not g.ships.is_empty():
			var eye: Vector3 = main._to_world(main.ship.transform * Hulls.gunner_eye(main.flight.cls))
			var ang := _angles_to(eye, g.ships[0].pos)
			main.turret_yaw = ang.x
			main.turret_pitch = ang.y
			main.input_override = {"thrust": 0.0, "fire": mine == Hulls.CAPITAL, "alt": mine == Hulls.CAPITAL}
			await _wait(0.05)
			if main.elapsed - t0 > 3.0 + 6.0 * shot:
				shot += 1
				print("tour: %2.0f s, hull %.0f; %s; ours: %s" % [main.elapsed - t0, main.hull, tally.call(), small.call()])
				await _shot("y%02d_%d" % [mine, shot])
		main.to_pilot()
		main.input_override = {"thrust": 0.0}
		for s in g.ships.duplicate():
			combat._damage_ship(s, 1e6)
		await _wait(2.0)
		print("tour: fight over: %s" % small.call())
		main.send_out()
		print("tour: B: '%s'" % main.msg)
		t0 = main.elapsed
		var home: bool = await _wait_until(func(): return wing.craft.all(func(c): return c.node.is_empty()), 40.0)
		print("tour: docked %s after %.0f s: %s" % [home, main.elapsed - t0, small.call()])
		await _shot("y%02d_docked" % mine)


static func _arg(name: String, otherwise: float) -> float:
	var args := OS.get_cmdline_user_args()
	var i := args.find(name)
	return args[i + 1].to_float() if i >= 0 and i + 1 < args.size() else otherwise


## A tournament (CHR-23), won by helping it along; then others without the player's ship, which is shot down: one their team wins, one it
## loses, and one lost by leaving the ring.
func _tournament_part() -> void:
	var lose_only := "--lose" in OS.get_cmdline_user_args()   # only the ones that are lost
	var combat: Combat = main.space_world.combat
	var menu: Control = main.landing_menu
	var t: Tournament = main.contest
	main.input_override = {"thrust": 0.0}
	await _wait(1.0)
	var held: Array = Galaxy.bodies.filter(func(b):
		Galaxy.sim.dock(b.id)
		return Galaxy.sim.tournament().why == "").map(func(b): return b.id)
	print("tour: %d of %d planets hold one" % [held.size(), Galaxy.bodies.size()])
	var own: String = main.flight.cls.name
	_land_at(held[0])
	await _wait(1.0)
	var had: float = main.me.wealth
	menu.show_tab(5)
	await _shot("t01_offered")
	if not lose_only:
		main.enter_tournament()
	for round in 0 if lose_only else 3:
		await _shot("t%d2_draw" % (round + 1))
		print("tour: round %d: %s against %s, and the player has a %s" % [round + 1, t.teams[0].map(func(c): return Hulls.of(c).name), t.teams[1].map(func(c): return Hulls.of(c).name), t.your_hull().name])
		var day: float = Galaxy.day()
		main.fight_round()
		await _wait(0.5)
		await _shot("t%d3_ready" % (round + 1))
		await _wait(6.0)
		main.input_override = {"thrust": 1.0}
		await _wait(6.0)
		await _shot("t%d4_fight" % (round + 1))
		if not main.space_world.wing.craft.is_empty():
			main.send_out()
			await _wait(4.0)
			print("tour: %s: %s" % [main.msg, main.space_world.wing.craft.map(func(c): return "docked" if c.node.is_empty() else c.node.ai.mode)])
			await _shot("t%d5_bay" % (round + 1))
		print("tour: %d s in, hull %.0f, %d and %d left, %s" % [12, main.hull, t.ships[0].size() + 1, t.ships[1].size(), "still on" if t.fighting() else "decided"])
		main.hull = 1e6
		for s in t.ships[1].duplicate():
			combat._damage_ship(s, 1e6)
		await _wait(0.5)
		await _shot("t%d6_won" % (round + 1))
		await _wait_until(func(): return not main.landed.is_empty(), 10.0)
		await _wait(0.5)
		print("tour: back in port %s, in a %s, %d days gone; '%s'" % [not main.landed.is_empty(), main.flight.cls.name, Galaxy.day() - day, menu._note.text])
		if round == 1:
			Galaxy.sim.felled(Hulls.CAPITAL)   # so there's a big one to fly
			Galaxy.sim.felled(Hulls.CAPITAL)
			t.next_round(Galaxy.sim.tournament().place)
			menu.show_tab(5)
	print("tour: %d credits better off; own ship %s; combat experience %.0f" % [main.me.wealth - had, main.flight.cls.name == own, main.me.prowess])
	await _shot("t40_after")
	main.take_off()
	await _wait(1.0)
	for how in 3:
		_land_at(held[1 + how])
		await _wait(1.0)
		main.enter_tournament()
		menu._leave()
		print("tour: leaving: '%s'" % menu._note.text)
		main.fight_round()
		await _wait(4.5 * Galaxy.speed)
		if how < 2:
			main._damage_player(1e6)
			await _wait(0.5)
			await _shot("t5%d_shot_down" % how)
			for i in [2, 6][how]:   # before the other team can win
				await _wait(3.0)
				print("tour: watching %s from %s, %d and %d left, %s; '%s', '%s'" % [main.spectator.ship.get("name", "nobody"), main.spectator.camera().origin.distance_to(main.spectator.pos), t.ships[0].size(), t.ships[1].size(), "still on" if t.fighting() else "decided", main.hud.center_msg, main.hud.offer])
				if i == 1:
					await _shot("t5%d_watching" % how)
					main.spectator.next(t.ships[0])
					main.input_override = {"thrust": 0.0, "mouse": Vector2(12.0, 0.0)}
				if i == 3:
					main.input_override = {"thrust": 0.0}
					await _shot("t5%d_another" % how)
					if t.ships[0].size() > 1:
						combat._damage_ship(main.spectator.ship, 1e6)
				if not t.fighting():
					break
			for s in t.ships[1 - how].duplicate():
				combat._damage_ship(s, 1e6)
			await _wait(0.5)
			await _shot("t5%d_decided" % how)
		else:
			main.flight.pos += (main.flight.pos + main.space_world.center - t.middle).normalized() * 2600.0
			main.hull = 1e6
			main.flight.velocity = Vector3.ZERO
			main.flight.set_speed = 0.0
			await _wait(2.0)
			await _shot("t60_out_of_ring")
			for i in 5:
				await _wait(5.0)
				print("tour: %d m from the middle, outside for %.1f s at %.0f m/s, %s" % [main._to_world(main.flight.pos).distance_to(t.middle), t.outside, main.flight.velocity.length(), "still on" if t.fighting() else "decided: %s" % t.why])
				if not t.fighting():
					break
		await _wait_until(func(): return not main.landed.is_empty(), 40.0)
		await _wait(0.5)
		print("tour: '%s'; in port in a %s, in the tournament %s, station %d" % [menu._note.text, main.flight.cls.name, t.entered, main.station])
		await _shot("t%d_out" % (55 + how))
		main.take_off()
		await _wait(1.0)
		print("tour: flying: %s, %d in combat, in the tournament %s" % [main.landed.is_empty(), combat.ships.size(), t.entered])


## A siege from its beginning to its end. --level N: a planet whose stations are about at that. --force N: worth of ships besieging it, for each
## of what the planet can muster. --join 0 or 1: the player takes a side. --speed N, for a look at how they go. --moon
func _siege_part() -> void:
	var combat: Combat = main.space_world.combat
	var sieges: Sieges = main.space_world.sieges
	main.input_override = {"thrust": 0.0}
	main.switch_ship(Hulls.of(Hulls.GUNBOAT))
	var level := _arg("--level", 6.0)
	var best := {}
	var least := INF
	for b in Galaxy.bodies:
		if Galaxy.owners[b.id] == Galaxy.PIRATES or b.kind != ("moon" if "--moon" in OS.get_cmdline_user_args() else "planet"):
			continue
		var v: Dictionary = Galaxy.sim.siege(b.id)
		var off := absf(v.towers - level) - minf(3.0, Galaxy.sim.holding(b.id).size()) * 0.6
		if v.siege < 0 and off < least:
			least = off
			best = b
	var id: int = best.id
	var from := -1
	for b in Galaxy.bodies:
		if Galaxy.owners[b.id] != Galaxy.owners[id] and Galaxy.owners[b.id] != Galaxy.PIRATES and (from < 0 or best.world.distance_to(b.world) < best.world.distance_to(Galaxy.bodies[from].world)):
			from = b.id
	var v: Dictionary = Galaxy.sim.siege(id)
	var held := 0.0
	var who: Array = []
	for t in Galaxy.sim.holding(id):
		for s in t.ships:
			held += Hulls.of(s["class"]).combat
			who.append(Hulls.of(s["class"]).name)
	# What the simulation makes of it: a level's worth of towers, and of batteries, and those at home.
	var need := (float(v.towers) * 36.0 + float(v.batteries) * 6.0 + held) * _arg("--force", 1.3)
	var classes: Array = []
	var mix := [Hulls.WARSHIP, Hulls.GUNBOAT, Hulls.FIGHTER, Hulls.WARSHIP, Hulls.CAPITAL, Hulls.GUNBOAT, Hulls.FIGHTER, Hulls.FIGHTER]
	while need > 0.0 and classes.size() < 60:
		var cls: int = mix[classes.size() % mix.size()]
		classes.append(cls)
		need -= Hulls.of(cls).combat
	print("tour: %s, radius %.0f, %d levels of stations and %d of batteries, held by %d ships (%s), worth %.0f; besieged by %d from %s" % [best.name, best.radius, v.towers, v.batteries,
		who.size(), ", ".join(who), held, classes.size(), Galaxy.bodies[from].name])
	var out := Vector3(1, 0, 0)
	_teleport((best.world as Vector3) + out * 5200.0 + Vector3.UP * 300.0, -out, 0.0)
	await _wait(0.5)
	var siege: int = Galaxy.sim.start_siege(id, from, classes)
	v = Galaxy.sim.siege(id)
	out = Vector3(v.breach.x, 0.0, v.breach.y)
	var side := out.cross(Vector3.UP)
	var look := func(p: Vector3, at: Vector3) -> void:
		_teleport(space_clear(p), (at - p).normalized(), 0.0)
	var mid: Vector3 = best.world
	look.call(mid + out * 3400.0 + side * 1500.0 + Vector3.UP * 700.0, mid + out * 1200.0)
	Engine.time_scale = _arg("--speed", 1.0)
	await _wait_until(func(): return sieges.on.has(id), 6.0)
	print("tour: siege %d, on screen %s, msg '%s'" % [siege, sieges.on.has(id), main.msg])
	if not sieges.on.has(id):
		return
	var x: Dictionary = sieges.on[id]
	var join := int(_arg("--join", -1.0))
	if join >= 0:
		sieges.join(id, join)
	await _wait(0.5)
	await _shot("siege%d_00" % level)
	if "--checks" in OS.get_cmdline_user_args():
		await _siege_checks(id, look)
		return
	var t0: float = main.elapsed
	var said := ""
	var frames: Array = []
	var last := Time.get_ticks_usec()
	var next := 0.0
	var shot := 0
	var views := [
		func(): look.call(mid + out * 2900.0 + side * 700.0 + Vector3.UP * 350.0, mid),
		func(): look.call(mid + out * 1100.0 + side * 700.0 + Vector3.UP * 330.0, mid + out * 500.0),
		func(): look.call(mid + side * 1300.0 + out * 500.0 + Vector3.UP * 200.0, mid + out * 600.0),
		func(): look.call(mid + out * 500.0 + side * 250.0 + Vector3.UP * 620.0, mid + out * 2400.0)]
	while sieges.on.has(id) and main.elapsed - t0 < _arg("--most", 900.0):
		await get_tree().process_frame
		frames.append((Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
		main.hull = main.flight.cls.hull
		if main.msg != said:
			said = main.msg
			if not "destroyed" in said:
				print("tour: %5.0f s  %s" % [main.elapsed - t0, said])
		var t: float = main.elapsed - t0
		if t >= next:
			next += 15.0
			var tell: Array = []
			for k in 2:
				var ships: Array = sieges._ships(x, k).filter(func(s): return not s.has("fixed"))
				var all := 0
				var mending := 0
				for f in sieges._in(x, k):
					all += f.info.ships.size()
					mending += f.recs.filter(func(r): return r.has("mend")).size()
				tell.append("%d big %d small, %d going home, %d mending, %d in all" % [ships.filter(func(s): return Sieges.big(s.hull)).size(), ships.filter(func(s): return not Sieges.big(s.hull)).size(),
					ships.filter(func(s): return s.ai.mode == "home").size(), mending, all])
			print("tour: %5.0f s  towers to go %d, batteries %d | besiegers %s | planet %s | %d rounds, %d missiles, %d rockets" % [t, x.left[0], x.left[1], tell[0], tell[1], combat.rounds.size(),
				combat.missiles.filter(func(m): return not m.has("rocket")).size(), combat.missiles.filter(func(m): return m.has("rocket")).size()])
			if t > 10.0 and DisplayServer.get_name() != "headless" and shot < 14:
				views[shot % views.size()].call()
				await _wait(0.6)
				await _shot("siege%d_%02d" % [level, shot + 1])
				shot += 1
				last = Time.get_ticks_usec()
	Engine.time_scale = 1.0
	frames.sort()
	v = Galaxy.sim.siege(id)
	var took: float = main.elapsed - t0
	await _wait(0.3)
	print("tour: over %s after %.0f s: '%s'; %d levels of towers left, %d down; frame ms middle %.1f, 99 in 100 under %.1f, worst %.1f" % [not sieges.on.has(id), took, main.msg, v.towers, v.down,
		frames[frames.size() / 2], frames[frames.size() * 99 / 100], frames[-1]])
	await _wait(4.0)
	if DisplayServer.get_name() != "headless":
		views[2].call()
		await _wait(0.5)
		await _shot("siege%d_20" % level)


## What happens round the edges of one: the player leaves it and comes back, tries to dock, and is mended.
func _siege_checks(id: int, look: Callable) -> void:
	var sieges: Sieges = main.space_world.sieges
	var docks: Docks = main.space_world.docks
	var b: Dictionary = Galaxy.bodies[id]
	var x: Dictionary = sieges.on[id]
	await _wait(12.0)
	var tower: Dictionary = x.towers[0]
	print("tour: joined %d; a tower: %s, hostile %s, friend %s, %s" % [x.joined, tower.crew.name_of(tower), tower.crew.is_hostile(tower), tower.crew.is_friend(tower), tower.crew.about(tower)])
	main.space_world.combat._damage_ship(tower, 1e6)
	print("tour: hit it: joined %d, gone %s, towers to go %d, the simulation has %d down; '%s'" % [x.joined, tower.gone, x.left[0], Galaxy.sim.siege(id).down, main.msg])
	var side: int = x.joined
	for s in sieges._ships(x, side):
		if s.has("fixed") or s.gone or not Sieges.big(s.hull) or docks.has(s):
			continue
		main.hull = 100.0
		var t: float = main.elapsed
		while main.elapsed - t < 8.0 and not s.gone:
			main.flight.place((s.pos as Vector3) + Vector3(0, 70, 0) - main.space_world.center, s.dir, 0.0)
			await get_tree().process_frame
		print("tour: beside %s for 8 s: hull 100 to %.0f of %.0f, '%s'" % [s.crew.name_of(s), main.hull, main.flight.cls.hull, main.msg])
		break
	var xf: Transform3D = docks.ports[id].at[-1]
	var slot := -1
	for i in DockingStation.slots_for(main.flight.cls):
		if docks._free(b, docks.ports[id].at.size() - 1, i):
			slot = i
	if slot >= 0:
		main.flight.place(xf * DockingStation.slot(slot) - main.space_world.center, -xf.basis.z, 0.0)
		main._find_zone()
		print("tour: in a dock: %s" % main._landing())
	var down: int = Galaxy.sim.siege(id).down
	look.call((b.world as Vector3) + Vector3(0, 300, 9500), b.world)
	await _wait(3.0)
	var v: Dictionary = Galaxy.sim.siege(id)
	print("tour: gone away: on screen %s, siege %d staged %s, %d down (%d before), things left over %d, held %s" % [sieges.on.has(id), v.siege, v.staged, v.down, down,
		main.space_world.combat.ships.filter(func(s): return s.has("fixed")).size(), docks.ports.has(id) and docks.ports[id].held])
	Galaxy.sim.advance_game_seconds(86400)
	v = Galaxy.sim.siege(id)
	print("tour: a day on: siege %d, %d down" % [v.siege, v.down])
	look.call((b.world as Vector3) + Vector3(0, 300, 3000), b.world)
	await _wait(4.0)
	print("tour: back: on screen %s, '%s', towers up %d" % [sieges.on.has(id), main.msg, sieges.on[id].towers.size() if sieges.on.has(id) else -1])
	var near := {}
	for o in Galaxy.sectors[b.sector].bodies:
		if o.id != id and (near.is_empty() or b.world.distance_to(o.world) < b.world.distance_to(near.world)):
			near = o
	if not near.is_empty():
		_land_at(near.id)
		await _wait(1.0)
		v = Galaxy.sim.siege(id)
		print("tour: landed at %s: on screen %s, staged %s, ships about %d" % [near.name, sieges.on.has(id), v.staged, main.space_world.combat.ships.size()])
		main.take_off()
		await _wait(3.0)
		print("tour: up again: on screen %s" % sieges.on.has(id))
