# Checks that a duel between small ships is one a person can fight (docs/COMBAT.md): that neither goes round and round
# the other, and that the player gets to shoot. Run by `make check`:
#   godot --headless --path . --script res://tests/duel.gd
# With -- --all it prints every kind of duel instead of only checking them.
extends SceneTree

const DT := 1.0 / 60.0
const LIMIT := 75.0            # s, of the game's
const DUELS := 10              # of each kind
const SEEN := 15.0             # degrees off the nose: it's in front of you

var _fails := 0
var _flight: GDScript
var _hulls: GDScript
var _combat: GDScript


## Open space with nothing in it.
class Empty extends Node3D:
	var center := Vector3.ZERO

	func steer_clear(_p: Vector3, dir: Vector3, _gap: float, _goal := Vector3.INF) -> Vector3:
		return dir

	func obstacle_hit(_a: Vector3, _b: Vector3) -> float:
		return -1.0

	func rock_hit(_p: Vector3, _dmg: float, _mine := false) -> void:
		pass

	func collide_asteroids(_p: Vector3, _r: float) -> Vector3:
		return Vector3.ZERO

	func off_planets(p: Vector3, _gap: float) -> Vector3:
		return p


class Crew extends RefCounted:
	func hit(_s: Dictionary) -> bool:
		return true

	func lost(_s: Dictionary, _side: Dictionary) -> void:
		pass

	func name_of(s: Dictionary) -> String:
		return s.name


func _initialize() -> void:
	await process_frame   # the autoloads, which these scripts use, aren't there before
	_flight = load("res://scripts/space_flight.gd")
	_hulls = load("res://scripts/hulls.gd")
	_combat = load("res://scripts/combat.gd")
	var all := "--all" in OS.get_cmdline_user_args()
	for mine in [_hulls.FIGHTER, _hulls.SHUTTLE] if not all else [_hulls.FIGHTER, _hulls.SHUTTLE, _hulls.SCOUT, _hulls.ADVANCED_SCOUT]:
		for theirs in [_hulls.FIGHTER] if not all else [_hulls.FIGHTER, _hulls.ADVANCED_SCOUT, _hulls.SHUTTLE]:
			for eases in [false, true]:
				_kind(mine, theirs, eases, all)
	for theirs in [_hulls.FIGHTER, _hulls.PIGLET, _hulls.WASP]:
		for i in DUELS:
			_chased(_hulls.of(theirs), i)
	if _fails == 0:
		print("duel: ok")
	quit(1 if _fails > 0 else 0)


## eases: the pilot slows down to turn; otherwise they never let go of W.
func _kind(mine: int, theirs: int, eases: bool, all: bool) -> void:
	var sum := {"seen": 0.0, "lost": 0.0, "time": 0.0, "turn": 0.0, "won": 0, "died": 0, "worst": 0.0, "end": 0.0}
	for i in DUELS:
		var d := _duel(_hulls.of(mine), _hulls.of(theirs), eases, i)
		for k in ["seen", "lost", "time", "turn", "end"]:
			sum[k] += d[k]
		sum.won += int(d.won)
		sum.died += int(d.died)
		sum.worst = maxf(sum.worst, d.turn)
	var seen: float = sum.seen / sum.time
	var turn: float = sum.turn / DUELS
	var what := "%s against %s, %s" % [_hulls.of(mine).name, (_hulls.of(theirs).name as String).to_lower(), "easing off to turn" if eases else "at full speed"]
	if all:
		print("%-52s in front %2d%%, too quick to follow %2d%%; longest turn one way %4d deg on the whole, %4d at worst; won %d, lost %d of %d, %2.0f s each" % [what, roundi(seen * 100.0),
			roundi(100.0 * sum.lost / sum.time), roundi(turn), roundi(sum.worst), sum.won, sum.died, DUELS, sum.end / DUELS])
		return
	if turn > 400.0:
		_fails += 1
		printerr("duel: %s: %d degrees round in one go" % [what, roundi(turn)])
	if seen < 0.35:
		_fails += 1
		printerr("duel: %s: the other is in front only %d%% of the time" % [what, roundi(seen * 100.0)])


func _duel(mine: Dictionary, theirs: Dictionary, eases: bool, n: int) -> Dictionary:
	var space := Empty.new()
	root.add_child(space)
	var combat: Node3D = _combat.new()
	combat.world = space
	space.add_child(combat)
	combat.rng.seed = 100 + n
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + n
	var f: RefCounted = _flight.new()
	f.cls = mine
	f.place(Vector3.ZERO, Vector3.FORWARD, mine.max_speed * 0.8)
	var at := Vector3(rng.randf_range(-600.0, 600.0), rng.randf_range(-200.0, 200.0), -1500.0)
	var s: Dictionary = combat.add_sim_ship("Pirate", theirs, Color.RED, at, -at.normalized(), {"crew": Crew.new(), "fleet": "x", "side": _combat.after_player()})
	s.ai.mode = "fight"
	s.ai.missiles = 0
	var hp: float = mine.hull
	var out := {"seen": 0.0, "lost": 0.0, "time": 0.0, "turn": 0.0, "won": false, "died": false, "end": LIMIT}
	var guns := 0.0
	var look := 0.0
	var err := Vector3.ZERO
	var round_so_far := 0.0
	var way_was := (s.pos as Vector3) - (f.pos as Vector3)
	var t := 0.0
	while t < LIMIT:
		t += DT
		var to: Vector3 = (s.pos as Vector3) - (f.pos as Vector3)
		var d := to.length()
		# The hand on the mouse: it points at where the other will be, a little off, and looks again a few times a second.
		look -= DT
		if look <= 0.0:
			look = rng.randf_range(0.12, 0.3)
			err = Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * d * 0.02
			var aim: Vector3 = (to + ((s.vel as Vector3) - (f.velocity as Vector3)) * (d / 700.0) + err).normalized()
			f.want_yaw = f.yaw + wrapf(atan2(-aim.x, -aim.z) - f.yaw, -PI, PI)
			f.want_pitch = asin(clampf(aim.y, -1.0, 1.0))
		var off := rad_to_deg(f.forward().angle_to(to))
		var thrust := 1.0
		if eases and off > 35.0:
			thrust = -1.0 if f.set_speed > mine.max_speed * 0.3 else 0.0
		var yaw_was: float = f.yaw
		f.update(DT, thrust)
		guns -= DT
		var lead: Vector3 = to + ((s.vel as Vector3) - (f.velocity as Vector3)) * (d / 700.0)
		var true_off := rad_to_deg(f.forward().angle_to(lead))
		if guns <= 0.0 and true_off < 4.0 and d < 900.0:
			guns = 0.5
			for g in mine.muzzles:
				combat.fire_cannon((f.pos as Vector3) + f.ship_basis() * (g as Vector3), f.forward(), f.velocity, _combat.PLAYER)
		combat.player_laser((f.pos as Vector3) + f.ship_basis() * (mine.nose as Vector3), f.forward(), mine.laser and off < 4.0 and d < 380.0, DT)
		for e in combat.update(DT, {"pos": f.pos, "vel": f.velocity, "dir": f.forward(), "hull": mine, "alive": true}):
			if e.type == "player_hit":
				hp -= e.dmg
		if s.gone or hp <= 0.0:
			out.won = s.gone
			out.died = hp <= 0.0
			out.end = t
			break
		var way := (s.pos as Vector3) - (f.pos as Vector3)
		if d < 900.0:
			out.time += DT
			out.seen += DT if off < SEEN else 0.0
			out.lost += DT if rad_to_deg(way.angle_to(way_was)) / DT > mine.turn_yaw else 0.0
		way_was = way
		# How far round it goes one way without a rest.
		var turned := rad_to_deg(wrapf(f.yaw - yaw_was, -PI, PI))
		round_so_far = 0.0 if absf(turned) / DT < 8.0 or turned * round_so_far < 0.0 else round_so_far + turned
		out.turn = maxf(out.turn, absf(round_so_far))
	space.queue_free()
	return out


## With the player right behind it at full speed, and never letting up, a fighter slows down and comes round one way until it's facing
## them, and then goes by: it doesn't throw itself from side to side.
func _chased(theirs: Dictionary, n: int) -> void:
	var mine: Dictionary = _hulls.of(_hulls.FIGHTER)
	var space := Empty.new()
	root.add_child(space)
	var combat: Node3D = _combat.new()
	combat.world = space
	space.add_child(combat)
	combat.rng.seed = 100 + n
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + n
	var f: RefCounted = _flight.new()
	f.cls = mine
	f.place(Vector3.ZERO, Vector3.FORWARD, mine.max_speed)
	var at := Vector3(rng.randf_range(-40.0, 40.0), rng.randf_range(-20.0, 20.0), -rng.randf_range(250.0, 450.0))
	var s: Dictionary = combat.add_sim_ship("Pirate", theirs, Color.RED, at, Vector3.FORWARD, {"crew": Crew.new(), "fleet": "x", "side": _combat.after_player()})
	s.ai.mode = "fight"
	s.ai.missiles = 0
	var was: Vector3 = s.dir
	var way := 0.0
	var back := 0
	var slowest: float = s.max_speed
	var faced := false
	var by := false
	var t := 0.0
	while t < 8.0 and not by:
		t += DT
		var to := ((s.pos as Vector3) - (f.pos as Vector3)).normalized()
		f.want_yaw = f.yaw + wrapf(atan2(-to.x, -to.z) - f.yaw, -PI, PI)
		f.want_pitch = asin(clampf(to.y, -1.0, 1.0))
		f.update(DT, 1.0)
		s.hp = s.max_hp
		combat.update(DT, {"pos": f.pos, "vel": f.velocity, "dir": f.forward(), "hull": mine, "alive": true})
		if not faced:
			var turned := rad_to_deg(was.signed_angle_to(s.dir, Vector3.UP)) / DT
			back += int(absf(turned) > 15.0 and turned * way < 0.0)
			way = turned if absf(turned) > 15.0 else way
			slowest = minf(slowest, s.speed)
			faced = (s.dir as Vector3).angle_to((f.pos as Vector3) - (s.pos as Vector3)) < 0.45
			if t > 4.0:
				break
		by = faced and (s.dir as Vector3).dot((f.pos as Vector3) - (s.pos as Vector3)) < 0.0
		was = s.dir
	if not faced or not by or back > 0 or slowest > (s.max_speed as float) * 0.5:
		_fails += 1
		printerr("duel: a %s with someone on its tail (%d): %s them, %s, its nose went back the other way %d times, and it slowed to %.0f of %.0f m/s" % [(theirs.name as String).to_lower(), n,
			"faced" if faced else "never faced", "went by" if by else "didn't go by", back, slowest, s.max_speed])
	space.free()
