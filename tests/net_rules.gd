extends SceneTree
## What a fight's server and the players' games do with what they're sent (NET-3, NET-9, NET-10), without the network: that it's read as it was written,
## that the server takes a player's word for a hit only if it could be so, that the computer's ships fight a player's as they do any, and that the
## others fly smoothly in a player's game over a bad connection.
## Run with: godot --headless --path . --script tests/net_rules.gd

var _failed := false
var _hulls: GDScript
var _T: Dictionary
var _w: GDScript               # Wire, which can't be named before there's a Galaxy


class Nothing extends Node3D:
	var center := Vector3.ZERO
	var loose: Object = null
	var bumped := {}
	func steer_clear(_p: Vector3, dir: Vector3, _gap := 0.0, _goal := Vector3.INF) -> Vector3: return dir
	func obstacle_hit(_a: Vector3, _b: Vector3) -> float: return -1.0
	func rock_hit(_p: Vector3, _dmg: float, _mine := false) -> void: pass
	func collide_asteroids(_p: Vector3, _r: float, _along := Vector3.ZERO) -> Vector3: return Vector3.ZERO
	func off_planets(p: Vector3, _r := 0.0) -> Vector3: return p
	func flash(_p: Vector3, _c: Color, _s: float) -> void: pass


class Crew extends RefCounted:
	func hit(s: Dictionary) -> bool: return s.side.on_player
	func lost(_s: Dictionary, _side: Dictionary) -> void: pass
	func ask_to_join(_s: Dictionary) -> void: pass
	func name_of(s: Dictionary) -> String: return s.name
	func is_pirate(_s: Dictionary) -> bool: return false
	func is_friend(_s: Dictionary) -> bool: return false


func _initialize() -> void:
	_go.call_deferred()


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		printerr("net_rules: FAILED: ", what)


func _go() -> void:
	await process_frame
	_hulls = load("res://scripts/hulls.gd")
	_T = load("res://scripts/combat.gd").T
	_w = load("res://scripts/wire.gd")
	_wire()
	_claims()
	_computer()
	_bay()
	_second()
	_open()
	_whose_shot()
	await _smooth()
	print("net_rules: ", "FAILED" if _failed else "ok")
	quit(1 if _failed else 0)


func _server() -> Node:
	var c: Node = load("res://scripts/combat_server.gd").new()
	var w := Nothing.new()
	root.add_child(w)
	c.world = w
	w.add_child(c)
	return c


func _side(t: int) -> Dictionary:
	return load("res://scripts/fight_server.gd")._side(t)


func _player(c: Node, peer: int, cls: int, at: Vector3, t := 0) -> Dictionary:
	var s: Dictionary = c.add_player(peer, peer, "P%d" % peer, _hulls.of(cls), Color.WHITE, at, Vector3.FORWARD, {"crew": Crew.new()})
	s.side = _side(t)
	return s


func _ship(c: Node, cls: int, at: Vector3, t := 1) -> Dictionary:
	var s: Dictionary = c.add_sim_ship("it", _hulls.of(cls), Color.WHITE, at, Vector3.BACK, {"crew": Crew.new()})
	s.side = _side(t)
	s.speed = 0.0
	s.ai.mode = "fight"
	return s


func _wire() -> void:
	var dir := Vector3(0.3, -0.4, -0.7).normalized()
	var s := {"id": 7, "hp": 30.0, "max_hp": 120.0, "pos": Vector3(51234.5, -200.25, -8000.75), "dir": dir, "vel": dir * 210.0, "aim": -dir, "beam": Vector3(1, 2, 3), "by_turret": true}
	var m := {"id": 4097, "pos": Vector3(10, 20, 30), "yaw": 1.2, "pitch": -0.3, "speed": 200.0}
	var got: Dictionary = _w.read_state(_w.state(12.5, [s, {"id": 8, "hp": 1.0, "max_hp": 1.0, "pos": Vector3.ZERO, "dir": Vector3.UP, "vel": Vector3.ZERO}], [m]))
	var a: Dictionary = got.ships[7]
	_expect(got.t == 12.5 and got.ships.size() == 2 and got.ships[8].hp == 1.0 and not got.ships[8].has("aim"), "a state isn't read as it was written: %s" % got)
	_expect(a.pos.distance_to(s.pos) < 0.02 and a.dir.distance_to(dir) < 0.001 and a.vel.distance_to(s.vel) < 0.3 and a.aim.distance_to(-dir) < 0.001 and a.beam == s.beam and a.by_turret
		and absf(a.hp - 0.25) < 0.001, "a ship isn't read as it was written: %s" % a)
	_expect(got.missiles[4097].pos == m.pos and got.missiles[4097].speed == 200.0, "nor a missile: %s" % got.missiles)
	var late: Dictionary = _w.read_state(_w.state(2600000.05, [s.merged({"id": 70000}, true)], []))   # a server that's been up a month
	_expect(late.t == 2600000.05 and late.ships.has(70000), "a month on, the clock or a ship's number is lost: %s" % late)
	var r: Dictionary = _w.read_report(_w.report(s, [m]))
	_expect(r.pos.distance_to(s.pos) < 0.02 and r.missiles.size() == 1 and r.missiles[0].id == 4097, "nor what a player's game says: %s" % r)
	var fired := [[70000, Vector3(1, 2, 3), Vector3(0, 0, -700), 2.5, 10.0], [-1, Vector3.ZERO, Vector3.UP, 1.0, 5.0]]
	var shots: Dictionary = _w.read_shots(_w.shots(3.0, fired))
	_expect(shots.t == 3.0 and shots.list == fired, "nor shots: %s" % shots)
	var bytes: int = _w.state(0.0, range(24).map(func(i): return s.merged({"id": i}, true)), []).size()
	_expect(bytes < 1350, "a fight of 24 is %d bytes at a time, more than goes in one packet" % bytes)


func _claims() -> void:
	var c := _server()
	var me := _player(c, 1, _hulls.GUNBOAT, Vector3.ZERO)
	var friend := _player(c, 2, _hulls.FIGHTER, Vector3(0, 0, -300))
	var foe := _ship(c, _hulls.WARSHIP, Vector3(0, 0, -500))
	foe.ai.mode = "path"
	var hit := func(whose: Dictionary, how: String, dmg: float) -> float:
		var was: float = whose.hp
		c.claimed(1, ["hit", whose.id, how, dmg, Vector3.FORWARD])
		return was - (whose.hp as float)
	_expect(hit.call(foe, "gun", 20.0) == 0.0, "guns that haven't had time to fire hit something")
	for i in 60:
		c.step(0.025)
	var guns: float = c._guns(me.hull)
	_expect(hit.call(foe, "gun", guns * 0.5) > 0.0, "a hit that could be so isn't taken")
	_expect(hit.call(foe, "gun", guns * 20.0) == 0.0, "nor should one be for more than the guns do")
	_expect(hit.call(foe, "gun", -50.0) == 0.0 and hit.call(foe, "gun", NAN) == 0.0, "nor one that mends it, or is no number")
	_expect(hit.call(friend, "gun", 10.0) == 0.0, "nor on their own side")
	foe.pos = Vector3(0, 0, -9000)
	_expect(hit.call(foe, "gun", 10.0) == 0.0, "nor from 9 km")
	foe.pos = Vector3(0, 0, -200)
	_expect(hit.call(foe, "laser", 1.0) == 0.0, "a ship with no laser burned something")
	_expect(hit.call(foe, "ram", 50.0) == 0.0, "a ship with no ram rammed something")
	_expect(hit.call(foe, "missile", 100.0) == 0.0, "a missile nobody launched hit something")
	c.said.clear()
	c.claimed(1, ["launched", 4096 * 2 + 1, Vector3.ZERO, Vector3.FORWARD, 200.0, false])
	_expect(c.missiles.is_empty(), "a player launched a missile with another's number")
	c.claimed(1, ["launched", 4096 + 1, Vector3.ZERO, Vector3.FORWARD, 200.0, false])
	_expect(c.missiles.size() == 1 and c.said.any(func(e): return e[0] == 0 and e[1][0] == "missile"), "a player's missile isn't there for the others")
	c.claimed(1, ["missile_end", 4096 + 1, foe.pos, "Direct hit", true])
	_expect(c.missiles.is_empty() and hit.call(foe, "missile", _T.missile_damage) > 0.0, "the missile that got there did nothing")
	# Everything the server says of a player's harm is its own figure.
	c.said.clear()
	c.claimed(2, ["hurt", 15.0])
	_expect(c.said.any(func(e): return e[0] == 2 and e[1][0] == "hurt" and e[1][2] == friend.hp) and friend.hp == friend.max_hp - 15.0, "running into something did %.0f: %s" % [friend.max_hp - friend.hp, c.said])
	c.claimed(2, ["hurt", 1000.0])
	_expect(friend.gone and not c.players.has(2) and c.said.any(func(e): return e[0] == 0 and e[1] == ["gone", friend.id, true]), "nobody's told that a player's lost")
	# A missile nothing more is said of doesn't fly for ever.
	c.claimed(1, ["launched", 4096 + 2, Vector3.ZERO, Vector3.FORWARD, 200.0, false])
	for i in 120:
		c.step(0.025)
	_expect(c.missiles.is_empty(), "a missile whose player has gone quiet is still flying")
	c.world.free()


## The computer's ships go for a player's, and are told of all that's fired.
func _computer() -> void:
	var c := _server()
	var me := _player(c, 1, _hulls.WARSHIP, Vector3.ZERO)
	_ship(c, _hulls.FIGHTER, Vector3(0, 0, -900))
	_ship(c, _hulls.GUNBOAT, Vector3(300, 0, -900))
	for i in 40 * 25:
		c.step(0.025)
	var hurt: Array = c.said.filter(func(e): return e[0] == 1 and e[1][0] == "hurt")
	_expect(me.hp < me.max_hp and not hurt.is_empty() and is_equal_approx(hurt[-1][1][2], me.hp), "two of the computer's did %.0f to a player who sat there, who was told of %d" % [me.max_hp - me.hp, hurt.size()])
	_expect(c.shots.size() > 20 and c.said.any(func(e): return e[1][0] == "missile" and e[1][3] == me.id), "%d shots, and no missile at them" % c.shots.size())
	_expect(c.get_children().all(func(n): return n.get_child_count() == 0 and not n is MeshInstance3D), "something's been built to be looked at on a server")
	c.world.free()


func _bay() -> void:
	var c := _server()
	var me := _player(c, 1, _hulls.WARSHIP, Vector3.ZERO)
	_ship(c, _hulls.WARSHIP, Vector3(0, 0, -4000)).ai.mode = "path"
	c.step(0.025)
	c.said.clear()
	c.claimed(1, ["bay"])
	c.step(0.025)
	_expect(c.ships.size() == 4 and c.said.filter(func(e): return e[1][0] == "ship").size() == 2 and c.said.any(func(e): return e[1][0] == "ship" and e[1][11] and e[1][4] == "P1's fighter"), "a warship's two fighters didn't come out: %d ships" % c.ships.size())
	c.claimed(1, ["bay"])
	for i in 40 * 50:
		c.step(0.025)
	_expect(c.ships.size() == 2 and me.ai.bay.size() == 2, "nor go back in: %d ships, %d aboard" % [c.ships.size(), me.ai.bay.size()])
	c.world.free()


## An EMP bomb and a mine go off near one player and not another: it's only the one who's told.
func _second() -> void:
	var acts: Dictionary = load("res://scripts/items.gd").ACTS
	for what in ["EMP bomb", "mine"]:
		var c := _server()
		_player(c, 1, _hulls.WARSHIP, Vector3.ZERO)
		_player(c, 2, _hulls.WARSHIP, Vector3(0, 0, -3000))
		var foe := _ship(c, _hulls.WARSHIP, Vector3(0, 0, 2000))
		foe.ai.mode = "path"
		c.step(0.025)
		var b: Dictionary = c._add_blocker(Vector3(40, 0, 0), Vector3.ZERO, [Vector3.FORWARD], foe.side, acts[what])
		c.said.clear()
		c._set_off(b)
		var told: Array = c.said.filter(func(e): return e[1][0] == ("slowed" if what == "EMP bomb" else "hurt")).map(func(e): return e[0])
		_expect(told == [1], "a %s near the first of two players was told to %s" % [what, told])
		c.world.free()


class Space extends Nothing:
	var whose := -1


class Asked extends Crew:
	var world: Node
	var heard: Array = []
	func hit(_s: Dictionary) -> bool:
		heard.append(["hit", world.whose])
		return true
	func lost(_s: Dictionary, side: Dictionary) -> void: heard.append(["lost", world.whose, side.player])


## The whole game's sides (NET-7): each player a character, and not on a team. Who's after one leaves the other alone, a player can hit anybody, and
## whoever's asked about it is asked for the one who did it.
func _open() -> void:
	var c: Node = load("res://scripts/combat_server.gd").new()
	var w := Space.new()
	root.add_child(w)
	c.world = w
	w.add_child(c)
	var nobody: Dictionary = c.NOBODY
	var a := _player(c, 1, _hulls.WARSHIP, Vector3.ZERO)
	a.side = nobody.merged({"who": 11}, true)
	var b := _player(c, 2, _hulls.WARSHIP, Vector3(0, 0, -250))
	b.side = nobody.merged({"who": 12}, true)
	c.peers = {11: 1, 12: 2}
	var crew := Asked.new()
	crew.world = w
	a.crew = crew
	b.crew = crew
	var pirate := _ship(c, _hulls.FIGHTER, Vector3(0, 0, -900))
	pirate.side = c.after_player(-1, 11)
	pirate.crew = crew
	for i in 40 * 25:
		c.step(0.025)
	_expect(a.hp < a.max_hp and b.hp == b.max_hp, "a pirate after one of two players did %.0f to them and %.0f to the other" % [a.max_hp - a.hp, b.max_hp - b.hp])
	_expect(c.opposed(pirate.side, a.side) and not c.opposed(pirate.side, b.side) and c.opposed(a.side, b.side) and not c.opposed(a.side, a.side), "who's fighting whom is wrong")
	# One that's fighting somebody else as well goes for whichever's nearer.
	var trader := _ship(c, _hulls.FREIGHTER, Vector3(0, 0, 4000))
	trader.side = nobody.merged({"team": "t"}, true)
	trader.ai.mode = "path"
	trader.crew = crew
	pirate.side = c.after_player(-1, 11).merged({"team": "p", "against": "t"}, true)
	c.step(0.025)
	_expect(c._against(pirate.side).size() == 2 and c._against(a.side).size() == 1 and c._against(b.side).is_empty(), "one that's after a trader and a player has %d to fight" % c._against(pirate.side).size())
	pirate.ai.foe = {}
	pirate.pos = Vector3(0, 0, 3000)
	_expect(is_same(c._foe(pirate, 0.1), trader), "it went for the player, 3 km off, with the trader by it")
	# What a player hits needn't be after them, and it's their doing.
	trader.pos = Vector3(200, 0, 0)
	crew.heard.clear()
	var claim := func(peer: int, whose: Dictionary) -> float:
		var was: float = whose.hp
		c.claimed(peer, ["hit", whose.id, "gun", 5.0, Vector3.FORWARD])
		return was - (whose.hp as float)
	_expect(claim.call(2, trader) > 0.0 and crew.heard == [["hit", 12]] and w.whose == -1, "a player's hit on a ship that isn't after them: %s, and %d is being seen to after it" % [crew.heard, w.whose])
	_expect(claim.call(2, a) > 0.0 and claim.call(2, b) == 0.0, "a player can't hit another, or can hit themselves")
	crew.heard.clear()
	trader.hp = 1.0
	claim.call(1, trader)
	_expect(trader.gone and crew.heard == [["hit", 11], ["lost", 11, true]] and w.whose == -1, "whose kill it was: %s" % [crew.heard])
	# What's said to one is said to that one.
	c.said.clear()
	for who in [12, -1, 99]:
		w.whose = who
		c.say("x")
	w.whose = -1
	_expect(c.said == [[2, ["message", "x"]], [0, ["message", "x"]]], "what's said went to %s" % [c.said])
	# A player's mine is theirs to set off.
	b.hull = b.hull.merged({"blocker": true, "arms": b.hull.arms.merged({"blocker": load("res://scripts/items.gd").ACTS.mine}, true)}, true)
	pirate.pos = b.pos + Vector3(60, 0, 0)
	pirate.side = c.after_player(-1, 12)
	pirate.ai.mode = "path"
	c.claimed(2, ["threw", 4096 * 2 + 1, b.pos + Vector3(40, 0, 0), Vector3.ZERO, PackedVector3Array([Vector3.ZERO])])
	_expect(c.blockers.size() == 1, "a player's mine isn't there")
	for i in 20:
		c._update_blocker(c.blockers[0], 0.025) if not c.blockers.is_empty() else null
	_expect(c.blockers.size() == 1, "a player's mine went off without them")
	c.claimed(2, ["set_off", 4096 * 2 + 1])
	_expect(c.blockers.is_empty() and pirate.hp < pirate.max_hp, "nor did it go off when they said")
	w.free()


## Whose a shot is goes by the ship that fired it, and that ship's side is whatever it is now, or was when it went.
func _whose_shot() -> void:
	var c := _server()
	var me := _player(c, 1, _hulls.GUNBOAT, Vector3.ZERO)
	var foe := _ship(c, _hulls.WARSHIP, Vector3(0, 0, -900))
	var other := _ship(c, _hulls.FIGHTER, Vector3(0, 400, -900))
	c._add_round(Vector3.ZERO, Vector3.UP, 1.0, 1.0, other.side)
	c._add_round(Vector3.ZERO, Vector3.UP, 1.0, 1.0, c.NOBODY)
	c._add_round(Vector3.ZERO, Vector3.UP, 1.0, 1.0, c.NOBODY.merged({"ship": foe.id}, true))
	_expect(c.shots.map(func(r): return r[0]) == [other.id, -1, foe.id], "who fired: %s" % [c.shots.map(func(r): return r[0])])
	c.said.clear()
	c.launch_missile(Vector3.ZERO, Vector3.FORWARD, foe.side, me)
	_expect(c.said.any(func(e): return e[1][0] == "missile" and e[1][2] == foe.id and e[1][3] == me.id), "whose missile: %s" % [c.said])
	var passed: Dictionary = _w.read_shots(c.fired(1, _w.shots(0.0, [[foe.id, Vector3.ZERO, Vector3.UP, 1.0, 1.0]])))
	_expect(passed.list[0][0] == me.id, "a player fired as somebody else")
	c.world.free()

	var seen: Node = load("res://scripts/combat_client.gd").new()
	var w := Nothing.new()
	root.add_child(w)
	seen.world = w
	seen.crew = Crew.new()
	w.add_child(seen)
	var hull: Dictionary = _hulls.of(_hulls.FIGHTER)
	var it := func(t: int) -> Array: return ["ship", 9, hull.sim_class, hull.parts, "it", t, 0, Vector3.ZERO, Vector3.FORWARD, 100.0, 100.0, false, {}]
	seen._happen(it.call(1))
	seen._happen(["round", 9, Vector3.ZERO, Vector3.UP, 5.0, 1.0])
	seen._happen(["round", 55, Vector3.ZERO, Vector3.UP, 5.0, 1.0])
	_expect(seen.rounds[0].side.on_player and not seen.rounds[1].side.on_player, "a foe's round isn't one, or a stranger's is")
	seen._happen(it.call(0))
	_expect(seen.ships.size() == 1 and not seen.ships[0].side.on_player and not seen.rounds[0].side.on_player, "a ship that's changed sides hasn't")
	seen._happen(it.call(1))
	seen._happen(["gone", 9, true])
	seen._happen(["round", 9, Vector3.ZERO, Vector3.UP, 5.0, 1.0])
	_expect(seen.ships.is_empty() and seen.rounds[2].side.on_player, "a round that's outlived its ship is nobody's")
	w.free()


## Another's ship, seen over a connection that's late by anything from 40 to 110 ms and loses one in twenty.
func _smooth() -> void:
	var net := root.get_node("Net")
	var c: Node = load("res://scripts/combat_client.gd").new()
	var w := Nothing.new()
	root.add_child(w)
	c.world = w
	c.crew = Crew.new()
	w.add_child(c)
	var hull: Dictionary = _hulls.of(_hulls.FIGHTER)
	net.told.emit(var_to_bytes([0.0, [["ship", 3, hull.sim_class, hull.parts, "it", 1, 0, Vector3.ZERO, Vector3.FORWARD, 100.0, 100.0, false, {}]]]))
	var speed: float = root.get_node("Galaxy").speed
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var post: Array = []      # [when it gets there, what]
	var sent := 0.0
	var real := 0.0
	var worst := 0.0
	var was := Vector3.INF
	var was_dir := Vector3.ZERO
	var me := {"pos": Vector3(0, 0, 900), "vel": Vector3.ZERO, "dir": Vector3.FORWARD, "hull": hull, "alive": true}
	while real < 20.0:
		if real >= sent:
			sent += 0.05
			var t := real * speed
			var a := t * 0.5
			var s := {"id": 3, "hp": 100.0, "max_hp": 100.0, "pos": Vector3(sin(a), 0, cos(a)) * 400.0, "vel": Vector3(cos(a), 0, -sin(a)) * 200.0, "dir": Vector3(cos(a), 0, -sin(a))}
			if r.randf() > 0.05:
				post.append([real + r.randf_range(0.04, 0.11), _w.state(t, [s], [])])
		for p in post.filter(func(p): return p[0] <= real):
			net.state_came.emit(p[1])
			post.erase(p)
		c.update(speed / 60.0, me)
		if real > 1.0 and not c.ships.is_empty():
			var at: Vector3 = c.ships[0].pos
			if was != Vector3.INF:
				worst = maxf(worst, absf(at.distance_to(was) / (200.0 * speed / 60.0) - 1.0))
			_expect(absf(at.length() - 400.0) < 3.0, "it was seen %.0f m off its way" % absf(at.length() - 400.0))
			was = at
		real += 1.0 / 60.0
	_expect(was != Vector3.INF, "it never showed")
	print("net_rules: at worst it went %d%% off its speed in a frame" % roundi(worst * 100.0))
	_expect(worst < 0.35, "another's ship jerks")
	w.free()
