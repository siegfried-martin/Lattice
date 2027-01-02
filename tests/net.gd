extends SceneTree
## Several players (NET-2, NET-3, NET-9, NET-10): a server with no window and two players' games on this machine, who join it, pick, and fight a round
## to its end. This is one of the players, and starts the server and the other, which is this again with --second: it only sits there.
## Run with: godot --headless --path . --script tests/net.gd

## The port it's all on. LATTICE_PORT in the environment moves it, for two checkouts on one machine that run their tests at once: this
## test is at that number. The server and the second player are started from here, and have the same environment.
static var PORT: int = (int(OS.get_environment("LATTICE_PORT")) + 0) if OS.get_environment("LATTICE_PORT").is_valid_int() else 24711

var _net: Node
var _second := false
var _failed := false
var _saw := {}                 # what this player's game has been through
var _hurt := 0.0


func _initialize() -> void:
	_go.call_deferred()


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		printerr("net%s: FAILED: %s" % [" (second)" if _second else "", what])


## Waits until it's so, or this many real seconds have gone.
func _until(what: Callable, most: float) -> bool:
	var end := Time.get_ticks_msec() + most * 1000.0
	while not what.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true


func _phase(name: String) -> bool:
	return _net.setup.get("phase", "") == name


func _go() -> void:
	_second = "--second" in OS.get_cmdline_user_args()
	await process_frame
	_net = root.get_node("Net")
	var Hulls: GDScript = load("res://scripts/hulls.gd")
	_net.dropped.connect(func(why: String): _saw.dropped = why)
	if _second:
		_net.join("127.0.0.1:%d" % PORT, "Second")
		_expect(await _until(func(): return _net.setup.get("players", {}).size() == 2, 15.0), "the second player didn't get in")
		_net.ask(["ship", Hulls.SCOUT])
		await _fight(false)
		_finish()
		return

	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://")]
	_net.hold("First", PORT)
	var server: int = _net._spawned
	_expect(await _until(func(): return _phase("setup") or not OS.is_process_running(server), 20.0) and _phase("setup"), "nobody let the first player in: %s" % _saw.get("dropped", "no word"))
	if _failed:
		OS.kill(server)
		quit(1)
		return
	_expect(_net.setup.holder == _net.me and _net.setup.players[_net.me].name == "First", "whoever started it doesn't hold it: %s" % _net.setup)
	_net.ask(["start"])   # with nobody on the other side: it mustn't
	var other := OS.create_process(OS.get_executable_path(), args + ["--script", "tests/net.gd", "--", "--second"])
	_expect(await _until(func(): return _net.setup.players.size() == 2 or not OS.is_process_running(other), 20.0) and _net.setup.players.size() == 2, "the second player never came")
	_expect(_phase("setup"), "a fight started with nobody on the other side")
	_net.ask(["ship", Hulls.GUNBOAT])
	_net.ask(["add", 1, Hulls.FIGHTER])
	_net.ask(["add", 0, Hulls.SCOUT])
	_expect(await _until(func(): return _net.setup.extras.size() == 2 and _net.setup.players.values().any(func(p): return p.cls == Hulls.SCOUT), 5.0), "what was picked didn't come back: %s" % _net.setup)
	_expect(_net.setup.players.values().map(func(p): return p.team) == [0, 1], "two players aren't on two teams")
	_net.ask(["start"])
	await _fight(true)
	_expect(not OS.is_process_running(other) or await _until(func(): return not OS.is_process_running(other), 8.0), "the second player's game never finished")
	_expect(OS.get_process_exit_code(other) == 0, "the second player's game went wrong (see above)")
	_net.hang_up()
	_expect(await _until(func(): return not OS.is_process_running(server), 5.0), "the server went on with nobody there")
	_finish()


func _finish() -> void:
	print("net%s: %s" % [" (second)" if _second else "", "FAILED" if _failed else "ok"])
	quit(1 if _failed else 0)


## A round, as it's played: this player goes for the others, or just sits there.
func _fight(goes: bool) -> void:
	_expect(await _until(func(): return _phase("fight"), 15.0), "no fight came")
	if _failed:
		return
	var at: Dictionary = _net.setup.fight.at[_net.me]
	load("res://scripts/bout.gd").open(self)
	_expect(await _until(func(): return current_scene != null and current_scene.get("contest") != null and current_scene.contest.on, 15.0), "the game didn't open on the fight")
	if _failed:
		return
	var main: Node = current_scene
	var combat: Node = main.space_world.combat
	var contest: Node = main.contest
	combat.said.connect(func(e: Array): _saw[e[0]] = e)
	main.input_override = {"thrust": 0.0}
	_expect(main._to_world(main.flight.pos).distance_to(at.pos) < 5.0, "the player isn't in their place")
	_expect(await _until(func(): return combat.ships.size() == 3, 10.0), "there are %d other ships of 3" % combat.ships.size())
	_expect(contest.ships[0].size() == 1 and contest.ships[1].size() == 2, "the teams are wrong: %d and %d" % [contest.ships[0].size(), contest.ships[1].size()])
	_expect(await _until(func(): return contest.ready_t <= 0.0, 30.0), "the round never started")
	var hull: float = main.hull
	var far := 0.0        # how far the others' ships jump in a frame, beyond what their speed says
	var was := {}
	var end := Time.get_ticks_msec() + 45000
	while is_instance_valid(main) and main == current_scene and contest.over <= 0.0 and Time.get_ticks_msec() < end:
		for s in combat.ships:
			if was.has(s.id) and not contest.out:
				far = maxf(far, (s.pos as Vector3).distance_to(was[s.id][0]) - (s.vel as Vector3).length() * combat.get_process_delta_time())
			was[s.id] = [s.pos]
		_saw.rounds = maxi(_saw.get("rounds", 0), combat.rounds.filter(func(r): return not r.side.player).size())
		_saw.missiles = maxi(_saw.get("missiles", 0), combat.missiles.filter(func(m): return not m.player).size())
		_hurt = maxf(_hurt, hull - main.hull)
		if goes and not contest.out:
			_chase(main, contest)
		await process_frame
	_expect(contest.over > 0.0, "the round never ended: %d and %d left" % [contest.ships[0].size(), contest.ships[1].size()])
	_expect(contest.won == goes, "it was %s: %s" % ["won" if contest.won else "lost", contest.why])
	_expect(_saw.rounds > 0, "nobody else was seen to fire")
	print("net%s: seen of the others: %d rounds and %d missiles at once; %.0f m the farthest jump; %.0f harm done to this one" % [" (second)" if _second else "", _saw.rounds, _saw.missiles, far, _hurt])
	if not goes:
		_expect(contest.out and _hurt >= hull, "the second player wasn't destroyed: %.0f of %.0f" % [_hurt, hull])
	_expect(await _until(func(): return _phase("setup"), 10.0), "it didn't go back to being set up")
	_expect(_net.setup.last == "Blue won" and _net.setup.players.size() >= 1 and (not goes or _net.setup.extras.size() == 2), "the setup isn't as it was: %s" % _net.setup)


## Behind the nearest of the others, and firing.
func _chase(main: Node, contest: Node) -> void:
	var me: Vector3 = main._to_world(main.flight.pos)
	var best := {}
	for s in contest.ships[1]:
		if best.is_empty() or me.distance_to(s.pos) < me.distance_to(best.pos):
			best = s
	if best.is_empty():
		return
	var from: Vector3 = (best.pos as Vector3) - (best.dir as Vector3) * 90.0
	var to: Vector3 = (best.pos as Vector3) + (best.vel as Vector3) * 0.13
	main.flight.place(from - main.space_world.center, (to - from).normalized(), (best.vel as Vector3).length())
	main.input_override = {"thrust": 0.0, "fire": true, "alt": Engine.get_process_frames() % 200 < 5}
	if Engine.get_process_frames() % 300 == 0:
		main.fire_missile()
