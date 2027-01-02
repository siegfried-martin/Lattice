class_name PlanetGuns
extends Node
## A planet's towers shoot at pirates who come within reach of them, siege or no siege (MIL-25), unless the planet is the pirates' own.
## The unnamed ones (Ambient) fly into it after whoever they're chasing. The simulation's know better: they keep clear of the guns, and one
## that's after the player waits outside for a while, and then gives it up (stand_off).
##
## Those it shoots at are any unnamed pirates, and a named one who's in a fight: one going quietly about its business passes for a trader, as the
## ones who smuggle to lawful planets have to. What fires is Sieges.turret, as in a siege; but nobody here shoots back at the towers.

const CLEAR := 250.0           # how far outside the guns' reach a pirate who knows better keeps,
const APART := 450.0           # one from the next,
const PATIENCE := 25           # and for how many seconds, with the player under them
const ACTIVE := 6000.0         # a planet farther than this from anyone flying has nothing of theirs near it to see

var combat: Combat
var space: Node3D              # the space world
var _eyes := {}                # planet -> what the crew of each of its turrets is at
var _foes := {}                # planet -> the pirates near it, as Sieges has its foes
var _told := {}                # planet -> when the player was last told its guns had opened up
var _look := 0.0
var _time := 0.0


## flyers: who's flying here, as the space world has them (NET-7).
func update(delta: float, flyers: Array) -> void:
	_time += delta
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_see(flyers)
	for id in _foes:
		var port: Dictionary = space.docks.ports.get(id, {})
		if port.is_empty() or port.held:
			continue
		var eyes: Array = _eyes.get_or_add(id, [])
		while eyes.size() < port.aims.size():
			eyes.append(space.sieges.eye())
		var side := {"player": false, "on_player": false, "team": "guns", "against": "", "by": -1, "tint": Fleets.FRIEND_TINT, "watch": true}
		var at_it := false
		for i in port.aims.size():
			if port.dead.has(i / 2) or i % 2 == 1 and port.towers[i / 2].dock < 0:
				continue
			port.aims[i].busy = space.sieges.turret(port, i, eyes[i], _foes[id], side, delta)
			at_it = at_it or port.aims[i].busy
		if at_it and _time - _told.get(id, -INF) > 60.0:
			combat.say("%s's guns are firing on the pirates" % port.body.name)
		if at_it:
			_told[id] = _time


## Who's near which planet, of those with anybody flying near enough to see it.
func _see(flyers: Array) -> void:
	for id in _foes:
		if space.docks.ports.has(id):
			for a in space.docks.ports[id].aims:
				a.busy = false
	_foes.clear()
	var pirates: Array = combat.ships.filter(_fair_game)
	if pirates.is_empty():
		return
	for port in space.docks.ports.values():
		if not stands(port) or not Flyers.within(flyers, port.body.world, ACTIVE + (port.body.radius as float)):
			continue
		var near: Array = pirates.filter(func(s): return (s.pos as Vector3).distance_to(port.body.world) < reach(port.body) + 200.0)
		for s in near:
			if s.side.team == "":   # a round has to be against somebody
				s.side.team = (Ambient.NAMED_FLEET if is_same(s.get("mother", s).crew, space.fleets) else "") + (s.get("mother", s).fleet as String)
		if not near.is_empty():
			_foes[port.body.id] = near.map(func(s): return [s, s.pos, Sieges.big(s.hull)])


func _fair_game(s: Dictionary) -> bool:
	if s.gone or s.get("moored", false) or s.kind != "sim":
		return false
	var of: Dictionary = s.get("mother", s)
	if is_same(of.crew, space.ambient):
		return space.ambient.is_pirate(of)
	if not is_same(of.crew, space.fleets) or not space.fleets.is_pirate(of):
		return false
	var f: Dictionary = space.fleets.fleets.get(of.fleet, {})
	return f.get("taken", false) and not f.has("helping")


## Whether this planet's guns are any danger to pirates: it's not theirs, it isn't besieged (Sieges has the guns then), and it has some left.
static func stands(port: Dictionary) -> bool:
	return Galaxy.owners[port.body.id] != Galaxy.PIRATES and not port.held and port.view.siege < 0 and port.dead.size() < port.towers.size()


## How far from the middle of a planet or moon its guns reach.
static func reach(b: Dictionary) -> float:
	return (b.radius as float) + (DockingStation.TOWER_UP if b.kind == "planet" else DockingStation.TOWER_UP_MOON) + (Sieges.T.range as float)


## The planet or moon whose guns cover this place, or {}.
func over(p: Vector3) -> Dictionary:
	for port in space.docks.ports.values():
		if stands(port) and p.distance_to(port.body.world) < reach(port.body):
			return port.body
	return {}


## Where the i-th ship of some at p keeps clear of them: straight out from the planet, and the rest to either side of the first.
static func outside(b: Dictionary, p: Vector3, i := 0) -> Vector3:
	var out := p - (b.world as Vector3)
	out.y *= 0.3
	return (b.world as Vector3) + ((out.normalized() if out.length() > 1.0 else Vector3.RIGHT) * (reach(b) + CLEAR)).rotated(Vector3.UP, ceilf(i * 0.5) * (1.0 if i % 2 == 0 else -1.0) * APART / reach(b))
