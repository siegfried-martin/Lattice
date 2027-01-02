# Checks what each culture's own weapons do that the Authority's don't (MIL-35). Run by `make check`:
#   godot --headless --path . --script res://tests/culture_weapons.gd
# The Smaxians' (MIL-35): a laser that's short and hot, a blocker that's solid, a missile nobody steers, a ram and an afterburner.
# The Traxians' and the Flaxians' (MIL-36): their cannons and missiles, a mine, an EMP bomb and a conventional one, and the masters going astern.
extends "res://tests/strength.gd"

const FAR := {"pos": Vector3(0, 90000, 0), "vel": Vector3.ZERO, "dir": Vector3.FORWARD, "alive": false}

var _space: Node3D
var _c: Node3D   # Combat
var _t: Node    # a Tournament, as everyone's crew
var _events: Array = []


func _initialize() -> void:
	await process_frame
	_hulls = load("res://scripts/hulls.gd")
	_combat = load("res://scripts/combat.gd")
	_tournament = load("res://scripts/tournament.gd")
	_laser()
	_blocker()
	_javelin()
	_ram()
	_afterburner()
	_cannons()
	_missiles()
	_mine()
	_emp()
	_bomb()
	_masters()
	_theirs()
	if _fails == 0:
		print("culture weapons: ok")
	quit(1 if _fails > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("culture weapons: ", what)


## An empty fight, with one ship of the other side standing still, this far ahead of where the player's weapons fire from.
func _target(ahead: float, cls: int = 12) -> Dictionary:
	if _space != null:
		_space.free()
	_space = Empty.new()
	root.add_child(_space)
	_c = _combat.new()
	_c.world = _space
	_space.add_child(_c)
	_c.rng.seed = 7
	_t = _tournament.new()
	_t.combat = _c
	_t.space = _space
	_space.add_child(_t)
	_t.teams = [[], [cls]]
	_t.ships = [[], _t.line_up(1, -1, Vector3.ZERO, Vector3.BACK)]
	var s: Dictionary = _t.ships[1][0]
	s.pos = Vector3(0.0, 0.0, -ahead - (s.hull.hull_half as float) - (s.hull.hit_r as float))
	s.dir = Vector3.FORWARD
	_events = []
	return s


func _run(seconds: float) -> void:
	var player := FAR.duplicate()
	player.hull = _hulls.of(0)
	var t := 0.0
	while t < seconds:
		t += DT
		_events += _c.update(DT, player)


## The Smaxian laser: half as far, twice as hard, and hot twice as soon.
func _laser() -> void:
	var smaxian: Dictionary = _hulls.of(_hulls.PIGLET).arms.laser
	_expect(_hulls.of(_hulls.FIGHTER).arms.laser.is_empty() and not smaxian.is_empty(), "a piglet's laser is the Smaxians', and a fighter's the Authority's")
	var out: Array = []
	for kind in [{}, smaxian]:
		for ahead in [300.0, 120.0]:
			var s := _target(ahead)
			_c.laser_heat = 0.0
			for i in 30:
				_c.player_laser(Vector3.ZERO, Vector3.FORWARD, true, DT, [], kind)
			out.append([(s.max_hp as float) - (s.hp as float), _c.laser_heat])
	_expect(out[0][0] > 50.0 and out[1][0] > 50.0, "the Authority's laser reaches 300 m: %s" % [out])
	_expect(out[2][0] == 0.0, "the Smaxians' doesn't reach 300 m: %.0f" % out[2][0])
	_expect(absf(out[3][0] / out[1][0] - (smaxian.dps as float)) < 0.05, "at 120 m it does %.0f to the Authority's %.0f" % [out[3][0], out[1][0]])
	_expect(absf(out[3][1] / out[1][1] - (smaxian.heat as float)) < 0.05, "and heats %.2f to its %.2f" % [out[3][1], out[1][1]])


## The Smaxian blocker stops the other side's rounds and lasers, which the Authority's lets through. Both catch a missile.
func _blocker() -> void:
	var smaxian: Dictionary = _hulls.of(_hulls.WARTHOG).arms.blocker
	_expect(smaxian.get("solid", false) and _hulls.of(_hulls.GUNBOAT).arms.blocker.is_empty(), "a warthog's blocker is solid, and a gunboat's isn't")
	var harm: Array = []
	for kind in [{}, smaxian]:
		for what in ["rounds", "laser", "missile"]:
			var s := _target(300.0)
			# A cloud of the target's side between the two, standing still.
			var fast: float = _combat.T.blocker_speed * (kind.get("speed", 1.0) as float)
			_c.fire_blocker(Vector3(0, 0, -150), Vector3.BACK, Vector3.FORWARD * fast, s.side, kind)
			_run(DT)
			if what == "rounds":
				for i in 6:
					_c.fire_cannon(Vector3.ZERO, Vector3.FORWARD, Vector3.ZERO, _combat.PLAYER)
				_run(1.0)
			elif what == "laser":
				for i in 15:
					_c.player_laser(Vector3.ZERO, Vector3.FORWARD, true, DT, [], {})
			else:
				_c.launch_rocket(Vector3.ZERO, Vector3.FORWARD, _combat.PLAYER, 300.0, 4.0)
				_run(1.5)
			harm.append((s.max_hp as float) - (s.hp as float))
	_expect(harm[0] > 50.0 and harm[1] > 20.0, "rounds and a laser go through the Authority's blocker: %s" % [harm])
	_expect(harm[3] == 0.0 and harm[4] == 0.0, "and are stopped by the Smaxians': %s" % [harm])
	_expect(harm[2] == 0.0 and harm[5] == 0.0, "both catch a missile: %s" % [harm])
	# A Traxian round is faster, and has its ship's speed besides: one that crosses a piece at the cloud's edge between two frames is stopped
	# too, though it ends the frame well outside (MIL-36).
	var traxian: Dictionary = _hulls.of(_hulls.WEAPON_MASTER).arms.cannon
	var far := _target(5000.0)
	_c.fire_blocker(Vector3(0, 0, -150), Vector3.BACK, Vector3.FORWARD * _combat.T.blocker_speed * (smaxian.speed as float), far.side, smaxian)
	_run(2.6)   # opened as far as it goes
	var cloud: Dictionary = _c.blockers[-1]
	var outer := 0   # the piece furthest out
	for i in cloud.dirs.size():
		if (cloud.dirs[i] as Vector3).length() > (cloud.dirs[outer] as Vector3).length():
			outer = i
	var out: Vector3 = (cloud.dirs[outer] as Vector3).normalized()
	var piece: Vector3 = (cloud.nodes[outer] as Node3D).position
	var own := 130.0
	var step: float = (_combat.T.cannon_speed * (traxian.speed as float) + own) * DT
	var before: int = _c.rounds.size()
	_c.fire_cannon(piece - out * step * 0.1, out, out * own, _combat.PLAYER, _combat.T.cannon_damage, traxian)
	_run(DT)
	var ends: float = (piece + out * step * 0.9).distance_to(cloud.center)
	_expect(ends > _combat.T.blocker_max_radius + _combat.T.cannon_speed * DT + _combat.T.pellet_radius, "the round ends the frame further out than an Authority round could: %.1f m" % ends)
	_expect(_c.rounds.size() == before, "a solid blocker stops a Traxian round crossing its edge in a frame: %d left" % (_c.rounds.size() - before))


## A javelin goes straight, nobody steers it, and it does what a missile does to what it hits.
func _javelin() -> void:
	var smaxian: Dictionary = _hulls.of(_hulls.SMAXIAN_SCOUT).arms.missile
	_expect(smaxian.get("straight", false) and _hulls.of(_hulls.SCOUT).arms.missile.is_empty(), "a Smaxian scout's missiles are javelins, and a scout's aren't")
	var s := _target(300.0)
	_c.launch_rocket(Vector3.ZERO, Vector3.FORWARD, _combat.PLAYER, _combat.T.missile_speed * (smaxian.speed as float), 5.0)
	_expect(_c.player_missile.is_empty(), "the player has a javelin to steer")
	_run(2.0)
	_expect((s.max_hp as float) - (s.hp as float) >= _combat.T.missile_damage, "a javelin did %.0f" % ((s.max_hp as float) - (s.hp as float)))
	_expect(not _events.any(func(e): return e.type == "missile_ended") and _events.any(func(e): return e.type == "message" and e.text == "Direct hit"),
		"a javelin's end: %s" % [_events])
	# One that misses goes on by.
	s = _target(300.0)
	_c.launch_rocket(Vector3(60, 0, 0), Vector3.FORWARD, _combat.PLAYER, 350.0, 5.0)
	_run(2.0)
	_expect(s.hp == s.max_hp and _c.missiles.size() == 1 and (_c.missiles[0].pos as Vector3).z < -500.0, "a javelin wide of its mark turned for it")
	# And those the computer flies loose them, and nothing guided.
	_space.free()
	_space = null
	var loosed := [0]
	_fight([_hulls.SMAXIAN_SCOUT], [_hulls.HEAVY_HAULER], 3, func(combat: Node3D):
		for m in combat.missiles:
			if not m.side.on_player:
				_expect(m.has("rocket"), "a Smaxian scout launched something guided")
				loosed[0] += 1)
	_expect(loosed[0] > 0, "a Smaxian scout never loosed a javelin")


## A ram does great harm to what its bow meets at speed, and little to its own ship.
func _ram() -> void:
	var T: Dictionary = _combat.T
	_expect(_hulls.of(_hulls.DESTROYER).arms.ram and not _hulls.of(_hulls.ADVANCED_SCOUT).arms.ram, "a destroyer has a ram, and an advanced scout hasn't")
	# The player's: at 80 m/s into a ship that's standing still.
	var s := _target(10.0)
	var bow := Vector3(0.0, 0.0, -12.0)
	var self_harm: float = _c.player_ram(Vector3.ZERO, bow, Vector3.FORWARD * 80.0, Vector3.FORWARD, DT)
	_expect(is_equal_approx((s.max_hp as float) - (s.hp as float), T.ram_damage * 80.0), "a ram at 80 m/s did %.0f" % ((s.max_hp as float) - (s.hp as float)))
	_expect(is_equal_approx(self_harm, T.ram_damage * 80.0 * T.ram_self), "and %.0f to its own ship" % self_harm)
	_expect(_c.player_ram(Vector3.ZERO, bow, Vector3.FORWARD * 80.0, Vector3.FORWARD, DT) == 0.0, "the same ram counted twice")
	s = _target(10.0)
	_expect(_c.player_ram(Vector3.ZERO, bow, Vector3.FORWARD * 5.0, Vector3.FORWARD, DT) == 0.0 and s.hp == s.max_hp, "a nudge did harm")
	s = _target(60.0)
	_expect(_c.player_ram(Vector3.ZERO, bow, Vector3.FORWARD * 80.0, Vector3.FORWARD, DT) == 0.0 and s.hp == s.max_hp, "a ram hit something 50 m off")
	# Its bow's armoured: what comes at it from ahead does half the harm, to whoever's flying it, and from behind or abeam all of it.
	s = _target(100.0, _hulls.WARTHOG)
	s.dir = Vector3.FORWARD
	for way in [[Vector3.BACK, T.ram_front], [Vector3(0.5, 0.0, 1.0), T.ram_front], [Vector3.FORWARD, 1.0], [Vector3.RIGHT, 1.0], [Vector3.ZERO, 1.0]]:
		s.hp = s.max_hp
		_c._damage_ship(s, 100.0, _combat.PLAYER, way[0])
		_expect(is_equal_approx((s.max_hp as float) - (s.hp as float), 100.0 * (way[1] as float)), "100 to a warthog going %s did %.0f" % [way[0], (s.max_hp as float) - (s.hp as float)])
	s.hp = s.max_hp
	_c._strike((s.pos as Vector3) + Vector3.FORWARD * 60.0, s.pos, _combat.PLAYER, 100.0)
	_expect(is_equal_approx((s.max_hp as float) - (s.hp as float), 100.0 * T.ram_front), "a round from ahead did a warthog %.0f" % ((s.max_hp as float) - (s.hp as float)))
	_expect(_combat.front_share({"dir": Vector3.FORWARD, "hull": _hulls.of(_hulls.GUNBOAT)}, Vector3.BACK) == 1.0, "a gunboat has an armoured bow")
	for pair in [[_hulls.PIGLET, _hulls.FIGHTER], [_hulls.CRUISER, _hulls.WARSHIP], [_hulls.BATTLE_COMMAND, _hulls.CAPITAL]]:
		_expect(_hulls.of(pair[0]).hull > _hulls.of(pair[1]).hull * 1.2 and _hulls.of(_hulls.WAR_BOAR).hull > _hulls.of(_hulls.CRUISER).hull, "the Smaxians aren't the better armoured")
	for pair in [[_hulls.PIGLET, _hulls.FIGHTER], [_hulls.WARTHOG, _hulls.GUNBOAT], [_hulls.WAR_BOAR, _hulls.WARSHIP], [_hulls.BATTLE_COMMAND, _hulls.CAPITAL]]:
		_expect(_hulls.of(pair[0]).max_speed > _hulls.of(pair[1]).max_speed * 1.1, "the Smaxians aren't fast")
	_expect(_hulls.of(_hulls.SIEGE_MASTER).max_speed < _hulls.of(_hulls.GUNBOAT).max_speed * 0.75 and _hulls.of(_hulls.BATTLESHIP).max_speed < _hulls.of(_hulls.CAPITAL).max_speed * 0.75, "the Traxians aren't slow")
	_space.free()
	_space = null
	# The computer's: a destroyer has little else, and beats a shuttle with it.
	var won := 0
	for k in 3:
		won += int(_fight([_hulls.DESTROYER], [_hulls.SHUTTLE], k))
	_expect(won >= 2, "a destroyer beat a shuttle in %d of 3" % won)


## An afterburner takes a ship well over its top speed while it's lit.
func _afterburner() -> void:
	var T: Dictionary = _combat.T
	var hull: Dictionary = _hulls.of(_hulls.WARTHOG)
	_expect(hull.arms.afterburner and hull.fuel > 0.0 and not hull.highway, "a warthog has an afterburner, and a tank for it, and no Lattice Drive")
	_expect(not _hulls.of(_hulls.GUNBOAT).arms.afterburner and _hulls.of(_hulls.GUNBOAT).fuel == 0.0, "a gunboat has neither")
	var f: RefCounted = load("res://scripts/space_flight.gd").new()
	f.cls = hull
	f.place(Vector3.ZERO, Vector3.FORWARD, hull.max_speed)
	f.boost = T.burn_speed
	for i in 300:
		f.update(DT, 0.0)
	_expect(is_equal_approx(f.forward_speed(), (hull.max_speed as float) * (T.burn_speed as float)), "lit, a warthog does %.0f m/s of %.0f" % [f.forward_speed(), hull.max_speed])
	f.boost = 1.0
	for i in 300:
		f.update(DT, 1.0)
	_expect(is_equal_approx(f.forward_speed(), hull.max_speed), "and %.0f m/s once it's out" % f.forward_speed())
	# Those the computer flies light theirs on the way in.
	var fastest := [0.0]
	_fight([_hulls.WARTHOG], [_hulls.HEAVY_HAULER], 1, func(combat: Node3D):
		for s in combat.ships:
			if s.hull.sim_class == _hulls.WARTHOG:
				fastest[0] = maxf(fastest[0], (s.speed as float) / (s.max_speed as float)))
	_expect(fastest[0] > 1.3, "a warthog in a fight never went faster than %.2f of its top speed" % fastest[0])


func _lost(s: Dictionary) -> float:
	return (s.max_hp as float) - (s.hp as float)


## A Traxian cannon's rounds go faster and much farther; a Flaxian's hit harder and don't go as far.
func _cannons() -> void:
	var T: Dictionary = _combat.T
	var traxian: Dictionary = _hulls.of(_hulls.WEAPON_MASTER).arms.cannon
	var flaxian: Dictionary = _hulls.of(_hulls.WASP).arms.cannon
	_expect(_hulls.of(_hulls.HORNET).arms.cannon.is_empty() and traxian.rate > 1.0 and flaxian.rate < 1.0, "a hornet's cannons are the Authority's; a Traxian's fires faster and a Flaxian's slower")
	var out := {}
	for which in [["standard", {}], ["traxian", traxian], ["flaxian", flaxian]]:
		for ahead in [800.0, 1500.0, 3000.0]:
			var s := _target(ahead)
			_c.fire_cannon(Vector3.ZERO, Vector3.FORWARD, Vector3.ZERO, _combat.PLAYER, T.cannon_damage, which[1])
			_run(6.0)
			out["%s %d" % [which[0], ahead]] = _lost(s)
	_expect(out["standard 1500"] == T.cannon_damage and out["standard 3000"] == 0.0, "the Authority's cannon reaches 1,500 m and not 3,000: %s" % [out])
	_expect(out["traxian 3000"] == T.cannon_damage, "a Traxian cannon reaches 3,000 m: %s" % [out])
	_expect(out["flaxian 800"] == T.cannon_damage * (flaxian.dmg as float) and out["flaxian 1500"] == 0.0, "a Flaxian cannon hits harder, and doesn't reach 1,500 m: %s" % [out])


## A Traxian missile is slow, burns long, and hits very hard with a wide blast; a Flaxian one is fast and light.
func _missiles() -> void:
	var T: Dictionary = _combat.T
	var out := {}
	for which in [["standard", {}], ["traxian", _hulls.of(_hulls.SIEGE_MASTER).arms.missile], ["flaxian", _hulls.of(_hulls.DRAGONFLY).arms.missile]]:
		var s := _target(200.0)
		var m: Dictionary = _c.launch_missile(Vector3.ZERO, Vector3.FORWARD, _combat.PLAYER, {}, which[1])
		out[which[0]] = [m.speed, m.fuse, 0.0]
		_run(4.0)
		out[which[0]][2] = _lost(s)
	_expect(out.standard[2] == T.missile_damage, "a missile did %.0f" % out.standard[2])
	_expect(out.traxian[0] < out.standard[0] and out.traxian[1] > out.standard[1] and out.traxian[2] > T.missile_damage * 2.5, "a Traxian missile: %s to a standard one's %s" % [out.traxian, out.standard])
	_expect(out.flaxian[0] > out.standard[0] and out.flaxian[2] == T.missile_damage * 0.5, "a Flaxian missile: %s to a standard one's %s" % [out.flaxian, out.standard])


## A mine stays where it's laid, goes off piece by piece against a ship that touches it, and all at once when it's set off, which brings
## down a missile too.
func _mine() -> void:
	var T: Dictionary = _combat.T
	var mine: Dictionary = _hulls.of(_hulls.WEAPON_MASTER).arms.blocker
	_expect(_hulls.of(_hulls.WEAPON_MASTER).blockers == 1 and _hulls.of(_hulls.SIEGE_MASTER).blockers == 1 and _hulls.of(_hulls.GUNBOAT).blockers < 0, "a master has one mine, and a gunboat blockers without number")
	var s := _target(300.0)
	_c.fire_blocker(Vector3(0, 0, -100), Vector3.FORWARD, Vector3.FORWARD * 80.0, _combat.PLAYER, mine)
	_run(3.0)
	var b: Dictionary = _c.blockers[0]
	_expect((b.center as Vector3).is_equal_approx(Vector3(0, 0, -100)) and b.nodes.size() == mine.pellets and s.hp == s.max_hp, "a mine drifted, or went off by itself")
	_expect(_c.player_can_set_off(), "a mine that's out can't be set off")
	# Something of the other side's close by when it's set off.
	_c.launch_rocket(Vector3(0, 30, -100), Vector3.UP, s.side, 1.0, 20.0)
	_c.set_off_players()
	_run(DT)
	_expect(_c.blockers.is_empty() and _c.missiles.is_empty() and not _c.player_can_set_off(), "a mine set off left %d pieces and %d missiles" % [_c.blockers.size(), _c.missiles.size()])
	_expect(s.hp == s.max_hp, "a mine 200 m off hurt a ship")
	# Laid against a ship's side: the pieces that touch it go off, and setting off the rest hurts it more.
	s = _target(0.0)
	_c.fire_blocker((s.pos as Vector3) + Vector3((s.hull.hit_r as float) + 6.0, 0, 0), Vector3.FORWARD, Vector3.ZERO, _combat.PLAYER, mine)
	_run(3.0)
	var touched := _lost(s)
	_expect(touched >= mine.contact and is_zero_approx(fmod(touched, mine.contact)), "a mine's pieces did %.0f to a ship they touched" % touched)
	_c.set_off_players()
	_expect(_c.blockers.is_empty() or _lost(s) > touched, "setting off the rest did nothing: %.0f" % _lost(s))


## An EMP bomb set off slows the other side's ships and missiles inside it, and harms nothing.
func _emp() -> void:
	var T: Dictionary = _combat.T
	var emp: Dictionary = _hulls.of(_hulls.DRAGONFLY).arms.blocker
	_expect(_hulls.of(_hulls.DRAGONFLY).blockers == 4 and emp.second == "emp", "a dragonfly has four EMP bombs")
	var s := _target(300.0)
	_c.fire_blocker(Vector3.ZERO, Vector3.FORWARD, Vector3.ZERO, _combat.PLAYER, emp)
	_run(1.5)
	_expect(_c.blockers.size() == 1 and s.hp == s.max_hp and not s.has("slow_t"), "an EMP bomb did something before it was set off")
	_c.launch_rocket((_c.blockers[0].center as Vector3) + Vector3(0, 40, 0), Vector3.UP, s.side, 100.0, 20.0)
	_c.set_off_players()
	_expect(s.hp == s.max_hp and is_equal_approx(s.get("slow_t", 0.0), T.emp_time), "an EMP set off 75 m from a ship: it has lost %.0f and is slowed for %.1f s" % [_lost(s), s.get("slow_t", 0.0)])
	_expect(_c.missiles.size() == 1 and is_equal_approx(_c.missiles[0].speed, 100.0 * T.emp_slow), "and a missile by it does %.0f m/s" % (_c.missiles[0].speed if not _c.missiles.is_empty() else -1.0))
	# One that's slowed flies slowly.
	_space.free()
	_space = null
	var slowest := [9.0]
	_fight([_hulls.FIGHTER], [_hulls.SHUTTLE], 2, func(combat: Node3D):
		for x in combat.ships:
			if x.hull.sim_class == _hulls.FIGHTER:
				if not x.has("told"):
					x.told = 0.0
					x.slow_t = 4.0
				x.told += DT
				if x.told > 3.0 and x.told < 4.0:
					slowest[0] = minf(slowest[0], (x.speed as float) / (x.max_speed as float)))
	_expect(slowest[0] <= T.emp_slow + 0.01, "a fighter an EMP has slowed does %.2f of its top speed" % slowest[0])


## A conventional bomb goes off only against a ship it hits, and hard.
func _bomb() -> void:
	var bomb: Dictionary = _hulls.of(_hulls.HORNET).arms.blocker
	_expect(_hulls.of(_hulls.HORNET).blockers < 0 and _hulls.of(_hulls.MANTIS).blockers == 2, "a hornet's bombs aren't counted, and a mantis has two")
	var s := _target(300.0)
	_c.fire_blocker(Vector3.ZERO, Vector3.FORWARD, Vector3.ZERO, _combat.PLAYER, bomb)
	_expect(not _c.player_can_set_off(), "a conventional bomb can be set off")
	# A missile of the other side's that crosses it isn't caught.
	_c.launch_rocket(Vector3(0, -20, -75), Vector3.UP, s.side, 40.0, 20.0)
	_run(0.5)
	_expect(_c.missiles.size() == 1 and _c.blockers.size() == 1 and s.hp == s.max_hp, "a conventional bomb caught a missile, or went off by itself")
	_run(3.0)
	_expect(_lost(s) == bomb.contact and _c.blockers.is_empty(), "a conventional bomb did %.0f to the ship it hit" % _lost(s))


## The Traxian masters go astern at twice what they do ahead, and those the computer flies back away from a foe.
func _masters() -> void:
	for cls in [_hulls.WEAPON_MASTER, _hulls.SIEGE_MASTER]:
		var hull: Dictionary = _hulls.of(cls)
		_expect(is_equal_approx(hull.reverse, -2.0 * (hull.max_speed as float)), "%s goes astern at %.0f m/s, and ahead at %.0f" % [hull.name, hull.reverse, hull.max_speed])
		var back := [0.0]
		_fight([cls], [_hulls.FIGHTER], 1, func(combat: Node3D):
			for x in combat.ships:
				if x.hull.sim_class == cls:
					back[0] = minf(back[0], (x.speed as float) / (x.max_speed as float)))
		_expect(back[0] < -1.5, "a %s in a fight went astern at no more than %.2f of its top speed" % [hull.name, -back[0]])
	_expect(_hulls.of(_hulls.GUNBOAT).reverse > -20.0, "a gunboat goes astern fast")


## Those the computer flies use what they have.
func _theirs() -> void:
	for f in [[_hulls.WEAPON_MASTER, _hulls.FIGHTER, "MINE"], [_hulls.DRAGONFLY, _hulls.FIGHTER, "EMP BOMB"], [_hulls.MANTIS, _hulls.HEAVY_HAULER, "BOMB"]]:
		var seen := [0, 0]
		for k in 3:
			_fight([f[0]], [f[1]], k, func(combat: Node3D):
				for b in combat.blockers:
					if not b.side.on_player and b.kind.get("label", "") == f[2] and not b.has("counted"):
						b.counted = true
						seen[0] += 1
				for x in combat.ships:
					if x.hull.sim_class == f[0] and x.ai.blockers >= 0:
						seen[1] = maxi(seen[1], (x.hull.blockers as int) - (x.ai.blockers as int)))
		_expect(seen[0] > 0, "a %s never used its %s in three fights" % [_hulls.SHIPS[f[0]].name, (f[2] as String).to_lower()])
		_expect(seen[0] <= 3 * (_hulls.of(f[0]).blockers as int), "a %s with %d aboard threw %d in three fights" % [_hulls.SHIPS[f[0]].name, _hulls.of(f[0]).blockers, seen[0]])
