# Checks that a tournament's rounds are fair fights that come to an end (CHR-23). Run by `make check`:
#   godot --headless --path . --script res://tests/tournament.gd [-- 0]
# for all the rounds, or one. With --all it prints how each round goes instead of only checking them, and what each ship is worth against its power.
extends SceneTree

const DT := 1.0 / 30.0
const LIMIT := 600.0           # s, of the game's
const FIGHTS := 24             # of each round
const DRAWS := 300

var _fails := 0
var _hulls: GDScript
var _combat: GDScript
var _tournament: GDScript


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


func _initialize() -> void:
	await process_frame   # the autoloads, which these scripts use, aren't there before
	_hulls = load("res://scripts/hulls.gd")
	_combat = load("res://scripts/combat.gd")
	_tournament = load("res://scripts/tournament.gd")
	var all := "--all" in OS.get_cmdline_user_args()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	_set_aside()
	for n in _tournament.POWER.size():
		if not _wanted(n):
			continue
		_draws(n, rng, all)
		_round(n, rng, all)
		_without_them(n, rng)
	if _fails == 0:
		print("tournament: ok")
	quit(1 if _fails > 0 else 0)


func _wanted(n: int) -> bool:
	var asked := Array(OS.get_cmdline_user_args()).filter(func(a): return a.is_valid_int())
	return asked.is_empty() or str(n) in asked


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("tournament: ", what)


func _draws(n: int, rng: RandomNumberGenerator, all: bool) -> void:
	var seen := {}
	for i in DRAWS:
		var t: Array = _tournament.draw(n, rng)
		var a: float = _tournament.strength(t[0])
		var b: float = _tournament.strength(t[1])
		_expect(absf(a - b) <= 0.1 * a + 0.001 and t[0] != t[1], "round %d drew %s against %s" % [n + 1, _names(t[0]), _names(t[1])])
		for team in t:
			_expect(team.size() >= 3 and team.size() <= 5, "a team of %d" % team.size())
			seen[str(team)] = true
	_expect(seen.size() >= 4, "round %d has only %d different teams" % [n + 1, seen.size()])
	if all:
		print("round %d: %d different teams" % [n + 1, seen.size()])


func _names(team: Array) -> String:
	return ", ".join(team.map(func(c): return _hulls.of(c).name))


## The player's ship is destroyed: their team fights on without them, and it's won or lost with that.
func _without_them(n: int, rng: RandomNumberGenerator) -> void:
	var won := 0
	for i in 8:
		var space := Empty.new()
		root.add_child(space)
		var combat: Node3D = _combat.new()
		combat.world = space
		space.add_child(combat)
		combat.rng.seed = 100 + i
		var t: Node = _tournament.new()
		t.combat = combat
		t.space = space
		space.add_child(t)
		t.teams = _tournament.draw(n, rng)
		t.ships = [t.line_up(0, 0, Vector3(0, 0, 750), Vector3.FORWARD), t.line_up(1, -1, Vector3(0, 0, -750), Vector3.BACK)]
		t.on = true
		t.go()
		var me := {"pos": Vector3(0, 0, 100), "vel": Vector3.ZERO, "dir": Vector3.FORWARD, "hull": _hulls.of(t.teams[0][0]), "alive": true}
		var sought := false
		for k in 300:
			combat.update(DT, me)
			sought = sought or t.ships[1].any(func(s): return s.ai.foe.has("you"))
		_expect(sought, "round %d: nobody went for the player" % (n + 1))
		var small: Dictionary = combat.add_sim_ship("Your fighter", _hulls.of(_hulls.FIGHTER), Color.WHITE, me.pos, Vector3.FORWARD, {"crew": null, "fleet": "wing"})
		small.side = _combat.wing()
		small.ai.mode = "wing"
		me.alive = false
		t.knock_out("Your ship was destroyed", [small])
		_expect(t.fighting() and small.side.team == "t0" and small.crew == t and small.ai.mode == "fight", "round %d ended with the player's ship, or what was in its bay didn't fight on" % (n + 1))
		combat.update(DT, me)
		var time := 0.0
		var hit := false
		while time < LIMIT and not t.watch(DT, Vector3(0, 90000, 0)):   # they can't leave the ring any more
			time += DT
			hit = combat.update(DT, me).any(func(e): return e.type == "player_hit") or hit
			hit = hit or t.ships[1].any(func(s): return s.ai.foe.has("you") and s.ai.foe_t < 0.0)
		_expect(time < LIMIT, "round %d never ended without the player" % (n + 1))
		_expect(not hit, "round %d: they went on shooting at a player who was gone" % (n + 1))
		_expect(t.won == t.ships[1].is_empty() and t.won != t.ships[0].is_empty() and (t.why == "") == t.won, "round %d without the player: won %s, %d and %d left, '%s'" % [n + 1, t.won, t.ships[0].size(), t.ships[1].size(), t.why])
		won += int(t.won)
		t.on = true
		t.over = 0.0
		t.ships[0] = []
		t.knock_out("Your ship was destroyed", [])
		_expect(not t.fighting() and t.why == "Your ship was destroyed", "round %d went on with nobody left" % (n + 1))
		space.free()
	_expect(won > 0, "round %d is never won once the player's ship is gone" % (n + 1))
	print("round %d: won %d of 8 without the player" % [n + 1, won])


## Whoever was about before a round waits it out, and is there after it, but for one that's gone meanwhile: a ship in dock goes when the round
## drifts over into the next sector.
func _set_aside() -> void:
	var space := Empty.new()
	root.add_child(space)
	var combat: Node3D = _combat.new()
	combat.world = space
	space.add_child(combat)
	var t: Node = _tournament.new()
	t.combat = combat
	t.space = space
	space.add_child(t)
	var two: Array = [0, 1].map(func(i): return combat.add_sim_ship("Somebody", _hulls.of(_hulls.FIGHTER), Color.WHITE, Vector3(i * 500.0, 0, 0), Vector3.FORWARD, {"crew": null, "fleet": "", "moored": true}))
	t.set_aside()
	_expect(combat.ships.is_empty(), "somebody who isn't in the round is still about")
	combat.remove_ship(two[0])
	t.finish()
	_expect(combat.ships.size() == 1 and is_same(combat.ships[0], two[1]), "after a round %d are about, of the one who should be" % combat.ships.size())
	space.free()


## Teams with nobody of the player's in them.
func _round(n: int, rng: RandomNumberGenerator, all: bool) -> void:
	var first := 0
	var longest := 0.0
	var sum := 0.0
	var worth := {}
	for i in FIGHTS:
		var teams: Array = _tournament.draw(n, rng)
		var space := Empty.new()
		root.add_child(space)
		var combat: Node3D = _combat.new()
		combat.world = space
		space.add_child(combat)
		combat.rng.seed = i
		var t: Node = _tournament.new()
		t.combat = combat
		t.space = space
		space.add_child(t)
		t.teams = teams
		t.ships = [t.line_up(0, -1, Vector3(0, 0, 750), Vector3.FORWARD), t.line_up(1, -1, Vector3(0, 0, -750), Vector3.BACK)]
		t.go()
		var time := 0.0
		while time < LIMIT and not t.ships[0].is_empty() and not t.ships[1].is_empty():
			time += DT
			combat.update(DT, {"pos": Vector3(0, 90000, 0), "vel": Vector3.ZERO, "dir": Vector3.FORWARD, "hull": _hulls.of(0), "alive": false})
		var won := int(t.ships[0].is_empty())
		_expect(time < LIMIT, "round %d, %s against %s, still going after %d s" % [n + 1, _names(teams[0]), _names(teams[1]), int(LIMIT)])
		first += 1 - won
		sum += time
		longest = maxf(longest, time)
		for k in 2:
			for c in teams[k]:
				if not worth.has(c):
					worth[c] = [0, 0]
				worth[c][0] += int(k == won)
				worth[c][1] += 1
		if all:
			print("  %s  beat  %s  in %d s, %d left" % [_names(teams[won]), _names(teams[1 - won]), int(time), t.ships[won].size()])
		space.free()
	if all:
		print("round %d: the first team won %d of %d; %d s on the whole, %d at most" % [n + 1, first, FIGHTS, int(sum / FIGHTS), int(longest)])
		for c in worth:
			print("  %-16s on the winning side %d of %d" % [_hulls.of(c).name, worth[c][0], worth[c][1]])
	_expect(first >= FIGHTS / 6 and first <= FIGHTS - FIGHTS / 6, "round %d: the first team won %d of %d" % [n + 1, first, FIGHTS])
