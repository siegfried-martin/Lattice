# Checks how ships fly behind somebody (Wake): the player's own fleet (MIL-32), and through it everyone else's escorts (ARC-13). Run by `make check`:
#   godot --headless --path . --script res://tests/escorts.gd
extends SceneTree

const DT := 1.0 / 40.0

var _fails := 0
var _hulls: GDScript
var _space: Node3D
var _combat: Node
var _wing: Node
var _at := Vector3.ZERO
var _dir := Vector3.FORWARD
var _speed := 0.0
var _hull := {}


func _initialize() -> void:
	await process_frame   # the autoloads aren't there before
	_hulls = load("res://scripts/hulls.gd")
	_space = load("res://scripts/space_world.gd").new()
	root.add_child(_space)
	_space.build()
	_combat = _space.combat
	_wing = _space.wing
	_late_turn()
	_slow_one()
	_round_a_planet()
	_down_a_lane()
	_backing()
	if _fails == 0:
		print("escorts: ok")
	quit(1 if _fails > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("escorts: ", what)


## The player in one ship with these behind them, in open space, or off a place.
func _set_out(mine: int, theirs: Array, at := Vector3.INF, dir := Vector3.RIGHT) -> void:
	_wing.forget()
	_hull = _hulls.of(mine)
	_at = at if at != Vector3.INF else Vector3(0, 30000, 0)   # over everything
	_dir = dir
	_speed = 0.0
	_space.keep_off = root.get_node("Galaxy").bodies
	_wing._player = _lead()
	for c in theirs:
		_wing.ships.append({"cls": _hulls.of(c), "hp": 1.0, "node": {}})
	_wing.bring_out(_at, _dir)


func _lead() -> Dictionary:
	return {"pos": _at, "vel": _dir * _speed, "dir": _dir, "hull": _hull}


## Flies on for a while. turn: degrees a second. each: called every step.
func _go(seconds: float, speed: float, turn := 0.0, each := Callable(), lane := false) -> void:
	for i in roundi(seconds / DT):
		_speed = speed if lane else move_toward(_speed, speed, 20.0 * DT)
		_dir = _dir.rotated(Vector3.UP, deg_to_rad(turn) * DT)
		_at += _dir * _speed * DT
		var was: Array = _wing.ships.map(func(s): return [s.node.pos, s.node.dir])
		if lane:
			_wing.come_on(DT, _lead())
		else:
			_wing.update(DT, _lead(), true)
			for s in _wing.ships:
				_wing.fly(s.node, DT)
		for k in was.size():
			var n: Dictionary = _wing.ships[k].node
			var step: Vector3 = (n.pos as Vector3) - (was[k][0] as Vector3)
			if step.length() / DT < 300.0:   # not down a lane
				_expect(step.length() <= ((n.max_speed as float) + 30.0) * DT + 0.01, "%s does %.0f m/s, with a top speed of %.0f" % [n.hull.name, step.length() / DT, n.max_speed])
				_expect(step.length() / DT < 12.0 or step.angle_to(n.dir) < 0.6, "%s goes sideways at %.0f m/s" % [n.hull.name, step.length() / DT])
			else:
				continue
			_expect(rad_to_deg((was[k][1] as Vector3).angle_to(n.dir)) / DT < (n.ai.turn as float) * 2.0 + 1.0, "%s spins round" % n.hull.name)
		if each.is_valid():
			each.call()
		if _fails > 8:
			return


## Behind the player and off to the side, and when the player turns they don't, until they're where the player was.
func _late_turn() -> void:
	_set_out(_hulls.GUNBOAT, [_hulls.FIGHTER, _hulls.FIGHTER])
	_go(20.0, 40.0)
	for s in _wing.ships:
		var off: Vector3 = (s.node.pos as Vector3) - _at
		var back := -off.dot(_dir)
		var aside := (off + _dir * back).length()
		_expect(back > 25.0 and back < 160.0 and aside > 30.0 and aside < 120.0, "one flies %.0f m back and %.0f m aside" % [back, aside])
	var n: Dictionary = _wing.ships[0].node
	var before: Vector3 = n.dir
	_go(1.0, 40.0, 45.0)
	var mine := 45.0
	var theirs := rad_to_deg(before.angle_to(n.dir))
	_expect(theirs < mine * 0.5, "the player's turned %.0f degrees in a second, and an escort behind them %.0f" % [mine, theirs])
	_go(1.0, 40.0, 45.0)
	_go(14.0, 40.0)
	_expect(rad_to_deg((n.dir as Vector3).angle_to(_dir)) < 6.0, "an escort never comes round")
	# At rest it waits behind them, and a turn on the spot is nothing to it.
	_go(25.0, 0.0)
	var was: Vector3 = n.pos
	_expect(n.speed < 1.0, "an escort doesn't stop: %.1f m/s" % n.speed)
	_go(8.0, 0.0, 45.0)
	_expect(was.distance_to(n.pos) < 15.0, "an escort moves %.0f m because the player turns round where they are" % was.distance_to(n.pos))


## A faster ship leaves it behind. It comes up again once the player waits.
func _slow_one() -> void:
	_set_out(_hulls.FIGHTER, [_hulls.HEAVY_FREIGHTER])
	var n: Dictionary = _wing.ships[0].node
	_go(90.0, _hull.max_speed)
	var far := (n.pos as Vector3).distance_to(_at)
	_expect(far > ((_hull.max_speed as float) - (n.max_speed as float)) * 75.0, "a fighter gets only %.0f m ahead of a heavy freighter in 90 s" % far)
	_expect(_wing.left_behind(_wing.ships[0]) > 0.0, "nobody says that it's been left behind")
	_go(30.0 + far / (n.max_speed as float) * 1.3, 0.0)
	_expect((n.pos as Vector3).distance_to(_at) < 260.0, "a heavy freighter left behind doesn't come up: %.0f m off" % (n.pos as Vector3).distance_to(_at))


## Left behind round the other side of a planet, they come round it too.
func _round_a_planet() -> void:
	var b: Dictionary = root.get_node("Galaxy").bodies[0]
	var r: float = (b.radius as float) + 260.0
	_set_out(_hulls.FIGHTER, [_hulls.HAULER, _hulls.GUNBOAT], (b.world as Vector3) + Vector3(r, 0, 0), Vector3(0, 0, -1))
	var least := [INF]
	var speed := 60.0
	_go(PI * r / speed * 1.4, speed, rad_to_deg(speed / r), func():
		for s in _wing.ships:
			least[0] = minf(least[0], (s.node.pos as Vector3).distance_to(b.world) - (b.radius as float)))
	_expect(least[0] > 60.0, "an escort comes within %.0f m of the ground" % least[0])


## The player goes down a hop lane, and they come after: out of the far end, one after another, some time later.
func _down_a_lane() -> void:
	_set_out(_hulls.FIGHTER, [_hulls.GUNBOAT, _hulls.HAULER])
	_go(40.0, _hull.max_speed)
	var start := _at
	_wing.into_lane()
	_go(6.0, 577.0, 0.0, Callable(), true)
	var end := _at
	_speed = 20.0
	var behind: Array = _wing.ships.map(func(s): return (s.node.pos as Vector3).distance_to(start))
	_go(5.0, 20.0)
	_expect((_wing.ships[1].node.pos as Vector3).distance_to(end) > 2000.0, "a hauler that was %.0f m behind is out of the lane with the player" % behind[1])
	_go(60.0, 0.0)
	for s in _wing.ships:
		_expect((s.node.pos as Vector3).distance_to(_at) < 260.0, "%s doesn't come after them down a lane: %.0f m off" % [s.node.hull.name, (s.node.pos as Vector3).distance_to(_at)])


## Going astern, the player doesn't send them round to the front.
func _backing() -> void:
	_set_out(_hulls.GUNBOAT, [_hulls.FIGHTER])
	_go(20.0, 30.0)
	_go(8.0, 0.0)
	_go(6.0, -12.0)
	_go(6.0, 0.0)
	var n: Dictionary = _wing.ships[0].node
	_expect(((n.pos as Vector3) - _at).dot(_dir) < 60.0, "an escort goes %.0f m ahead of a player who backs away" % ((n.pos as Vector3) - _at).dot(_dir))
