extends Node
## Dev aid: `godot --path . -- --tour` flies a scripted route and saves screenshots to
## user://tour/, then quits. Not used in normal play.

var main: Node


func _ready() -> void:
	# Keep running when the compositor throttles a hidden window.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("user://tour")
	_run()


func _shot(name: String) -> void:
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
	if "--land" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _land_part()
		get_tree().quit()
		return
	if "--map" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _map_part()
		get_tree().quit()
		return
	if "--jct" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _jct_free_part()
		get_tree().quit()
		return
	if "--hop-only" in OS.get_cmdline_user_args():
		await _wait(1.0)
		await _hop_part()
		get_tree().quit()
		return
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
	main.drive.dock_road(road, d, u, 0.0, 32.0, main.flight.cls.max_speed)


## The map, now and after the simulation has run on for a year.
func _map_part() -> void:
	main.toggle_map()
	await _wait(0.5)
	await _shot("m01_map")
	for i in 365:
		Galaxy.sim.advance_game_seconds(86400)
		if i % 7 == 0:
			main.map_screen._poll = 0.0
			await get_tree().process_frame
	main.map_screen._poll = 0.0
	await _wait(0.3)
	await _shot("m02_map_a_year_on")
	main.toggle_map()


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
	await _wait(3.5)
	await _shot("09_hop_ride")
	await _wait_until(func(): return main.mode == 0, 120.0)
	await _wait(1.0)
	await _shot("10_hop_arrived")


## Yaw and pitch that point from a to b.
func _angles_to(a: Vector3, b: Vector3) -> Vector2:
	var d := (b - a).normalized()
	return Vector2(atan2(-d.x, -d.z), asin(clampf(d.y, -1.0, 1.0)))


func _combat_part() -> void:
	var combat: Combat = main.space_world.combat
	# The start is at a Lattice gate; face away from it so drifting doesn't carry us in.
	main.flight.place(main.flight.pos, -main.flight.forward(), 25.0)
	main.input_override = {"thrust": 0.0}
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
	while main.elapsed - t0 < 3.0 and not combat.ships.is_empty():
		var tgt: Vector3 = combat.ships[0].pos
		var ang := _angles_to(main._to_world(main.ship.transform * main.TURRET_MOUNT), tgt)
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

	# Missile at the drone (spawn a fresh one if the cannon killed it).
	if combat.ships.is_empty():
		main.spawn_test_ship(KEY_P)
		await _wait(0.5)
	main.fire_missile()
	await _wait(0.6)
	await _shot("c05_missile_launch")
	main.space_world.combat.dodge_player_missile(-1)
	await _wait(0.3)
	await _shot("c06_missile_dodge")
	t0 = main.elapsed
	while main.station == 2 and main.elapsed - t0 < 12.0:
		var m: Dictionary = combat.player_missile
		if not m.is_empty() and not combat.ships.is_empty():
			var ang := _angles_to(m.pos, combat.ships[0].pos)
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
		var ang := _angles_to(main._to_world(main.ship.transform * main.TURRET_MOUNT), em.pos)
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
	main.switch_ship(SpaceFlight.FIGHTER)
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
		main.flight.aim_yaw = ang.x
		main.flight.aim_pitch = ang.y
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


## Deepest overlap between any two ships in open space, player included.
func _space_overlap() -> float:
	var caps: Array = [SpaceFlight.capsule(main.flight.cls, main._to_world(main.flight.pos), main.flight.forward())]
	for s in main.space_world.combat.ships:
		caps.append(SpaceFlight.capsule(SpaceFlight.FIGHTER if s.kind == "fighter" else SpaceFlight.FREIGHTER, s.pos, s.dir))
	for n in main.space_world.npcs:
		caps.append(SpaceFlight.capsule(SpaceFlight.FIGHTER if n.get("fighter", false) else SpaceFlight.FREIGHTER, n.node.position, -n.node.basis.z))
	var worst := 0.0
	for i in caps.size():
		for j in range(i + 1, caps.size()):
			worst = maxf(worst, SpaceFlight.capsule_push(caps[i], caps[j]).length())
	return worst


## Deepest overlap on the Lattice between the docked player and traffic, or traffic itself.
func _lattice_overlap() -> float:
	var caps: Array = [SpaceFlight.capsule(SpaceFlight.FREIGHTER, main.ship.position, -main.ship.basis.z)]
	for n in main.highway.npcs:
		caps.append(SpaceFlight.capsule(SpaceFlight.FREIGHTER, n.node.position, -n.node.basis.z))
	var worst := 0.0
	for i in caps.size():
		for j in range(i + 1, caps.size()):
			worst = maxf(worst, SpaceFlight.capsule_push(caps[i], caps[j]).length())
	return worst


## Ships forced into each other in open space, then docked Lattice traffic at 4x speed.
func _collide_part() -> void:
	var combat: Combat = main.space_world.combat
	main.flight.place(main.flight.pos, -main.flight.forward(), 10.0)
	main.input_override = {"thrust": 0.0}
	var here: Vector3 = main._to_world(main.flight.pos)
	for i in 6:
		combat.spawn_dummy(here + main.flight.forward() * (60.0 + 30.0 * i), SpaceFlight.FREIGHTER.max_speed)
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
	main.highway.same_timer = 0.0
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
			if int(main.elapsed - t0) % 20 == 0 and samples % 30 == 0:
				main.drive.change_lane(1 if randf() < 0.5 else -1)
	Engine.time_scale = 1.0
	print("tour: collide lattice %d samples, %d with overlap > 2 m, worst %.1f m, traffic now %d" % [samples, bad, worst, main.highway.npcs.size()])
	await _shot("k2_lattice")


# --- Landing, fuel, asteroids ---------------------------------------------------------------

func _teleport(world: Vector3, face: Vector3, speed: float) -> void:
	main.space_world.set_current_sector(Galaxy.hex_of(world))
	main.flight.place(world - main.space_world.center, face.normalized(), speed)


func _land_part() -> void:
	main.input_override = {"thrust": 0.0}
	await _shot("l01_space_fuel_bar")

	# A service station: fly at it until the landing menu comes up.
	var st: Dictionary = Galaxy.stations[1]
	var from: Vector3 = st.world + Vector3(700, 0, 250)
	_teleport(from, st.world - from, 30.0)
	main.fuel = 30.0
	main.input_override = {"thrust": 1.0}
	await _wait(1.5)
	await _shot("l02_station_approach")
	await _wait_until(func(): return not main.landed.is_empty(), 40.0)
	await _wait(0.3)
	print("tour: landed at %s, paused=%s" % [main.landed.get("name", "-"), get_tree().paused])
	await _shot("l03_station_menu")
	main.refuel()
	await _wait(0.2)
	print("tour: fuel after refuel %.0f" % main.fuel)
	await _shot("l04_refuelled")
	main.take_off()
	main.input_override = {"thrust": 1.0}
	await _wait(2.0)
	print("tour: took off, paused=%s landed=%s" % [get_tree().paused, not main.landed.is_empty()])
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
	await _wait_until(func(): return not main.landed.is_empty(), 40.0)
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
	main.switch_ship(SpaceFlight.FIGHTER)
	await _wait(0.5)
	var combat: Combat = main.space_world.combat
	rp = rock_at.call()
	var here: Vector3 = main._to_world(main.flight.pos)
	combat.fire_cannon(here + (rp - here).normalized() * 10.0, (rp - here).normalized(), Vector3.ZERO, true)
	var t0: float = main.elapsed
	await _wait_until(func(): return combat.rounds.is_empty(), 3.0)
	print("tour: round at a rock %.0f m away stopped after %.2f s (life %.1f s)" % [here.distance_to(rp), main.elapsed - t0, Combat.T.cannon_life])
	main.switch_ship(SpaceFlight.FREIGHTER)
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
