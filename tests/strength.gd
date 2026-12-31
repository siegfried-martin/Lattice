# Checks that a ship on screen is worth about its combat power (MIL-30), with the computer flying everyone. Run by `make check`:
#   godot --headless --path . --script res://tests/strength.gd [-- 0]
# for all the fights, or one of its three parts. It prints them all.
extends "res://tests/tournament.gd"

const TIMES := 30             # fewer, and an even fight can look one-sided


func _initialize() -> void:
	await process_frame
	_hulls = load("res://scripts/hulls.gd")
	_combat = load("res://scripts/combat.gd")
	_tournament = load("res://scripts/tournament.gd")
	var H := _hulls
	# One side, the other, and the fewest and the most the first may win of TIMES.
	var fights := [
		[[H.GUNBOAT], [H.FIGHTER, H.FIGHTER], 24, 30],
		[[H.WARSHIP], [H.GUNBOAT, H.GUNBOAT, H.GUNBOAT], 5, 25],
		[[H.CAPITAL], [H.WARSHIP, H.WARSHIP], 20, 30],
		[[H.GUNBOAT, H.GUNBOAT], [H.FIGHTER, H.FIGHTER, H.FIGHTER, H.FIGHTER, H.FIGHTER], 5, 25],
		[[H.WARSHIP], [H.FIGHTER, H.FIGHTER, H.FIGHTER, H.FIGHTER, H.FIGHTER], 22, 30],
		[[H.FIGHTER], [H.HEAVY_HAULER], 18, 30],
		[[H.GUNBOAT], [H.HEAVY_HAULER], 26, 30],
		[[H.WARSHIP], [H.GUNBOAT], 28, 30],
		[[H.SCOUT], [H.HEAVY_FREIGHTER], 16, 30],
	]
	for i in fights.size():
		if not _wanted(i % 3):
			continue
		var f: Array = fights[i]
		var won := 0
		for k in TIMES:
			won += int(_fight(f[0], f[1], k))
		print("strength: %s beat %s in %d of %d" % [_names(f[0]), _names(f[1]), won, TIMES])
		_expect(won >= f[2] and won <= f[3], "%s should beat %s in %d to %d of %d" % [_names(f[0]), _names(f[1]), f[2], f[3], TIMES])
	# The cultures' ships (MIL-34) aren't balanced yet, but each that's armed can fight: it beats a shuttle. Not the destroyer, whose
	# weapon is its ram, which isn't built, nor the caterpillar, which has none.
	if _wanted(0):
		for cls in range(H.COMMON, H.COUNT):
			if cls in [H.DESTROYER, H.CATERPILLAR]:
				continue
			var won := 0
			for k in 3:
				won += int(_fight([cls], [H.SHUTTLE], k))
			_expect(won > 0, "%s should beat a shuttle" % _names([cls]))
	if _fails == 0:
		print("strength: ok")
	quit(1 if _fails > 0 else 0)


## Whether the first side wins. watch: called with the fight (Combat) at every step of it.
func _fight(a: Array, b: Array, number: int, watch := Callable()) -> bool:
	var space := Empty.new()
	root.add_child(space)
	var combat: Node3D = _combat.new()
	combat.world = space
	space.add_child(combat)
	combat.rng.seed = number
	var t: Node = _tournament.new()
	t.combat = combat
	t.space = space
	space.add_child(t)
	t.teams = [a, b]
	t.ships = [t.line_up(0, -1, Vector3(0, 0, 500), Vector3.FORWARD), t.line_up(1, -1, Vector3(0, 0, -500), Vector3.BACK)]
	t.go()
	var time := 0.0
	while time < LIMIT and not t.ships[0].is_empty() and not t.ships[1].is_empty():
		time += DT
		combat.update(DT, {"pos": Vector3(0, 90000, 0), "vel": Vector3.ZERO, "dir": Vector3.FORWARD, "hull": _hulls.of(0), "alive": false})
		if watch.is_valid():
			watch.call(combat)
	var won: bool = t.ships[1].is_empty()
	space.free()
	return won
