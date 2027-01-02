extends SceneTree
## The whole game with several players (NET-1, NET-5, NET-6, NET-7): a server with no window running the world (WorldServer), and two
## players' games on this machine that join it. Each is a character of its own, they see each other's ships, what one asks of the
## simulation is answered for them, and when they fly far apart the world's ships are there round each. This is one of the players,
## and starts the server and the other, which is this again with --second.
##
## There's no game behind either player here: only what one sends and is sent.
## Run with: godot --headless --path . --script tests/world.gd

## The port it's all on. LATTICE_PORT in the environment moves it, for two checkouts on one machine that run their tests at once: this
## test is at that number and 2. The server and the second player are started from here, and have the same environment.
static var PORT: int = (int(OS.get_environment("LATTICE_PORT")) + 2) if OS.get_environment("LATTICE_PORT").is_valid_int() else 24713
const NEAR := 9000.0           # m: a ship this near is "round" a player

var _net: Node
var _second := false
var _failed := false
var _ships := {}               # ship id -> what the server said of it: CombatServer._of
var _places := {}              # ship id -> where it is, as last sent
var _sim := {}                 # ticket -> [what, answer, what's so]
var _pushed := {}              # what's so of this player, as last sent unasked
var _lines: Array = []         # what's been said on the channel, as this player hears it
var _said := {}                # what else the server's said to this player: landed, placed, refused
var _at := Vector3.ZERO
var _dir := Vector3.FORWARD
var _since := 0.0


func _initialize() -> void:
	_go.call_deferred()


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		printerr("world%s: FAILED: %s" % [" (second)" if _second else "", what])


## Waits until it's so, or this many real seconds have gone, saying where this player is meanwhile as their game would.
func _until(what: Callable, most: float) -> bool:
	var end := Time.get_ticks_msec() + most * 1000.0
	while not what.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
		_report()
	return true


func _report() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _at == Vector3.ZERO or now - _since < 1.0 / 30.0 or not _net.client():
		return
	_since = now
	_net.report(load("res://scripts/wire.gd").report({"pos": _at, "dir": _dir, "vel": Vector3.ZERO}, []))


func _told(what: PackedByteArray) -> void:
	for e in bytes_to_var(what)[1]:
		match e[0]:
			"ship":
				_ships[e[1]] = e
				_places[e[1]] = e[7]
			"gone":
				_ships.erase(e[1])
				_places.erase(e[1])
			"landed", "placed", "refused", "asks":
				_said[e[0]] = e
			"said":
				_lines.append(e)
			"sim":
				if e[1] == "push":
					_pushed = e[4]
				else:
					_sim[e[2]] = [e[1], e[3], e[4]]


func _state_came(what: PackedByteArray) -> void:
	var ships: Dictionary = load("res://scripts/wire.gd").read_state(what).ships
	for id in ships:
		if _ships.has(id):
			_places[id] = ships[id].pos


func _mine() -> Dictionary:
	return _net.setup.get("players", {}).get(_net.me, {})


func _round(p: Vector3) -> Array:
	return _places.keys().filter(func(id): return _ships.has(id) and _ships[id][6] == 0 and (_places[id] as Vector3).distance_to(p) < NEAR)


func _go() -> void:
	_second = "--second" in OS.get_cmdline_user_args()
	await process_frame
	_net = root.get_node("Net")
	var galaxy: Node = root.get_node("Galaxy")
	var saw := {}
	_net.dropped.connect(func(why: String): saw.dropped = why)
	_net.told.connect(_told)
	_net.state_came.connect(_state_came)

	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://")]
	var server := -1
	if not _second:
		server = OS.create_process(OS.get_executable_path(), args + ["--", "--server", "--world", "--warm", "--until-left", "--port=%d" % PORT])
	_net.join("127.0.0.1:%d" % PORT, "Second" if _second else "First")
	var here := func() -> bool: return _net.setup.get("phase", "") == "world" and _net.setup.get("at", {}).has(_net.me)
	_expect(await _until(func(): return here.call() or server >= 0 and not OS.is_process_running(server), 40.0) and here.call(), "nobody let this player into the world: %s" % saw.get("dropped", "no word"))
	if _failed:
		if server >= 0:
			OS.kill(server)
		quit(1)
		return
	var me: Dictionary = _mine()
	var start: Dictionary = _net.setup.at[_net.me]
	_at = start.pos
	_dir = start.dir
	_expect(me.who >= 0 and _net.setup.seed == galaxy.this_seed, "no character, or another world: %s" % me)
	_net.ask(["ready"])
	var other := -1
	if not _second:
		other = OS.create_process(OS.get_executable_path(), args + ["--script", "tests/world.gd", "--", "--second"])
	_expect(await _until(func(): return _net.setup.players.size() == 2, 30.0), "the other player never came")
	if _failed:
		_net.hang_up()
		quit(1)
		return
	var theirs: int = _net.setup.players.keys().filter(func(p): return p != _net.me)[0]
	_expect(_net.setup.players[theirs].who != me.who and _net.setup.players[theirs].who >= 0, "two players are one character: %s" % _net.setup.players)
	# Each other's ships: the other's is told of, and it's where they say it is.
	var seen := func() -> Array: return _ships.values().filter(func(e): return e[6] == theirs)
	_expect(await _until(func(): return not seen.call().is_empty(), 10.0), "the other player's ship was never told of")
	_expect(not _ships.has(start.id) or _ships[start.id][6] == _net.me, "this player's own ship is somebody else's")
	# What a ship is, in the world (WorldCombat): the other player's says who they are, and a ship's taken by who's looking (WorldSeen).
	if not seen.call().is_empty():
		var more: Dictionary = seen.call()[0][12]
		_expect(more.get("who", -1) == _net.setup.players[theirs].who and more.has("tint") and more.get("foes", [0]).is_empty(), "the other player's ship isn't said to be theirs: %s" % more)
	var Seen: GDScript = load("res://scripts/world_seen.gd")
	var after_me: Dictionary = Seen.known({"tint": Color.GREEN, "fleet": "x3", "pirate": true, "foes": [me.who], "friends": []}, me.who, null)
	var after_them: Dictionary = Seen.known({"tint": Color.GREEN, "fleet": "x3", "pirate": true, "foes": [me.who + 1], "friends": [me.who]}, me.who, null)
	_expect(after_me.side.on_player and after_me.extra.seen.foe and not after_me.extra.seen.friend and after_me.extra.fleet == "x3", "a ship that's after this player isn't taken so: %s" % after_me)
	_expect(not after_them.side.on_player and after_them.extra.seen.friend and after_them.tint == Color.GREEN, "a ship that's after somebody else is taken as after this player: %s" % after_them)

	# What's asked of the simulation is answered for this player's character, and nobody else's.
	_net.ask(["sim", "so", 1, "", []])
	_net.ask(["sim", "ask", 2, "character", [me.who]])
	_net.ask(["sim", "ask", 3, "launch_everything", []])   # what isn't on the list isn't done
	_net.ask(["sim", "act", 4, "dump", []])   # with nothing in the hold
	_expect(await _until(func(): return _sim.has(1) and _sim.has(2) and _sim.has(3) and _sim.has(4), 10.0), "the simulation didn't answer: %s" % [_sim.keys()])
	if _sim.has(1) and _sim.has(2):
		_expect(_sim[1][2].get("player", {}).get("id", -1) == me.who, "what's so is of somebody else: %s" % _sim[1][2].get("player", {}).get("id", "nobody"))
		_expect(not (_sim[2][1] as Dictionary).is_empty(), "no character came back")
		_expect(_sim[3][1] == null, "what isn't asked for from here was answered")
	_expect(await _until(func(): return _pushed.get("player", {}).get("id", -1) == me.who, 5.0), "what's so wasn't sent unasked")

	# The channel (NET-11): the server says who's waiting on this player (nobody, yet), and somebody hailed answers or doesn't, and says why.
	_expect(await _until(func(): return _said.has("asks"), 8.0) and (_said.get("asks", [0, {}])[1] as Dictionary).has("talking"), "nothing was said of who's waiting on this player")
	if not _second:
		var tried := 0
		for id in _ships.keys():
			var e: Array = _ships[id]
			if e[6] == 0 and (e[12] as Dictionary).get("hail", false) and (_places[id] as Vector3).distance_to(start.pos) < 60000.0:
				_said.erase("refused")
				var had := _lines.size()
				_net.ask(["hail", id, {"attacked": false, "dry": false, "room": 0.0, "quote": 0.0}])
				tried += 1
				_expect(await _until(func(): return _lines.size() > had or _said.has("refused"), 8.0), "somebody hailed neither answered nor was said not to")
				if _lines.size() > had:
					break
		_net.ask(["hail", -5, {}])   # nobody
		_net.ask(["say", 0])
		print("world: %d hailed, %d lines heard; %s" % [tried, _lines.size(), _said.get("refused", ["", "", "nobody refused"])[2]])
		_expect(tried > 0, "nobody about could be hailed")
	else:   # beside the first, what's said to them is heard here too (tests/channel.gd holds it to that: here it's only looked at)
		await _until(func(): return not _lines.is_empty(), 10.0)
		print("world (second): %d lines overheard beside the first" % _lines.size())

	# Into port and out again (NET-3, NET-8): the first says it's docked where it started. It's out of the world in flight, what it
	# asks is still answered, and it leaves from where it put in.
	var port := -1
	for b in galaxy.bodies:
		if b.kind == "planet" and (port < 0 or (b.world as Vector3).distance_to(start.pos) < (galaxy.bodies[port].world as Vector3).distance_to(start.pos)):
			port = b.id
	if not _second:
		_net.ask(["land", port])
		_expect(await _until(func(): return _said.has("landed") and _mine().get("landed", -1) == port and not _net.setup.at.has(_net.me), 10.0), "it didn't land at %d: %s, %s" % [port, _said.get("landed", "no word"), _mine()])
		_net.ask(["sim", "so", 5, "", []])
		_expect(await _until(func(): return _sim.has(5), 5.0) and _sim[5][2].get("player", {}).get("id", -1) == me.who, "in port, the simulation didn't answer")
		_net.ask(["leave"])
		_expect(await _until(func(): return _said.has("placed") and _net.setup.at.has(_net.me) and not _mine().has("landed"), 10.0), "it didn't leave: %s" % _mine())
		if _said.has("placed"):
			_expect((_said.placed[1].pos as Vector3).distance_to(start.pos) < 5.0, "it left from somewhere else: %s" % _said.placed[1])
			_at = _said.placed[1].pos
		# And at a station: nothing of the simulation's to settle, but the ship's out of flight all the same, and leaves from there.
		if not galaxy.stations.is_empty() and not _failed:
			var st: Vector3 = (galaxy.stations[0].world as Vector3) + Vector3(0, 300, 0)
			_at = st
			_said.clear()
			await _until(func(): return false, 1.5)
			_net.ask(["berth", 0])
			_expect(await _until(func(): return _said.has("landed") and _mine().get("station", -1) == 0 and not _net.setup.at.has(_net.me), 10.0), "it didn't put in at a station: %s, %s" % [_said.get("refused", "no word"), _mine()])
			_net.ask(["leave"])
			_expect(await _until(func(): return _said.has("placed") and _net.setup.at.has(_net.me) and not _mine().has("station"), 10.0), "it didn't leave the station: %s" % _mine())
			if _said.has("placed"):
				_expect((_said.placed[1].pos as Vector3).distance_to(st) < 5.0, "it left the station from somewhere else: %s" % _said.placed[1])
			_at = start.pos

	# Far apart: the second goes to where a fleet's travelling, a long way off, and the world's ships are there round each of them.
	var home: Vector3 = start.pos
	if _second:
		var far := {}
		for t in galaxy.sim.travellers(Vector2.ZERO, 1e9, false):
			var p: Vector3 = Vector3(t.position.x, 0.0, t.position.y) * (galaxy.WIDTH as float)
			if p.distance_to(home) > 60000.0 and (far.is_empty() or p.distance_to(home) > (far.p as Vector3).distance_to(home)):
				far = {"p": p}
		_expect(not far.is_empty(), "nobody's travelling far from where the game starts")
		if not far.is_empty():
			_at = far.p + Vector3(0.0, 150.0, 0.0)
	var there := func() -> Vector3: return _places.get(seen.call()[0][1], home) if not seen.call().is_empty() else home
	_expect(await _until(func(): return _second or (there.call() as Vector3).distance_to(home) > 60000.0, 20.0), "the other player never went anywhere")
	if _second:   # and nobody docks from out there, once the server's heard where they are
		await _until(func(): return false, 1.5)
		_net.ask(["land", port])
		_expect(await _until(func(): return _said.has("refused"), 10.0) and not _mine().has("landed"), "it docked from %.0f km off" % (_at.distance_to(home) / 1000.0))
	var both := func() -> bool: return not _round.call(_at).is_empty() and not _round.call(there.call()).is_empty()
	_expect(await _until(both, 40.0), "with the players far apart, %d of the world's ships round this one and %d round the other, of %d told of" % [
		_round(_at).size(), _round(there.call()).size(), _ships.size()])
	var plain: Array = _ships.values().filter(func(e): return e[6] == 0)
	_expect(plain.all(func(e): return e[12] is Dictionary and e[12].has("fleet") and e[12].has("pirate") and e[12].get("who", 0) == -1), "a ship of the world's is said to be a player's, or nothing's said of it")
	print("world%s: character %d; %d ships told of, %d round this player and %d round the other, %.0f km apart" % [" (second)" if _second else "", me.who, _ships.size(),
		_round(_at).size(), _round(there.call()).size(), _at.distance_to(there.call()) / 1000.0])

	if _second:
		await _until(func(): return false, 3.0)   # the first has its look
		# Gone, and back by the same name: the same character, in port where it last put in, and not flying (OPN-50, proposed).
		_net.hang_up()
		_said.clear()
		await _until(func(): return false, 1.0)
		_net.join("127.0.0.1:%d" % PORT, "Second")
		_expect(await _until(func(): return _net.setup.get("phase", "") == "world" and _net.setup.players.has(_net.me), 15.0), "it wasn't let back in")
		if not _failed:
			_expect(_mine().who == me.who and _mine().has("landed") and not _net.setup.at.has(_net.me), "back by the same name, it isn't who it was, in port: %s (was %d)" % [_mine(), me.who])
			_net.ask(["ready"])
			_expect(await _until(func(): return _said.has("landed"), 8.0), "back in port, its game wasn't told so")
		_net.hang_up()
		_finish()
		return
	_expect(await _until(func(): return not OS.is_process_running(other), 45.0), "the second player's game never finished")
	_expect(OS.get_process_exit_code(other) == 0, "the second player's game went wrong (see above)")
	_expect(await _until(func(): return _net.setup.players.size() == 1 and seen.call().is_empty(), 10.0), "the second player left and is still here")
	_net.hang_up()
	_expect(await _until(func(): return not OS.is_process_running(server), 8.0), "the server went on with nobody there")
	if OS.is_process_running(server):
		OS.kill(server)
	_finish()


func _finish() -> void:
	print("world%s: %s" % [" (second)" if _second else "", "FAILED" if _failed else "ok"])
	quit(1 if _failed else 0)
