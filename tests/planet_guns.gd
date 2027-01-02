# Checks that a planet's towers shoot at pirates, and only at them, and that the simulation's pirates keep clear of them (MIL-25). Run by `make check`:
#   godot --headless --path . --script res://tests/planet_guns.gd
extends SceneTree

const DT := 1.0 / 40.0

var _fails := 0
var _hulls: GDScript
var _galaxy: Node
var _space: Node3D
var _body := {}


func _initialize() -> void:
	await process_frame   # the autoloads aren't there before
	_hulls = load("res://scripts/hulls.gd")
	_galaxy = root.get_node("Galaxy")
	_space = load("res://scripts/space_world.gd").new()
	root.add_child(_space)
	_space.build()
	for part in [_space.combat, _space.sieges, _space.ambient]:
		part.rng.seed = 1   # much the same shots every time
	for b in _galaxy.bodies:
		# One on its own: a moon's guns, or the next planet's, would be in it too.
		if b.kind == "planet" and _galaxy.owners[b.id] >= 0 and _galaxy.sim.siege(b.id).siege < 0 and _galaxy.sectors[b.sector].bodies.size() == 1:
			_body = b
			break
	_space.set_current_sector(_body.sector)
	_space.keep_off = []
	_unnamed()
	_named()
	if _fails == 0:
		print("planet_guns: ok")
	quit(1 if _fails > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("planet_guns: ", what)


## What's left of a ship of this kind after hanging this far over the surface for a while: 0 to 1.
func _left(kind: String, faction: int, off: float, mode := "fight", seconds := 25.0) -> float:
	var at: Vector3 = (_body.world as Vector3) + Vector3(0.8, 0.0, 0.6) * ((_body.radius as float) + off)
	var player := at + Vector3(0.0, 400.0, 0.0)
	var g: Dictionary = _space.ambient._group(kind, faction, "Somebody", [_hulls.of(_hulls.GUNBOAT)], at, at + Vector3.RIGHT)
	_space.ambient._turn(g, mode)
	var s: Dictionary = g.ships[0]
	var hurt := false
	for i in roundi(seconds / DT):
		if s.gone:
			break
		_space.guns.update(DT, [{"id": 0, "pos": player}])
		hurt = _space.combat.update(DT, {"pos": player, "vel": Vector3.ZERO, "dir": Vector3.FORWARD, "hull": _hulls.of(0), "alive": false}).any(func(e): return e.type == "player_hit") or hurt
		s.pos = at
		s.vel = Vector3.ZERO
	_expect(not hurt, "the guns hit the player")
	var left: float = 0.0 if s.gone else (s.hp as float) / (s.max_hp as float)
	_space.combat.remove_ship(s)
	_space.ambient.groups.clear()
	for r in _space.combat.rounds.duplicate():
		_space.combat._remove_round(r)
	return left


func _unnamed() -> void:
	var pirates: int = _galaxy.PIRATES
	var near := _left("pirate", pirates, 900.0)
	print("  a pirate gunboat 900 m over %s, which has %d towers, has %d%% left after 25 s" % [_body.name, _space.docks.ports[_body.id].towers.size(), roundi(near * 100.0)])
	_expect(near < 0.9, "a pirate under a planet's guns has %.2f of its hull left" % near)
	_expect(_left("pirate", pirates, 900.0, "path") < 0.9, "one that isn't after anybody is left alone")
	_expect(_left("trader", _galaxy.owners[_body.id], 900.0) == 1.0, "a trader is shot at")
	_expect(_left("pirate", pirates, 2400.0) == 1.0, "a pirate well out of reach is hit")
	var was: int = _galaxy.owners[_body.id]
	_galaxy.owners[_body.id] = pirates
	_expect(_left("pirate", pirates, 900.0) == 1.0, "a pirates' planet shoots at pirates")
	_galaxy.owners[_body.id] = was


## The simulation's own: one that's after the player waits outside, and goes in the end; and where it lies in wait is out of reach.
func _named() -> void:
	var fleets: Node = _space.fleets
	var reach: float = _space.guns.reach(_body)
	var f := {}
	for t in _galaxy.sim.travellers(Vector2.ZERO, 1e9, false):
		if t.pirate and t.army < 0:
			f = fleets.new_fleet(str(t.leader), t)
			break
	if f.is_empty():
		_expect(false, "no pirate under way in the whole world")
		return
	fleets._match_ships(f)
	var wait: Vector3 = fleets._middle(f, {"planet": _body.id, "node": -1, "position": Vector2.ZERO})
	_expect(wait.distance_to(_body.world) > reach + 400.0, "a pirate lies in wait %.0f m from a planet whose guns reach %.0f" % [wait.distance_to(_body.world), reach])
	var out: Vector3 = (_body.world as Vector3) + Vector3(0.8, 0.0, 0.6) * (reach + 900.0)
	var player: Vector3 = (_body.world as Vector3) + Vector3(0.8, 0.0, 0.6) * ((_body.radius as float) + 600.0)
	for i in f.recs.size():
		fleets._spawn(f, f.recs[i], _hulls.of(f.recs[i].cls), out + Vector3(0.0, 250.0 * i, 0.0), Vector3.RIGHT)
	fleets.fleets[f.key] = f
	f.taken = true
	f.hostile = true
	fleets._set_mode(f, "fight")
	var ships: Array = f.recs.map(func(r): return r.ship)
	var nearest := INF
	var gave_up := -1
	var fired := false
	for sec in 40:
		if fleets._stand_off(f, player):
			gave_up = sec
			break
		for i in roundi(1.0 / DT):
			_space.guns.update(DT, [{"id": 0, "pos": player}])
			_space.combat.update(DT, {"pos": player, "vel": Vector3.ZERO, "dir": Vector3.FORWARD, "hull": _hulls.of(0), "alive": true})
			fired = fired or _space.combat.rounds.any(func(r): return r.side.team == "guns")
			for s in ships:
				nearest = minf(nearest, (s.pos as Vector3).distance_to(_body.world))
	_expect(nearest > reach, "a pirate who knows better comes within %.0f m, and the guns reach %.0f" % [nearest, reach])
	_expect(not fired, "the guns fire at a pirate waiting outside")
	_expect(gave_up > 10, "it never gives up, or at once: %d s" % gave_up)
	_expect(not f.taken and ships.all(func(s): return not s.ai.has("post")), "it's given up and is still waiting there")
